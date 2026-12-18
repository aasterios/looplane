import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../data/database.dart';
import '../net/app_update.dart';
import '../net/server_api.dart';
import '../net/server_connection.dart';
import '../services.dart';
import '../sync/sync_controller.dart';
import '../sync/sync_engine.dart';
import 'app_update_tile.dart';
import 'changelog_screen.dart';
import 'language_tile.dart';
import 'server_screens.dart';
import 'list_parts.dart';
import 'app_keys.dart' show keyboardShortcuts;
import 'theme.dart';
import 'welcome/how_to_use_tile.dart';
import '../l10n/l10n.dart';
import 'welcome/tour_keys.dart';
import 'appearance_screen.dart';
import 'top_bar.dart';

/// Ask Android to let the app run without battery limits, so playback survives
/// hours with the screen off. Shown once automatically, and always available here.
Future<bool> requestBatteryExemption(BuildContext context) async {
  if (!Platform.isAndroid) return true;
  if (await Permission.ignoreBatteryOptimizations.isGranted) return true;
  if (!context.mounted) return false;
  final go = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.backgroundPlayTitle),
      content: Text(l10n.backgroundPlayText),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.notNow)),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.allow)),
      ],
    ),
  );
  if (go != true) return false;
  return (await Permission.ignoreBatteryOptimizations.request()).isGranted;
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool? _batteryOk;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    if (!Platform.isAndroid) return;
    final ok = await Permission.ignoreBatteryOptimizations.isGranted;
    if (mounted) setState(() => _batteryOk = ok);
  }

  @override
  Widget build(BuildContext context) {
    final services = Services.of(context);
    return PageFrame(
      child: Scaffold(
        body: HidingTopBar(
          bar: AppTopBar(
            icon: Icons.settings,
            title: Text(l10n.settingsTitle),
            subtitle: Text('Looplane $appVersionLabel'),
          ),
          // A column, not a lazy list: the guided tour scrolls to tiles further down.
          // (read under the bar, where the page is told of its room)
          child: Builder(
            builder: (context) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
              AppSpace.md,
              AppSpace.xxs + MediaQuery.paddingOf(context).top,
              AppSpace.md,
              AppSpace.endOf(context, AppSpace.lg),
            ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SettingsGroup(
                children: [
                  ListTile(
                    leading: const Icon(Icons.folder_outlined),
                    title: Text(l10n.musicFolder),
                    subtitle: Text(services.storage.tracksDir.path),
                  ),
                  if (Platform.isWindows)
                    ListTile(
                      leading: const Icon(Icons.create_new_folder_outlined),
                      title: Text(l10n.addOwnFiles),
                      subtitle: Text(l10n.addOwnFilesHint),
                      onTap: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        try {
                          final dir = services.storage.inboxDir;
                          await dir.create(recursive: true);
                          // Explorer exits with 1 even when the window opened, so its code is not checked.
                          await Process.run('explorer', [dir.path]);
                        } catch (_) {
                          messenger.showSnackBar(SnackBar(content: Text(l10n.folderOpenFailed)));
                        }
                      },
                    ),
                  StreamBuilder<List<Track>>(
                    stream: services.db.watchTracks(),
                    builder: (context, snap) {
                      final tracks = snap.data ?? const [];
                      final here = tracks.where((t) => t.downloaded).toList();
                      final bytes = here.fold<int>(0, (sum, t) => sum + t.sizeBytes);
                      return ListTile(
                        leading: const Icon(Icons.storage_outlined),
                        title: Text(l10n.libraryCounts(tracks.length, here.length)),
                        subtitle: Text(l10n.usedSpace(formatDecimal(bytes / (1024 * 1024)))),
                      );
                    },
                  ),
                  if (Platform.isAndroid)
                    ListTile(
                      leading: Icon(
                        _batteryOk == true ? Icons.battery_charging_full : Icons.battery_alert,
                        color: _batteryOk == true ? AppColors.accent : AppColors.warning,
                      ),
                      title: Text(l10n.batteryUnlimited),
                      subtitle: Text(_batteryOk == true ? l10n.batteryOn : l10n.batteryOff),
                      trailing: _batteryOk == true
                          ? null
                          : FilledButton(
                              onPressed: () async {
                                await requestBatteryExemption(context);
                                await _refresh();
                              },
                              child: Text(l10n.turnOn),
                            ),
                    ),
                ],
              ),
              const SettingsGroup(children: [_ServerSection()]),
              const SettingsGroup(children: [_SyncSection()]),
              const SettingsGroup(children: [_ToolsTile()]),
              SettingsGroup(
                key: TourKeys.settingsGuide,
                children: [
                  const AppearanceTile(),
                  LanguageTile(services.db),
                  const HowToUseTile(),
                  if (keyboardShortcuts) const KeyboardShortcutsTile(),
                  const ServerGuideTile(),
                ],
              ),
              SettingsGroup(
                children: [
                  if (AppInstaller.supported)
                    const AppUpdateTile()
                  else
                    ListTile(
                      leading: const Icon(Icons.info_outline),
                      title: Text(l10n.appVersion),
                      subtitle: Text(appVersionLabel),
                    ),
                  ListTile(
                    leading: const Icon(Icons.new_releases_outlined),
                    title: Text(l10n.whatsNew),
                    subtitle: Text(l10n.whatsNewHint),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(ChangelogScreen.route()),
                  ),
                ],
              ),
            ],
          ),
        ),
        ),
        ),
      ),
    );
  }
}

