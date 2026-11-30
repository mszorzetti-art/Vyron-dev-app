import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vyron/app.dart';
import 'package:vyron/application/state/vyron_access_notifier.dart';
import 'package:vyron/application/state/vyron_state_notifier.dart';
import 'package:vyron/core/security/secure_access_storage.dart';
import 'package:vyron/core/security/vyron_access_rules.dart';
import 'package:vyron/data/seed_data.dart';
import 'package:vyron/data/storage/atomic_state_storage.dart';
import 'package:vyron/domain/models/vyron_enums.dart';

Widget _buildAuthorizedApp({
  VyronThemeMode themeMode = VyronThemeMode.dark,
  UiLanguage language = UiLanguage.ptBR,
}) {
  final session = buildAuthenticatedSession(
    VyronAccessSession.initial(),
    DateTime.now().millisecondsSinceEpoch,
  );
  final accessStorage = InMemoryAccessStorage(session);
  final seeded = buildInitialVyronState();
  final state = seeded.copyWith(
    settings: seeded.settings.copyWith(theme: themeMode, uiLanguage: language),
  );
  final stateStorage = InMemoryVyronStateStorage();
  unawaited(stateStorage.saveState(state));

  return ProviderScope(
    overrides: [
      vyronStateStorageProvider.overrideWithValue(stateStorage),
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
  group('Prompt 2/3 — Produtos, Conteúdo e Finanças Simplificados', () {
    testWidgets(
      'Produtos exibe veredito claro primeiro, preserva nulos honestos e oculta regras avançadas em 360x780 e 390x844',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        for (final vp in const [Size(360, 780), Size(390, 844)]) {
          tester.view.physicalSize = vp;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(_buildAuthorizedApp());
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(const Key('vyron-bottom-nav-products')));
          await tester.pumpAndSettle();

          expect(find.text('Produtos'), findsWidgets);
          expect(
            find.byKey(const Key('product-summary-verdict-prod-unknown-epc')),
            findsOneWidget,
          );
          expect(find.text('Sem dado'), findsWidgets);
          expect(tester.takeException(), isNull);
        }

        // Open product detail and verify "Vale a pena?" conclusion card and clean actions
        final analyzeUnknown = find.byKey(
          const Key('product-analyze-prod-unknown-epc'),
        );
        await tester.ensureVisible(analyzeUnknown);
        await tester.tap(analyzeUnknown);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('product-plain-summary-card')),
          findsOneWidget,
        );
        expect(find.text('Vale a pena?'), findsOneWidget);
        expect(find.text('Faltam dados importantes'), findsOneWidget);
        expect(find.text('Não informado'), findsWidgets);
        expect(
          find.byKey(const Key('product-generate-content-btn')),
          findsOneWidget,
        );
        // Technical quality dropdown stays collapsed until expanded
        expect(
          find.byKey(const Key('product-quality-dropdown')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Conteúdo simplifica revisão antes de publicar, esconde hash SHA-256 em disclosure e Calendário funciona sem overflow em 360x780',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(_buildAuthorizedApp());
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('vyron-bottom-nav-content')));
        await tester.pumpAndSettle();

        expect(find.text('Conteúdo'), findsWidgets);
        expect(find.text('O que será publicado'), findsOneWidget);
        expect(find.text('Revisão antes de publicar'), findsOneWidget);
        expect(
          find.byKey(const Key('content-technical-details-disclosure')),
          findsOneWidget,
        );
        // SHA-256 manifest hash is hidden behind disclosure by default
        expect(find.byKey(const Key('content-current-hash')), findsNothing);

        // Expand technical disclosure and verify SHA-256 manifest hash is still accessible
        final techDisclosure = find.byKey(
          const Key('content-technical-details-disclosure'),
        );
        await tester.ensureVisible(techDisclosure);
        await tester.tap(techDisclosure);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('content-current-hash')), findsOneWidget);

        // Switch to Calendar and confirm mobile agenda renders cleanly at 360x780
        final calTab = find.descendant(
          of: find.byKey(const Key('content-subview-switch')),
          matching: find.text('Calendário'),
        );
        await tester.ensureVisible(calTab);
        await tester.tap(calTab);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('content-calendar-panel')), findsOneWidget);
        expect(find.byKey(const Key('content-cal-day-strip')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Finanças prioriza dinheiro em caixa, barra visual separada e FX colapsado em PT-BR/EN-US e Light/Dark',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);

        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        await tester.pumpWidget(
          _buildAuthorizedApp(
            themeMode: VyronThemeMode.light,
            language: UiLanguage.ptBR,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('vyron-bottom-nav-finance')));
        await tester.pumpAndSettle();

        expect(find.text('Finanças'), findsWidgets);
        expect(find.text('Como está seu dinheiro agora'), findsOneWidget);
        expect(
          find.byKey(const Key('finance-isolated-stage-mix')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('finance-fx-disclosure')), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Verify EN-US translation + dark mode on 1280x800
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pumpWidget(
          _buildAuthorizedApp(
            themeMode: VyronThemeMode.dark,
            language: UiLanguage.enUS,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('vyron-nav-finance')));
        await tester.pumpAndSettle();

        expect(find.text('Finance'), findsWidgets);
        expect(find.text('How your money looks right now'), findsOneWidget);
        expect(
          find.byKey(const Key('finance-isolated-stage-mix')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
