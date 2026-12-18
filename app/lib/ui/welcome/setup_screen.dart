import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../smooth_scroll.dart';

import '../../l10n/l10n.dart';
import '../theme.dart';
import 'welcome_screen.dart';

/// Typed into a terminal or a browser, so the same in every language.
const _installCommands = ['winget install Python.Python.3.13', 'winget install Gyan.FFmpeg'];
const _setupCommand = 'powershell -ExecutionPolicy Bypass -File setup.ps1';
const _healthAddress = 'http://localhost:5000/api/health';

typedef _Step = ({String title, String body, List<String> commands});
typedef _Part = ({IconData icon, String title, String lead, List<_Step> steps});

_Step _step(String title, String body, [List<String> commands = const []]) =>
    (title: title, body: body, commands: commands);

List<_Part> _parts() => [
      (
        icon: Icons.dns_rounded,
        title: l10n.tutorialSetupTitle,
        lead: l10n.setupLead,
        steps: [
          _step(l10n.setupUnpack, l10n.setupUnpackBody),
          _step(l10n.setupInstall, l10n.setupInstallBody, _installCommands),
          _step(l10n.setupRun, l10n.setupRunBody, const [_setupCommand]),
          _step(l10n.setupFirewall, l10n.setupFirewallBody),
          _step(l10n.setupCheck, l10n.setupCheckBody, const [_healthAddress]),
        ],
      ),
      (
        icon: Icons.phonelink_ring_rounded,
        title: l10n.tutorialConnectTitle,
        lead: l10n.connectLead,
        steps: [
          _step(l10n.connectWifi, l10n.connectWifiBody),
          _step(l10n.connectShow, l10n.connectShowBody),
          _step(l10n.connectScan, l10n.connectScanBody),
        ],
      ),
    ];

/// Setting up the server and connecting a phone, step by step. Every step has to be ticked
/// before going on, so none is skipped by accident. Shown on the first start, before the tour
/// of the app, and from Settings.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, this.onDone});

  /// Called by the last button on the first start. Without it (opened from Settings) the
  /// screen can be closed at any point.
  final VoidCallback? onDone;

  static Route<void> route() => MaterialPageRoute(builder: (_) => const SetupScreen());

  /// The key of step [step] of page [page], for tests.
  static Key stepKey(int page, int step) => ValueKey('setup step $page.$step');

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _controller = PageController();
  var _page = 0;

  /// (page, step) of everything ticked so far.
  final _ticked = <(int, int)>{};

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _done() => widget.onDone == null ? Navigator.of(context).pop() : widget.onDone!();

  void _go(int page) => _controller.animateToPage(
        page,
        duration: MediaQuery.disableAnimationsOf(context) ? const Duration(milliseconds: 1) : AppMotion.slow,
        curve: AppMotion.standard,
      );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final parts = _parts();
    final complete = [for (var i = 0; i < parts[_page].steps.length; i++) (_page, i)].every(_ticked.contains);
    final last = _page == parts.length - 1;
    return SmoothScroll(
      // the mouse wheel glides, as on every other page
      child: Scaffold(
      backgroundColor: AppColors.background,
      // the page's background goes on up under the bar with the close button
      extendBodyBehindAppBar: true,
      appBar: widget.onDone == null
          ? AppBar(leading: const CloseButton(), backgroundColor: Colors.transparent)
          : null,
      body: WelcomeBackdrop(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, 0),
                    child: _Progress(count: parts.length, page: _page),
                  ),
                  Expanded(
                    child: PageView(
                      controller: _controller,
                      // Only the buttons turn pages: a swipe would get past unticked steps.
                      physics: const NeverScrollableScrollPhysics(),
                      onPageChanged: (i) => setState(() => _page = i),
                      children: [for (var p = 0; p < parts.length; p++) _partView(context, p, parts[p])],
                    ),
                  ),
                  AnimatedSize(
                    duration: AppMotion.medium,
                    child: complete
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                            child: Text(l10n.tutorialTickHint, textAlign: TextAlign.center, style: text.bodySmall),
                          ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(AppSpace.md),
                    child: Row(
                      children: [
                        if (_page > 0) TextButton(onPressed: () => _go(_page - 1), child: Text(l10n.tutorialBack)),
                        const Spacer(),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                          onPressed: !complete ? null : (last ? _done : () => _go(_page + 1)),
                          icon: Icon(last ? Icons.check : Icons.arrow_forward),
                          iconAlignment: IconAlignment.end,
                          label: Text(
                            last ? (widget.onDone == null ? l10n.close : l10n.getStarted) : l10n.tutorialNext,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
    );
  }

  Widget _partView(BuildContext context, int p, _Part part) {
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.lg, AppSpace.md, AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: _Badge(part.icon)),
          const SizedBox(height: AppSpace.md),
          Text(part.title, textAlign: TextAlign.center, style: text.headlineSmall),
          const SizedBox(height: AppSpace.xs),
          Text(part.lead, textAlign: TextAlign.center, style: text.bodyMedium?.copyWith(color: AppColors.textMuted)),
          const SizedBox(height: AppSpace.lg),
          for (var i = 0; i < part.steps.length; i++)
            _StepRow(
              key: SetupScreen.stepKey(p, i),
              number: i + 1,
              step: part.steps[i],
              ticked: _ticked.contains((p, i)),
              last: i == part.steps.length - 1,
              onToggle: () => setState(() => _ticked.contains((p, i)) ? _ticked.remove((p, i)) : _ticked.add((p, i))),
            ),
        ],
      ),
    );
  }
}

