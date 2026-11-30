import 'package:flutter_test/flutter_test.dart';
import 'package:vyron/data/seed_data.dart';
import 'package:vyron/domain/intelligence/overview_intelligence.dart';
import 'package:vyron/domain/models/content_channel_finance_models.dart';
import 'package:vyron/domain/models/operations_settings_models.dart';
import 'package:vyron/domain/models/vyron_enums.dart';

VyronState _calmState(VyronState base) {
  return base.copyWith(
    systemControl: base.systemControl.copyWith(
      state: SystemControlStatus.active,
    ),
    jobRuns: base.jobRuns
        .map(
          (j) =>
              (j.status == JobRunStatus.running ||
                  j.status == JobRunStatus.unknown)
              ? j.copyWith(status: JobRunStatus.succeeded)
              : j,
        )
        .toList(),
    automations: base.automations
        .map(
          (a) => a.copyWith(
            state: AgentRunState.running,
            pendingApprovalCount: 0,
            clearPendingSummary: true,
          ),
        )
        .toList(),
    contents: base.contents
        .map(
          (c) =>
              (c.status == ContentStatus.inReview ||
                  c.status == ContentStatus.approved)
              ? c.copyWith(status: ContentStatus.published)
              : c,
        )
        .toList(),
    products: base.products
        .map(
          (p) => p.status == ProductStatus.candidate
              ? p.copyWith(status: ProductStatus.approved)
              : p,
        )
        .toList(),
  );
}

