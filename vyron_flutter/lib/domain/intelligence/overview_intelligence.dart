import '../../core/i18n/formatters.dart';
import '../rules/vyron_rules.dart';
import '../models/brand_product_models.dart';
import '../models/content_channel_finance_models.dart';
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
            (!excludeTest || !p.isTest) &&
            _matchesProductBrand(p, brandFilter),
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
        title: en ? 'System controls halted' : 'Controles do sistema parados',
        detail: en
            ? 'Automated tasks and external deliveries are blocked until reconciliation and resume.'
            : 'Execuções automáticas e envios externos permanecem bloqueados até reconciliação.',
        targetModule: NavModule.automations,
        ctaLabel: en ? 'Review controls' : 'Abrir controles',
        tone: VyronIntelligenceTone.crimson,
      ),
    );
  }

  if (orphanedJobs.isNotEmpty) {
    attentionItems.add(
      VyronPriorityAttentionItem(
        id: 'att-orphans',
        title: en
            ? '${orphanedJobs.length} pending run blocking resume'
            : '${orphanedJobs.length} execução(ões) pendente(s) travando retomada',
        detail: en
            ? 'Reconcile stalled batch runs before unlocking system controls.'
            : 'Reconcilie execuções travadas antes de liberar a retomada do sistema.',
        targetModule: NavModule.automations,
        ctaLabel: en ? 'Reconcile runs' : 'Reconciliar',
        tone: VyronIntelligenceTone.amber,
      ),
    );
  }

  if (agentErrors.isNotEmpty) {
    attentionItems.add(
      VyronPriorityAttentionItem(
        id: 'att-agent-err',
        title: en
            ? '${agentErrors.length} agent with recorded error'
            : '${agentErrors.length} agente(s) com erro registrado',
        detail: en
            ? 'Inspect diagnostics and policy limits in Automations.'
            : 'Verifique diagnóstico e limites em Automações & Agentes.',
        targetModule: NavModule.automations,
        ctaLabel: en ? 'Inspect agent' : 'Inspecionar',
        tone: VyronIntelligenceTone.crimson,
      ),
    );
  }

  if (agentApprovalsCount > 0) {
    attentionItems.add(
      VyronPriorityAttentionItem(
        id: 'att-agent-approvals',
        title: en
            ? '$agentApprovalsCount agent action(s) awaiting owner'
            : '$agentApprovalsCount ação(ões) de agente aguardando aprovação',
        detail: en
            ? 'Human approval is required by active autonomy policies.'
            : 'Aprovação humana obrigatória antes da aplicação.',
        targetModule: NavModule.automations,
        ctaLabel: en ? 'Approve queue' : 'Aprovar fila',
        tone: VyronIntelligenceTone.amber,
      ),
    );
  }

  if (pendingHashContents.isNotEmpty) {
    attentionItems.add(
      VyronPriorityAttentionItem(
        id: 'att-content-hash',
        title: en
            ? '${pendingHashContents.length} content item(s) awaiting hash review'
            : '${pendingHashContents.length} peça(s) aguardando revisão de manifesto',
        detail: en
            ? 'Validate source dossiers, disclosures, and individual SHA-256 authorization.'
            : 'Valide dossiê de fontes, divulgações e autorização individual SHA-256.',
        targetModule: NavModule.content,
        ctaLabel: en ? 'Open Studio' : 'Abrir Studio',
        tone: VyronIntelligenceTone.amber,
      ),
    );
  }

  if (candidateProducts.isNotEmpty) {
    attentionItems.add(
      VyronPriorityAttentionItem(
        id: 'att-candidates',
        title: en
            ? '${candidateProducts.length} candidate product(s) pending decision'
            : '${candidateProducts.length} produto(s) candidato(s) em análise',
        detail: en
            ? 'Evaluate native-currency metrics and record decision justification.'
            : 'Avalie o índice por moeda nativa e registre a justificativa.',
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
            pendingHashContents.isNotEmpty)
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
        ? 'Insufficient operational data in this scope'
        : 'Dados insuficientes neste escopo';
    explanation = en
        ? 'No financial movements, content items, or active products matched the current brand and period filters.'
        : 'Nenhum movimento financeiro, conteúdo ou produto corresponde aos filtros atuais de marca e período.';
    evidence = [
      VyronSpotlightEvidence(
        label: en ? 'Window' : 'Janela',
        value: period.wire,
      ),
      VyronSpotlightEvidence(
        label: en ? 'Status' : 'Estado',
        value: en ? 'No records' : 'Sem dados',
      ),
    ];
    primaryActionLabel = en ? 'Explore products' : 'Explorar produtos';
    primaryActionModule = NavModule.products;
  } else if (isHalted) {
    spotlightKind = VyronIntelligenceKind.systemHalted;
    tone = VyronIntelligenceTone.crimson;
    headline = en
        ? 'Operations protected under Stop All'
        : 'Operação protegida sob Stop All';
    explanation = en
        ? 'All automated executions remain halted. Reconcile pending runs and verify gates before resuming.'
        : 'Todas as execuções automáticas estão interrompidas. Reconcilie pendências antes de retomar.';
    evidence = [
      VyronSpotlightEvidence(
        label: en ? 'Pending runs' : 'Execuções travadas',
        value: '${orphanedJobs.length}',
      ),
      VyronSpotlightEvidence(
        label: en ? 'Net cash' : 'Caixa líquido',
        value: formatCurrencyForLang(fin.netRealizedCash, currency, language),
      ),
    ];
    primaryActionLabel = en ? 'Manage controls' : 'Gerir controles';
    primaryActionModule = NavModule.automations;
  } else if (orphanedJobs.isNotEmpty) {
    spotlightKind = VyronIntelligenceKind.orphanedJobs;
    tone = VyronIntelligenceTone.amber;
    headline = en
        ? 'Reconciliation needed for ${orphanedJobs.length} pending run(s)'
        : 'Reconciliação necessária para ${orphanedJobs.length} execução(ões) pendente(s)';
    explanation = en
        ? 'Stalled task runs prevent safe control resume. Reconciling clears the queue and updates the audit ledger.'
        : 'Execuções sem resposta bloqueiam a retomada segura. A reconciliação limpa a fila e registra auditoria.';
    evidence = [
      VyronSpotlightEvidence(
        label: en ? 'Blocking IDs' : 'IDs bloqueadores',
        value: '#${orphanedJobs.map((e) => e.id).join(', #')}',
      ),
      VyronSpotlightEvidence(
        label: en ? 'Running agents' : 'Agentes ativos',
        value: '$runningAgentsCount',
      ),
    ];
    primaryActionLabel = en ? 'Open batch runner' : 'Abrir executor';
    primaryActionModule = NavModule.automations;
  } else if (pendingHashContents.isNotEmpty) {
    spotlightKind = VyronIntelligenceKind.pendingHashReviews;
    tone = VyronIntelligenceTone.amber;
    headline = en
        ? '${pendingHashContents.length} editorial item(s) waiting for authorization'
        : '${pendingHashContents.length} pauta(s) aguardando autorização por hash';
    explanation = en
        ? 'Pre-send safety gates block delivery until manifest hashes, disclosures, and sources are individually verified.'
        : 'As travas pré-envio bloqueiam o envio até a validação individual de manifesto SHA-256, fontes e divulgações.';
    evidence = [
      VyronSpotlightEvidence(
        label: en ? 'In review' : 'Em revisão',
        value: '${pendingHashContents.length}',
      ),
      VyronSpotlightEvidence(
        label: en ? 'Publishing' : 'Publicação auto.',
        value: domain.systemControl.publishingEnabled
            ? (en ? 'Enabled' : 'Ativa')
            : (en ? 'Safe off' : 'Desligada'),
      ),
    ];
    primaryActionLabel = en ? 'Review in Studio' : 'Revisar no Studio';
    primaryActionModule = NavModule.content;
  } else if (candidateProducts.isNotEmpty &&
      fin.receivedCashIn <= 0 &&
      fin.confirmedCommercialResult <= 0) {
    spotlightKind = VyronIntelligenceKind.candidateProducts;
    tone = VyronIntelligenceTone.cobalt;
    headline = en
        ? '${candidateProducts.length} candidate offer(s) ready for qualification'
        : '${candidateProducts.length} oferta(s) candidata(s) pronta(s) para análise';
    explanation = en
        ? 'Evaluate native-currency scores without cross-FX distortion before generating new Content Studio briefs.'
        : 'Analise os índices em moeda nativa sem distorção cambial antes de originar novas pautas.';
    evidence = [
      VyronSpotlightEvidence(
        label: en ? 'Candidates' : 'Candidatos',
        value: '${candidateProducts.length}',
      ),
      VyronSpotlightEvidence(
        label: en ? 'Catalog total' : 'Catálogo',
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
        ? 'Pending commissions exceed cash received in cycle'
        : 'Comissões pendentes superam o caixa realizado no ciclo';
    explanation = en
        ? 'Reinvestment budget strictly follows net realized cash; pending payouts stay isolated until settled.'
        : 'O orçamento de reinvestimento segue apenas o caixa líquido; comissões pendentes seguem isoladas.';
    evidence = [
      VyronSpotlightEvidence(
        label: en ? 'Pending' : 'Pendente',
        value: formatCurrencyForLang(
          fin.pendingCommissions,
          currency,
          language,
        ),
      ),
      VyronSpotlightEvidence(
        label: en ? 'Net cash' : 'Caixa líquido',
        value: formatCurrencyForLang(fin.netRealizedCash, currency, language),
      ),
    ];
    primaryActionLabel = en ? 'Inspect ledger' : 'Inspecionar finanças';
    primaryActionModule = NavModule.finance;
  } else if (fin.receivedCashIn > 0) {
    spotlightKind = VyronIntelligenceKind.realizedMomentum;
    tone = VyronIntelligenceTone.emerald;
    final topName = topBrand?.brand.name ?? (en ? 'Portfolio' : 'Portfólio');
    final conversionPct = fin.confirmedCommercialResult > 0
        ? (fin.receivedCashIn / fin.confirmedCommercialResult) * 100
        : 0.0;
    headline = en
        ? '$topName leads realized cash in ${period.wire}'
        : '$topName lidera o caixa realizado em ${period.wire}';
    explanation = en
        ? '${formatPercentForLang(conversionPct, language, 0)} of confirmed commercial results are settled into available cash.'
        : '${formatPercentForLang(conversionPct, language, 0)} do resultado comercial confirmado já foi liquidado em caixa.';
    evidence = [
      VyronSpotlightEvidence(
        label: en ? 'Net cash' : 'Caixa líquido',
        value: formatCurrencyForLang(fin.netRealizedCash, currency, language),
      ),
      VyronSpotlightEvidence(
        label: en ? 'Reinvest budget' : 'Orçamento disp.',
        value: formatCurrencyForLang(
          fin.availableReinvestmentBudget,
          currency,
          language,
        ),
      ),
    ];
    primaryActionLabel = en ? 'Open Finance' : 'Abrir Finanças';
    primaryActionModule = NavModule.finance;
  } else {
    spotlightKind = VyronIntelligenceKind.healthyOperations;
    tone = VyronIntelligenceTone.emerald;
    headline = en
        ? 'Operational controls healthy across ${scopedBrands.length} brand(s)'
        : 'Operação íntegra em ${scopedBrands.length} marca(s) no escopo';
    explanation = en
        ? 'No stalled batch runs or policy blockers detected in the selected window.'
        : 'Nenhuma execução travada ou bloqueio operacional detectado na janela selecionada.';
    evidence = [
      VyronSpotlightEvidence(
        label: en ? 'Channels' : 'Canais',
        value: '${scopedChannels.length}',
      ),
      VyronSpotlightEvidence(
        label: en ? 'Contents' : 'Conteúdos',
        value: '${scopedContents.length}',
      ),
    ];
    primaryActionLabel = en ? 'Inspect analytics' : 'Ver analytics';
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
          ? 'Insufficient telemetry for period synthesis'
          : 'Dados insuficientes para síntese do período',
      subheadline: en
          ? 'No active channels or tracked publications exist in the current scope.'
          : 'Nenhum canal ativo ou publicação rastreada foi encontrada neste filtro.',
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
            ? 'Strongest channel momentum: ${top.name}'
            : 'Maior tração de canal: ${top.name}',
        detail: en
            ? '${top.platform.wire} · ${formatCompactNumberForLang(top.views30d, language)} views in 30d'
            : '${top.platform.wire} · ${formatCompactNumberForLang(top.views30d, language)} visualizações em 30d',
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
              ? 'Sync attention on ${first.name}'
              : 'Sincronização em atenção: ${first.name}',
          detail: en
              ? '${first.platform.wire} (${first.handle}) — verify connector sync before relying on recent cadence.'
              : '${first.platform.wire} (${first.handle}) — valide a sincronização antes de inferir cadência recente.',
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
            ? 'Tracked content conversion signal'
            : 'Sinal de conversão em peças rastreadas',
        detail: en
            ? '${trackedContents.length} tracked item(s) · $totalClicks clicks · $totalConv est. conversions (flagged Estimate).'
            : '${trackedContents.length} peça(s) rastreada(s) · $totalClicks cliques · $totalConv conv. est. (tratadas como Estimativa).',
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
        ? 'Period synthesis (${period.wire}) across ${scopedChannels.length} channel(s)'
        : 'Síntese do período (${period.wire}) em ${scopedChannels.length} canal(is)',
    subheadline: en
        ? '${formatCompactNumberForLang(totalViews, language)} channel views · Per-item conversions remain labeled Estimate until confirmed.'
        : '${formatCompactNumberForLang(totalViews, language)} views em canais · Conversões por peça permanecem como Estimativa até confirmação.',
    signals: signals,
  );
}
