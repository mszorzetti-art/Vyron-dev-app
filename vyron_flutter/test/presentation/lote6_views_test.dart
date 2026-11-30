import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyron/app.dart';
import 'package:vyron/application/state/vyron_access_notifier.dart';
import 'package:vyron/application/state/vyron_state_notifier.dart';
import 'package:vyron/core/security/secure_access_storage.dart';
import 'package:vyron/core/security/vyron_access_rules.dart';
import 'package:vyron/core/widgets/vyron_ui.dart';
import 'package:vyron/data/storage/atomic_state_storage.dart';

Widget _buildAuthorizedApp() {
  final session = buildAuthenticatedSession(
    VyronAccessSession.initial(),
    DateTime.now().millisecondsSinceEpoch,
  );
  final accessStorage = InMemoryAccessStorage(session);
  return ProviderScope(
    overrides: [
      vyronStateStorageProvider.overrideWithValue(InMemoryVyronStateStorage()),
      vyronAccessStorageProvider.overrideWithValue(accessStorage),
      vyronAccessProvider.overrideWith((ref) {
        final notifier = VyronAccessNotifier(
          storage: accessStorage,
          pbkdf2Iterations: 200,
        );
        unawaited(notifier.hydrate());
        return notifier;
      }),
    ],
    child: const VyronBootstrapApp(),
  );
}

