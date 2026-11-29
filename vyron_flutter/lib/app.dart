import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'application/lifecycle/vyron_lifecycle_observer.dart';
import 'application/state/vyron_access_notifier.dart';
import 'application/state/vyron_state_notifier.dart';
import 'core/i18n/translate.dart';
import 'core/notifications/vyron_local_notifications.dart';
import 'core/routing/vyron_router.dart';
import 'core/theme/vyron_colors.dart';
import 'core/theme/vyron_theme.dart';
import 'core/widgets/vyron_mark.dart';
import 'domain/models/vyron_enums.dart';

class VyronBootstrapApp extends ConsumerStatefulWidget {
  const VyronBootstrapApp({super.key});

  @override
  ConsumerState<VyronBootstrapApp> createState() => _VyronBootstrapAppState();
}

class _VyronBootstrapAppState extends ConsumerState<VyronBootstrapApp> {
  StreamSubscription<NotificationTapPayload>? _tapSub;
  VyronLocalNotificationsService? _listeningService;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _attachNotificationService();
    });
  }

  void _attachNotificationService() {
    final service = ref.read(vyronLocalNotificationsProvider);
    if (!identical(service, _listeningService)) {
      _tapSub?.cancel();
      _listeningService = service;
      _tapSub = service.onNotificationTap.listen(_handleNotificationTap);
    }
    unawaited(_consumeInitialTap(service));
  }

  Future<void> _consumeInitialTap(VyronLocalNotificationsService service) async {
    final initial = await service.consumeInitialTap();
    if (!mounted || initial == null) return;
    _handleNotificationTap(initial);
  }

  void _handleNotificationTap(NotificationTapPayload payload) {
    if (!mounted) return;
    if (payload.notificationId.isNotEmpty) {
      ref
          .read(vyronStateProvider.notifier)
          .markNotificationRead(payload.notificationId);
    }

    final access = ref.read(vyronAccessProvider);
    if (!access.isAuthorized || access.isHydrating) {
      ref.read(pendingNotificationTapProvider.notifier).state = payload;
      return;
    }

    ref.read(pendingNotificationTapProvider.notifier).state = null;
    final router = ref.read(vyronRouterProvider);
    navigateToVyronModuleWithRouter(
      ref,
      router,
      payload.targetModule,
      entityId: payload.targetId,
    );
  }

  @override
  void dispose() {
    _tapSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<VyronAccessControllerState>(vyronAccessProvider, (prev, next) {
      final wasReady =
          (prev?.isAuthorized ?? false) && !(prev?.isHydrating ?? true);
      final isReady = next.isAuthorized && !next.isHydrating;
      if (!wasReady && isReady) {
        final pending = ref.read(pendingNotificationTapProvider);
        if (pending != null) {
          ref.read(pendingNotificationTapProvider.notifier).state = null;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            final router = ref.read(vyronRouterProvider);
            navigateToVyronModuleWithRouter(
              ref,
              router,
              pending.targetModule,
              entityId: pending.targetId,
            );
          });
        }
      }
    });

    final vyronTheme = ref.watch(
      vyronStateProvider.select((s) => s.domain.settings.theme),
    );
    final lang = ref.watch(
      vyronStateProvider.select((s) => s.domain.settings.uiLanguage),
    );
    final isHydratingAccess = ref.watch(
      vyronAccessProvider.select((s) => s.isHydrating),
    );
    final router = ref.watch(vyronRouterProvider);
    final isDark = vyronTheme == VyronThemeMode.dark;
    final themeMode = isDark ? ThemeMode.dark : ThemeMode.light;

    return VyronLifecycleObserver(
      child: MaterialApp.router(
        title: 'Vyron',
        debugShowCheckedModeBanner: false,
        theme: VyronTheme.light(),
        darkTheme: VyronTheme.dark(),
        themeMode: themeMode,
        routerConfig: router,
        builder: (context, child) {
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: vyronSystemOverlayStyle(
              isDark: isHydratingAccess ? true : isDark,
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: isHydratingAccess
                  ? VyronStartupSplash(
                      key: const Key('vyron-startup-splash'),
                      language: lang,
                    )
                  : KeyedSubtree(
                      key: const ValueKey('vyron-active-router-tree'),
                      child: child ?? const SizedBox.shrink(),
                    ),
            ),
          );
        },
      ),
    );
  }
}

/// Composed initial Obsidian & Cobalt startup view shown strictly while
/// secure session state hydrates (zero artificial delay or fake progress).
class VyronStartupSplash extends StatelessWidget {
  const VyronStartupSplash({super.key, required this.language});

  final UiLanguage language;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: vyronSystemOverlayStyle(isDark: true),
      child: Theme(
        data: VyronTheme.dark(),
        child: Scaffold(
          backgroundColor: VyronColors.obsidianBlack,
        body: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0.0, -0.22),
                  radius: 1.05,
                  colors: [
                    Color(0xFF1A2233),
                    VyronColors.obsidianBlack,
                    Color(0xFF0A0C0F),
                  ],
                  stops: [0.0, 0.56, 1.0],
                ),
              ),
            ),
            Positioned(
              right: -90,
              bottom: -110,
              child: IgnorePointer(
                child: Container(
                  width: 300,
                  height: 300,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        VyronColors.electricCobalt.withValues(alpha: 0.22),
                        VyronColors.electricCobalt.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const VyronBrandCrest(
                        size: 72,
                        shape: VyronWearableShape.squircle,
                        variant: VyronMarkVariant.cobalt,
                        showGlow: true,
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'VYRON',
                        style: TextStyle(
                          fontFamily: VyronTypography.display,
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 7.2,
                          color: VyronColors.coolWhite,
                          height: 1.0,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        translate(language, 'startup.tagline'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: VyronTypography.sans,
                          fontSize: 13,
                          color: VyronColors.titanium.withValues(alpha: 0.85),
                        ),
                      ),
                      const SizedBox(height: 28),
                      Container(
                        width: 48,
                        height: 2.5,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(2),
                          gradient: LinearGradient(
                            colors: [
                              VyronColors.electricCobalt.withValues(alpha: 0.2),
                              VyronColors.electricCobalt,
                              VyronColors.electricCobalt.withValues(alpha: 0.2),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}
