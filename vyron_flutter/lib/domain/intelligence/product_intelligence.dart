import '../../core/i18n/formatters.dart';
import '../models/brand_product_models.dart';
import '../models/vyron_enums.dart';
import 'overview_intelligence.dart';

enum ProductVerdictKind {
  worthAnalyzing,
  missingData,
  moderatePotential,
  lowReturnOrRisk,
}

class ProductPlainSummary {
  const ProductPlainSummary({
    required this.verdictKind,
    required this.tone,
    required this.verdictLabel,
    required this.headline,
    required this.explanation,
    required this.positives,
    required this.cautions,
    required this.nextStepHint,
    required this.missingFields,
  });

  final ProductVerdictKind verdictKind;
  final VyronIntelligenceTone tone;
  final String verdictLabel;
  final String headline;
  final String explanation;
  final List<String> positives;
  final List<String> cautions;
  final String nextStepHint;
  final List<String> missingFields;
}

/// Computes a deterministic, plain-language human synthesis for a product using
/// strictly its real fields (preserving `null` without ever coercing to `0`).
ProductPlainSummary evaluateProductPlainSummary(
  Product product, {
  required UiLanguage language,
}) {
  final en = language == UiLanguage.enUS;

  final missingFields = <String>[];
  if (product.price == null) {
    missingFields.add(en ? 'price' : 'preço');
  }
  if (product.commissionRatePct == null && product.cpaValue == null) {
    missingFields.add(en ? 'commission/payout' : 'comissão');
  }
  if (product.epcValue == null) {
    missingFields.add(en ? 'return per click (EPC)' : 'ganho estimado por clique (EPC)');
  }
  if (product.cookieWindowDays == null) {
    missingFields.add(en ? 'attribution window (cookie)' : 'prazo de validade do link');
  }
  if (product.demandTrendPct == null) {
    missingFields.add(en ? 'demand trend' : 'tendência de procura');
  }

  final hasCriticalMissing =
      product.price == null ||
      (product.commissionRatePct == null && product.cpaValue == null) ||
      product.epcValue == null;

  final positives = <String>[];
  if (product.commissionRatePct != null && product.commissionRatePct! >= 8) {
    positives.add(
      en
          ? 'Good commission rate (${formatPercentForLang(product.commissionRatePct!, language, 1)}).'
          : 'Boa comissão por venda (${formatPercentForLang(product.commissionRatePct!, language, 1)}).',
    );
  }
  if (product.cpaValue != null && product.cpaValue! > 0) {
    positives.add(
      en
          ? 'Pays a fixed ${formatCurrencyForLang(product.cpaValue!, product.currency, language)} per qualified sale.'
          : 'Paga valor fixo de ${formatCurrencyForLang(product.cpaValue!, product.currency, language)} por venda.',
    );
  }
  if (product.epcValue != null && product.epcValue! >= 1.5) {
    positives.add(
      en
          ? 'Strong estimated return per click (${formatCurrencyForLang(product.epcValue!, product.currency, language)}).'
          : 'Bom ganho médio por clique (${formatCurrencyForLang(product.epcValue!, product.currency, language)}).',
    );
  }
  if (product.cookieWindowDays != null && product.cookieWindowDays! >= 14) {
    positives.add(
      en
          ? 'Comfortable attribution window (${product.cookieWindowDays} days after click).'
          : 'Bom prazo de comissão (${product.cookieWindowDays} dias após o clique).',
    );
  }
  if (product.demandTrendPct != null && product.demandTrendPct! >= 10) {
    positives.add(
      en
          ? 'Growing buyer search demand (+${formatPercentForLang(product.demandTrendPct!, language, 0)}).'
          : 'Procura em alta (+${formatPercentForLang(product.demandTrendPct!, language, 0)} nas buscas).',
    );
  }
  if (product.competitionLevel == CompetitionLevel.baixa) {
    positives.add(
      en
          ? 'Low content competition right now.'
          : 'Pouca concorrência produzindo conteúdo sobre ele.',
    );
  }
  if (product.qualityGrade == ProductQualityGrade.a) {
    positives.add(
      en
          ? 'High product quality (Grade A).'
          : 'Produto bem avaliado em qualidade (Nota A).',
    );
  }
  if (product.evidence.isNotEmpty) {
    positives.add(product.evidence.first.summary);
  }

  final cautions = <String>[];
  if (product.complianceState == ComplianceState.blocked) {
    cautions.add(
      en
          ? 'Blocked by market rules (${product.complianceMarket}) — do not promote right now.'
          : 'Bloqueado nas regras do mercado (${product.complianceMarket}) — não é recomendado divulgar.',
    );
  } else if (product.complianceState == ComplianceState.pendingReview) {
    cautions.add(
      en
          ? 'Needs a quick rules check for ${product.complianceMarket} before approving.'
          : 'Precisa conferir as regras comerciais de ${product.complianceMarket} antes de aprovar.',
    );
  }
  if (hasCriticalMissing) {
    cautions.add(
      en
          ? 'Missing essential return numbers (${missingFields.take(3).join(', ')}).'
          : 'Ainda faltam dados importantes (${missingFields.take(3).join(', ')}).',
    );
  }
  if (product.qualityGrade == ProductQualityGrade.c) {
    cautions.add(
      en
          ? 'Low product quality or higher return risk (Grade C).'
          : 'Qualidade baixa ou risco maior de devolução (Nota C).',
    );
  }
  if (product.competitionLevel == CompetitionLevel.alta) {
    cautions.add(
      en
          ? 'High competition — harder to stand out without a fresh angle.'
          : 'Muita concorrência — exige um ângulo bem diferenciado.',
    );
  }
  if (product.epcValue != null && product.epcValue! < 1.0) {
    cautions.add(
      en
          ? 'Low estimated earnings per click (${formatCurrencyForLang(product.epcValue!, product.currency, language)}).'
          : 'Retorno baixo por clique (${formatCurrencyForLang(product.epcValue!, product.currency, language)}).',
    );
  }
  if (product.dataConfidence == DataConfidence.baixa) {
    cautions.add(
      en
          ? 'Limited data confidence — confirm numbers on the store before investing time.'
          : 'Poucos dados confirmados — vale conferir na loja antes de produzir.',
    );
  }

  final priceText = product.price != null
      ? formatCurrencyForLang(product.price!, product.currency, language)
      : (en ? 'price not informed' : 'preço não informado');

  final commText = product.commissionRatePct != null
      ? '${formatPercentForLang(product.commissionRatePct!, language, 1)} ${en ? 'commission' : 'de comissão'}'
      : product.cpaValue != null
      ? '${formatCurrencyForLang(product.cpaValue!, product.currency, language)} ${en ? 'per sale' : 'por venda'}'
      : (en ? 'commission not informed' : 'comissão não informada');

  final score = product.opportunityScore;
  final isBlockedOrPoor =
      product.complianceState == ComplianceState.blocked ||
      product.qualityGrade == ProductQualityGrade.c ||
      (score != null && score < 55);

  late final ProductVerdictKind verdictKind;
  late final VyronIntelligenceTone tone;
  late final String verdictLabel;
  late final String headline;
  late final String explanation;
  late final String nextStepHint;

  if (isBlockedOrPoor) {
    verdictKind = ProductVerdictKind.lowReturnOrRisk;
    tone = VyronIntelligenceTone.crimson;
    verdictLabel = en ? 'Low return or risk' : 'Baixo retorno ou risco';
    headline = product.complianceState == ComplianceState.blocked
        ? (en
              ? 'Hold off — blocked by commercial rules'
              : 'Melhor evitar — há bloqueio de regras para este mercado')
        : (en
              ? 'Not worth the effort compared to better options'
              : 'Pouco retorno pelo esforço em comparação a outras opções');
    explanation = en
        ? '${product.category} sold on ${product.platform} ($priceText · $commText). The numbers point to thin margin or quality risk.'
        : '${product.category} na ${product.platform} ($priceText · $commText). Os dados mostram margem curta ou risco alto.';
    nextStepHint = product.status == ProductStatus.rejected
        ? (en ? 'Already rejected from active catalog.' : 'Já está marcado como rejeitado.')
        : (en
              ? 'Consider rejecting or archiving to focus on stronger products.'
              : 'Se não fizer sentido para sua audiência, rejeite ou arquive para limpar a fila.');
  } else if (hasCriticalMissing) {
    verdictKind = ProductVerdictKind.missingData;
    tone = VyronIntelligenceTone.amber;
    verdictLabel = en ? 'Needs more data' : 'Faltam dados importantes';
    headline = en
        ? 'Check missing store info before committing time'
        : 'Confira as informações faltantes antes de decidir';
    explanation = en
        ? '${product.category} on ${product.platform} ($priceText · $commText). Some return details were not provided by the store yet.'
        : '${product.category} na ${product.platform} ($priceText · $commText). A loja ainda não informou todos os números para prever o retorno.';
    nextStepHint = en
        ? 'Confirm payout and link rules on ${product.platform} before approving.'
        : 'Confirme comissão e regras na ${product.platform} antes de aprovar para produção.';
  } else if ((score != null && score >= 75) ||
      (product.epcValue != null &&
          product.epcValue! >= 1.5 &&
          product.qualityGrade != ProductQualityGrade.c)) {
    verdictKind = ProductVerdictKind.worthAnalyzing;
    tone = VyronIntelligenceTone.emerald;
    verdictLabel = en ? 'Worth analyzing' : 'Vale a pena analisar';
    headline = en
        ? 'Strong balance between commission, buyer demand, and payout window'
        : 'Bom equilíbrio entre comissão, procura do público e retorno estimado';
    explanation = en
        ? '${product.category} on ${product.platform} ($priceText · $commText). Vyron surfaced it because its numbers fit your active niche well.'
        : '${product.category} na ${product.platform} ($priceText · $commText). O Vyron destacou este item porque os números combinam bem com seu público.';
    nextStepHint = product.status == ProductStatus.approved
        ? (en
              ? 'Ready to turn into a new content piece.'
              : 'Tudo certo para transformar este produto em conteúdo.')
        : (en
              ? 'Approve this product if it matches your audience, then create content for it.'
              : 'Se fizer sentido para o seu canal, aprove e já crie uma pauta de conteúdo.');
  } else {
    verdictKind = ProductVerdictKind.moderatePotential;
    tone = VyronIntelligenceTone.cobalt;
    verdictLabel = en ? 'Moderate potential' : 'Potencial moderado';
    headline = en
        ? 'Solid option if you already have a natural video or post idea'
        : 'Boa opção se você já tiver uma ideia natural de vídeo ou post';
    explanation = en
        ? '${product.category} on ${product.platform} ($priceText · $commText). Balanced metrics without red flags.'
        : '${product.category} na ${product.platform} ($priceText · $commText). Números equilibrados e sem alertas graves.';
    nextStepHint = en
        ? 'Compare with top items in ${product.currency.wire} or approve as a supporting product.'
        : 'Compare com outros produtos em ${product.currency.wire} ou aprove como complemento.';
  }

  return ProductPlainSummary(
    verdictKind: verdictKind,
    tone: tone,
    verdictLabel: verdictLabel,
    headline: headline,
    explanation: explanation,
    positives: positives,
    cautions: cautions,
    nextStepHint: nextStepHint,
    missingFields: missingFields,
  );
}
