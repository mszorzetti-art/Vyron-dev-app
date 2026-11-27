import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../i18n/translate.dart';
import '../theme/vyron_colors.dart';
import '../../domain/models/vyron_enums.dart';

enum VyronMetricTone { neutral, cobalt, emerald, amber, crimson }

/// Cabeçalho padrão de módulo (título, subtítulo e ações adaptativas).
class VyronPageHeader extends StatelessWidget {
  const VyronPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.panelBorder)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 680;
          final titleBlock = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(fontSize: isWide ? 24 : 20, letterSpacing: -0.4),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Text(
                    subtitle!,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: palette.textMuted, height: 1.45),
                  ),
                ),
              ],
            ],
          );

          if (actions.isEmpty) {
            return titleBlock;
          }

          if (isWide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: titleBlock),
                const SizedBox(width: 16),
                Flexible(
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: actions,
                  ),
                ),
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              titleBlock,
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: actions),
            ],
          );
        },
      ),
    );
  }
}

enum VyronPanelPadding { none, sm, md, lg }

/// Painel arquitetônico Vyron com borda de 1px e cantos de 12px.
class VyronSurfacePanel extends StatelessWidget {
  const VyronSurfacePanel({
    super.key,
    required this.child,
    this.padding = VyronPanelPadding.md,
    this.borderColor,
    this.backgroundColor,
  });

  final Widget child;
  final VyronPanelPadding padding;
  final Color? borderColor;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    final edgeInsets = switch (padding) {
      VyronPanelPadding.none => EdgeInsets.zero,
      VyronPanelPadding.sm => const EdgeInsets.all(14),
      VyronPanelPadding.md => const EdgeInsets.all(16),
      VyronPanelPadding.lg => const EdgeInsets.all(20),
    };

    return Container(
      width: double.infinity,
      padding: edgeInsets,
      decoration: BoxDecoration(
        color: backgroundColor ?? palette.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor ?? palette.panelBorder),
      ),
      child: child,
    );
  }
}

/// Bloco de KPI com algarismos tabulares em JetBrains Mono e navegação opcional.
class VyronMetricBlock extends StatelessWidget {
  const VyronMetricBlock({
    super.key,
    required this.label,
    required this.value,
    this.helper,
    this.badge,
    this.tone = VyronMetricTone.neutral,
    this.onTap,
  });

  final String label;
  final String value;
  final String? helper;
  final String? badge;
  final VyronMetricTone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final valueColor = switch (tone) {
      VyronMetricTone.neutral => palette.textPrimary,
      VyronMetricTone.cobalt =>
        isDark ? VyronColors.cobaltMetricDark : VyronColors.electricCobalt,
      VyronMetricTone.emerald =>
        isDark ? VyronColors.emeraldDarkText : VyronColors.emeraldLightText,
      VyronMetricTone.amber =>
        isDark ? VyronColors.amberDarkText : VyronColors.amberLightText,
      VyronMetricTone.crimson =>
        isDark ? VyronColors.crimsonDarkText : VyronColors.crimsonLightText,
    };

