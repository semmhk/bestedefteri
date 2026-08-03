// WAV dosyasını okuyup ASCII tab basar.
// Flutter'a hiç dokunmadan transcription kalitesini ölçmek için.
//
// Kullanım:
//   dart run tools/wav_to_tab.dart kayit.wav
//   dart run tools/wav_to_tab.dart kayit.wav --tuning=dropd --verbose
//
// BU DOSYA PROJENİN İLK ÇALIŞIR PARÇASI OLMALI.
// UI'a geçmeden önce burada 10-15 gerçek gitar kaydı deneyip
// doğruluğun kabul edilebilir olduğunu görmek şart.

import 'dart:io';

import 'package:beste_defteri/core/audio/wav_reader.dart';
import 'package:beste_defteri/core/tab/guitar.dart';
import 'package:beste_defteri/core/tab/tab_renderer.dart';
import 'package:beste_defteri/core/transcription_pipeline.dart';

void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln('Kullanım: dart run tools/wav_to_tab.dart <dosya.wav> '
        '[--tuning=standart|dropd|yarim] [--verbose]');
    exit(64);
  }

  final path = args.first;
  final verbose = args.contains('--verbose');
  final tuning = _parseTuning(args);

  final file = File(path);
  if (!file.existsSync()) {
    stderr.writeln('Dosya bulunamadı: $path');
    exit(66);
  }

  final sw = Stopwatch()..start();
  final audio = WavReader.parse(file.readAsBytesSync());
  stdout.writeln('Dosya: $path');
  stdout.writeln('Süre: ${audio.duration.toStringAsFixed(2)} sn, '
      '${audio.sampleRate} Hz');
  stdout.writeln('Akort: ${tuning.name}');
  stdout.writeln('');

  final pipeline = TranscriptionPipeline();
  final result = pipeline.run(audio.samples, audio.sampleRate, tuning: tuning);
  sw.stop();

  if (result.isEmpty) {
    stdout.writeln('Nota bulunamadı. Kayıt çok sessiz veya gürültülü olabilir.');
    stdout.writeln('İpucu: silenceRms ve OnsetDetector.sensitivity değerlerini düşür.');
    exit(0);
  }

  stdout.writeln(result.summaryLine);
  stdout.writeln('${result.notes.length} nota, '
      '${result.uncertainNoteCount} tanesi şüpheli');
  stdout.writeln('İşlem süresi: ${sw.elapsedMilliseconds} ms '
      '(${(audio.duration * 1000 / sw.elapsedMilliseconds).toStringAsFixed(1)}x gerçek zaman)');
  stdout.writeln('');

  const renderer = TabRenderer();
  stdout.writeln(renderer.toAscii(result.sheet));

  stdout.writeln('Uygun akorlar:');
  for (final set in result.chordSets) {
    stdout.writeln('  ${set.name.padRight(14)} ${set.names.join(' - ')}'
        '   (${set.mood})');
  }

  if (verbose) {
    stdout.writeln('');
    stdout.writeln('Nota dökümü:');
    for (var i = 0; i < result.notes.length; i++) {
      final n = result.notes[i];
      final pos = i < result.arrangement.length
          ? result.arrangement[i].position.toString()
          : '-';
      final flag = n.confidence < 0.5 ? ' ŞÜPHELİ' : '';
      stdout.writeln('  ${n.toString().padRight(46)} $pos  '
          'güven=${n.confidence.toStringAsFixed(2)} '
          'sapma=${n.centsOff.toStringAsFixed(0)}c$flag');
    }
  }
}

Tuning _parseTuning(List<String> args) {
  for (final a in args) {
    if (!a.startsWith('--tuning=')) continue;
    switch (a.substring(9).toLowerCase()) {
      case 'dropd':
        return Tuning.dropD;
      case 'yarim':
        return Tuning.halfStepDown;
    }
  }
  return Tuning.standard;
}
