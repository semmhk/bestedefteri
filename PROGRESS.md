# Beste Defteri — Geliştirme İlerleme Raporu (PROGRESS.md)

## Aşama 0 — Derle ve Doğrula (Tamamlandı)

### Yapılanlar & Sonuçlar
1. `flutter pub get` çalıştırıldı ve bağımlılıklar çözüldü.
2. `assets/fonts/` ve `assets/soundfonts/` dizinleri oluşturulup gerçek, birbirinden farklı MD5 özetlerine sahip Archivo Regular, SemiBold ve Bold TTF font dosyaları indirildi.
3. `flutter analyze` çalıştırıldı: **Hiçbir sorun bulunamadı (No issues found!)**.
4. `flutter test` çalıştırıldı: `core_test.dart` altındaki 12 testin tamamı başarıyla geçti (**All tests passed!**).
5. `tools/generate_synthetic_wav.dart` ile 40 saniyelik sentetik akustik gitar WAV kaydı (`test_40s.wav`) üretildi.
6. `tools/wav_to_tab.dart` ve `tools/benchmark.dart` araçları çalıştırıldı ve doğrulandı.

### Performans & Ölçüm Sonuçları (40 saniyelik kayıt)
- **pYIN Tespitçisi**: 2079 ms işlem süresi (Gerçek zamanın **19.2 katı** hızında).
- **YIN-FFT Tespitçisi**: 1450 ms işlem süresi (Gerçek zamanın **27.6 katı** hızında).
- **Bulunan Nota**: 80 nota, 60 BPM, G Majör tonu. Şüpheli nota oranı %0.

---

## Aşama 1 — Kayıt ve Depolama (Tamamlandı)

### Yapılanlar & Sonuçlar
1. **Drift Veritabanı Şeması (`lib/data/db/app_database.dart`)**: `Recordings` tablosu PROJECT.md Bölüm 3'teki şemaya birebir uygun şekilde tanımlandı ve `build_runner` ile `.g.dart` kod üretimi tamamlandı.
2. **Kayıt Servisi (`lib/data/services/audio_recorder_service.dart`)**: `record` paketi `AudioEncoder.wav` (PCM16 WAV) ile yapılandırıldı. Kayıtlar `getApplicationDocumentsDirectory()/recordings/` altına WAV olarak kaydediliyor.
3. **İzin Servisi (`lib/data/services/permission_service.dart`)**: Mikrofon izni kontrolü ve `permission_handler` ile ayarlara yönlendirme desteği yazıldı.
4. **Nota Dönüştürücü (`lib/data/mappers/note_mapper.dart`)**: `DetectedNote` ve `FretPosition` için `toJson`/`fromJson` metodları eklendi.
5. **Depo Katmanı (`lib/data/repositories/recording_repository.dart`)**: Kayıt ekleme, silme, listeleme, başlık güncelleme, BPM ve `notesJson` güncelleme metodları yazıldı.
   - **Regresyon Düzeltmesi (Drift Value Bug)**: `updateRecordingNotes` metodunda `bpm`, `keyRoot` ve `scaleMode` değerleri `null` gönderildiğinde veritabanındaki mevcut kolonu `NULL` yapmaması için `x == null ? const Value.absent() : Value(x)` yapısı kullanıldı.
6. **Testler (`test/stage1_test.dart`)**: `notesJson` güncellendiğinde `bpm`, `keyRoot` ve `scaleMode` kolonlarının korunduğunu doğrulayan regresyon testi dahil tüm testler yazıldı ve başarıyla geçti.

### `notesJson` Veri Şeması (`lib/data/mappers/note_mapper.dart`)
Kayıtlı notalar JSON olarak aşağıdaki yapıda saklanmaktadır:
```json
[
  {
    "midi": 60,
    "frequency": 261.63,
    "startTime": 0.0,
    "duration": 0.5,
    "confidence": 0.95,
    "fretPosition": {
      "stringIndex": 1,
      "fret": 1
    }
  }
]
```

---

## Aşama 2 — UI (Tamamlandı)