    final accentBarColor = switch (tone) {
      VyronMetricTone.neutral => palette.panelBorder,
      VyronMetricTone.cobalt => VyronColors.electricCobalt.withValues(
        alpha: 0.7,
      ),
      VyronMetricTone.emerald => VyronColors.emerald.withValues(alpha: 0.7),
      VyronMetricTone.amber => VyronColors.amber.withValues(alpha: 0.7),
      VyronMetricTone.crimson => VyronColors.crimson.withValues(alpha: 0.7),
    };

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(height: 2, color: accentBarColor),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontFamily: VyronTypography.sans,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: palette.textMuted,
                        height: 1.35,
                      ),
                    ),
                  ),
                  if (badge != null && badge!.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    VyronToneBadge(label: badge!, tone: tone, monospace: true),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Text(
                value,
                style: TextStyle(
                  fontFamily: VyronTypography.mono,
                  fontSize: 21,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.4,
                  color: valueColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (helper != null && helper!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  helper!,
                  style: TextStyle(
                    fontFamily: VyronTypography.sans,
                    fontSize: 12,
                    color: palette.textMuted,
                    height: 1.35,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );

    return Material(
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: palette.panelBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap != null
          ? InkWell(
              onTap: onTap,
              hoverColor: VyronColors.electricCobalt.withValues(alpha: 0.05),
              child: body,
            )
          : body,
    );
  }
}

/// Rótulo semântico com ícone + texto equivalente ao `StatusLabel` do React.
class VyronStatusLabel extends StatelessWidget {
  const VyronStatusLabel({super.key, required this.status, this.statusKey});

  final String status;
  final String? statusKey;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final s = (statusKey ?? status).toLowerCase();

    var icon = Icons.schedule_rounded;
    var color = palette.textMuted;

    if (s.contains('approved') ||
        s.contains('aprovado') ||
        s.contains('published') ||
        s.contains('publicado') ||
        s.contains('received') ||
        s.contains('recebido') ||
        s.contains('active') ||
        s.contains('ativo') ||
        s.contains('success') ||
        s.contains('succeeded') ||
        s.contains('concluído') ||
        s.contains('mitigado') ||
        s.contains('mitigated') ||
        s.contains('configurado') ||
        s.contains('configured') ||
        s.contains('pronto') ||
        s.contains('ready')) {
      icon = Icons.check_circle_outline_rounded;
      color = isDark
          ? VyronColors.emeraldDarkText
          : VyronColors.emeraldLightText;
    } else if (s.contains('running') || s.contains('em execução')) {
      icon = Icons.play_circle_outline_rounded;
      color = isDark
          ? VyronColors.cobaltMetricDark
          : VyronColors.electricCobalt;
    } else if (s.contains('confirmed') ||
        s.contains('confirmado') ||
        s.contains('in review') ||
        s.contains('em revisão') ||
        s.contains('waiting') ||
        s.contains('aguardando') ||
        s.contains('atenção') ||
        s.contains('attention') ||
        s.contains('pendente') ||
        s.contains('pending') ||
        s.contains('infraestrutura') ||
        s.contains('infrastructure') ||
        s.contains('candidate') ||
        s.contains('candidato') ||
        s.contains('unknown') ||
        s.contains('desconhecido') ||
        s.contains('aberto') ||
        s == 'open') {
      icon = Icons.schedule_rounded;
      color = isDark ? VyronColors.amberDarkText : VyronColors.amberLightText;
    } else if (s.contains('paused') ||
        s.contains('pausado') ||
        s.contains('idle') ||
        s.contains('em espera') ||
        s.contains('brief') ||
        s.contains('content plan') ||
        s.contains('planejamento') ||
        s.contains('draft') ||
        s.contains('rascunho') ||
        s.contains('not_applicable') ||
        s == 'n/a' ||
        s.contains('desativado') ||
        s.contains('disabled')) {
      icon = Icons.pause_circle_outline_rounded;
      color = palette.textMuted;
    } else if (s.contains('archived') || s.contains('arquivado')) {
      icon = Icons.inventory_2_outlined;
      color = palette.textMuted;
    } else if (s.contains('rejected') ||
        s.contains('rejeitado') ||
        s.contains('error') ||
        s.contains('falh') ||
        s.contains('failed') ||
        s.contains('halted') ||
        s.contains('interrompido') ||
        s.contains('parado') ||
        s.contains('blocked') ||
        s.contains('bloqueado') ||
        s.contains('desconectado') ||
        s.contains('disconnected')) {
      icon = Icons.cancel_outlined;
      color = isDark
          ? VyronColors.crimsonDarkText
          : VyronColors.crimsonLightText;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            status,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: VyronTypography.sans,
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

/// Tag estrutural compacta (cantos de 6px, estética zero-pill).
class VyronToneBadge extends StatelessWidget {
  const VyronToneBadge({
    super.key,
    required this.label,
    this.tone = VyronMetricTone.neutral,
    this.monospace = false,
  });

  final String label;
  final VyronMetricTone tone;
  final bool monospace;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final fg = switch (tone) {
      VyronMetricTone.neutral => palette.textMuted,
      VyronMetricTone.cobalt => palette.cobaltText,
      VyronMetricTone.emerald =>
        isDark ? VyronColors.emeraldDarkText : VyronColors.emeraldLightText,
      VyronMetricTone.amber =>
        isDark ? VyronColors.amberDarkText : VyronColors.amberLightText,
      VyronMetricTone.crimson =>
        isDark ? VyronColors.crimsonDarkText : VyronColors.crimsonLightText,
    };

    final bg = switch (tone) {
      VyronMetricTone.neutral => palette.surfaceAlt.withValues(alpha: 0.45),
      VyronMetricTone.cobalt => VyronColors.electricCobalt.withValues(
        alpha: 0.12,
      ),
      VyronMetricTone.emerald => VyronColors.emerald.withValues(alpha: 0.12),
      VyronMetricTone.amber => VyronColors.amber.withValues(alpha: 0.14),
      VyronMetricTone.crimson => VyronColors.crimson.withValues(alpha: 0.14),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: monospace ? VyronTypography.mono : VyronTypography.sans,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: fg,
          fontFeatures: monospace ? const [FontFeature.tabularFigures()] : null,
        ),
      ),
    );
  }
}

class VyronProgressBar extends StatelessWidget {
  const VyronProgressBar({
    super.key,
    required this.value,
    this.height = 6,
    this.color,
  });

  /// Valor normalizado entre 0.0 e 1.0.
  final double value;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    final clamped = value.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(
                color: palette.surfaceAlt.withValues(alpha: 0.65),
              ),
            ),
            FractionallySizedBox(
              widthFactor: clamped,
              heightFactor: 1,
              child: ColoredBox(color: color ?? VyronColors.electricCobalt),
            ),
          ],
        ),
      ),
    );
  }
}

