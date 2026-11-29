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

class OverviewScreen extends ConsumerStatefulWidget {
  const OverviewScreen({super.key});

  @override
  ConsumerState<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends ConsumerState<OverviewScreen> {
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

  String _humanizeActivitySummary(String raw) {
    // Strip raw technical markers (hashes, internal IDs, dry-run prefixes) from executive Home preview.
    var text = raw.replaceAll(
      RegExp(r'\s*\(?SHA-?256[:\s#a-fA-F0-9.\-]*\)?', caseSensitive: false),
      '',
    );
    text = text.replaceAll(RegExp(r'\s*#[0-9a-fA-F]{4,}'), '');
    text = text.replaceAll(
      RegExp(r'\b(dry[-\s]?run|dryRun)\b[:\s-]*', caseSensitive: false),
      '',
    );
    text = text.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
    return text.isEmpty ? raw : text;
  }

  VyronMetricTone _mapIntelTone(VyronIntelligenceTone tone) {
    return switch (tone) {
      VyronIntelligenceTone.neutral => VyronMetricTone.neutral,
      VyronIntelligenceTone.cobalt => VyronMetricTone.cobalt,
      VyronIntelligenceTone.emerald => VyronMetricTone.emerald,
      VyronIntelligenceTone.amber => VyronMetricTone.amber,
      VyronIntelligenceTone.crimson => VyronMetricTone.crimson,
    };
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(vyronStateProvider);
    final notifier = ref.read(vyronStateProvider.notifier);
    final domain = appState.domain;
    final lang = domain.settings.uiLanguage;
    final palette = context.vyronColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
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

    final finance = calculateFinanceSummary(
      domain.financeEntries,
      currency,
      brandId: globalBrandFilter,
      period: globalPeriodFilter,
      excludeTest: excludeTestData,
    );

    final efficiency = computeOperationalEfficiency(
      finance,
      domain.contents,
      brandId: globalBrandFilter,
    );

    final intel = computeOverviewIntelligence(
      domain,
      brandFilter: globalBrandFilter,
      period: globalPeriodFilter,
      excludeTest: excludeTestData,
      language: lang,
    );

    final filteredProducts = domain.products.where((p) {
      if (excludeTestData && p.isTest) return false;
      if (globalBrandFilter != 'all' &&
          p.brandId != globalBrandFilter &&
          !p.linkedBrandIds.contains(globalBrandFilter)) {
        return false;
      }
      return true;
    }).toList();

    final filteredContents = domain.contents
        .where(
          (c) => globalBrandFilter == 'all' || c.brandId == globalBrandFilter,
        )
        .toList();

    final filteredActivities = domain.activities
        .where(
          (a) =>
              globalBrandFilter == 'all' ||
              a.brandId == null ||
              a.brandId == globalBrandFilter,
        )
        .take(isWide ? 4 : 3)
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

    final productsInAnalysis = filteredProducts
        .where((p) => p.status == ProductStatus.candidate)
        .map((p) => localizeProduct(p, lang))
        .toList();

    final contentInProduction = filteredContents
        .where(
          (c) =>
              c.status == ContentStatus.brief ||
              c.status == ContentStatus.draft ||
              c.status == ContentStatus.inReview,
        )
        .toList();

    final runningAgents = domain.automations
        .where((a) => a.state == AgentRunState.running)
        .length;
    final errorAgents = domain.automations
        .where((a) => a.state == AgentRunState.error)
        .length;
    final pendingApprovalAgents = domain.automations.fold<int>(
      0,
      (sum, a) => sum + a.pendingApprovalCount,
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

    final opsStatusText = switch (intel.healthState) {
      VyronOpsHealthState.halted => t('overview.summary.opsHalted'),
      VyronOpsHealthState.attention => t('overview.summary.opsAttention', {
        'count': intel.attentionItems.length,
      }),
      VyronOpsHealthState.paused => t('overview.summary.opsPaused'),
      VyronOpsHealthState.healthy => t('overview.summary.opsActive', {
        'agents': runningAgents,
      }),
    };

    final opsDotColor = switch (intel.healthState) {
      VyronOpsHealthState.halted => VyronColors.crimsonDarkText,
      VyronOpsHealthState.attention => VyronColors.amberDarkText,
      VyronOpsHealthState.paused => palette.textMuted,
      VyronOpsHealthState.healthy => VyronColors.emerald,
    };

    final confidenceText = !intel.hasData
        ? t('overview.intel.confidenceLow')
        : financeSeriesRes.window.hasSparseCoverage
        ? t('overview.intel.confidenceLimited', {
            'period': globalPeriodFilter.wire,
          })
        : t('overview.intel.confidenceHigh', {
            'period': globalPeriodFilter.wire,
          });

    final visibleAttentionItems = intel.attentionItems
        .take(isWide ? 4 : 3)
        .toList();
    final showAttentionSection =
        visibleAttentionItems.isNotEmpty ||
        intel.healthState == VyronOpsHealthState.paused;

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
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: palette.textMuted),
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
                              ?.copyWith(color: palette.textMuted),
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

    final quickControlButton =
        domain.systemControl.state == SystemControlStatus.active
        ? OutlinedButton.icon(
            key: const Key('overview-quick-halt-btn'),
            onPressed: () {
              notifier.haltSystemControl(
                t('common.owner'),
                t('overview.haltReasonCard'),
              );
            },
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 40),
              foregroundColor: isDark
                  ? VyronColors.crimsonDarkText
                  : VyronColors.crimsonLightText,
              side: BorderSide(
                color: VyronColors.crimson.withValues(alpha: 0.4),
              ),
            ),
            icon: const Icon(Icons.pause_circle_outline, size: 16),
            label: Text(t('overview.automations.quickHalt')),
          )
        : ElevatedButton.icon(
            key: const Key('overview-reconcile-resume-btn'),
            onPressed: () {
              notifier.reconcileJobsDemo();
              final res = notifier.resumeSystemControl(
                t('common.owner'),
                t('overview.haltReasonCard'),
              );
              if (!res.ok && res.reason != null && context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(res.reason!)));
              }
            },
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(0, 40),
              backgroundColor: VyronColors.emerald,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.play_arrow_rounded, size: 18),
            label: Text(t('overview.automations.reconcileResume')),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // A. Compact Contextual Header
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _greetingText(lang, domain.settings.ownerName),
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(fontSize: isWide ? 26 : 22, letterSpacing: -0.4),
            ),
            const SizedBox(height: 4),
            Text(
              t('overview.homeSubtitle', {
                'scope': scopeLabel,
                'period': globalPeriodFilter.wire,
                'currency': currency.wire,
              }),
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: palette.textMuted),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // B. Business & Financial Summary (Strict Real Cash vs Commercial Isolation)
        _OverviewExecutiveSummary(
          title: t('overview.summary.title'),
          netCashLabel: t('overview.kpi.netCash'),
          netCashValue: formatCurrencyForLang(
            finance.netRealizedCash,
            currency,
            lang,
          ),
          isPositiveCash: finance.netRealizedCash >= 0,
          grossInLabel: t('overview.summary.grossIn'),
          grossInValue: formatCurrencyForLang(
            finance.receivedCashIn,
            currency,
            lang,
          ),
          paidOutLabel: t('overview.summary.paidOut'),
          paidOutValue: formatCurrencyForLang(
            finance.expensesCashOut + finance.reinvestmentsCashOut,
            currency,
            lang,
          ),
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
          opsStatusText: opsStatusText,
          opsDotColor: opsDotColor,
          efficiencyText: efficiency.realizedCashPerHour != null
              ? t('overview.summary.efficiencyTag', {
                  'value': formatCurrencyForLang(
                    efficiency.realizedCashPerHour!,
                    currency,
                    lang,
                  ),
                })
              : null,
          onTapFinance: () => navigateToVyronModule(ref, NavModule.finance),
          onTapAnalytics: () => navigateToVyronModule(ref, NavModule.analytics),
        ),
        const SizedBox(height: 16),

        // C. Vyron Intelligence (Main Protagonist)
        _OverviewIntelligenceHero(
          sectionTitle: t('overview.intel.title'),
          confidenceLabel: confidenceText,
          headline: intel.headline,
          explanation: intel.explanation,
          tone: _mapIntelTone(intel.tone),
          evidence: intel.evidence,
          actionLabel: intel.primaryActionLabel,
          onAction: () => navigateToVyronModule(ref, intel.primaryActionModule),
        ),

        // D. Attention & Decisions (Strictly Adaptive — Omitted when Healthy)
        if (showAttentionSection) ...[
          const SizedBox(height: 18),
          VyronSectionTitle(
            title: t('overview.attention.sectionTitle'),
            trailing: visibleAttentionItems.isNotEmpty
                ? VyronToneBadge(
                    label: t('overview.attention.countLabel', {
                      'count': '${visibleAttentionItems.length}',
                    }),
                    tone: _mapIntelTone(visibleAttentionItems.first.tone),
                    monospace: true,
                  )
                : null,
          ),
          const SizedBox(height: 10),
          VyronSurfacePanel(
            padding: VyronPanelPadding.sm,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (visibleAttentionItems.isEmpty)
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t('overview.attention.pausedTitle'),
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              t('overview.attention.pausedDesc'),
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: palette.textMuted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton(
                        onPressed: () =>
                            navigateToVyronModule(ref, NavModule.automations),
                        child: Text(t('overview.attention.viewQueue')),
                      ),
                    ],
                  )
                else
                  for (var i = 0; i < visibleAttentionItems.length; i++)
                    Builder(
                      builder: (context) {
                        final item = visibleAttentionItems[i];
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
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(fontSize: 13.5),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      item.detail,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: palette.textMuted),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              TextButton(
                                onPressed: () => navigateToVyronModule(
                                  ref,
                                  item.targetModule,
                                ),
                                child: Text(item.ctaLabel),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),

        // E. Concise Recent Activity (Human-Readable, No Technical Jargon)
        VyronSectionTitle(
          title: t('overview.activity.conciseTitle'),
          trailing: TextButton(
            onPressed: () => navigateToVyronModule(ref, NavModule.activity),
            child: Text(t('overview.activity.fullHistory')),
          ),
        ),
        const SizedBox(height: 8),
        VyronSurfacePanel(
          padding: VyronPanelPadding.sm,
          child: filteredActivities.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    t('overview.activity.empty'),
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: palette.textMuted),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < filteredActivities.length; i++)
                      Builder(
                        builder: (context) {
                          final act = filteredActivities[i];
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
                            onTap: () =>
                                navigateToVyronModule(ref, NavModule.activity),
                            padding: const EdgeInsets.symmetric(vertical: 10),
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
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        act.action,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelLarge
                                            ?.copyWith(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _humanizeActivitySummary(act.detail),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: palette.textMuted,
                                              height: 1.35,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  formatDateForLang(
                                    act.timestamp.split('T').first,
                                    lang,
                                  ),
                                  style: TextStyle(
                                    fontFamily: VyronTypography.mono,
                                    fontSize: 11,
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
        ),
        const SizedBox(height: 18),

        // F. Desktop Executive Charts & Queues vs Mobile Progressive Disclosure
        if (isWide) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 7, child: financeChartPanel),
              const SizedBox(width: 16),
              Expanded(flex: 5, child: brandPerformancePanel),
            ],
          ),
          const SizedBox(height: 16),
          _OverviewOperationalQueuesRow(
            language: lang,
            productsInAnalysis: productsInAnalysis,
            contentInProduction: contentInProduction,
            brands: domain.brands,
            runningAgents: runningAgents,
            pendingApprovalAgents: pendingApprovalAgents,
            errorAgents: errorAgents,
            systemControl: domain.systemControl,
            quickControlButton: quickControlButton,
            onNavigateModule: (module) => navigateToVyronModule(ref, module),
            onOpenProduct: (id) => navigateToVyronModule(
              ref,
              NavModule.products,
              productId: id,
              setProductId: true,
            ),
            onOpenContent: (id) => navigateToVyronModule(
              ref,
              NavModule.content,
              contentId: id,
              setContentId: true,
              contentSubView: ContentSubView.studio,
            ),
            onOpenCalendar: () => navigateToVyronModule(
              ref,
              NavModule.content,
              contentSubView: ContentSubView.calendar,
            ),
          ),
          const SizedBox(height: 16),
        ] else ...[
          VyronDisclosureSection(
            title: t('overview.explore.title'),
            subtitle: t('overview.explore.subtitle'),
            leadingIcon: Icons.analytics_outlined,
            initiallyExpanded: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                financeChartPanel,
                const SizedBox(height: 14),
                brandPerformancePanel,
                const SizedBox(height: 14),
                SizedBox(width: double.infinity, child: quickControlButton),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Operational Readiness & Safeguards (Collapsed by default)
        VyronDisclosureSection(
          title: t('overview.safeguards.title'),
          subtitle: t('overview.safeguards.subtitle'),
          leadingIcon: Icons.verified_user_outlined,
          badge: labelSystemControlState(domain.systemControl.state, lang),
          badgeTone: domain.systemControl.state == SystemControlStatus.active
              ? VyronMetricTone.emerald
              : VyronMetricTone.crimson,
          initiallyExpanded: false,
          child: LayoutBuilder(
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
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(fontSize: 12),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          t('overview.readiness.implementedDesc'),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                fontSize: 11.5,
                                color: palette.textMuted,
                                height: 1.35,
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
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(fontSize: 12),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          t('overview.readiness.integrationDesc', {
                            'count': intel.pendingHashCount,
                          }),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                fontSize: 11.5,
                                color: palette.textMuted,
                                height: 1.35,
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
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(fontSize: 12),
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
                                fontSize: 11,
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
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(fontSize: 12),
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
                                fontSize: 11,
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
                              fontSize: 12,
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
        ),
      ],
    );
  }
}

