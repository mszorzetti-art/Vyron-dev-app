import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/state/vyron_state_notifier.dart';
import '../../core/i18n/domain_labels.dart';
import '../../core/i18n/formatters.dart';
import '../../core/i18n/seed_translations.dart';
import '../../core/i18n/translate.dart';
import '../../core/notifications/vyron_local_notifications.dart';
import '../../core/routing/vyron_router.dart';
import '../../core/theme/vyron_colors.dart';
import '../../core/widgets/vyron_ui.dart';
import '../../domain/models/operations_settings_models.dart';
import '../../domain/models/vyron_enums.dart';

enum _NotificationFilter {
  all,
  unread,
  approvalPending,
  commissionReceived,
  automationError,
}

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  _NotificationFilter _filter = _NotificationFilter.all;
  bool _unreadOnlyToggle = false;
  String? _simFeedback;
  VyronMetricTone _simFeedbackTone = VyronMetricTone.cobalt;
  bool _isDispatching = false;

  VyronMetricTone _badgeTone(NotificationType type) {
    switch (type) {
      case NotificationType.automationError:
        return VyronMetricTone.crimson;
      case NotificationType.approvalPending:
        return VyronMetricTone.amber;
      case NotificationType.commissionReceived:
        return VyronMetricTone.emerald;
      case NotificationType.opportunity:
      case NotificationType.financial:
      case NotificationType.operational:
        return VyronMetricTone.cobalt;
    }
  }

  Future<void> _handleSimulate(UiLanguage lang) async {
    if (_isDispatching) return;
    final notifier = ref.read(vyronStateProvider.notifier);
    final item = notifier.simulateNotification();

    setState(() => _isDispatching = true);
    try {
      final service = ref.read(vyronLocalNotificationsProvider);
      final result = await service.showNotification(item, language: lang);
      if (!mounted) return;
      ref
          .read(vyronOsNotificationStatusProvider.notifier)
          .updateFromStatus(result.status);
      setState(() {
        if (result.dispatched) {
          if (result.mutedByDevice) {
            _simFeedback = translate(lang, 'notifications.simFeedbackMuted');
            _simFeedbackTone = VyronMetricTone.amber;
          } else {
            _simFeedback = translate(
              lang,
              'notifications.simFeedbackDispatched',
            );
            _simFeedbackTone = VyronMetricTone.emerald;
          }
        } else {
          _simFeedback = translate(
            lang,
            'notifications.simFeedbackCenterOnly',
          );
          _simFeedbackTone = result.status.supported
              ? VyronMetricTone.amber
              : VyronMetricTone.cobalt;
        }
      });
    } finally {
      if (mounted) {
        setState(() => _isDispatching = false);
      }
    }
  }

  void _openNotificationTarget(NotificationItem item) {
    final notifier = ref.read(vyronStateProvider.notifier);
    if (!item.read) {
      notifier.markNotificationRead(item.id);
    }

    navigateToVyronModule(
      ref,
      item.targetModule,
      productId: item.targetModule == NavModule.products ? item.targetId : null,
      setProductId:
          item.targetModule == NavModule.products &&
          item.targetId != null &&
          item.targetId!.isNotEmpty,
      contentId: item.targetModule == NavModule.content ? item.targetId : null,
      setContentId:
          item.targetModule == NavModule.content &&
          item.targetId != null &&
          item.targetId!.isNotEmpty,
      automationId: item.targetModule == NavModule.automations
          ? item.targetId
          : null,
      setAutomationId:
          item.targetModule == NavModule.automations &&
          item.targetId != null &&
          item.targetId!.isNotEmpty,
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(vyronStateProvider);
    final notifier = ref.read(vyronStateProvider.notifier);
    final osStatusAsync = ref.watch(vyronOsNotificationStatusProvider);
    final osStatus =
        osStatusAsync.valueOrNull ?? OsNotificationStatus.unsupported();
    final domain = appState.domain;
    final lang = domain.settings.uiLanguage;
    final palette = context.vyronColors;

    final unreadCount = domain.notifications.where((n) => !n.read).length;
    final localizedItems = domain.notifications
        .map((n) => localizeNotification(n, lang))
        .toList();

    final items = localizedItems.where((n) {
      if (_unreadOnlyToggle && n.read) return false;
      switch (_filter) {
        case _NotificationFilter.all:
          return true;
        case _NotificationFilter.unread:
          return !n.read;
        case _NotificationFilter.approvalPending:
          return n.type == NotificationType.approvalPending;
        case _NotificationFilter.commissionReceived:
          return n.type == NotificationType.commissionReceived;
        case _NotificationFilter.automationError:
          return n.type == NotificationType.automationError;
      }
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VyronPageHeader(
          title: translate(lang, 'notifications.title'),
          subtitle: translate(lang, 'notifications.subtitle'),
          actions: [
            VyronToggleSwitch(
              key: const Key('notifications-unread-toggle'),
              value: _unreadOnlyToggle,
              label: translate(lang, 'notifications.unreadToggle'),
              compact: true,
              onChanged: (v) => setState(() => _unreadOnlyToggle = v),
            ),
            OutlinedButton.icon(
              key: const Key('notifications-simulate-btn'),
              onPressed: _isDispatching ? null : () => _handleSimulate(lang),
              icon: const Icon(Icons.notifications_active_outlined, size: 16),
              label: Text(translate(lang, 'notifications.simulate')),
            ),
            ElevatedButton.icon(
              key: const Key('notifications-mark-all-btn'),
              onPressed: unreadCount == 0
                  ? null
                  : notifier.markAllNotificationsRead,
              icon: const Icon(Icons.done_all_rounded, size: 16),
              label: Text(translate(lang, 'notifications.markAllRead')),
            ),
          ],
        ),
        const SizedBox(height: 14),

        _OsNotificationStatusCard(
          status: osStatus,
          language: lang,
          onRequestPermission: () async {
            await ref
                .read(vyronOsNotificationStatusProvider.notifier)
                .requestPermission();
          },
          onOpenSettings: () async {
            await ref
                .read(vyronLocalNotificationsProvider)
                .openNotificationSettings();
          },
        ),

        if (_simFeedback != null) ...[
          const SizedBox(height: 10),
          KeyedSubtree(
            key: const Key('notifications-sim-feedback'),
            child: VyronFeedbackBanner(
              message: _simFeedback!,
              tone: _simFeedbackTone,
              dismissLabel: translate(lang, 'common.dismiss'),
              onDismiss: () => setState(() => _simFeedback = null),
            ),
          ),
        ],

        const SizedBox(height: 14),

        Wrap(
          spacing: 12,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            VyronSegmentedControl<_NotificationFilter>(
              options: [
                VyronSegmentOption(
                  value: _NotificationFilter.all,
                  label: translate(lang, 'notifications.filter.all', {
                    'count': domain.notifications.length,
                  }),
                ),
                VyronSegmentOption(
                  value: _NotificationFilter.unread,
                  label: translate(lang, 'notifications.filter.unread', {
                    'count': unreadCount,
                  }),
                ),
                VyronSegmentOption(
                  value: _NotificationFilter.approvalPending,
                  label: translate(lang, 'notifications.filter.approvals'),
                ),
                VyronSegmentOption(
                  value: _NotificationFilter.commissionReceived,
                  label: translate(lang, 'notifications.filter.commissions'),
                ),
                VyronSegmentOption(
                  value: _NotificationFilter.automationError,
                  label: translate(lang, 'notifications.filter.failures'),
                ),
              ],
              value: _filter,
              onChanged: (v) => setState(() => _filter = v),
            ),
            TextButton.icon(
              key: const Key('notifications-prefs-link'),
              onPressed: () => navigateToVyronModule(ref, NavModule.settings),
              icon: const Icon(Icons.tune_rounded, size: 15),
              label: Text(translate(lang, 'notifications.prefsLink')),
            ),
          ],
        ),
        const SizedBox(height: 16),

        if (items.isEmpty)
          VyronEmptyState(
            title: translate(lang, 'notifications.emptyTitle'),
            description: translate(lang, 'notifications.emptyDesc'),
          )
        else
          VyronSurfacePanel(
            padding: VyronPanelPadding.none,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var idx = 0; idx < items.length; idx++) ...[
                  () {
                    final item = items[idx];
                    return KeyedSubtree(
                      key: Key('notif-card-${item.id}'),
                      child: Container(
                        decoration: BoxDecoration(
                          color: !item.read
                              ? VyronColors.electricCobalt.withValues(
                                  alpha: 0.04,
                                )
                              : Colors.transparent,
                          border: Border(
                            top: idx > 0
                                ? BorderSide(color: palette.panelBorder)
                                : BorderSide.none,
                          ),
                        ),
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                width: 3,
                                color: !item.read
                                    ? VyronColors.electricCobalt
                                    : Colors.transparent,
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    14,
                                    18,
                                    14,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: Wrap(
                                              spacing: 8,
                                              runSpacing: 6,
                                              crossAxisAlignment:
                                                  WrapCrossAlignment.center,
                                              children: [
                                                VyronToneBadge(
                                                  label: labelNotificationType(
                                                    item.type,
                                                    lang,
                                                  ),
                                                  tone: _badgeTone(item.type),
                                                ),
                                                if (item.isSimulated)
                                                  VyronToneBadge(
                                                    label: translate(
                                                      lang,
                                                      'notifications.simulatedBadge',
                                                    ),
                                                    tone: VyronMetricTone.amber,
                                                  ),
                                                if (!item.read)
                                                  VyronToneBadge(
                                                    label: translate(
                                                      lang,
                                                      'notifications.unreadBadge',
                                                    ),
                                                    tone:
                                                        VyronMetricTone.cobalt,
                                                  ),
                                                Text(
                                                  formatDateTimeForLang(
                                                    item.timestamp,
                                                    lang,
                                                  ),
                                                  style: TextStyle(
                                                    fontFamily:
                                                        VyronTypography.mono,
                                                    fontSize: 11,
                                                    color: palette.textMuted,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          VyronToggleSwitch(
                                            key: Key(
                                              'notif-read-toggle-${item.id}',
                                            ),
                                            value: item.read,
                                            compact: true,
                                            label: translate(
                                              lang,
                                              'notifications.readSwitchLabel',
                                            ),
                                            onChanged: (_) =>
                                                notifier.toggleNotificationRead(
                                                  item.id,
                                                ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        item.title,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall
                                            ?.copyWith(fontSize: 14),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        item.message,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: palette.textMuted,
                                            ),
                                      ),
                                      const SizedBox(height: 12),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          OutlinedButton.icon(
                                            key: Key('notif-open-${item.id}'),
                                            onPressed: () =>
                                                _openNotificationTarget(item),
                                            icon: const Icon(
                                              Icons.arrow_outward_rounded,
                                              size: 15,
                                            ),
                                            label: Text(
                                              translate(
                                                lang,
                                                'notifications.openModule',
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }(),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _OsNotificationStatusCard extends StatelessWidget {
  const _OsNotificationStatusCard({
    required this.status,
    required this.language,
    required this.onRequestPermission,
    required this.onOpenSettings,
  });

  final OsNotificationStatus status;
  final UiLanguage language;
  final VoidCallback onRequestPermission;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    late final VyronMetricTone tone;
    late final String statusBadge;
    late final String description;

    if (!status.supported) {
      tone = VyronMetricTone.neutral;
      statusBadge = translate(language, 'notifications.os.unsupported');
      description = translate(language, 'notifications.os.unsupportedDesc');
    } else if (status.needsPermissionRequest) {
      tone = VyronMetricTone.amber;
      statusBadge = translate(language, 'notifications.os.permissionNeeded');
      description = translate(
        language,
        'notifications.os.permissionNeededDesc',
      );
    } else if (status.needsSystemSettings) {
      tone = VyronMetricTone.crimson;
      statusBadge = translate(language, 'notifications.os.blocked');
      description = translate(language, 'notifications.os.blockedDesc');
    } else if (status.isMutedByDevice) {
      tone = VyronMetricTone.amber;
      statusBadge = translate(language, 'notifications.os.active');
      description = translate(language, 'notifications.os.mutedNote');
    } else if (status.ringerMode == OsRingerMode.vibrate) {
      tone = VyronMetricTone.cobalt;
      statusBadge = translate(language, 'notifications.os.active');
      description = translate(language, 'notifications.os.vibrateNote');
    } else {
      tone = VyronMetricTone.emerald;
      statusBadge = translate(language, 'notifications.os.active');
      description = translate(language, 'notifications.os.channelActive');
    }

    return Container(
      key: const Key('notifications-os-status-card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: (isDark ? VyronColors.graphite : palette.surfaceAlt).withValues(
          alpha: isDark ? 0.42 : 0.72,
        ),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.panelBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(
                status.canDisplayNow
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_off_outlined,
                size: 16,
                color: palette.cobaltText,
              ),
              Text(
                translate(language, 'notifications.os.title'),
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontSize: 13),
              ),
              VyronToneBadge(label: statusBadge, tone: tone),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: palette.textPrimary),
          ),
          const SizedBox(height: 6),
          Text(
            translate(language, 'notifications.os.honestyNote'),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: palette.textMuted,
              fontSize: 11,
            ),
          ),
          if (status.needsPermissionRequest || status.needsSystemSettings) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (status.needsPermissionRequest)
                  ElevatedButton.icon(
                    key: const Key('notifications-request-permission-btn'),
                    onPressed: onRequestPermission,
                    icon: const Icon(Icons.verified_user_outlined, size: 15),
                    label: Text(translate(language, 'notifications.os.grantBtn')),
                  ),
                if (status.needsSystemSettings)
                  OutlinedButton.icon(
                    key: const Key('notifications-open-settings-btn'),
                    onPressed: onOpenSettings,
                    icon: const Icon(Icons.settings_outlined, size: 15),
                    label: Text(
                      translate(language, 'notifications.os.settingsBtn'),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
