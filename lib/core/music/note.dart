import 'dart:math' as math;

/// Nota isimleri. Mockup'takiyle aynı gösterim (bemol/diyez karışık).
const List<String> kNoteNames = [
  'C', 'C♯', 'D', 'E♭', 'E', 'F', 'F♯', 'G', 'A♭', 'A', 'B♭', 'B',
];

/// Hz -> MIDI nota numarası (ondalıklı, A4 = 69 = 440 Hz).
double frequencyToMidi(double hz) => 69 + 12 * (math.log(hz / 440.0) / math.ln2);

/// MIDI -> Hz.
double midiToFrequency(num midi) => 440.0 * math.pow(2, (midi - 69) / 12.0);

/// MIDI -> "A3", "C♯4" gibi okunur isim.
String midiToName(int midi) {
  final pc = midi % 12;
  final octave = (midi ~/ 12) - 1;
  return '${kNoteNames[pc]}$octave';
}

/// İki frekans arasındaki fark, cent cinsinden.
double centsBetween(double a, double b) => 1200 * (math.log(a / b) / math.ln2);

/// Segmentlenmiş, zaman bilgisi olan bir nota.
class DetectedNote {
  /// En yakın tam MIDI nota numarası.
  final int midi;

  /// Ölçülen ortalama frekans (Hz). Akort sapmasını göstermek için saklanır.
  final double frequency;

  /// Başlangıç zamanı (saniye).
  final double startTime;

  /// Süre (saniye).
  final double duration;

  /// 0..1 arası ortalama güven. Düzeltme ekranında düşük güvenli
  /// notaları vurgulamak için kullanılır.
  final double confidence;

  const DetectedNote({
    required this.midi,
    required this.frequency,
    required this.startTime,
    required this.duration,
    required this.confidence,
  });

  double get endTime => startTime + duration;

  /// Eşit tamperemandan sapma (cent). |değer| > 30 ise ya akort bozuk
  /// ya da tespit şüpheli.
  double get centsOff => centsBetween(frequency, midiToFrequency(midi));

  String get name => midiToName(midi);

  DetectedNote copyWith({
    int? midi,
    double? frequency,
    double? startTime,
    double? duration,
    double? confidence,
  }) {
    return DetectedNote(
      midi: midi ?? this.midi,
      frequency: frequency ?? this.frequency,
      startTime: startTime ?? this.startTime,
      duration: duration ?? this.duration,
      confidence: confidence ?? this.confidence,
    );
  }

  @override
  String toString() =>
      '$name (${frequency.toStringAsFixed(1)}Hz) @${startTime.toStringAsFixed(2)}s '
      '+${duration.toStringAsFixed(2)}s';
}
