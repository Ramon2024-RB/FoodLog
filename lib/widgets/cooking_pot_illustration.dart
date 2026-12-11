import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app/theme/foodlog_colors.dart';

/// Gezeichneter Kochtopf mit Dampf und Kräuterblatt für die Kopfkarten auf
/// „Heute“. Rein dekorativ und für VoiceOver ausgeblendet; die Farben kommen
/// aus [FoodLogColors] und wechseln dadurch mit Hell und Dunkel.
class CookingPotIllustration extends StatelessWidget {
  const CookingPotIllustration({super.key, this.size = 88});

  /// Kantenlänge der quadratischen Zeichenfläche.
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);

    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: CookingPotPainter(
            pot: colors.primary,
            shine: colors.onPrimary,
            leaf: colors.herb,
            leafVein: colors.herbSoft,
          ),
        ),
      ),
    );
  }
}

/// Zeichnet den Kochtopf auf einer 88er-Fläche und skaliert auf die
/// tatsächliche Größe.
class CookingPotPainter extends CustomPainter {
  const CookingPotPainter({
    required this.pot,
    required this.shine,
    required this.leaf,
    required this.leafVein,
  });

  /// Bezugsgröße aller Maße.
  static const double canvasSize = 88;

  final Color pot;
  final Color shine;
  final Color leaf;
  final Color leafVein;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, size.height) / canvasSize;
    canvas.save();
    canvas.scale(scale);

    final potPaint = Paint()
      ..color = pot
      ..isAntiAlias = true;

    // Dampf: drei Wellenlinien mit je zwei Bögen.
    final steamPaint = Paint()
      ..color = pot.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    for (final x in const [32.0, 44.0, 56.0]) {
      // Der Kontrollpunkt liegt doppelt so weit außen wie der Ausschlag.
      final steam = Path()
        ..moveTo(x, 28)
        ..quadraticBezierTo(x + 6, 23, x, 18)
        ..quadraticBezierTo(x - 6, 13, x, 8);
      canvas.drawPath(steam, steamPaint);
    }

    // Griffe.
    for (final left in const [5.0, 75.0]) {
      canvas.drawRRect(
        RRect.fromLTRBR(left, 46, left + 8, 53, const Radius.circular(3)),
        potPaint,
      );
    }

    // Topfkörper: oben kleine, unten große Radien.
    canvas.drawRRect(
      RRect.fromLTRBAndCorners(
        16,
        40,
        72,
        76,
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
        bottomLeft: const Radius.circular(16),
        bottomRight: const Radius.circular(16),
      ),
      potPaint,
    );

    // Rand.
    canvas.drawRRect(
      RRect.fromLTRBR(11, 34, 77, 42, const Radius.circular(4)),
      potPaint,
    );

    // Glanz.
    canvas.drawRRect(
      RRect.fromLTRBR(22, 47, 27, 68, const Radius.circular(3)),
      Paint()..color = shine.withValues(alpha: 0.25),
    );

    // Blatt: Länge 22, Breite 11, um −35° gedreht.
    canvas.save();
    canvas.translate(70, 32);
    canvas.rotate(-35 * math.pi / 180);
    final leafPath = Path()
      ..moveTo(-11, 0)
      ..quadraticBezierTo(0, -11, 11, 0)
      ..quadraticBezierTo(0, 11, -11, 0)
      ..close();
    canvas.drawPath(leafPath, Paint()..color = leaf);
    canvas.drawLine(
      const Offset(-8, 0),
      const Offset(8, 0),
      Paint()
        ..color = leafVein
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    canvas.restore();
  }

  @override
  bool shouldRepaint(CookingPotPainter oldDelegate) =>
      oldDelegate.pot != pot ||
      oldDelegate.shine != shine ||
      oldDelegate.leaf != leaf ||
      oldDelegate.leafVein != leafVein;
}
