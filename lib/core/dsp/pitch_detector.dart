import 'dart:typed_data';

/// Tek bir analiz penceresinden çıkan perde sonucu.
class PitchResult {
  /// Hz cinsinden temel frekans. Perde bulunamadıysa 0.
  final double frequency;

  /// 0..1 arası güven. 1 = çok güvenilir.
  final double confidence;

  /// Pencerenin RMS enerjisi (sessizlik ayıklamak için).
  final double rms;

  const PitchResult(this.frequency, this.confidence, this.rms);

  bool get isVoiced => frequency > 0;

  static const PitchResult unvoiced = PitchResult(0, 0, 0);
}

/// Perde tespit motoru arayüzü.
///
/// DİKKAT — sözleşme [track], analyze değil.
/// pYIN gibi yöntemler kararı tek pencereye bakarak veremez; tüm sinyali
/// görüp Viterbi ile en tutarlı perde yolunu seçerler. Bu yüzden asıl
/// metot [track]. Pencere bazlı çalışan basit tespitçiler
/// [FrameWisePitchDetector]'dan türeyip yalnızca analyze() yazar.
///
/// İleride aubio (FFI) veya Basic Pitch (TFLite) eklenirse tek yapılacak
/// bu arayüzü implement etmek; pipeline'ın ve UI'ın hiçbir yeri değişmez.
abstract class PitchDetector {
  /// Analiz penceresi uzunluğu (örnek sayısı).
  int get frameSize;

  /// Pencereler arası kayma (örnek sayısı).
  int get hopSize;

  /// İnsan okunur ad — kıyaslama çıktılarında kullanılır.
  String get name;

  /// Tüm sinyali tarayıp pencere pencere perde izi çıkarır.
  List<PitchResult> track(Float64List samples, int sampleRate);
}

/// Pencere bazlı çalışabilen tespitçiler için taban sınıf.
/// Canlı akort göstergesi gibi gerçek zamanlı özellikler bunu ister.
abstract class FrameWisePitchDetector implements PitchDetector {
  const FrameWisePitchDetector();

  /// Tek bir pencereyi analiz eder. [frame] uzunluğu [frameSize] olmalı.
  PitchResult analyze(Float64List frame, int sampleRate);

  @override
  List<PitchResult> track(Float64List samples, int sampleRate) {
    final out = <PitchResult>[];
    final frame = Float64List(frameSize);
    for (var start = 0; start + frameSize <= samples.length; start += hopSize) {
      for (var i = 0; i < frameSize; i++) {
        frame[i] = samples[start + i];
      }
      out.add(analyze(frame, sampleRate));
    }
    return out;
  }
}
