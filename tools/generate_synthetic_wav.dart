import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

void main(List<String> args) {
  final outputPath = args.isNotEmpty ? args.first : 'test_40s.wav';
  const sampleRate = 44100;
  const durationSeconds = 40.0;
  final totalSamples = (sampleRate * durationSeconds).round();

  // Melodi notaları (Hz cinsinden)
  final freqs = [
    82.41,  // E2
    110.00, // A2
    146.83, // D3
    196.00, // G3
    246.94, // B3
    329.63, // E4
    261.63, // C4
    293.66, // D4
  ];

  final pcmBytes = Uint8List(totalSamples * 2);
  final byteData = ByteData.sublistView(pcmBytes);

  const noteDuration = 0.5; // Her nota 0.5 saniye
  final noteSamples = (sampleRate * noteDuration).round();

  for (var i = 0; i < totalSamples; i++) {
    final noteIdx = (i ~/ noteSamples) % freqs.length;
    final hz = freqs[noteIdx];
    final noteSampleIdx = i % noteSamples;
    final t = noteSampleIdx / sampleRate;

    // Sönümlenme zarfı
    final env = math.exp(-3.0 * t);

    // Harmonikler (Gitar tınısı)
    final val = env * (
      math.sin(2 * math.pi * hz * t) +
      0.5 * math.sin(2 * math.pi * 2 * hz * t) +
      0.3 * math.sin(2 * math.pi * 3 * hz * t)
    ) * 0.4;

    final sampleInt16 = (val.clamp(-1.0, 1.0) * 32767).round();
    byteData.setInt16(i * 2, sampleInt16, Endian.little);
  }

  // RIFF WAV Header
  final wavHeader = Uint8List(44);
  final h = ByteData.sublistView(wavHeader);

  // 'RIFF'
  wavHeader.setRange(0, 4, 'RIFF'.codeUnits);
  h.setUint32(4, 36 + pcmBytes.length, Endian.little);
  // 'WAVE'
  wavHeader.setRange(8, 12, 'WAVE'.codeUnits);
  // 'fmt '
  wavHeader.setRange(12, 16, 'fmt '.codeUnits);
  h.setUint32(16, 16, Endian.little); // Chunk size 16
  h.setUint16(20, 1, Endian.little);  // PCM format
  h.setUint16(22, 1, Endian.little);  // 1 Channel (Mono)
  h.setUint32(24, sampleRate, Endian.little); // Sample rate
  h.setUint32(28, sampleRate * 2, Endian.little); // Byte rate
  h.setUint16(32, 2, Endian.little);  // Block align
  h.setUint16(34, 16, Endian.little); // Bits per sample

  // 'data'
  wavHeader.setRange(36, 40, 'data'.codeUnits);
  h.setUint32(40, pcmBytes.length, Endian.little);

  final builder = BytesBuilder();
  builder.add(wavHeader);
  builder.add(pcmBytes);

  final file = File(outputPath);
  file.writeAsBytesSync(builder.takeBytes());
  print('Sentetik 40 sn WAV üretildi: $outputPath (${file.lengthSync()} bayt)');
}
