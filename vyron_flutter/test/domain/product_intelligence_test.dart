import 'package:flutter_test/flutter_test.dart';
import 'package:vyron/data/seed_data.dart';
import 'package:vyron/domain/intelligence/overview_intelligence.dart';
import 'package:vyron/domain/intelligence/product_intelligence.dart';
import 'package:vyron/domain/models/brand_product_models.dart';
import 'package:vyron/domain/models/vyron_enums.dart';

void main() {
  group('Product Intelligence Plain-Language Synthesis', () {
    test('highlights worthAnalyzing for high-potential complete product in PT-BR and EN-US', () {
      final state = buildInitialVyronState();
      final keychron = state.products.firstWhere(
        (p) => p.id == 'prod-keychron-q1',
      );

      final pt = evaluateProductPlainSummary(
        keychron,
        language: UiLanguage.ptBR,
      );
      expect(pt.verdictKind, ProductVerdictKind.worthAnalyzing);
      expect(pt.tone, VyronIntelligenceTone.emerald);
      expect(pt.verdictLabel, 'Vale a pena analisar');
      expect(pt.missingFields, isEmpty);
      expect(pt.positives, isNotEmpty);

      final en = evaluateProductPlainSummary(
        keychron,
        language: UiLanguage.enUS,
      );
      expect(en.verdictKind, ProductVerdictKind.worthAnalyzing);
      expect(en.verdictLabel, 'Worth analyzing');
      expect(en.positives, isNotEmpty);
    });

    test('preserves null fields honestly as missingData without coercing to 0', () {
      final state = buildInitialVyronState();
      final missingProd = state.products.firstWhere(
        (p) => p.id == 'prod-unknown-epc',
      );

      final pt = evaluateProductPlainSummary(
        missingProd,
        language: UiLanguage.ptBR,
      );
      expect(pt.verdictKind, ProductVerdictKind.missingData);
      expect(pt.tone, VyronIntelligenceTone.amber);
      expect(pt.verdictLabel, 'Faltam dados importantes');
      expect(
        pt.missingFields,
        containsAll(<String>[
          'ganho estimado por clique (EPC)',
          'prazo de validade do link',
        ]),
      );
      expect(pt.cautions, isNotEmpty);

      final en = evaluateProductPlainSummary(
        missingProd,
        language: UiLanguage.enUS,
      );
      expect(en.verdictKind, ProductVerdictKind.missingData);
      expect(en.verdictLabel, 'Needs more data');
      expect(
        en.missingFields,
        containsAll(<String>[
          'return per click (EPC)',
          'attribution window (cookie)',
        ]),
      );
    });

    test('flags blocked or Grade C product as lowReturnOrRisk', () {
      const blockedProduct = Product(
        id: 'prod-blocked-1',
        externalId: 'EXT-99',
        brandId: 'brand-apex',
        linkedBrandIds: ['brand-apex'],
        isTest: false,
        name: 'Produto Bloqueado',
        category: 'Acessórios',
        platform: 'Amazon BR',
        remunerationModel: RemunerationModel.revShare,
        price: 120.0,
        currency: CurrencyCode.brl,
        commissionRatePct: 2.0,
        cpaValue: null,
        epcValue: 0.25,
        cookieWindowDays: 1,
        opportunityScore: 34,
        dataConfidence: DataConfidence.media,
        qualityGrade: ProductQualityGrade.c,
        complianceState: ComplianceState.blocked,
        complianceMarket: 'BR',
        demandTrendPct: -4.0,
        competitionLevel: CompetitionLevel.alta,
        status: ProductStatus.candidate,
        evidence: [],
        decisions: [],
        updatedAt: '2026-11-20',
      );

      final pt = evaluateProductPlainSummary(
        blockedProduct,
        language: UiLanguage.ptBR,
      );
      expect(pt.verdictKind, ProductVerdictKind.lowReturnOrRisk);
      expect(pt.tone, VyronIntelligenceTone.crimson);
      expect(pt.verdictLabel, 'Baixo retorno ou risco');
      expect(pt.cautions.length, greaterThanOrEqualTo(3));

      final en = evaluateProductPlainSummary(
        blockedProduct,
        language: UiLanguage.enUS,
      );
      expect(en.verdictKind, ProductVerdictKind.lowReturnOrRisk);
      expect(en.verdictLabel, 'Low return or risk');
    });
  });
}
