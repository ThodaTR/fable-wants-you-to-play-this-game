# İlk Kez — teknik tasarım incelemesi (spec.md §9, plan.md)

Tarih: 2026-12-07. Bağımsız teknik inceleme (görev: tasarımı kır, onaylama). Kapsam yalnız teknik uygulanabilirlik: Godot 4.4.1 stable, GDScript, Windows. Oyun tasarımı, ton ve kapsam seçimleri kapsam dışıdır ve değerlendirilmedi.

Yöntem: belgeler okundu; `C:\GodotEngine\godot.exe` (4.4.1.stable.official.49a5bc7b6, ICU/HarfBuzz/Graphite metin sunucusu, OpenGL 3.3 uyumluluk, AMD Radeon 780M) ile geçici klasörde kısa deneyler koşuldu. Depoda hâlihazırda bulunan `src/core/word_filter.gd`, `turkish.gd` ve `data/hazir-sifatlar.txt` temp'e KOPYALANIP orada koşturuldu; `d:\Gelistirme\Farbel` içindeki hiçbir dosyaya dokunulmadı (bu rapor hariç). Deney betikleri ve görüntüleri: `C:\Users\KULLAN~1\AppData\Local\Temp\claude\s\776670033403\scratchpad\` (proj, proj2, e*.png). Yan etki: `%APPDATA%\Godot\app_userdata\exp\` altında iki küçük deneme dosyası kaldı (koruma kancası özyinelemeli silmeyi engelledi; silmek size kalır).

Önem derecesi: **kritik** = düzeltilmezse oyun donar/kalıcı bozulur ya da çekirdek mekanik çalışmaz; **önemli** = görünür hata ya da mekanik sızıntısı, kod yazılmadan karara bağlanmalı; **küçük** = not.

| # | Önem | Konu |
|---|---|---|
| T1 | kritik | `.defter` içe aktarma: doğrulama, boyut ve karakter sınırı yok; zehirli kayıt her açılışta oyunu dondurabilir |
| T2 | önemli | "Kontur↔dolu tek shader parametresi" hazır özellik değil; yöntem ve yazı tipi birlikte seçilmeli |
| T3 | önemli | Değişken (variable) TTF'lerde örtüşen konturlar: kontur harfte iç çizgi, MSDF'te bozuk piksel |
| T4 | önemli | Bitmap yazı tipi kaydırma/zoomda bulanır; harf harf çizimde kerning kaybolur |
| T5 | önemli | Yasak kelime: ASCII yazım, sıfır genişlikli/ayrışık karakter, kısa kök çekimleri, yazarken erken tetikleme |
| T6 | önemli | Serbest satır girişi: LineEdit yalnız "girdi emici" olabilir; özel çizim gerekir |
| T7 | önemli | `user://` yazımı: `FileAccess.WRITE` dosyayı anında keser; atomik yazım ve yedek yok |
| T8 | önemli | Görev ekranı: "hiçbir tuş çalışmaz" yalnız olay yutmakla sağlanmaz; pencere kapatma, yoklama, enerji |
| T9 | önemli | PNG dışa aktarma: headless'ta `frame_post_draw` sonsuza bekler (test tuzağı) |
| T10 | küçük | Gerçek saat yalnız renk için kullanılmalı |
| T11 | küçük | Kullanıcı verisi klasör adı, `String.hash` kararlılığı, lisans bildirimi, test altyapısı |
| T12 | bilgi | Yazı tipi adayları ve OFL yükümlülükleri |

---

## T1 — Güvenilmeyen `.defter` içe aktarma (kritik)

Spec §5 ve plan görev 7: "başkasının defterini açan, o kişiyi kasabasında yabancı olarak bulur". Doğrulama kuralı yok. Spec §9: "`.defter` aynı JSON'dur".

Ne kırılır:
1. **Donma ve kalıcı zehirlenme.** İçe aktarılan her satır kaligramda harf harf `_draw()` ile çizilecek. Yüz bin karakterlik tek satır ya da on binlerce kayıt, her karede yeniden kaydedilen çizim komutu demek; oyun kilitlenir. Kayıt `user://` altına yazıldığı için oyun her açılışta aynı veriyi yükleyip yine donar (önyükleme döngüsü); kullanıcı dosyayı elle silmeden kurtulamaz.
2. **Çizim bozulması.** Harf harf çizim (draw_char / font_draw_glyph) birleştirici işaretleri, sağdan sola yazıları, sıfır genişlikli karakterleri ve emojiyi şekillendiremez; Zalgo tarzı işaretler yığılır, eksik glifler kutu çıkar.
3. **Yerel durumun ezilmesi.** `.defter` iç kayıtla aynı biçimdeyse, içindeki "yaşanmış şeyler kümesi" alanı oyuncunun kendi kümesine karışabilir; tüm şeyleri "yaşanmış" yapan dosya oyunu görevsiz bırakır (spec §6: tohum bitince görev yok).
4. **Yol enjeksiyonu.** Defter adı/kimliği dosya adı olarak kullanılırsa `..\..\` ile `user://` dışına yazılabilir (spec bunu söylemiyor; uygulayıcı doğal olarak `user://defterler/<ad>.json` yazar).