/// One bar for each page, lit up to the page on show, and the page's number.
class _Progress extends StatelessWidget {
  const _Progress({required this.count, required this.page});

  final int count;
  final int page;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          for (var i = 0; i < count; i++)
            Expanded(
              child: AnimatedContainer(
                duration: AppMotion.slow,
                margin: const EdgeInsets.only(right: AppSpace.xs),
                height: 4,
                decoration: BoxDecoration(
                  color: i <= page ? AppColors.accent : AppColors.surface3,
                  borderRadius: AppRadius.pillAll,
                ),
              ),
            ),
          const SizedBox(width: AppSpace.xxs),
          Text('${page + 1} / $count', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: AppColors.textMuted)),
        ],
      );
}

/// The page's picture: its icon in a glowing circle.
class _Badge extends StatelessWidget {
  const _Badge(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.accent, AppColors.indigo],
          ),
          boxShadow: [BoxShadow(color: AppColors.accent.withValues(alpha: 0.3), blurRadius: 28, spreadRadius: 2)],
        ),
        child: Icon(icon, size: 34, color: AppColors.text),
      );
}

/// A numbered step on a line down the page; tapping it ticks it.
class _StepRow extends StatelessWidget {
  const _StepRow({
    super.key,
    required this.number,
    required this.step,
    required this.ticked,
    required this.last,
    required this.onToggle,
  });

  final int number;
  final _Step step;
  final bool ticked;
  final bool last;
  final VoidCallback onToggle;

  static const _dot = 32.0;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      checked: ticked,
      child: Stack(
        children: [
          if (!last)
            Positioned(
              left: AppSpace.xs + _dot / 2 - 1,
              top: AppSpace.xs + _dot + AppSpace.xxs,
              bottom: AppSpace.xxs,
              child: AnimatedContainer(
                duration: AppMotion.medium,
                width: 2,
                decoration: BoxDecoration(
                  color: ticked ? AppColors.accent : AppColors.outline,
                  borderRadius: AppRadius.pillAll,
                ),
              ),
            ),
          InkWell(
            borderRadius: AppRadius.mdAll,
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.xs, AppSpace.xs, AppSpace.xs, AppSpace.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _NumberDot(number: number, ticked: ticked, size: _dot),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: AppSpace.xxs),
                        Text(step.title, style: text.titleMedium),
                        const SizedBox(height: AppSpace.xxs),
                        Text(step.body, style: text.bodyMedium?.copyWith(color: AppColors.textMuted)),
                        for (final command in step.commands) _Command(command),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NumberDot extends StatelessWidget {
  const _NumberDot({required this.number, required this.ticked, required this.size});

  final int number;
  final bool ticked;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: AppMotion.medium,
        curve: AppMotion.standard,
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: ticked ? AppColors.accent : AppColors.surface1,
          border: Border.all(color: ticked ? AppColors.accent : AppColors.outlineStrong, width: 1.5),
        ),
        child: AnimatedSwitcher(
          duration: AppMotion.fast,
          transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
          child: ticked
              ? Icon(Icons.check, key: ValueKey(true), size: 18, color: AppColors.onAccent)
              : Text(
                  '$number',
                  key: const ValueKey(false),
                  style: Theme.of(context).textTheme.labelLarge,
                ),
        ),
      );
}

/// A line to type, with a button that copies it.
class _Command extends StatefulWidget {
  const _Command(this.command);

  final String command;

  @override
  State<_Command> createState() => _CommandState();
}

class _CommandState extends State<_Command> {
  var _copied = false;
  Timer? _reset;

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }

  void _copy() {
    unawaited(Clipboard.setData(ClipboardData(text: widget.command)));
    _reset?.cancel();
    setState(() => _copied = true);
    _reset = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    const mono = TextStyle(fontFamily: 'monospace', fontSize: 13, height: 1.4, color: AppColors.text);
    return Container(
      margin: const EdgeInsets.only(top: AppSpace.xs),
      padding: const EdgeInsets.only(left: AppSpace.sm),
      decoration: BoxDecoration(
        color: const Color(0xFF05050C),
        borderRadius: AppRadius.smAll,
        border: Border.all(color: AppColors.outline),
      ),
      child: Row(
        children: [
          Text('›', style: mono.copyWith(color: AppColors.accent, fontWeight: FontWeight.w700)),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: SelectableText(widget.command, style: mono)),
          IconButton(
            tooltip: _copied ? l10n.tutorialCopied : l10n.tutorialCopy,
            onPressed: _copy,
            icon: AnimatedSwitcher(
              duration: AppMotion.fast,
              child: _copied
                  ? Icon(Icons.check, key: ValueKey(true), size: 18, color: AppColors.accent)
                  : const Icon(Icons.copy, key: ValueKey(false), size: 18),
            ),
          ),
        ],
      ),
    );
  }
}
