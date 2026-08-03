import 'dart:math' as math;
import 'dart:typed_data';

/// Yerinde (in-place) iteratif Cooley-Tukey radix-2 FFT.
///
/// [re] ve [im] aynı uzunlukta olmalı ve uzunluk 2'nin kuvveti olmalı.
/// [inverse] true ise ters dönüşüm yapılır ve sonuç N'e bölünür.
void fft(Float64List re, Float64List im, {bool inverse = false}) {
  final n = re.length;
  assert(im.length == n, 're ve im aynı uzunlukta olmalı');
  assert(n > 0 && (n & (n - 1)) == 0, 'uzunluk 2^k olmalı');
  if (n == 1) return;

  // Bit-reversal permütasyonu
  var j = 0;
  for (var i = 1; i < n; i++) {
    var bit = n >> 1;
    while (j & bit != 0) {
      j ^= bit;
      bit >>= 1;
    }
    j ^= bit;
    if (i < j) {
      final tr = re[i];
      re[i] = re[j];
      re[j] = tr;
      final ti = im[i];
      im[i] = im[j];
      im[j] = ti;
    }
  }

  // Kelebek (butterfly) aşamaları
  final sign = inverse ? 1.0 : -1.0;
  for (var len = 2; len <= n; len <<= 1) {
    final ang = sign * 2 * math.pi / len;
    final wr = math.cos(ang);
    final wi = math.sin(ang);
    for (var i = 0; i < n; i += len) {
      var cr = 1.0;
      var ci = 0.0;
      final half = len >> 1;
      for (var k = 0; k < half; k++) {
        final ur = re[i + k];
        final ui = im[i + k];
        final vr = re[i + k + half] * cr - im[i + k + half] * ci;
        final vi = re[i + k + half] * ci + im[i + k + half] * cr;
        re[i + k] = ur + vr;
        im[i + k] = ui + vi;
        re[i + k + half] = ur - vr;
        im[i + k + half] = ui - vi;
        final ncr = cr * wr - ci * wi;
        ci = cr * wi + ci * wr;
        cr = ncr;
      }
    }
  }

  if (inverse) {
    for (var i = 0; i < n; i++) {
      re[i] /= n;
      im[i] /= n;
    }
  }
}

/// [n]'den küçük olmayan en küçük 2'nin kuvveti.
int nextPow2(int n) {
  var p = 1;
  while (p < n) {
    p <<= 1;
  }
  return p;
}

/// Gerçel sinyalin genlik spektrumu (0..N/2 arası bin'ler).
/// Onset tespitinde kullanılır.
Float64List magnitudeSpectrum(Float64List frame, {bool hann = true}) {
  final n = nextPow2(frame.length);
  final re = Float64List(n);
  final im = Float64List(n);
  for (var i = 0; i < frame.length; i++) {
    // Onset tespitinde pencereleme İSTENİR (spektral sızıntıyı azaltır).
    // Dikkat: YIN'de pencereleme YAPILMAZ — bkz. yin_fft_detector.dart
    final w = hann
        ? 0.5 - 0.5 * math.cos(2 * math.pi * i / (frame.length - 1))
        : 1.0;
    re[i] = frame[i] * w;
  }
  fft(re, im);
  final half = n ~/ 2;
  final out = Float64List(half);
  for (var i = 0; i < half; i++) {
    out[i] = math.sqrt(re[i] * re[i] + im[i] * im[i]);
  }
  return out;
}