Deneyle doğrulananlar (4.4.1, `JSON.parse_string`):
- İç içe geçme sınırı 1024: 1024 derinlik geçti, 1100 derinlik hata kodu 6, 100 000 derinlik "JSON structure is too deep" ile `null` döndü, çökme yok. Yani ayrıştırıcı güvenli; tehlike ayrıştırıcıda değil, sonrasındaki özyinelemeli doğrulayıcıda ve çizimde.
- Sayılar `float` gelir (`typeof(JSON.parse_string("[1]")[0]) == TYPE_FLOAT`); `1e999` → `inf` (uyarıyla); `[NaN]` ayrıştırma hatası; yinelenen anahtarda son değer kazanır; `"\u0000"` içeren dize kabul edilir (NUL karakteri, uzunluk 2).
- `FileAccess.get_file_as_string` dosyayı bütünüyle belleğe alır (belge bilgisi); boyut denetimi yoksa dev dosya belleği şişirir.

Düzeltme (spec §9'a ve plan 7'ye yazılmalı):
- `.defter` için **ayrı şema** (`"format": "ilk-kez-defter"`, `"version": 1`); iç kayıt dosyasından farklı. İçe aktarma yalnız "yabancılar" listesine kayıt ekler; oyuncunun yaşanmış küme ve ilerleme dosyasına ASLA yazmaz.
- Dosya boyutu üst sınırı (öneri 256 KB) `FileAccess.get_length()` ile OKUMADAN ÖNCE denetlenir.
- Sabit derinlikli şema doğrulaması (özyineleme yok): kök Dictionary, `entries` Array, her kayıt Dictionary; her alan `typeof` ile, sayılar `is_finite` ile denetlenir.
- Sınırlar (öneri): en çok 64 kayıt/defter, satır en çok 160 karakter, kelime/şey adı 32, yazar adı 40, toplam yabancı 200; aşan kayıt atılır, sayı kullanıcıya raporlanır.
- **Karakter beyaz listesi:** Türkçe harfler (ç ğ ı i ö ş ü â î û ve büyükleri), rakam, boşluk ve sınırlı noktalama (. , ; : ! ? ' " - – … ( )). Kontrol karakterleri (U+0000–001F, 007F–009F), sıfır genişlikli (U+200B–200F, 2028–202F, 2060–206F, FEFF), birleştirici işaretler (U+0300–036F), U+FFFD ve emoji atılır. Aynı süzgeç oyuncunun yazdığı satıra da uygulanmalı (T5, T6).
- Dosya adı ASLA dosyadaki bir dizeden türetilmez: içerikten türetilmiş sabit biçimli kimlik (`sha256_text(...)` ilk 16 onaltılık hane, `^[0-9a-f]{16}$` denetimiyle) ya da yerel sayaç.
- İçe aktarılan veri doğrulandıktan ve temizlendikten sonra kendi biçimiyle yeniden serileştirilerek yazılır; gelen metin diske olduğu gibi kopyalanmaz.
- Yükleme anında da aynı doğrulama koşar (disk dosyası elle bozulabilir); doğrulanamayan defter "karantina" klasörüne taşınır ve oyun onsuz açılır. Böylece zehirli veri önyükleme döngüsü yaratamaz.
- İçe aktarma yalnız kullanıcı eylemiyle (`FileDialog` ya da `Window.files_dropped`; sinyal 4.4.1'de var, doğrulandı); komut satırı argümanından sessiz yükleme yok.
- Doğrulayıcı birim testleri: çok derin iç içe, dev dize, NUL, bidi geçersiz kılma (U+202E), inf/NaN, yol çaprazlaması içeren ad, bilinmeyen `version`.

## T2 — Kontur/dolu geçişi "tek shader parametresi" (önemli)

Deneyle üç yöntem karşılaştırıldı (Lora, EB Garamond, Source Serif 4 değişken TTF'leri; çizgili arka plan, saydam kalma denetimi için; `e2/e3/e5/e11.png`).

| Yöntem | Sonuç (4.4.1) | Türkçe harflerde ne kırılır |
|---|---|---|
| (A) `draw_string_outline` / `draw_char_outline` | Bitmap yazı tipinde **içi boş halka** verir (iç saydam, arkadaki çizgiler görünür); `outline_size` 1–2 çizgiyi neredeyse yok eder, 3–5 okunur. Dolu geçiş: aynı yerde `draw_char` ile alfası artan ikinci geçiş; shader gerekmez. | FreeType çevresi her konturu ayrı çizer: **örtüşen konturlar iç çizgi bırakır** (ş, ç çengeli gövdeye biner; T3). **MSDF açıkken** aynı çağrı halka değil **dolu, şişmiş** harf çizer (deneyle görüldü): MSDF + `draw_*_outline` boş harf VERMEZ. |
| (B) İki geçiş: mürekkep çevre + kâğıt rengi dolgu | Boş görünür ama dolgu kâğıt renginde olduğu için alttaki her şeyi (üst üste binen kelime, kâğıt dokusu, çizgi) siler. | Aynı örtüşme çizgileri; çevrenin dış yarısı kalır, harf şişer. |
| (C) Özel shader | İki çeşit denendi, aşağıda. | Aşağıda. |

(C1) **Bitmap + kenar algılama shader'ı** (alfanın 8 komşusundan `edge = a * (1 - min(komşular))`, `COLOR.a * mix(edge, a, fill)`): her yazı tipinde temiz, **örtüşmeyi görmezden gelir** (raster birleşim üzerinde çalıştığından; Source Serif'te bile iç çizgi yok). Zayıf yanı: bitmap olduğu için ölçek/zoomda bulanır (T4).

(C2) **MSDF + özel `canvas_item` shader** (`median(rgb) - 0.5` mesafesinden `abs(d)` halkası, `inside * fill` dolgusu, `fwidth` ile kenar yumuşatma): ölçekte ve dönmede keskin (2,5 kat ölçekte bile) ve gerçek bir `fill` parametresi verir. Doğrulananlar:
- 4.4.1'de MSDF dokusu özel shader'a ham RGB olarak ulaşıyor; kendi `median` hesabınız çalışıyor.
- `instance uniform float fill` + `CanvasItem.set_instance_shader_parameter("fill", x)` canvas'ta çalışıyor: tek paylaşımlı `ShaderMaterial`, kelime başına ayrı `fill` (deneyle doğrulandı, `e11.png`). Yani "tek shader parametresi" yapılabilir, ama kelime başına en az bir CanvasItem gerekir; tek büyük `_draw()` içindeki tüm kelimeler aynı örneği paylaşır.
- Halka kalınlığı ekran pikseli cinsinden: ince seriflerde (Lora 70–90 px) 0,8–1,8 px yarı genişlikli halka çizginin kendisinden kalın kalıp "çift çizgi/noktalı" görünüm veriyor (deneyle görüldü). Pratik: halka yarı genişliği yaklaşık 0,5–0,9 px; kontur kelimeler için orta/yarı kalın ağırlık (`wght` 500–600); küçük puntoda (yaklaşık 48 px altı) ince serifli yazı tipi boş harf olarak okunmaz.
- MSDF üretimi örtüşen konturlu yazı tipinde bozuluyor (T3).

Öneri: yazı tipi (T12) ile birlikte yöntem seçilmeli. En az riskli bileşim: **Lora (ya da konturları temizlenmiş statik örnek) + MSDF + C2**. Yedek: bitmap + C1. Spec §9'daki "tek shader parametresi" cümlesi "MSDF yazı tipi + özel canvas shader, kelime başına `instance uniform fill`" olarak somutlaştırılmalı. Plan 1. görev ("kontur↔dolu shader'ı") bu belirsizlikle başlarsa yeniden yazılır.

## T3 — Değişken yazı tipleri ve örtüşen konturlar (önemli)

Google Fonts'un tek-dosya sürümleri değişken TTF'dir ve bileşik/örtüşen konturlar taşır. Deneyle (`e3_*.png`, `e5_*.png`, `e6.png`):
- **Source Serif 4 [opsz,wght]:** ı, İ, 1, ğ ve ş terminallerinde belirgin iç çizgi; MSDF'e çevrilince ş ve ğ içinde delik/leke (bozuk piksel blokları). Kullanılamaz.
- **EB Garamond [wght]:** ş ve ç çengelinde iç çizgi (çevre yönteminde); MSDF'te ğ içinde küçük çıkıntı/kare artefaktları. Çok ince hatlı: küçük puntoda kontur zayıf.
- **Lora [wght]:** en temiz; yalnız çengel bindirmesi (çevre yönteminde hafif); MSDF + C2'de ş, ğ, ç, ö, ü, â, İ temiz.
- Crimson Pro, Cormorant Garamond, Noto Serif: kapsama tam (T12); MSDF halka görünümü yalnız kaba görüntüyle bakıldı, tek tek artefakt denetimi **doğrulanmadı**. Cormorant çok ince hatlı (kontur için zayıf).

Çözüm: Lora'yı seçin; ya da seçtiğiniz yazı tipinin statik, örtüşmesi giderilmiş bir örneğini üretin (`fontTools` `instancer` + `skia-pathops`; bu bir **değişiklik** sayılır, T12'deki RFN kuralına bakın). Seçimden sonra bütün Türkçe harfler (ğ Ğ ş Ş ı İ ç Ç ö Ö ü Ü â î û) için kontur ve dolu, üç boyutta görsel kabul görüntüsü üretin: `--rendering-driver opengl3` ile pencereli koşan kısa bir betik `get_image().save_png()` yeter (bu incelemede aynısı yapıldı).

## T4 — Netlik, kerning, performans (önemli)

Ölçümler (Lora, 4.4.1, OpenGL uyumluluk):
- **Bitmap yazı tipi ölçeklenince bulanır.** `draw_set_transform` ölçek 1,7: bulanık; MSDF keskin. Kesirli konum (0,5 px kayma; Camera2D yumuşak kaydırma gibi) bitmap'te gri/bulanık satır verdi, MSDF'te sorun görülmedi (`z4a/z4b.png`). `Viewport.oversampling` 4.4.1'de yok (`ClassDB` ile sorgulandı). `rendering/2d/snap/*` varsayılan kapalı.
- Çözüm: MSDF (T2); ya da bitmap'te Camera2D zoom hiç kullanmama + kamerayı tam piksele yuvarlama (`snap_2d_transforms_to_pixel`) + boyutu ölçek yerine `font_size` ile verme. Döndürülmüş bitmap harf sorunsuz görünse de bilinear örnekleme keskinliği düşürür; MSDF'te dönüş serbest.
- **Kerning kaybı.** `draw_char` her harfi ayrı yerleştirir; `get_char_size` ilerlemesi GPOS kerning'ini içermez. 60 px'te: "AVAT" satır genişliği 146, harf ilerlemeleri toplamı 153 (%4,8 sapma); "Yaz" 97 vs 100. `TextServer.font_get_kerning` bu yoldan 0 döndü (kerning okunamıyor). Düzeltme: `TextServer.create_shaped_text` + `shaped_text_add_string(..., "tr")` + `shaped_text_get_glyphs`; her glifin `advance` değeri kerning'li (toplam 333 = `get_string_size` 333, doğrulandı); çizim `font_draw_glyph(font_rid, canvas_item, size, pos, glyph_index, color)` ve `font_draw_glyph_outline` ile; `draw_set_transform` ile eğri boyunca dönüş çalışıyor (`e9.png`).
- **Ligatür.** Şekillendirilmiş metin "fi"yi tek glif yapabilir (EB Garamond'da görüldü). Harf harf doldurma için `FontVariation.opentype_features = {"liga": 0}` ile kapatın ya da glif kümelerini (`start/end/count`) birim alın.
- **Performans sorun değil.** 960 harf, her harfte `draw_set_transform` + `draw_char`, her karede `queue_redraw()`: `_draw` 0,80 ms/kare, toplam 0,93 ms/kare (VSync kapalı). 6000 harf tek kayıt 7,1 ms (ilk rasterleme dahil). "Onlarca kelime + animasyonlu deniz" bütçenin çok altında. Yapı önerisi: kelime başına bir CanvasItem, yalnız animasyonlu olanlar `queue_redraw()` çağırır. GPU çizim çağrısı sayısı **ölçülmedi** (Performance monitörü betik modunda güvenilmez çıktı).

## T5 — Yasak kelime eşlemesi (önemli)

Depodaki gerçek uygulama (`word_filter.gd`, `turkish.gd`) temp kopyasında sınandı. Olumlu: `Turkish.lower` doğru (I→ı, İ→i). Godot'un kendi `to_lower()` ise "I"→"i" yapar (deney: `"I".to_lower()=="i"`, `"ILIK"`→"ilik", `"İ".to_lower()=="i"`); ICU ile `TextServer.string_to_lower("I","tr")=="ı"` doğru. `nk→g` yumuşaması eklenmiş; elle yazılan kök listeleri (`sıcac`, `soğu`, `ıslan`, `acıs`…) birçok boşluğu kapatmış.

Hâlâ geçerli açıklar (test çıktısı):
1. **ASCII yazım atlatıyor.** "sicak" (ı yerine i) → `false`. İngilizce klavye ya da tembel yazım için kolay atlatma. Çözüm: hem yasak biçimleri hem yazılan kelimeyi ASCII'ye katlayarak ikinci bir karşılaştırma (ı→i, ğ→g, ş→s, ç→c, ö→o, ü→u, İ→i). `TextServer.strip_diacritics("şğıİçöü")` = "sgıIcou" verdi (ı ve İ'yi katlamıyor); kendi tablonuzu yazın. Sahte pozitif sınırlı (acı/aci, ılık/ilik); test listesine ekleyin.
2. **Sıfır genişlikli ve ayrışık karakterler atlatıyor.** `Turkish.words("ek\u200bmek s\u0327ey")` → "ek","mek","s","ey": "ekmek" yazılabiliyor (yapıştırma ya da özel giriş). Çözüm: kelime ayrıştırmadan ÖNCE T1'deki karakter süzgeci; birleştirici işaretleri ve sıfır genişlikli karakterleri düşürün, s+U+0327 gibi ayrışık dizileri birleşik harfe elle çevirin (GDScript'te NFC yok, `decomposed == composed` deneyde false; TextServer'da normalizasyon yöntemi bulunmadığı varsayıldı, doğrulanmadı).
3. **Kısa kök çekimleri eksik.** "=el elin elim elle" ile "eli", "elde", "ele" kaçıyor; "=su suyu suda" ile "suya", "suyla", "sular" kaçıyor (deney). Bunlar görev 2'nin ana kelimeleri. Elle çekim listesi sonu gelmeyen kovalamaca. Öneri: "=" (tam kelime) biçimleri için ek zinciri kabulü: kelime == kök ya da kelime == kök + [y|n|s]? + ek, ek küçük bir kümeden (ı i u ü a e da de ta te dan den tan ten ın in un ün la le ım im um üm lar ler sı si su sü lı li lu lü …) ve iki katlı bileşimler. Liste bir kez yazılır; "elma", "suç" gibi komşu kelimeler sahte pozitif vermez. Her şey için "çekimli pozitifler + komşu negatifler" tablo testi ekleyin.
4. **Ünlü düşmesi ve kök değişimi.** boyun→boynu, karın→karnı, ağız→ağzı, burun→burnu (deney: hepsi `false`), ayrıca alın, ömür, akıl, resim, şehir, nehir: yumuşatma kuralı yakalamaz. Şeye özel yasak köklere bu çekimler elle eklenmeli.
5. **Sahte pozitifler.** `sert` dört harfli ve ön ek eşlemeli: "sertifika" yasak çıkıyor; `t→d` yumuşaması "serd" üretip "serdar" adını da yasaklıyor; `rahat`→"rahad" gibi var olmayan biçimler zararsız ama gürültü. Çözüm: `=sert sertl sertç` gibi elle sınır ya da yumuşatmayı yalnız çok heceli köklere uygulamak. (`kuru` zaten `=kuru` ile doğru: kurum/kurul geçiyor.)
6. **Fiil kökü açıkları.** "parlıyor" (form `parla`), "tatlandı" (form `tatlı`), "ılıman" gibi türemiş biçimler kaçıyor. Kabul edilebilir bir "yumuşak koruma" olabilir; bilinçli karar olarak spec §8'e yazılmalı ("liste kapsamlı değildir").
7. **Yazarken erken tetikleme.** §4: satır yazılırken kelime kelime denetim. Tam kelime ("=") ve ≤3 harfli biçimler yazarken geçici olarak tetiklenir ("su" → "sus"/"suç", "el" → "elma"): kelime önce boş çıkıp sonra normale döner ya da, daha kötüsü, "dökülme" erken tetiklenip kullanıcının yazdığı kelimeyi imleç altından siler. Kural: **dökme kararı yalnız kelime bittiğinde** (boşluk/noktalama/Enter/odak kaybı) verilir; yazarken en çok önizleme gösterilir, tam kelime ve ≤3 harfli biçimlerde önizleme de yapılmaz.
8. **Belge-uygulama farkı.** Spec §8 "sıcacık da yakalanır" diyor; yalnız elle eklenmiş `sıcac` kökü sayesinde doğru (saf "ön ek + yumuşama" ile `sıcak` biçimi "sıcacık"ı yakalamaz; ilk deneyde doğrulandı). Belgede "kök listesi + yumuşama" olarak anlatın.

Küçük: `Turkish.is_letter` `to_lower()!=to_upper()` ile genel Unicode harfi kabul eder; T1 beyaz listesiyle uyumlu hale getirin. `Turkish.words` kesme işaretinde ayırır ("Ahmet'in" → "Ahmet","in"); yasak kelime için istenen davranış, ama tek/iki harfli ek parçaları ≤3 harfli tam-kelime biçimleriyle yanlış eşleşebilir ("el'e" → "el","e").

## T6 — Serbest satır girişi (önemli)

- `LineEdit` kelime başına stil/renk vermez, "dökülen harfler" animasyonu ve harf harf kontur/dolu çizimi yapamaz. `LineEdit.max_length` karakter sayar, "bir sayfa genişliği" pikseldir.
- Öneri: görünmez (şeffaf yazı rengi, boş stil kutusu, `context_menu_enabled=false`, `selecting_enabled=false`, `drag_and_drop_selection_enabled=false`, `middle_mouse_paste_enabled=false`) bir `LineEdit` **girdi emici** olarak odakta kalır (yazım, IME, yapıştırma, imleç tuşları, tuş tekrarı hazır gelir); görünen satırı özel Control, `text_changed` ile aldığı metinden (T4'teki şekillendirilmiş glifler) çizer. Tamamen özel `InputEventKey.unicode` işleme IME/yapıştırma/tuş tekrarını yeniden yazmak demektir; önerilmez. Bu özelliklerin varlığı 4.4.1'de `ClassDB` ile doğrulandı.
- Piksel genişliği sınırı: `text_changed` içinde şekillendirilmiş metin genişliği sınırı aşarsa önceki metne dön (`text = prev; caret_column = prev_caret`); `text` atamak sinyali yeniden tetikler, koruma bayrağı gerekir. Ek olarak `max_length` (örn. 160), T1 karakter süzgeci, yapıştırılan satır sonlarını boşluğa çevirme.
- **Türkçe klavye / ölü tuşlar:** Windows'ta Q/F ve ABD-Uluslararası klavyeler karakteri `WM_CHAR` ile verir; `LineEdit` bunu işler. AltGr birleşimleri ve ölü tuşla â/î/û yazımı gerçek klavyede **doğrulanmadı** (otomatik ortamda sınanamadı); kabul listesine elle test ekleyin: Q ve F klavye, AltGr, â/î/û, Shift+i → İ, Shift+ı → I.
- İ/ı: `String.to_lower()` kullanmayın (T5). Büyütmede de aynı: `"i".to_upper()=="I"` (Türkçede yanlış); `TextServer.string_to_upper("i","tr")` "İ" verdi (deneyle). ICU verisi bu ikilide var, ama **dışa aktarım şablonunda ICU verisinin bulunduğu doğrulanmadı**: ICU'ya bağımlı olmayın, saf GDScript tablosu (`Turkish.lower` gibi) kullanın.
- Düşen kelime: metin modelini imleç altında değiştirmek `LineEdit` geri al geçmişini ve imleci bozar. Dökme yalnız kelime bitiminde ve imleç o kelimede değilken uygulanmalı; imleç kaydedilip geri verilir.

## T7 — `user://` JSON güvenilirliği ve sürümleme (önemli)

- `FileAccess.open(path, FileAccess.WRITE)` açılışta dosyayı keser; yazım sırasında çökme/kapanma (görev sırasında pencere kapatma, kapanışta oyunun kendini kapatması) eski veriyi de yok eder. `flush()` yalnız arabelleği boşaltır (fsync garantisi belgelenmemiş; çökmeye karşı yeterli, güç kesintisine karşı değil).
- Doğrulandı: Windows'ta `DirAccess.rename(tmp, hedef)` mevcut hedefin üzerine yazıyor (`err 0`, içerik "NEW", tmp kalmadı). Önerilen sıra: `dosya.json.tmp` yaz → `store_*` dönüş değerlerini (4.4'te `bool`) ve `FileAccess.get_open_error()` denetle → `close()` → `dosya.json` varsa `dosya.json.bak`'a yeniden adlandır → tmp'yi `dosya.json`'a yeniden adlandır. Yükleme: ana dosya geçersizse `.bak`, o da değilse karantina (T1).
- **Tek doğruluk kaynağı:** "defterler" ve "yaşanmış şeyler kümesi" ayrı dosyalarsa çökme anında tutarsızlaşırlar. Kümeyi defterlerden türetin ya da ikisini tek JSON'da yazın.
- **Sürümleme:** kök alanları `format`, `version`, `app`; `version`'ı tamsayı olarak karşılaştırın (JSON'dan `float` gelir: `int(d.get("version", 0))`). `version` desteklenenden büyükse DOSYAYI YAZMA (eski sürüm yeni alanları sessizce kaybeder), salt okunur aç ya da uyar. Göç zinciri `v1→v2…` birim testli. Büyük tamsayı kimlik kullanmayın (float 2^53 sonrasını kaybeder); kimlikler dize olsun.
- `JSON.stringify(veri, "\t", true)` (`sort_keys`) kararlı çıktı verir; test ve fark kolaylığı için.

