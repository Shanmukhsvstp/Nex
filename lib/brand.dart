import 'package:flutter/material.dart';

// Source colors from assets/brand/nex.svg.
const nexBlue = Color(0xff9fc5f1);
const nexBlack = Color(0xff06050b);

class NexMark extends StatelessWidget {
  const NexMark({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * .24);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(color: const Color(0x389fc5f1), blurRadius: size * .32),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Image.asset(
          'assets/brand/nex.png',
          width: size,
          height: size,
          excludeFromSemantics: true,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}
