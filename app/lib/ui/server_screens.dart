import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../net/server_api.dart';
import '../net/server_connection.dart';
import '../services.dart';
import 'list_parts.dart';
import 'theme.dart';
import '../l10n/l10n.dart';
import 'top_bar.dart';

/// Connect this device to the home server: scan the QR code shown by the PC,
/// or type the address and token.
class ServerSetupScreen extends StatefulWidget {
  const ServerSetupScreen({super.key});

  static Route<void> route() => MaterialPageRoute(builder: (_) => const PageFrame(child: ServerSetupScreen()));

  @override
  State<ServerSetupScreen> createState() => _ServerSetupScreenState();
}

class _ServerSetupScreenState extends State<ServerSetupScreen> {
  final _url = TextEditingController();
  List<String> _alternatives = const [];
  final _token = TextEditingController();
  bool _busy = false;
  bool _showToken = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final connection = Services.of(context).connection;
      _url.text = connection.url ?? '';
    });
  }

  @override
  void dispose() {
    _url.dispose();
    _token.dispose();
    super.dispose();
  }

  Future<void> _connect(String url, String token) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final services = Services.of(context);
    final error = await services.connection.pair(url, token, alternatives: _alternatives);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.serverConnected)));
      Navigator.of(context).pop();
    }
  }

  Future<void> _scan() async {
    final code = await Navigator.of(context).push<PairingCode>(MaterialPageRoute(builder: (_) => const QrScanScreen()));
    if (code == null || !mounted) return;
    _url.text = code.url;
    _token.text = code.token;
    _alternatives = code.alternatives;
    await _connect(code.url, code.token);
    _alternatives = const [];
  }

  Future<void> _connectLocal() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final ok = await Services.of(context).connection.connectToLocalServer();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = ok ? null : l10n.noServerOnThisPc;
    });
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppTopBar(title: Text(l10n.connectToServer)),
      body: Center(
        child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: ListView(
        padding: EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.endOf(context, AppSpace.lg)),
        children: [
          const Center(
            child: AppMark(size: 72),
          ),
          const SizedBox(height: AppSpace.lg),
          if (Platform.isAndroid) ...[
            Text(l10n.scanInstructions,
                style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: AppSpace.md),
            FilledButton.icon(
              onPressed: _busy ? null : _scan,
              icon: const Icon(Icons.qr_code_scanner),
              label: Text(l10n.scanQr),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            ),
            const SizedBox(height: AppSpace.xl),
            Text(l10n.orTypeManually, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpace.sm),
          ],
          if (Platform.isWindows) ...[
            FilledButton.icon(
              onPressed: _busy ? null : _connectLocal,
              icon: const Icon(Icons.computer),
              label: Text(l10n.connectLocal),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            ),
            const SizedBox(height: AppSpace.xl),
            Text(l10n.orTypeManually, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpace.sm),
          ],
          TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              labelText: l10n.serverAddress,
              hintText: l10n.addressExample,
              prefixIcon: Icon(Icons.dns_outlined),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          TextField(
            controller: _token,
            obscureText: !_showToken,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: 'Token',
              prefixIcon: const Icon(Icons.key_outlined),
              suffixIcon: IconButton(
                tooltip: _showToken ? l10n.hide : l10n.show,
                icon: Icon(_showToken ? Icons.visibility_off : Icons.visibility),
                onPressed: () => setState(() => _showToken = !_showToken),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.md),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          OutlinedButton(
            onPressed: _busy ? null : () => _connect(_url.text, _token.text),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            child: _busy
                ? const SizedBox(width: AppSize.iconSm, height: AppSize.iconSm, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(l10n.connect),
          ),
        ],
      ),
      ),
      ),
    );
  }
}

