import 'dart:typed_data';

class AudioBuffer {
  final Float64List samples; // mono, -1.0 .. 1.0
  final int sampleRate;

  const AudioBuffer(this.samples, this.sampleRate);

  double get duration => samples.length / sampleRate;
}

/// Basit WAV (RIFF/PCM) okuyucu. 16 ve 24 bit tamsayı, 32 bit float destekli.
/// Çok kanallıysa mono'ya indirger.
///
/// Bu yalnızca test ve içe aktarma için. Uygulamada mikrofon zaten
/// ham PCM veriyor, dosya okumaya gerek kalmıyor.
class WavReader {
  static AudioBuffer parse(Uint8List bytes) {
    final data = ByteData.sublistView(bytes);

    if (bytes.length < 12) {
      throw const FormatException('Dosya çok kısa');
    }
    if (_tag(bytes, 0) != 'RIFF' || _tag(bytes, 8) != 'WAVE') {
      throw const FormatException('Geçerli bir WAV dosyası değil');
    }

    var offset = 12;
    int? channels;
    int? sampleRate;
    int? bitsPerSample;
    int audioFormat = 1;
    Uint8List? pcm;

    while (offset + 8 <= bytes.length) {
      final id = _tag(bytes, offset);
      final size = data.getUint32(offset + 4, Endian.little);
      final body = offset + 8;

      if (id == 'fmt ') {
        audioFormat = data.getUint16(body, Endian.little);
        channels = data.getUint16(body + 2, Endian.little);
        sampleRate = data.getUint32(body + 4, Endian.little);
        bitsPerSample = data.getUint16(body + 14, Endian.little);
      } else if (id == 'data') {
        final end = (body + size).clamp(0, bytes.length);
        pcm = bytes.sublist(body, end);
      }
      offset = body + size + (size.isOdd ? 1 : 0);
    }

    if (channels == null || sampleRate == null || bitsPerSample == null) {
      throw const FormatException('fmt bölümü eksik');
    }
    if (pcm == null) {
      throw const FormatException('data bölümü eksik');
    }

    final bytesPerSample = bitsPerSample ~/ 8;
    final frameCount = pcm.length ~/ (bytesPerSample * channels);
    final out = Float64List(frameCount);
    final view = ByteData.sublistView(pcm);

    for (var i = 0; i < frameCount; i++) {
      var sum = 0.0;
      for (var ch = 0; ch < channels; ch++) {
        final p = (i * channels + ch) * bytesPerSample;
        sum += _readSample(view, p, bitsPerSample, audioFormat);
      }
      out[i] = sum / channels;
    }

    return AudioBuffer(out, sampleRate);
  }

  static double _readSample(ByteData d, int p, int bits, int format) {
    if (format == 3) {
      // IEEE float
      if (bits == 32) return d.getFloat32(p, Endian.little);
      if (bits == 64) return d.getFloat64(p, Endian.little);
    }
    switch (bits) {
      case 8:
        return (d.getUint8(p) - 128) / 128.0;
      case 16:
        return d.getInt16(p, Endian.little) / 32768.0;
      case 24:
        final b0 = d.getUint8(p);
        final b1 = d.getUint8(p + 1);
        final b2 = d.getInt8(p + 2);
        return ((b2 << 16) | (b1 << 8) | b0) / 8388608.0;
      case 32:
        return d.getInt32(p, Endian.little) / 2147483648.0;
      default:
        throw FormatException('Desteklenmeyen bit derinliği: $bits');
    }
  }

  static String _tag(Uint8List b, int offset) =>
      String.fromCharCodes(b.sublist(offset, offset + 4));
}