class VyronEmptyState extends StatelessWidget {
  const VyronEmptyState({
    super.key,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.warning_amber_rounded, size: 26, color: palette.textMuted),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(
              description,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: palette.textMuted, height: 1.45),
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            ElevatedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

class VyronSegmentOption<T> {
  const VyronSegmentOption({required this.value, required this.label});

  final T value;
  final String label;
}

class VyronSegmentedControl<T> extends StatelessWidget {
  const VyronSegmentedControl({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<VyronSegmentOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final trackBg = isDark ? VyronColors.obsidianBlack : palette.surfaceAlt;
    final activeBg = isDark ? VyronColors.graphite : VyronColors.lightSurface;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: trackBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: palette.panelBorder),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final opt in options)
              Padding(
                padding: const EdgeInsets.only(right: 2),
                child: InkWell(
                  onTap: () => onChanged(opt.value),
                  borderRadius: BorderRadius.circular(5),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: opt.value == value ? activeBg : Colors.transparent,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      opt.label,
                      style: TextStyle(
                        fontFamily: VyronTypography.sans,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: opt.value == value
                            ? palette.textPrimary
                            : palette.textMuted,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class VyronSectionTitle extends StatelessWidget {
  const VyronSectionTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: palette.textMuted),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
      ],
    );
  }
}

/// Abre janela modal responsiva equivalente ao `ModalDialog` de src/components/ui.tsx.
Future<T?> showVyronModalDialog<T>({
  required BuildContext context,
  required String title,
  String? subtitle,
  required UiLanguage language,
  required Widget Function(BuildContext dialogContext) builder,
  double maxWidth = 520,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) {
      final palette = dialogContext.vyronColors;
      final closeLabel = translate(language, 'common.close');
      final mq = MediaQuery.of(dialogContext);
      final safeTop = math.max(16.0, mq.padding.top + 8.0);
      final safeBottom = math.max(20.0, mq.padding.bottom + 8.0);
      final safeLeft = math.max(16.0, mq.padding.left + 8.0);
      final safeRight = math.max(16.0, mq.padding.right + 8.0);
      final availableHeight = math.max(
        120.0,
        mq.size.height - safeTop - safeBottom - mq.viewInsets.bottom,
      );
      final maxDialogHeight = math.min(availableHeight, mq.size.height * 0.9);
      return Dialog(
        backgroundColor: palette.surface,
        insetPadding: EdgeInsets.fromLTRB(
          safeLeft,
          safeTop,
          safeRight,
          safeBottom,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: palette.border),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: maxWidth,
            maxHeight: maxDialogHeight,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(20, 16, 16, 14),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: palette.panelBorder),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            style: Theme.of(dialogContext)
                                .textTheme
                                .titleMedium,
                          ),
                          if (subtitle != null && subtitle.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              subtitle,
                              style: Theme.of(dialogContext).textTheme.bodySmall
                                  ?.copyWith(color: palette.textMuted),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 34),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        side: BorderSide(color: palette.border),
                        foregroundColor: palette.textMuted,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      child: Text(
                        closeLabel,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.all(20),
                  child: builder(dialogContext),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Version-safe stylized dropdown field preserving exact Vyron border and label aesthetics.
class VyronDropdownField<T> extends StatelessWidget {
  const VyronDropdownField({
    super.key,
    this.labelText,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String? labelText;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    return InputDecorator(
      decoration: InputDecoration(
        labelText: labelText,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: palette.border),
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          isDense: true,
          dropdownColor: palette.surface,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

/// Toggle ON/OFF semântico e auditável alinhado à estética Graphite & Cobalt.
class VyronToggleSwitch extends StatelessWidget {
  const VyronToggleSwitch({
    super.key,
    required this.value,
    required this.label,
    this.subtitle,
    required this.onChanged,
    this.enabled = true,
    this.compact = false,
  });

  final bool value;
  final String label;
  final String? subtitle;
  final ValueChanged<bool>? onChanged;
  final bool enabled;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isInteractive = enabled && onChanged != null;

    final trackBg = value
        ? (isInteractive
              ? VyronColors.electricCobalt
              : VyronColors.electricCobalt.withValues(alpha: 0.45))
        : (isDark ? VyronColors.obsidianBlack : VyronColors.lightSurfaceAlt);
    final trackBorder = value
        ? VyronColors.electricCobalt.withValues(
            alpha: isInteractive ? 0.9 : 0.4,
          )
        : palette.border;

    final thumbColor = value
        ? Colors.white
        : (isInteractive
              ? palette.textMuted
              : palette.textMuted.withValues(alpha: 0.5));

    final switchTrack = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      width: 38,
      height: 22,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: trackBg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: trackBorder),
      ),
      child: AnimatedAlign(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(color: thumbColor, shape: BoxShape.circle),
        ),
      ),
    );

    final inner = compact
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              switchTrack,
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: isInteractive
                        ? palette.textPrimary
                        : palette.textMuted,
                    fontWeight: value ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontSize: 13,
                        color: isInteractive
                            ? palette.textPrimary
                            : palette.textMuted,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: palette.textMuted, fontSize: 11),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (!isInteractive) ...[
                Icon(
                  Icons.lock_outline_rounded,
                  size: 14,
                  color: palette.textMuted,
                ),
                const SizedBox(width: 6),
              ],
              switchTrack,
            ],
          );

    return Semantics(
      toggled: value,
      enabled: isInteractive,
      label: label,
      child: Opacity(
        opacity: isInteractive ? 1.0 : 0.62,
        child: InkWell(
          onTap: isInteractive ? () => onChanged!(!value) : null,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            constraints: BoxConstraints(minHeight: compact ? 36 : 44),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 12,
              vertical: compact ? 7 : 10,
            ),
            decoration: BoxDecoration(
              color: value && compact
                  ? VyronColors.electricCobalt.withValues(alpha: 0.08)
                  : (compact
                        ? palette.surface
                        : palette.surfaceAlt.withValues(alpha: 0.22)),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: value && compact
                    ? VyronColors.electricCobalt.withValues(alpha: 0.45)
                    : palette.panelBorder,
              ),
            ),
            child: inner,
          ),
        ),
      ),
    );
  }
}

