import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/state/vyron_access_notifier.dart';
import '../../application/state/vyron_state_notifier.dart';
import '../../core/security/vyron_access_rules.dart';
import '../../domain/models/vyron_enums.dart';
import '../../presentation/access/access_screen.dart';
import '../../presentation/activity/activity_screen.dart';
import '../../presentation/analytics/analytics_screen.dart';
import '../../presentation/automations/automations_screen.dart';
import '../../presentation/brands/brands_screen.dart';
import '../../presentation/channels/channels_screen.dart';
import '../../presentation/content/content_screen.dart';
import '../../presentation/finance/finance_screen.dart';
import '../../presentation/more/more_screen.dart';
import '../../presentation/notifications/notifications_screen.dart';
import '../../presentation/overview/overview_screen.dart';
import '../../presentation/products/products_screen.dart';
import '../../presentation/settings/settings_screen.dart';
import '../../presentation/shell/adaptive_shell.dart';

abstract final class VyronRoutes {
  static const String access = '/access';
  static const String overview = '/overview';
  static const String brands = '/brands';
  static const String products = '/products';
  static const String content = '/content';
  static const String channels = '/channels';
  static const String analytics = '/analytics';
  static const String finance = '/finance';
  static const String automations = '/automations';
  static const String activity = '/activity';
  static const String notifications = '/notifications';
  static const String settings = '/settings';
  static const String more = '/more';
}

String vyronModulePath(NavModule module, {String? entityId}) {
  final base = switch (module) {
    NavModule.overview => VyronRoutes.overview,
    NavModule.brands => VyronRoutes.brands,
    NavModule.products => VyronRoutes.products,
    NavModule.content => VyronRoutes.content,
    NavModule.channels => VyronRoutes.channels,
    NavModule.analytics => VyronRoutes.analytics,
    NavModule.finance => VyronRoutes.finance,
    NavModule.automations => VyronRoutes.automations,
    NavModule.activity => VyronRoutes.activity,
    NavModule.notifications => VyronRoutes.notifications,
    NavModule.settings => VyronRoutes.settings,
  };
  if (entityId != null && entityId.isNotEmpty) {
    return '$base/${Uri.encodeComponent(entityId)}';
  }
  return base;
}

NavModule? vyronModuleFromPath(String path) {
  if (path == '/' || path.startsWith(VyronRoutes.overview)) {
    return NavModule.overview;
  }
  if (path.startsWith(VyronRoutes.products)) return NavModule.products;
  if (path.startsWith(VyronRoutes.content)) return NavModule.content;
  if (path.startsWith(VyronRoutes.finance)) return NavModule.finance;
  if (path.startsWith(VyronRoutes.brands)) return NavModule.brands;
  if (path.startsWith(VyronRoutes.channels)) return NavModule.channels;
  if (path.startsWith(VyronRoutes.analytics)) return NavModule.analytics;
  if (path.startsWith(VyronRoutes.automations)) return NavModule.automations;
  if (path.startsWith(VyronRoutes.activity)) return NavModule.activity;
  if (path.startsWith(VyronRoutes.notifications)) return NavModule.notifications;
  if (path.startsWith(VyronRoutes.settings)) return NavModule.settings;
  if (path.startsWith(VyronRoutes.more)) return null;
  return NavModule.overview;
}

NavModule vyronBranchRootModule(int branchIndex) {
  return switch (branchIndex) {
    0 => NavModule.overview,
    1 => NavModule.products,
    2 => NavModule.content,
    3 => NavModule.finance,
    _ => NavModule.overview,
  };
}

class _VyronRouterNotifier extends ChangeNotifier {
  _VyronRouterNotifier(this._ref) {
    _previousSession = _ref.read(vyronAccessProvider).session;
    _subscription = _ref.listen<VyronAccessControllerState>(
      vyronAccessProvider,
      (prev, next) {
        final prevSession = prev?.session ?? _previousSession;
        final nextSession = next.session;
        _previousSession = nextSession;

        if (!nextSession.authenticated) {
          lastAuthorizedLocation = VyronRoutes.overview;
        }

        if ((prevSession.isAuthorized != nextSession.isAuthorized) ||
            (prevSession.locked != nextSession.locked) ||
            (prevSession.authenticated != nextSession.authenticated)) {
          if (!prevSession.authenticated && nextSession.isAuthorized) {
            lastAuthorizedLocation = VyronRoutes.overview;
          }
          notifyListeners();
        }
      },
    );
  }

