import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vyron/app.dart';
import 'package:vyron/application/state/vyron_access_notifier.dart';
import 'package:vyron/application/state/vyron_state_notifier.dart';
import 'package:vyron/core/notifications/vyron_local_notifications.dart';
import 'package:vyron/core/security/secure_access_storage.dart';
import 'package:vyron/core/security/vyron_access_rules.dart';
import 'package:vyron/core/theme/vyron_theme.dart';
import 'package:vyron/core/widgets/vyron_ui.dart';
import 'package:vyron/data/seed_data.dart';
import 'package:vyron/data/storage/atomic_state_storage.dart';
import 'package:vyron/domain/models/vyron_enums.dart';

Widget _buildAuthorizedApp({
  VyronThemeMode themeMode = VyronThemeMode.dark,
  UiLanguage language = UiLanguage.ptBR,
  VyronLocalNotificationsService? notificationService,
  VyronStateStorage? stateStorageOverride,
}) {
  final session = buildAuthenticatedSession(
    VyronAccessSession.initial(),
    DateTime.now().millisecondsSinceEpoch,
  );
  final accessStorage = InMemoryAccessStorage(session);
  final seeded = buildInitialVyronState();
  final initial = seeded.copyWith(
    settings: seeded.settings.copyWith(
      theme: themeMode,
      uiLanguage: language,
    ),
  );
  final storage = stateStorageOverride ?? InMemoryVyronStateStorage();
  unawaited(storage.saveState(initial));

  return ProviderScope(
    overrides: [
      vyronStateStorageProvider.overrideWithValue(storage),
      vyronAccessStorageProvider.overrideWithValue(accessStorage),
      if (notificationService != null)
        vyronLocalNotificationsProvider.overrideWithValue(notificationService),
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

Future<void> _holdToOpenStopAll(
  WidgetTester tester,
  Finder target, {
  Duration holdDuration = const Duration(milliseconds: 1200),
}) async {
  await tester.ensureVisible(target);
  final gesture = await tester.startGesture(tester.getCenter(target));
  await tester.pump(holdDuration);
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Prompt 3 — STOP ALL em 3 etapas, Notificações honestas e UX simples', () {
    testWidgets(
      'STOP ALL exige segurar ~1.1s, valida motivo/chip na etapa 2, permite voltar/cancelar na etapa 3 e halta apenas ao confirmar',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(_buildAuthorizedApp());
        await tester.pumpAndSettle();

        final sidebarStopAll = find.byKey(const Key('vyron-stop-all-btn'));
        expect(sidebarStopAll, findsOneWidget);

        // Soltar antes do tempo (400ms) cancela e NUNCA abre modal nem halta
        await _holdToOpenStopAll(
          tester,
          sidebarStopAll,
          holdDuration: const Duration(milliseconds: 400),
        );
        expect(find.byKey(const Key('vyron-control-continue')), findsNothing);
        expect(find.byKey(const Key('vyron-halted-banner')), findsNothing);

        // Segurar completo (~1.2s) abre Etapa 2 (Impacto + Motivo)
        await _holdToOpenStopAll(tester, sidebarStopAll);
        expect(find.byKey(const Key('vyron-control-continue')), findsOneWidget);
        expect(
          find.byKey(const Key('vyron-halt-preset-maintenance')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('vyron-halt-preset-anomaly')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('vyron-halt-preset-strategy')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('vyron-halt-preset-other')),
          findsOneWidget,
        );

        // Sem chip nem motivo customizado, continuar não avança para Etapa 3
        await tester.tap(find.byKey(const Key('vyron-control-continue')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('vyron-control-continue')), findsOneWidget);
        expect(find.byKey(const Key('vyron-control-confirm')), findsNothing);

        // Seleciona chip e avança para Etapa 3
        await tester.tap(find.byKey(const Key('vyron-halt-preset-anomaly')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('vyron-control-continue')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('vyron-control-back')), findsOneWidget);
        expect(find.byKey(const Key('vyron-control-cancel')), findsOneWidget);
        expect(find.byKey(const Key('vyron-control-confirm')), findsOneWidget);

        // Voltar retorna para Etapa 2 sem perder estado e sem haltar
        await tester.tap(find.byKey(const Key('vyron-control-back')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('vyron-control-continue')), findsOneWidget);
        expect(find.byKey(const Key('vyron-halted-banner')), findsNothing);

        // Avança de novo e cancela na Etapa 3 -> não halta
        await tester.tap(find.byKey(const Key('vyron-control-continue')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('vyron-control-cancel')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('vyron-halted-banner')), findsNothing);

        // Fluxo completo via quick halt do Início (em Segurança e funcionamento) -> Etapa 2 -> Etapa 3 -> Confirmar
        final safeguards = find.byKey(
          const Key('overview-safeguards-disclosure'),
        );
        await tester.ensureVisible(safeguards);
        await tester.tap(safeguards);
        await tester.pumpAndSettle();

        final quickHalt = find.byKey(const Key('overview-quick-halt-btn'));
        await _holdToOpenStopAll(tester, quickHalt);
        await tester.tap(find.byKey(const Key('vyron-halt-preset-strategy')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('vyron-control-continue')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('vyron-control-confirm')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('vyron-halted-banner')), findsOneWidget);
      },
    );

    testWidgets(
      'STOP ALL mantém exigência de segurar na tela Mais e Configurações em mobile 390x844',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(_buildAuthorizedApp());
        await tester.pumpAndSettle();

        // Entra em Mais e testa toque curto em vyron-more-stop-all-btn
        await tester.tap(find.byKey(const Key('vyron-bottom-nav-more')));
        await tester.pumpAndSettle();

        final moreStopAll = find.byKey(const Key('vyron-more-stop-all-btn'));
        await _holdToOpenStopAll(
          tester,
          moreStopAll,
          holdDuration: const Duration(milliseconds: 350),
        );
        expect(find.byKey(const Key('vyron-control-continue')), findsNothing);
        expect(find.byKey(const Key('vyron-halted-banner')), findsNothing);

        // Navega para Configurações e confirma atalho direto para Notificações + STOP ALL
        final settingsNav = find.byKey(const Key('vyron-nav-settings'));
        await tester.ensureVisible(settingsNav);
        await tester.tap(settingsNav);
        await tester.pumpAndSettle();

        final openNotifsBtn = find.byKey(
          const Key('settings-open-notifications-btn'),
        );
        await tester.ensureVisible(openNotifsBtn);
        expect(openNotifsBtn, findsOneWidget);

        final settingsStopAll = find.byKey(const Key('settings-stop-all-btn'));
        await _holdToOpenStopAll(tester, settingsStopAll);
        await tester.tap(
          find.byKey(const Key('vyron-halt-preset-maintenance')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('vyron-control-continue')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('vyron-control-confirm')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('vyron-halted-banner')), findsOneWidget);

        // Volta para Mais e verifica botão de Retomar operação no modo pausado
        await tester.tap(find.byKey(const Key('vyron-bottom-nav-more')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('vyron-more-resume-btn')), findsOneWidget);
      },
    );

    testWidgets(
      'Notificações bloqueadas no Android exibem appLabel honesto, bloqueiam simulação falsa e abrem ajustes',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        const channel = MethodChannel(
          'com.marcuszorzetti.vyron/prompt3_notif_honesty',
        );
        final recorded = <MethodCall>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              recorded.add(call);
              if (call.method == 'getNotificationStatus') {
                return <String, Object?>{
                  'supported': true,
                  'apiLevel': 34,
                  'permissionStatus': 'permanentlyDenied',
                  'areNotificationsEnabled': false,
                  'channelId': 'vyron_operational_alerts_v1',
                  'channelEnabled': false,
                  'channelImportance': 0,
                  'channelSoundEnabled': false,
                  'channelVibrationEnabled': false,
                  'ringerMode': 'normal',
                  'interruptionFilter': 'all',
                  'canDisplayNow': false,
                  'packageName': 'com.marcuszorzetti.vyron.preview',
                  'appLabel': 'Vyron Preview',
                };
              }
              if (call.method == 'openNotificationSettings') {
                return true;
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null);
        });

        final service = MethodChannelVyronLocalNotifications(
          channel: channel,
          forceAndroidSupportForTest: true,
        );
        addTearDown(service.dispose);

        await tester.pumpWidget(_buildAuthorizedApp(notificationService: service));
        await tester.pumpAndSettle();

        // Atalho em Configurações -> Notificações
        await tester.tap(find.byKey(const Key('vyron-bottom-nav-more')));
        await tester.pumpAndSettle();
        final settingsNav = find.byKey(const Key('vyron-nav-settings'));
        await tester.ensureVisible(settingsNav);
        await tester.tap(settingsNav);
        await tester.pumpAndSettle();

        final openNotifsBtn = find.byKey(
          const Key('settings-open-notifications-btn'),
        );
        await tester.ensureVisible(openNotifsBtn);
        await tester.tap(openNotifsBtn);
        await tester.pumpAndSettle();

        expect(find.text('Notificações desativadas'), findsOneWidget);
        expect(find.text('Ativar notificações'), findsOneWidget);
        expect(find.textContaining('Vyron Preview'), findsWidgets);

        // Testar notificação NÃO deve simular envio bem-sucedido quando OS bloqueou
        await tester.tap(find.byKey(const Key('notifications-simulate-btn')));
        await tester.pumpAndSettle();
        expect(
          recorded.where((c) => c.method == 'showLocalNotification'),
          isEmpty,
        );
        expect(
          find.byKey(const Key('notifications-sim-feedback')),
          findsOneWidget,
        );
        expect(find.textContaining('Vyron Preview'), findsWidgets);

        await tester.tap(
          find.byKey(const Key('notifications-open-settings-btn')),
        );
        await tester.pumpAndSettle();
        expect(
          recorded.where((c) => c.method == 'openNotificationSettings').length,
          1,
        );
      },
    );

    testWidgets(
      'Módulos simplificados (Resultados, Marcas, Canais, Automações, Histórico) usam linguagem natural e renderizam sem overflow em viewports variadas',
      (tester) async {
        final viewports = <Size>[
          const Size(360, 780),
          const Size(390, 844),
          const Size(844, 390),
          const Size(1280, 800),
        ];

        for (final viewport in viewports) {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          await tester.pumpWidget(
            _buildAuthorizedApp(
              themeMode: viewport.width >= 1000
                  ? VyronThemeMode.light
                  : VyronThemeMode.dark,
            ),
          );
          await tester.pumpAndSettle();

          Future<void> openModule(NavModule module) async {
            if (viewport.width >= 1000) {
              final nav = find.byKey(Key('vyron-nav-${module.wire}'));
              await tester.ensureVisible(nav);
              await tester.tap(nav);
              await tester.pumpAndSettle();
            } else {
              await tester.tap(find.byKey(const Key('vyron-bottom-nav-more')));
              await tester.pumpAndSettle();
              final nav = find.byKey(Key('vyron-nav-${module.wire}'));
              await tester.ensureVisible(nav);
              await tester.tap(nav);
              await tester.pumpAndSettle();
            }
          }

          // Resultados (Analytics): Q&A cards visíveis + atribuição recolhida por padrão
          await openModule(NavModule.analytics);
          expect(
            find.descendant(
              of: find.byType(VyronPageHeader),
              matching: find.text('Resultados'),
            ),
            findsOneWidget,
          );
          expect(find.text('O que está crescendo'), findsOneWidget);
          expect(find.text('O que precisa de atenção'), findsOneWidget);
          expect(find.text('O que os dados sugerem'), findsOneWidget);
          expect(
            find.byKey(const Key('analytics-attribution-disclosure')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          // Marcas (Brands): alerta de canal com atenção visível
          await openModule(NavModule.brands);
          expect(
            find.descendant(
              of: find.byType(VyronPageHeader),
              matching: find.text('Marcas'),
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          // Canais (Channels): faixa de atenção para canal com problema
          await openModule(NavModule.channels);
          expect(
            find.descendant(
              of: find.byType(VyronPageHeader),
              matching: find.text('Canais'),
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('channels-health-alert')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          // Automações: linguagem simples sem jargão "Nível" na lista principal
          await openModule(NavModule.automations);
          expect(
            find.descendant(
              of: find.byType(VyronPageHeader),
              matching: find.text('Automações'),
            ),
            findsOneWidget,
          );
          expect(find.textContaining('Nível '), findsNothing);
          expect(tester.takeException(), isNull);

          // Histórico (Activity): justificativa sob progressive disclosure + ator humanizado
          await openModule(NavModule.activity);
          expect(
            find.descendant(
              of: find.byType(VyronPageHeader),
              matching: find.text('Histórico'),
            ),
            findsOneWidget,
          );
          expect(find.textContaining('batch-executor'), findsNothing);
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
