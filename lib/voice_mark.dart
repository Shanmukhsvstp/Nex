import 'dart:math';
import 'package:flutter/material.dart';
import 'brand.dart';

class VoiceMark extends StatefulWidget {
  const VoiceMark({super.key, required this.size, this.level = 0});
  final double size, level;

  @override
  State<VoiceMark> createState() => _VoiceMarkState();
}

class _VoiceMarkState extends State<VoiceMark>
    with SingleTickerProviderStateMixin {
  late final motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      motion.stop();
    } else if (!motion.isAnimating) {
      motion.repeat();
    }
  }

  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.square(widget.size),
      painter: _Ribbon(
        Theme.of(context).brightness == Brightness.dark,
        MediaQuery.disableAnimationsOf(context) ? 0 : widget.level,
        motion,
      ),
    ),
  );
}

class _Ribbon extends CustomPainter {
  _Ribbon(this.dark, this.level, this.motion) : super(repaint: motion);
  final bool dark;
  final double level;
  final Animation<double> motion;

  @override
  void paint(Canvas canvas, Size size) {
    final phase = 2 * pi * motion.value;
    final wave = sin(phase);
    final lift = (17 + level * 36) * wave;
    final scale = size.shortestSide / 1120 * (1 + .023 * wave + .08 * level);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.translate(-627, -627);
    // Keep the logo's crossover fixed while the four ribbon ends flex.
    final x = Path()
      ..moveTo(186, 450 + lift)
      ..cubicTo(266, 340 + lift, 375, 267, 453, 268)
      ..cubicTo(550, 269, 599, 378, 689, 522)
      ..cubicTo(649, 563, 576, 602, 503, 618)
      ..cubicTo(428, 504, 360, 336 + lift, 186, 450 + lift)
      ..close()
      ..moveTo(199, 971 - lift)
      ..cubicTo(170, 742, 267, 690, 488, 644)
      ..cubicTo(586, 624, 655, 592, 689, 522)
      ..cubicTo(717, 427, 723, 354, 812, 317)
      ..cubicTo(898, 281, 988, 351 - lift, 1051, 269 - lift)
      ..cubicTo(1020, 404 - lift, 963, 464, 866, 453)
      ..cubicTo(790, 447, 747, 484, 700, 536)
      ..cubicTo(867, 804, 920, 918 + lift, 1055, 715 + lift)
      ..cubicTo(1034, 814 + lift, 890, 967, 789, 957)
      ..cubicTo(708, 950, 641, 821, 529, 646)
      ..cubicTo(398, 703, 373, 797, 421, 885 - lift)
      ..cubicTo(334, 883 - lift, 250, 914 - lift, 199, 971 - lift)
      ..close();
    const bounds = Rect.fromLTWH(164, 230, 920, 790);
    final glow = Paint()
      ..shader = RadialGradient(
        colors: [
          Color(dark ? 0x884b97eb : 0x668bc6ff),
          const Color(0x006ab2ff),
        ],
      ).createShader(bounds.inflate(180));
    canvas.drawRect(bounds.inflate(180), glow);
    final sheen = .5 + .29 * cos(phase);
    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: dark
            ? const [
                Color(0xff548cdc),
                nexBlue,
                Color(0xffecfaff),
                nexBlue,
                Color(0xff528fdc),
              ]
            : const [
                Color(0xff306eaf),
                Color(0xff589ce6),
                Color(0xffaedbff),
                Color(0xff589ce6),
                Color(0xff205d9e),
              ],
        stops: [0, sheen - .19, sheen, sheen + .19, 1],
      ).createShader(bounds);
    canvas.drawPath(x, fill);
    canvas.clipPath(x);
    final thread = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4;
    for (int i = 0; i < 30; i++) {
      final t = i / 29;
      final shift = sin(phase + t * 4) * 16;
      thread.color = Colors.white.withValues(
        alpha: .12 + .24 * pow(sin(t * pi + phase), 2),
      );
      final strands = Path()
        ..moveTo(186, 450 + lift)
        ..cubicTo(
          400,
          150 + 200 * t + shift,
          480,
          220 + 400 * t,
          690 - 185 * t,
          522 + 100 * t,
        )
        ..moveTo(700 - 171 * t, 536 + 110 * t)
        ..cubicTo(
          880 - 140 * t,
          830 + 200 * t + shift,
          938,
          916 + 180 * t,
          1055,
          715 + lift,
        )
        ..moveTo(199 + 225 * t, 971 - 86 * t - lift)
        ..cubicTo(
          155 + 160 * t,
          515 + 150 * t + shift,
          606,
          778 - 15 * t,
          689 + 11 * t,
          522 + 14 * t,
        )
        ..cubicTo(
          760,
          105 + 480 * t + shift,
          960,
          445 + 95 * t,
          1051,
          269 - lift,
        );
      canvas.drawPath(strands, thread);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Ribbon old) =>
      old.dark != dark || old.level != level || old.motion != motion;
}
