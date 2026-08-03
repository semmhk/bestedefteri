import 'dart:math' as math;
import 'dart:typed_data';

import 'pitch_detector.dart';
import 'yin_core.dart';

/// Klasik YIN, otokorelasyonu FFT ile hesaplayan hızlı sürüm.
///
/// Hızlı ve basit ama tek pencereye bakarak karar verdiği için gürültüde
/// çöker ve zaman zaman oktav hatası yapar. Ölçülen karşılaştırma
/// (sentetik gitar melodisi, aynı sinyal):
///
///   gürültü 0.00  ->  YIN %92.9   pYIN %95.0
///   gürültü 0.05  ->  YIN %92.9   pYIN %95.0
///   gürültü 0.15  ->  YIN %26.5   pYIN %78.2
///
/// Bu yüzden VARSAYILAN [PyinDetector]'dır. Bu sınıf, canlı akort
/// göstergesi gibi tek pencerede anlık cevap gereken yerler için ve
/// kıyaslama tabanı olarak duruyor.
class YinFftDetector extends FrameWisePitchDetector {
  @override
  final int frameSize;

  @override
  final int hopSize;

  /// Mutlak eşik. Düşük = daha seçici.
  final double threshold;

  /// Gitarın en pes teli E2 = 82.41 Hz, drop D 73.42 Hz. 70 güvenli taban.
  final double minFrequency;

  /// 15. perde ince e teli ~ 1046 Hz. Üstü için pay bırakıldı.
  final double maxFrequency;

  /// Bu RMS'in altındaki pencereler sessiz sayılır.
  final double silenceRms;

  const YinFftDetector({
    this.frameSize = 2048,
    this.hopSize = 512,
    this.threshold = 0.15,
    this.minFrequency = 70.0,
    this.maxFrequency = 1400.0,
    this.silenceRms = 0.005,
  });

  @override
  String get name => 'YIN-FFT';

  @override
  PitchResult analyze(Float64List frame, int sampleRate) {
    final rms = YinCore.rms(frame);
    if (rms < silenceRms) return PitchResult.unvoiced;

    final dp = YinCore.differenceFunction(frame, sampleRate, minFrequency);
    if (dp.isEmpty) return PitchResult.unvoiced;

    final tauMin = math.max(2, (sampleRate / maxFrequency).floor());
    final tauMax = dp.length;
    if (tauMax <= tauMin + 2) return PitchResult.unvoiced;

    // Mutlak eşik: eşiğin altına inen ilk yerel minimumun dibi
    var tauEst = -1;
    var tau = tauMin;
    while (tau < tauMax) {
      if (dp[tau] < threshold) {
        while (tau + 1 < tauMax && dp[tau + 1] < dp[tau]) {
          tau++;
        }
        tauEst = tau;
        break;
      }
      tau++;
    }

    if (tauEst < 0) {
      // Eşiği geçen yok: aralıktaki global minimumu dene
      var best = double.infinity;
      var bestTau = -1;
      for (var t = tauMin; t < tauMax; t++) {
        if (dp[t] < best) {
          best = dp[t];
          bestTau = t;
        }
      }
      if (bestTau < 0 || best > 0.60) return PitchResult.unvoiced;
      tauEst = bestTau;
    }

    final freq = sampleRate / YinCore.refineTau(dp, tauEst);
    if (freq < minFrequency || freq > maxFrequency) {
      return PitchResult.unvoiced;
    }
    return PitchResult(freq, (1.0 - dp[tauEst]).clamp(0.0, 1.0), rms);
  }
}