void main() {
  group('Overview & Analytics Intelligence Synthesis', () {
    test('reports insufficientData when no scoped data exists', () {
      final base = buildInitialVyronState();
      final emptyDomain = base.copyWith(
        brands: const [],
        products: const [],
        contents: const [],
        channels: const [],
        financeEntries: const [],
      );

      final pt = computeOverviewIntelligence(
        emptyDomain,
        brandFilter: 'all',
        period: PeriodFilter.d30,
        excludeTest: true,
        language: UiLanguage.ptBR,
      );
      expect(pt.hasData, isFalse);
      expect(pt.spotlightKind, VyronIntelligenceKind.insufficientData);
      expect(pt.tone, VyronIntelligenceTone.neutral);
      expect(pt.headline, 'Ainda faltam dados nesse filtro');

      final en = computeOverviewIntelligence(
        emptyDomain,
        brandFilter: 'unknown-brand',
        period: PeriodFilter.d7,
        excludeTest: true,
        language: UiLanguage.enUS,
      );
      expect(en.hasData, isFalse);
      expect(en.spotlightKind, VyronIntelligenceKind.insufficientData);
      expect(en.headline, 'Not enough data in this filter yet');
    });

    test('prioritizes systemHalted with halted healthState', () {
      final base = _calmState(buildInitialVyronState());
      final halted = base.copyWith(
        systemControl: base.systemControl.copyWith(
          state: SystemControlStatus.halted,
        ),
      );

      final report = computeOverviewIntelligence(
        halted,
        brandFilter: 'all',
        period: PeriodFilter.d30,
        excludeTest: true,
        language: UiLanguage.ptBR,
      );

      expect(report.healthState, VyronOpsHealthState.halted);
      expect(report.spotlightKind, VyronIntelligenceKind.systemHalted);
      expect(report.tone, VyronIntelligenceTone.crimson);
      expect(report.primaryActionModule, NavModule.automations);
      expect(
        report.attentionItems.any((item) => item.id == 'att-halted'),
        isTrue,
      );
    });

    test(
      'surfaces orphanedJobs when system is active with stalled job runs',
      () {
        final base = _calmState(buildInitialVyronState());
        final withOrphan = base.copyWith(
          jobRuns: [
            ...base.jobRuns,
            const JobRun(
              id: 999,
              taskName: JobTaskName.productsImport,
              mode: JobMode.dryRun,
              status: JobRunStatus.running,
              startedAt: '2026-11-20T09:00:00Z',
              recordsProcessed: 0,
              summary: 'Orphaned task',
            ),
          ],
        );

        final report = computeOverviewIntelligence(
          withOrphan,
          brandFilter: 'all',
          period: PeriodFilter.d30,
          excludeTest: true,
          language: UiLanguage.enUS,
        );

        expect(report.healthState, VyronOpsHealthState.attention);
        expect(report.spotlightKind, VyronIntelligenceKind.orphanedJobs);
        expect(report.orphanedJobsCount, 1);
        expect(report.tone, VyronIntelligenceTone.amber);
        expect(report.evidence.first.value, contains('#999'));
      },
    );

    test('surfaces pendingHashReviews before commercial momentum', () {
      final base = _calmState(buildInitialVyronState());
      final original = base.contents.first;
      final withInReview = base.copyWith(
        contents: [
          original.copyWith(status: ContentStatus.inReview),
          ...base.contents.skip(1),
        ],
      );

      final report = computeOverviewIntelligence(
        withInReview,
        brandFilter: 'all',
        period: PeriodFilter.d30,
        excludeTest: true,
        language: UiLanguage.ptBR,
      );

      expect(report.healthState, VyronOpsHealthState.attention);
      expect(report.spotlightKind, VyronIntelligenceKind.pendingHashReviews);
      expect(report.pendingHashCount, greaterThanOrEqualTo(1));
      expect(report.primaryActionModule, NavModule.content);
    });

    test(
      'surfaces candidateProducts when no cash or confirmed results exist',
      () {
        final base = _calmState(buildInitialVyronState());
        final withCandidate = base.copyWith(
          financeEntries: const [],
          products: [
            base.products.first.copyWith(status: ProductStatus.candidate),
            ...base.products.skip(1),
          ],
        );

        final report = computeOverviewIntelligence(
          withCandidate,
          brandFilter: 'all',
          period: PeriodFilter.d30,
          excludeTest: true,
          language: UiLanguage.enUS,
        );

        expect(report.healthState, VyronOpsHealthState.attention);
        expect(report.spotlightKind, VyronIntelligenceKind.candidateProducts);
        expect(report.candidateProductsCount, 1);
        expect(report.tone, VyronIntelligenceTone.cobalt);
        expect(report.primaryActionModule, NavModule.products);
      },
    );

    test(
      'surfaces pendingCommercialRatio when pending exceeds received cash',
      () {
        final base = _calmState(buildInitialVyronState());
        final pendingHeavy = base.copyWith(
          financeEntries: [
            FinanceEntry(
              id: 'fin-test-pend',
              brandId: base.brands.first.id,
              platform: 'Amazon Associates',
              description: 'Pending heavy',
              type: FinanceEntryType.commission,
              stage: CommissionStage.pending,
              amount: 4500,
              currency: base.settings.baseCurrency,
              date: '2026-11-18',
            ),
            FinanceEntry(
              id: 'fin-test-rec',
              brandId: base.brands.first.id,
              platform: 'Amazon Associates',
              description: 'Small received',
              type: FinanceEntryType.commission,
              stage: CommissionStage.received,
              amount: 500,
              currency: base.settings.baseCurrency,
              date: '2026-11-18',
            ),
          ],
        );

        final report = computeOverviewIntelligence(
          pendingHeavy,
          brandFilter: 'all',
          period: PeriodFilter.m12,
          excludeTest: true,
          language: UiLanguage.ptBR,
        );

        expect(
          report.spotlightKind,
          VyronIntelligenceKind.pendingCommercialRatio,
        );
        expect(report.tone, VyronIntelligenceTone.amber);
        expect(report.primaryActionModule, NavModule.finance);
      },
    );

    test('excludes test finance entries when excludeTest is true', () {
      final base = _calmState(buildInitialVyronState());
      final withTestCash = base.copyWith(
        financeEntries: [
          FinanceEntry(
            id: 'fin-only-test',
            brandId: base.brands.first.id,
            platform: 'Sandbox',
            description: 'Synthetic cash',
            type: FinanceEntryType.commission,
            stage: CommissionStage.received,
            amount: 99999,
            currency: base.settings.baseCurrency,
            date: '2026-11-18',
            isTest: true,
          ),
        ],
      );

      final excludedReport = computeOverviewIntelligence(
        withTestCash,
        brandFilter: 'all',
        period: PeriodFilter.m12,
        excludeTest: true,
        language: UiLanguage.ptBR,
      );
      expect(
        excludedReport.spotlightKind,
        isNot(VyronIntelligenceKind.realizedMomentum),
      );

      final includedReport = computeOverviewIntelligence(
        withTestCash,
        brandFilter: 'all',
        period: PeriodFilter.m12,
        excludeTest: false,
        language: UiLanguage.ptBR,
      );
      expect(
        includedReport.spotlightKind,
        VyronIntelligenceKind.realizedMomentum,
      );
    });

    test(
      'reports realizedMomentum and healthyOperations / paused health states',
      () {
        final base = _calmState(buildInitialVyronState());
        final realized = base.copyWith(
          financeEntries: [
            FinanceEntry(
              id: 'fin-real-1',
              brandId: base.brands.first.id,
              platform: 'Amazon',
              description: 'Confirmed & received',
              type: FinanceEntryType.commission,
              stage: CommissionStage.received,
              amount: 1200,
              currency: base.settings.baseCurrency,
              date: '2026-11-18',
            ),
          ],
        );

        final momentumReport = computeOverviewIntelligence(
          realized,
          brandFilter: 'all',
          period: PeriodFilter.m12,
          excludeTest: true,
          language: UiLanguage.enUS,
        );
        expect(momentumReport.healthState, VyronOpsHealthState.healthy);
        expect(
          momentumReport.spotlightKind,
          VyronIntelligenceKind.realizedMomentum,
        );
        expect(momentumReport.tone, VyronIntelligenceTone.emerald);

        final pausedClean = base.copyWith(
          financeEntries: const [],
          automations: base.automations
              .map((a) => a.copyWith(state: AgentRunState.paused))
              .toList(),
        );
        final healthyIdleReport = computeOverviewIntelligence(
          pausedClean,
          brandFilter: 'all',
          period: PeriodFilter.d30,
          excludeTest: true,
          language: UiLanguage.ptBR,
        );
        expect(healthyIdleReport.healthState, VyronOpsHealthState.paused);
        expect(
          healthyIdleReport.spotlightKind,
          VyronIntelligenceKind.healthyOperations,
        );
        expect(healthyIdleReport.primaryActionModule, NavModule.analytics);
      },
    );

    test(
      'computeAnalyticsSignals distinguishes empty scope and tracked signals',
      () {
        final base = buildInitialVyronState();
        final emptySignals = computeAnalyticsSignals(
          base.copyWith(channels: const [], contents: const []),
          brandFilter: 'all',
          period: PeriodFilter.d30,
          excludeTest: true,
          language: UiLanguage.ptBR,
        );
        expect(emptySignals.hasData, isFalse);
        expect(emptySignals.signals, isEmpty);

        final activeSignals = computeAnalyticsSignals(
          base,
          brandFilter: 'all',
          period: PeriodFilter.d30,
          excludeTest: true,
          language: UiLanguage.enUS,
        );
        expect(activeSignals.hasData, isTrue);
        expect(activeSignals.signals, isNotEmpty);
        expect(
          activeSignals.signals.any((s) => s.id == 'sig-top-growth'),
          isTrue,
        );
        final ctrSignal = activeSignals.signals.where(
          (s) => s.id == 'sig-ctr-estimate',
        );
        if (ctrSignal.isNotEmpty) {
          expect(ctrSignal.first.isEstimate, isTrue);
        }
      },
    );
  });
}
