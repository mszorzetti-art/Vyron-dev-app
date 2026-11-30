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
import 'package:vyron/domain/models/operations_settings_models.dart';
import 'package:vyron/domain/models/vyron_enums.dart';

Widget _buildOverviewTestApp({
  VyronState Function(VyronState seeded)? transform,
  VyronThemeMode themeMode = VyronThemeMode.dark,
  UiLanguage language = UiLanguage.ptBR,
}) {
  final session = buildAuthenticatedSession(
    VyronAccessSession.initial(),
    DateTime.now().millisecondsSinceEpoch,
  );
  final accessStorage = InMemoryAccessStorage(session);
  final seeded = buildInitialVyronState();
  final base = seeded.copyWith(
    settings: seeded.settings.copyWith(
      theme: themeMode,
      uiLanguage: language,
    ),
  );
  final domain = transform != null ? transform(base) : base;
  final stateStorage = InMemoryVyronStateStorage();
  unawaited(stateStorage.saveState(domain));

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
  group('Lote 1 — Redesign Profundo do Dashboard (Início)', () {
    testWidgets(
      'renderiza hierarquia das 5 seções, mini-menu discreto, projeção isolada e disclosures recolhidos em mobile e desktop',
      (tester) async {
        for (final size in const [Size(390, 844), Size(1280, 800)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          await tester.pumpWidget(_buildOverviewTestApp());
          await tester.pumpAndSettle();

          // 5 core sections + mini-menu
          expect(find.byKey(const Key('overview-mini-menu')), findsOneWidget);
          expect(
            find.byKey(const Key('overview-intelligence-hero')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('overview-attention-panel')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('overview-working-panel')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('overview-results-panel')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('overview-actions-panel')),
            findsOneWidget,
          );

          // Plain-language financial separation + isolated future projection
          expect(find.text('Em caixa (já recebido)'), findsOneWidget);
          expect(find.text('Vendas confirmadas'), findsOneWidget);
          expect(find.text('Aguardando confirmação'), findsOneWidget);
          expect(
            find.textContaining('Estimativa futura separada:'),
            findsOneWidget,
          );

          // Secondary charts and system safeguards collapsed by default on both mobile & desktop
          expect(
            find.byKey(const Key('overview-explore-disclosure')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('overview-safeguards-disclosure')),
            findsOneWidget,
          );
          expect(find.text('Evolução de vendas e caixa'), findsNothing);
          expect(find.text('O que já funciona'), findsNothing);

          // Forbidden technical jargon must never appear on the Home dashboard
          for (final forbidden in const [
            'System Control',
            'Controle do Sistema',
            'Intelligence',
            'Inteligência',
            'Pipeline',
            'Pending Actions',
            'Ações Pendentes',
            'Operational Status',
            'Status Operacional',
            'Performance Metrics',
            'Métricas de Performance',
            'KPI',
          ]) {
            expect(find.textContaining(forbidden), findsNothing);
          }
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'mini-menu navega até seções da tela e respeita viewports estreitos (360x780) e paisagem (844x390)',
      (tester) async {
        for (final size in const [Size(360, 780), Size(844, 390)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          await tester.pumpWidget(_buildOverviewTestApp());
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('overview-mini-nav-status')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('overview-mini-nav-attention')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('overview-mini-nav-working')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('overview-mini-nav-results')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('overview-mini-nav-actions')),
            findsOneWidget,
          );

          final actionsNav = find.byKey(const Key('overview-mini-nav-actions'));
          await tester.ensureVisible(actionsNav);
          await tester.tap(actionsNav);
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('overview-quick-halt-btn')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'exibe estado calmo quando não há pendências (ativo e automações paradas)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          _buildOverviewTestApp(
            transform: (s) => s.copyWith(
              products: s.products
                  .where((p) => p.status != ProductStatus.candidate)
                  .toList(),
              contents: s.contents
                  .where((c) => c.status == ContentStatus.published)
                  .toList(),
              automations: s.automations
                  .map(
                    (a) => a.copyWith(
                      state: AgentRunState.running,
                      pendingApprovalCount: 0,
                    ),
                  )
                  .toList(),
              jobRuns: const [],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('overview-attention-calm')), findsOneWidget);
        expect(find.text('Tudo em ordem por aqui'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          _buildOverviewTestApp(
            transform: (s) => s.copyWith(
              products: s.products
                  .where((p) => p.status != ProductStatus.candidate)
                  .toList(),
              contents: s.contents
                  .where((c) => c.status == ContentStatus.published)
                  .toList(),
              automations: s.automations
                  .map(
                    (a) => a.copyWith(
                      state: AgentRunState.idle,
                      pendingApprovalCount: 0,
                    ),
                  )
                  .toList(),
              jobRuns: const [],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('overview-attention-calm')), findsOneWidget);
        expect(find.text('Automações paradas'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'exibe estado pausado por segurança com botão Liberar e retomar quando halted',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          _buildOverviewTestApp(
            transform: (s) => s.copyWith(
              systemControl: s.systemControl.copyWith(
                state: SystemControlStatus.halted,
                reason: 'Pausa de teste',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('O Vyron está pausado por segurança'), findsOneWidget);
        expect(
          find.byKey(const Key('overview-reconcile-resume-btn')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renderiza tema claro e idioma inglês sem erros ou jargões técnicos',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          _buildOverviewTestApp(
            themeMode: VyronThemeMode.light,
            language: UiLanguage.enUS,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Overall status'), findsOneWidget);
        expect(find.text('Needs your attention'), findsOneWidget);
        expect(find.text('What Vyron is doing'), findsOneWidget);
        expect(find.text('Business results'), findsOneWidget);
        expect(find.text('Quick actions'), findsOneWidget);
        expect(find.text('In cash (already received)'), findsOneWidget);
        expect(
          find.textContaining('Separate future estimate:'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