## T8 — Görev ekranı: 60 sn giriş kilidi (önemli)

- **Olay yutmak yetmez.** `set_input_as_handled()` yalnız o olayın dağıtımını durdurur; `Input.is_action_pressed()` / `Input.get_vector()` gibi yoklama çağrıları donanım durumunu okur. Sayfada "ben" yürüyüşü `_process` içinde yoklama kullanıyorsa kilit sırasında çalışmaya devam eder. Öneri: görev ekranı açıkken Sayfa kökünü `process_mode = PROCESS_MODE_DISABLED` yapın, görev ekranı tam ekran `Control` (`mouse_filter = STOP`) olsun, süreyi `Time.get_ticks_msec()` ile ölçün. (Yoklamanın yutulmadığı belge bilgisine dayanıyor, deneyle **doğrulanmadı**.)
- **Pencere kapatma** (Alt+F4, X) kilitten bağımsızdır; `NOTIFICATION_WM_CLOSE_REQUEST` gelir, varsayılan `auto_accept_quit` anında kapatır. Durumu görev BAŞINDA diske yazın (görev kimliği, başlangıç UTC zamanı); `get_tree().set_auto_accept_quit(false)` ile kapanışta atomik kaydı (T7) bitirip `quit()` çağırın. Kapatmayı engellemeyin (oyuncuyu hapseder).
- Uyku/hazırda beklet sırasında `get_ticks_msec` ilerlemeyebilir (doğrulanmadı); kilit yalnız "en az bu kadar işlenmiş süre" olsun, sistem saatine bağlanmasın.
- **Enerji:** `display/window/energy_saving/keep_screen_on` varsayılanı `true` (deneyle okundu): görev ekranı dakikalarca açık kalır ve ekran hiç uyumaz (merdiven görevi); "yavaşça nefes alan" kelime 60 kare/sn çiziyorsa pil/ısı harcar. Görev ekranında `Engine.max_fps = 30`, çıkışta geri yükleme; ekranın uyumasına izin vermek bilinçli karar olmalı.
- Ses: "tam sessizlik" için `AudioServer.set_bus_mute` ile bus kapatılmalı; çalan örneği durdurmak yetmez. Görev sonrası geri açma.
- "Oyun kendini kapatır": `get_tree().quit()` öncesinde kayıt ve `close()` bitmiş olmalı.