/// Banner unificado de feedback operacional (sucesso, aviso ou erro).
class VyronFeedbackBanner extends StatelessWidget {
  const VyronFeedbackBanner({
    super.key,
    required this.message,
    this.tone = VyronMetricTone.emerald,
    this.onDismiss,
    this.dismissLabel,
  });

  final String message;
  final VyronMetricTone tone;
  final VoidCallback? onDismiss;
  final String? dismissLabel;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = context.vyronColors;

    final fg = switch (tone) {
      VyronMetricTone.crimson =>
        isDark ? VyronColors.crimsonDarkText : VyronColors.crimsonLightText,
      VyronMetricTone.amber =>
        isDark ? VyronColors.amberDarkText : VyronColors.amberLightText,
      VyronMetricTone.cobalt => palette.cobaltText,
      VyronMetricTone.emerald =>
        isDark ? VyronColors.emeraldDarkText : VyronColors.emeraldLightText,
      VyronMetricTone.neutral => palette.textPrimary,
    };

    final bg = switch (tone) {
      VyronMetricTone.crimson => VyronColors.crimson.withValues(alpha: 0.12),
      VyronMetricTone.amber => VyronColors.amber.withValues(alpha: 0.12),
      VyronMetricTone.cobalt => VyronColors.electricCobalt.withValues(
        alpha: 0.12,
      ),
      VyronMetricTone.emerald => VyronColors.emerald.withValues(alpha: 0.12),
      VyronMetricTone.neutral => palette.surfaceAlt.withValues(alpha: 0.35),
    };

