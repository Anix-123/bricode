import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';


const _topPins = ['13', '12', '11', '10', '9', '8', '7', '6', '5', '4'];
const _bottomPins = ['A0', 'A1', 'A2', 'A3', 'A4', 'A5', '5V', 'GND', '3V3', 'RST'];

/// Illustration vectorielle de la carte Arduino Uno.
class ArduinoBoard extends StatelessWidget {
  const ArduinoBoard({super.key, required this.led13, required this.powered});

  /// Niveau de la LED intégrée : 0 à 255.
  final int led13;
  final bool powered;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'Carte Arduino Uno. LED intégrée ${led13 > 10 ? 'allumée' : 'éteinte'}.',
      child: AspectRatio(
        aspectRatio: 360 / 224,
        child: CustomPaint(painter: _ArduinoBoardPainter(led13: led13, powered: powered)),
      ),
    );
  }
}

class _ArduinoBoardPainter extends CustomPainter {
  _ArduinoBoardPainter({required this.led13, required this.powered});

  final int led13;
  final bool powered;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 360, size.height / 224);
    final level = (led13 / 255).clamp(0.0, 1.0);

    // Ombre portée du connecteur et de la carte.
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(32, 30, 312, 184), const Radius.circular(20)),
      Paint()
        ..color = const Color(0x470B2422)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );

    // Connecteur USB.
    final usbRect = RRect.fromRectAndRadius(const Rect.fromLTWH(0, 62, 54, 64), const Radius.circular(7));
    canvas.drawRRect(
      usbRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF3EFE5), Color(0xFFC9CCC6), Color(0xFF979D98)],
          stops: [0, 0.55, 1],
        ).createShader(const Rect.fromLTWH(0, 62, 54,64)),
    );
    canvas.drawRRect(
      usbRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFF7F8681),
    );
    final slotPaint = Paint()..color = const Color(0x806A716D);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(14, 74, 26, 14), const Radius.circular(2)), slotPaint);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(14, 94, 26, 14), const Radius.circular(2)), slotPaint);
    canvas.drawLine(
      const Offset(5, 69),
      const Offset(5, 119),
      Paint()
        ..color = const Color(0xB3FFFFFF)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    // Circuit imprimé.
    final boardRect = RRect.fromRectAndRadius(const Rect.fromLTWH(32, 22, 312, 184), const Radius.circular(20));
    canvas.drawRRect(
      boardRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1AA3A8), Color(0xFF0A666B)],
        ).createShader(const Rect.fromLTWH(32, 22, 312, 184)),
    );
    canvas.drawRRect(
      boardRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0x5270D6D4),
    );

    // Pistes décoratives.
    final tracePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = const Color(0x38B9F1EE);
    final traces = [
      Path()
        ..moveTo(92, 52)
        ..cubicTo(130, 52, 136, 70, 158, 86),
      Path()
        ..moveTo(276, 70)
        ..cubicTo(308, 70, 316, 96, 322, 132),
      Path()
        ..moveTo(244, 140)
        ..cubicTo(266, 140, 280, 150, 300, 166),
      Path()
        ..moveTo(190, 154)
        ..cubicTo(190, 166, 168, 170, 142, 176),
      Path()
        ..moveTo(104, 138)
        ..cubicTo(122, 138, 130, 128, 148, 124),
    ];
    for (final trace in traces) {
      canvas.drawPath(trace, tracePaint);
    }

    // Trous de fixation.
    for (final point in const [Offset(46, 36), Offset(330, 36), Offset(46, 194), Offset(330, 194)]) {
      canvas.drawCircle(point, 5, Paint()..color = const Color(0xD9B7C6C2));
      canvas.drawCircle(point, 2.7, Paint()..color = const Color(0xFF0B3F42));
    }

    // Barrettes de broches.
    final railPaint = Paint()..color = const Color(0xFF13201D);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(98, 31, 204, 16), const Radius.circular(4)), railPaint);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(98, 181, 204, 16), const Radius.circular(4)), railPaint);

    final holeOuter = Paint()..color = const Color(0xFFE8C66A);
    final holeStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = const Color(0xFF8F6F1F);
    final holeInner = Paint()..color = const Color(0xFF6F5415);
    for (var i = 0; i < _topPins.length; i++) {
      final x = 110.0 + i * 20;
      _text(canvas, _topPins[i], Offset(x, 20.5), size: 6.4, align: TextAlign.center, color: const Color(0xE6E9FBF9));
      canvas.drawCircle(Offset(x, 39), 3.4, holeOuter);
      canvas.drawCircle(Offset(x, 39), 3.4, holeStroke);
      canvas.drawCircle(Offset(x, 39), 1.3, holeInner);
    }
    for (var i = 0; i < _bottomPins.length; i++) {
      final x = 110.0 + i * 20;
      canvas.drawCircle(Offset(x, 189), 3.4, holeOuter);
      canvas.drawCircle(Offset(x, 189), 3.4, holeStroke);
      canvas.drawCircle(Offset(x, 189), 1.3, holeInner);
      _text(canvas, _bottomPins[i], Offset(x, 203.5), size: 6.2, align: TextAlign.center, color: const Color(0xE6E9FBF9));
    }

    // Bouton de réinitialisation.
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(58, 78, 25, 25), const Radius.circular(5)),
      Paint()..color = const Color(0xFFDCD9CE),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(58, 78, 25, 25), const Radius.circular(5)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFFA9A599),
    );
    canvas.drawCircle(const Offset(70.5, 90.5), 7.3, Paint()..color = const Color(0xFFB9B4A5));
    canvas.drawCircle(const Offset(70.5, 90.5), 3.2, Paint()..color = const Color(0xFFE86A3E));

    // Résonateur et condensateurs.
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(128, 84, 14, 30), const Radius.circular(6)),
      Paint()..color = const Color(0xFFD7D9D2),
    );
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(131, 89, 8, 20), const Radius.circular(3)), Paint()..color = const Color(0xFFAEB2AB));
    canvas.drawCircle(const Offset(102, 160), 6.5, Paint()..color = const Color(0xFF1E2B28));
    canvas.drawCircle(const Offset(102, 160), 3.6, Paint()..color = const Color(0xFF3B4A46));
    canvas.drawCircle(const Offset(120, 160), 4.6, Paint()..color = const Color(0xFFD79B45));
    canvas.drawCircle(const Offset(120, 160), 2.2, Paint()..color = const Color(0xFF7E5620));

    // Microcontrôleur.
    final pinPaint = Paint()..color = const Color(0xFFD9DAD3);
    for (var i = 0; i < 7; i++) {
      final y = 93.0 + i * 7.4;
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(151, y, 9, 4.2), const Radius.circular(1.2)), pinPaint);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(246, y, 9, 4.2), const Radius.circular(1.2)), pinPaint);
    }
    final chipRect = RRect.fromRectAndRadius(const Rect.fromLTWH(159, 86, 88, 56), const Radius.circular(7));
    canvas.drawRRect(chipRect, Paint()..color = const Color(0xFF182321));
    canvas.drawRRect(
      chipRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFF33413D),
    );
    canvas.drawCircle(const Offset(169, 97), 2.6, Paint()..color = const Color(0xFFFF9A6B));
    _text(canvas, 'ATMEGA', const Offset(203, 103), size: 9.4, align: TextAlign.center, color: const Color(0xFFF7F1E4), letterSpacing: 0.3);
    _text(canvas, '328P', const Offset(203, 117), size: 9.4, align: TextAlign.center, color: const Color(0xFFAEBBB5));

    // LED d'alimentation et broches 13 / GND voisines.
    if (powered) {
      canvas.drawCircle(const Offset(65, 140), 7, Paint()..color = const Color(0x2E58E68F));
    }
    canvas.drawCircle(const Offset(65, 140), 3.6, Paint()..color = powered ? const Color(0xFF58E68F) : const Color(0xFF29513E));
    _text(canvas, 'ON', const Offset(74, 137), size: 6.2, color: const Color(0xD9D9F5F2));
    canvas.drawCircle(const Offset(65, 156), 3, Paint()..color = const Color(0xFF3B4C48));
    canvas.drawCircle(const Offset(65, 168), 3, Paint()..color = const Color(0xFF3B4C48));

    // LED intégrée « L » (broche 13).
    if (level > 0) {
      final glowRadius = 13 + level * 25;
      canvas.drawCircle(
        const Offset(284, 67),
        glowRadius,
        Paint()
          ..shader = ui.Gradient.radial(
            const Offset(284, 67),
            glowRadius,
            [
              const Color(0xFFFFD27A).withValues(alpha: 0.95 * level),
              const Color(0xFFFF8A3D).withValues(alpha: 0.5 * level),
              const Color(0xFFFF6B35).withValues(alpha: 0),
            ],
            const [0, 0.45, 1],
          ),
      );
    }
    _text(canvas, 'L', const Offset(257, 66), size: 8, align: TextAlign.right, color: const Color(0xE6E9FBF9));
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(275, 59, 18, 15), const Radius.circular(4)),
      Paint()..color = level > 0.04 ? const Color(0xFFFF8A3D) : const Color(0xFF5E5034),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(279, 61.5, 10, 5), const Radius.circular(2)),
      Paint()..color = (level > 0.04 ? const Color(0xFFFFE4BD) : const Color(0xFF857555)).withValues(alpha: 0.55 + level * 0.45),
    );
    _text(canvas, '13', const Offset(284, 77.5), size: 6.2, align: TextAlign.center, color: const Color(0xCCD9F5F2));

    _text(canvas, 'ARDUINO', const Offset(160, 168), size: 6.4, color: const Color(0x99E9FBF9), letterSpacing: 1.4);
    _text(
      canvas,
      'UNO',
      const Offset(336, 156),
      size: 18,
      align: TextAlign.right,
      color: const Color(0xFFF4FFFD),
      family: 'BricolageGrotesque',
      weight: FontWeight.w800,
      letterSpacing: 0.7,
    );

    canvas.restore();
  }

  void _text(
    Canvas canvas,
    String text,
    Offset topLeft, {
    required double size,
    Color color = const Color(0xFFE9FBF9),
    TextAlign align = TextAlign.left,
    String family = 'JetBrainsMono',
    FontWeight weight = FontWeight.w700,
    double letterSpacing = 0,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontFamily: family, fontSize: size, fontWeight: weight, color: color, letterSpacing: letterSpacing, height: 1),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    var dx = topLeft.dx;
    if (align == TextAlign.center) dx -= painter.width / 2;
    if (align == TextAlign.right) dx -= painter.width;
    painter.paint(canvas, Offset(dx, topLeft.dy));
  }

  @override
  bool shouldRepaint(covariant _ArduinoBoardPainter oldDelegate) =>
      oldDelegate.led13 != led13 || oldDelegate.powered != powered;
}

/// Carte utilisée dans l'illustration du tableau de bord.
class BoardIllustration extends StatelessWidget {
  const BoardIllustration({super.key, required this.led13, required this.powered});

  final int led13;
  final bool powered;

  @override
  Widget build(BuildContext context) => ArduinoBoard(led13: led13, powered: powered);
}