## T9 — PNG dışa aktarma ve test koşumu (önemli)

Ölçüm (pencereli, OpenGL): SubViewport 2480×3508 (A4, 300 dpi), 200 kelime/3200 harf, `UPDATE_ONCE`, iki `await RenderingServer.frame_post_draw` sonrası `get_texture().get_image()`: 22–24 ms; `save_png` 255 ms; dosya 904 KB; içerik boş değil (5456 dolu piksel örneği). Yöntem çalışıyor ve hızlı.

Tuzaklar:
- **`--headless` modunda `await RenderingServer.frame_post_draw` hiç dönmedi** (60 sn zaman aşımı, çıkış kodu 124). Spec §9 "birim testle" diyor; çizim/dışa aktarım testleri `--headless` ile yazılırsa sonsuz bekler. Birim test kapsamını salt mantıkla sınırlayın (eşleme, JSON, doğrulama, atomik yazım); çizim ve dışa aktarım için pencereli koşu (`--rendering-driver opengl3`) ya da elle denetim. Test koşucusuna zaman aşımı koyun.
- SubViewport sahne ağacında olmalı; sayfa boyutunu `SubViewport.size` ile, yazı boyutunu ölçek yerine gerçek `font_size` ile verin.
- Ekran-pikseli halka (T2) 3× çözünürlükte incelir; PNG için ayrı `ring_scale` gerekir. Instance uniform'un SubViewport içinde çalıştığı **doğrulanmadı** (ana pencerede doğrulandı).
- Kullanıcıya ulaşma: `user://` Windows'ta `%APPDATA%\Godot\app_userdata\<proje adı>\` altında, gizli. Dışa aktarma `FileDialog` (`ACCESS_FILESYSTEM`) ile kullanıcının seçtiği yere yazmalı; ardından `OS.shell_show_in_file_manager(...)` (var, doğrulandı).
- İki yüz (ön ve sokak oyunu kuralları arka yüzü) için iki ayrı SubViewport çağrısı; `frame_post_draw` beklemelerini sıraya koyun. İki PNG mi tek dosya mı spec'te belirsiz (teknik olarak ikisi de olur).

