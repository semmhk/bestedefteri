import 'dart:math' as math;
import 'dart:typed_data';

import 'fft.dart';

/// Nota başlangıçlarını spektral akı (spectral flux) ile bulur.
///
/// Mantık: art arda iki spektrum arasındaki POZİTİF enerji artışlarını
/// toplarız. Yeni bir nota çalındığında enerji aniden artar, sönümlenirken
/// azalır — sadece artışa bakmak sönümü onset sanmayı önler.
///
/// Ardından uyarlanabilir eşik (kayan medyan + katsayı) ve minimum
/// nota aralığı ile tepe seçimi yapılır.
class OnsetDetector {
  final int frameSize;
  final int hopSize;

  /// Uyarlanabilir eşiğin kayan penceresi (frame sayısı).
  final int medianWindow;

  /// Eşik çarpanı. Yüksek = daha az onset. Akustik gitar için 1.4-1.8 iyi.
  final double sensitivity;

  /// İki onset arası en kısa süre (saniye). 60ms altı gitarda gerçekçi değil.
  final double minInterval;

  const OnsetDetector({
    this.frameSize = 1024,
    this.hopSize = 512,
    this.medianWindow = 9,
    this.sensitivity = 1.5,
    this.minInterval = 0.06,
  });

  /// Onset'lerin bulunduğu ÖRNEK indekslerini döndürür.
  List<int> detect(Float64List samples, int sampleRate) {
    final flux = _spectralFlux(samples);
    if (flux.isEmpty) return const [];

    final minGapFrames = (minInterval * sampleRate / hopSize).round();
    final onsets = <int>[];
    var lastFrame = -minGapFrames - 1;

    for (var i = 1; i < flux.length - 1; i++) {
      // Yerel tepe mi?
      if (flux[i] <= flux[i - 1] || flux[i] <= flux[i + 1]) continue;

      // Uyarlanabilir eşik
      final lo = math.max(0, i - medianWindow);
      final hi = math.min(flux.length, i + medianWindow + 1);
      final window = flux.sublist(lo, hi)..sort();
      final median = window[window.length ~/ 2];
      final threshold = median * sensitivity + 1e-9;

      if (flux[i] < threshold) continue;
      if (i - lastFrame < minGapFrames) continue;

      onsets.add(i * hopSize);
      lastFrame = i;
    }
    return onsets;
  }

  List<double> _spectralFlux(Float64List samples) {
    final flux = <double>[];
    Float64List? prev;
    final frame = Float64List(frameSize);

    for (var start = 0; start + frameSize <= samples.length; start += hopSize) {
      for (var i = 0; i < frameSize; i++) {
        frame[i] = samples[start + i];
      }
      // Onset'te pencereleme İSTENİR (YIN'in tersine).
      final mag = magnitudeSpectrum(frame, hann: true);
      if (prev != null) {
        var sum = 0.0;
        for (var k = 0; k < mag.length; k++) {
          final diff = mag[k] - prev[k];
          if (diff > 0) sum += diff; // yalnızca artışlar
        }
        flux.add(sum);
      } else {
        flux.add(0.0);
      }
      prev = mag;
    }
    return flux;
  }
}
