import '../../core/i18n/formatters.dart';
import '../rules/vyron_rules.dart';
import '../models/brand_product_models.dart';
import '../models/operations_settings_models.dart';
import '../models/vyron_enums.dart';

enum VyronOpsHealthState { healthy, attention, paused, halted }

enum VyronIntelligenceKind {
  insufficientData,
  systemHalted,
  orphanedJobs,
  pendingHashReviews,
  candidateProducts,
  pendingCommercialRatio,
  realizedMomentum,
  healthyOperations,
}

enum VyronIntelligenceTone { neutral, cobalt, emerald, amber, crimson }

class VyronPriorityAttentionItem {
  const VyronPriorityAttentionItem({
    required this.id,
    required this.title,
    required this.detail,
    required this.targetModule,
    required this.ctaLabel,
    required this.tone,
  });

  final String id;
  final String title;
  final String detail;
  final NavModule targetModule;
  final String ctaLabel;
  final VyronIntelligenceTone tone;
}

class VyronSpotlightEvidence {
  const VyronSpotlightEvidence({required this.label, required this.value});

  final String label;
  final String value;
}

class OverviewIntelligenceReport {
  const OverviewIntelligenceReport({
    required this.healthState,
    required this.spotlightKind,
    required this.tone,
    required this.hasData,
    required this.headline,
    required this.explanation,
    required this.evidence,
    required this.primaryActionLabel,
    required this.primaryActionModule,
    required this.attentionItems,
    required this.orphanedJobsCount,
    required this.pendingHashCount,
    required this.candidateProductsCount,
    required this.agentApprovalsCount,
  });

  final VyronOpsHealthState healthState;
  final VyronIntelligenceKind spotlightKind;
  final VyronIntelligenceTone tone;
  final bool hasData;
  final String headline;
  final String explanation;
  final List<VyronSpotlightEvidence> evidence;
  final String primaryActionLabel;
  final NavModule primaryActionModule;
  final List<VyronPriorityAttentionItem> attentionItems;
  final int orphanedJobsCount;
  final int pendingHashCount;
  final int candidateProductsCount;
  final int agentApprovalsCount;
}

class AnalyticsSignalItem {
  const AnalyticsSignalItem({
    required this.id,
    required this.title,
    required this.detail,
    required this.metricValue,
    required this.tone,
    this.isEstimate = false,
  });

  final String id;
  final String title;
  final String detail;
  final String metricValue;
  final VyronIntelligenceTone tone;
  final bool isEstimate;
}

class AnalyticsSignalSummary {
  const AnalyticsSignalSummary({
    required this.hasData,
    required this.headline,
    required this.subheadline,
    required this.signals,
  });

  final bool hasData;
  final String headline;
  final String subheadline;
  final List<AnalyticsSignalItem> signals;
}

bool _matchesBrand(String itemBrandId, String brandFilter) {
  return brandFilter == 'all' || itemBrandId == brandFilter;
}

bool _matchesProductBrand(Product p, String brandFilter) {
  if (brandFilter == 'all') return true;
  return p.brandId == brandFilter || p.linkedBrandIds.contains(brandFilter);
}

