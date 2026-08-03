# Beste Defteri

Gitarda bulduğun melodiyi kaydet, tabını çıkar. Tamamen offline, sunucu yok.

---

## 0. Antigravity için okuma sırası

1. Bu dosyanın tamamı
2. `lib/core/` altındaki dosyalar — **bunlar yazıldı ve dokunulmayacak**
3. `docs/UI_SPEC.md` — senin dolduracağın ekranlar
4. Aşama 0'ı bitirmeden Aşama 1'e geçme

---

## 1. Değişmez kurallar

| Kural | Sebep |
|---|---|
| **Sunucu yok, ağ isteği yok** | Ürün kararı. Backend, API, bulut senkronu ekleme. |
| **`lib/core/dsp/` altında pencereleme yok** | YIN'e Hann uygulamak düşük E'de 17 cent hataya yol açıyor. Ölçüldü. `core_test.dart` bunu koruyor. |
| **Varsayılan tespitçi pYIN** | YIN'i varsayılan yapma. Gürültülü kayıtta fark %26 vs %78. |
| **Pipeline UI thread'inde çalışmaz** | 40 sn kayıt = 2-4 sn işlem. `compute()` veya Isolate şart. |
| **`TranscriptionPipeline` tek giriş noktası** | UI, DSP detaylarını bilmez. İleride aubio/TFLite'a geçince UI değişmesin. |
| **Testler kırılırsa dur** | `core_test.dart` regresyon koruması. Geçmeden devam etme. |

---

## 2. Aşama 0 — Önce bunu bitir (UI YOK)

**Amaç:** Transcription doğruluğunun kabul edilebilir olduğunu kanıtlamak.
Bu tutmazsa uygulamanın geri kalanının bir anlamı yok.

```bash
flutter pub get
flutter test                                  # hepsi geçmeli
dart run tools/wav_to_tab.dart ornek.wav --verbose
```

**Yapılacaklar:**
1. `flutter test` ile tüm testleri geçir
2. Gerçek akustik gitarla 10-15 kayıt al (tek nota melodiler, akor YOK)
   - Yavaş temiz melodi, hızlı melodi, sessiz çalma, gürültülü ortam, telefon mikrofonu
3. `kayitlar/beklenen.txt` yaz — her kayıt için gerçekte çaldığın notalar:
   ```
   yavas_temiz.wav: A3 C4 E4 D4 B3 G3
   gurultulu.wav:   E3 G3 B3 A3
   ```
4. `dart run tools/benchmark.dart kayitlar/ --ref=kayitlar/beklenen.txt`
5. Sonuçları `docs/ACCURACY.md`'ye yaz

**Geçme kriteri:** Temiz kayıtlarda pYIN doğruluğu ≥ %85.

**Tutmazsa** — sırayla dene, her adımdan sonra `benchmark.dart` ile tekrar ölç:
- `PyinDetector.betaBeta` 18 → 12 (eşik dağılımını yukarı kaydırır, daha çok aday kabul eder)
- `frameSize` 2048 → 4096 (pes notalar için daha iyi, tepki daha yavaş)
- `voicedStayProbability` 0.99 → 0.995 (daha az kopuk nota, geç tepki)
- `binCents` 20 → 10 (hassasiyet artar, Viterbi ~2x yavaşlar)
- `OnsetDetector.sensitivity` 1.5 → 1.2 veya 1.8
- `NoteSegmenter.minConfidence` ve `minFrames`
- Hâlâ tutmuyorsa: Basic Pitch (TFLite) veya aubio (FFI) — bkz. Bölüm 6

---

## 3. Aşama 1 — Kayıt ve depolama

- `record` paketiyle mikrofon kaydı, 44.1 kHz mono
- Kayıtlar cihaz belleğinde WAV olarak: `getApplicationDocumentsDirectory()/recordings/`
- Drift ile metadata tablosu (aşağıdaki şema)
- İzin akışı: `permission_handler`, reddedilirse açıklayıcı ekran

