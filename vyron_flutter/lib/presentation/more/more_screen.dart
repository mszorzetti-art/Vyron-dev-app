import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/state/vyron_access_notifier.dart';
import '../../application/state/vyron_state_notifier.dart';
import '../../core/i18n/translate.dart';
import '../../core/security/vyron_access_rules.dart';
import '../../core/theme/vyron_colors.dart';
import '../../core/widgets/vyron_ui.dart';
import '../../domain/models/vyron_enums.dart';
import '../shell/system_control_modal.dart';

class _MoreGroupSpec {
  const _MoreGroupSpec({required this.labelKey, required this.items});

  final String labelKey;
  final List<_MoreNavItemSpec> items;
}

class _MoreNavItemSpec {
  const _MoreNavItemSpec({
    required this.module,
    required this.labelKey,
    required this.descKey,
    required this.icon,
  });

  final NavModule module;
  final String labelKey;
  final String descKey;
  final IconData icon;
}

const List<_MoreGroupSpec> _moreGroups = [
  _MoreGroupSpec(
    labelKey: 'nav.more.groupEcosystem',
    items: [
      _MoreNavItemSpec(
        module: NavModule.brands,
        labelKey: 'nav.brands',
        descKey: 'nav.more.desc.brands',
        icon: Icons.storefront_outlined,
      ),
      _MoreNavItemSpec(
        module: NavModule.channels,
        labelKey: 'nav.channels',
        descKey: 'nav.more.desc.channels',
        icon: Icons.campaign_outlined,
      ),
      _MoreNavItemSpec(
        module: NavModule.analytics,
        labelKey: 'nav.analytics',
        descKey: 'nav.more.desc.analytics',
        icon: Icons.bar_chart_rounded,
      ),
    ],
  ),
  _MoreGroupSpec(
    labelKey: 'nav.more.groupControl',
    items: [
      _MoreNavItemSpec(
        module: NavModule.automations,
        labelKey: 'nav.automations',
        descKey: 'nav.more.desc.automations',
        icon: Icons.auto_mode_outlined,
      ),
      _MoreNavItemSpec(
        module: NavModule.activity,
        labelKey: 'nav.activity',
        descKey: 'nav.more.desc.activity',
        icon: Icons.history_rounded,
      ),
    ],
  ),
  _MoreGroupSpec(
    labelKey: 'nav.more.groupSystem',
    items: [
      _MoreNavItemSpec(
        module: NavModule.notifications,
        labelKey: 'nav.notifications',
        descKey: 'nav.more.desc.notifications',
        icon: Icons.notifications_outlined,
      ),
      _MoreNavItemSpec(
        module: NavModule.settings,
        labelKey: 'nav.settings',
        descKey: 'nav.more.desc.settings',
        icon: Icons.settings_outlined,
      ),
    ],
  ),
];

