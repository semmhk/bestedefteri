import 'dart:math' as math;

import 'note.dart';

class TempoEstimate {
  final double bpm;
  final double confidence;

  /// İlk vuruşun zamanı (saniye).
  final double phase;

  const TempoEstimate(this.bpm, this.confidence, this.phase);
}

/// Onset zamanlarından tempo kestirir ve notaları ızgaraya oturtur.
///
/// Yöntem: aday BPM'ler taranır, her aday için onset'lerin ızgaraya
/// uzaklığı bir "hata" olarak toplanır, en düşük hatalı aday kazanır.
/// Basit ama tek enstrümanlı, orta hızlı kayıtlarda yeterince iyi.
class TempoAnalyzer {
  final double minBpm;
  final double maxBpm;

  /// Kuantizasyon çözünürlüğü: 4 = 1/16'lık, 2 = 1/8'lik.
  final int subdivision;

  const TempoAnalyzer({
    this.minBpm = 50,
    this.maxBpm = 200,
    this.subdivision = 4,
  });

  TempoEstimate estimate(List<double> onsetTimes) {
    if (onsetTimes.length < 3) {
      return const TempoEstimate(90, 0, 0);
    }

    var bestBpm = 90.0;
    var bestScore = double.infinity;
    var bestPhase = 0.0;

    for (var bpm = minBpm; bpm <= maxBpm; bpm += 0.5) {
      final grid = 60.0 / bpm / subdivision;
      // Faz da taranmalı, yoksa doğru BPM yanlış hizada elenir
      for (var p = 0; p < 8; p++) {
        final phase = grid * p / 8;
        var err = 0.0;
        for (final t in onsetTimes) {
          final rel = (t - phase) / grid;
          final dist = (rel - rel.roundToDouble()).abs();
          err += dist * dist;
        }
        err /= onsetTimes.length;
        if (err < bestScore) {
          bestScore = err;
          bestBpm = bpm;
          bestPhase = phase;
        }
      }
    }

    // Oktav hatası düzeltmesi: 160 BPM yerine 80 BPM daha muhtemel.
    // Aynı hatayı veren yarısı varsa yavaş olanı tercih et.
    if (bestBpm / 2 >= minBpm) {
      final halfErr = _errorFor(onsetTimes, bestBpm / 2, bestPhase);
      if (halfErr < bestScore * 1.15) bestBpm = bestBpm / 2;
    }

    final confidence = (1.0 - bestScore * 8).clamp(0.0, 1.0);
    return TempoEstimate(bestBpm, confidence, bestPhase);
  }

  double _errorFor(List<double> times, double bpm, double phase) {
    final grid = 60.0 / bpm / subdivision;
    var err = 0.0;
    for (final t in times) {
      final rel = (t - phase) / grid;
      final dist = (rel - rel.roundToDouble()).abs();
      err += dist * dist;
    }
    return err / times.length;
  }

  /// Notaların başlangıç ve sürelerini ızgaraya oturtur.
  List<DetectedNote> quantize(List<DetectedNote> notes, TempoEstimate tempo) {
    if (notes.isEmpty) return notes;
    final grid = 60.0 / tempo.bpm / subdivision;

    return notes.map((n) {
      final startSteps = ((n.startTime - tempo.phase) / grid).round();
      final endSteps = ((n.endTime - tempo.phase) / grid).round();
      final steps = math.max(1, endSteps - startSteps);
      return n.copyWith(
        startTime: tempo.phase + startSteps * grid,
        duration: steps * grid,
      );
    }).toList();
  }
}