OverviewIntelligenceReport computeOverviewIntelligence(
  VyronState domain, {
  required String brandFilter,
  required PeriodFilter period,
  required bool excludeTest,
  required UiLanguage language,
}) {
  final en = language == UiLanguage.enUS;
  final currency = domain.settings.baseCurrency;
  final startDate = getPeriodStartDate(period);

  final scopedFinance = domain.financeEntries.where((e) {
    if (excludeTest && e.isTest) return false;
    if (!_matchesBrand(e.brandId, brandFilter)) return false;
    if (!e.isProjection && e.date.compareTo(startDate) < 0) return false;
    return true;
  }).toList();

  final scopedProducts = domain.products
      .where(
        (p) =>
            (!excludeTest || !p.isTest) && _matchesProductBrand(p, brandFilter),
      )
      .toList();

  final scopedContents = domain.contents
      .where((c) => _matchesBrand(c.brandId, brandFilter))
      .toList();

  final scopedChannels = domain.channels
      .where((c) => _matchesBrand(c.brandId, brandFilter))
      .toList();

  final scopedAutomations = domain.automations.where((a) {
    if (brandFilter == 'all') return true;
    return a.brandScope == 'all' || a.brandScope == brandFilter;
  }).toList();

  final fin = calculateFinanceSummary(
    domain.financeEntries,
    currency,
    brandId: brandFilter,
    period: period,
    excludeTest: excludeTest,
  );

  final orphanedJobs = domain.jobRuns
      .where(
        (j) =>
            j.status == JobRunStatus.running ||
            j.status == JobRunStatus.unknown,
      )
      .toList();

  final pendingHashContents = scopedContents.where((c) {
    if (c.status == ContentStatus.inReview) return true;
    if (c.status == ContentStatus.approved) {
      final eval = evaluateContentPreSendChecks(
        c,
        domain.systemControl,
        evidenceFreshnessMaxHours: domain.settings.evidenceFreshnessMaxHours,
        language: language,
      );
      return !eval.checks.first.passed;
    }
    return false;
  }).toList();

  final candidateProducts = scopedProducts
      .where((p) => p.status == ProductStatus.candidate)
      .toList();

  final agentErrors = scopedAutomations
      .where((a) => a.state == AgentRunState.error)
      .toList();
  final agentApprovalsCount = scopedAutomations.fold<int>(
    0,
    (sum, a) => sum + a.pendingApprovalCount,
  );
  final runningAgentsCount = scopedAutomations
      .where((a) => a.state == AgentRunState.running)
      .length;

  final attentionItems = <VyronPriorityAttentionItem>[];
  final isHalted = domain.systemControl.state == SystemControlStatus.halted;

  if (isHalted) {
    attentionItems.add(
      VyronPriorityAttentionItem(
        id: 'att-halted',
        title: en ? 'Everything is paused' : 'Tudo está pausado',
        detail: en
            ? 'Automations and external sends are paused until you resume.'
            : 'Automações e envios estão parados até você retomar a operação.',
        targetModule: NavModule.automations,
        ctaLabel: en ? 'View controls' : 'Ver controle',
        tone: VyronIntelligenceTone.crimson,
      ),
    );
  }

  if (orphanedJobs.isNotEmpty) {
    attentionItems.add(
      VyronPriorityAttentionItem(
        id: 'att-orphans',
        title: en
            ? '${orphanedJobs.length} pending task blocking resume'
            : '${orphanedJobs.length} tarefa(s) pendente(s) antes de retomar',
        detail: en
            ? 'Clear stalled tasks so Vyron can resume normally.'
            : 'Resolva as pendências para liberar a retomada do Vyron.',
        targetModule: NavModule.automations,
        ctaLabel: en ? 'Resolve now' : 'Resolver',
        tone: VyronIntelligenceTone.amber,
      ),
    );
  }

  if (agentErrors.isNotEmpty) {
    attentionItems.add(
      VyronPriorityAttentionItem(
        id: 'att-agent-err',
        title: en
            ? '${agentErrors.length} automation needs attention'
            : '${agentErrors.length} automação(ões) com aviso',
        detail: en
            ? 'Open Automations to see what stopped and fix it.'
            : 'Abra Automações para ver o que aconteceu e ajustar.',
        targetModule: NavModule.automations,
        ctaLabel: en ? 'Check' : 'Ver aviso',
        tone: VyronIntelligenceTone.crimson,
      ),
    );
  }

  if (agentApprovalsCount > 0) {
    attentionItems.add(
      VyronPriorityAttentionItem(
        id: 'att-agent-approvals',
        title: en
            ? '$agentApprovalsCount automated action(s) waiting for you'
            : '$agentApprovalsCount ação(ões) esperando sua aprovação',
        detail: en
            ? 'Confirm whether these actions can move forward.'
            : 'Confirme se essas ações podem seguir em frente.',
        targetModule: NavModule.automations,
        ctaLabel: en ? 'Approve' : 'Aprovar',
        tone: VyronIntelligenceTone.amber,
      ),
    );
  }

  if (pendingHashContents.isNotEmpty) {
    attentionItems.add(
      VyronPriorityAttentionItem(
        id: 'att-content-hash',
        title: en
            ? '${pendingHashContents.length} content piece(s) ready for review'
            : '${pendingHashContents.length} conteúdo(s) esperando sua revisão',
        detail: en
            ? 'Check links and sources before approving to publish.'
            : 'Confira fontes e links antes de liberar para envio.',
        targetModule: NavModule.content,
        ctaLabel: en ? 'Review' : 'Revisar',
        tone: VyronIntelligenceTone.amber,
      ),
    );
  }

  if (candidateProducts.isNotEmpty) {
    attentionItems.add(
      VyronPriorityAttentionItem(
        id: 'att-candidates',
        title: en
            ? '${candidateProducts.length} new product(s) to evaluate'
            : '${candidateProducts.length} produto(s) novo(s) para avaliar',
        detail: en
            ? 'Decide whether to approve or discard from your catalog.'
            : 'Veja os números e decida se vale aprovar ou descartar.',
        targetModule: NavModule.products,
        ctaLabel: en ? 'Evaluate' : 'Avaliar',
        tone: VyronIntelligenceTone.cobalt,
      ),
    );
  }

  final healthState = isHalted
      ? VyronOpsHealthState.halted
      : (orphanedJobs.isNotEmpty ||
            agentErrors.isNotEmpty ||
            agentApprovalsCount > 0 ||
            pendingHashContents.isNotEmpty ||
            candidateProducts.isNotEmpty)
      ? VyronOpsHealthState.attention
      : (scopedAutomations.isNotEmpty && runningAgentsCount == 0)
      ? VyronOpsHealthState.paused
      : VyronOpsHealthState.healthy;

  final hasData =
      scopedFinance.isNotEmpty ||
      scopedContents.isNotEmpty ||
      scopedProducts.isNotEmpty ||
      scopedChannels.isNotEmpty;

  final scopedBrands = brandFilter == 'all'
      ? domain.brands
      : domain.brands.where((b) => b.id == brandFilter).toList();
  final rollups = computeBrandRollups(
    scopedBrands,
    domain.channels,
    domain.products,
    domain.contents,
    domain.financeEntries,
    currency,
    excludeTest: excludeTest,
  )..sort((a, b) => b.receivedCash.compareTo(a.receivedCash));
  final topBrand = rollups.isNotEmpty ? rollups.first : null;

  late final VyronIntelligenceKind spotlightKind;
  late final VyronIntelligenceTone tone;
  late final String headline;
  late final String explanation;
  late final List<VyronSpotlightEvidence> evidence;
  late final String primaryActionLabel;
  late final NavModule primaryActionModule;

  if (!hasData) {
    spotlightKind = VyronIntelligenceKind.insufficientData;
    tone = VyronIntelligenceTone.neutral;
    headline = en
        ? 'Not enough data in this filter yet'
        : 'Ainda faltam dados nesse filtro';
    explanation = en
        ? 'No sales, content, or products matched the current brand and period.'
        : 'Nenhuma venda, conteúdo ou produto apareceu para a marca e período escolhidos.';
    evidence = [
      VyronSpotlightEvidence(
        label: en ? 'Period' : 'Período',
        value: period.wire,
      ),
      VyronSpotlightEvidence(
        label: en ? 'Status' : 'Situação',
        value: en ? 'No records' : 'Sem dados',
      ),
    ];
    primaryActionLabel = en ? 'View products' : 'Ver produtos';
    primaryActionModule = NavModule.products;
  } else if (isHalted) {
    spotlightKind = VyronIntelligenceKind.systemHalted;
    tone = VyronIntelligenceTone.crimson;
    headline = en
        ? 'Vyron is paused for safety'
        : 'O Vyron está pausado por segurança';
    explanation = en
        ? 'Automations and external sends are stopped. Resolve pending tasks when ready to resume.'
        : 'Automações e envios estão parados. Resolva as pendências quando quiser voltar ao normal.';
    evidence = [
      VyronSpotlightEvidence(
        label: en ? 'Pending tasks' : 'Pendências',
        value: '${orphanedJobs.length}',
      ),
      VyronSpotlightEvidence(
        label: en ? 'In cash' : 'Em caixa',
        value: formatCurrencyForLang(fin.netRealizedCash, currency, language),
      ),
    ];
    primaryActionLabel = en ? 'Manage controls' : 'Abrir controle';
    primaryActionModule = NavModule.automations;
  } else if (orphanedJobs.isNotEmpty) {
    spotlightKind = VyronIntelligenceKind.orphanedJobs;
    tone = VyronIntelligenceTone.amber;
    headline = en
        ? '${orphanedJobs.length} pending task(s) waiting to be cleared'
        : '${orphanedJobs.length} tarefa(s) parada(s) esperando resolução';
    explanation = en
        ? 'Clearing stalled tasks keeps your queue clean and unlocks resuming safely.'
        : 'Limpar essas pendências destrava sua fila para tudo rodar sem bloqueios.';
    evidence = [
      VyronSpotlightEvidence(
        label: en ? 'Pending IDs' : 'Tarefas',
        value: '#${orphanedJobs.map((e) => e.id).join(', #')}',
      ),
      VyronSpotlightEvidence(
        label: en ? 'Running' : 'Rodando',
        value: '$runningAgentsCount',
      ),
    ];
    primaryActionLabel = en ? 'Resolve pending tasks' : 'Resolver pendências';
    primaryActionModule = NavModule.automations;
  } else if (pendingHashContents.isNotEmpty) {
    spotlightKind = VyronIntelligenceKind.pendingHashReviews;
    tone = VyronIntelligenceTone.amber;
    headline = en
        ? '${pendingHashContents.length} content piece(s) waiting for your approval'
        : '${pendingHashContents.length} conteúdo(s) esperando sua aprovação';
    explanation = en
        ? 'Nothing is sent externally until you review the text, links, and sources.'
        : 'Nada vai para o ar sem você revisar texto, links e fontes primeiro.';
    evidence = [
      VyronSpotlightEvidence(
        label: en ? 'Waiting review' : 'Para revisar',
        value: '${pendingHashContents.length}',
      ),
      VyronSpotlightEvidence(
        label: en ? 'Auto-publish' : 'Envio automático',
        value: domain.systemControl.publishingEnabled
            ? (en ? 'On' : 'Ligado')
            : (en ? 'Off' : 'Desligado'),
      ),
    ];
    primaryActionLabel = en ? 'Review content' : 'Revisar conteúdos';
    primaryActionModule = NavModule.content;
  } else if (candidateProducts.isNotEmpty &&
      fin.receivedCashIn <= 0 &&
      fin.confirmedCommercialResult <= 0) {
    spotlightKind = VyronIntelligenceKind.candidateProducts;
    tone = VyronIntelligenceTone.cobalt;
    headline = en
        ? '${candidateProducts.length} product(s) ready for your decision'
        : '${candidateProducts.length} produto(s) pronto(s) para você decidir';
    explanation = en
        ? 'Check commissions and margins before turning them into new content.'
        : 'Veja comissão e potencial antes de criar novos conteúdos.';
    evidence = [
      VyronSpotlightEvidence(
        label: en ? 'To evaluate' : 'Para avaliar',
        value: '${candidateProducts.length}',
      ),
      VyronSpotlightEvidence(
        label: en ? 'Total products' : 'No catálogo',
        value: '${scopedProducts.length}',
      ),
    ];
    primaryActionLabel = en ? 'Evaluate products' : 'Avaliar produtos';
    primaryActionModule = NavModule.products;
  } else if (fin.pendingCommissions > fin.receivedCashIn &&
      fin.pendingCommissions > 0) {
    spotlightKind = VyronIntelligenceKind.pendingCommercialRatio;
    tone = VyronIntelligenceTone.amber;
    headline = en
        ? 'Most earnings are still waiting to be settled'
        : 'Boa parte dos ganhos ainda está aguardando confirmação';
    explanation = en
        ? 'Your spending budget only uses money already in cash; pending amounts stay separated.'
        : 'Seu limite de reinvestimento usa só o dinheiro que já caiu em caixa.';
    evidence = [
      VyronSpotlightEvidence(
        label: en ? 'Awaiting' : 'Aguardando',
        value: formatCurrencyForLang(
          fin.pendingCommissions,
          currency,
          language,
        ),
      ),
      VyronSpotlightEvidence(
        label: en ? 'In cash' : 'Em caixa',
        value: formatCurrencyForLang(fin.netRealizedCash, currency, language),
      ),
    ];
    primaryActionLabel = en ? 'Open Finance' : 'Ver finanças';
    primaryActionModule = NavModule.finance;
  } else if (fin.receivedCashIn > 0) {
    spotlightKind = VyronIntelligenceKind.realizedMomentum;
    tone = VyronIntelligenceTone.emerald;
    final topName = topBrand?.brand.name ?? (en ? 'Your business' : 'Seu negócio');
    final conversionPct = fin.confirmedCommercialResult > 0
        ? (fin.receivedCashIn / fin.confirmedCommercialResult) * 100
        : 0.0;
    headline = en
        ? '$topName is leading cash received in ${period.wire}'
        : '$topName lidera o dinheiro em caixa nos últimos ${period.wire}';
    explanation = en
        ? '${formatPercentForLang(conversionPct, language, 0)} of confirmed sales are already settled in cash.'
        : '${formatPercentForLang(conversionPct, language, 0)} das vendas confirmadas já caíram no seu caixa.';
    evidence = [
      VyronSpotlightEvidence(
        label: en ? 'In cash' : 'Em caixa',
        value: formatCurrencyForLang(fin.netRealizedCash, currency, language),
      ),
      VyronSpotlightEvidence(
        label: en ? 'Reinvest budget' : 'Disponível',
        value: formatCurrencyForLang(
          fin.availableReinvestmentBudget,
          currency,
          language,
        ),
      ),
    ];
    primaryActionLabel = en ? 'Open Finance' : 'Abrir finanças';
    primaryActionModule = NavModule.finance;
  } else {
    spotlightKind = VyronIntelligenceKind.healthyOperations;
    tone = VyronIntelligenceTone.emerald;
    headline = en
        ? 'Everything is running smoothly across ${scopedBrands.length} brand(s)'
        : 'Tudo em ordem nas ${scopedBrands.length} marca(s)';
    explanation = en
        ? 'No blockers or pending approvals are holding back your operation.'
        : 'Nenhum bloqueio ou pendência urgente está travando seu negócio.';
    evidence = [
      VyronSpotlightEvidence(
        label: en ? 'Channels' : 'Canais',
        value: '${scopedChannels.length}',
      ),
      VyronSpotlightEvidence(
        label: en ? 'Content' : 'Conteúdos',
        value: '${scopedContents.length}',
      ),
    ];
    primaryActionLabel = en ? 'View results' : 'Ver resultados';
    primaryActionModule = NavModule.analytics;
  }

  return OverviewIntelligenceReport(
    healthState: healthState,
    spotlightKind: spotlightKind,
    tone: tone,
    hasData: hasData,
    headline: headline,
    explanation: explanation,
    evidence: evidence,
    primaryActionLabel: primaryActionLabel,
    primaryActionModule: primaryActionModule,
    attentionItems: attentionItems,
    orphanedJobsCount: orphanedJobs.length,
    pendingHashCount: pendingHashContents.length,
    candidateProductsCount: candidateProducts.length,
    agentApprovalsCount: agentApprovalsCount,
  );
}