  final Ref _ref;
  late VyronAccessSession _previousSession;
  late final ProviderSubscription<VyronAccessControllerState> _subscription;

  String lastAuthorizedLocation = VyronRoutes.overview;

  @override
  void dispose() {
    _subscription.close();
    super.dispose();
  }
}

final vyronRouterProvider = Provider<GoRouter>((ref) {
  final notifier = _VyronRouterNotifier(ref);

  late final GoRouter router;
  router = GoRouter(
    initialLocation: VyronRoutes.overview,
    refreshListenable: notifier,
    redirect: (context, state) {
      final access = ref.read(vyronAccessProvider);
      final isAccessRoute = state.matchedLocation == VyronRoutes.access;

      if (!access.isAuthorized) {
        if (!isAccessRoute && access.session.locked) {
          final currentUri = state.uri.toString();
          if (currentUri.isNotEmpty && currentUri != VyronRoutes.access) {
            notifier.lastAuthorizedLocation = currentUri;
          }
        }
        return isAccessRoute ? null : VyronRoutes.access;
      }

      if (isAccessRoute) {
        return notifier.lastAuthorizedLocation;
      }

      notifier.lastAuthorizedLocation = state.uri.toString();
      return null;
    },
    routes: [
      GoRoute(
        path: VyronRoutes.access,
        pageBuilder: (context, state) => NoTransitionPage<void>(
          key: state.pageKey,
          child: AccessScreen(
            onUnlocked: ({required bool wasLocked}) {
              if (!wasLocked) {
                notifier.lastAuthorizedLocation = VyronRoutes.overview;
                ref
                    .read(vyronStateProvider.notifier)
                    .navigate(NavModule.overview);
              }
            },
          ),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          final currentPath = state.uri.path;
          final isMoreRoot = currentPath == VyronRoutes.more;
          final routeModule = vyronModuleFromPath(currentPath);

          void goModule(NavModule module, {bool push = false}) {
            ref
                .read(vyronStateProvider.notifier)
                .navigate(
                  module,
                  brandId: null,
                  setBrandId: module == NavModule.brands,
                  productId: null,
                  setProductId: module == NavModule.products,
                  contentId: null,
                  setContentId: module == NavModule.content,
                  automationId: null,
                  setAutomationId: module == NavModule.automations,
                  contentSubView: module == NavModule.content
                      ? ContentSubView.studio
                      : null,
                );
            final target = vyronModulePath(module);
            notifier.lastAuthorizedLocation = target;
            if (push) {
              router.push(target);
            } else {
              router.go(target);
            }
          }

          return AdaptiveShell(
            currentBranchIndex: navigationShell.currentIndex,
            isMoreRoot: isMoreRoot,
            routeModule: routeModule,
            canPopRoute: router.canPop(),
            onNavigateModule: (module) => goModule(module),
            onSelectMobileBranch: (branchIndex) {
              if (branchIndex == 4) {
                notifier.lastAuthorizedLocation = VyronRoutes.more;
                navigationShell.goBranch(4, initialLocation: true);
                return;
              }
              final alreadyOnBranch =
                  navigationShell.currentIndex == branchIndex;
              final rootModule = vyronBranchRootModule(branchIndex);
              if (alreadyOnBranch) {
                ref
                    .read(vyronStateProvider.notifier)
                    .navigate(
                      rootModule,
                      productId: null,
                      setProductId: rootModule == NavModule.products,
                      contentId: null,
                      setContentId: rootModule == NavModule.content,
                      contentSubView: rootModule == NavModule.content
                          ? ContentSubView.studio
                          : null,
                    );
              } else {
                ref.read(vyronStateProvider.notifier).navigate(rootModule);
              }
              navigationShell.goBranch(
                branchIndex,
                initialLocation: alreadyOnBranch,
              );
            },
            onBackToMore: () {
              if (router.canPop()) {
                router.pop();
              } else {
                notifier.lastAuthorizedLocation = VyronRoutes.more;
                navigationShell.goBranch(4, initialLocation: true);
              }
            },
            child: navigationShell,
          );
        },
        branches: [
          // Branch 0: Overview (Primary)
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/', redirect: (_, __) => VyronRoutes.overview),
              GoRoute(
                path: VyronRoutes.overview,
                pageBuilder: (context, state) => NoTransitionPage<void>(
                  key: state.pageKey,
                  child: const _VyronModuleScrollView(
                    storageKey: 'overview',
                    child: OverviewScreen(),
                  ),
                ),
              ),
            ],
          ),
          // Branch 1: Products (Primary)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: VyronRoutes.products,
                pageBuilder: (context, state) => NoTransitionPage<void>(
                  key: state.pageKey,
                  child: const _VyronModuleScrollView(child: ProductsScreen()),
                ),
                routes: [
                  GoRoute(
                    path: ':productId',
                    pageBuilder: (context, state) => NoTransitionPage<void>(
                      key: state.pageKey,
                      child: _VyronModuleScrollView(
                        child: ProductsScreen(
                          productId: state.pathParameters['productId'],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          // Branch 2: Content (Primary)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: VyronRoutes.content,
                pageBuilder: (context, state) => NoTransitionPage<void>(
                  key: state.pageKey,
                  child: const _VyronModuleScrollView(child: ContentScreen()),
                ),
                routes: [
                  GoRoute(
                    path: ':contentId',
                    pageBuilder: (context, state) => NoTransitionPage<void>(
                      key: state.pageKey,
                      child: _VyronModuleScrollView(
                        child: ContentScreen(
                          contentId: state.pathParameters['contentId'],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          // Branch 3: Finance (Primary)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: VyronRoutes.finance,
                pageBuilder: (context, state) => NoTransitionPage<void>(
                  key: state.pageKey,
                  child: const _VyronModuleScrollView(child: FinanceScreen()),
                ),
              ),
            ],
          ),
          // Branch 4: More & Secondary Modules
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: VyronRoutes.more,
                pageBuilder: (context, state) => NoTransitionPage<void>(
                  key: state.pageKey,
                  child: _VyronModuleScrollView(
                    child: MoreScreen(
                      onOpenModule: (module) {
                        ref
                            .read(vyronStateProvider.notifier)
                            .navigate(
                              module,
                              brandId: null,
                              setBrandId: module == NavModule.brands,
                              automationId: null,
                              setAutomationId: module == NavModule.automations,
                            );
                        final target = vyronModulePath(module);
                        notifier.lastAuthorizedLocation = target;
                        router.push(target);
                      },
                    ),
                  ),
                ),
              ),
              GoRoute(
                path: VyronRoutes.brands,
                pageBuilder: (context, state) => NoTransitionPage<void>(
                  key: state.pageKey,
                  child: const _VyronModuleScrollView(child: BrandsScreen()),
                ),
                routes: [
                  GoRoute(
                    path: ':brandId',
                    pageBuilder: (context, state) => NoTransitionPage<void>(
                      key: state.pageKey,
                      child: _VyronModuleScrollView(
                        child: BrandsScreen(
                          brandId: state.pathParameters['brandId'],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: VyronRoutes.channels,
                pageBuilder: (context, state) => NoTransitionPage<void>(
                  key: state.pageKey,
                  child: const _VyronModuleScrollView(child: ChannelsScreen()),
                ),
              ),
              GoRoute(
                path: VyronRoutes.analytics,
                pageBuilder: (context, state) => NoTransitionPage<void>(
                  key: state.pageKey,
                  child: const _VyronModuleScrollView(child: AnalyticsScreen()),
                ),
              ),
              GoRoute(
                path: VyronRoutes.automations,
                pageBuilder: (context, state) => NoTransitionPage<void>(
                  key: state.pageKey,
                  child: const _VyronModuleScrollView(
                    child: AutomationsScreen(),
                  ),
                ),
                routes: [
                  GoRoute(
                    path: ':automationId',
                    pageBuilder: (context, state) => NoTransitionPage<void>(
                      key: state.pageKey,
                      child: _VyronModuleScrollView(
                        child: AutomationsScreen(
                          automationId: state.pathParameters['automationId'],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: VyronRoutes.activity,
                pageBuilder: (context, state) => NoTransitionPage<void>(
                  key: state.pageKey,
                  child: const _VyronModuleScrollView(child: ActivityScreen()),
                ),
              ),
              GoRoute(
                path: VyronRoutes.notifications,
                pageBuilder: (context, state) => NoTransitionPage<void>(
                  key: state.pageKey,
                  child: const _VyronModuleScrollView(
                    child: NotificationsScreen(),
                  ),
                ),
              ),
              GoRoute(
                path: VyronRoutes.settings,
                pageBuilder: (context, state) => NoTransitionPage<void>(
                  key: state.pageKey,
                  child: const _VyronModuleScrollView(child: SettingsScreen()),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );

  ref.onDispose(() {
    notifier.dispose();
    router.dispose();
  });

  return router;
});

void navigateToVyronModuleWithRouter(
  WidgetRef ref,
  GoRouter router,
  NavModule module, {
  String? brandId,
  bool setBrandId = false,
  String? productId,
  bool setProductId = false,
  String? contentId,
  bool setContentId = false,
  String? automationId,
  bool setAutomationId = false,
  ContentSubView? contentSubView,
  String? entityId,
}) {
  final resolvedBrandId =
      brandId ?? (module == NavModule.brands ? entityId : null);
  final resolvedProductId =
      productId ?? (module == NavModule.products ? entityId : null);
  final resolvedContentId =
      contentId ?? (module == NavModule.content ? entityId : null);
  final resolvedAutomationId =
      automationId ?? (module == NavModule.automations ? entityId : null);

  ref
      .read(vyronStateProvider.notifier)
      .navigate(
        module,
        brandId: resolvedBrandId,
        setBrandId: setBrandId || module == NavModule.brands,
        productId: resolvedProductId,
        setProductId: setProductId || module == NavModule.products,
        contentId: resolvedContentId,
        setContentId: setContentId || module == NavModule.content,
        automationId: resolvedAutomationId,
        setAutomationId: setAutomationId || module == NavModule.automations,
        contentSubView:
            contentSubView ??
            (module == NavModule.content ? ContentSubView.studio : null),
      );

  final resolvedEntity = switch (module) {
    NavModule.brands => resolvedBrandId,
    NavModule.products => resolvedProductId,
    NavModule.content => resolvedContentId,
    NavModule.automations => resolvedAutomationId,
    _ => null,
  };
  router.go(vyronModulePath(module, entityId: resolvedEntity));
}

void navigateToVyronModule(
  WidgetRef ref,
  NavModule module, {
  String? brandId,
  bool setBrandId = false,
  String? productId,
  bool setProductId = false,
  String? contentId,
  bool setContentId = false,
  String? automationId,
  bool setAutomationId = false,
  ContentSubView? contentSubView,
}) {
  final router = GoRouter.maybeOf(ref.context);
  if (router != null) {
    navigateToVyronModuleWithRouter(
      ref,
      router,
      module,
      brandId: brandId,
      setBrandId: setBrandId,
      productId: productId,
      setProductId: setProductId,
      contentId: contentId,
      setContentId: setContentId,
      automationId: automationId,
      setAutomationId: setAutomationId,
      contentSubView: contentSubView,
    );
    return;
  }
  ref
      .read(vyronStateProvider.notifier)
      .navigate(
        module,
        brandId: brandId,
        setBrandId: setBrandId,
        productId: productId,
        setProductId: setProductId,
        contentId: contentId,
        setContentId: setContentId,
        automationId: automationId,
        setAutomationId: setAutomationId,
        contentSubView: contentSubView,
      );
}

class _VyronModuleScrollView extends StatelessWidget {
  const _VyronModuleScrollView({required this.child, this.storageKey});

  final Widget child;
  final String? storageKey;

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 960;
    return SingleChildScrollView(
      key: storageKey != null ? PageStorageKey<String>('vyron-scroll-$storageKey') : null,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        isWide ? 24 : 16,
        isWide ? 22 : 16,
        isWide ? 24 : 16,
        isWide ? 24 : 28,
      ),
      child: child,
    );
  }
}