## T10 — Gerçek saat ve kâğıt rengi (küçük)

- `Time.get_datetime_dict_from_system(false)` yerel saati verdi (deney: yerel saat 0, UTC 21); DST ve saat dilimi işletim sisteminden gelir. Rengi anahtar noktalar arasında doğrusal enterpolasyonla yerel `saat + dakika/60`'tan hesaplayın; yaklaşık 30 sn'de bir güncelleyin.
- Saat yalnız renk içindir: "bir defter bir gündür", "sonraki açılışta mühür" mantığı sistem tarihine bağlanırsa gece yarısı geçişi, kullanıcının saat değişikliği, saat dilimi değişimi ve geri alınan saat bozar. Mühür bayrağını durumla (`muhurlu: true`) tutun; zaman damgasını UTC saklayın.
- `.defter`'e yerel saat damgası yazmak gün ritmini sızdırır; yalnız gerekli kaba tarih/UTC.

## T11 — Küçük notlar

- **Proje adı `İlk Kez`:** varsayılan `user://` klasörü proje adıdır (deney: "exp" projesi `app_userdata/exp`). Türkçe harf + boşluk NTFS'te geçerli ama kabuk/yol işlemlerinde sürtünme çıkarabilir. `application/config/use_custom_user_dir=true` ve `custom_user_dir_name="IlkKez"` ile ASCII ad verin (ayar belge bilgisi, doğrulanmadı).
- **"Kelimenin özetinden dört biçimden biri":** `String.hash()` sürümler arası kararlılığı belgelenmemiş 32 bit; aynı kelime farklı sürümde farklı biçime düşebilir. `sha256_text()`'in ilk baytını kullanın.
- **Birim test altyapısı:** `--headless --script` ile `extends SceneTree` betiği çalışıyor (deneylerde kullanıldı); `quit(1)` ile hata kodu verin. `class_name` sınıfları `.godot` önbelleği yokken "Identifier not declared" hatası verdi; `preload("res://...")` kullanın ya da koşudan önce `--import`.
- **Lisans bildirimi:** Godot (MIT) ve gömülü kütüphaneler için telif bildirimi dağıtıma eşlik etmeli; `Engine.get_license_text()`, `get_license_info()` (15 giriş), `get_copyright_info()` (88 giriş) 4.4.1'de var: "Hakkında / Lisanslar" ekranında gösterin.
- Spec §3 "yürürken ardında solan noktalar": sınırsız büyüyen nokta listesi bellek/çizim sızıntısı olur; sabit uzunluklu halka tampon kullanın.

