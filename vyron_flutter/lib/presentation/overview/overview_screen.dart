import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/state/vyron_state_notifier.dart';
import '../../core/i18n/domain_labels.dart';
import '../../core/i18n/formatters.dart';
import '../../core/i18n/seed_translations.dart';
import '../../core/i18n/translate.dart';
import '../../core/routing/vyron_router.dart';
import '../../core/theme/vyron_colors.dart';
import '../../core/widgets/vyron_ui.dart';
import '../../domain/charts/chart_series.dart';
import '../../domain/intelligence/overview_intelligence.dart';
import '../../domain/models/brand_product_models.dart';
import '../../domain/models/content_channel_finance_models.dart';
import '../../domain/models/operations_settings_models.dart';
import '../../domain/models/vyron_enums.dart';
import '../../domain/rules/vyron_rules.dart';
import '../charts/vyron_charts.dart';
import '../shell/system_control_modal.dart';

enum _OverviewMiniSection { status, results, attention, working }

class OverviewScreen extends ConsumerStatefulWidget {
  const OverviewScreen({super.key});

  @override
  ConsumerState<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends ConsumerState<OverviewScreen> {
  final GlobalKey _statusSectionKey = GlobalKey();
  final GlobalKey _resultsSectionKey = GlobalKey();
  final GlobalKey _attentionSectionKey = GlobalKey();
  final GlobalKey _workingSectionKey = GlobalKey();

  _OverviewMiniSection _activeMiniSection = _OverviewMiniSection.status;
  bool _showMoreFinance = false;
  ChartTimeRange _chartRange = ChartTimeRange.d30;
  PeriodFilter? _lastSyncedPeriod;
  String _customStart = demoDataEarliestDate;
  String _customEnd = demoReferenceDate;
  SeriesAggregationMode _chartMode = SeriesAggregationMode.cumulative;
  bool _comparePrev = false;
  String? _selectedPointId;
  String? _selectedBrandChartId;

  String _shortDateLabel(String iso, UiLanguage lang) {
    final full = formatDateForLang(iso, lang);
    return full.length >= 5 ? full.substring(0, 5) : full;
  }

  String _greetingText(UiLanguage lang, String ownerName) {
    final firstName = ownerName.trim().split(RegExp(r'\s+')).first;
    final displayName = firstName.isEmpty
        ? translate(lang, 'common.owner')
        : firstName;
    final hour = DateTime.now().hour;
    final key = hour < 12
        ? 'overview.greetingMorning'
        : hour < 18
        ? 'overview.greetingAfternoon'
        : 'overview.greetingEvening';
    return translate(lang, key, {'name': displayName});
  }

  String _periodHumanLabel(PeriodFilter period, UiLanguage lang) {
    return switch (period) {
      PeriodFilter.d7 => translate(lang, 'overview.period.d7'),
      PeriodFilter.d30 => translate(lang, 'overview.period.d30'),
      PeriodFilter.d90 => translate(lang, 'overview.period.d90'),
      PeriodFilter.m12 => translate(lang, 'overview.period.m12'),
    };
  }

  String _humanizeActivitySummary(String raw) {
    var text = raw.replaceAll(
      RegExp(r'\s*\(?SHA-?256[:\s#a-fA-F0-9.\-]*\)?', caseSensitive: false),
      '',
    );
    text = text.replaceAll(RegExp(r'\s*#[0-9a-fA-F]{3,}'), '');
    text = text.replaceAll(
      RegExp(
        r'\b(dry[-\s]?run|dryRun|score-\d+(?:\.\d+)?|v\d+(?:\.\d+)?|\d+(?:\.\d+)+)\b[:\s-]*',
        caseSensitive: false,
      ),
      '',
    );
    text = text.replaceAll(
      RegExp(r'\s*\((?:Fase A|Ambiente privado|Private env)[^)]*\)', caseSensitive: false),
      '',
    );
    text = text.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
    return text.isEmpty ? raw : text;
  }

  void _scrollToSection(_OverviewMiniSection section, GlobalKey targetKey) {
    setState(() => _activeMiniSection = section);
    final ctx = targetKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        alignment: 0.03,
      );
    }
  }

  Future<void> _showHomeFilterSheet(
    BuildContext context, {
    required UiLanguage language,
    required List<Brand> brands,
    required String selectedBrandId,
    required PeriodFilter selectedPeriod,
    required CurrencyCode selectedCurrency,
    required VyronStateNotifier notifier,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetCtx) {
        final palette = sheetCtx.vyronColors;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.textMuted.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  translate(language, 'overview.scopeSheetTitle'),
                  style: Theme.of(sheetCtx).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  translate(language, 'overview.scopeSheetSubtitle'),
                  style: Theme.of(sheetCtx).textTheme.bodySmall?.copyWith(
                    color: palette.textMuted,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  translate(language, 'nav.filterPeriodAria'),
                  style: Theme.of(sheetCtx).textTheme.labelMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final period in PeriodFilter.values)
                      ChoiceChip(
                        label: Text(_periodHumanLabel(period, language)),
                        selected: selectedPeriod == period,
                        onSelected: (_) {
                          notifier.setGlobalPeriodFilter(period);
                          Navigator.of(sheetCtx).pop();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  translate(language, 'overview.scopeCurrencyLabel'),
                  style: Theme.of(sheetCtx).textTheme.labelMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final code in CurrencyCode.values)
                      ChoiceChip(
                        label: Text(
                          code.wire,
                          style: const TextStyle(
                            fontFamily: VyronTypography.mono,
                          ),
                        ),
                        selected: selectedCurrency == code,
                        onSelected: (_) {
                          notifier.setBaseCurrency(code);
                          Navigator.of(sheetCtx).pop();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  translate(language, 'nav.filterBrandAria'),
                  style: Theme.of(sheetCtx).textTheme.labelMedium,
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  minTileHeight: 44,
                  leading: Icon(
                    selectedBrandId == 'all'
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    size: 18,
                    color: selectedBrandId == 'all'
                        ? VyronColors.electricCobalt
                        : palette.textMuted,
                  ),
                  title: Text(translate(language, 'nav.allBrands')),
                  onTap: () {
                    notifier.setGlobalBrandFilter('all');
                    Navigator.of(sheetCtx).pop();
                  },
                ),
                for (final brand in brands)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    minTileHeight: 44,
                    leading: Icon(
                      selectedBrandId == brand.id
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      size: 18,
                      color: selectedBrandId == brand.id
                          ? VyronColors.electricCobalt
                          : palette.textMuted,
                    ),
                    title: Text(brand.name),
                    onTap: () {
                      notifier.setGlobalBrandFilter(brand.id);
                      Navigator.of(sheetCtx).pop();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(vyronStateProvider);
    final notifier = ref.read(vyronStateProvider.notifier);
    final domain = appState.domain;
    final lang = domain.settings.uiLanguage;
    final palette = context.vyronColors;
    final isWide = MediaQuery.sizeOf(context).width >= 960;
    final currency = domain.settings.baseCurrency;
    final globalBrandFilter = appState.globalBrandFilter;
    final globalPeriodFilter = appState.globalPeriodFilter;
    final excludeTestData = appState.excludeTestData;

    if (_lastSyncedPeriod != globalPeriodFilter) {
      _lastSyncedPeriod = globalPeriodFilter;
      _chartRange = globalPeriodFilter.asChartRange;
    }

    String t(String key, [Map<String, Object?>? params]) =>
        translate(lang, key, params);

    final periodStart = getPeriodStartDate(globalPeriodFilter);
    final scopedFinanceEntries = domain.financeEntries.where((e) {
      if (excludeTestData && e.isTest) return false;
      if (globalBrandFilter != 'all' && e.brandId != globalBrandFilter) {
        return false;
      }
      if (!e.isProjection && e.date.compareTo(periodStart) < 0) return false;
      return true;
    }).toList();

    final finance = calculateFinanceSummary(
      domain.financeEntries,
      currency,
      brandId: globalBrandFilter,
      period: globalPeriodFilter,
      excludeTest: excludeTestData,
    );

    final intel = computeOverviewIntelligence(
      domain,
      brandFilter: globalBrandFilter,
      period: globalPeriodFilter,
      excludeTest: excludeTestData,
      language: lang,
    );

    final scopedContents = domain.contents
        .where(
          (c) => globalBrandFilter == 'all' || c.brandId == globalBrandFilter,
        )
        .toList();

    final scopedChannels = domain.channels
        .where(
          (c) => globalBrandFilter == 'all' || c.brandId == globalBrandFilter,
        )
        .toList();

    final scopedAutomations = domain.automations.where((a) {
      if (globalBrandFilter == 'all') return true;
      return a.brandScope == 'all' || a.brandScope == globalBrandFilter;
    }).toList();

    final runningAgents = scopedAutomations
        .where((a) => a.state == AgentRunState.running)
        .length;
    final errorAgents = scopedAutomations
        .where((a) => a.state == AgentRunState.error)
        .length;
    final pendingApprovalAgents = scopedAutomations.fold<int>(
      0,
      (sum, a) => sum + a.pendingApprovalCount,
    );

    // Single source of truth for pending owner decisions (excluding system-wide halt,
    // which is already highlighted in Situação Geral & halted banner).
    final uniquePendingItems = intel.attentionItems
        .where((item) => item.id != 'att-halted')
        .toList();

    // Only real preparation drafts/briefs here (inReview is already in Precisa de você).
    final contentInPreparation = scopedContents
        .where(
          (c) =>
              c.status == ContentStatus.brief ||
              c.status == ContentStatus.draft,
        )
        .toList();

    // Filter out recent activity entries that merely echo active pendências above.
    final filteredActivities = domain.activities
        .where((a) {
          if (globalBrandFilter != 'all' &&
              a.brandId != null &&
              a.brandId != globalBrandFilter) {
            return false;
          }
          if ((intel.orphanedJobsCount > 0 || errorAgents > 0) &&
              a.id == 'act-1') {
            return false;
          }
          if (intel.candidateProductsCount > 0 && a.id == 'act-2') {
            return false;
          }
          if (intel.pendingHashCount > 0 && a.id == 'act-4') {
            return false;
          }
          return true;
        })
        .take(2)
        .map((a) => localizeActivity(a, lang))
        .toList();

    final scopedBrands = domain.brands
        .where((b) => globalBrandFilter == 'all' || b.id == globalBrandFilter)
        .map((b) => localizeBrand(b, lang))
        .toList();

    final scopeLabel = globalBrandFilter == 'all'
        ? t('nav.allBrands')
        : (scopedBrands.isNotEmpty
              ? scopedBrands.first.name
              : t('nav.allBrands'));

    final brandRollups = computeBrandRollups(
      scopedBrands,
      domain.channels,
      domain.products,
      domain.contents,
      domain.financeEntries,
      currency,
      excludeTest: excludeTestData,
    );

    final financeSeriesRes = buildOverviewFinanceSeries(
      domain.financeEntries,
      currency,
      brandId: globalBrandFilter,
      range: _chartRange,
      customStart: _customStart,
      customEnd: _customEnd,
      excludeTest: excludeTestData,
      includeProjection: true,
      mode: _chartMode,
    );

    final interactivePoints = financeSeriesRes.points.map((pt) {
      final shortDate = _shortDateLabel(pt.date, lang);
      return VyronTimeSeriesPoint(
        id: pt.id,
        label: pt.isProjection
            ? '$shortDate (${t('charts.projectionPrefix')})'
            : shortDate,
        fullDateLabel: formatDateForLang(pt.date, lang),
        isProjection: pt.isProjection,
        values: {
          'confirmed': pt.confirmedCommercial,
          'received': pt.receivedCash,
          'pending': pt.pendingCommissions,
          'projection': pt.projection,
          if (_comparePrev && financeSeriesRes.hasPreviousData)
            'previousConfirmed': pt.previousConfirmed,
        },
      );
    }).toList();

    final overviewSeriesConfig = <VyronSeriesConfig>[
      VyronSeriesConfig(
        id: 'confirmed',
        label: t('overview.chart.primary'),
        color: VyronColors.electricCobalt,
        areaFill: true,
      ),
      VyronSeriesConfig(
        id: 'received',
        label: t('overview.chart.secondary'),
        color: VyronColors.emerald,
      ),
      VyronSeriesConfig(
        id: 'pending',
        label: t('overview.chart.pending'),
        color: VyronColors.amber,
      ),
      VyronSeriesConfig(
        id: 'projection',
        label: t('overview.chart.tertiary'),
        color: VyronColors.titanium,
        dashed: true,
        isProjection: true,
      ),
      if (_comparePrev && financeSeriesRes.hasPreviousData)
        VyronSeriesConfig(
          id: 'previousConfirmed',
          label: t('charts.prevPeriodSeries'),
          color: VyronColors.cobaltTextDark,
          dashed: true,
        ),
    ];

    OverviewFinancePoint? selectedOverviewPoint;
    if (_selectedPointId != null) {
      for (final pt in financeSeriesRes.points) {
        if (pt.id == _selectedPointId) {
          selectedOverviewPoint = pt;
          break;
        }
      }
    }

    final selectedOverviewEntries = selectedOverviewPoint != null
        ? domain.financeEntries
              .where((e) => selectedOverviewPoint!.entryIds.contains(e.id))
              .map((e) => localizeFinanceEntry(e, lang))
              .toList()
        : const <FinanceEntry>[];

    BrandRollup? selectedBrandRollup;
    if (_selectedBrandChartId != null) {
      for (final r in brandRollups) {
        if (r.brand.id == _selectedBrandChartId) {
          selectedBrandRollup = r;
          break;
        }
      }
    }

    final brandBarItems = brandRollups.map((r) {
      return VyronComparisonBarItem(
        id: r.brand.id,
        label: r.brand.name,
        sublabel:
            '${labelValidationStage(r.brand.validationStage, lang)} · ${formatCompactNumberForLang(r.totalViews30d, lang)} ${t('overview.brands.viewsSuffix')}',
        value: r.confirmedCommercial,
        formattedValue: formatCurrencyForLang(
          r.confirmedCommercial,
          currency,
          lang,
        ),
        color: parseVyronHexColor(r.brand.accentColor),
        badge: labelBrandStatus(r.brand.status, lang),
      );
    }).toList();

    final coverageNote = _comparePrev && !financeSeriesRes.hasPreviousData
        ? t('charts.prevNoDataNote')
        : financeSeriesRes.window.hasSparseCoverage
        ? t('charts.coverageNote')
        : null;

    final isHalted = domain.systemControl.state == SystemControlStatus.halted;

    // Synthesize Section A (Situação geral) without ANY contradiction between
    // app availability, system control, automations running/paused, and pending items.
    late final String statusBadgeText;
    late final VyronMetricTone statusTone;
    late final String statusHeadline;
    late final String statusExplanation;
    late final String statusCtaLabel;
    late final NavModule statusCtaModule;

    if (!intel.hasData) {
      statusBadgeText = t('overview.status.badge.nodata');
      statusTone = VyronMetricTone.neutral;
      statusHeadline = intel.headline;
      statusExplanation = intel.explanation;
      statusCtaLabel = intel.primaryActionLabel;
      statusCtaModule = intel.primaryActionModule;
    } else if (isHalted) {
      statusBadgeText = t('overview.status.badge.halted');
      statusTone = VyronMetricTone.crimson;
      statusHeadline = intel.headline;
      statusExplanation = intel.explanation;
      statusCtaLabel = intel.primaryActionLabel;
      statusCtaModule = intel.primaryActionModule;
    } else if (uniquePendingItems.isNotEmpty) {
      final count = uniquePendingItems.length;
      statusBadgeText = runningAgents > 0
          ? t('overview.status.badge.runningAttention')
          : t('overview.status.badge.pausedAttention');
      statusTone = (errorAgents > 0 || intel.orphanedJobsCount > 0)
          ? VyronMetricTone.crimson
          : VyronMetricTone.amber;
      statusHeadline = count == 1
          ? t('overview.status.headline.attentionOne')
          : t('overview.status.headline.attentionMany', {'count': '$count'});
      if (errorAgents > 0 && runningAgents == 0) {
        statusExplanation = t('overview.status.desc.errorPaused');
      } else if (errorAgents > 0) {
        statusExplanation = t('overview.status.desc.errorRunning', {
          'running': '$runningAgents',
        });
      } else if (runningAgents > 0) {
        statusExplanation = t('overview.status.desc.runningAttention', {
          'running': '$runningAgents',
        });
      } else if (scopedAutomations.isNotEmpty) {
        statusExplanation = t('overview.status.desc.pausedAttention');
      } else {
        statusExplanation = uniquePendingItems.first.detail;
      }
      statusCtaLabel = uniquePendingItems.first.ctaLabel;
      statusCtaModule = uniquePendingItems.first.targetModule;
    } else if (scopedAutomations.isNotEmpty && runningAgents == 0) {
      statusBadgeText = t('overview.status.badge.pausedClean');
      statusTone = VyronMetricTone.cobalt;
      statusHeadline = t('overview.status.headline.pausedClean');
      statusExplanation = t('overview.status.desc.pausedClean');
      statusCtaLabel = t('overview.status.cta.viewAutomations');
      statusCtaModule = NavModule.automations;
    } else {
      statusBadgeText = runningAgents > 0
          ? t('overview.status.badge.healthy')
          : t('overview.status.badge.ready');
      statusTone = VyronMetricTone.emerald;
      statusHeadline = t('overview.status.headline.allGood');
      statusExplanation = runningAgents > 0
          ? t('overview.status.desc.allGoodRunning', {
              'running': '$runningAgents',
            })
          : t('overview.status.desc.allGoodQuiet');
      if (finance.receivedCashIn > 0) {
        statusCtaLabel = t('overview.summary.openFinance');
        statusCtaModule = NavModule.finance;
      } else {
        statusCtaLabel = t('overview.actions.analytics');
        statusCtaModule = NavModule.analytics;
      }
    }

    final quickControlButton = isHalted
        ? ElevatedButton.icon(
            key: const Key('overview-reconcile-resume-btn'),
            onPressed: () {
              notifier.reconcileJobsDemo();
              final res = notifier.resumeSystemControl(
                t('common.owner'),
                t('overview.haltReasonCard'),
              );
              if (!res.ok && res.reason != null && context.mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(res.reason!)));
              }
            },
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(0, 48),
              backgroundColor: VyronColors.emerald,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.play_arrow_rounded, size: 18),
            label: Text(t('overview.automations.reconcileResume')),
          )
        : VyronStopAllHoldButton(
            key: const Key('overview-quick-halt-btn'),
            expanded: true,
            label: t('controls.holdStopAll'),
            holdingLabel: t('controls.holdingStopAll'),
            onHoldCompleted: () => showSystemControlModal(
              context: context,
              mode: SystemControlModalMode.halt,
              language: lang,
              initialActor: domain.settings.ownerName,
            ),
          );

    // Non-duplicated quick access links (never repeat pending actions already in Precisa de você).
    final hasProductPending = uniquePendingItems.any(
      (item) => item.id == 'att-candidates',
    );
    final hasContentPending = uniquePendingItems.any(
      (item) => item.id == 'att-content-hash',
    );
    final usefulShortcuts = <_OverviewActionSpec>[
      _OverviewActionSpec(
        icon: Icons.account_balance_wallet_outlined,
        label: t('overview.actions.finance'),
        onTap: () => navigateToVyronModule(ref, NavModule.finance),
      ),
      _OverviewActionSpec(
        icon: Icons.bar_chart_rounded,
        label: t('overview.actions.analytics'),
        onTap: () => navigateToVyronModule(ref, NavModule.analytics),
      ),
      if (!hasContentPending && contentInPreparation.isNotEmpty)
        _OverviewActionSpec(
          icon: Icons.edit_note_rounded,
          label: t('overview.actions.content'),
          onTap: () => navigateToVyronModule(ref, NavModule.content),
        )
      else if (!hasProductPending)
        _OverviewActionSpec(
          icon: Icons.inventory_2_outlined,
          label: t('overview.actions.products'),
          onTap: () => navigateToVyronModule(ref, NavModule.products),
        ),
    ];

    // Section A: Situação geral
    final statusSection = KeyedSubtree(
      key: _statusSectionKey,
      child: _OverviewStatusCard(
        sectionLabel: t('overview.intel.title'),
        statusTag: statusBadgeText,
        headline: statusHeadline,
        explanation: statusExplanation,
        tone: statusTone,
        actionLabel: statusCtaLabel,
        onAction: () => navigateToVyronModule(ref, statusCtaModule),
      ),
    );

    // Section B: Caixa atual (single primary financial highlight + clean toggle for secondary numbers)
    final resultsSection = KeyedSubtree(
      key: _resultsSectionKey,
      child: _OverviewCurrentCashCard(
        key: const Key('overview-results-panel'),
        title: t('overview.summary.currentCashTitle'),
        explanation: t('overview.summary.currentCashExplain'),
        openFinanceLabel: t('overview.summary.openFinance'),
        netCashValue: formatCurrencyForLang(
          finance.netRealizedCash,
          currency,
          lang,
        ),
        isPositiveCash: finance.netRealizedCash > 0,
        isNegativeCash: finance.netRealizedCash < 0,
        receivedLabel: t('overview.summary.receivedLabel'),
        receivedValue: formatCurrencyForLang(
          finance.receivedCashIn,
          currency,
          lang,
        ),
        expensesLabel: t('overview.summary.expensesLabel'),
        expensesValue: formatCurrencyForLang(
          finance.expensesCashOut + finance.reinvestmentsCashOut,
          currency,
          lang,
        ),
        hasFinancialData: scopedFinanceEntries.isNotEmpty,
        noEntriesText: t('overview.summary.noEntries'),
        showMoreDetails: _showMoreFinance,
        moreDetailsLabel: _showMoreFinance
            ? t('overview.summary.moreDetailsHide')
            : t('overview.summary.moreDetailsShow'),
        onToggleMoreDetails: () =>
            setState(() => _showMoreFinance = !_showMoreFinance),
        confirmedLabel: t('overview.kpi.confirmedCommercial'),
        confirmedValue: formatCurrencyForLang(
          finance.confirmedCommercialResult,
          currency,
          lang,
        ),
        confirmedHelper: t('overview.kpi.confirmedHelper', {
          'amount': formatCurrencyForLang(
            finance.confirmedAwaitingPayout,
            currency,
            lang,
          ),
        }),
        pendingLabel: t('overview.kpi.pendingCommissions'),
        pendingValue: formatCurrencyForLang(
          finance.pendingCommissions,
          currency,
          lang,
        ),
        pendingHelper: t('overview.kpi.pendingHelper'),
        projectionText: finance.projectedFutureRevenue > 0
            ? t('overview.summary.projectionIsolated', {
                'amount': formatCurrencyForLang(
                  finance.projectedFutureRevenue,
                  currency,
                  lang,
                ),
              })
            : null,
        onTapFinance: () => navigateToVyronModule(ref, NavModule.finance),
      ),
    );

    // Section C: Precisa de você (single deduplicated source of pending decisions)
    final attentionSection = KeyedSubtree(
      key: _attentionSectionKey,
      child: _OverviewAttentionSection(
        sectionTitle: t('overview.attention.sectionTitle'),
        countLabel: uniquePendingItems.isNotEmpty
            ? t('overview.attention.countLabel', {
                'count': '${uniquePendingItems.length}',
              })
            : null,
        items: uniquePendingItems,
        isPausedOnly:
            uniquePendingItems.isEmpty &&
            scopedAutomations.isNotEmpty &&
            runningAgents == 0,
        pausedTitle: t('overview.attention.pausedTitle'),
        pausedDesc: t('overview.attention.pausedDesc'),
        viewAutomationsLabel: t('overview.attention.viewQueue'),
        healthyTitle: t('overview.attention.healthyTitle'),
        healthyDesc: t('overview.attention.healthyDesc'),
        onOpenAutomations: () =>
            navigateToVyronModule(ref, NavModule.automations),
        onSelectItem: (module) => navigateToVyronModule(ref, module),
      ),
    );

    // Section D: O que o Vyron está fazendo + Últimas novidades
    final workingSection = KeyedSubtree(
      key: _workingSectionKey,
      child: _HomeWorkingAndNewsPanel(
        key: const Key('overview-working-panel'),
        title: t('overview.working.title'),
        isHalted: isHalted,
        runningAgents: runningAgents,
        hasAutomations: scopedAutomations.isNotEmpty,
        pendingApprovalAgents: pendingApprovalAgents,
        errorAgents: errorAgents,
        contentInPrepCount: contentInPreparation.length,
        channelsCount: scopedChannels.length,
        automationsText: isHalted
            ? t('overview.summary.opsHalted')
            : runningAgents == 0
            ? t('overview.working.automationsPaused')
            : t('overview.working.automationsRow', {'running': '$runningAgents'}),
        contentRowText: t('overview.working.contentRow', {
          'count': '${contentInPreparation.length}',
        }),
        channelsRowText: t('overview.working.monitoringChannels', {
          'count': '${scopedChannels.length}',
        }),
        idleRowText: t('overview.working.idleRow'),
        recentTitle: t('overview.activity.conciseTitle'),
        fullHistoryLabel: t('overview.activity.fullHistory'),
        emptyActivityText: t('overview.activity.empty'),
        activities: filteredActivities,
        language: lang,
        humanizeDetail: _humanizeActivitySummary,
        onOpenAutomations: () =>
            navigateToVyronModule(ref, NavModule.automations),
        onOpenContent: () => navigateToVyronModule(ref, NavModule.content),
        onOpenChannels: () => navigateToVyronModule(ref, NavModule.channels),
        onOpenActivity: () => navigateToVyronModule(ref, NavModule.activity),
      ),
    );

    // Useful contextual shortcuts without pending duplication or STOP ALL competition
    final actionsSection = _HomeQuickAccess(
      key: const Key('overview-actions-panel'),
      title: t('overview.actions.usefulTitle'),
      actions: usefulShortcuts.take(2).toList(),
    );

    final financeChartPanel = VyronSurfacePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VyronSectionTitle(
            title: t('overview.chart.title'),
            subtitle: t('overview.chart.subtitle'),
          ),
          const SizedBox(height: 14),
          VyronChartTimeframeToolbar(
            language: lang,
            range: _chartRange,
            onRangeChange: (nextRange) {
              setState(() {
                _chartRange = nextRange;
                _selectedPointId = null;
              });
            },
            customStart: _customStart,
            customEnd: _customEnd,
            onCustomStartChange: (v) {
              setState(() {
                _customStart = v;
                _selectedPointId = null;
              });
            },
            onCustomEndChange: (v) {
              setState(() {
                _customEnd = v;
                _selectedPointId = null;
              });
            },
            comparePrevious: _comparePrev,
            onToggleComparePrevious: () =>
                setState(() => _comparePrev = !_comparePrev),
            hasPreviousData: financeSeriesRes.hasPreviousData,
            coverageNote: coverageNote,
            extraControls: VyronSegmentedControl<SeriesAggregationMode>(
              options: [
                VyronSegmentOption(
                  value: SeriesAggregationMode.cumulative,
                  label: t('overview.chart.modeCumulative'),
                ),
                VyronSegmentOption(
                  value: SeriesAggregationMode.daily,
                  label: t('overview.chart.modeDaily'),
                ),
              ],
              value: _chartMode,
              onChanged: (mode) => setState(() => _chartMode = mode),
            ),
          ),
          const SizedBox(height: 14),
          VyronInteractiveTimeSeriesChart(
            language: lang,
            points: interactivePoints,
            series: overviewSeriesConfig,
            formatValue: (v) => formatCurrencyForLang(v, currency, lang),
            formatYAxis: (v) => formatCompactCurrencyForLang(v, currency, lang),
            height: 235,
            semanticLabel: t('overview.chart.title'),
            selectedPointId: _selectedPointId,
            onSelectPoint: (pt, _) {
              setState(() {
                _selectedPointId = pt != null && _selectedPointId == pt.id
                    ? null
                    : pt?.id;
              });
            },
          ),
          if (selectedOverviewPoint != null) ...[
            const SizedBox(height: 12),
            _OverviewPointDrilldown(
              language: lang,
              currency: currency,
              point: selectedOverviewPoint,
              entries: selectedOverviewEntries,
              brands: domain.brands,
              onClose: () => setState(() => _selectedPointId = null),
            ),
          ],
        ],
      ),
    );

    final brandPerformancePanel = VyronSurfacePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VyronSectionTitle(
            title: t('overview.brands.title'),
            subtitle: t('overview.brands.subtitle'),
            trailing: TextButton(
              onPressed: () => navigateToVyronModule(ref, NavModule.brands),
              child: Text(t('overview.brands.manage')),
            ),
          ),
          const SizedBox(height: 12),
          VyronInteractiveComparisonChart(
            language: lang,
            items: brandBarItems,
            selectedId: _selectedBrandChartId,
            onSelect: (bar) => setState(() {
              _selectedBrandChartId = bar?.id;
            }),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: palette.panelBorder)),
            ),
            child: selectedBrandRollup != null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: parseVyronHexColor(
                                selectedBrandRollup.brand.accentColor,
                              ),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              selectedBrandRollup.brand.name,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ),
                          TextButton(
                            onPressed: () =>
                                setState(() => _selectedBrandChartId = null),
                            child: Text(t('common.close')),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        t('overview.brands.selectedSummary', {
                          'received': formatCurrencyForLang(
                            selectedBrandRollup.receivedCash,
                            currency,
                            lang,
                          ),
                          'pending': formatCurrencyForLang(
                            selectedBrandRollup.pendingCommissions,
                            currency,
                            lang,
                          ),
                          'products':
                              '${selectedBrandRollup.approvedProductsCount}',
                        }),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: palette.textMuted,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton(
                            onPressed: () => notifier.setGlobalBrandFilter(
                              selectedBrandRollup!.brand.id,
                            ),
                            child: Text(t('overview.brands.isolateBrand')),
                          ),
                          ElevatedButton(
                            onPressed: () => navigateToVyronModule(
                              ref,
                              NavModule.brands,
                              brandId: selectedBrandRollup!.brand.id,
                              setBrandId: true,
                            ),
                            child: Text(t('overview.brands.openBrand')),
                          ),
                        ],
                      ),
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          t('overview.brands.filterHint'),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: palette.textMuted,
                                fontSize: 12.5,
                              ),
                        ),
                      ),
                      if (globalBrandFilter != 'all')
                        TextButton(
                          onPressed: () => notifier.setGlobalBrandFilter('all'),
                          child: Text(t('overview.brands.clearFilter')),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );

    final miniItems = <_OverviewMiniItem>[
      _OverviewMiniItem(
        section: _OverviewMiniSection.status,
        key: const Key('overview-mini-nav-status'),
        label: t('overview.miniNav.status'),
        targetKey: _statusSectionKey,
      ),
      _OverviewMiniItem(
        section: _OverviewMiniSection.results,
        key: const Key('overview-mini-nav-results'),
        label: t('overview.miniNav.results'),
        targetKey: _resultsSectionKey,
      ),
      _OverviewMiniItem(
        section: _OverviewMiniSection.attention,
        key: const Key('overview-mini-nav-attention'),
        label: t('overview.miniNav.attention'),
        badgeCount: uniquePendingItems.length,
        targetKey: _attentionSectionKey,
      ),
      _OverviewMiniItem(
        section: _OverviewMiniSection.working,
        key: const Key('overview-mini-nav-working'),
        label: t('overview.miniNav.working'),
        targetKey: _workingSectionKey,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Slim header: compact greeting + readable clickable scope/period/currency summary
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                _greetingText(lang, domain.settings.ownerName),
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontSize: isWide ? 24 : 20,
                  letterSpacing: -0.35,
                ),
              ),
            ),
            if (!excludeTestData)
              VyronToneBadge(
                label: t('overview.testDataIncluded'),
                tone: VyronMetricTone.amber,
              ),
          ],
        ),
        const SizedBox(height: 6),
        InkWell(
          key: const Key('overview-scope-chip'),
          onTap: () => _showHomeFilterSheet(
            context,
            language: lang,
            brands: domain.brands,
            selectedBrandId: globalBrandFilter,
            selectedPeriod: globalPeriodFilter,
            selectedCurrency: currency,
            notifier: notifier,
          ),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Icon(Icons.tune_rounded, size: 14, color: palette.cobaltText),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    t('overview.scopeSummary', {
                      'scope': scopeLabel,
                      'period': _periodHumanLabel(globalPeriodFilter, lang),
                      'currency': currency.wire,
                    }),
                    style: TextStyle(
                      fontFamily: VyronTypography.sans,
                      fontSize: 12.5,
                      color: palette.textMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  t('overview.scopeChange'),
                  style: TextStyle(
                    fontFamily: VyronTypography.sans,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: palette.cobaltText,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Discreet internal section jump menu (4 short anchors, scrolls with page)
        Semantics(
          label: t('overview.miniNav.aria'),
          child: _OverviewMiniMenu(
            key: const Key('overview-mini-menu'),
            items: miniItems,
            activeSection: _activeMiniSection,
            onTapItem: (item) => _scrollToSection(item.section, item.targetKey),
          ),
        ),
        const SizedBox(height: 16),

        if (isWide) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 6, child: statusSection),
              const SizedBox(width: 16),
              Expanded(flex: 6, child: resultsSection),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 7, child: attentionSection),
              const SizedBox(width: 16),
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    workingSection,
                    const SizedBox(height: 16),
                    actionsSection,
                  ],
                ),
              ),
            ],
          ),
        ] else ...[
          statusSection,
          const SizedBox(height: 16),
          resultsSection,
          const SizedBox(height: 16),
          attentionSection,
          const SizedBox(height: 16),
          workingSection,
          const SizedBox(height: 16),
          actionsSection,
        ],
        const SizedBox(height: 18),

        // Secondary charts & brand comparison collapsed by default on both Desktop & Mobile
        VyronDisclosureSection(
          key: const Key('overview-explore-disclosure'),
          title: t('overview.explore.title'),
          subtitle: t('overview.explore.subtitle'),
          leadingIcon: Icons.analytics_outlined,
          initiallyExpanded: false,
          child: isWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 7, child: financeChartPanel),
                    const SizedBox(width: 16),
                    Expanded(flex: 5, child: brandPerformancePanel),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    financeChartPanel,
                    const SizedBox(height: 14),
                    brandPerformancePanel,
                  ],
                ),
        ),
        const SizedBox(height: 12),

        // System safeguards & discreet STOP ALL access (collapsed unless halted)
        VyronDisclosureSection(
          key: const Key('overview-safeguards-disclosure'),
          title: t('overview.safeguards.title'),
          subtitle: t('overview.safeguards.subtitle'),
          leadingIcon: Icons.verified_user_outlined,
          badge: labelSystemControlState(domain.systemControl.state, lang),
          badgeTone: domain.systemControl.state == SystemControlStatus.active
              ? VyronMetricTone.emerald
              : VyronMetricTone.crimson,
          initiallyExpanded: isHalted,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  final cols = w >= 860 ? 4 : (w >= 520 ? 2 : 1);
                  final colW = (w - (cols - 1) * 16) / cols;
                  return Wrap(
                    spacing: 16,
                    runSpacing: 14,
                    children: [
                      SizedBox(
                        width: colW,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t('overview.readiness.implementedTitle'),
                              style: Theme.of(
                                context,
                              ).textTheme.labelLarge?.copyWith(fontSize: 12.5),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              t('overview.readiness.implementedDesc'),
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    fontSize: 12,
                                    color: palette.textMuted,
                                    height: 1.4,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: colW,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t('overview.readiness.integrationTitle'),
                              style: Theme.of(
                                context,
                              ).textTheme.labelLarge?.copyWith(fontSize: 12.5),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              t('overview.readiness.integrationDesc', {
                                'count': intel.pendingHashCount,
                              }),
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    fontSize: 12,
                                    color: palette.textMuted,
                                    height: 1.4,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: colW,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t('overview.readiness.controlTitle'),
                              style: Theme.of(
                                context,
                              ).textTheme.labelLarge?.copyWith(fontSize: 12.5),
                            ),
                            const SizedBox(height: 4),
                            VyronStatusLabel(
                              status: labelSystemControlState(
                                domain.systemControl.state,
                                lang,
                              ),
                              statusKey: domain.systemControl.state.wire,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${domain.systemControl.phaseBPublicAllowed ? t('common.publicOp') : t('common.privateEnv')} · ${domain.systemControl.publishingEnabled ? t('overview.readiness.publishingOn') : t('overview.readiness.publishingOff')}',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    fontSize: 12,
                                    color: palette.textMuted,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: colW,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t('overview.readiness.executorTitle'),
                              style: Theme.of(
                                context,
                              ).textTheme.labelLarge?.copyWith(fontSize: 12.5),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              intel.orphanedJobsCount > 0
                                  ? t('overview.readiness.orphanCount', {
                                      'count': intel.orphanedJobsCount,
                                    })
                                  : t('overview.readiness.reconciledCount', {
                                      'count': domain.jobRuns.length,
                                    }),
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    fontSize: 12,
                                    color: palette.textMuted,
                                  ),
                            ),
                            const SizedBox(height: 8),
                            InkWell(
                              onTap: () =>
                                  navigateToVyronModule(ref, NavModule.settings),
                              child: Text(
                                t('overview.readiness.viewMatrix'),
                                style: TextStyle(
                                  fontFamily: VyronTypography.sans,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: palette.cobaltText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              Divider(height: 1, color: palette.panelBorder),
              const SizedBox(height: 14),
              Text(
                t('overview.safeguards.stopAllHint'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  color: palette.textMuted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 10),
              quickControlButton,
            ],
          ),
        ),
      ],
    );
  }
}