class _ServerSection extends StatelessWidget {
  const _ServerSection();

  @override
  Widget build(BuildContext context) {
    final connection = Services.of(context).connection;
    return ListenableBuilder(
      listenable: connection,
      builder: (context, _) {
        final (icon, color, title) = switch (connection.status) {
          ServerStatus.online => (Icons.cloud_done_outlined, AppColors.accent, l10n.serverOnline),
          ServerStatus.offline => (Icons.cloud_off, AppColors.warning, l10n.serverUnreachable),
          ServerStatus.unauthorized => (Icons.lock_outline, AppColors.warning, l10n.serverRejectedToken),
          ServerStatus.checking => (Icons.cloud_sync_outlined, null, l10n.serverChecking),
          ServerStatus.notConfigured => (Icons.link_off, null, l10n.serverNotConnected),
        };
        return Column(
          children: [
            ListTile(
              leading: Icon(icon, color: color),
              title: Text(title),
              subtitle: Text(connection.url ?? l10n.serverNeeded),
              trailing: connection.url == null
                  ? null
                  : IconButton(tooltip: l10n.checkAgain, icon: const Icon(Icons.refresh), onPressed: connection.check),
            ),
            ListTile(
              key: TourKeys.serverConnect,
              leading: const Icon(Icons.link),
              title: Text(connection.url == null ? l10n.connectToServer : l10n.changeServer),
              onTap: () => Navigator.of(context).push(ServerSetupScreen.route()),
            ),
            if (Platform.isWindows && connection.isOnline)
              ListTile(
                leading: const Icon(Icons.qr_code_2),
                title: Text(l10n.pairPhone),
                subtitle: Text(l10n.pairPhoneHint),
                onTap: () => showDialog<void>(context: context, builder: (_) => const PairPhoneDialog()),
              ),
          ],
        );
      },
    );
  }
}

String _ago(DateTime time) {
  final d = DateTime.now().difference(time);
  if (d.inSeconds < 60) return l10n.momentAgo;
  if (d.inMinutes < 60) return l10n.minutesAgo(d.inMinutes);
  if (d.inHours < 24) return l10n.hoursAgo(d.inHours);
  return '${l10n.dayMonthNumeric(time.day, time.month.toString().padLeft(2, '0'))} ${time.hour}:${time.minute.toString().padLeft(2, '0')}';
}

class _SyncSection extends StatelessWidget {
  const _SyncSection();

