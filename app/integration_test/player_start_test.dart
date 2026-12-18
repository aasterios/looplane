// Runs the real audio player on this PC: flutter test integration_test -d windows
//
// Tapping a track must play that track, also while another one is playing.
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:looplane/data/database.dart';
import 'package:looplane/player/audio_handler.dart';

Future<List<Track>> makeTracks(Directory dir, int count) async {
  final tracks = <Track>[];
  for (var i = 0; i < count; i++) {
    final f = File('${dir.path}${Platform.pathSeparator}tone$i.mp3');
    final r = await Process.run('ffmpeg', [
      '-hide_banner',
      '-loglevel',
      'error',
      '-y',
      '-f',
      'lavfi',
      '-i',
      'sine=frequency=${300 + 100 * i}:duration=30',
      '-c:a',
      'libmp3lame',
      f.path,
    ]);
    if (r.exitCode != 0) throw StateError('ffmpeg: ${r.stderr}');
    tracks.add(
      Track(
        online: false,
        id: 't$i',
        title: 'Ton $i',
        filePath: f.path,
        sizeBytes: await f.length(),
        fileModifiedMs: 0,
        addedAtMs: 0,
        searchKey: 'ton $i',
        downloaded: true,
        durationMs: 30000,
      ),
    );
  }
  return tracks;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tapping a track plays that track', (tester) async {
    final dir = await Directory.systemTemp.createTemp('looplane-player-');
    final tracks = (await tester.runAsync(() => makeTracks(dir, 5)))!;
    final db = AppDatabase(NativeDatabase.memory());
    final player = AudioPlayer();
    final handler = LooplaneAudioHandler(db, player: player, configureSession: false);
    final log = <String>[];
    Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 2500));
    String state(String step) {
      final s =
          '$step: player ${player.currentIndex}, queue ${handler.playbackState.value.queueIndex}, '
          'item ${handler.mediaItem.value?.title}, playing ${player.playing}, pos ${player.position}';
      log.add(s);
      return s;
    }

    await tester.runAsync(() async {
      await player.setVolume(0);
      await handler.playTracks(tracks, start: 2);
      await settle();
    });
    state('first tap on 2');
    final afterFirst = (player.currentIndex, handler.mediaItem.value?.title);

    await tester.runAsync(() async {
      await handler.playTracks(tracks, start: 4);
      await settle();
    });
    state('tap on 4 while playing');
    final afterSecond = (player.currentIndex, handler.mediaItem.value?.title);

    await tester.runAsync(() async {
      await handler.pause();
      await handler.playTracks(tracks, start: 1);
      await settle();
    });
    state('tap on 1 while paused');
    final afterThird = (player.currentIndex, handler.mediaItem.value?.title);

    await tester.runAsync(() async {
      await player.dispose();
      await db.close();
    });
    // ignore: avoid_print
    print(log.join('\n'));
    expect(afterFirst, (2, 'Ton 2'));
    expect(afterSecond, (4, 'Ton 4'));
    expect(afterThird, (1, 'Ton 1'));
  });

  // The real library on this PC (read only), with covers, like the app sees it.
  testWidgets('tapping a track in the real library', (tester) async {
    final home = Platform.environment['USERPROFILE'] ?? '';
    final music = Directory('$home${Platform.pathSeparator}Desktop${Platform.pathSeparator}music');
    final files =
        Directory('${music.path}${Platform.pathSeparator}tracks')
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.mp3'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    if (files.length < 10) return; // no library here
    final tracks = [
      for (final (i, f) in files.indexed)
        Track(
          online: false,
          id: 'r$i',
          title: 'Plik $i',
          filePath: f.path,
          coverPath: f.path
              .replaceAll(
                '${Platform.pathSeparator}tracks${Platform.pathSeparator}',
                '${Platform.pathSeparator}covers${Platform.pathSeparator}',
              )
              .replaceAll('.mp3', '.jpg'),
          sizeBytes: 1,
          fileModifiedMs: 0,
          addedAtMs: 0,
          searchKey: 'plik $i',
          downloaded: true,
          durationMs: 200000,
        ),
    ];
    final db = AppDatabase(NativeDatabase.memory());
    final player = AudioPlayer();
    final handler = LooplaneAudioHandler(db, player: player, configureSession: false);
    final log = <String>[];
    final results = <(int?, String?)>[];
    final errors = player.errorStream.listen((e) => log.add('player error: ${e.code} ${e.message} at ${e.index}'));
    Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 3000));
    log.add('file 1: ${files[1].path}');
    for (final at in [1, 2, 7, files.length - 3, 1, 5]) {
      // ignore: avoid_print
      print('step: tap on $at');
      await tester.runAsync(() async {
        await player.setVolume(0).timeout(const Duration(seconds: 20));
        await handler.playTracks(tracks, start: at).timeout(const Duration(seconds: 20));
        await settle();
      });
      log.add('tap on $at of ${tracks.length}: player ${player.currentIndex}, item ${handler.mediaItem.value?.title}');
      results.add((player.currentIndex, handler.mediaItem.value?.title));
    }
    await tester.runAsync(() async {
      await errors.cancel();
      await player.dispose();
      await db.close();
    });
    // ignore: avoid_print
    print(log.join('\n'));
    expect(results, [
      (1, 'Plik 1'),
      (2, 'Plik 2'),
      (7, 'Plik 7'),
      (files.length - 3, 'Plik ${files.length - 3}'),
      (1, 'Plik 1'),
      (5, 'Plik 5'),
    ]);
  });

  // Like the app: the last session's queue is restored at start, "Graj bez końca" may be on.
  for (final endless in [false, true]) {
    testWidgets('tapping a track after restoring the last session (endless: $endless)', (tester) async {
      final dir = await Directory.systemTemp.createTemp('looplane-player-');
      final tracks = (await tester.runAsync(() => makeTracks(dir, 6)))!;
      final db = AppDatabase(NativeDatabase.memory());
      final log = <String>[];
      final results = <(int?, String?)>[];
      await tester.runAsync(() async {
        await db.upsertTracks([for (final t in tracks) t.toCompanion(false)]);
        await db.putSetting(
          'queue_state',
          '{"items":[["u0","t0"],["u1","t1"],["u2","t2"]],"original":[],"index":1,"positionMs":3000,'
              '"shuffled":false,"repeat":"off","context":null}',
        );
        if (endless) await db.putSetting('endless', 'true');
      });
      final player = AudioPlayer();
      final handler = LooplaneAudioHandler(db, player: player, configureSession: false);
      handler.endlessPool = (_) async => [for (final t in tracks) t.id];
      Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 2500));
      void record(String step) {
        log.add(
          '$step: player ${player.currentIndex}, queue ${handler.playbackState.value.queueIndex}, '
          'item ${handler.mediaItem.value?.title}, playing ${player.playing}',
        );
        results.add((player.currentIndex, handler.mediaItem.value?.title));
      }

      await tester.runAsync(() async {
        await player.setVolume(0);
        await handler.restore();
        await settle();
      });
      record('restored');
      await tester.runAsync(() async {
        await handler.playTracks(tracks, start: 3);
        await settle();
      });
      record('tap on 3');
      await tester.runAsync(() async {
        await handler.playTracks(tracks, start: 5);
        await settle();
      });
      record('tap on 5 while playing');
      await tester.runAsync(() async {
        await player.dispose();
        await db.close();
      });
      // ignore: avoid_print
      print(log.join('\n'));
      expect(results[0], (1, 'Ton 1'), reason: 'the saved queue continues where it stopped');
      expect(results[1], (3, 'Ton 3'));
      expect(results[2], (5, 'Ton 5'));
    });
  }
}