    final icon = switch (tone) {
      VyronMetricTone.crimson => Icons.error_outline_rounded,
      VyronMetricTone.amber => Icons.warning_amber_rounded,
      VyronMetricTone.cobalt => Icons.info_outline_rounded,
      VyronMetricTone.emerald => Icons.check_circle_outline_rounded,
      VyronMetricTone.neutral => Icons.info_outline_rounded,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: fg.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: fg),
            ),
          ),
          if (onDismiss != null)
            TextButton(onPressed: onDismiss, child: Text(dismissLabel ?? 'OK')),
        ],
      ),
    );
  }
}

/// Hairline-divided row replacing nested bordered mini-boxes inside panels.
class VyronSectionDividerRow extends StatelessWidget {
  const VyronSectionDividerRow({
    super.key,
    required this.child,
    this.onTap,
    this.showTopBorder = true,
    this.showBottomBorder = false,
    this.padding = const EdgeInsets.symmetric(vertical: 12),
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool showTopBorder;
  final bool showBottomBorder;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    final body = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        border: Border(
          top: showTopBorder
              ? BorderSide(color: palette.panelBorder)
              : BorderSide.none,
          bottom: showBottomBorder
              ? BorderSide(color: palette.panelBorder)
              : BorderSide.none,
        ),
      ),
      child: child,
    );

    if (onTap == null) return body;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: body,
    );
  }
}

/// Progressive-disclosure accordion panel with >=44px hit target.
class VyronDisclosureSection extends StatefulWidget {
  const VyronDisclosureSection({
    super.key,
    required this.title,
    this.subtitle,
    this.badge,
    this.badgeTone = VyronMetricTone.neutral,
    this.leadingIcon,
    this.initiallyExpanded = false,
    required this.child,
  });

  final String title;
  final String? subtitle;
  final String? badge;
  final VyronMetricTone badgeTone;
  final IconData? leadingIcon;
  final bool initiallyExpanded;
  final Widget child;

  @override
  State<VyronDisclosureSection> createState() => _VyronDisclosureSectionState();
}

class _VyronDisclosureSectionState extends State<VyronDisclosureSection> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    return VyronSurfacePanel(
      padding: VyronPanelPadding.none,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compactHeader = constraints.maxWidth < 460;
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (widget.leadingIcon != null) ...[
                          Icon(
                            widget.leadingIcon,
                            size: 16,
                            color: palette.textMuted,
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                widget.title,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              if (widget.subtitle != null &&
                                  widget.subtitle!.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  widget.subtitle!,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: palette.textMuted),
                                ),
                              ],
                              if (compactHeader &&
                                  widget.badge != null &&
                                  widget.badge!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                VyronToneBadge(
                                  label: widget.badge!,
                                  tone: widget.badgeTone,
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (!compactHeader &&
                            widget.badge != null &&
                            widget.badge!.isNotEmpty) ...[
                          const SizedBox(width: 10),
                          VyronToneBadge(
                            label: widget.badge!,
                            tone: widget.badgeTone,
                          ),
                        ],
                        const SizedBox(width: 8),
                        AnimatedRotation(
                          turns: _expanded ? 0.5 : 0.0,
                          duration: const Duration(milliseconds: 160),
                          child: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 20,
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          if (_expanded)
            Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: palette.panelBorder)),
              ),
              child: widget.child,
            ),
        ],
      ),
    );
  }
}