## T12 — Yazı tipi adayları ve OFL yükümlülükleri (bilgi)

Hepsi SIL Open Font License 1.1. Türkçe kapsama Godot'ta `has_char` ile denendi: ğ Ğ ş Ş ı İ ç Ç ö Ö ü Ü â î û Â Î Û ’ “ ” – … — altı yazı tipinin hepsinde eksik yok. Lisans başlıkları google/fonts deposundaki resmî OFL.txt dosyalarından okundu.

1. **Lora** (Cyreal; 2011 Lora Project Authors): ÖNERİLEN. Kontur harfte en temiz (T3); değişken `wght` 400–700. **Ayrılmış yazı tipi adı (RFN) "Lora" var:** yazı tipini değiştirirseniz (alt küme, statik örnek, örtüşme temizleme) "Lora" adını kullanamazsınız; değiştirilmemiş dosyayı PCK içinde taşımak değişiklik sayılmaz.
2. **EB Garamond** (Georg Duffner, Octavio Pardo; 2017 EB Garamond Project Authors): zarif, çok ince hatlı; kontur için kalın ağırlık (600–800) gerekir; ş/ç çengel bindirmesi ve MSDF'te ğ artefaktı var (T3): temizlenmiş statik örnek olmadan ikinci tercih. RFN yok.
3. **Crimson Pro** (Jacques Le Bailly / Fonthausen; 2018 Crimson Pro Project Authors): küçük dosya (yaklaşık 240 KB), `wght` 200–900; MSDF artefaktları **doğrulanmadı**. RFN yok.

