import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Marque Bricode : carré orange, puce sombre et broches.
class LogoMark extends StatelessWidget {
  const LogoMark({super.key, this.size = 38});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _LogoPainter()),
    );
  }
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 64;
    final bg = Paint()..color = AppColors.orange;
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, 64 * s, 64 * s), Radius.circular(17 * s)), bg);

    final pinPaint = Paint()
      ..color = AppColors.ink
      ..strokeWidth = 3.5 * s
      ..strokeCap = StrokeCap.round;
    for (final x in [25.0, 32.0, 39.0]) {
      canvas.drawLine(Offset(x * s, 13 * s), Offset(x * s, 18 * s), pinPaint);
      canvas.drawLine(Offset(x * s, 46 * s), Offset(x * s, 51 * s), pinPaint);
    }
    for (final y in [25.0, 32.0, 39.0]) {
      canvas.drawLine(Offset(13 * s, y * s), Offset(18 * s, y * s), pinPaint);
      canvas.drawLine(Offset(46 * s, y * s), Offset(51 * s, y * s), pinPaint);
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(18 * s, 18 * s, 28 * s, 28 * s), Radius.circular(7 * s)),
      Paint()..color = AppColors.ink,
    );
    final plus = Paint()
      ..color = const Color(0xFFFFF8EC)
      ..strokeWidth = 4 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(25 * s, 32 * s), Offset(39 * s, 32 * s), plus);
    canvas.drawLine(Offset(32 * s, 25 * s), Offset(32 * s, 39 * s), plus);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class BricodeLogo extends StatelessWidget {
  const BricodeLogo({super.key, this.onTap, this.compact = false});

  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        LogoMark(size: compact ? 32 : 38),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Bricode', style: kDisplay.copyWith(fontSize: compact ? 21 : 24, letterSpacing: -0.8)),
            Text(
              'Atelier Arduino',
              style: kBody.copyWith(fontSize: 11.5, color: AppColors.muted, fontWeight: FontWeight.w500, height: 1.1),
            ),
          ],
        ),
      ],
    );
    if (onTap == null) return content;
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(12), child: content);
  }
}
