import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vyron/app.dart';
import 'package:vyron/application/state/vyron_access_notifier.dart';
import 'package:vyron/application/state/vyron_state_notifier.dart';
import 'package:vyron/core/security/secure_access_storage.dart';
import 'package:vyron/core/security/vyron_access_rules.dart';
import 'package:vyron/core/theme/vyron_theme.dart';
import 'package:vyron/core/widgets/vyron_ui.dart';
import 'package:vyron/data/seed_data.dart';
import 'package:vyron/data/storage/atomic_state_storage.dart';
import 'package:vyron/domain/models/vyron_enums.dart';

Widget _buildAuthorizedApp({VyronThemeMode themeMode = VyronThemeMode.dark}) {
  final session = buildAuthenticatedSession(
    VyronAccessSession.initial(),
    DateTime.now().millisecondsSinceEpoch,
  );
  final accessStorage = InMemoryAccessStorage(session);
  final seeded = buildInitialVyronState();
  final state = seeded.copyWith(
    settings: seeded.settings.copyWith(theme: themeMode),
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
  group('Redesign Ergonomics & Responsive Integrity', () {
    const allModules = <NavModule>[
      NavModule.overview,
      NavModule.brands,
      NavModule.products,
      NavModule.content,
      NavModule.channels,
      NavModule.analytics,
      NavModule.finance,
      NavModule.automations,
      NavModule.activity,
      NavModule.notifications,
      NavModule.settings,
    ];

    testWidgets(
      'todas as 11 telas renderizam sem exceção em desktop 1280x800 (Dark e Light)',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        for (final themeMode in VyronThemeMode.values) {
          await tester.pumpWidget(_buildAuthorizedApp(themeMode: themeMode));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final module in allModules) {
            final navItem = find.byKey(Key('vyron-nav-${module.wire}'));
            await tester.ensureVisible(navItem);
            await tester.tap(navItem);
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Exception on ${module.wire} in ${themeMode.wire}',
            );
          }
        }
      },
    );

    testWidgets(
      'todas as 11 telas renderizam sem overflow em mobile 390x844 e chrome fixo <= 15%',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          _buildAuthorizedApp(themeMode: VyronThemeMode.dark),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Mobile chrome budget: top header + bottom NavigationBar <= 15% of 844px (126.6px)
        final drawerBtn = find.byKey(const Key('vyron-open-drawer-btn'));
        final topHeaderSize = tester.getSize(
          find.byKey(const Key('vyron-top-header')),
        );
        final bottomNavSize = tester.getSize(find.byType(NavigationBar));
        expect(topHeaderSize.height, lessThanOrEqualTo(58.0));
        expect(
          topHeaderSize.height + bottomNavSize.height,
          lessThanOrEqualTo(844 * 0.15),
        );

        final mobileFailures = <String>[];
        for (final module in allModules) {
          await tester.tap(drawerBtn);
          await tester.pumpAndSettle();
          final navItem = find.byKey(Key('vyron-nav-${module.wire}'));
          await tester.ensureVisible(navItem);
          await tester.tap(navItem);
          await tester.pumpAndSettle();
          final ex = tester.takeException();
          if (ex != null) {
            final details = ex is FlutterError ? ex.toStringDeep() : '$ex';
            mobileFailures.add('Mobile exception on ${module.wire}:\n$details');
          }
        }
        expect(mobileFailures, isEmpty, reason: mobileFailures.join('\n---\n'));
      },
    );

    testWidgets(
      'VyronDisclosureSection inicia colapsada e alterna conteúdo ao tocar',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(_buildAuthorizedApp());
        await tester.pumpAndSettle();

        final disclosureTitle = find.text('Prontidão e travas operacionais');
        await tester.ensureVisible(disclosureTitle);
        expect(disclosureTitle, findsOneWidget);
        expect(find.text('Implementado (núcleo operacional)'), findsNothing);

        await tester.tap(disclosureTitle);
        await tester.pumpAndSettle();
        expect(find.text('Implementado (núcleo operacional)'), findsOneWidget);

        await tester.tap(disclosureTitle);
        await tester.pumpAndSettle();
        expect(find.text('Implementado (núcleo operacional)'), findsNothing);
      },
    );

    testWidgets('VyronToggleSwitch não-compacto garante alvo tátil >= 44px', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      var enabled = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: VyronTheme.dark(),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: VyronToggleSwitch(
                key: const Key('ergonomics-toggle-target'),
                value: enabled,
                label: 'Publicação automática',
                onChanged: (v) => enabled = v,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final size = tester.getSize(
        find.byKey(const Key('ergonomics-toggle-target')),
      );
      expect(size.height, greaterThanOrEqualTo(44.0));
    });
  });
}