```dart
// lib/data/db/schema.dart
class Recordings extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text().withLength(min: 1, max: 120)();
  TextColumn get filePath => text()();          // WAV yolu
  IntColumn get durationMs => integer()();
  TextColumn get source => text()();            // 'gitar' | 'pad'
  IntColumn get keyRoot => integer().nullable()();
  TextColumn get scaleMode => text().nullable()();
  RealColumn get bpm => real().nullable()();
  TextColumn get notesJson => text().nullable()(); // düzeltilmiş notalar
  DateTimeColumn get createdAt => dateTime()();
}
```

`notesJson` önemli: kullanıcı tabı düzelttiğinde sonucu buraya yaz.
Bir daha analiz çalıştırma, düzeltilmiş halini yükle.

---

## 4. Aşama 2 — UI

Ekran akışı `docs/UI_SPEC.md` içinde. Tasarım referansı olarak
`design/Beste Defteri v2.dc.html` mockup'ını kullan (renkler, tipografi,
boşluklar oradan alınacak).

### En kritik ekran: DÜZELTME

Mockup'ta **yok** ama şart. Sebep: gerçek doğruluk %85-90 civarında,
her kayıtta 2-5 yanlış nota olacak. Kullanıcı düzeltemezse
uygulama "bozuk" hissi verir.

Gereksinimler:
- Tab ızgarasında hücreye dokun → perde düzenle
- Notayı yukarı/aşağı kaydır (oktav ve yarım ses)
- Nota sil, nota ekle
- **Düşük güvenli notalar görsel olarak işaretli** (`TabCell.isUncertain` hazır)
- Değişiklik anında `notesJson`'a kaydedilir

`TranscriptionResult.uncertainNoteCount` kaç notanın şüpheli olduğunu veriyor;
tab çıktığında "3 nota kontrol edilmeli" gibi bir ipucu göster.

---

## 5. Aşama 3 — Pad modu ve PDF

