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
import 'package:vyron/data/seed_data.dart';
import 'package:vyron/data/storage/atomic_state_storage.dart';
import 'package:vyron/domain/models/operations_settings_models.dart';
import 'package:vyron/domain/models/vyron_enums.dart';

class _MockNativeChannelHarness {
  _MockNativeChannelHarness({
    Map<String, Object?>? statusOverride,
    this.initialPayload,
  }) : statusMap =
           statusOverride ??
           <String, Object?>{
             'supported': true,
             'apiLevel': 34,
             'permissionStatus': 'granted',
             'areNotificationsEnabled': true,
             'channelId': 'vyron_operational_alerts_v1',
             'channelEnabled': true,
             'channelImportance': 4,
             'channelSoundEnabled': true,
             'channelVibrationEnabled': true,
             'ringerMode': 'normal',
             'interruptionFilter': 'all',
             'canDisplayNow': true,
             'packageName': 'com.marcuszorzetti.vyron.preview',
             'appLabel': 'Vyron Preview',
           };

  final List<MethodCall> recordedCalls = <MethodCall>[];
  Map<String, Object?> statusMap;
  Map<String, Object?>? initialPayload;
  bool openSettingsResult = true;
  bool dispatchSuccess = true;
  String dispatchReason = 'dispatched';

  Future<dynamic> handleMethodCall(MethodCall call) async {
    recordedCalls.add(call);
    switch (call.method) {
      case 'getNotificationStatus':
        return statusMap;
      case 'requestNotificationPermission':
        statusMap = <String, Object?>{
          ...statusMap,
          'permissionStatus': 'granted',
          'canDisplayNow': true,
        };
        return statusMap;
      case 'openNotificationSettings':
        return openSettingsResult;
      case 'showLocalNotification':
        final ringer = statusMap['ringerMode'] as String? ?? 'normal';
        final dnd = statusMap['interruptionFilter'] as String? ?? 'all';
        final muted = ringer == 'silent' || dnd == 'none' || dnd == 'alarms';
        return <String, Object?>{
          'dispatched': dispatchSuccess,
          'reason': dispatchReason,
          'mutedByDevice': muted,
          'status': statusMap,
        };
      case 'consumeInitialNotificationPayload':
        final payload = initialPayload;
        initialPayload = null;
        return payload;
      default:
        return null;
    }
  }
}