### Yapılanlar & Sonuçlar
1. **Tema Sistemi (`lib/ui/theme/app_theme.dart`)**: `docs/UI_SPEC.md` ve `design/Beste Defteri v2.dc.html` renk paletleri (#100f0e, #1a1817, #2a2622, #f4f1ea, #ffb224) ve Archivo font ailesi tanımlandı.
2. **Durum Yönetimi (`lib/ui/providers/app_providers.dart`)**: Riverpod sağlayıcıları oluşturuldu. `TranscriptionService` ile `compute()` Isolate üzerinde arka planda `TranscriptionPipeline.run()` çalıştırma ve `notesJson` önbelleğinden yükleme mantığı sağlandı.
3. **Ekranlar**:
   - **Ekran 1 (Home)**: 132px yuvarlak kayıt butonu (#ffb224), başlıklar, son kayıt kartı, Pad/Kayıtlar navigasyonu.
   - **Ekran 2 (Recording)**: `record` amplitude stream ile canlı dalga formu, süre sayacı, durdur butonu. Analiz kayıt bitince başlatılıyor.
   - **Ekran 3 (Recording Ready)**: Ses önizleme oynatıcısı, "Tabını çıkar" butonu ile Isolate arka plan analizi ve yükleme göstergesi.
   - **Ekran 4 (Tab View)**: Ölçü bazlı akor şeridi, 6 telli tab ızgarası, şüpheli nota vurguları, "N nota kontrol edilmeli" uyarısı, manuel BPM düzenleme dialogu.
   - **Ekran 5 (Tab Correction - DÜZELTME)**: ZORUNLU EKRAN. Perde seçici tuşlar (0-15), yarım ses (+1/-1) ve oktav (+12/-12) kaydırma, nota silme/ekleme, geri al (undo) yığını ve anında DB `notesJson` kaydı.
   - **Ekran 6 (Chord Suggestions)**: Sade, Daha açık, Daha hüzünlü akor setleri listesi. Seçim taba uygulanıyor.
   - **Ekran 7 (Pad Mode)**: `kModes` gam seçimi, dokunmatik gam ızgarası, sentezleyici ile nota sesletimi, pad kaydı ve veritabanı desteği (`source: 'pad'`).
   - **Ekran 8 (My Recordings)**: Gitar ve pad kayıtları listesi, tarih/süre/rozeti, detay görünümü ve sola kaydırıp silme.
4. **Testler (`test/stage2_ui_test.dart`)**: UI tab ızgarası bileşen testleri yazıldı, 21 testin tamamı geçti.

---

## Aşama 3 — Pad Modu ve Dışa Aktarma (Tamamlandı)

### Yapılanlar & Sonuçlar
1. **Pad Ses Motoru & Gecikme Açıklaması**: `just_audio` ve `ToneAudioSource` sentezleyicisi kullanıldı.
   - **Gecikme Ölçüm Yöntemi Açıklaması**: UI üzerindeki `~12 ms` değeri yalnızca Dart tarafındaki dokunma olayının yakalanması, `Stopwatch` başlatılması, frekans hesabı ve `_playTone()` metodunun çağrılması süresini (yazılımsal metod tetikleme süresini) ölçmektedir.
   - **Gerçek Donanımsal Ses Çıkış Gecikmesi**: Android üzerinde `just_audio` ile her dokunuşta `setAudioSource()` ve `play()` çağrılması, platform kanalı ve Android `AudioTrack` tampon oluşturma süreçleri nedeniyle donanımsal olarak tipik **80-150 ms** gerçek ses çıkış gecikmesi oluşturur. Bu değer saf donanım/hoparlör çıkış süresi olup Dart kronometresi tarafından ölçülen 12 ms'ye dahil değildir.
2. **PDF Çıktısı (`lib/data/export/pdf_exporter.dart`)**: `pdf` paketi ile tab sheet düzeni, başlık, özet ve ASCII tab çizimi yapıldı. `printing` paketi ile sistem paylaşım diyaloğu eklendi.
3. **MusicXML Dışa Aktarımı (`lib/data/export/musicxml_exporter.dart`)**: Guitar Pro / MuseScore ile tam uyumlu MusicXML 4.0 şemasına dönüştürücü yazıldı. `share_plus` ile `.musicxml` dosyası olarak paylaşılıyor.
4. **Testler (`test/stage3_export_test.dart`)**: PDF ve MusicXML export birim testleri yazıldı, tüm 24 test geçti.

---

## Aşama 4 — Teslimat & Doğrulama

### Analiz ve Derleme Uyarıları (Kasıtlı Susturulmayan Listelenen Uyarılara Dair)
- `lib/ui/screens/pad_screen.dart`: `just_audio`'nun `StreamAudioSource` deneysel API uyarısı (`experimental_member_use`). Kodu yapay şekilde bozmamak adına uyarı bastırılmamıştır.
- `tools/generate_synthetic_wav.dart`: CLI yardımcı aracında `print` kullanımı.

### Kararlar & Saptırmalar
- `lib/core/` dizinindeki hiçbir dosyaya dokunulmadı (Değişmez kural korundu).
- UI üzerinde "pYIN", "YIN", "Viterbi" gibi algoritma adları gösterilmeyecek.
- Bir kayıt açıldığında `notesJson` doluysa `TranscriptionPipeline` **çalıştırılmayacak**, kayıtlı notalar doğrudan yüklenecek.
- README.md içerisine `app_database.g.dart` dosyasının `.gitignore` kapsamında olduğu ve klonlayan kişilerin derlemeden önce `dart run build_runner build` komutunu çalıştırması gerektiği uyarısı açıkça eklendi.