class _OverviewExecutiveSummary extends StatelessWidget {
  const _OverviewExecutiveSummary({
    required this.title,
    required this.netCashLabel,
    required this.netCashValue,
    required this.isPositiveCash,
    required this.grossInLabel,
    required this.grossInValue,
    required this.paidOutLabel,
    required this.paidOutValue,
    required this.confirmedLabel,
    required this.confirmedValue,
    required this.confirmedHelper,
    required this.pendingLabel,
    required this.pendingValue,
    required this.pendingHelper,
    required this.opsStatusText,
    required this.opsDotColor,
    required this.efficiencyText,
    required this.onTapFinance,
    required this.onTapAnalytics,
  });

  final String title;
  final String netCashLabel;
  final String netCashValue;
  final bool isPositiveCash;
  final String grossInLabel;
  final String grossInValue;
  final String paidOutLabel;
  final String paidOutValue;
  final String confirmedLabel;
  final String confirmedValue;
  final String confirmedHelper;
  final String pendingLabel;
  final String pendingValue;
  final String pendingHelper;
  final String opsStatusText;
  final Color opsDotColor;
  final String? efficiencyText;
  final VoidCallback onTapFinance;
  final VoidCallback onTapAnalytics;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cashColor = isPositiveCash
        ? (isDark ? VyronColors.emeraldDarkText : VyronColors.emeraldLightText)
        : (isDark ? VyronColors.crimsonDarkText : VyronColors.crimsonLightText);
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
            child: ColoredBox(
              color: palette.surfaceAlt.withValues(alpha: isDark ? 0.16 : 0.3),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            netCashLabel,
                            style: TextStyle(
                              fontFamily: VyronTypography.sans,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: palette.textMuted,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 13,
                          color: palette.textMuted,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      netCashValue,
                      style: TextStyle(
                        fontFamily: VyronTypography.mono,
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                        color: cashColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 16,
                      runSpacing: 4,
                      children: [
                        _CompactCashPair(
                          label: grossInLabel,
                          value: grossInValue,
                        ),
                        _CompactCashPair(
                          label: paidOutLabel,
                          value: paidOutValue,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Divider(height: 1, color: palette.panelBorder),
          LayoutBuilder(
            builder: (context, constraints) {
              final stackRows = constraints.maxWidth < 330;
              final confirmedCell = InkWell(
                onTap: onTapFinance,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        confirmedLabel,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: palette.textMuted),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        confirmedValue,
                        style: TextStyle(
                          fontFamily: VyronTypography.mono,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: cobaltMetric,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        confirmedHelper,
                        style: TextStyle(
                          fontFamily: VyronTypography.sans,
                          fontSize: 11,
                          color: palette.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              );

              final pendingCell = InkWell(
                onTap: onTapFinance,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 18, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pendingLabel,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: palette.textMuted),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        pendingValue,
                        style: TextStyle(
                          fontFamily: VyronTypography.mono,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: amberMetric,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        pendingHelper,
                        style: TextStyle(
                          fontFamily: VyronTypography.sans,
                          fontSize: 11,
                          color: palette.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              );

              if (stackRows) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    confirmedCell,
                    Divider(height: 1, color: palette.panelBorder),
                    pendingCell,
                  ],
                );
              }

              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: confirmedCell),
                    VerticalDivider(width: 1, color: palette.panelBorder),
                    Expanded(child: pendingCell),
                  ],
                ),
              );
            },
          ),
          Divider(height: 1, color: palette.panelBorder),
          InkWell(
            onTap: onTapAnalytics,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: opsDotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      opsStatusText,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (efficiencyText != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      efficiencyText!,
                      style: TextStyle(
                        fontFamily: VyronTypography.mono,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: palette.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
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
              fontSize: 12,
              color: palette.textMuted,
            ),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              fontFamily: VyronTypography.mono,
              fontSize: 12,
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

class _OverviewIntelligenceHero extends StatelessWidget {
  const _OverviewIntelligenceHero({
    required this.sectionTitle,
    required this.confidenceLabel,
    required this.headline,
    required this.explanation,
    required this.tone,
    required this.evidence,
    required this.actionLabel,
    required this.onAction,
  });

  final String sectionTitle;
  final String confidenceLabel;
  final String headline;
  final String explanation;
  final VyronMetricTone tone;
  final List<VyronSpotlightEvidence> evidence;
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
      VyronMetricTone.cobalt => VyronColors.electricCobalt,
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
          color: accentColor.withValues(alpha: isDark ? 0.34 : 0.25),
        ),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.insights_rounded, size: 16, color: accentColor),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      sectionTitle,
                      style: TextStyle(
                        fontFamily: VyronTypography.sans,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: tone == VyronMetricTone.cobalt
                            ? palette.cobaltText
                            : accentColor,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                confidenceLabel,
                style: TextStyle(
                  fontFamily: VyronTypography.mono,
                  fontSize: 11,
                  color: palette.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            headline,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontSize: 17.5, height: 1.28),
          ),
          const SizedBox(height: 6),
          Text(
            explanation,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: palette.textMuted, height: 1.45),
          ),
          if (evidence.isNotEmpty) ...[
            const SizedBox(height: 14),
            Divider(height: 1, color: palette.panelBorder),
            const SizedBox(height: 12),
            Wrap(
              spacing: 18,
              runSpacing: 8,
              children: [
                for (final ev in evidence)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        ev.label,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: palette.textMuted, fontSize: 11),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        ev.value,
                        style: TextStyle(
                          fontFamily: VyronTypography.mono,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: palette.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: ElevatedButton.icon(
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

class _OverviewOperationalQueuesRow extends StatelessWidget {
  const _OverviewOperationalQueuesRow({
    required this.language,
    required this.productsInAnalysis,
    required this.contentInProduction,
    required this.brands,
    required this.runningAgents,
    required this.pendingApprovalAgents,
    required this.errorAgents,
    required this.systemControl,
    required this.quickControlButton,
    required this.onNavigateModule,
    required this.onOpenProduct,
    required this.onOpenContent,
    required this.onOpenCalendar,
  });

  final UiLanguage language;
  final List<Product> productsInAnalysis;
  final List<ContentItem> contentInProduction;
  final List<Brand> brands;
  final int runningAgents;
  final int pendingApprovalAgents;
  final int errorAgents;
  final SystemControlState systemControl;
  final Widget quickControlButton;
  final ValueChanged<NavModule> onNavigateModule;
  final ValueChanged<String> onOpenProduct;
  final ValueChanged<String> onOpenContent;
  final VoidCallback onOpenCalendar;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    String t(String key, [Map<String, Object?>? params]) =>
        translate(language, key, params);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cols = w >= 980 ? 3 : 1;
        final panelW = (w - (cols - 1) * 14) / cols;

        final productsPanel = VyronSurfacePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              VyronSectionTitle(
                title: t('overview.products.title'),
                trailing: TextButton(
                  onPressed: () => onNavigateModule(NavModule.products),
                  child: Text(t('overview.products.viewAll')),
                ),
              ),
              const SizedBox(height: 6),
              if (productsInAnalysis.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    t('overview.products.empty'),
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: palette.textMuted),
                  ),
                )
              else
                for (var i = 0; i < productsInAnalysis.take(3).length; i++) ...[
                  Builder(
                    builder: (context) {
                      final prod = productsInAnalysis[i];
                      return VyronSectionDividerRow(
                        showTopBorder: i > 0,
                        onTap: () => onOpenProduct(prod.id),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    prod.name,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge
                                        ?.copyWith(fontSize: 13),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${prod.platform} · ${prod.category} · ${prod.currency.wire}',
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          fontSize: 11,
                                          color: palette.textMuted,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  prod.opportunityScore != null
                                      ? '${prod.opportunityScore}/100'
                                      : t('common.na'),
                                  style: TextStyle(
                                    fontFamily: VyronTypography.mono,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: palette.cobaltText,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  labelProductGradeBadge(
                                    prod.qualityGrade,
                                    language,
                                  ),
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        fontSize: 10.5,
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
            ],
          ),
        );

        final contentPanel = VyronSurfacePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              VyronSectionTitle(
                title: t('overview.content.title'),
                trailing: TextButton(
                  onPressed: onOpenCalendar,
                  child: Text(t('overview.content.calendar')),
                ),
              ),
              const SizedBox(height: 6),
              if (contentInProduction.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    t('content.queueEmpty'),
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: palette.textMuted),
                  ),
                )
              else
                for (
                  var i = 0;
                  i < contentInProduction.take(3).length;
                  i++
                ) ...[
                  Builder(
                    builder: (context) {
                      final item = contentInProduction[i];
                      final loc = localizeContentDisplay(item, language);
                      Brand? brand;
                      for (final b in brands) {
                        if (b.id == item.brandId) {
                          brand = b;
                          break;
                        }
                      }
                      return VyronSectionDividerRow(
                        showTopBorder: i > 0,
                        onTap: () => onOpenContent(item.id),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${brand?.name ?? item.brandId} · ${labelContentFormat(item.format, language)}',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    fontSize: 11,
                                    color: palette.textMuted,
                                  ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              loc.title,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(fontSize: 13),
                            ),
                            const SizedBox(height: 5),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: VyronStatusLabel(
                                    status: labelContentStatus(
                                      item.status,
                                      language,
                                    ),
                                    statusKey: item.status.wire,
                                  ),
                                ),
                                Text(
                                  formatDateForLang(
                                    item.scheduledDate,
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
            ],
          ),
        );

        final automationsPanel = VyronSurfacePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              VyronSectionTitle(
                title: t('overview.automations.title'),
                trailing: TextButton(
                  onPressed: () => onNavigateModule(NavModule.automations),
                  child: Text(t('overview.automations.cta')),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _InlineCounter(
                      value: '$runningAgents',
                      label: t('overview.automations.running'),
                      valueColor: palette.textPrimary,
                    ),
                  ),
                  Expanded(
                    child: _InlineCounter(
                      value: '$pendingApprovalAgents',
                      label: t('overview.automations.approvals'),
                      valueColor: isDark
                          ? VyronColors.amberDarkText
                          : VyronColors.amberLightText,
                    ),
                  ),
                  Expanded(
                    child: _InlineCounter(
                      value: '$errorAgents',
                      label: t('overview.automations.failures'),
                      valueColor: isDark
                          ? VyronColors.crimsonDarkText
                          : VyronColors.crimsonLightText,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              VyronSectionDividerRow(
                showTopBorder: true,
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('overview.automations.stateLabel', {
                        'state': labelSystemControlState(
                          systemControl.state,
                          language,
                        ),
                      }),
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(fontSize: 12),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      localizeSystemControlReason(
                        systemControl.reason,
                        language,
                      ),
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(fontSize: 11, color: palette.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              quickControlButton,
            ],
          ),
        );

        return Wrap(
          spacing: 14,
          runSpacing: 14,
          children: [
            SizedBox(width: panelW, child: productsPanel),
            SizedBox(width: panelW, child: contentPanel),
            SizedBox(width: panelW, child: automationsPanel),
          ],
        );
      },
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
                        fontSize: 12,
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
                  fontSize: 11,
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
              style: TextStyle(fontSize: 12, color: palette.textMuted),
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
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${brands.cast<Brand?>().firstWhere((b) => b?.id == e.brandId, orElse: () => null)?.name ?? e.brandId} · ${labelFinanceType(e.type, language)} · ${labelCommissionStage(e.stage, language)}',
                                style: TextStyle(
                                  fontSize: 11,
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
                                fontSize: 12,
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
                                  fontSize: 10,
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

class _InlineCounter extends StatelessWidget {
  const _InlineCounter({
    required this.value,
    required this.label,
    required this.valueColor,
  });

  final String value;
  final String label;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontFamily: VyronTypography.mono,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: valueColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: palette.textMuted),
          ),
        ],
      ),
    );
  }
}
