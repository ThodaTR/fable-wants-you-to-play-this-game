# İlk Kez — plan

Kaynak: `spec.md`. Tasarım 2026-12-06'da yazıldı; aşağıdakiler yapım görevleridir.

| # | Görev | EFOR | Mod | Durum |
|---|---|---|---|---|
| 1 | Godot projesi iskeleti: üç sahne (Sayfa, Görev, Defter), gömülü yazı tipi, kâğıt/mürekkep teması, kontur↔dolu shader'ı | 🟢 | 🤖 | ✅ 2026-12-07: Lora (MSDF), `src/render/`; içi boş/dolu ayrımı ve Türkçe harfler ekran görüntüsünde doğrulandı |
| 2 | Defter veri modeli (JSON, `user://`), yaşanmış şeyler kümesi, yasak kelime eşlemesi (Türkçe kök) + birim testleri | 🟢 | 🤖 | ✅ 2026-12-07: `src/core/` altı modül, `tests/` |
| 3 | Kaligram çizici (eğri boyunca harf) + dört hazır biçim; "ben" yürüyüşü ve ayak izi; on iki tohum biçiminin eğrileri | 🟡 | 🤖 | ✅ 2026-12-07: merdiven ayrı basamaklar, kontur koyulaştı, ışık köşeden yayılıyor; yürüme ve ayak izi kendi kendine oynatma aracıyla doğrulandı |
| 4 | Tohum defter: on iki şey, Fable'ın on iki satırı, görev cümleleri, şeye özel yasak kökler, kaligram eğrileri (ana oturum yazar) | 🟢 | 📝 | ✅ 2026-12-07: `data/tohum-defter.md` + `data/tohum.defter` + `data/hazir-sifatlar.txt` |
| 5 | Kasaba sayfası: yerleşim, manzara kelimeleri, yabancıların yerleştirilmesi, gerçek saate bağlı kâğıt rengi | 🟡 | 🤖 | ✅ 2026-12-07: `src/world/`, `src/debug/`; `inceleme/kasaba-1.png` ve `-2.png` ana oturumda görüldü |
| 6 | Döngü: sor → satırı dinle → yürüyerek tahmin → görev ekranı (bir dakika kilit) → yazma (mürekkep tutmayan kelime) → dolma | 🟡 | 🤖 | ✅ 2026-12-07: `src/game/round.gd`, `writing_line.gd`, `src/screens/`, `src/main.gd`; ayrı ajanın yazdığı testler 18 hata buldu, hepsi düzeltildi; görüntüler bağımsız ajanca iki kez denetlendi |
| 7 | Bitiş: "yoruldum", geri sorulan soru, uyku, kapanış; sonraki açılışta mühür, PNG + `.defter` dışa aktarma, `.defter` içe aktarma; defter sahibinin adı; oyuncunun eklediği şey için hazır biçimler | 🟡 | 🤖 | ✅ 2026-12-07: `src/game/ending.gd`, `src/world/exporter.gd`, `src/screens/notebook_view.gd`, `message_screen.gd`; üç kişilik defter zinciri testle doğrulandı; ana oturumda son koşu `PASS 2749 / FAIL 0`. Son düzeltme turunun görüntüleri henüz ana oturumda görülmedi (aşağıda) |
| 8 | Ses: kâğıt, kalem, adım; görev ekranında tam sessizlik | 🟢 | 🤖 | ✅ 2026-12-07: `src/audio/sound_bank.gd` (süzülmüş gürültüden 22 çeşit, dosya yok), `sound_player.gd` (sessizlik kapısı), `src/debug/sound_dump.gd` (`--dump-sounds=<dizin>`); kurallar spec 3c'de. Ayrı ajanın yazdığı `tests/test_sound.gd` (758 denetim): düzey, süre, kırpılma, kenar, tayf, görev ekranında sessizlik, tutmayan kelimenin aynı çiziği vermesi. Ana oturumda son koşu `PASS 4944 / FAIL 0`; derleme gerçek ses sürücüsüyle hatasız açıldı. Sesleri kimse duymadı: kulakla ilk denetim oyuncuda. Adım ve aralanma düzeyi ana oturumda tahminle yükseltildi (−16 ve −21 dBFS). Defter, mühür ve geri sorulan soru ekranlarındaki sesler yalnız kodda izlendi, koşuda tetiklenmedi |
| 9 | Baştan sona oynama denetimi ve Windows dışa aktarımı | 🟢 | 🖥️ | ✅ 2026-12-07: `export_presets.cfg`, tek dosya `export/IlkKez.exe` (98 MB, pck gömülü), GitHub Releases'e kondu. Şablonlar `%APPDATA%\Godot\export_templates\4.4.1.stable` altında (yalnız Windows, SHA512 doğrulandı). Derleme geçici kayıt klasörüyle (`APPDATA` ortam değişkeni) denendi: yayın derlemesi deneme anahtarını yok saydı, günlükte hata yok; hata ayıklama derlemesinde iki dilin yerleşimi kaynak koşusuyla aynı (en 1116, tr 1123 harf). Yayın derlemesi baştan sona elle oynanmadı; dosya imzasız |
| 10 | İngilizce sürüm: İngilizce süzgeç ve hazır sıfat listesi, on iki İngilizce satır (ana oturum yazar), arayüz sözleri, defterde dil alanı; dil paketleri (spec 9a), ilk açılışta dil seçimi, "Nerende oldu?" sorusu | 🟡 | 🤖 | ✅ 2026-12-07: `data/en/`, `data/tr/pack.json`, `src/core/lang_pack.gd`, `src/screens/language_screen.gd`, `tools/pack_from_md.gd`; ayrı ajanın yazdığı `tests/test_lang.gd` sekiz hata buldu (yabancı şeyin kelimeleri yanlış dilin kuralıyla aranıyordu, iki görünmez karakter kimlikten temizlenmiyordu, bir beklenti benim hatamdı), hepsi kapandı; ana oturumda son koşu `PASS 4186 / FAIL 0`. İngilizce sürümü henüz bir insan oynamadı; üçüncü dil ve dil seçme ekranı testle denenemedi |
| 11 | GitHub yayını: İngilizce yönerge, `notebooks/` rafı, lisanslar (kullanıcı kararı 2026-12-07: açık depo, MIT + CC BY, defterler CC0, kullanıcının kendi defterleri depoya girmez) | 🟢 | 🤖 | ✅ 2026-12-07: https://github.com/ThodaTR/fable-wants-you-to-play-this-game açık; ilk commit 148 dosya, yazar adresi GitHub gizli adresi; gönderim öncesi kişisel bilgi taraması temiz, testler 2749/0. `diger-fikirler/` ve `taslak/` depoya girmedi. Bu klasörde git komutları için `safe.directory` gerekir (D: sürücüsü sahiplik kaydetmiyor) |