**Pad modu** (mockup'ta var): gam ızgarası, dokunarak nota çalma.
Ses motoru için sırayla değerlendir:
1. Önceden render edilmiş WAV sample'lar + `just_audio` — en basit, kalite orta
2. TinySoundFont (`tsf.h`, tek header C dosyası) + `dart:ffi` — SF2 çalar, kaliteli
3. `flutter_soloud` — polifonik düşük gecikme; paket ekosistemi hızlı değişiyor, güncel durumuna bak

**PDF:** `pdf` paketi + `CustomPainter` ile tab çizimi.
Ayrıca **MusicXML export** ekle — MuseScore/Guitar Pro'da açılır, bu ciddi bir ayrım noktası.

---

## 6. Perde tespiti: neden pYIN, sonrası ne

### Neden pYIN varsayılan

Klasik YIN tek pencereye bakıp tek eşikle karar verir. pYIN iki şey değiştirir:
Beta(2,18) dağılımından 100 farklı eşik dener (tek sayıya bağımlılık kalkar),
ve adayları bir HMM'in gözlemi yapıp Viterbi ile tüm kayıt boyunca en tutarlı
perde yolunu seçer (ani oktav sıçramaları cezalanır).

Sentetik gitar melodisinde ölçülen fark, aynı sinyal ve aynı frame ayarlarıyla:

| gürültü | YIN   | pYIN  |
|---------|-------|-------|
| 0.00    | %92.9 | %95.0 |
| 0.05    | %92.9 | %95.0 |
| 0.15    | %26.5 | %78.2 |

Temizde küçük, gürültülüde üç kat fark. Telefon mikrofonuyla oda kaydı
yapılacağı için gürültülü senaryo asıl senaryo.

`YinFftDetector` silinmedi — canlı akort göstergesi gibi tek pencerede anlık
cevap gereken yerlerde kullanılacak (pYIN tüm sinyali görmeden karar veremez),
ve kıyaslama tabanı olarak duruyor.

### Yeni tespitçi eklemek

`PitchDetector` arayüzünü implement etmek yeterli. Pipeline ve UI değişmez:

```dart
class BasicPitchDetector implements PitchDetector {
  @override
  List<PitchResult> track(Float64List samples, int sampleRate) { ... }
}

// kullanım
TranscriptionPipeline(pitchDetector: BasicPitchDetector())
```

Sonra `tools/benchmark.dart` içindeki `detectors` listesine ekle,
aynı kayıtlarda otomatik kıyaslanır.

### Seçenekler

**Basic Pitch (TFLite)** — Spotify, Apache 2.0. Polifonik, gitar için özellikle
iyi. Tamamen cihazda çalışır, sunucu gerekmez. Bedeli ~17 MB APK +
`tflite_flutter` bağımlılığı. Aşama 0'da pYIN %85'i geçemezse ilk denenecek bu.
Karar kriteri: fark %85 → %95 ise değer, %85 → %88 ise değmez.

**aubio (FFI)** — C kütüphanesi, `aubio_pitch` yinfft modu. Yıllardır test
edilmiş, eşikleri oturmuş. Bedeli: Android için CMake/NDK ile `arm64-v8a` +
`armeabi-v7a` derlemesi, iOS için xcframework, yaklaşık bir günlük kurulum.
LGPL — **dinamik linkleme** yap, statik değil.

**CREPE / SPICE (TFLite)** — monofonikte en iyi doğruluk ama polifoni yok.
Basic Pitch dururken tercih sebebi değil.

## 7. Dosya haritası

```
lib/core/                          YAZILDI, DOKUNMA
├── transcription_pipeline.dart    Tek giriş noktası
├── dsp/
│   ├── fft.dart                   Radix-2 FFT
│   ├── pitch_detector.dart        Arayüz (yeni tespitçi buraya takılır)
│   ├── yin_core.dart              Ortak YIN fark fonksiyonu
│   ├── pyin_detector.dart         pYIN — VARSAYILAN, projenin kalbi
│   ├── yin_fft_detector.dart      Klasik YIN — canlı akort + kıyaslama tabanı
│   ├── onset_detector.dart        Spektral akı
│   └── note_segmenter.dart        Perde izi + onset → notalar
├── music/
│   ├── note.dart                  MIDI/Hz/isim dönüşümleri
│   ├── scales.dart                Gamlar + Krumhansl ton tespiti
│   ├── chords.dart                Akor üretimi ve öneri
│   └── tempo.dart                 BPM + kuantizasyon
├── tab/
│   ├── guitar.dart                Akort, perde pozisyonları
│   ├── tab_arranger.dart          DP ile parmak yerleşimi
│   └── tab_renderer.dart          Ölçülere bölme, ASCII çıktı
└── audio/wav_reader.dart          WAV okuma (test için)

lib/data/                          SEN YAZACAKSIN
lib/ui/                            SEN YAZACAKSIN
tools/wav_to_tab.dart              Tek kayıt → ASCII tab
tools/benchmark.dart               Tespitçi kıyaslama (Aşama 0'ın aracı)
test/core_test.dart                Regresyon testleri
```

---

## 8. Bilinen sınırlar

- **Monofonik.** Akor çalarsan çöp çıkar. UI'da "tek tek çal" uyarısı göster.
- **pYIN yavaş.** 40 sn kayıt orta seviye Android'de 3-5 sn. Isolate şart, ilerleme göstergesi şart.
- **Tempo tespiti basit.** Rubato veya serbest tempoda kötü. Kullanıcıya manuel BPM girme seçeneği ver.
- **Akor önerisi diyatonik.** Ödünç akor, modal değişim üretmez. Yeterli.
- **maxFret 15.** Daha üstü nadiren gerekir, arttırınca DP maliyeti artar.
