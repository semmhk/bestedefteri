import 'dart:math' as math;

import '../music/note.dart';
import 'guitar.dart';

/// Bir notanın tab üzerindeki yerleşmiş hali.
class TabNote {
  final DetectedNote note;
  final FretPosition position;

  const TabNote(this.note, this.position);
}

/// Yerleşim maliyet ağırlıkları. Kullanıcıya "kolay parmak" /
/// "boş tel sev" gibi seçenekler sunmak istersen bunları oynat.
class ArrangerWeights {
  /// El pozisyonu kayması, perde başına maliyet.
  final double positionMove;

  /// Tel değiştirme maliyeti (tel başına).
  final double stringChange;

  /// Yüksek perdeleri hafif cezalandır — açık pozisyon daha rahat.
  final double highFret;

  /// Boş tel ödülü (negatif maliyet).
  final double openStringBonus;

  /// 4 perdeden büyük sıçramalar için ek ceza katsayısı.
  /// El bir konumda ~4 perde kapsar; bunun ötesi konum değişimi demektir.
  final double bigJumpPenalty;

  const ArrangerWeights({
    this.positionMove = 1.0,
    this.stringChange = 0.35,
    this.highFret = 0.08,
    this.openStringBonus = 0.6,
    this.bigJumpPenalty = 0.5,
  });

  static const kolay = ArrangerWeights();

  /// Tek telde kalmayı seven varyant (slide/legato tarzı).
  static const tekTel = ArrangerWeights(stringChange: 1.2, positionMove: 0.5);
}

/// Notaları gitar klavyesine yerleştirir.
///
/// Aynı nota gitarda 3-4 farklı yerde çalınabildiği için bu bir
/// optimizasyon problemi. Viterbi tarzı dinamik programlama ile
/// toplam "el hareketi" maliyetini minimize eden yol seçiliyor.
///
/// Karmaşıklık: O(nota × aday²). Aday sayısı en fazla 6 olduğu için
/// pratikte doğrusal.
class TabArranger {
  final Tuning tuning;
  final int maxFret;
  final ArrangerWeights weights;

  const TabArranger({
    this.tuning = Tuning.standard,
    this.maxFret = 15,
    this.weights = ArrangerWeights.kolay,
  });

  /// [notes] listesini yerleştirir. Aralık dışı kalan notalar en yakın
  /// oktava taşınır (atılmaz — kullanıcı düzeltme ekranında görür).
  List<TabNote> arrange(List<DetectedNote> notes) {
    if (notes.isEmpty) return const [];

    final candidates = <List<FretPosition>>[];
    final adjusted = <DetectedNote>[];

    for (final n in notes) {
      var midi = n.midi;
      var opts = tuning.positionsFor(midi, maxFret: maxFret);
      // Aralık dışıysa oktav kaydırarak kurtarmayı dene
      var guard = 0;
      while (opts.isEmpty && guard < 4) {
        midi += midi < tuning.lowestMidi ? 12 : -12;
        opts = tuning.positionsFor(midi, maxFret: maxFret);
        guard++;
      }
      if (opts.isEmpty) continue; // gerçekten çalınamıyor
      candidates.add(opts);
      adjusted.add(midi == n.midi ? n : n.copyWith(midi: midi));
    }

    if (candidates.isEmpty) return const [];

    final len = candidates.length;
    final cost = <List<double>>[];
    final back = <List<int>>[];

    // İlk nota
    cost.add(candidates[0].map(_localCost).toList());
    back.add(List.filled(candidates[0].length, -1));

    // İleri geçiş
    for (var i = 1; i < len; i++) {
      final row = <double>[];
      final bk = <int>[];
      for (final cur in candidates[i]) {
        var best = double.infinity;
        var bestIdx = 0;
        for (var k = 0; k < candidates[i - 1].length; k++) {
          final v = cost[i - 1][k] + _transitionCost(candidates[i - 1][k], cur);
          if (v < best) {
            best = v;
            bestIdx = k;
          }
        }
        row.add(best + _localCost(cur));
        bk.add(bestIdx);
      }
      cost.add(row);
      back.add(bk);
    }

    // Geri izleme
    var idx = 0;
    var best = double.infinity;
    for (var k = 0; k < cost[len - 1].length; k++) {
      if (cost[len - 1][k] < best) {
        best = cost[len - 1][k];
        idx = k;
      }
    }

    final out = <TabNote>[];
    for (var i = len - 1; i >= 0; i--) {
      out.add(TabNote(adjusted[i], candidates[i][idx]));
      idx = back[i][idx];
    }
    return out.reversed.toList();
  }

  double _localCost(FretPosition p) {
    if (p.isOpen) return -weights.openStringBonus;
    return weights.highFret * p.fret;
  }

  double _transitionCost(FretPosition a, FretPosition b) {
    var c = weights.stringChange * (a.string - b.string).abs();

    // Boş tel el konumunu bağlamaz, o yüzden konum maliyetine katma
    if (!a.isOpen && !b.isOpen) {
      final jump = (a.fret - b.fret).abs();
      c += weights.positionMove * jump;
      // El bir konumda ~4 perde kapsar; ötesi gerçek konum değişimi
      if (jump > 4) {
        c += weights.bigJumpPenalty * (jump - 4);
      }
    }
    return c;
  }

  /// Yerleşimin toplam maliyeti — iki varyantı kıyaslamak için.
  double totalCost(List<TabNote> arrangement) {
    if (arrangement.isEmpty) return 0;
    var sum = _localCost(arrangement.first.position);
    for (var i = 1; i < arrangement.length; i++) {
      sum += _transitionCost(
              arrangement[i - 1].position, arrangement[i].position) +
          _localCost(arrangement[i].position);
    }
    return sum;
  }

  /// Yerleşimin ortalama perde konumu — "3. pozisyonda çalınıyor" demek için.
  double averagePosition(List<TabNote> arrangement) {
    final fretted = arrangement.where((t) => !t.position.isOpen).toList();
    if (fretted.isEmpty) return 0;
    var sum = 0;
    for (final t in fretted) {
      sum += t.position.fret;
    }
    return sum / fretted.length;
  }

  /// En geniş perde açıklığı — çalınabilirlik göstergesi.
  int maxSpan(List<TabNote> arrangement) {
    final frets =
        arrangement.where((t) => !t.position.isOpen).map((t) => t.position.fret);
    if (frets.isEmpty) return 0;
    return frets.reduce(math.max) - frets.reduce(math.min);
  }
}