void main() {
  group('Lote 6 — Overview, Brands & Products', () {
    testWidgets(
      'Overview exibe separação financeira, gráfico interativo, drilldown de marca e Stop All rápido em 1280x800',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(_buildAuthorizedApp());
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('overview-intelligence-hero')),
          findsOneWidget,
        );
        expect(find.text('Caixa atual'), findsOneWidget);
        expect(find.textContaining('Recebido'), findsOneWidget);
        expect(find.textContaining('Despesas pagas'), findsOneWidget);

        final financeDetailsToggle = find.byKey(
          const Key('overview-finance-details-toggle'),
        );
        await tester.ensureVisible(financeDetailsToggle);
        await tester.tap(financeDetailsToggle);
        await tester.pumpAndSettle();
        expect(find.text('Vendas confirmadas'), findsOneWidget);
        expect(find.text('Aguardando confirmação'), findsOneWidget);

        final exploreDisclosure = find.byKey(
          const Key('overview-explore-disclosure'),
        );
        await tester.ensureVisible(exploreDisclosure);
        await tester.tap(exploreDisclosure);
        await tester.pumpAndSettle();

        final brandBar = find.byKey(const Key('vyron-bar-item-brand-apex'));
        await tester.ensureVisible(brandBar);
        await tester.tap(brandBar);
        await tester.pumpAndSettle();

        expect(find.text('Abrir marca'), findsOneWidget);

        final safeguardsDisclosure = find.byKey(
          const Key('overview-safeguards-disclosure'),
        );
        await tester.ensureVisible(safeguardsDisclosure);
        await tester.tap(safeguardsDisclosure);
        await tester.pumpAndSettle();

        final quickHalt = find.byKey(const Key('overview-quick-halt-btn'));
        await tester.ensureVisible(quickHalt);
        final haltGesture = await tester.startGesture(
          tester.getCenter(quickHalt),
        );
        await tester.pump(const Duration(milliseconds: 1200));
        await haltGesture.up();
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('vyron-halt-preset-maintenance')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('vyron-control-continue')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('vyron-control-confirm')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('vyron-halted-banner')), findsOneWidget);
      },
    );

    testWidgets('Overview renderiza sem overflow em viewport mobile 390x844', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(_buildAuthorizedApp());
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('overview-intelligence-hero')),
        findsOneWidget,
      );
      expect(find.text('Caixa atual'), findsOneWidget);
    });

    testWidgets(
      'Brands permite filtrar status, comparar, criar nova marca, editar e arquivar/reativar',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(_buildAuthorizedApp());
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('vyron-nav-brands')));
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byType(VyronPageHeader),
            matching: find.text('Marcas'),
          ),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('brands-compare-toggle')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('brands-compare-panel')), findsOneWidget);

        await tester.tap(find.text('Pausadas'));
        await tester.pumpAndSettle();
        expect(find.text('Veloce Casa'), findsWidgets);
        expect(find.text('Apex Hardware Lab'), findsNothing);

        await tester.tap(find.byKey(const Key('brands-new-btn')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('create-brand-name')),
          'Vector Optics Lab',
        );
        await tester.enterText(
          find.byKey(const Key('create-brand-niche')),
          'Fotografia técnica',
        );
        await tester.tap(find.byKey(const Key('create-brand-submit')));
        await tester.pumpAndSettle();

        expect(find.text('Vector Optics Lab'), findsWidgets);
        expect(find.byKey(const Key('brand-detail-edit-btn')), findsOneWidget);

        await tester.tap(find.byKey(const Key('brand-detail-edit-btn')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('edit-brand-name')),
          'Vector Optics Pro',
        );
        await tester.tap(find.byKey(const Key('edit-brand-submit')));
        await tester.pumpAndSettle();
        expect(find.text('Vector Optics Pro'), findsWidgets);

        await tester.tap(find.byKey(const Key('brand-detail-archive-btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('brand-detail-reactivate-btn')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Products separa moedas nativas, preserva nulos, compara produtos, exige justificativa e origina pauta no Studio',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(_buildAuthorizedApp());
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('vyron-nav-products')));
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byType(VyronPageHeader),
            matching: find.text('Produtos'),
          ),
          findsOneWidget,
        );
        expect(find.textContaining('Produtos em BRL'), findsOneWidget);
        expect(find.textContaining('Produtos em USD'), findsOneWidget);
        expect(find.textContaining('Produtos em EUR'), findsOneWidget);
        expect(
          find.textContaining('Produto Seed Pipeline Lote 5'),
          findsNothing,
        );

        await tester.tap(find.byKey(const Key('products-test-toggle')));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Produto Seed Pipeline Lote 5'),
          findsWidgets,
        );

        final cmp1 = find.byKey(const Key('product-compare-prod-keychron-q1'));
        final cmp2 = find.byKey(const Key('product-compare-prod-dell-oled'));
        await tester.ensureVisible(cmp1);
        await tester.tap(cmp1);
        await tester.pumpAndSettle();
        await tester.ensureVisible(cmp2);
        await tester.tap(cmp2);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('products-compare-panel')), findsOneWidget);
        final clearCompareBtn = find.byKey(const Key('products-compare-clear'));
        await tester.ensureVisible(clearCompareBtn);
        await tester.tap(clearCompareBtn);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('products-compare-panel')), findsNothing);

        final analyzeErgo = find.byKey(
          const Key('product-analyze-prod-ergo-chair-x'),
        );
        await tester.ensureVisible(analyzeErgo);
        await tester.tap(analyzeErgo);
        await tester.pumpAndSettle();

        expect(find.textContaining('Herman Miller Embody'), findsWidgets);

        final approveBtn = find.byKey(const Key('product-approve-btn'));
        await tester.ensureVisible(approveBtn);
        await tester.tap(approveBtn);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('product-decision-confirm')));
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Informe uma justificativa objetiva para registrar no histórico.',
          ),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('product-decision-justification')),
          'EPC validado e cookie de 30 dias favorável.',
        );
        await tester.tap(find.byKey(const Key('product-decision-confirm')));
        await tester.pumpAndSettle();

        final generateBtn = find.byKey(
          const Key('product-generate-content-btn'),
        );
        await tester.ensureVisible(generateBtn);
        await tester.tap(generateBtn);
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byType(VyronPageHeader),
            matching: find.text('Conteúdo'),
          ),
          findsOneWidget,
        );
      },
    );
  });
}
