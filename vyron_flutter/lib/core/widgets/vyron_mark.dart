import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/vyron_colors.dart';

enum VyronMarkVariant {
  /// Untouched official transparent brand mark PNG.
  cobalt,

  /// Cool White monochrome (#F1F2F3) for high-contrast dark surfaces.
  white,

  /// Titanium monochrome (#AEB7C2).
  titanium,

  /// Obsidian Black (#101216) for light monochrome surfaces.
  obsidian,
}

enum VyronWearableShape {
  /// Architectural squircle crest matching the official Vyron app icon.
  squircle,

  /// Circular wearable dial with concentric metallic & cobalt bezel.
  circular,
}

/// Official Vyron symbol rendered directly from the original transparent PNG asset.
/// Preserves exact proportions (900 x 437) and never redraws the mark in Canvas/paths.
class VyronMark extends StatelessWidget {
  const VyronMark({
    super.key,
    this.size = 28,
    this.variant = VyronMarkVariant.cobalt,
  });

  final double size;
  final VyronMarkVariant variant;

  /// Exact cropped proportion (437 / 900) of the official transparent PNG.
  static const double aspectRatio = 437.0 / 900.0;

  static const String assetPath = 'assets/branding/vyron_logo_trimmed.png';
  static const String fullAssetPath = 'assets/branding/vyron_logo.png';
  static const String appIconAssetPath = 'assets/branding/vyron_app_icon.png';
  static const String wearableRoundAssetPath =
      'assets/branding/vyron_wearable_round.png';

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      assetPath,
      width: size,
      height: size * aspectRatio,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      isAntiAlias: true,
      semanticLabel: 'Vyron',
    );

    final Widget rendered = switch (variant) {
      VyronMarkVariant.cobalt => image,
      VyronMarkVariant.white => ColorFiltered(
        colorFilter: const ColorFilter.mode(
          VyronColors.coolWhite,
          BlendMode.srcIn,
        ),
        child: image,
      ),
      VyronMarkVariant.titanium => ColorFiltered(
        colorFilter: const ColorFilter.mode(
          VyronColors.titanium,
          BlendMode.srcIn,
        ),
        child: image,
      ),
      VyronMarkVariant.obsidian => ColorFiltered(
        colorFilter: const ColorFilter.mode(
          VyronColors.obsidianBlack,
          BlendMode.srcIn,
        ),
        child: image,
      ),
    };

    return SizedBox(width: size, height: size * aspectRatio, child: rendered);
  }
}

/// Architectural Obsidian/Graphite & Electric Cobalt wearable crest
/// framing the untouched official Vyron PNG mark.
class VyronBrandCrest extends StatelessWidget {
  const VyronBrandCrest({
    super.key,
    this.size = 40,
    this.logoWidth,
    this.shape = VyronWearableShape.squircle,
    this.variant = VyronMarkVariant.cobalt,
    this.showGlow = true,
  });

  final double size;
  final double? logoWidth;
  final VyronWearableShape shape;
  final VyronMarkVariant variant;
  final bool showGlow;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final resolvedLogoWidth =
        logoWidth ??
        (shape == VyronWearableShape.circular ? size * 0.62 : size * 0.72);
    final cornerRadius = shape == VyronWearableShape.circular
        ? size / 2
        : size * 0.22;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(cornerRadius),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF05070C)
                .withValues(alpha: isDark ? 0.55 : 0.22),
            blurRadius: math.max(6.0, size * 0.22),
            offset: Offset(0, math.max(2.0, size * 0.08)),
          ),
          if (showGlow)
            BoxShadow(
              color: VyronColors.electricCobalt.withValues(
                alpha: isDark ? 0.16 : 0.10,
              ),
              blurRadius: math.max(8.0, size * 0.28),
              spreadRadius: -math.max(1.0, size * 0.04),
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(cornerRadius),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _CrestBackdropPainter(
                  shape: shape,
                  cornerRadius: cornerRadius,
                ),
              ),
            ),
            VyronMark(size: resolvedLogoWidth, variant: variant),
          ],
        ),
      ),
    );
  }
}

class _CrestBackdropPainter extends CustomPainter {
  const _CrestBackdropPainter({
    required this.shape,
    required this.cornerRadius,
  });

  final VyronWearableShape shape;
  final double cornerRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final w = size.width;
    final h = size.height;