## Çalıştırma

- Oyun: `C:\GodotEngine\godot.exe --path d:\Gelistirme\Farbel`
- Test: `C:\GodotEngine\godot.exe --headless --path d:\Gelistirme\Farbel --script res://tests/run_tests.gd`
- Deneme anahtarları (yalnız deneme derlemesinde, `--` sonrasında): `--shot=<yol>`, `--shot-all`, `--at=x,y`, `--zoom=z`, `--lived=n`, `--fill-all`, `--hour=h`, `--play=<betik>`, `--data=<dizin>`, `--export=<dizin>`, `--lock=<saniye>`, `--player-line=<metin>`, `--check-layout`, `--check-contrast`. `--data` verilmezse deneme koşusu kayda yazmaz.

## Sıradaki oturumda ilk iş (9. görevden önce)

- Ana oturumda bakılacak görüntüler (`inceleme/`): `dongu-3`, `dongu-6`, `bitis-1`, `bitis-3`, `bitis-4`, `bitis-7`, `defter-on`, `defter-arka`. Tur başına iki görüntü okunabiliyor.
- Kod ajanının kendi bildirdiği kusurlar:
  - Shader düzeltmesinden sonra ekrandaki içi boş kontur biraz ağırlaştı; dengelenmedi.
  - Konuşma yazısı, altından yürüyen kişinin üstüne çiziliyor ("kişiler en üstte" kuralıyla çelişiyor; söz okunsun diye öyle bırakıldı). Karar: 3a'ya göre söz okunur kalır; kural metni buna göre netleştirilecek.
  - Basılı sayfada 24–28 pikseldeki içi boş yazı kötü yazıcıda gri görünebilir. Gerçek baskıyla denenmeli.
  - Dışa aktarma yolu uzunsa tek satıra sığmayabilir; yol satırı sarılmalı.
- Dolu kelimenin içinde durunca o şey için bilinen bütün satırların (benimki, defter sahibininki, oyuncununki) göründüğü doğrulanmadı (spec 5).

- Yazma ekranına "Nerende oldu?" sorusu eklenecek (spec 4a; ilk oyuncunun satırlarından çıkan tasarım düzeltmesi).
- Gerçek Belgeler klasörüne dışa aktarma 2026-12-07'de kullanıcının oyununda çalıştı (`OneDrive\Belgeler\IlkKez`, üç dosya).

## Açık kalanlar

- Gerçek Türkçe klavye girdisi (ölü tuşlar, AltGr) elle denenmedi; bunu yalnız bir insan deneyebilir.
- Dışa aktarılmış (release) derlemede deneme anahtarlarının kapalı olduğu denenmedi.
- Gerçek Belgeler klasörüne yazma hiç denenmedi (denemeler geçici klasörde yapıldı).
- Kâğıt renginin gerçek zamanda yumuşak geçtiği yalnız sabit saatlerle görüldü.
- `%APPDATA%\IlkKez\.recovery_mode_lock`: çöken bir deneme koşusundan kalan boş dosya; proje dışında, dokunulmadı.

Notlar:
- Kod yazımından önce teknik tasarım (9. bölüm) bir kez bağımsız incelenir; oyun tasarımının kendisi incelemeye verilmez (kullanıcı kararı: tasarım Fable'ın).
- Alt ajan kullanımı dar tutulur: görev başına bir kod ajanı, ayrı test ajanı, görüntüler için ayrı denetçi.
