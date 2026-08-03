/// Bir telin belirli bir perdesi.
class FretPosition {
  /// Tel indeksi. 0 = en pes tel (kalın E), 5 = en tiz tel (ince e).
  final int string;

  /// Perde numarası. 0 = boş tel.
  final int fret;

  const FretPosition(this.string, this.fret);

  bool get isOpen => fret == 0;

  @override
  bool operator ==(Object other) =>
      other is FretPosition && other.string == string && other.fret == fret;

  @override
  int get hashCode => string * 100 + fret;

  @override
  String toString() => 'tel$string:perde$fret';
}

class Tuning {
  final String name;

  /// Boş tellerin MIDI numaraları, pesten tize.
  final List<int> openStrings;

  const Tuning(this.name, this.openStrings);

  int get stringCount => openStrings.length;

  /// Standart akort: E2 A2 D3 G3 B3 E4
  static const standard = Tuning('Standart', [40, 45, 50, 55, 59, 64]);

  /// Drop D: D2 A2 D3 G3 B3 E4
  static const dropD = Tuning('Drop D', [38, 45, 50, 55, 59, 64]);

  /// Yarım ses aşağı
  static const halfStepDown = Tuning('Yarım ses aşağı', [39, 44, 49, 54, 58, 63]);

  static const all = [standard, dropD, halfStepDown];

  /// Tel etiketleri, gösterim sırasına göre (üstte tiz).
  List<String> get displayLabels => const ['e', 'B', 'G', 'D', 'A', 'E'];

  /// Bir MIDI notasının bu akortta çalınabileceği tüm pozisyonlar.
  List<FretPosition> positionsFor(int midi, {int maxFret = 15}) {
    final out = <FretPosition>[];
    for (var s = 0; s < openStrings.length; s++) {
      final fret = midi - openStrings[s];
      if (fret >= 0 && fret <= maxFret) {
        out.add(FretPosition(s, fret));
      }
    }
    return out;
  }

  /// Bu akortta çalınabilen en pes ve en tiz nota.
  int get lowestMidi => openStrings.reduce((a, b) => a < b ? a : b);
  int highestMidi({int maxFret = 15}) =>
      openStrings.reduce((a, b) => a > b ? a : b) + maxFret;
}