class _OverviewMiniItem {
  const _OverviewMiniItem({
    required this.section,
    required this.key,
    required this.label,
    required this.targetKey,
    this.badgeCount = 0,
  });

  final _OverviewMiniSection section;
  final Key key;
  final String label;
  final GlobalKey targetKey;
  final int badgeCount;
}

class _OverviewMiniMenu extends StatelessWidget {
  const _OverviewMiniMenu({
    super.key,
    required this.items,
    required this.activeSection,
    required this.onTapItem,
  });

  final List<_OverviewMiniItem> items;
  final _OverviewMiniSection activeSection;
  final ValueChanged<_OverviewMiniItem> onTapItem;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.panelBorder)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              () {
                final item = items[i];
                final active = item.section == activeSection;
                return InkWell(
                  key: item.key,
                  onTap: () => onTapItem(item),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 36),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          width: 2,
                          color: active
                              ? VyronColors.electricCobalt
                              : Colors.transparent,
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item.label,
                          style: TextStyle(
                            fontFamily: VyronTypography.sans,
                            fontSize: 13,
                            fontWeight: active
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: active
                                ? palette.cobaltText
                                : palette.textMuted,
                          ),
                        ),
                        if (item.badgeCount > 0) ...[
                          const SizedBox(width: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: VyronColors.amber.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${item.badgeCount}',
                              style: TextStyle(
                                fontFamily: VyronTypography.mono,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? VyronColors.amberDarkText
                                    : VyronColors.amberLightText,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }(),
            ],
          ],
        ),
      ),
    );
  }
}

