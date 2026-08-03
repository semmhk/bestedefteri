import 'note.dart';
import 'scales.dart';

class Chord {
  final String name;

  /// Kök notanın pitch-class'ı (0-11).
  final int root;

  /// Köke göre yarım ses aralıkları. Örn. minör üçlü = [0, 3, 7].
  final List<int> intervals;

  const Chord(this.name, this.root, this.intervals);

  /// Akorun içerdiği pitch-class kümesi.
  Set<int> get pitchClasses => intervals.map((i) => (root + i) % 12).toSet();
}

/// Bir akor önerisi seti — mockup'taki "Sade / Daha hüzünlü / Daha açık".
class ChordSet {
  final String key;
  final String name;
  final String mood;
  final List<Chord> chords;

  const ChordSet({
    required this.key,
    required this.name,
    required this.mood,
    required this.chords,
  });

  List<String> get names => chords.map((c) => c.name).toList();
}

class ChordEngine {
  const ChordEngine();

  /// Verilen gamın [degree]. derecesi üzerine akor kurar.
  /// [seventh] true ise dörtlü yığın (7'li akor) üretir.
  ///
  /// Mockup'taki chordAt() ile aynı mantık: gam içi üçlü atlamalarla
  /// akor sesleri bulunur, sonra aralıklara bakıp isim verilir.
  Chord build(int root, ScaleMode mode, int degree, {bool seventh = false}) {
    final steps = mode.steps;
    final n = steps.length;
    final base = steps[degree % n];

    int interval(int skip) {
      final raw = steps[(degree + skip) % n] - base;
      return ((raw % 12) + 12) % 12;
    }

    final third = interval(2);
    final fifth = interval(4);
    final seventhIv = interval(6);

    final chordRoot = (root + base) % 12;
    final rootName = kNoteNames[chordRoot];

    String quality;
    final intervals = <int>[0];

    if (third == 3) {
      quality = 'm';
      intervals.add(3);
    } else if (third == 4) {
      quality = '';
      intervals.add(4);
    } else {
      quality = 'sus4';
      intervals.add(5);
    }

    intervals.add(fifth);
    if (fifth == 6) {
      quality = third == 3 ? 'dim' : '$quality♭5';
    } else if (fifth == 8 && third == 4) {
      quality = 'aug';
    }

    if (seventh) {
      intervals.add(seventhIv);
      if (third == 4 && seventhIv == 11) {
        quality = 'maj7';
      } else if (seventhIv == 10) {
        quality = quality.isEmpty ? '7' : '${quality}7';
      } else if (seventhIv == 11) {
        quality = '${quality}maj7';
      } else if (seventhIv == 9) {
        quality = quality == 'dim' ? 'dim7' : '${quality}6';
      }
    }

    return Chord('$rootName$quality', chordRoot, intervals);
  }

  /// Melodiye uyan üç akor seti üretir.
  ///
  /// Yerleştirme mantığı: her ölçüdeki melodi notalarına bakıp,
  /// o notaları en çok kapsayan diyatonik akoru seçiyoruz.
  List<ChordSet> suggest({
    required List<DetectedNote> notes,
    required KeyEstimate key,
    int measures = 4,
  }) {
    final progression = _fitProgression(notes, key, measures);

    return [
      ChordSet(
        key: 'orijinal',
        name: 'Sade',
        mood: 'en doğal duran',
        chords: progression.map((d) => build(key.root, key.mode, d)).toList(),
      ),
      ChordSet(
        key: 'acik',
        name: 'Daha açık',
        mood: 'geniş, yumuşak',
        chords: progression
            .map((d) => build(key.root, key.mode, d, seventh: true))
            .toList(),
      ),
      ChordSet(
        key: 'huzunlu',
        name: 'Daha hüzünlü',
        mood: 'inen bas',
        chords: _descendingBass(progression, key),
      ),
    ];
  }

  /// Her ölçü için en uygun gam derecesini seçer.
  List<int> _fitProgression(
    List<DetectedNote> notes,
    KeyEstimate key,
    int measures,
  ) {
    if (notes.isEmpty) return List.filled(measures, 0);

    final total = notes.last.endTime;
    final barLength = total / measures;
    final result = <int>[];

    for (var bar = 0; bar < measures; bar++) {
      final from = bar * barLength;
      final to = from + barLength;
      final inBar = notes.where((n) => n.startTime < to && n.endTime > from);

      var bestDegree = 0;
      var bestScore = -1.0;

      for (var degree = 0; degree < key.mode.steps.length; degree++) {
        final chord = build(key.root, key.mode, degree);
        final pcs = chord.pitchClasses;
        var score = 0.0;
        for (final n in inBar) {
          if (pcs.contains(n.midi % 12)) score += n.duration;
        }
        // Tonik ve dominant hafif avantajlı — müzikal olarak daha doğal
        if (degree == 0) score *= 1.15;
        if (degree == 4) score *= 1.05;
        if (score > bestScore) {
          bestScore = score;
          bestDegree = degree;
        }
      }
      result.add(bestDegree);
    }
    return result;
  }

  /// İnen bas hattı varyantı: ikinci akoru tonikin bası inecek şekilde
  /// çevrim yapar (Am -> Am/G gibi).
  List<Chord> _descendingBass(List<int> progression, KeyEstimate key) {
    final out = <Chord>[];
    for (var i = 0; i < progression.length; i++) {
      final chord = build(key.root, key.mode, progression[i]);
      if (i == 1) {
        final bassPc = (chord.root + 10) % 12; // bir tam ses aşağı
        out.add(Chord('${chord.name}/${kNoteNames[bassPc]}', chord.root,
            chord.intervals));
      } else {
        out.add(chord);
      }
    }
    return out;
  }
}
