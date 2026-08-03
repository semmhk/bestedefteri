import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class LiveWaveformWidget extends StatelessWidget {
  final List<double> amplitudes;
  final double height;

  const LiveWaveformWidget({
    super.key,
    required this.amplitudes,
    this.height = 100,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: CustomPainterWidget(
        painter: WaveformPainter(
          amplitudes: amplitudes,
          color: AppColors.accent,
        ),
      ),
    );
  }
}

class WaveformPainter extends CustomPainter {
  final List<double> amplitudes;
  final Color color;

  WaveformPainter({
    required this.amplitudes,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (amplitudes.isEmpty) return;

    final paint = Paint()
      ..color = color
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    final barWidth = size.width / (amplitudes.length.clamp(20, 100));
    final centerY = size.height / 2;

    for (var i = 0; i < amplitudes.length; i++) {
      final x = i * barWidth;
      final amp = amplitudes[i].clamp(0.05, 1.0);
      final barHeight = amp * (size.height * 0.8);

      canvas.drawLine(
        Offset(x, centerY - barHeight / 2),
        Offset(x, centerY + barHeight / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant WaveformPainter oldDelegate) => true;
}

class CustomPainterWidget extends StatelessWidget {
  final CustomPainter painter;

  const CustomPainterWidget({super.key, required this.painter});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: painter,
      size: Size.infinite,
    );
  }
}