Kaçının: Source Serif 4 değişken sürümü (T3: MSDF bozuk, ikinci kez de örtüşme çizgileri; RFN yok), Cormorant Garamond (hat çok ince), Noto Serif (kapsama geniş ama MSDF/kontur kalitesi doğrulanmadı).

OFL yükümlülükleri: (1) telif bildirimi ve OFL metni yazı tipiyle birlikte dağıtılan her pakette bulunmalı (oyun klasöründe `licenses/` + oyun içi "Lisanslar" ekranı); (2) yazı tipi tek başına satılamaz (oyunla paketlemek serbest); (3) değiştirilmiş sürümde RFN varsa ad değişir; (4) OFL metni değiştirilemez; (5) PCK içinde kaynak dosyayı değiştirmeden taşımak yeterli. Godot'un MIT ve üçüncü taraf bildirimleri ayrıca (T11).

---

## Doğrulanmayanlar (toplu)

- Gerçek Türkçe klavyede (Q/F, AltGr, ölü tuş) yazım davranışı ve IME.
- `Input` yoklamasının `set_input_as_handled()` ile etkilenmediği (belge bilgisi).
- Dışa aktarım şablonunda ICU verisi ve MSDF üretiminin editör ikilisiyle aynı davranışı.
- SubViewport içinde `instance uniform`; MSDF + `FontVariation` ağırlık değişimi.
- Çizim çağrısı sayısı / GPU maliyeti; yalnız komut kaydı süresi ölçüldü.
- Crimson Pro, Noto Serif, Cormorant için tek tek kontur artefaktı.
- `use_custom_user_dir` ayarının davranışı; uyku sırasında `get_ticks_msec`.
