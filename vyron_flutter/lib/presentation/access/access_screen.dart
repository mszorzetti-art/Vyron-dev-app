import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/state/vyron_access_notifier.dart';
import '../../application/state/vyron_state_notifier.dart';
import '../../core/i18n/translate.dart';
import '../../core/security/vyron_access_rules.dart';
import '../../core/theme/vyron_colors.dart';
import '../../core/theme/vyron_theme.dart';
import '../../core/widgets/vyron_mark.dart';
import '../../domain/models/vyron_enums.dart';

/// Official Vyron Access authentication & unlock experience (Obsidian & Cobalt).
class AccessScreen extends ConsumerStatefulWidget {
  const AccessScreen({super.key, this.onUnlocked});

  final void Function({required bool wasLocked})? onUnlocked;

  @override
  ConsumerState<AccessScreen> createState() => _AccessScreenState();
}

class _AccessScreenState extends ConsumerState<AccessScreen> {
  final TextEditingController _passwordController = TextEditingController();
  bool _showPassword = false;
  String _errorMessage = '';

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  String _mapAccessError(UiLanguage lang, AccessErrorCode? code) {
    if (code == null) return translate(lang, 'access.error.generic');
    final key = switch (code) {
      AccessErrorCode.emptyPassword => 'access.error.emptyPassword',
      AccessErrorCode.wrongPassword => 'access.error.wrongPassword',
      AccessErrorCode.currentWrong => 'access.error.currentWrong',
      AccessErrorCode.newTooShort => 'access.error.newTooShort',
    };
    return translate(lang, key);
  }

  Future<void> _submit() async {
    final accessState = ref.read(vyronAccessProvider);
    if (accessState.isVerifying) return;
    final lang = ref.read(vyronStateProvider).domain.settings.uiLanguage;
    final res = await ref
        .read(vyronAccessProvider.notifier)
        .login(_passwordController.text);

    if (!mounted) return;
    if (!res.ok) {
      setState(() {
        _errorMessage = _mapAccessError(lang, res.errorCode);
      });
      return;
    }

    _passwordController.clear();
    setState(() {
      _errorMessage = '';
    });
    widget.onUnlocked?.call(wasLocked: res.wasLocked);
  }