    // 1. Deep Obsidian -> Graphite radial surface
    final basePaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.25, -0.35),
        radius: 1.15,
        colors: [
          Color(0xFF1F2533),
          VyronColors.obsidianBlack,
          Color(0xFF090B0F),
        ],
        stops: [0.0, 0.58, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, basePaint);

    // 2. Architectural diagonal metallic facets (matches icon reference aesthetic)
    final upperFacet = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.64, 0)
      ..lineTo(0, h * 0.64)
      ..close();
    canvas.drawPath(
      upperFacet,
      Paint()..color = const Color(0xFF1C222E).withValues(alpha: 0.72),
    );

    final innerFacet = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.47, 0)
      ..lineTo(0, h * 0.47)
      ..close();
    canvas.drawPath(
      innerFacet,
      Paint()..color = VyronColors.graphite.withValues(alpha: 0.56),
    );

    final hairlinePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.75, w * 0.014)
      ..color = VyronColors.titanium.withValues(alpha: 0.16);
    canvas.drawLine(Offset(0, h * 0.47), Offset(w * 0.47, 0), hairlinePaint);
    canvas.drawLine(Offset(0, h * 0.64), Offset(w * 0.64, 0), hairlinePaint);

    // 3. Lower-right cobalt illumination & crisp diagonal light slash
    final cobaltCornerPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.85, 0.85),
        radius: 0.9,
        colors: [
          VyronColors.electricCobalt.withValues(alpha: 0.34),
          VyronColors.electricCobalt.withValues(alpha: 0.0),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, cobaltCornerPaint);

    final slashStart = Offset(w * 0.56, h);
    final slashEnd = Offset(w, h * 0.56);

    canvas.drawLine(
      slashStart,
      slashEnd,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2.0, w * 0.075)
        ..color = VyronColors.electricCobalt.withValues(alpha: 0.35)
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          math.max(1.5, w * 0.045),
        ),
    );
    canvas.drawLine(
      slashStart,
      slashEnd,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, w * 0.025)
        ..color = VyronColors.markGradientStart,
    );
    canvas.drawLine(
      slashStart,
      slashEnd,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.5, w * 0.010)
        ..color = VyronColors.coolWhite.withValues(alpha: 0.55),
    );

    // 4. Directional specular titanium-to-cobalt outer rim
    final rimStroke = math.max(1.0, w * 0.026);
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = rimStroke
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          VyronColors.coolWhite.withValues(alpha: 0.34),
          VyronColors.titanium.withValues(alpha: 0.14),
          VyronColors.electricCobalt.withValues(alpha: 0.72),
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(rect);

    if (shape == VyronWearableShape.circular) {
      canvas.drawCircle(Offset(w / 2, h / 2), (w - rimStroke) / 2, rimPaint);
      canvas.drawCircle(
        Offset(w / 2, h / 2),
        (w - rimStroke) / 2 - math.max(2.0, w * 0.055),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.6, w * 0.012)
          ..color = VyronColors.electricCobalt.withValues(alpha: 0.28),
      );
    } else {
      final inset = rimStroke / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(inset, inset, w - rimStroke, h - rimStroke),
          Radius.circular(math.max(0, cornerRadius - inset)),
        ),
        rimPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CrestBackdropPainter oldDelegate) =>
      oldDelegate.shape != shape || oldDelegate.cornerRadius != cornerRadius;
}

class VyronWordmark extends StatelessWidget {
  const VyronWordmark({
    super.key,
    this.showMark = true,
    this.markSize = 26,
    this.fontSize = 15,
    this.variant = VyronMarkVariant.cobalt,
    this.showDivider = false,
    this.framed = false,
  });

  final bool showMark;
  final double markSize;
  final double fontSize;
  final VyronMarkVariant variant;
  final bool showDivider;
  final bool framed;

  @override
  Widget build(BuildContext context) {
    final palette = context.vyronColors;
    final wordColor = variant == VyronMarkVariant.white
        ? VyronColors.coolWhite
        : variant == VyronMarkVariant.obsidian
        ? VyronColors.obsidianBlack
        : variant == VyronMarkVariant.titanium
        ? VyronColors.titanium
        : palette.textPrimary;

    final Widget? markWidget = !showMark
        ? null
        : framed
        ? VyronBrandCrest(
            size: markSize * 1.45,
            logoWidth: markSize,
            variant: variant,
          )
        : VyronMark(size: markSize, variant: variant);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (markWidget != null) markWidget,
        if (showMark && showDivider) ...[
          const SizedBox(width: 14),
          Container(width: 1, height: markSize * 0.85, color: palette.border),
          const SizedBox(width: 14),
        ] else if (showMark) ...[
          const SizedBox(width: 12),
        ],
        Text(
          'VYRON',
          style: TextStyle(
            fontFamily: VyronTypography.display,
            fontWeight: FontWeight.w600,
            fontSize: fontSize,
            letterSpacing: fontSize * 0.32,
            color: wordColor,
            height: 1.0,
          ),
        ),
      ],
    );
  }
}