class _OverviewStatusCard extends StatelessWidget {
  const _OverviewStatusCard({
    required this.sectionLabel,
    required this.statusTag,
    required this.headline,
    required this.explanation,
    required this.tone,
    required this.actionLabel,
    required this.onAction,
  });

  final String sectionLabel;
  final String statusTag;
  final String headline;
  final String explanation;
  final VyronMetricTone tone;
  final String actionLabel;
  final VoidCallback onAction;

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

    return Container(
      key: const Key('overview-intelligence-hero'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF191F2A), palette.surface]
              : [
                  palette.surface,
                  VyronColors.electricCobalt.withValues(alpha: 0.03),
                ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: accentColor.withValues(alpha: isDark ? 0.36 : 0.28),
        ),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: accentColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    sectionLabel,
                    style: TextStyle(
                      fontFamily: VyronTypography.sans,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: palette.textMuted,
                    ),
                  ),
                ],
              ),
              VyronToneBadge(label: statusTag, tone: tone),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            headline,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontSize: 18, height: 1.28),
          ),
          const SizedBox(height: 6),
          Text(
            explanation,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: palette.textMuted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: ElevatedButton.icon(
              key: const Key('overview-status-cta'),
              onPressed: onAction,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(0, 44),
                backgroundColor: VyronColors.electricCobalt,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.arrow_forward_rounded, size: 16),
              label: Text(actionLabel),
            ),
          ),
        ],
      ),
    );
  }
}