/// Opaque full-screen secondary navigation & governance destination (`/more`).
/// Replaces translucent modal bottom-sheet overlays with an editorial, high-contrast
/// workspace grouping Ecosystem, Operations, System, Emergency Control, and Session.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key, required this.onOpenModule});

  final ValueChanged<NavModule> onOpenModule;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(vyronStateProvider);
    final domain = appState.domain;
    final lang = domain.settings.uiLanguage;
    final palette = context.vyronColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isHalted = domain.systemControl.state == SystemControlStatus.halted;

    final unreadCount = domain.notifications.where((n) => !n.read).length;
    final pendingApprovals = domain.automations.fold<int>(
      0,
      (sum, a) => sum + a.pendingApprovalCount,
    );

    final statusColor = isHalted
        ? (isDark ? VyronColors.crimsonDarkText : VyronColors.crimsonLightText)
        : (isDark ? VyronColors.emeraldDarkText : VyronColors.emeraldLightText);

    return KeyedSubtree(
      key: const Key('vyron-more-screen'),
      child: ColoredBox(
        color: palette.background,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Editorial header & owner/system summary
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: palette.panelBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              translate(lang, 'nav.moreHubTitle'),
                              style: Theme.of(
                                context,
                              ).textTheme.headlineMedium?.copyWith(fontSize: 22),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              translate(lang, 'nav.moreHubSubtitle'),
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: palette.textMuted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      InkWell(
                        key: const Key('vyron-more-control-btn'),
                        onTap: () => showSystemControlModal(
                          context: context,
                          mode: isHalted
                              ? SystemControlModalMode.resume
                              : SystemControlModalMode.halt,
                          language: lang,
                          initialActor: domain.settings.ownerName,
                        ),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 40),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isHalted
                                ? VyronColors.crimson.withValues(alpha: 0.14)
                                : palette.surfaceAlt.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isHalted
                                  ? VyronColors.crimson.withValues(alpha: 0.4)
                                  : palette.panelBorder,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: statusColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Text(
                                translate(
                                  lang,
                                  isHalted
                                      ? 'controls.statusHalted'
                                      : 'controls.statusActive',
                                ),
                                style: TextStyle(
                                  fontFamily: VyronTypography.sans,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: statusColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Divider(height: 1, color: palette.panelBorder),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${domain.settings.ownerName} · ${translate(lang, domain.systemControl.phaseBPublicAllowed ? 'common.publicOp' : 'common.privateEnv')}',
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: palette.textMuted),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        domain.settings.baseCurrency.wire,
                        style: TextStyle(
                          fontFamily: VyronTypography.mono,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: palette.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            for (var g = 0; g < _moreGroups.length; g++) ...[
              if (g > 0) const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                child: Text(
                  translate(lang, _moreGroups[g].labelKey),
                  style: TextStyle(
                    fontFamily: VyronTypography.sans,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: palette.textMuted,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              VyronSurfacePanel(
                padding: VyronPanelPadding.none,
                child: Column(
                  children: [
                    for (
                      var idx = 0;
                      idx < _moreGroups[g].items.length;
                      idx++
                    )
                      Builder(
                        builder: (context) {
                          final item = _moreGroups[g].items[idx];
                          final badgeCount =
                              item.module == NavModule.notifications &&
                                  unreadCount > 0
                              ? unreadCount
                              : item.module == NavModule.automations &&
                                    pendingApprovals > 0
                              ? pendingApprovals
                              : null;

                          return Column(
                            children: [
                              if (idx > 0)
                                Divider(
                                  height: 1,
                                  indent: 62,
                                  color: palette.panelBorder,
                                ),
                              InkWell(
                                key: Key('vyron-nav-${item.module.wire}'),
                                onTap: () => onOpenModule(item.module),
                                borderRadius: BorderRadius.vertical(
                                  top: idx == 0
                                      ? const Radius.circular(12)
                                      : Radius.zero,
                                  bottom:
                                      idx == _moreGroups[g].items.length - 1
                                      ? const Radius.circular(12)
                                      : Radius.zero,
                                ),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: 60,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 38,
                                          height: 38,
                                          decoration: BoxDecoration(
                                            color: palette.surfaceAlt
                                                .withValues(alpha: 0.55),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: Icon(
                                            item.icon,
                                            size: 19,
                                            color: palette.cobaltText,
                                          ),
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                translate(lang, item.labelKey),
                                                style: TextStyle(
                                                  fontFamily:
                                                      VyronTypography.sans,
                                                  fontSize: 14.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: palette.textPrimary,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                translate(lang, item.descKey),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontFamily:
                                                      VyronTypography.sans,
                                                  fontSize: 12,
                                                  color: palette.textMuted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (badgeCount != null) ...[
                                          const SizedBox(width: 8),
                                          VyronToneBadge(
                                            label: '$badgeCount',
                                            tone:
                                                item.module ==
                                                    NavModule.automations
                                                ? VyronMetricTone.amber
                                                : VyronMetricTone.cobalt,
                                            monospace: true,
                                          ),
                                        ],
                                        const SizedBox(width: 6),
                                        Icon(
                                          Icons.chevron_right_rounded,
                                          size: 20,
                                          color: palette.textMuted,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),

            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(
                translate(lang, 'nav.more.safetySection'),
                style: TextStyle(
                  fontFamily: VyronTypography.sans,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: palette.textMuted,
                  letterSpacing: 0.2,
                ),
              ),
            ),
            VyronSurfacePanel(
              padding: VyronPanelPadding.md,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 48,
                    child: isHalted
                        ? ElevatedButton.icon(
                            key: const Key('vyron-more-resume-btn'),
                            onPressed: () => showSystemControlModal(
                              context: context,
                              mode: SystemControlModalMode.resume,
                              language: lang,
                              initialActor: domain.settings.ownerName,
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: VyronColors.electricCobalt,
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(Icons.play_arrow_rounded, size: 18),
                            label: Text(translate(lang, 'controls.resumeSystem')),
                          )
                        : OutlinedButton.icon(
                            key: const Key('vyron-more-stop-all-btn'),
                            onPressed: () => showSystemControlModal(
                              context: context,
                              mode: SystemControlModalMode.halt,
                              language: lang,
                              initialActor: domain.settings.ownerName,
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: isDark
                                  ? VyronColors.crimsonDarkText
                                  : VyronColors.crimsonLightText,
                              side: BorderSide(
                                color: VyronColors.crimson.withValues(
                                  alpha: 0.4,
                                ),
                              ),
                            ),
                            icon: const Icon(
                              Icons.pause_circle_outline,
                              size: 18,
                            ),
                            label: Text(translate(lang, 'controls.stopAll')),
                          ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            key: const Key('vyron-mobile-lock-btn'),
                            onPressed: () => ref
                                .read(vyronAccessProvider.notifier)
                                .lock(LockReason.manual),
                            icon: const Icon(
                              Icons.lock_outline_rounded,
                              size: 17,
                            ),
                            label: Text(translate(lang, 'nav.lockShort')),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            key: const Key('vyron-mobile-logout-btn'),
                            onPressed: () =>
                                ref.read(vyronAccessProvider.notifier).logout(),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: isDark
                                  ? VyronColors.crimsonDarkText
                                  : VyronColors.crimsonLightText,
                              side: BorderSide(
                                color: VyronColors.crimson.withValues(
                                  alpha: 0.35,
                                ),
                              ),
                            ),
                            icon: const Icon(Icons.logout_rounded, size: 17),
                            label: Text(translate(lang, 'nav.logoutShort')),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