  @override
  Widget build(BuildContext context) {
    final services = Services.of(context);
    final sync = services.sync;
    return ListenableBuilder(
      listenable: Listenable.merge([sync, services.connection]),
      builder: (context, _) {
        final p = sync.progress;
        final String status;
        if (sync.busy) {
          status = p.filesTotal > 0
              ? l10n.syncProgressLine(p.phase.label, p.filesDone + 1, p.filesTotal, '${p.current}')
              : p.phase.label;
        } else if (sync.state == SyncState.failed) {
          status = l10n.syncError('${sync.lastError}');
        } else if (sync.state == SyncState.waitingForWifi) {
          status = l10n.syncWaitingWifi;
        } else if (sync.lastSync != null) {
          status = l10n.syncLast(_ago(sync.lastSync!));
        } else {
          status = l10n.syncNever;
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              leading: Icon(Icons.sync, color: sync.state == SyncState.failed ? AppColors.warning : AppColors.accent),
              title: Text(l10n.syncTitle),
              subtitle: Text(status),
              trailing: sync.busy
                  ? const SizedBox(
                      width: AppSize.icon,
                      height: AppSize.icon,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  // An icon, not a text button: a long word there squeezed the title until it broke
                  // in the middle. Offline it is left out; the status says why.
                  : services.connection.isOnline
                  ? IconButton(tooltip: l10n.syncNow, icon: const Icon(Icons.refresh), onPressed: sync.syncNow)
                  : null,
            ),
            if (sync.busy && p.filesTotal > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.xs),
                child: LinearProgressIndicator(value: (p.filesDone + p.fileProgress) / p.filesTotal),
              ),
            StreamBuilder<int>(
              stream: services.db.watchOutboxCount(),
              builder: (context, snap) => (snap.data ?? 0) == 0
                  ? const SizedBox.shrink()
                  : ListTile(
                      leading: const Icon(Icons.outbox_outlined),
                      title: Text(l10n.syncPendingCount(snap.data!)),
                      subtitle: Text(l10n.syncPendingHint),
                    ),
            ),
            if (!sync.engine.sharedFolder) ...[
              const _SyncModeTile(),
              FutureBuilder<bool>(
                future: sync.wifiOnly(),
                builder: (context, snap) => SwitchListTile(
                  secondary: const Icon(Icons.wifi),
                  title: Text(l10n.wifiOnly),
                  subtitle: Text(l10n.wifiOnlyHint),
                  value: snap.data ?? true,
                  onChanged: snap.hasData ? sync.setWifiOnly : null,
                ),
              ),
            ],
            ListTile(
              leading: const Icon(Icons.history),
              title: Text(l10n.syncLog),
              subtitle: Text(l10n.syncLogHint),
              onTap: () =>
                  Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => const PageFrame(child: SyncLogScreen()))),
            ),
          ],
        );
      },
    );
  }
}

class _SyncModeTile extends StatelessWidget {
  const _SyncModeTile();

  static Future<(SyncMode, Set<String>)> _load(SyncEngine engine) async =>
      (await engine.mode(), await engine.selectedPlaylists());

  @override
  Widget build(BuildContext context) {
    final sync = Services.of(context).sync;
    return FutureBuilder<(SyncMode, Set<String>)>(
      future: _load(sync.engine),
      builder: (context, snap) {
        final mode = snap.data?.$1 ?? SyncMode.all;
        final count = snap.data?.$2.length ?? 0;
        return ListTile(
          leading: const Icon(Icons.download_for_offline_outlined),
          title: Text(l10n.whatToKeep),
          subtitle: Text(mode == SyncMode.all ? l10n.wholeLibrary : l10n.onlySelectedCount(count)),
          onTap: () => showDialog<void>(context: context, builder: (_) => _SyncModeDialog(mode, snap.data?.$2 ?? {})),
        );
      },
    );
  }
}

class _SyncModeDialog extends StatefulWidget {
  const _SyncModeDialog(this.mode, this.selected);

  final SyncMode mode;
  final Set<String> selected;

  @override
  State<_SyncModeDialog> createState() => _SyncModeDialogState();
}

class _SyncModeDialogState extends State<_SyncModeDialog> {
  late SyncMode _mode = widget.mode;
  late final Set<String> _selected = {...widget.selected};

