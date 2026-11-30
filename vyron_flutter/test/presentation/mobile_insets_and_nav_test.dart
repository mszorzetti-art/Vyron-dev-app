import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vyron/app.dart';
import 'package:vyron/application/state/vyron_access_notifier.dart';
import 'package:vyron/application/state/vyron_state_notifier.dart';
import 'package:vyron/core/security/secure_access_storage.dart';
import 'package:vyron/core/security/vyron_access_rules.dart';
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
  group('Priority 0/1/4 — Android Insets, Stateful Tabs, MoreScreen & Agenda', () {
    testWidgets(
      'NavigationBar e modal/sheet respeitam 3-button nav insets (bottom=48), gesture nav (bottom=24) e teclado (viewInsets=280)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetViewPadding();
          tester.view.resetPadding();
          tester.view.resetViewInsets();
        });

        await tester.pumpWidget(_buildAuthorizedApp());
        await tester.pumpAndSettle();

        // Bottom NavigationBar interactive destinations sit strictly above bottom system nav bar (y <= 844 - 48 = 796)
        final navRect = tester.getRect(find.byType(NavigationBar));
        expect(navRect.bottom, lessThanOrEqualTo(844.0 - 48.0));

        final overviewTabRect = tester.getRect(
          find.byKey(const Key('vyron-bottom-nav-overview')),
        );
        expect(overviewTabRect.bottom, lessThanOrEqualTo(844.0 - 48.0));

        // Open mobile scope bottom sheet and verify it clears system bottom padding without overflow
        await tester.tap(find.byKey(const Key('vyron-mobile-scope-btn')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('O que você quer ver'), findsOneWidget);

        // Simulate soft keyboard opening while sheet is open
        tester.view.viewInsets = const FakeViewPadding(bottom: 280);
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 0);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('90d'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Gesture navigation bar (bottom=24) also lifts NavigationBar cleanly
        tester.view.viewInsets = FakeViewPadding.zero;
        tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
        await tester.pumpAndSettle();
        final gestureNavRect = tester.getRect(find.byType(NavigationBar));
        expect(gestureNavRect.bottom, lessThanOrEqualTo(844.0 - 24.0));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'StatefulShellRoute preserva scroll de Overview ao alternar entre abas',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(_buildAuthorizedApp());
        await tester.pumpAndSettle();

        final overviewScrollable = find.byType(Scrollable).first;
        await tester.drag(overviewScrollable, const Offset(0, -350));
        await tester.pumpAndSettle();

        final scrollStateBefore = tester.state<ScrollableState>(
          overviewScrollable,
        );
        final offsetBefore = scrollStateBefore.position.pixels;
        expect(offsetBefore, greaterThan(100.0));

        // Switch to Products tab and back to Overview
        await tester.tap(find.byKey(const Key('vyron-bottom-nav-products')));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(VyronPageHeader),
            matching: find.text('Produtos'),
          ),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('vyron-bottom-nav-overview')));
        await tester.pumpAndSettle();

        // Scroll offset in Overview branch is preserved across tab switches
        final scrollStateAfter = tester.state<ScrollableState>(
          find.byType(Scrollable).first,
        );
        expect(scrollStateAfter.position.pixels, closeTo(offsetBefore, 1.0));
      },
    );

    testWidgets(
      'Calendário Editorial em mobile usa faixa de dias e agenda diária com alternância de grade',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(_buildAuthorizedApp());
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('vyron-bottom-nav-content')));
        await tester.pumpAndSettle();

        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('content-subview-switch')),
            matching: find.text('Calendário'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('content-calendar-panel')), findsOneWidget);
        expect(find.byKey(const Key('content-cal-day-strip')), findsOneWidget);

        // Toggle to full grid view and back to daily agenda
        await tester.ensureVisible(
          find.byKey(const Key('content-cal-toggle-view')),
        );
        await tester.tap(find.byKey(const Key('content-cal-toggle-view')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('content-cal-day-strip')), findsNothing);

        await tester.ensureVisible(
          find.byKey(const Key('content-cal-toggle-view')),
        );
        await tester.tap(find.byKey(const Key('content-cal-toggle-view')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('content-cal-day-strip')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Matriz multi-viewport (360x780, 390x844, 844x390, 1280x800) em Dark e Light sem exceções',
      (tester) async {
        const viewports = <Size>[
          Size(360, 780),
          Size(390, 844),
          Size(844, 390),
          Size(1280, 800),
        ];

        addTearDown(tester.view.resetPhysicalSize);

        for (final themeMode in VyronThemeMode.values) {
          for (final vp in viewports) {
            tester.view.physicalSize = vp;
            tester.view.devicePixelRatio = 1.0;
            await tester.pumpWidget(_buildAuthorizedApp(themeMode: themeMode));
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Viewport $vp failed in ${themeMode.wire}',
            );
          }
        }
      },
    );
  });
}
