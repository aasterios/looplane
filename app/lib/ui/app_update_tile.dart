import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../net/app_update.dart';
import '../net/server_api.dart';
import '../net/server_connection.dart';
import '../services.dart';
import 'theme.dart';
import '../l10n/l10n.dart';

/// Settings tile (Android): the installed version, the one on the server, and
/// "Zainstaluj" to download it over the home network and open the system installer.
class AppUpdateTile extends StatefulWidget {
  const AppUpdateTile({super.key});

  @override
  State<AppUpdateTile> createState() => _AppUpdateTileState();
}

class _AppUpdateTileState extends State<AppUpdateTile> with WidgetsBindingObserver {
  // One reminder per app start is enough.
  static bool _announced = false;

  ServerConnection? _connection;
  String? _current;
  AppRelease? _release;
  bool _checked = false;
  bool _checking = false;
  double? _progress; // non-null while downloading
  File? _waitingForPermission;
  /// Worded when shown, so it follows the language.
  Object? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppInstaller.currentVersion().then((v) {
      if (mounted) setState(() => _current = v);
    }).catchError((_) {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final connection = Services.of(context).connection;
    if (connection != _connection) {
      _connection?.removeListener(_onConnection);
      _connection = connection..addListener(_onConnection);
      WidgetsBinding.instance.addPostFrameCallback((_) => _onConnection());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connection?.removeListener(_onConnection);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the "install unknown apps" settings page: carry on if it was allowed.
    final apk = _waitingForPermission;
    if (state == AppLifecycleState.resumed && apk != null) {
      AppInstaller.canInstall().then((ok) {
        if (ok && mounted && _waitingForPermission == apk) {
          setState(() => _waitingForPermission = null);
          AppInstaller.install(apk);
        }
      });
    }
  }

  void _onConnection() {
    if (!mounted) return;
    if (_connection?.isOnline == true && !_checked) {
      _check();
    } else {
      setState(() {});
    }
  }

  bool get _hasNewer {
    final release = _release, current = _current;
    return release != null && current != null && compareVersions(release.version, current) > 0;
  }

  Future<void> _check() async {
    final api = _connection?.api;
    if (api == null || _checking) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final json = await api.androidRelease();
      _release = json == null ? null : AppRelease.fromJson(json);
      _checked = true;
      if (_hasNewer && !_announced) {
        _announced = true;
        scaffoldMessengerKey.currentState?.showSnackBar(SnackBar(
          content: Text(l10n.updateAvailable(_release!.version)),
        ));
      }
    } catch (e) {
      _error = e;
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _install() async {
    final api = _connection?.api;
    final release = _release;
    if (api == null || release == null || _progress != null) return;
    setState(() {
      _progress = 0;
      _error = null;
    });
    try {
      final apk = await AppInstaller.download(api, release, onProgress: (v) {
        if (mounted) setState(() => _progress = v);
      });
      if (!mounted) return;
      setState(() => _progress = null);
      if (await AppInstaller.canInstall()) {
        await AppInstaller.install(apk);
        return;
      }
      if (!mounted) return;
      final open = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.allowInstall),
          content: Text(l10n.allowInstallText),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.openSettings)),
          ],
        ),
      );
      if (open == true) {
        _waitingForPermission = apk;
        await AppInstaller.openInstallSettings();
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted && _progress != null) setState(() => _progress = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final online = _connection?.isOnline == true;
    final release = _release;
    final current = _current ?? '?';
    final progress = _progress;

    final String text;
    if (progress != null) {
      text = l10n.downloadingVersion(
        '${release?.version}',
        (release!.size / (1024 * 1024)).toStringAsFixed(0),
        '${(progress * 100).toStringAsFixed(0)}%',
      );
    } else if (_error != null) {
      text = l10n.installedWithError(current, friendlyError(_error!));
    } else if (!_checked) {
      text = online ? l10n.installedChecking(current) : l10n.installedWillCheck(current);
    } else if (release == null) {
      text = l10n.installedNoRelease(current);
    } else if (_hasNewer) {
      text = l10n.installedAndServer(current, release.version);
    } else {
      text = l10n.upToDate(current);
    }

    final Widget trailing;
    if (progress != null || _checking) {
      trailing = SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(strokeWidth: 2, value: progress == null || progress == 0 ? null : progress),
      );
    } else if (_hasNewer) {
      trailing = FilledButton(onPressed: online ? _install : null, child: Text(l10n.install));
    } else {
      trailing = TextButton(onPressed: online ? _check : null, child: Text(l10n.check));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: Icon(
            _hasNewer ? Icons.system_update : Icons.system_update_outlined,
            color: _hasNewer ? AppColors.accent : null,
          ),
          title: Text(l10n.appVersion),
          subtitle: Text(text),
          trailing: trailing,
        ),
        if (progress != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.sm),
            child: LinearProgressIndicator(value: progress == 0 ? null : progress, minHeight: 4),
          ),
      ],
    );
  }
}