class _OverviewCurrentCashCard extends StatelessWidget {
  const _OverviewCurrentCashCard({
    super.key,
    required this.title,
    required this.explanation,
    required this.openFinanceLabel,
    required this.netCashValue,
    required this.isPositiveCash,
    required this.isNegativeCash,
    required this.receivedLabel,
    required this.receivedValue,
    required this.expensesLabel,
    required this.expensesValue,
    required this.hasFinancialData,
    required this.noEntriesText,
    required this.showMoreDetails,
    required this.moreDetailsLabel,
    required this.onToggleMoreDetails,
    required this.confirmedLabel,
    required this.confirmedValue,
    required this.confirmedHelper,
    required this.pendingLabel,
    required this.pendingValue,
    required this.pendingHelper,
    required this.projectionText,
    required this.onTapFinance,
  });

  final String title;
  final String explanation;
  final String openFinanceLabel;
  final String netCashValue;
  final bool isPositiveCash;
  final bool isNegativeCash;
  final String receivedLabel;
  final String receivedValue;
  final String expensesLabel;
  final String expensesValue;
  final bool hasFinancialData;
  final String noEntriesText;
  final bool showMoreDetails;
  final String moreDetailsLabel;
  final VoidCallback onToggleMoreDetails;
  final String confirmedLabel;
  final String confirmedValue;
  final String confirmedHelper;
  final String pendingLabel;
  final String pendingValue;
  final String pendingHelper;
  final String? projectionText;
  final VoidCallback onTapFinance;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cashColor = isNegativeCash
        ? (isDark ? VyronColors.crimsonDarkText : VyronColors.crimsonLightText)
        : isPositiveCash
        ? (isDark ? VyronColors.emeraldDarkText : VyronColors.emeraldLightText)
        : palette.textPrimary;
    final cobaltMetric = isDark
        ? VyronColors.cobaltMetricDark
        : VyronColors.electricCobalt;
    final amberMetric = isDark
        ? VyronColors.amberDarkText
        : VyronColors.amberLightText;

    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.panelBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onTapFinance,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: Theme.of(
                            context,
                          ).textTheme.titleSmall?.copyWith(fontSize: 14),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            openFinanceLabel,
                            style: TextStyle(
                              fontFamily: VyronTypography.sans,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: palette.cobaltText,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 12,
                            color: palette.cobaltText,
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (!hasFinancialData) ...[
                    Text(
                      noEntriesText,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: palette.textMuted,
                      ),
                    ),
                  ] else ...[
                    Text(
                      netCashValue,
                      style: TextStyle(
                        fontFamily: VyronTypography.mono,
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                        color: cashColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      explanation,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 12.5,
                        color: palette.textMuted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 18,
                      runSpacing: 6,
                      children: [
                        _CompactCashPair(
                          label: receivedLabel,
                          value: receivedValue,
                        ),
                        _CompactCashPair(
                          label: expensesLabel,
                          value: expensesValue,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (hasFinancialData) ...[
            Divider(height: 1, color: palette.panelBorder),
            InkWell(
              key: const Key('overview-finance-details-toggle'),
              onTap: onToggleMoreDetails,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        moreDetailsLabel,
                        style: TextStyle(
                          fontFamily: VyronTypography.sans,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: palette.textMuted,
                        ),
                      ),
                    ),
                    Icon(
                      showMoreDetails
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      size: 18,
                      color: palette.textMuted,
                    ),
                  ],
                ),
              ),
            ),
            if (showMoreDetails) ...[
              Divider(height: 1, color: palette.panelBorder),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final stackRows = constraints.maxWidth < 330;
                        final confirmedCol = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              confirmedLabel,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: palette.textMuted,
                                    fontSize: 12,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              confirmedValue,
                              style: TextStyle(
                                fontFamily: VyronTypography.mono,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: cobaltMetric,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              confirmedHelper,
                              style: TextStyle(
                                fontFamily: VyronTypography.sans,
                                fontSize: 12,
                                color: palette.textMuted,
                              ),
                            ),
                          ],
                        );
                        final pendingCol = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              pendingLabel,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: palette.textMuted,
                                    fontSize: 12,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              pendingValue,
                              style: TextStyle(
                                fontFamily: VyronTypography.mono,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: amberMetric,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              pendingHelper,
                              style: TextStyle(
                                fontFamily: VyronTypography.sans,
                                fontSize: 12,
                                color: palette.textMuted,
                              ),
                            ),
                          ],
                        );
                        if (stackRows) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              confirmedCol,
                              const SizedBox(height: 12),
                              pendingCol,
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: confirmedCol),
                            const SizedBox(width: 16),
                            Expanded(child: pendingCol),
                          ],
                        );
                      },
                    ),
                    if (projectionText != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        projectionText!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: palette.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _CompactCashPair extends StatelessWidget {
  const _CompactCashPair({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label: ',
            style: TextStyle(
              fontFamily: VyronTypography.sans,
              fontSize: 12.5,
              color: palette.textMuted,
            ),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              fontFamily: VyronTypography.mono,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _OverviewAttentionSection extends StatelessWidget {
  const _OverviewAttentionSection({
    required this.sectionTitle,
    required this.countLabel,
    required this.items,
    required this.isPausedOnly,
    required this.pausedTitle,
    required this.pausedDesc,
    required this.viewAutomationsLabel,
    required this.healthyTitle,
    required this.healthyDesc,
    required this.onOpenAutomations,
    required this.onSelectItem,
  });

  final String sectionTitle;
  final String? countLabel;
  final List<VyronPriorityAttentionItem> items;
  final bool isPausedOnly;
  final String pausedTitle;
  final String pausedDesc;
  final String viewAutomationsLabel;
  final String healthyTitle;
  final String healthyDesc;
  final VoidCallback onOpenAutomations;
  final ValueChanged<NavModule> onSelectItem;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return VyronSurfacePanel(
      key: const Key('overview-attention-panel'),
      padding: VyronPanelPadding.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VyronSectionTitle(
            title: sectionTitle,
            trailing: countLabel != null
                ? VyronToneBadge(
                    label: countLabel!,
                    tone: items.first.tone == VyronIntelligenceTone.crimson
                        ? VyronMetricTone.crimson
                        : items.first.tone == VyronIntelligenceTone.amber
                        ? VyronMetricTone.amber
                        : VyronMetricTone.cobalt,
                    monospace: true,
                  )
                : null,
          ),
          const SizedBox(height: 10),
          if (items.isEmpty && isPausedOnly)
            Row(
              key: const Key('overview-attention-calm'),
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pausedTitle,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        pausedDesc,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: palette.textMuted,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton(
                  onPressed: onOpenAutomations,
                  child: Text(viewAutomationsLabel),
                ),
              ],
            )
          else if (items.isEmpty)
            Row(
              key: const Key('overview-attention-calm'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.check_circle_outline_rounded,
                    size: 18,
                    color: isDark
                        ? VyronColors.emeraldDarkText
                        : VyronColors.emeraldLightText,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        healthyTitle,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        healthyDesc,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: palette.textMuted,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            )
          else
            for (var i = 0; i < items.length; i++)
              Builder(
                builder: (context) {
                  final item = items[i];
                  final itemColor = switch (item.tone) {
                    VyronIntelligenceTone.crimson =>
                      isDark
                          ? VyronColors.crimsonDarkText
                          : VyronColors.crimsonLightText,
                    VyronIntelligenceTone.amber =>
                      isDark
                          ? VyronColors.amberDarkText
                          : VyronColors.amberLightText,
                    VyronIntelligenceTone.cobalt => palette.cobaltText,
                    VyronIntelligenceTone.emerald =>
                      isDark
                          ? VyronColors.emeraldDarkText
                          : VyronColors.emeraldLightText,
                    VyronIntelligenceTone.neutral => palette.textMuted,
                  };
                  return VyronSectionDividerRow(
                    showTopBorder: i > 0,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: itemColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: Theme.of(context).textTheme.titleSmall
                                    ?.copyWith(fontSize: 13.5),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.detail,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: palette.textMuted,
                                      fontSize: 12.5,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        TextButton(
                          onPressed: () => onSelectItem(item.targetModule),
                          child: Text(item.ctaLabel),
                        ),
                      ],
                    ),
                  );
                },
              ),
        ],
      ),
    );
  }
}

