// Aynı kayıt(lar) üzerinde perde tespitçilerini kıyaslar.
//
// Kullanım:
//   dart run tools/benchmark.dart kayitlar/*.wav
//   dart run tools/benchmark.dart kayitlar/ --ref=kayitlar/beklenen.txt
//
// Referans dosyası (opsiyonel), her satırda bir kayıt:
//   dosya.wav: E3 G3 B3 A3 G3 E3
// Verilirse nota doğruluğu yüzdesi hesaplanır. Verilmezse yalnızca
// hız, bulunan nota sayısı ve şüpheli nota oranı raporlanır.
//
// AŞAMA 0'IN ÇIKTISI BURADAN GELİR. Sonuçları docs/ACCURACY.md'ye yaz.

import 'dart:io';

import 'package:beste_defteri/core/audio/wav_reader.dart';
import 'package:beste_defteri/core/dsp/pitch_detector.dart';
import 'package:beste_defteri/core/dsp/pyin_detector.dart';
import 'package:beste_defteri/core/dsp/yin_fft_detector.dart';
import 'package:beste_defteri/core/music/note.dart';
import 'package:beste_defteri/core/transcription_pipeline.dart';

const detectors = <PitchDetector>[
  YinFftDetector(),
  PyinDetector(),
  // Basic Pitch (TFLite) veya aubio (FFI) eklendiğinde buraya ekle —
  // PitchDetector'ı implement etmesi yeterli.
];

void main(List<String> args) {
  final files = _collectWavFiles(args);
  if (files.isEmpty) {
    stderr.writeln('Kullanım: dart run tools/benchmark.dart <wav dosyaları veya klasör> '
        '[--ref=beklenen.txt]');
    exit(64);
  }

  final reference = _loadReference(args);

  stdout.writeln('${files.length} kayıt, ${detectors.length} tespitçi');
  stdout.writeln('');

  final totals = <String, List<double>>{};

  for (final file in files) {
    final audio = WavReader.parse(file.readAsBytesSync());
    final expected = reference[_baseName(file.path)];

    stdout.writeln('── ${_baseName(file.path)} '
        '(${audio.duration.toStringAsFixed(1)} sn) ──');

    for (final detector in detectors) {
      final sw = Stopwatch()..start();
      final result = TranscriptionPipeline(pitchDetector: detector)
          .run(audio.samples, audio.sampleRate);
      sw.stop();

      final speed = audio.duration * 1000 / sw.elapsedMilliseconds;
      final uncertainRatio = result.notes.isEmpty
          ? 0.0
          : result.uncertainNoteCount / result.notes.length;

      var line = '  ${detector.name.padRight(10)} '
          '${result.notes.length.toString().padLeft(3)} nota  '
          '${result.tempo.bpm.round().toString().padLeft(3)} bpm  '
          '${result.key.label.padRight(18)} '
          '${sw.elapsedMilliseconds.toString().padLeft(5)} ms '
          '(${speed.toStringAsFixed(1)}x)  '
          'şüpheli %${(uncertainRatio * 100).round()}';

      if (expected != null) {
        final accuracy = _accuracy(result.notes, expected);
        line += '  DOĞRULUK %${(accuracy * 100).toStringAsFixed(1)}';
        totals.putIfAbsent(detector.name, () => []).add(accuracy);
      }
      stdout.writeln(line);
    }
    stdout.writeln('');
  }

  if (totals.isNotEmpty) {
    stdout.writeln('══ ORTALAMA DOĞRULUK ══');
    for (final entry in totals.entries) {
      final avg = entry.value.reduce((a, b) => a + b) / entry.value.length;
      stdout.writeln('  ${entry.key.padRight(10)} '
          '%${(avg * 100).toStringAsFixed(1)}');
    }
    stdout.writeln('');
    stdout.writeln('Geçme kriteri: temiz kayıtlarda >= %85');
  }
}

/// Bulunan notaları beklenen dizilimle hizalar ve doğruluk döndürür.
/// Basit Levenshtein tabanlı hizalama — eksik ve fazla notaları da sayar.
double _accuracy(List<DetectedNote> found, List<int> expected) {
  if (expected.isEmpty) return 0;
  final got = found.map((n) => n.midi).toList();

  // Düzenleme mesafesi (oktav hatasını da yanlış sayar)
  final m = got.length;
  final n = expected.length;
  final dp = List.generate(m + 1, (_) => List<int>.filled(n + 1, 0));
  for (var i = 0; i <= m; i++) {
    dp[i][0] = i;
  }
  for (var j = 0; j <= n; j++) {
    dp[0][j] = j;
  }
  for (var i = 1; i <= m; i++) {
    for (var j = 1; j <= n; j++) {
      final cost = got[i - 1] == expected[j - 1] ? 0 : 1;
      dp[i][j] = [
        dp[i - 1][j] + 1,
        dp[i][j - 1] + 1,
        dp[i - 1][j - 1] + cost,
      ].reduce((a, b) => a < b ? a : b);
    }
  }
  final errors = dp[m][n];
  return ((n - errors) / n).clamp(0.0, 1.0);
}

List<File> _collectWavFiles(List<String> args) {
  final out = <File>[];
  for (final a in args) {
    if (a.startsWith('--')) continue;
    final dir = Directory(a);
    if (dir.existsSync()) {
      out.addAll(dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.toLowerCase().endsWith('.wav')));
      continue;
    }
    final f = File(a);
    if (f.existsSync()) out.add(f);
  }
  out.sort((a, b) => a.path.compareTo(b.path));
  return out;
}

Map<String, List<int>> _loadReference(List<String> args) {
  final arg = args.firstWhere((a) => a.startsWith('--ref='), orElse: () => '');
  if (arg.isEmpty) return {};
  final file = File(arg.substring(6));
  if (!file.existsSync()) {
    stderr.writeln('Referans dosyası bulunamadı: ${file.path}');
    return {};
  }

  final map = <String, List<int>>{};
  for (final line in file.readAsLinesSync()) {
    final trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
    final idx = trimmed.indexOf(':');
    if (idx < 0) continue;
    final name = trimmed.substring(0, idx).trim();
    final notes = trimmed
        .substring(idx + 1)
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .map(_parseNoteName)
        .whereType<int>()
        .toList();
    if (notes.isNotEmpty) map[name] = notes;
  }
  return map;
}

/// "A3", "C#4", "Eb2" -> MIDI numarası.
int? _parseNoteName(String s) {
  final match = RegExp(r'^([A-Ga-g])([#b♯♭]?)(-?\d+)$').firstMatch(s.trim());
  if (match == null) return null;
  const base = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11};
  var pc = base[match.group(1)!.toUpperCase()]!;
  final accidental = match.group(2)!;
  if (accidental == '#' || accidental == '♯') pc += 1;
  if (accidental == 'b' || accidental == '♭') pc -= 1;
  final octave = int.parse(match.group(3)!);
  return (octave + 1) * 12 + pc;
}

String _baseName(String path) => path.split(Platform.pathSeparator).last;
