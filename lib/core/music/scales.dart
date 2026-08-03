import 'dart:math' as math;

import 'note.dart';

class ScaleMode {
  final String key;
  final String name;
  final String hint;

  /// Kökten yarım ses cinsinden aralıklar.
  final List<int> steps;

  /// Derece etiketleri ('1', '♭3', ...).
  final List<String> degrees;

  const ScaleMode({
    required this.key,
    required this.name,
    required this.hint,
    required this.steps,
    required this.degrees,
  });
}

/// Mockup'taki MODES listesiyle birebir aynı.
const List<ScaleMode> kModes = [
  ScaleMode(key: 'maj', name: 'Majör', hint: 'aydınlık, yerleşik',
      steps: [0, 2, 4, 5, 7, 9, 11],
      degrees: ['1', '2', '3', '4', '5', '6', '7']),
  ScaleMode(key: 'min', name: 'Doğal minör', hint: 'hüzünlü, en yaygın',
      steps: [0, 2, 3, 5, 7, 8, 10],
      degrees: ['1', '2', '♭3', '4', '5', '♭6', '♭7']),
  ScaleMode(key: 'dor', name: 'Dorian', hint: 'minör ama umutlu',
      steps: [0, 2, 3, 5, 7, 9, 10],
      degrees: ['1', '2', '♭3', '4', '5', '6', '♭7']),
  ScaleMode(key: 'frig', name: 'Frigyen', hint: 'doğulu, gergin',
      steps: [0, 1, 3, 5, 7, 8, 10],
      degrees: ['1', '♭2', '♭3', '4', '5', '♭6', '♭7']),
  ScaleMode(key: 'lid', name: 'Lidyen', hint: 'uçan, geniş',
      steps: [0, 2, 4, 6, 7, 9, 11],
      degrees: ['1', '2', '3', '♯4', '5', '6', '7']),
  ScaleMode(key: 'mix', name: 'Miksolidyen', hint: 'bluesa yakın',
      steps: [0, 2, 4, 5, 7, 9, 10],
      degrees: ['1', '2', '3', '4', '5', '6', '♭7']),
  ScaleMode(key: 'hmin', name: 'Harmonik minör', hint: 'dramatik',
      steps: [0, 2, 3, 5, 7, 8, 11],
      degrees: ['1', '2', '♭3', '4', '5', '♭6', '7']),
  ScaleMode(key: 'mmin', name: 'Melodik minör', hint: 'yükselen minör',
      steps: [0, 2, 3, 5, 7, 9, 11],
      degrees: ['1', '2', '♭3', '4', '5', '6', '7']),
  ScaleMode(key: 'lok', name: 'Lokrian', hint: 'dengesiz, karanlık',
      steps: [0, 1, 3, 5, 6, 8, 10],
      degrees: ['1', '♭2', '♭3', '4', '♭5', '♭6', '♭7']),
  ScaleMode(key: 'krom', name: 'Kromatik', hint: 'kilit yok, 12 nota',
      steps: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
      degrees: ['1', '♭2', '2', '♭3', '3', '4', '♭5', '5', '♭6', '6', '♭7', '7']),
];

ScaleMode modeByKey(String key) =>
    kModes.firstWhere((m) => m.key == key, orElse: () => kModes[1]);

class KeyEstimate {
  /// 0 = C, 1 = C♯, ...
  final int root;
  final ScaleMode mode;
  final double confidence;

  const KeyEstimate(this.root, this.mode, this.confidence);

  String get label => '${kNoteNames[root]} ${mode.name}';
}

/// Krumhansl-Schmuckler ton profillerine dayalı ton/gam tespiti.
///
/// Nota süreleri ağırlık olarak kullanılır — uzun çalınan nota,
/// geçici bir süsleme notasından daha çok bilgi taşır.
class KeyDetector {
  // Krumhansl-Kessler deneysel profilleri
  static const _majorProfile = [
    6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88,
  ];
  static const _minorProfile = [
    6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17,
  ];

  const KeyDetector();

  KeyEstimate detect(List<DetectedNote> notes) {
    if (notes.isEmpty) return KeyEstimate(9, modeByKey('min'), 0);

    // Ağırlıklı pitch-class histogramı
    final hist = List<double>.filled(12, 0);
    for (final n in notes) {
      hist[n.midi % 12] += n.duration * n.confidence;
    }

    var bestRoot = 0;
    var bestIsMajor = true;
    var bestScore = -double.infinity;
    var runnerUp = -double.infinity;

    for (var root = 0; root < 12; root++) {
      for (final isMajor in [true, false]) {
        final profile = isMajor ? _majorProfile : _minorProfile;
        final score = _correlate(hist, profile, root);
        if (score > bestScore) {
          runnerUp = bestScore;
          bestScore = score;
          bestRoot = root;
          bestIsMajor = isMajor;
        } else if (score > runnerUp) {
          runnerUp = score;
        }
      }
    }

    // Güven = en iyi ile ikinci arasındaki fark
    final margin = (bestScore - runnerUp).clamp(0.0, 1.0);

    var mode = modeByKey(bestIsMajor ? 'maj' : 'min');
    // Minör çıktıysa doğal/dorian/frigyen ayrımını 6. ve 2. dereceye bakarak yap
    if (!bestIsMajor) {
      mode = _refineMinor(hist, bestRoot);
    }

    return KeyEstimate(bestRoot, mode, margin);
  }

  ScaleMode _refineMinor(List<double> hist, int root) {
    double w(int semitone) => hist[(root + semitone) % 12];
    final natural6 = w(9); // majör 6 -> dorian
    final flat6 = w(8); // minör 6 -> doğal minör
    final flat2 = w(1); // ♭2 -> frigyen
    final natural7 = w(11); // majör 7 -> harmonik minör

    if (flat2 > flat6 && flat2 > natural6) return modeByKey('frig');
    if (natural7 > w(10) * 1.3) return modeByKey('hmin');
    if (natural6 > flat6 * 1.2) return modeByKey('dor');
    return modeByKey('min');
  }

  double _correlate(List<double> hist, List<double> profile, int root) {
    final rotated = List<double>.generate(12, (i) => profile[(i - root + 12) % 12]);
    return _pearson(hist, rotated);
  }

  double _pearson(List<double> a, List<double> b) {
    final n = a.length;
    var ma = 0.0, mb = 0.0;
    for (var i = 0; i < n; i++) {
      ma += a[i];
      mb += b[i];
    }
    ma /= n;
    mb /= n;
    var num = 0.0, da = 0.0, db = 0.0;
    for (var i = 0; i < n; i++) {
      final x = a[i] - ma;
      final y = b[i] - mb;
      num += x * y;
      da += x * x;
      db += y * y;
    }
    final den = math.sqrt(da * db);
    return den == 0 ? 0 : num / den;
  }
}