class _HomeWorkingAndNewsPanel extends StatelessWidget {
  const _HomeWorkingAndNewsPanel({
    super.key,
    required this.title,
    required this.isHalted,
    required this.runningAgents,
    required this.hasAutomations,
    required this.pendingApprovalAgents,
    required this.errorAgents,
    required this.contentInPrepCount,
    required this.channelsCount,
    required this.automationsText,
    required this.contentRowText,
    required this.channelsRowText,
    required this.idleRowText,
    required this.recentTitle,
    required this.fullHistoryLabel,
    required this.emptyActivityText,
    required this.activities,
    required this.language,
    required this.humanizeDetail,
    required this.onOpenAutomations,
    required this.onOpenContent,
    required this.onOpenChannels,
    required this.onOpenActivity,
  });

  final String title;
  final bool isHalted;
  final int runningAgents;
  final bool hasAutomations;
  final int pendingApprovalAgents;
  final int errorAgents;
  final int contentInPrepCount;
  final int channelsCount;
  final String automationsText;
  final String contentRowText;
  final String channelsRowText;
  final String idleRowText;
  final String recentTitle;
  final String fullHistoryLabel;
  final String emptyActivityText;
  final List<ActivityEvent> activities;
  final UiLanguage language;
  final String Function(String raw) humanizeDetail;
  final VoidCallback onOpenAutomations;
  final VoidCallback onOpenContent;
  final VoidCallback onOpenChannels;
  final VoidCallback onOpenActivity;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final allQuiet =
        !isHalted &&
        runningAgents == 0 &&
        contentInPrepCount == 0 &&
        channelsCount == 0;