/// Compact top operational attention strip surfacing active blockers or calm healthy status.
class VyronAttentionStrip extends StatelessWidget {
  const VyronAttentionStrip({
    super.key,
    required this.title,
    required this.detail,
    this.tone = VyronMetricTone.emerald,
    this.countBadge,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String detail;
  final VyronMetricTone tone;
  final String? countBadge;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final accentColor = switch (tone) {
      VyronMetricTone.crimson =>
        isDark ? VyronColors.crimsonDarkText : VyronColors.crimsonLightText,
      VyronMetricTone.amber =>
        isDark ? VyronColors.amberDarkText : VyronColors.amberLightText,
      VyronMetricTone.cobalt => palette.cobaltText,
      VyronMetricTone.emerald =>
        isDark ? VyronColors.emeraldDarkText : VyronColors.emeraldLightText,
      VyronMetricTone.neutral => palette.textMuted,
    };

    final bgColor = switch (tone) {
      VyronMetricTone.crimson => VyronColors.crimson.withValues(alpha: 0.09),
      VyronMetricTone.amber => VyronColors.amber.withValues(alpha: 0.09),
      VyronMetricTone.cobalt => VyronColors.electricCobalt.withValues(
        alpha: 0.08,
      ),
      VyronMetricTone.emerald => palette.surface,
      VyronMetricTone.neutral => palette.surface,
    };

    final borderColor = switch (tone) {
      VyronMetricTone.crimson => VyronColors.crimson.withValues(alpha: 0.35),
      VyronMetricTone.amber => VyronColors.amber.withValues(alpha: 0.35),
      VyronMetricTone.cobalt => VyronColors.electricCobalt.withValues(
        alpha: 0.35,
      ),
      VyronMetricTone.emerald => palette.panelBorder,
      VyronMetricTone.neutral => palette.panelBorder,
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: accentColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            title,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(color: palette.textPrimary),
                          ),
                          if (countBadge != null && countBadge!.isNotEmpty)
                            VyronToneBadge(
                              label: countBadge!,
                              tone: tone,
                              monospace: true,
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        detail,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: palette.textMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            OutlinedButton(
              onPressed: onAction,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                side: BorderSide(color: borderColor),
                foregroundColor: accentColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              child: Text(
                actionLabel!,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Spotlight card translating operational state into one clear insight + action.
class VyronIntelligenceSpotlight extends StatelessWidget {
  const VyronIntelligenceSpotlight({
    super.key,
    required this.eyebrow,
    required this.headline,
    required this.explanation,
    this.tone = VyronMetricTone.cobalt,
    this.evidence = const [],
    this.actionLabel,
    this.onAction,
  });

  final String eyebrow;
  final String headline;
  final String explanation;
  final VyronMetricTone tone;
  final List<({String label, String value})> evidence;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final accentColor = switch (tone) {
      VyronMetricTone.crimson =>
        isDark ? VyronColors.crimsonDarkText : VyronColors.crimsonLightText,
      VyronMetricTone.amber =>
        isDark ? VyronColors.amberDarkText : VyronColors.amberLightText,
      VyronMetricTone.cobalt => VyronColors.electricCobalt,
      VyronMetricTone.emerald =>
        isDark ? VyronColors.emeraldDarkText : VyronColors.emeraldLightText,
      VyronMetricTone.neutral => palette.textMuted,
    };

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.panelBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 3,
            child: ColoredBox(color: accentColor),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(21, 16, 18, 16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 640;
                final textColumn = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      eyebrow,
                      style: TextStyle(
                        fontFamily: VyronTypography.mono,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.8,
                        color: tone == VyronMetricTone.cobalt
                            ? palette.cobaltText
                            : accentColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      headline,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontSize: 16),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      explanation,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: palette.textMuted, height: 1.45),
                    ),
                    if (evidence.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 16,
                        runSpacing: 6,
                        children: [
                          for (final ev in evidence)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${ev.label}: ',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: palette.textMuted),
                                ),
                                Text(
                                  ev.value,
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(
                                        color: palette.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ],
                  ],
                );

                if (actionLabel == null || onAction == null) {
                  return textColumn;
                }

                final actionWidget = OutlinedButton(
                  onPressed: onAction,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    side: BorderSide(color: palette.border),
                    foregroundColor: palette.textPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  child: Text(
                    actionLabel!,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );

                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: textColumn),
                      const SizedBox(width: 16),
                      actionWidget,
                    ],
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    textColumn,
                    const SizedBox(height: 12),
                    actionWidget,
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

enum VyronStateKind { empty, insufficientData, unavailable, error }

/// Explicit state block distinguishing empty, insufficient data, unavailable, and error states.
class VyronStateNotice extends StatelessWidget {
  const VyronStateNotice({
    super.key,
    required this.kind,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
  });

  final VyronStateKind kind;
  final String title;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (icon, color) = switch (kind) {
      VyronStateKind.empty => (Icons.inbox_outlined, palette.textMuted),
      VyronStateKind.insufficientData => (
        Icons.query_stats_rounded,
        isDark ? VyronColors.amberDarkText : VyronColors.amberLightText,
      ),
      VyronStateKind.unavailable => (
        Icons.cloud_off_outlined,
        palette.textMuted,
      ),
      VyronStateKind.error => (
        Icons.error_outline_rounded,
        isDark ? VyronColors.crimsonDarkText : VyronColors.crimsonLightText,
      ),
    };

    return VyronSurfacePanel(
      padding: VyronPanelPadding.md,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 3),
                Text(
                  description,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: palette.textMuted, height: 1.45),
                ),
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: onAction,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 38),
                    ),
                    child: Text(actionLabel!),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