/// Camera view that returns the first Looplane pairing code it sees.
class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key});

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  final _controller = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _done = false;
  String? _hint;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    for (final barcode in capture.barcodes) {
      final code = PairingCode.parse(barcode.rawValue ?? '');
      if (code != null) {
        _done = true;
        Navigator.of(context).pop(code);
        return;
      }
    }
    setState(() => _hint = l10n.notLooplaneCode);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppTopBar(title: Text(l10n.scanFromComputer)),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.lg),
                child: Text(
                  error.errorCode == MobileScannerErrorCode.permissionDenied
                      ? l10n.noCameraAccess
                      : l10n.cameraError(error.errorDetails?.message ?? error.errorCode.name),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
          // Viewfinder: where to hold the code.
          IgnorePointer(
            child: Center(
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  borderRadius: AppRadius.xlAll,
                  border: Border.all(color: AppColors.accent, width: 3),
                ),
              ),
            ),
          ),
          if (_hint != null)
            Positioned(
              left: AppSpace.lg,
              right: AppSpace.lg,
              bottom: AppSpace.xl,
              child: Center(
                child: Material(
                  color: AppColors.surface3,
                  borderRadius: AppRadius.pillAll,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.sm),
                    child: Text(_hint!, textAlign: TextAlign.center),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// On the PC: a QR code the phone scans to pair, plus the same data as text.
class PairPhoneDialog extends StatefulWidget {
  const PairPhoneDialog({super.key});

  @override
  State<PairPhoneDialog> createState() => _PairPhoneDialogState();
}

class _PairPhoneDialogState extends State<PairPhoneDialog> {
  late final Future<List<String>> _addresses = Services.of(context).connection.addressesForPhone();
  bool _showToken = false;

  @override
  Widget build(BuildContext context) {
    final token = Services.of(context).connection.token;
    return AlertDialog(
      title: Text(l10n.pairPhone),
      content: SizedBox(
        width: 360,
        child: FutureBuilder<List<String>>(
          future: _addresses,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const SizedBox(height: 200, child: Center(child: CircularProgressIndicator()));
            }
            final all = snapshot.data ?? const <String>[];
            final address = all.firstOrNull;
            if (address == null || token == null) {
              return Text(l10n.noLanAddress);
            }
            final away = all.skip(1).toList();
            final code = PairingCode(address, token, alternatives: away).encode();
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.onPhoneDo),
                const SizedBox(height: AppSpace.md),
                Center(
                  child: Container(
                    decoration: const BoxDecoration(color: AppColors.qrBackground, borderRadius: AppRadius.lgAll),
                    padding: const EdgeInsets.all(AppSpace.md),
                    child: QrImageView(data: code, size: 224, backgroundColor: AppColors.qrBackground),
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                SelectableText(isTailscaleAddress(Uri.parse(address).host)
                    ? l10n.tailscaleAddress(address)
                    : l10n.homeAddress(address)),
                if (away.isNotEmpty) SelectableText(l10n.awayAddress(away.join(', '))),
                if (away.isEmpty && !isTailscaleAddress(Uri.parse(address).host))
                  Text(l10n.noAwayAccess,
                      style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: AppSpace.xxs),
                Row(
                  children: [
                    Expanded(
                      child: SelectableText(_showToken ? 'Token: $token' : 'Token: ••••••••••••',
                          maxLines: 2, style: Theme.of(context).textTheme.bodyMedium),
                    ),
                    IconButton(
                      tooltip: _showToken ? l10n.hideToken : l10n.showToken,
                      icon: Icon(_showToken ? Icons.visibility_off : Icons.visibility, size: AppSize.iconSm),
                      onPressed: () => setState(() => _showToken = !_showToken),
                    ),
                    IconButton(
                      tooltip: l10n.copyToken,
                      icon: const Icon(Icons.copy, size: AppSize.iconSm),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: token));
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(l10n.tokenCopied)));
                      },
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.xs),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.shield_outlined, size: 18, color: AppColors.caution),
                    const SizedBox(width: AppSpace.xs),
                    Expanded(
                      child: Text(l10n.qrWarning,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.caution)),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.close))],
    );
  }
}