    return VyronSurfacePanel(
      padding: VyronPanelPadding.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VyronSectionTitle(title: title),
          const SizedBox(height: 10),
          if (allQuiet)
            _WorkingStatusRow(
              icon: Icons.check_circle_outline_rounded,
              iconColor: isDark
                  ? VyronColors.emeraldDarkText
                  : VyronColors.emeraldLightText,
              label: idleRowText,
              onTap: onOpenAutomations,
            )
          else ...[
            if (hasAutomations || isHalted)
              _WorkingStatusRow(
                icon: isHalted || runningAgents == 0
                    ? Icons.pause_circle_outline_rounded
                    : Icons.auto_mode_rounded,
                iconColor: isHalted || errorAgents > 0
                    ? (isDark
                          ? VyronColors.crimsonDarkText
                          : VyronColors.crimsonLightText)
                    : pendingApprovalAgents > 0 || runningAgents == 0
                    ? (isDark
                          ? VyronColors.amberDarkText
                          : VyronColors.amberLightText)
                    : (isDark
                          ? VyronColors.emeraldDarkText
                          : VyronColors.emeraldLightText),
                label: automationsText,
                onTap: onOpenAutomations,
              ),
            if (contentInPrepCount > 0) ...[
              if (hasAutomations || isHalted)
                Divider(height: 1, color: palette.panelBorder),
              _WorkingStatusRow(
                icon: Icons.edit_note_rounded,
                iconColor: palette.cobaltText,
                label: contentRowText,
                onTap: onOpenContent,
              ),
            ],
            if (channelsCount > 0) ...[
              if (hasAutomations || isHalted || contentInPrepCount > 0)
                Divider(height: 1, color: palette.panelBorder),
              _WorkingStatusRow(
                icon: Icons.campaign_outlined,
                iconColor: palette.cobaltText,
                label: channelsRowText,
                onTap: onOpenChannels,
              ),
            ],
          ],
          const SizedBox(height: 10),
          Divider(height: 1, color: palette.panelBorder),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  recentTitle,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontSize: 13,
                    color: palette.textMuted,
                  ),
                ),
              ),
              TextButton(
                onPressed: onOpenActivity,
                child: Text(fullHistoryLabel),
              ),
            ],
          ),
          if (activities.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                emptyActivityText,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.textMuted,
                  fontSize: 12.5,
                ),
              ),
            )
          else
            for (var i = 0; i < activities.length; i++)
              Builder(
                builder: (context) {
                  final act = activities[i];
                  final sevColor = switch (act.severity) {
                    ActivitySeverity.error =>
                      isDark
                          ? VyronColors.crimsonDarkText
                          : VyronColors.crimsonLightText,
                    ActivitySeverity.warning =>
                      isDark
                          ? VyronColors.amberDarkText
                          : VyronColors.amberLightText,
                    ActivitySeverity.success =>
                      isDark
                          ? VyronColors.emeraldDarkText
                          : VyronColors.emeraldLightText,
                    ActivitySeverity.info => palette.cobaltText,
                  };
                  return VyronSectionDividerRow(
                    showTopBorder: i > 0,
                    onTap: onOpenActivity,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: sevColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                humanizeDetail(act.action),
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                humanizeDetail(act.detail),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: palette.textMuted,
                                      fontSize: 12.5,
                                      height: 1.35,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          formatDateForLang(
                            act.timestamp.split('T').first,
                            language,
                          ),
                          style: TextStyle(
                            fontFamily: VyronTypography.mono,
                            fontSize: 11.5,
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
        ],
      ),
    );
  }
}

