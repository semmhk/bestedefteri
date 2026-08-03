# Beste Defteri

Gitarda bulduğun melodiyi kaydet, tabını çıkar. Tamamen offline-first, sunucusuz ve gizlilik odaklı gitar besteci defteri.

---

## Özellikler

- **Offline-First Ses Transkripsiyonu**: pYIN algoritması ile mikrofon kaydından (44.1 kHz mono WAV) gitardaki melodiyi doğrudan 6 telli gitar tabına çevirir. Sunucu veya internet bağlantısı gerektirmez.
- **Isolate Tabanlı Arka Plan İşleme**: Ses işleme pipeline'ı (`TranscriptionPipeline.run()`) Flutter UI thread'ini asla bloklamaz, Isolate (`compute()`) üzerinde ilerleme göstergesiyle çalışır.
- **Tab Düzenleme & Düzeltme (Ekran 5)**: Notaya veya hücreye dokunarak perde değiştirme (0-15), yarım ses (+1/-1) ve oktav (+12/-12) kaydırma, nota silme/ekleme, geri al (undo) yığını. Değişiklikler anında `notesJson` formatında veritabanına kaydedilir.
- **Akor Önerileri**: Tona ve melodiye göre 3 farklı ruh halinde (Sade, Daha açık, Daha hüzünlü) uyumlu akor dizilimi önerileri.
- **Pad Modu (Ekran 7)**: Gam kilitli (Majör, Doğal minör, Dorian, Frigyen, Lidyen, vb.) dokunmatik nota pad'leri. Doğrudan cihazda sentezlenmiş ses sesletimi ve pad kaydı desteği.
- **Dışa Aktarma (PDF & MusicXML)**: Tabları yazdırılabilir PDF belgesine dönüştürür ve Guitar Pro / MuseScore ile tam uyumlu MusicXML (`.musicxml`) formatında dışa aktarır.

---

## Çalıştırma & Derleme

> [!IMPORTANT]
> `lib/data/db/app_database.g.dart` veritabanı kodları `.gitignore` içerisindedir. Projeyi klonlayanların derlemeden önce `dart run build_runner build` komutunu çalıştırması **şarttır**.

### Gereksinimler
- Flutter SDK 3.24.0+ (veya üzeri)
- Dart SDK 3.4.0+

### Bağımlılıkları Yükleme
```bash
flutter pub get
```

### Kod Üretimi (ZORUNLU - Drift DB)
```bash
dart run build_runner build --delete-conflicting-outputs
```

### Testleri Çalıştırma
```bash
flutter test
```

### CLI Transkripsiyon Aracı (Tek WAV Analizi)
```bash
dart run tools/wav_to_tab.dart kayit.wav
```

### Tespitçi Kıyaslama & Benchmark
```bash
dart run tools/generate_synthetic_wav.dart test_40s.wav
dart run tools/benchmark.dart test_40s.wav
```

### Uygulamayı Çalıştırma
```bash
flutter run
```

---

## Bilinen Eksikler & Henüz Test Edilmemiş Kısımlar

1. **Monofonik Sınırlaması**: Perde tespiti monofoniktir (tek nota melodiler içindir). Akor çalındığında temel frekans tespiti karışabilir.
2. **Serbest Tempoda BPM**: Rubato veya serbest tempodaki kayıtlarda tempo tespiti sapabilir; bu sebeple tab ekranında manuel BPM girme olanağı sunulmuştur.
3. **Fiziksel Cihaz Mikrofon Testi**: Testler sentetik 40 saniyelik gitar armonikli kayıtlarda ve birim testlerde doğrulanmıştır; fiziksel telefon mikrofonu gürültü ortamlarında kullanıcı tarafı doğruluk kapısı ile ölçülecektir.

---

## Lisans

Proje gizli ve yerel kullanıma özeldir. Sunucu veya bulut bağımlılığı bulunmamaktadır.
