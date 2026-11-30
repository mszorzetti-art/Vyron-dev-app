import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/state/vyron_state_notifier.dart';
import '../../core/i18n/translate.dart';
import '../../core/theme/vyron_colors.dart';
import '../../core/widgets/vyron_ui.dart';
import '../../domain/models/vyron_enums.dart';
import '../../domain/rules/vyron_rules.dart';

enum SystemControlModalMode { halt, resume }

/// Stage 1 safety control for STOP ALL: requires a continuous press-and-hold
/// (~1.1s) so accidental single taps can never halt operations.
class VyronStopAllHoldButton extends StatefulWidget {
  const VyronStopAllHoldButton({
    super.key,
    required this.label,
    required this.holdingLabel,
    required this.onHoldCompleted,
    this.holdDuration = const Duration(milliseconds: 1100),
    this.compact = false,
    this.expanded = true,
  });

  final String label;
  final String holdingLabel;
  final VoidCallback onHoldCompleted;
  final Duration holdDuration;
  final bool compact;
  final bool expanded;

  @override
  State<VyronStopAllHoldButton> createState() => _VyronStopAllHoldButtonState();
}

class _VyronStopAllHoldButtonState extends State<VyronStopAllHoldButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  int? _activePointer;
  Offset? _downPosition;
  bool _isHolding = false;
  bool _completedThisPress = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.holdDuration)
      ..addStatusListener(_handleAnimationStatus);
  }

  @override
  void didUpdateWidget(covariant VyronStopAllHoldButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.holdDuration != widget.holdDuration) {
      _controller.duration = widget.holdDuration;
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleAnimationStatus);
    _controller.dispose();
    super.dispose();
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed &&
        _isHolding &&
        !_completedThisPress) {
      _completedThisPress = true;
      _isHolding = false;
      _activePointer = null;
      _downPosition = null;
      unawaited(HapticFeedback.mediumImpact());
      _controller.reset();
      if (mounted) {
        setState(() {});
        widget.onHoldCompleted();
      }
    }
  }

  void _startHold(PointerDownEvent event) {
    if (_activePointer != null) return;
    _activePointer = event.pointer;
    _downPosition = event.position;
    _completedThisPress = false;
    setState(() => _isHolding = true);
    _controller.forward(from: 0);
  }

  void _cancelHold() {
    if (!_isHolding && _controller.value == 0) {
      _activePointer = null;
      _downPosition = null;
      return;
    }
    _activePointer = null;
    _downPosition = null;
    setState(() => _isHolding = false);
    _controller.stop();
    _controller.animateBack(
      0,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final crimsonFill = isDark
        ? VyronColors.crimson
        : VyronColors.crimsonLightButton;
    final textColor = isDark
        ? VyronColors.crimsonDarkText
        : VyronColors.crimsonLightText;
    final height = widget.compact ? 40.0 : 48.0;

    return Semantics(
      button: true,
      label: widget.label,
      hint: widget.holdingLabel,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _startHold,
        onPointerMove: (event) {
          if (event.pointer != _activePointer || _downPosition == null) return;
          if ((event.position - _downPosition!).distance > 18) {
            _cancelHold();
          }
        },
        onPointerUp: (event) {
          if (event.pointer == _activePointer) {
            _cancelHold();
          }
        },
        onPointerCancel: (event) {
          if (event.pointer == _activePointer) {
            _cancelHold();
          }
        },
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final progress = _controller.value;
            final activeTextColor = progress > 0.45 ? Colors.white : textColor;
            return Container(
              width: widget.expanded ? double.infinity : null,
              height: height,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: VyronColors.crimson.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: VyronColors.crimson.withValues(
                    alpha: _isHolding ? 0.85 : 0.45,
                  ),
                ),
              ),
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  Positioned.fill(
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: progress.clamp(0.0, 1.0),
                      child: ColoredBox(color: crimsonFill),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: widget.compact ? 10 : 14,
                    ),
                    child: Row(
                      mainAxisSize: widget.expanded
                          ? MainAxisSize.max
                          : MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.pause_circle_outline,
                          size: widget.compact ? 16 : 18,
                          color: activeTextColor,
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            _isHolding ? widget.holdingLabel : widget.label,
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                            style: TextStyle(
                              fontFamily: VyronTypography.sans,
                              fontSize: widget.compact ? 12 : 13,
                              fontWeight: FontWeight.w600,
                              color: activeTextColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

Future<void> showSystemControlModal({
  required BuildContext context,
  required SystemControlModalMode mode,
  required UiLanguage language,
  required String initialActor,
}) {
  return showVyronModalDialog<void>(
    context: context,
    language: language,
    title: translate(
      language,
      mode == SystemControlModalMode.halt
          ? 'controls.modal.haltTitle'
          : 'controls.modal.resumeTitle',
    ),
    subtitle: translate(
      language,
      mode == SystemControlModalMode.halt
          ? 'controls.modal.haltSubtitle'
          : 'controls.modal.resumeSubtitle',
    ),
    builder: (_) =>
        _SystemControlModalBody(mode: mode, initialActor: initialActor),
  );
}

enum _HaltReasonPreset { maintenance, anomaly, strategy, other }

class _SystemControlModalBody extends ConsumerStatefulWidget {
  const _SystemControlModalBody({
    required this.mode,
    required this.initialActor,
  });

  final SystemControlModalMode mode;
  final String initialActor;

  @override
  ConsumerState<_SystemControlModalBody> createState() =>
      _SystemControlModalBodyState();
}

class _SystemControlModalBodyState
    extends ConsumerState<_SystemControlModalBody> {
  late final TextEditingController _actorController;
  final TextEditingController _reasonController = TextEditingController();
  _HaltReasonPreset? _selectedPreset;
  int _haltStep = 0; // 0 = Stage 2 (Impact & Reason), 1 = Stage 3 (Final Confirm)
  bool _editingActor = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _actorController = TextEditingController(text: widget.initialActor);
  }

  @override
  void dispose() {
    _actorController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  String _presetLabel(UiLanguage lang, _HaltReasonPreset preset) {
    return switch (preset) {
      _HaltReasonPreset.maintenance => translate(
        lang,
        'controls.modal.presetMaintenance',
      ),
      _HaltReasonPreset.anomaly => translate(
        lang,
        'controls.modal.presetAnomaly',
      ),
      _HaltReasonPreset.strategy => translate(
        lang,
        'controls.modal.presetStrategy',
      ),
      _HaltReasonPreset.other => translate(
        lang,
        'controls.modal.presetOther',
      ),
    };
  }

  String _resolvedHaltReason(UiLanguage lang) {
    final note = _reasonController.text.trim();
    final preset = _selectedPreset;
    if (preset == null) return note;
    if (preset == _HaltReasonPreset.other) return note;
    final label = _presetLabel(lang, preset);
    return note.isEmpty ? label : '$label — $note';
  }

  void _advanceToFinalConfirmation(UiLanguage lang) {
    final actor = _actorController.text.trim();
    final reason = _resolvedHaltReason(lang);
    if (actor.isEmpty || reason.isEmpty) {
      setState(() {
        _error = translate(lang, 'controls.modal.missingReasonOrPreset');
      });
      return;
    }
    setState(() {
      _error = '';
      _haltStep = 1;
    });
  }

  void _submitHalt() {
    final domain = ref.read(vyronStateProvider).domain;
    final lang = domain.settings.uiLanguage;
    final actor = _actorController.text.trim();
    final reason = _resolvedHaltReason(lang);

    if (actor.isEmpty || reason.isEmpty) {
      setState(() {
        _error = translate(lang, 'controls.modal.missingReasonOrPreset');
        _haltStep = 0;
      });
      return;
    }

    ref.read(vyronStateProvider.notifier).haltSystemControl(actor, reason);
    Navigator.of(context).pop();
  }

  void _submitResume() {
    final domain = ref.read(vyronStateProvider).domain;
    final lang = domain.settings.uiLanguage;
    final actor = _actorController.text.trim();
    final reason = _reasonController.text.trim();

    if (actor.isEmpty || reason.isEmpty) {
      setState(() {
        _error = translate(lang, 'controls.modal.missingFields');
      });
      return;
    }

    final res = ref
        .read(vyronStateProvider.notifier)
        .resumeSystemControl(actor, reason);
    if (!res.ok) {
      setState(() {
        _error =
            res.reason ??
            translate(lang, 'controls.modal.resumeBlockedDefault');
      });
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(vyronStateProvider);
    final lang = appState.domain.settings.uiLanguage;
    final palette = context.vyronColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (widget.mode == SystemControlModalMode.halt) {
      return _buildHaltWizard(context, lang, palette, isDark);
    }

    final resumeGate = canResumeSystemControl(
      appState.domain.jobRuns,
      language: lang,
    );
    final resumeBlocked = !resumeGate.allowed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (resumeBlocked) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: VyronColors.amber.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: VyronColors.amber.withValues(alpha: 0.4),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  translate(lang, 'controls.modal.orphanWarningTitle'),
                  style: TextStyle(
                    fontFamily: VyronTypography.sans,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? VyronColors.amberDarkText
                        : VyronColors.amberLightText,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  resumeGate.reason ?? '',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: palette.textPrimary),
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: () {
                    ref.read(vyronStateProvider.notifier).reconcileJobsDemo();
                    setState(() {
                      _error = '';
                    });
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: VyronColors.amber,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  child: Text(translate(lang, 'controls.modal.reconcileNow')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        Text(
          translate(lang, 'controls.modal.actorLabel'),
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: palette.textPrimary),
        ),
        const SizedBox(height: 6),
        TextField(
          key: const Key('vyron-control-actor'),
          controller: _actorController,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 14),
        Text(
          translate(lang, 'controls.modal.reasonLabel'),
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: palette.textPrimary),
        ),
        const SizedBox(height: 6),
        TextField(
          key: const Key('vyron-control-reason'),
          controller: _reasonController,
          maxLines: 2,
          onChanged: (_) {
            if (_error.isNotEmpty) {
              setState(() => _error = '');
            }
          },
          decoration: InputDecoration(
            hintText: translate(lang, 'controls.modal.resumePlaceholder'),
          ),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        if (_error.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            _error,
            style: TextStyle(
              fontFamily: VyronTypography.sans,
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: isDark
                  ? VyronColors.crimsonDarkText
                  : VyronColors.crimsonLightText,
            ),
          ),
        ],
        const SizedBox(height: 18),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 10,
          runSpacing: 8,
          children: [
            OutlinedButton(
              key: const Key('vyron-control-cancel'),
              onPressed: () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 44),
                side: BorderSide(color: palette.border),
                foregroundColor: palette.textPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(translate(lang, 'common.cancel')),
            ),
            ElevatedButton(
              key: const Key('vyron-control-confirm'),
              onPressed: resumeBlocked ? null : _submitResume,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(0, 44),
                backgroundColor: VyronColors.electricCobalt,
                foregroundColor: Colors.white,
              ),
              child: Text(translate(lang, 'controls.modal.confirmResume')),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHaltWizard(
    BuildContext context,
    UiLanguage lang,
    VyronPaletteExtension palette,
    bool isDark,
  ) {
    final crimsonText = isDark
        ? VyronColors.crimsonDarkText
        : VyronColors.crimsonLightText;
    final crimsonBtn = isDark
        ? VyronColors.crimson
        : VyronColors.crimsonLightButton;
    final actorName = _actorController.text.trim().isEmpty
        ? translate(lang, 'common.owner')
        : _actorController.text.trim();

    if (_haltStep == 1) {
      final resolvedReason = _resolvedHaltReason(lang);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              VyronToneBadge(
                label: translate(lang, 'controls.modal.step3Badge'),
                tone: VyronMetricTone.crimson,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: VyronColors.crimson.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: VyronColors.crimson.withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  translate(lang, 'controls.modal.finalSummaryTitle'),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: crimsonText,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 8),
                _HaltImpactItem(
                  text: translate(lang, 'controls.modal.impactRoutines'),
                ),
                _HaltImpactItem(
                  text: translate(lang, 'controls.modal.impactContent'),
                ),
                _HaltImpactItem(
                  text: translate(lang, 'controls.modal.impactSync'),
                ),
                const SizedBox(height: 10),
                Divider(height: 1, color: palette.panelBorder),
                const SizedBox(height: 10),
                Text(
                  '${translate(lang, 'controls.modal.actorSummary')}: $actorName',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${translate(lang, 'controls.modal.reasonSummary')}: $resolvedReason',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            translate(lang, 'controls.modal.finalReassurance'),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: palette.textMuted,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 10,
            runSpacing: 8,
            children: [
              OutlinedButton(
                key: const Key('vyron-control-back'),
                onPressed: () => setState(() => _haltStep = 0),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  side: BorderSide(color: palette.border),
                  foregroundColor: palette.textPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(translate(lang, 'common.back')),
              ),
              OutlinedButton(
                key: const Key('vyron-control-cancel'),
                onPressed: () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  side: BorderSide(color: palette.border),
                  foregroundColor: palette.textPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(translate(lang, 'common.cancel')),
              ),
              ElevatedButton(
                key: const Key('vyron-control-confirm'),
                onPressed: _submitHalt,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  backgroundColor: crimsonBtn,
                  foregroundColor: Colors.white,
                ),
                child: Text(translate(lang, 'controls.modal.confirmHalt')),
              ),
            ],
          ),
        ],
      );
    }

    final presets = <_HaltReasonPreset, Key>{
      _HaltReasonPreset.maintenance: const Key('vyron-halt-preset-maintenance'),
      _HaltReasonPreset.anomaly: const Key('vyron-halt-preset-anomaly'),
      _HaltReasonPreset.strategy: const Key('vyron-halt-preset-strategy'),
      _HaltReasonPreset.other: const Key('vyron-halt-preset-other'),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            VyronToneBadge(
              label: translate(lang, 'controls.modal.step2Badge'),
              tone: VyronMetricTone.amber,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: palette.surfaceAlt.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: palette.panelBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                translate(lang, 'controls.modal.impactTitle'),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 6),
              _HaltImpactItem(
                text: translate(lang, 'controls.modal.impactRoutines'),
              ),
              _HaltImpactItem(
                text: translate(lang, 'controls.modal.impactContent'),
              ),
              _HaltImpactItem(
                text: translate(lang, 'controls.modal.impactSync'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                '${translate(lang, 'controls.modal.actorSummary')}: $actorName',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.textMuted,
                ),
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _editingActor = !_editingActor),
              child: Text(
                translate(
                  lang,
                  _editingActor ? 'common.done' : 'controls.modal.changeActor',
                ),
              ),
            ),
          ],
        ),
        if (_editingActor) ...[
          const SizedBox(height: 6),
          TextField(
            key: const Key('vyron-control-actor'),
            controller: _actorController,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
        const SizedBox(height: 10),
        Text(
          translate(lang, 'controls.modal.chooseReasonTitle'),
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: palette.textPrimary),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in presets.entries)
              InkWell(
                key: entry.value,
                onTap: () {
                  setState(() {
                    _selectedPreset = entry.key;
                    _error = '';
                  });
                },
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: _selectedPreset == entry.key
                        ? VyronColors.electricCobalt.withValues(alpha: 0.14)
                        : palette.surfaceAlt.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _selectedPreset == entry.key
                          ? VyronColors.electricCobalt
                          : palette.panelBorder,
                    ),
                  ),
                  child: Text(
                    _presetLabel(lang, entry.key),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: _selectedPreset == entry.key
                          ? palette.cobaltText
                          : palette.textPrimary,
                      fontWeight: _selectedPreset == entry.key
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          translate(lang, 'controls.modal.reasonOptionalLabel'),
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: palette.textMuted),
        ),
        const SizedBox(height: 6),
        TextField(
          key: const Key('vyron-control-reason'),
          controller: _reasonController,
          maxLines: 2,
          onChanged: (_) {
            if (_error.isNotEmpty) {
              setState(() => _error = '');
            }
          },
          decoration: InputDecoration(
            hintText: translate(lang, 'controls.modal.haltPlaceholder'),
          ),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        if (_error.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            _error,
            style: TextStyle(
              fontFamily: VyronTypography.sans,
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: crimsonText,
            ),
          ),
        ],
        const SizedBox(height: 18),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 10,
          runSpacing: 8,
          children: [
            OutlinedButton(
              key: const Key('vyron-control-cancel'),
              onPressed: () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 44),
                side: BorderSide(color: palette.border),
                foregroundColor: palette.textPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(translate(lang, 'common.cancel')),
            ),
            ElevatedButton(
              key: const Key('vyron-control-continue'),
              onPressed: () => _advanceToFinalConfirmation(lang),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(0, 44),
                backgroundColor: crimsonBtn,
                foregroundColor: Colors.white,
              ),
              child: Text(translate(lang, 'common.continue')),
            ),
          ],
        ),
      ],
    );
  }
}

class _HaltImpactItem extends StatelessWidget {
  const _HaltImpactItem({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Icon(
              Icons.pause_circle_outline_rounded,
              size: 13,
              color: palette.textMuted,
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: palette.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
