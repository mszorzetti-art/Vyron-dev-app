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
import 'package:vyron/core/widgets/vyron_mark.dart';
import 'package:vyron/core/widgets/vyron_ui.dart';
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
    settings: seeded.settings.copyWith(
      theme: themeMode,
      uiLanguage: language,
    ),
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

    const primaryMobileModules = <NavModule>{
      NavModule.overview,
      NavModule.products,
      NavModule.content,
      NavModule.finance,
    };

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
      'navegação móvel unificada (bottom bar + Mais sem Drawer) percorre 11 telas sem overflow e chrome <= 15%',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          _buildAuthorizedApp(themeMode: VyronThemeMode.dark),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Unified mobile navigation: NO Drawer or hamburger duplication
        expect(find.byType(Drawer), findsNothing);
        expect(find.byKey(const Key('vyron-open-drawer-btn')), findsNothing);

        // Mobile chrome budget: top header + bottom NavigationBar <= 15% of 844px (126.6px)
        final topHeaderSize = tester.getSize(
          find.byKey(const Key('vyron-top-header')),
        );
        final bottomNavSize = tester.getSize(find.byType(NavigationBar));
        expect(topHeaderSize.height, lessThanOrEqualTo(56.0));
        expect(
          topHeaderSize.height + bottomNavSize.height,
          lessThanOrEqualTo(844 * 0.15),
        );

        final mobileFailures = <String>[];
        for (final module in allModules) {
          if (primaryMobileModules.contains(module)) {
            final bottomTarget = find.byKey(
              Key('vyron-bottom-nav-${module.wire}'),
            );
            await tester.tap(bottomTarget);
            await tester.pumpAndSettle();
          } else {
            await tester.tap(find.byKey(const Key('vyron-bottom-nav-more')));
            await tester.pumpAndSettle();
            // Opaque More screen must NOT duplicate primary bottom destinations
            expect(find.byKey(const Key('vyron-more-screen')), findsOneWidget);
            expect(find.byKey(const Key('vyron-nav-overview')), findsNothing);
            expect(find.byKey(const Key('vyron-nav-products')), findsNothing);
            expect(find.byKey(const Key('vyron-nav-content')), findsNothing);
            expect(find.byKey(const Key('vyron-nav-finance')), findsNothing);

            final navItem = find.byKey(Key('vyron-nav-${module.wire}'));
            await tester.ensureVisible(navItem);
            await tester.tap(navItem);
            await tester.pumpAndSettle();
          }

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
      'Overview omite banner dummy quando saudável e revela seções sob progressive disclosure',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(_buildAuthorizedApp());
        await tester.pumpAndSettle();

        // Permanent dummy healthy banner removed
        expect(find.text('Operação estável e sob controle'), findsNothing);
        expect(
          find.byKey(const Key('overview-intelligence-hero')),
          findsOneWidget,
        );

        // Launcher icon asset must never be rendered as an in-app UI icon
        final assetImages = tester.widgetList<Image>(find.byType(Image));
        for (final img in assetImages) {
          if (img.image is AssetImage) {
            final assetName = (img.image as AssetImage).assetName;
            expect(assetName, isNot(VyronMark.appIconAssetPath));
            expect(assetName, isNot(VyronMark.wearableRoundAssetPath));
          }
        }

        final disclosureTitle = find.text('Segurança e funcionamento');
        await tester.ensureVisible(disclosureTitle);
        expect(disclosureTitle, findsOneWidget);
        expect(find.text('O que já funciona'), findsNothing);

        await tester.tap(disclosureTitle);
        await tester.pumpAndSettle();
        expect(find.text('O que já funciona'), findsOneWidget);

        await tester.tap(disclosureTitle);
        await tester.pumpAndSettle();
        expect(find.text('O que já funciona'), findsNothing);
      },
    );

    testWidgets(
      'VyronStartupSplash renderiza marca oficial preservando proporção',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          const MaterialApp(
            home: VyronStartupSplash(language: UiLanguage.ptBR),
          ),
        );
        await tester.pump();

        expect(find.byType(VyronBrandCrest), findsOneWidget);
        expect(find.byType(VyronMark), findsOneWidget);
        expect(find.text('VYRON'), findsOneWidget);
        expect(tester.takeException(), isNull);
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

    testWidgets(
      'Início responde em linguagem natural o estado do negócio, o que o Vyron está fazendo e ações principais em 390x844',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(_buildAuthorizedApp());
        await tester.pumpAndSettle();

        expect(find.text('Caixa atual'), findsOneWidget);
        expect(find.text('Precisa de você'), findsOneWidget);
        expect(find.byKey(const Key('overview-intelligence-hero')), findsOneWidget);
        expect(find.byKey(const Key('overview-working-panel')), findsOneWidget);
        expect(find.byKey(const Key('overview-actions-panel')), findsOneWidget);
        expect(find.text('O que o Vyron está fazendo'), findsOneWidget);
        expect(find.text('Acesso rápido'), findsOneWidget);
        // STOP ALL does not compete with daily actions until safeguards are expanded
        expect(find.text('Segurar para STOP ALL'), findsNothing);

        final safeguards = find.byKey(
          const Key('overview-safeguards-disclosure'),
        );
        await tester.ensureVisible(safeguards);
        await tester.tap(safeguards);
        await tester.pumpAndSettle();
        expect(find.text('Segurar para STOP ALL'), findsOneWidget);

        // No legacy corporate/technical jargon on Home
        expect(find.textContaining('manifesto SHA-256'), findsNothing);
        expect(find.textContaining('Prontidão e travas'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Alternância para inglês mantém navegação, Controle do Vyron, Mais e Início consistentes',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          _buildAuthorizedApp(language: UiLanguage.enUS),
        );
        await tester.pumpAndSettle();

        expect(find.text('Home'), findsOneWidget);
        expect(find.text('Products'), findsOneWidget);
        expect(find.text('Content'), findsOneWidget);
        expect(find.text('Finance'), findsOneWidget);
        expect(find.text('More'), findsOneWidget);
        expect(find.text('Current cash'), findsOneWidget);
        expect(find.text('What Vyron is doing'), findsOneWidget);
        expect(find.text('Quick access'), findsOneWidget);
        expect(find.text('Hold for STOP ALL'), findsNothing);

        final safeguards = find.byKey(
          const Key('overview-safeguards-disclosure'),
        );
        await tester.ensureVisible(safeguards);
        await tester.tap(safeguards);
        await tester.pumpAndSettle();
        expect(find.text('Hold for STOP ALL'), findsOneWidget);

        await tester.tap(find.byKey(const Key('vyron-bottom-nav-more')));
        await tester.pumpAndSettle();

        expect(find.text('More options'), findsOneWidget);
        expect(find.text('Business & reach'), findsOneWidget);
        expect(find.text('Automations & history'), findsOneWidget);
        expect(find.text('System & account'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