  @override
  Widget build(BuildContext context) {
    final accessState = ref.watch(vyronAccessProvider);
    final lang = ref.watch(
      vyronStateProvider.select((s) => s.domain.settings.uiLanguage),
    );
    final session = accessState.session;

    final String? lockNotice;
    if (session.locked && session.lockReason == LockReason.inactivity) {
      lockNotice = translate(lang, 'access.lockReason.inactivity');
    } else if (session.locked && session.lockReason == LockReason.manual) {
      lockNotice = translate(lang, 'access.lockReason.manual');
    } else if (session.lockReason == LockReason.expired) {
      lockNotice = translate(lang, 'access.lockReason.expired');
    } else {
      lockNotice = null;
    }

    final footerLockLabel = session.idleTimeoutMinutes > 0
        ? translate(lang, 'access.autoLockLabel', {
            'minutes': session.idleTimeoutMinutes,
          })
        : translate(lang, 'access.manualLockLabel');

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
                  center: Alignment(0.0, -0.55),
                  radius: 1.15,
                  colors: [
                    Color(0xFF1A2233),
                    VyronColors.obsidianBlack,
                    Color(0xFF0A0C0F),
                  ],
                  stops: [0.0, 0.55, 1.0],
                ),
              ),
            ),
            Positioned(
              right: -120,
              top: -80,
              child: IgnorePointer(
                child: Container(
                  width: 320,
                  height: 320,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        VyronColors.electricCobalt.withValues(alpha: 0.16),
                        VyronColors.electricCobalt.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 24,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Composed top brand identity using untouched official PNG
                        Column(
                          children: [
                            const VyronBrandCrest(
                              size: 56,
                              shape: VyronWearableShape.squircle,
                              variant: VyronMarkVariant.cobalt,
                              showGlow: true,
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'VYRON',
                              style: TextStyle(
                                fontFamily: VyronTypography.display,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 5.2,
                                color: VyronColors.coolWhite,
                                height: 1.0,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              translate(lang, 'access.welcome'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontFamily: VyronTypography.display,
                                fontSize: 26,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.5,
                                color: VyronColors.coolWhite,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              translate(lang, 'access.subtitle'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: VyronTypography.sans,
                                fontSize: 14,
                                color: VyronColors.titanium.withValues(
                                  alpha: 0.88,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 26),

                        // Refined Obsidian-Graphite surface container
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                VyronColors.darkSurface,
                                VyronColors.darkSurface.withValues(alpha: 0.92),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: VyronColors.titanium.withValues(
                                alpha: 0.14,
                              ),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.35),
                                blurRadius: 28,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (lockNotice != null) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: VyronColors.electricCobalt
                                        .withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: VyronColors.electricCobalt
                                          .withValues(alpha: 0.28),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.lock_outline_rounded,
                                        size: 16,
                                        color: VyronColors.cobaltTextDark,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          lockNotice,
                                          style: const TextStyle(
                                            fontFamily: VyronTypography.sans,
                                            fontSize: 12.5,
                                            color: VyronColors.coolWhite,
                                            height: 1.35,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 18),
                              ],
                              Text(
                                translate(lang, 'access.passwordLabel'),
                                style: const TextStyle(
                                  fontFamily: VyronTypography.sans,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: VyronColors.titanium,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                key: const Key('vyron-access-password'),
                                controller: _passwordController,
                                obscureText: !_showPassword,
                                autofillHints: const [AutofillHints.password],
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _submit(),
                                onChanged: (_) {
                                  if (_errorMessage.isNotEmpty) {
                                    setState(() {
                                      _errorMessage = '';
                                    });
                                  }
                                },
                                style: const TextStyle(
                                  fontFamily: VyronTypography.sans,
                                  fontSize: 15,
                                  color: VyronColors.coolWhite,
                                ),
                                decoration: InputDecoration(
                                  hintText: translate(
                                    lang,
                                    'access.passwordPlaceholder',
                                  ),
                                  hintStyle: const TextStyle(
                                    color: Color(0xFF687280),
                                  ),
                                  filled: true,
                                  fillColor: VyronColors.obsidianBlack,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 14,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide(
                                      color: VyronColors.titanium.withValues(
                                        alpha: 0.16,
                                      ),
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide(
                                      color: VyronColors.titanium.withValues(
                                        alpha: 0.16,
                                      ),
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: const BorderSide(
                                      color: VyronColors.electricCobalt,
                                      width: 1.5,
                                    ),
                                  ),
                                  suffixIcon: IconButton(
                                    tooltip: _showPassword
                                        ? translate(lang, 'access.hidePassword')
                                        : translate(
                                            lang,
                                            'access.showPassword',
                                          ),
                                    onPressed: () {
                                      setState(() {
                                        _showPassword = !_showPassword;
                                      });
                                    },
                                    icon: Icon(
                                      _showPassword
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                      size: 19,
                                      color: VyronColors.titanium,
                                    ),
                                  ),
                                ),
                              ),
                              if (_errorMessage.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.error_outline_rounded,
                                      size: 15,
                                      color: VyronColors.crimsonDarkText,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        _errorMessage,
                                        key: const Key('vyron-access-error'),
                                        style: const TextStyle(
                                          fontFamily: VyronTypography.sans,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500,
                                          color: VyronColors.crimsonDarkText,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: 18),
                              SizedBox(
                                width: double.infinity,
                                height: 50,
                                child: ElevatedButton(
                                  key: const Key('vyron-access-submit'),
                                  onPressed: accessState.isVerifying
                                      ? null
                                      : _submit,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: VyronColors.electricCobalt,
                                    disabledBackgroundColor: VyronColors
                                        .electricCobalt
                                        .withValues(alpha: 0.6),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: accessState.isVerifying
                                      ? Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const SizedBox(
                                              width: 12,
                                              height: 12,
                                              child: DecoratedBox(
                                                decoration: BoxDecoration(
                                                  color: Colors.white,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Flexible(
                                              child: Text(
                                                translate(
                                                  lang,
                                                  'access.verifying',
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontFamily:
                                                      VyronTypography.sans,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        )
                                      : Text(
                                          translate(lang, 'access.submit'),
                                          style: const TextStyle(
                                            fontFamily: VyronTypography.sans,
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                ),
                              ),
                              const SizedBox(height: 18),
                              Divider(
                                color: VyronColors.titanium.withValues(
                                  alpha: 0.12,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      translate(lang, 'access.privateFooter'),
                                      style: const TextStyle(
                                        fontFamily: VyronTypography.sans,
                                        fontSize: 12,
                                        color: VyronColors.titanium,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      footerLockLabel,
                                      textAlign: TextAlign.end,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: VyronTypography.mono,
                                        fontSize: 11,
                                        color: VyronColors.titanium.withValues(
                                          alpha: 0.78,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text.rich(
                            TextSpan(
                              text: translate(lang, 'access.demoDisclaimer'),
                              style: const TextStyle(
                                fontFamily: VyronTypography.sans,
                                fontSize: 11.5,
                                height: 1.45,
                                color: Color(0xFF7F8896),
                              ),
                              children: session.usingDefaultCredential
                                  ? [
                                      const TextSpan(text: ' '),
                                      TextSpan(
                                        text: translate(
                                          lang,
                                          'access.demoHint',
                                        ),
                                      ),
                                      const TextSpan(text: ' '),
                                      const TextSpan(
                                        text: 'vyron2026',
                                        style: TextStyle(
                                          fontFamily: VyronTypography.mono,
                                          color: VyronColors.titanium,
                                        ),
                                      ),
                                    ]
                                  : const [],
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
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