class _WorkingStatusRow extends StatelessWidget {
  const _WorkingStatusRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Icon(icon, size: 18, color: iconColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: palette.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OverviewActionSpec {
  const _OverviewActionSpec({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

class _HomeQuickAccess extends StatelessWidget {
  const _HomeQuickAccess({
    super.key,
    required this.title,
    required this.actions,
  });

  final String title;
  final List<_OverviewActionSpec> actions;

  @override
  Widget build(BuildContext context) {
    return VyronSurfacePanel(
      padding: VyronPanelPadding.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VyronSectionTitle(title: title),
          const SizedBox(height: 10),
          for (var i = 0; i < actions.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _HomeActionButton(
              icon: actions[i].icon,
              label: actions[i].label,
              onTap: actions[i].onTap,
            ),
          ],
        ],
      ),
    );
  }
}

class _HomeActionButton extends StatelessWidget {
  const _HomeActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        constraints: const BoxConstraints(minHeight: 46),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: palette.surfaceAlt.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: palette.panelBorder),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: palette.cobaltText),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: palette.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _OverviewPointDrilldown extends StatelessWidget {
  const _OverviewPointDrilldown({
    required this.language,
    required this.currency,
    required this.point,
    required this.entries,
    required this.brands,
    required this.onClose,
  });

  final UiLanguage language;
  final CurrencyCode currency;
  final OverviewFinancePoint point;
  final List<FinanceEntry> entries;
  final List<Brand> brands;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      key: const Key('overview-chart-drilldown'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? VyronColors.obsidianBlack : VyronColors.coolWhite,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: VyronColors.electricCobalt.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      translate(language, 'overview.chart.drillTitle', {
                        'date': formatDateForLang(point.date, language),
                      }),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (point.isProjection)
                      VyronToneBadge(
                        label: translate(
                          language,
                          'overview.chart.drillProjectionNote',
                        ),
                        tone: VyronMetricTone.amber,
                      ),
                  ],
                ),
              ),
              Text(
                translate(language, 'overview.chart.drillCount', {
                  'count': '${entries.length}',
                }),
                style: TextStyle(
                  fontFamily: VyronTypography.mono,
                  fontSize: 12,
                  color: palette.textMuted,
                ),
              ),
              IconButton(
                onPressed: onClose,
                icon: const Icon(Icons.close_rounded, size: 16),
                tooltip: translate(language, 'common.close'),
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                padding: EdgeInsets.zero,
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (entries.isEmpty)
            Text(
              translate(language, 'overview.chart.drillEmpty'),
              style: TextStyle(fontSize: 12.5, color: palette.textMuted),
            )
          else
            for (var i = 0; i < entries.length; i++)
              Builder(
                builder: (context) {
                  final e = entries[i];
                  return VyronSectionDividerRow(
                    showTopBorder: i > 0,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                e.description,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${brands.cast<Brand?>().firstWhere((b) => b?.id == e.brandId, orElse: () => null)?.name ?? e.brandId} · ${labelFinanceType(e.type, language)} · ${labelCommissionStage(e.stage, language)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              formatCurrencyForLang(
                                convertCurrency(e.amount, e.currency, currency),
                                currency,
                                language,
                              ),
                              style: TextStyle(
                                fontFamily: VyronTypography.mono,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: palette.textPrimary,
                              ),
                            ),
                            if (e.currency != currency)
                              Text(
                                formatCurrencyForLang(
                                  e.amount,
                                  e.currency,
                                  language,
                                ),
                                style: TextStyle(
                                  fontFamily: VyronTypography.mono,
                                  fontSize: 11,
                                  color: palette.textMuted,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
        ],
      ),
    );
  }
}
