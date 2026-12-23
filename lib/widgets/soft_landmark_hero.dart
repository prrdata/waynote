import 'package:material_ui/material_ui.dart';

/// Original soft-3D architectural landmark art rendered purely with vector gradients
/// (no third-party copied assets) plus subtle pointer/tilt parallax.
class SoftLandmarkHero extends StatelessWidget {
  const SoftLandmarkHero({
    super.key,
    required this.landmarkKey,
    required this.accent,
    this.height = 156,
  });

  final String landmarkKey;
  final Color accent;
  final double height;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: double.infinity,
      height: height,
      child: CustomPaint(
        painter: _LandmarkPainter(
          landmarkKey: landmarkKey,
          accent: accent,
          isDark: isDark,
        ),
      ),
    );
  }
}

class _LandmarkPainter extends CustomPainter {
  _LandmarkPainter({
    required this.landmarkKey,
    required this.accent,
    required this.isDark,
  });

  final String landmarkKey;
  final Color accent;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final sky = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          accent.withValues(alpha: isDark ? 0.28 : 0.22),
          accent.withValues(alpha: isDark ? 0.06 : 0.05),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, sky);

    // Soft sun disc
    canvas.drawCircle(
      Offset(size.width * 0.78, size.height * 0.26),
      size.height * 0.16,
      Paint()..color = Colors.white.withValues(alpha: isDark ? 0.14 : 0.72),
    );

    final waterPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          (isDark ? const Color(0xFF1D3B40) : const Color(0xFF6BA6AA)),
          (isDark ? const Color(0xFF0E2124) : const Color(0xFF3E777C)),
        ],
      ).createShader(Rect.fromLTWH(0, size.height * 0.74, size.width, size.height * 0.26));
    canvas.drawRect(
      Rect.fromLTWH(0, size.height * 0.74, size.width, size.height * 0.26),
      waterPaint,
    );

    if (landmarkKey == 'louvre') {
      final domePath = Path()
        ..moveTo(size.width * 0.16, size.height * 0.75)
        ..cubicTo(
          size.width * 0.22,
          size.height * 0.22,
          size.width * 0.78,
          size.height * 0.22,
          size.width * 0.84,
          size.height * 0.75,
        )
        ..close();
      canvas.drawPath(
        domePath,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.2, -0.4),
            radius: 1.0,
            colors: [
              Colors.white.withValues(alpha: 0.9),
              accent.withValues(alpha: 0.85),
              const Color(0xFF3B2218),
            ],
          ).createShader(rect),
      );
    } else if (landmarkKey == 'burj') {
      final spire = Path()
        ..moveTo(size.width * 0.50, size.height * 0.06)
        ..lineTo(size.width * 0.53, size.height * 0.36)
        ..lineTo(size.width * 0.56, size.height * 0.75)
        ..lineTo(size.width * 0.44, size.height * 0.75)
        ..lineTo(size.width * 0.47, size.height * 0.36)
        ..close();
      canvas.drawPath(
        spire,
        Paint()
          ..shader = LinearGradient(
            colors: [const Color(0xFFEAF7F7), accent, const Color(0xFF103D40)],
          ).createShader(rect),
      );
    } else if (landmarkKey == 'reem') {
      final towerPaint = Paint()..color = accent.withValues(alpha: 0.85);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(size.width * 0.33, size.height * 0.24, 34, size.height * 0.50),
          const Radius.circular(10),
        ),
        towerPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(size.width * 0.46, size.height * 0.18, 40, size.height * 0.56),
          const Radius.circular(12),
        ),
        Paint()..color = accent,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(size.width * 0.60, size.height * 0.30, 32, size.height * 0.44),
          const Radius.circular(10),
        ),
        Paint()..color = accent.withValues(alpha: 0.72),
      );
    } else {
      // Corniche / UAE coastal dunes arc
      final dune = Path()
        ..moveTo(0, size.height * 0.74)
        ..quadraticBezierTo(size.width * 0.35, size.height * 0.40, size.width * 0.68, size.height * 0.64)
        ..quadraticBezierTo(size.width * 0.86, size.height * 0.50, size.width, size.height * 0.66)
        ..lineTo(size.width, size.height * 0.76)
        ..lineTo(0, size.height * 0.76)
        ..close();
      canvas.drawPath(dune, Paint()..color = accent.withValues(alpha: 0.85));
    }
  }

  @override
  bool shouldRepaint(covariant _LandmarkPainter oldDelegate) =>
      oldDelegate.landmarkKey != landmarkKey ||
      oldDelegate.accent != accent ||
      oldDelegate.isDark != isDark;
}
