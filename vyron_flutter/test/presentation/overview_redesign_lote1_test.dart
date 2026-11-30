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

VyronState _cleanCalmState(
  VyronState s, {
  AgentRunState agentState = AgentRunState.running,
}) {
  return s.copyWith(
    products: s.products
        .where((p) => p.status != ProductStatus.candidate)
        .toList(),
    contents: s.contents
        .where((c) => c.status == ContentStatus.published)
        .toList(),
    automations: s.automations
        .map(
          (a) => a.copyWith(
            state: agentState,
            pendingApprovalCount: 0,
            clearPendingSummary: true,
          ),
        )
        .toList(),
    jobRuns: const [],
  );
}

void main() {
  group('Lote 1 — Redesign Profundo do Dashboard (Início)', () {
    testWidgets(
      'apresenta hierarquia limpa sem contradições, Caixa atual como destaque único e sem duplicar pendências em mobile e desktop',
      (tester) async {
        for (final size in const [Size(390, 844), Size(1280, 800)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          await tester.pumpWidget(_buildOverviewTestApp());
          await tester.pumpAndSettle();

          // Ambiguous standalone "Ativo" badge removed from Overview header
          expect(find.text('Ativo'), findsNothing);
          expect(find.byKey(const Key('overview-scope-chip')), findsOneWidget);
          expect(find.byKey(const Key('overview-mini-menu')), findsOneWidget);

          // Core sections
          expect(
            find.byKey(const Key('overview-intelligence-hero')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('overview-results-panel')),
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
            find.byKey(const Key('overview-actions-panel')),
            findsOneWidget,
          );

          // Non-contradictory status when real pending items & automation error exist
          expect(
            find.text('Tudo está funcionando normalmente'),
            findsNothing,
          );
          expect(
            find.text('5 coisas precisam da sua atenção'),
            findsOneWidget,
          );
          expect(find.text('5 pendente(s)'), findsOneWidget);

          // Acesso rápido must NOT duplicate pending actions or STOP ALL
          final quickAccessPanel = find.byKey(
            const Key('overview-actions-panel'),
          );
          expect(
            find.descendant(
              of: quickAccessPanel,
              matching: find.text('Revisar conteúdos'),
            ),
            findsNothing,
          );
          expect(
            find.descendant(
              of: quickAccessPanel,
              matching: find.text('Avaliar produtos'),
            ),
            findsNothing,
          );
          expect(find.byKey(const Key('overview-quick-halt-btn')), findsNothing);

          // Single primary financial highlight: Caixa atual + Recebido + Despesas pagas
          expect(find.text('Caixa atual'), findsOneWidget);
          expect(find.textContaining('Recebido'), findsOneWidget);
          expect(find.textContaining('Despesas pagas'), findsOneWidget);
          expect(find.text('Vendas confirmadas'), findsNothing);
          expect(find.text('Aguardando confirmação'), findsNothing);

          // Expanding inline finance details reveals confirmed/pending/projection strictly separated
          final financeToggle = find.byKey(
            const Key('overview-finance-details-toggle'),
          );
          await tester.ensureVisible(financeToggle);
          await tester.tap(financeToggle);
          await tester.pumpAndSettle();
          expect(find.text('Vendas confirmadas'), findsOneWidget);
          expect(find.text('Aguardando confirmação'), findsOneWidget);
          expect(
            find.textContaining('Estimativa futura separada:'),
            findsOneWidget,
          );

          // Secondary disclosures collapsed by default
          expect(find.text('Evolução de vendas e caixa'), findsNothing);
          expect(find.text('O que já funciona'), findsNothing);

          // No forbidden technical jargon on Home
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
            'SHA-256',
            'score-6.1',
          ]) {
            expect(find.textContaining(forbidden), findsNothing);
          }
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'mini-menu de 4 atalhos navega sem truncamento em mobile estreito (360x780), paisagem (844x390) e com insets Android',
      (tester) async {
        for (final size in const [Size(360, 780), Size(844, 390)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
          tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetViewPadding();
            tester.view.resetPadding();
          });

          await tester.pumpWidget(_buildOverviewTestApp());
          await tester.pumpAndSettle();

          expect(find.text('Resumo'), findsOneWidget);
          expect(find.text('Dinheiro'), findsOneWidget);
          expect(find.text('Atenção'), findsOneWidget);
          expect(find.text('Atividade'), findsOneWidget);

          final workNav = find.byKey(const Key('overview-mini-nav-working'));
          await tester.ensureVisible(workNav);
          await tester.tap(workNav);
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('overview-working-panel')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'distingue corretamente estado normal ativo, automações pausadas sem pendências e estado sem dados/atividades',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        // 1. Normal active running with zero pending items
        await tester.pumpWidget(
          _buildOverviewTestApp(
            transform: (s) => _cleanCalmState(s, agentState: AgentRunState.running),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Tudo está funcionando normalmente'), findsOneWidget);
        expect(
          find.text('Sistema ativo · Automações rodando'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('overview-attention-calm')), findsOneWidget);
        expect(find.text('Tudo em ordem por aqui'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 2. Automations paused without pending items (must NOT look like running)
        await tester.pumpWidget(
          _buildOverviewTestApp(
            transform: (s) => _cleanCalmState(s, agentState: AgentRunState.idle),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Algumas atividades estão pausadas'), findsOneWidget);
        expect(
          find.text('Aplicativo pronto · Automações paradas'),
          findsOneWidget,
        );
        expect(find.text('Tudo está funcionando normalmente'), findsNothing);
        expect(tester.takeException(), isNull);

        // 3. Empty finance & empty activities state (truthful, no fabricated entries)
        await tester.pumpWidget(
          _buildOverviewTestApp(
            transform: (s) => _cleanCalmState(s).copyWith(
              financeEntries: const [],
              activities: const [],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Sem lançamentos financeiros neste filtro.'),
          findsOneWidget,
        );
        expect(
          find.text('Nada registrado recentemente nesse filtro.'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'filtro do Início permite trocar marca, período e moeda com atualização imediata',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(_buildOverviewTestApp());
        await tester.pumpAndSettle();

        expect(find.textContaining('Todas as marcas'), findsOneWidget);
        expect(find.textContaining('Últimos 30 dias'), findsOneWidget);
        expect(find.textContaining('BRL'), findsWidgets);

        await tester.tap(find.byKey(const Key('overview-scope-chip')));
        await tester.pumpAndSettle();

        expect(find.text('Filtros do Início'), findsOneWidget);
        await tester.tap(find.text('USD'));
        await tester.pumpAndSettle();

        expect(find.textContaining('USD'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'estado halted exibe segurança expandida com Liberar e retomar e idioma inglês/tema claro funciona sem erros',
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

        await tester.pumpWidget(
          _buildOverviewTestApp(
            themeMode: VyronThemeMode.light,
            language: UiLanguage.enUS,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Overall status'), findsOneWidget);
        expect(find.text('Current cash'), findsOneWidget);
        expect(find.text('Needs your attention'), findsOneWidget);
        expect(find.text('What Vyron is doing'), findsOneWidget);
        expect(find.text('Quick access'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