Widget _buildApp({
  required VyronLocalNotificationsService notificationService,
  VyronAccessSession? initialSession,
}) {
  final accessStorage = InMemoryAccessStorage(initialSession);
  final seeded = buildInitialVyronState();
  final stateStorage = InMemoryVyronStateStorage();
  unawaited(stateStorage.saveState(seeded));

  return ProviderScope(
    overrides: [
      vyronStateStorageProvider.overrideWithValue(stateStorage),
      vyronAccessStorageProvider.overrideWithValue(accessStorage),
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

Future<void> _submitPasswordAndSettle(
  WidgetTester tester,
  String password,
) async {
  await tester.enterText(
    find.byKey(const Key('vyron-access-password')),
    password,
  );
  await tester.tap(find.byKey(const Key('vyron-access-submit')));
  await tester.pump();
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
  });
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Track B — MethodChannelVyronLocalNotifications bridge', () {
    test(
      'envia método showLocalNotification com prefixo simulado, payload e deduplica ID repetido',
      () async {
        const channel = MethodChannel(
          'com.marcuszorzetti.vyron/notifications_unit_test',
        );
        final harness = _MockNativeChannelHarness();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, harness.handleMethodCall);
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null);
        });

        final service = MethodChannelVyronLocalNotifications(
          channel: channel,
          forceAndroidSupportForTest: true,
        );
        addTearDown(service.dispose);

        const simItem = NotificationItem(
          id: 'notif-sim-101',
          type: NotificationType.operational,
          title: 'Revisão pendente no fluxo',
          message: 'Aprovar execução em lote #104.',
          timestamp: '2026-11-28T12:00:00Z',
          read: false,
          targetModule: NavModule.automations,
          targetId: 'auto-1',
          isSimulated: true,
        );

        final first = await service.showNotification(
          simItem,
          language: UiLanguage.ptBR,
        );
        expect(first.dispatched, isTrue);
        expect(first.reason, LocalDispatchReason.dispatched);
        expect(first.mutedByDevice, isFalse);

        final invokeCall = harness.recordedCalls.firstWhere(
          (c) => c.method == 'showLocalNotification',
        );
        final args = Map<Object?, Object?>.from(
          invokeCall.arguments as Map<Object?, Object?>,
        );
        expect(args['id'], 'notif-sim-101');
        expect(args['title'], '[TESTE SIMULADO] Revisão pendente no fluxo');
        expect(args['subText'], 'Notificação local simulada');
        expect(args['targetModule'], 'automations');
        expect(args['targetId'], 'auto-1');
        expect(args['isSimulated'], isTrue);

        // Segunda chamada com o mesmo ID é deduplicada no cliente sem reenviar ao SO
        final second = await service.showNotification(
          simItem,
          language: UiLanguage.ptBR,
        );
        expect(second.dispatched, isFalse);
        expect(second.reason, LocalDispatchReason.alreadyDispatched);
        expect(
          harness.recordedCalls
              .where((c) => c.method == 'showLocalNotification')
              .length,
          1,
        );
      },
    );

    test(
      'consumeInitialTap e stream onNotificationTapped decodificam payload nativo',
      () async {
        const channel = MethodChannel(
          'com.marcuszorzetti.vyron/notifications_tap_test',
        );
        final harness = _MockNativeChannelHarness(
          initialPayload: <String, Object?>{
            'notificationId': 'notif-cold-9',
            'targetModule': 'finance',
            'isSimulated': false,
          },
        );
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, harness.handleMethodCall);
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null);
        });

        final service = MethodChannelVyronLocalNotifications(
          channel: channel,
          forceAndroidSupportForTest: true,
        );
        addTearDown(service.dispose);

        final initial = await service.consumeInitialTap();
        expect(initial, isNotNull);
        expect(initial!.notificationId, 'notif-cold-9');
        expect(initial.targetModule, NavModule.finance);

        final again = await service.consumeInitialTap();
        expect(again, isNull);

        final received = <NotificationTapPayload>[];
        final sub = service.onNotificationTap.listen(received.add);
        addTearDown(sub.cancel);

        await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(
              channel.name,
              channel.codec.encodeMethodCall(
                const MethodCall('onNotificationTapped', <String, Object?>{
                  'notificationId': 'notif-warm-2',
                  'targetModule': 'automations',
                  'targetId': 'auto-2',
                  'isSimulated': true,
                }),
              ),
              (_) {},
            );

        expect(received.length, 1);
        expect(received.single.notificationId, 'notif-warm-2');
        expect(received.single.targetModule, NavModule.automations);
        expect(received.single.targetId, 'auto-2');
        expect(received.single.isSimulated, isTrue);
      },
    );
  });

  group('Track B — UI de notificações e roteamento por toque', () {
    testWidgets(
      'Simular notificação dispara bridge nativo, exibe badge Simulada (Teste) e trata aparelho silenciado',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        const channel = MethodChannel(
          'com.marcuszorzetti.vyron/notifications_ui_sim',
        );
        final harness = _MockNativeChannelHarness(
          statusOverride: <String, Object?>{
            'supported': true,
            'apiLevel': 34,
            'permissionStatus': 'granted',
            'areNotificationsEnabled': true,
            'channelId': 'vyron_operational_alerts_v1',
            'channelEnabled': true,
            'channelImportance': 4,
            'channelSoundEnabled': true,
            'channelVibrationEnabled': true,
            'ringerMode': 'silent',
            'interruptionFilter': 'all',
            'canDisplayNow': true,
            'packageName': 'com.marcuszorzetti.vyron.preview',
            'appLabel': 'Vyron Preview',
          },
        );
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, harness.handleMethodCall);
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null);
        });

        final service = MethodChannelVyronLocalNotifications(
          channel: channel,
          forceAndroidSupportForTest: true,
        );
        addTearDown(service.dispose);

        final activeSession = buildAuthenticatedSession(
          VyronAccessSession.initial(),
          DateTime.now().millisecondsSinceEpoch,
        );
        await tester.pumpWidget(
          _buildApp(notificationService: service, initialSession: activeSession),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('vyron-header-notifications-btn')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('notifications-os-status-card')),
          findsOneWidget,
        );
        expect(
          find.textContaining('silencioso ou Não Perturbe'),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            'Notificações externas por servidor ainda não estão ativas',
          ),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('notifications-simulate-btn')));
        await tester.pumpAndSettle();

        expect(
          harness.recordedCalls
              .where((c) => c.method == 'showLocalNotification')
              .length,
          1,
        );
        expect(find.text('Simulada (Teste)'), findsOneWidget);
        expect(
          find.byKey(const Key('notifications-sim-feedback')),
          findsOneWidget,
        );
        expect(
          find.textContaining('modo silencioso ou Não Perturbe'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Permissão negada exibe CTA Permitir no Android e negada permanentemente oferece Abrir ajustes do sistema',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        const channel = MethodChannel(
          'com.marcuszorzetti.vyron/notifications_ui_perm',
        );
        final harness = _MockNativeChannelHarness(
          statusOverride: <String, Object?>{
            'supported': true,
            'apiLevel': 34,
            'permissionStatus': 'denied',
            'areNotificationsEnabled': true,
            'channelId': 'vyron_operational_alerts_v1',
            'channelEnabled': true,
            'channelImportance': 4,
            'channelSoundEnabled': true,
            'channelVibrationEnabled': true,
            'ringerMode': 'normal',
            'interruptionFilter': 'all',
            'canDisplayNow': false,
            'packageName': 'com.marcuszorzetti.vyron.preview',
            'appLabel': 'Vyron Preview',
          },
        );
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, harness.handleMethodCall);
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null);
        });

        final service = MethodChannelVyronLocalNotifications(
          channel: channel,
          forceAndroidSupportForTest: true,
        );
        addTearDown(service.dispose);

        final activeSession = buildAuthenticatedSession(
          VyronAccessSession.initial(),
          DateTime.now().millisecondsSinceEpoch,
        );
        await tester.pumpWidget(
          _buildApp(notificationService: service, initialSession: activeSession),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('vyron-header-notifications-btn')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('notifications-request-permission-btn')),
          findsOneWidget,
        );
        expect(find.text('Notificações desativadas'), findsOneWidget);
        expect(find.text('Precisa de permissão'), findsOneWidget);
        expect(find.text('Ativar notificações'), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('notifications-request-permission-btn')),
        );
        await tester.pumpAndSettle();
        expect(
          harness.recordedCalls.any(
            (c) => c.method == 'requestNotificationPermission',
          ),
          isTrue,
        );
        expect(find.text('Ativadas'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Estado com permissão negada permanentemente oferece Abrir ajustes do sistema
        const permDeniedChannel = MethodChannel(
          'com.marcuszorzetti.vyron/notifications_ui_perm_denied',
        );
        final permDeniedHarness = _MockNativeChannelHarness(
          statusOverride: <String, Object?>{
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
          },
        );
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              permDeniedChannel,
              permDeniedHarness.handleMethodCall,
            );
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(permDeniedChannel, null);
        });

        final permDeniedService = MethodChannelVyronLocalNotifications(
          channel: permDeniedChannel,
          forceAndroidSupportForTest: true,
        );
        addTearDown(permDeniedService.dispose);

        await tester.pumpWidget(
          _buildApp(
            notificationService: permDeniedService,
            initialSession: activeSession,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('vyron-header-notifications-btn')));
        await tester.pumpAndSettle();

        expect(find.text('Notificações desativadas'), findsOneWidget);
        expect(find.text('Desativadas no Android'), findsOneWidget);
        expect(find.text('Ativar notificações'), findsOneWidget);
        expect(find.textContaining('Vyron Preview'), findsWidgets);
        expect(
          find.byKey(const Key('notifications-request-permission-btn')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('notifications-open-settings-btn')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('notifications-simulate-btn')));
        await tester.pumpAndSettle();
        expect(
          permDeniedHarness.recordedCalls
              .where((c) => c.method == 'showLocalNotification')
              .length,
          0,
        );
        expect(
          find.byKey(const Key('notifications-sim-feedback')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const Key('notifications-open-settings-btn')),
        );
        await tester.pumpAndSettle();
        expect(
          permDeniedHarness.recordedCalls.any(
            (c) => c.method == 'openNotificationSettings',
          ),
          isTrue,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Cold-start com bloqueio Vyron Access enfileira deep-link e abre módulo alvo apenas após desbloqueio',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        const channel = MethodChannel(
          'com.marcuszorzetti.vyron/notifications_cold_locked',
        );
        final harness = _MockNativeChannelHarness(
          initialPayload: <String, Object?>{
            'notificationId': 'notif-1',
            'targetModule': 'automations',
            'isSimulated': true,
          },
        );
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, harness.handleMethodCall);
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null);
        });

        final service = MethodChannelVyronLocalNotifications(
          channel: channel,
          forceAndroidSupportForTest: true,
        );
        addTearDown(service.dispose);

        await tester.pumpWidget(_buildApp(notificationService: service));
        await tester.pumpAndSettle();

        // Permanece protegido no Vyron Access até autenticar
        expect(find.byKey(const Key('vyron-access-password')), findsOneWidget);
        expect(
          find.byKey(const Key('automations-system-control-btn')),
          findsNothing,
        );

        await _submitPasswordAndSettle(tester, 'vyron2026');

        // Após desbloquear, roteia diretamente ao módulo alvo da notificação
        expect(find.text('Automações'), findsWidgets);
        expect(
          find.byKey(const Key('automations-system-control-btn')),
          findsOneWidget,
        );

        // Toque warm adicional encaminha direto para Financeiro
        await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(
              channel.name,
              channel.codec.encodeMethodCall(
                const MethodCall('onNotificationTapped', <String, Object?>{
                  'notificationId': 'notif-2',
                  'targetModule': 'finance',
                  'isSimulated': false,
                }),
              ),
              (_) {},
            );
        await tester.pumpAndSettle();

        expect(find.text('Finanças'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
