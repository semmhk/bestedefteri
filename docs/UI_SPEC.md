# UI Spesifikasyonu

Tasarım referansı: `design/Beste Defteri v2.dc.html`
Renkler, tipografi, boşluklar oradan alınacak. Aşağıda ekranların
davranışı ve `core` katmanına nasıl bağlanacakları var.

## Tema

```
Arka plan     #100f0e
Yüzey         #1a1817
Kenarlık      #2a2622
Metin         #f4f1ea
İkincil metin #8b847b
Soluk metin   #5f594f
Vurgu         #ffb224
Vurgu koyu    #1a1200
Font          Archivo (400/600/700)
```

---

## Ekran 1 — Boş / başlangıç

- Ortada 132px yuvarlak kayıt butonu (#ffb224)
- Üstte "Bir melodi mi buldun?" / "Bas ve çal. Gerisini ben yaparım."
- Altta son kayıt özeti (varsa)
- Sağ üstte Gitar / Pad mod anahtarı

## Ekran 2 — Kayıtta

- Canlı dalga formu (mikrofon seviyesinden, `record` amplitude stream)
- Süre sayacı
- "Durdurmak için bas"
- **Analiz burada başlamaz**, kayıt bitince başlar

## Ekran 3 — Kayıt hazır

- Dalga formu önizlemesi + çalma butonu
- Sezilen ton gösterimi (hızlı ön analiz veya "hesaplanıyor")
- Butonlar: **Tabını çıkar** / Baştan kaydet / Sonra bakarım

`Tabını çıkar` → `compute()` içinde `TranscriptionPipeline.run()`.
İşlem sırasında ilerleme göstergesi. **UI thread'i bloklama.**

## Ekran 4 — Tab

```dart
final result = await compute(_analyze, args);
// result.summaryLine   -> "A minör · 84 bpm · 8 ölçü"
// result.sheet         -> ölçülere bölünmüş tab
// result.chordSets     -> akor önerileri
// result.uncertainNoteCount -> "3 nota kontrol edilmeli" ipucu
```

- Üstte akor şeridi (ölçü ölçü), altta 6 telli tab ızgarası
- `TabCell.isUncertain` true olan hücreler soluk/sarı çerçeveli
- Yatay kaydırma, ölçü sınırları belirgin
- Butonlar: Uygun akorları öner / PDF olarak paylaş / Yeni kayıt
- **Düzeltme moduna giriş** (kalem ikonu veya hücreye uzun basma)

## Ekran 5 — DÜZELTME (mockup'ta yok, en kritik)

Bkz. PROJECT.md Bölüm 4. Özet:
- Hücreye dokun → perde girişi (0-15 arası sayı tuşları)
- Notayı yukarı/aşağı yarım ses veya oktav kaydır
- Nota sil / boş hücreye nota ekle
- Değişiklikler anında `Recordings.notesJson`'a yazılır
- Geri al (undo) desteği

## Ekran 6 — Akor önerileri

`result.chordSets` üç set veriyor: Sade / Daha açık / Daha hüzünlü.
Her set için isim, ruh hali ve akor dizisi göster. Seçilen set
tabın üstüne yerleşir.

## Ekran 7 — Pad modu

- Gam ızgarası: `kModes` listesinden gam seç, `ScaleMode.steps` ile
  nota ızgarası üret
- Sütun sayısı, ses aralığı (oktav), pad boyutu ayarları
- Enstrüman ve ses seçimi
- Pad çalarken kayıt alınabilir, kayıtlar listesine `source: 'pad'` olarak düşer

## Ekran 8 — Kayıtlarım

- Gitar ve pad kayıtları bir arada, tarihe göre
- Her satır: başlık, süre, ton, kaynak rozeti, mini dalga formu
- Dokun → detay (çalma + tab + akorlar)

---

## Bağlantı noktaları özeti

| UI ihtiyacı | core karşılığı |
|---|---|
| Analiz çalıştır | `TranscriptionPipeline.run()` |
| Özet satırı | `TranscriptionResult.summaryLine` |
| Tab ızgarası | `TabSheet.measures[].rows[tel][sütun]` |
| Şüpheli nota vurgusu | `TabCell.isUncertain` |
| Akor önerileri | `TranscriptionResult.chordSets` |
| Gam listesi (pad) | `kModes` |
| Akort seçenekleri | `Tuning.all` |
| ASCII tab (paylaş) | `TabRenderer.toAscii()` |