AnalyticsSignalSummary computeAnalyticsSignals(
  VyronState domain, {
  required String brandFilter,
  required PeriodFilter period,
  required bool excludeTest,
  required UiLanguage language,
}) {
  final en = language == UiLanguage.enUS;
  final scopedChannels = domain.channels
      .where((c) => _matchesBrand(c.brandId, brandFilter))
      .toList();
  final trackedContents = domain.contents
      .where(
        (c) =>
            _matchesBrand(c.brandId, brandFilter) &&
            c.status == ContentStatus.published &&
            c.metrics != null,
      )
      .toList();

  if (scopedChannels.isEmpty && trackedContents.isEmpty) {
    return AnalyticsSignalSummary(
      hasData: false,
      headline: en
          ? 'Not enough results for this filter yet'
          : 'Ainda faltam resultados nesse filtro',
      subheadline: en
          ? 'No active channels or tracked posts matched this brand and period.'
          : 'Nenhum canal ativo ou conteúdo com leitura apareceu para essa marca e período.',
      signals: const [],
    );
  }

  final signals = <AnalyticsSignalItem>[];

  if (scopedChannels.isNotEmpty) {
    final sortedGrowth = [...scopedChannels]
      ..sort((a, b) => b.growthPct30d.compareTo(a.growthPct30d));
    final top = sortedGrowth.first;
    signals.add(
      AnalyticsSignalItem(
        id: 'sig-top-growth',
        title: en
            ? 'Fastest-growing channel: ${top.name}'
            : 'Canal crescendo mais rápido: ${top.name}',
        detail: en
            ? '${top.platform.wire} · ${formatCompactNumberForLang(top.views30d, language)} views in 30 days'
            : '${top.platform.wire} · ${formatCompactNumberForLang(top.views30d, language)} visualizações em 30 dias',
        metricValue: '+${formatPercentForLang(top.growthPct30d, language)}',
        tone: VyronIntelligenceTone.emerald,
      ),
    );

    final attentionChannels = scopedChannels
        .where(
          (c) =>
              c.integrationStatus == ChannelIntegrationStatus.atencao ||
              c.integrationStatus == ChannelIntegrationStatus.desconectado,
        )
        .toList();
    if (attentionChannels.isNotEmpty) {
      final first = attentionChannels.first;
      signals.add(
        AnalyticsSignalItem(
          id: 'sig-channel-sync',
          title: en
              ? 'Channel needs attention: ${first.name}'
              : 'Canal precisa de atenção: ${first.name}',
          detail: en
              ? '${first.platform.wire} (${first.handle}) — reconnect or refresh it before relying on recent numbers.'
              : '${first.platform.wire} (${first.handle}) — reconecte ou atualize antes de confiar nos números recentes.',
          metricValue: first.integrationStatus.wire,
          tone: VyronIntelligenceTone.amber,
        ),
      );
    }
  }

  if (trackedContents.isNotEmpty) {
    final totalViews = trackedContents.fold<int>(
      0,
      (sum, c) => sum + c.metrics!.views,
    );
    final totalClicks = trackedContents.fold<int>(
      0,
      (sum, c) => sum + c.metrics!.clicks,
    );
    final totalConv = trackedContents.fold<int>(
      0,
      (sum, c) => sum + c.metrics!.conversions,
    );
    final ctr = totalViews > 0 ? (totalClicks / totalViews) * 100 : 0.0;
    signals.add(
      AnalyticsSignalItem(
        id: 'sig-ctr-estimate',
        title: en
            ? 'Clicks and estimated sales from posts'
            : 'Cliques e vendas estimadas nos conteúdos',
        detail: en
            ? '${trackedContents.length} tracked post(s) · $totalClicks clicks · $totalConv est. sales (Estimate).'
            : '${trackedContents.length} conteúdo(s) acompanhado(s) · $totalClicks cliques · $totalConv vendas est. (Estimativa).',
        metricValue: 'CTR ${formatPercentForLang(ctr, language)}',
        tone: VyronIntelligenceTone.cobalt,
        isEstimate: true,
      ),
    );
  }

  final totalViews = scopedChannels.fold<int>(0, (sum, c) => sum + c.views30d);
  return AnalyticsSignalSummary(
    hasData: true,
    headline: en
        ? 'Summary (${period.wire}) across ${scopedChannels.length} channel(s)'
        : 'Resumo (${period.wire}) em ${scopedChannels.length} canal(is)',
    subheadline: en
        ? '${formatCompactNumberForLang(totalViews, language)} channel views · Per-post sales remain Estimate until confirmed.'
        : '${formatCompactNumberForLang(totalViews, language)} visualizações · Vendas por conteúdo ficam como Estimativa até confirmação.',
    signals: signals,
  );
}
