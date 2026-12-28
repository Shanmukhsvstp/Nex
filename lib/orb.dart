import 'dart:math';
import 'package:flutter/material.dart';

/// Layered wave contours for the voice view. The app logo is independent.
class VoiceOrb extends StatelessWidget {
  const VoiceOrb({super.key, required this.size, this.level = 0});
  final double size, level;
  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.square(size),
      painter: _Waves(Theme.of(context).brightness == Brightness.dark, level),
    ),
  );
}

class _Waves extends CustomPainter {
  _Waves(this.dark, this.level);
  final bool dark;
  final double level;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * (.39 + .05 * level);
    canvas.drawCircle(
      c,
      r * 1.42,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color(dark ? 0xff342465 : 0xffded6ff),
            Color(dark ? 0x664c34dc : 0x558466ff),
            const Color(0x00796bff),
          ],
          stops: const [0, .55, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r * 1.42)),
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width / 290
      ..shader = SweepGradient(
        colors: dark
            ? const [
                Color(0xff93efff),
                Color(0xff9a70ff),
                Color(0xffedbeff),
                Color(0xff8273ff),
                Color(0xff93efff),
              ]
            : const [
                Color(0xff1098d8),
                Color(0xff7451f5),
                Color(0xffae55e5),
                Color(0xff6247ed),
                Color(0xff1098d8),
              ],
      ).createShader(Offset.zero & size);
    for (int j = 0; j < 52; j++) {
      final phase = j * pi / 26;
      final path = Path();
      for (int i = 0; i <= 180; i++) {
        final t = i * pi / 90;
        final radius =
            r *
            (.78 +
                .155 * sin(phase + 2 * t) +
                .105 * sin(3 * t - phase + level) +
                .04 * sin(5 * t + phase));
        final x = c.dx + radius * cos(t), y = c.dy + radius * sin(t);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, paint..color = Colors.white.withValues(alpha: .64));
    }
  }

  @override
  bool shouldRepaint(_Waves old) => old.dark != dark || old.level != level;
}