  @override
  Widget build(BuildContext context) {
    final services = Services.of(context);
    return AlertDialog(
      title: Text(l10n.whatToKeep),
      content: SizedBox(
        width: 400,
        child: StreamBuilder<List<PlaylistRow>>(
          stream: services.db.watchPlaylists(),
          builder: (context, snap) {
            final playlists = snap.data ?? const [];
            return ListView(
              shrinkWrap: true,
              children: [
                RadioGroup<SyncMode>(
                  groupValue: _mode,
                  onChanged: (m) => setState(() => _mode = m!),
                  child: Column(
                    children: [
                      RadioListTile(value: SyncMode.all, title: Text(l10n.wholeLibrary)),
                      RadioListTile(
                        value: SyncMode.playlists,
                        title: Text(l10n.onlySelected),
                        subtitle: Text(l10n.onlySelectedHint),
                      ),
                    ],
                  ),
                ),
                if (_mode == SyncMode.playlists) ...[
                  const Divider(),
                  if (playlists.isEmpty)
                    Padding(padding: EdgeInsets.all(AppSpace.md), child: Text(l10n.noPlaylistsStage)),
                  for (final p in playlists)
                    CheckboxListTile(
                      value: _selected.contains(p.id),
                      title: Text(playlistName(p.id, p.name)),
                      onChanged: (on) => setState(() => on == true ? _selected.add(p.id) : _selected.remove(p.id)),
                    ),
                ],
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
        FilledButton(
          onPressed: () {
            services.sync.setMode(_mode, _selected);
            Navigator.pop(context);
          },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

class SyncLogScreen extends StatelessWidget {
  const SyncLogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final db = Services.of(context).db;
    return Scaffold(
      appBar: AppTopBar(title: Text(l10n.syncLog)),
      body: StreamBuilder<List<SyncLogEntry>>(
        stream: db.watchLog(limit: 200),
        builder: (context, snap) {
          final entries = snap.data;
          if (entries == null) return const SkeletonList(cover: false);
          if (entries.isEmpty) return EmptyState(icon: Icons.history_rounded, text: l10n.logEmpty);
          return ListView.builder(
            itemCount: entries.length,
            itemBuilder: (context, i) {
              final e = entries[i];
              final (icon, color) = switch (e.level) {
                'conflict' => (Icons.call_split, AppColors.warning),
                'error' => (Icons.error_outline, Theme.of(context).colorScheme.error),
                _ => (Icons.check_circle_outline, AppColors.accent),
              };
              return ListTile(
                leading: Icon(icon, color: color),
                title: Text(logText(e.message)),
                subtitle: Text(_ago(DateTime.fromMillisecondsSinceEpoch(e.atMs))),
              );
            },
          );
        },
      ),
    );
  }
}

/// yt-dlp and pytubefix on the server: versions, last update, update now.
class _ToolsTile extends StatefulWidget {
  const _ToolsTile();

  @override
  State<_ToolsTile> createState() => _ToolsTileState();
}

class _ToolsTileState extends State<_ToolsTile> {
  ToolsStatus? _status;
  bool _updating = false;
  bool _loading = false;
  ServerConnection? _connection;

  @override
  void initState() {
    super.initState();
    appLanguage.addListener(_onLanguage);
  }

  /// The server words the last update's summary, so it is asked again.
  void _onLanguage() => unawaited(_load());

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // This tab is built when the app starts, often before it reaches the server:
    // load the status once the connection comes up.
    final connection = Services.of(context).connection;
    if (connection != _connection) {
      _connection?.removeListener(_onConnection);
      _connection = connection..addListener(_onConnection);
      WidgetsBinding.instance.addPostFrameCallback((_) => _onConnection());
    }
  }

  @override
  void dispose() {
    _connection?.removeListener(_onConnection);
    appLanguage.removeListener(_onLanguage);
    super.dispose();
  }

  void _onConnection() {
    if (!mounted) return;
    if (_connection?.isOnline == true && _status == null) {
      _load();
    } else {
      setState(() {});
    }
  }

  Future<void> _load() async {
    final api = _connection?.api;
    if (api == null || _loading) return;
    _loading = true;
    try {
      final status = await api.toolsStatus();
      if (mounted) setState(() => _status = status);
    } on ApiException {
      // server offline or older: the tile just says so
    } finally {
      _loading = false;
    }
  }

  Future<void> _update() async {
    final api = Services.of(context).connection.api;
    if (api == null) return;
    setState(() => _updating = true);
    try {
      await api.updateTools();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.toolsUpdating)));
      }
      // pip takes a while; look again later
      await Future<void>.delayed(const Duration(seconds: 45));
      await _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
    if (mounted) setState(() => _updating = false);
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final String subtitle;
    if (status == null) {
      subtitle = _connection?.isOnline == true ? l10n.toolsChecking : l10n.toolsOffline;
    } else {
      final versions = status.versions.entries.map((e) => '${e.key} ${e.value ?? '?'}').join(', ');
      final when = status.lastCheckMs == null
          ? l10n.toolsNeverChecked
          : l10n.toolsCheckedAt(DateTime.fromMillisecondsSinceEpoch(status.lastCheckMs!).toString().substring(0, 16));
      final result = status.lastResult == null ? '' : '\n${status.lastResult}';
      subtitle = l10n.toolsSubtitle(versions, when, result);
    }
    return ListTile(
      leading: const Icon(Icons.build_circle_outlined),
      title: Text(l10n.toolsTitle),
      subtitle: Text(subtitle),
      isThreeLine: status != null,
      trailing: _updating
          ? const SizedBox(width: AppSize.icon, height: AppSize.icon, child: CircularProgressIndicator(strokeWidth: 2))
          : _connection?.isOnline == true
          ? IconButton(tooltip: l10n.update, icon: const Icon(Icons.system_update_alt), onPressed: _update)
          : null,
    );
  }
}
