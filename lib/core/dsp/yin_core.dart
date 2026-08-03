import 'dart:math' as math;
import 'dart:typed_data';

import 'fft.dart';

/// YIN'in fark fonksiyonu hesabı. Hem [YinFftDetector] hem [PyinDetector]
/// bunu kullanır — tek kaynak, tek yerde bakım.
///
/// ÖNEMLİ — PENCERELEME YAPMA:
/// Frame'e Hann/Hamming uygulamak YIN'i bozar. Ölçüldü
/// (44.1 kHz, 2048 örnek, 3 harmonikli test sinyali):
///   Hann ile    -> düşük E (82.41 Hz) 17.3 cent sapma
///   Pencere yok -> aynı nota 0.00 cent sapma
/// Sebep: pencere sinyalin genliğini periyot boyunca değiştirir, x[j] ile
/// x[j+tau] artık aynı genlikte olmadığı için fark fonksiyonu yapay olarak
/// yükselir. Onset tespitinde pencereleme gerekir, YIN'de HAYIR.
/// `core_test.dart` içinde bunu koruyan bir regresyon testi var.
class YinCore {
  const YinCore();

  /// Kümülatif ortalama normalize fark fonksiyonu d'(tau).
  /// Düşük değer = güçlü periyodiklik. Dizinin uzunluğu tauMax.
  static Float64List differenceFunction(
    Float64List frame,
    int sampleRate,
    double minFrequency,
  ) {
    final n = frame.length;
    final tauMax = math.min(n ~/ 2, (sampleRate / minFrequency).floor());
    if (tauMax <= 2) return Float64List(0);

    // Otokorelasyon, FFT ile. Dairesel sarmayı önlemek için 2N'e sıfır dolgu.
    final size = nextPow2(2 * n);
    final re = Float64List(size);
    final im = Float64List(size);
    for (var i = 0; i < n; i++) {
      re[i] = frame[i]; // PENCERELEME YOK
    }
    fft(re, im);
    for (var i = 0; i < size; i++) {
      re[i] = re[i] * re[i] + im[i] * im[i];
      im[i] = 0.0;
    }
    fft(re, im, inverse: true);
    final ac = re;

    // Kümülatif kare toplamı
    final csum = Float64List(n + 1);
    for (var i = 0; i < n; i++) {
      csum[i + 1] = csum[i] + frame[i] * frame[i];
    }

    // d(tau) = sum(x[j]^2) + sum(x[j+tau]^2) - 2*r(tau)
    final d = Float64List(tauMax);
    for (var tau = 1; tau < tauMax; tau++) {
      final w = n - tau;
      d[tau] = csum[w] + (csum[n] - csum[tau]) - 2 * ac[tau];
    }

    // Kümülatif ortalama normalizasyonu
    final dp = Float64List(tauMax);
    dp[0] = 1.0;
    var running = 0.0;
    for (var tau = 1; tau < tauMax; tau++) {
      running += d[tau];
      dp[tau] = running > 0 ? d[tau] * tau / running : 1.0;
    }
    return dp;
  }

  /// Parabolik interpolasyonla alt-örnek hassasiyetinde tau.
  static double refineTau(Float64List dp, int tau) {
    if (tau <= 0 || tau >= dp.length - 1) return tau.toDouble();
    final a = dp[tau - 1];
    final b = dp[tau];
    final c = dp[tau + 1];
    final den = 2 * (2 * b - a - c);
    if (den.abs() < 1e-12) return tau.toDouble();
    final shift = (c - a) / den;
    return shift.abs() < 1.0 ? tau + shift : tau.toDouble();
  }

  /// Pencerenin RMS enerjisi.
  static double rms(Float64List frame) {
    var e = 0.0;
    for (var i = 0; i < frame.length; i++) {
      e += frame[i] * frame[i];
    }
    return math.sqrt(e / frame.length);
  }

  /// d'(tau) üzerindeki tüm yerel minimumların tau indeksleri.
  static List<int> localMinima(Float64List dp, int tauMin) {
    final out = <int>[];
    for (var t = tauMin + 1; t < dp.length - 1; t++) {
      if (dp[t] < dp[t - 1] && dp[t] <= dp[t + 1]) out.add(t);
    }
    return out;
  }
}
