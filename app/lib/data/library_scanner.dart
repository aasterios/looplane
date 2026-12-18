import 'dart:io';
import 'dart:isolate';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import '../util/text.dart';
import 'database.dart';
import 'storage.dart';

class ScanResult {
  const ScanResult({required this.added, required this.updated, required this.removed, required this.total});
  final int added;
  final int updated;
  final int removed;
  final int total;
}

/// What the scanner learns from one file (plain data, so it can cross isolates).
class FileInfo {
  const FileInfo({
    required this.id,
    required this.path,
    required this.size,
    required this.modifiedMs,
    this.title,
    this.artist,
    this.album,
    this.durationMs,
  });

  final String id;
  final String path;
  final int size;
  final int modifiedMs;
  final String? title;
  final String? artist;
  final String? album;
  final int? durationMs;
}

/// Reads tags of the given audio files (MP3, M4A). Runs in a background isolate.
List<FileInfo> readFileInfos(List<String> paths) {
  final out = <FileInfo>[];
  for (final path in paths) {
    final file = File(path);
    final stat = file.statSync();
    String? title, artist, album;
    int? durationMs;
    try {
      final meta = readMetadata(file);
      title = meta.title;
      artist = meta.artist;
      album = meta.album;
      durationMs = meta.duration?.inMilliseconds;
    } catch (_) {
      // Untagged or unusual file: fall back to the file name below.
    }
    out.add(FileInfo(
      id: p.basenameWithoutExtension(path),
      path: path,
      size: stat.size,
      modifiedMs: stat.modified.millisecondsSinceEpoch,
      title: _clean(title),
      artist: _clean(artist),
      album: _clean(album),
      durationMs: durationMs,
    ));
  }
  return out;
}

String? _clean(String? value) {
  final v = value?.replaceAll('\u0000', '').trim();
  return (v == null || v.isEmpty) ? null : v;
}

TracksCompanion companionFor(FileInfo info, {required String? coverPath, required int addedAtMs}) {
  final title = info.title ?? info.id;
  return TracksCompanion.insert(
    id: info.id,
    title: title,
    artist: Value(info.artist),
    album: Value(info.album),
    durationMs: Value(info.durationMs),
    filePath: info.path,
    coverPath: Value(coverPath),
    sizeBytes: info.size,
    fileModifiedMs: info.modifiedMs,
    addedAtMs: addedAtMs,
    searchKey: foldForSearch([title, info.artist ?? '', info.album ?? ''].join(' ')),
    downloaded: const Value(true),
  );
}

/// Keeps the local database in step with the audio files in the tracks folder.
class LibraryScanner {
  LibraryScanner(this.db, this.storage);

  final AppDatabase db;
  final MusicStorage storage;

  Future<ScanResult> scan() async {
    final files = <String, File>{};
    if (await storage.tracksDir.exists()) {
      await for (final entity in storage.tracksDir.list()) {
        final ext = p.extension(entity.path).toLowerCase();
        if (entity is File && (ext == '.mp3' || ext == '.m4a')) {
          final id = p.basenameWithoutExtension(entity.path);
          // Both only for a moment, while the server replaces an MP3 with its M4A.
          if (ext == '.m4a' || !files.containsKey(id)) files[id] = entity;
        }
      }
    }

    final known = {for (final t in await db.allTracks()) t.id: t};
    final toRead = <String>[];
    for (final entry in files.entries) {
      final track = known[entry.key];
      final stat = await entry.value.stat();
      if (track == null ||
          !track.downloaded ||
          track.sizeBytes != stat.size ||
          track.fileModifiedMs != stat.modified.millisecondsSinceEpoch ||
          track.filePath != entry.value.path ||
          (track.coverPath == null) != !storage.coverFile(entry.key).existsSync()) {
        toRead.add(entry.value.path);
      }
    }

    final infos = toRead.isEmpty ? const <FileInfo>[] : await Isolate.run(() => readFileInfos(toRead));
    final now = DateTime.now().millisecondsSinceEpoch;
    final rows = [
      for (final info in infos)
        companionFor(
          info,
          coverPath: storage.coverFile(info.id).existsSync() ? storage.coverFile(info.id).path : null,
          addedAtMs: known[info.id]?.addedAtMs ?? info.modifiedMs.clamp(0, now),
        ),
    ];
    if (rows.isNotEmpty) await db.upsertTracks(rows);

    // A missing file the server knows about stays in the library as "not on this
    // device" (sync may fetch it again); other missing files are forgotten.
    final missing = known.values.where((t) => t.downloaded && !files.containsKey(t.id)).toList();
    final gone = [for (final t in missing) if (t.remoteSeq == null) t.id];
    if (gone.isNotEmpty) await db.deleteTracks(gone);
    for (final t in missing.where((t) => t.remoteSeq != null)) {
      await db.setDownloaded(t.id, false, coverPath: t.coverPath);
    }

    final added = infos.where((i) => !known.containsKey(i.id)).length;
    return ScanResult(added: added, updated: infos.length - added, removed: missing.length, total: files.length);
  }
}
