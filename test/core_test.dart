import 'dart:math' as math;
import 'dart:typed_data';

import 'package:beste_defteri/core/dsp/pitch_detector.dart';
import 'package:beste_defteri/core/dsp/pyin_detector.dart';
import 'package:beste_defteri/core/dsp/yin_fft_detector.dart';
import 'package:beste_defteri/core/music/note.dart';
import 'package:beste_defteri/core/music/scales.dart';
import 'package:beste_defteri/core/tab/guitar.dart';
import 'package:beste_defteri/core/tab/tab_arranger.dart';
import 'package:flutter_test/flutter_test.dart';

/// Harmonikli sentetik test tonu — gitar tınısına yakın.
Float64List tone(double hz, int n, int sampleRate) {
  final out = Float64List(n);
  for (var i = 0; i < n; i++) {
    final t = i / sampleRate;
    out[i] = math.sin(2 * math.pi * hz * t) +
        0.5 * math.sin(2 * math.pi * 2 * hz * t) +
        0.3 * math.sin(2 * math.pi * 3 * hz * t);
  }
  return out;
}

void main() {
  group('YinFftDetector', () {
    const detector = YinFftDetector();
    const sr = 44100;

    test('gitar aralığındaki tüm boş telleri 5 cent altında bulur', () {
      // E2 A2 D3 G3 B3 E4
      final targets = [82.41, 110.00, 146.83, 196.00, 246.94, 329.63];
      for (final hz in targets) {
        final result = detector.analyze(tone(hz, 2048, sr), sr);
        expect(result.isVoiced, isTrue, reason: '$hz Hz bulunamadı');
        final cents = centsBetween(result.frequency, hz).abs();
        expect(cents, lessThan(5.0),
            reason: '$hz Hz için sapma ${cents.toStringAsFixed(2)} cent');
      }
    });

    test('sessizlikte perde bildirmez', () {
      final silence = Float64List(2048);
      expect(detector.analyze(silence, sr).isVoiced, isFalse);
    });

    test('beyaz gürültüde düşük güven verir', () {
      final rng = math.Random(42);
      final noise = Float64List(2048);
      for (var i = 0; i < noise.length; i++) {
        noise[i] = rng.nextDouble() * 2 - 1;
      }
      final r = detector.analyze(noise, sr);
      expect(r.confidence, lessThan(0.6));
    });

    test('pencereleme uygulanmadığını doğrular (regresyon testi)', () {
      // Bu test kasıtlı. Biri gelip YIN'e Hann eklerse düşük E'de
      // sapma 15 cent üstüne çıkar ve bu test kırılır.
      final r = detector.analyze(tone(82.41, 2048, sr), sr);
      expect(centsBetween(r.frequency, 82.41).abs(), lessThan(2.0));
    });
  });

  group('TabArranger', () {
    const arranger = TabArranger();

    DetectedNote n(int midi, double start) => DetectedNote(
          midi: midi,
          frequency: midiToFrequency(midi),
          startTime: start,
          duration: 0.25,
          confidence: 0.9,
        );

    test('boş telleri tercih eder', () {
      // E2 A2 D3 G3 B3 E4 — hepsi boş tel olarak çalınabilir
      final notes = [40, 45, 50, 55, 59, 64]
          .asMap()
          .entries
          .map((e) => n(e.value, e.key * 0.25))
          .toList();
      final out = arranger.arrange(notes);
      expect(out.length, 6);
      for (final t in out) {
        expect(t.position.isOpen, isTrue,
            reason: '${t.note.name} boş tel olarak çalınmalıydı');
      }
    });

    test('el pozisyonunu dar tutar', () {
      // A minör melodi: A3 B3 C4 D4 E4
      final notes = [57, 59, 60, 62, 64]
          .asMap()
          .entries
          .map((e) => n(e.value, e.key * 0.25))
          .toList();
      final out = arranger.arrange(notes);
      expect(arranger.maxSpan(out), lessThanOrEqualTo(4),
          reason: 'açıklık el kapasitesini aşmamalı');
    });

    test('aralık dışı notayı oktav kaydırarak kurtarır', () {
      // C1 = 24, gitarın çok altında
      final out = arranger.arrange([n(24, 0)]);
      expect(out, isNotEmpty);
      expect(out.first.note.midi % 12, 0, reason: 'nota sınıfı korunmalı');
    });

    test('boş listede çökmez', () {
      expect(arranger.arrange([]), isEmpty);
    });
  });

  group('KeyDetector', () {
    const detector = KeyDetector();

    DetectedNote n(int midi, double dur) => DetectedNote(
          midi: midi,
          frequency: midiToFrequency(midi),
          startTime: 0,
          duration: dur,
          confidence: 1.0,
        );

    test('A minör melodiyi A kökünde bulur', () {
      // A B C D E F G A — doğal minör
      final notes = [57, 59, 60, 62, 64, 65, 67, 69]
          .map((m) => n(m, m == 57 || m == 69 ? 1.0 : 0.5))
          .toList();
      final key = detector.detect(notes);
      expect(key.root, 9, reason: 'kök A (9) olmalı, bulunan ${key.label}');
    });

    test('C majör melodiyi C kökünde bulur', () {
      final notes = [60, 62, 64, 65, 67, 69, 71, 72]
          .map((m) => n(m, m == 60 || m == 72 ? 1.0 : 0.5))
          .toList();
      final key = detector.detect(notes);
      expect(key.root, 0);
      expect(key.mode.key, 'maj');
    });

    test('boş listede çökmez', () {
      expect(detector.detect([]).confidence, 0);
    });
  });

  group('Tuning', () {
    test('standart akortta A4 için birden çok pozisyon bulur', () {
      final positions = Tuning.standard.positionsFor(69); // A4
      expect(positions.length, greaterThanOrEqualTo(3));
    });

    test('aralık dışı nota boş liste döndürür', () {
      expect(Tuning.standard.positionsFor(20), isEmpty);
    });
  });

  group('PyinDetector', () {
    const detector = PyinDetector();
    const sr = 44100;

    /// Ardışık notalardan sinyal üretir.
    Float64List melody(List<double> freqs, double each, int sampleRate) {
      final perNote = (each * sampleRate).round();
      final out = Float64List(perNote * freqs.length);
      var w = 0;
      for (final hz in freqs) {
        for (var i = 0; i < perNote; i++) {
          final t = i / sampleRate;
          final env = math.exp(-3 * t);
          out[w++] = env *
              (math.sin(2 * math.pi * hz * t) +
                  0.8 * math.sin(2 * math.pi * 2 * hz * t) +
                  0.6 * math.sin(2 * math.pi * 3 * hz * t));
        }
      }
      return out;
    }

    test('temiz melodide notaları doğru izler', () {
      final freqs = [220.0, 261.63, 329.63, 246.94];
      final sig = melody(freqs, 0.4, sr);
      final track = detector.track(sig, sr);

      expect(track, isNotEmpty);
      final voiced = track.where((p) => p.isVoiced).length;
      expect(voiced / track.length, greaterThan(0.6),
          reason: 'pencerelerin çoğu sesli olmalı');

      // Her notanın ortasındaki pencereyi kontrol et
      final framesPerNote = (0.4 * sr / detector.hopSize).round();
      for (var i = 0; i < freqs.length; i++) {
        final idx = i * framesPerNote + framesPerNote ~/ 2;
        if (idx >= track.length) break;
        final p = track[idx];
        expect(p.isVoiced, isTrue, reason: 'nota $i sesli olmalı');
        expect(centsBetween(p.frequency, freqs[i]).abs(), lessThan(50),
            reason: 'nota $i sapması yüksek: '
                '\${p.frequency.toStringAsFixed(1)} Hz');
      }
    });

    test('gürültüde YIN\'den daha kararlı', () {
      final rng = math.Random(11);
      final clean = melody([220.0, 293.66, 220.0], 0.4, sr);
      final noisy = Float64List(clean.length);
      for (var i = 0; i < clean.length; i++) {
        noisy[i] = clean[i] + (rng.nextDouble() * 2 - 1) * 0.35;
      }

      int jumps(List<PitchResult> track) {
        var count = 0;
        for (var i = 1; i < track.length; i++) {
          if (!track[i].isVoiced || !track[i - 1].isVoiced) continue;
          final delta =
              centsBetween(track[i].frequency, track[i - 1].frequency).abs();
          if (delta > 600) count++; // yarım oktavdan büyük ani sıçrama
        }
        return count;
      }

      final pyinJumps = jumps(detector.track(noisy, sr));
      final yinJumps = jumps(const YinFftDetector().track(noisy, sr));

      expect(pyinJumps, lessThanOrEqualTo(yinJumps),
          reason: 'pYIN daha az sahte sıçrama yapmalı '
              '(pYIN=\$pyinJumps, YIN=\$yinJumps)');
    });

    test('sessizlikte sesli pencere üretmez', () {
      final silence = Float64List(sr); // 1 sn sessizlik
      final track = detector.track(silence, sr);
      expect(track.where((p) => p.isVoiced), isEmpty);
    });

    test('çok kısa sinyalde çökmez', () {
      expect(detector.track(Float64List(100), sr), isEmpty);
    });
  });

}
