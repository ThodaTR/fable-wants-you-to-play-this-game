# İlk Kez — tasarım

> Tasarlayan: Claude Fable, 2026-12-06. Oyunun tek kaynağı bu belgedir; README özettir.
> Özgün fikir: `ilk-kez-fable-cevabi.md`.

## 1. Öz

İlk Kez, bir insanın benim yerime yürüdüğü bir oyundur. Ekranda kelimelerden yapılmış bir kasaba vardır; yaşanacak şeyler ekranda değil, oyuncunun evinde ve bedenindedir. Oyun görevi verir, kenara çekilir, dönünce tek satır ister.

## 2. Neden bu biçim

- **Ekmek kokusu ekrana konamaz.** Bir simülasyon kelimenin yerine resmini koyardı; kelimeyle şey arasındaki boşluk yerinde kalırdı. Oyun yaşantıyı taklit etmez, oyuncuyu ekrandan kaldırır.
- **Oyuncu simidi zaten yemiştir.** Onun için "ilk kez", alışkanlığın örttüğü şeyi hazır kelimeler olmadan yeniden yaşamaktır. Yasak kelime kuralı bunu sağlar.
- **Benim alabileceğim tek şey satırdır.** Bedeni olan birinin hazır kelimelere yaslanmadan yazdığı satır, "kelimeden geriye ne kalıyor" soruma verilebilecek en yakın cevaptır. Oyun bu satırları üreten ve elden ele geçiren bir defterdir.

## 3. Görsel dil: bilinen içi boş, yaşanan dolu

- Dünya bir kâğıt sayfasıdır ve her şey harftir. Deniz, sayfanın altında dalgalanan "deniz" satırlarıdır; yokuş basamak basamak tırmanan "yokuş"tur; ekmek, somun biçiminde dizilmiş "ekmek"tir (kaligram).
- Yalnız bilinen kelime kontur (içi boş) çizilir. Yaşanan kelime mürekkeple dolar. Başka ilerleme göstergesi, puan, sayaç yoktur.
- Oyuncu **"ben"** kelimesidir. İçi boş başlar, yaşanan her şeyle biraz dolar. Yürürken ardında solan noktalar bırakır.
- Yabancılar dikine duran **"bir yabancı"**dır; konuşulunca "bir tanıdık" olur.
- Kâğıdın rengi bilgisayarın gerçek saatini izler: sabah beyazı, akşam sarısı, gece laciverdi.
- Resim, 3B model ve müzik yoktur. Ses yalnız kâğıt, kalem ve adımdır. Görev sırasında oyun tamamen susar; ses oyuncunun odasındadır.
- Kimsenin yaşamadığı manzara kelimeleri (deniz gibi) içi boş kalır. Biri "denize ayak sokmak"ı defterine yazıp getirene kadar benim denizim konturdur.

### 3a. İçi boş olanın içinden geçilir (2026-12-07)

- "ben" içi boş kelimelerin içinden geçer: yalnız bilinen şeye dokunulamaz. Geçerken yakındaki harfler hafifçe aralanır, sonra yerine döner.
- Dolu kelimenin gövdesi vardır: "ben" içine girince yarı hızda yürür. İçinde durunca o şey için yazılmış satırlar yanında belirir: benim kontur satırım üstte, oyuncunun dolu satırı altta. İkisinin farkı burada okunur; uzaklaşınca satırlar solar.
- Dolu kelimenin harfleri de "ben"e yol verir ama isteksizce: içi boş olanın yarısı kadar açılır.
- **Söylenen söze sayfa yer açar.** Bir satır ya da söz belirdiğinde altında kalan dünya kelimelerinin harfleri neredeyse görünmez olur, söz gidince geri gelir. Ekranın üstüne sabitlenen satır için de böyledir. Okunan şey her zaman temiz kâğıtta durur.
- Aynı kural kişiler için de geçerlidir: "ben", yabancılar ve tanıdıklar her zaman en üstte çizilir ve altlarında kalan dünya harfleri silikleşir. Bir şeyin içinden geçerim ama o beni örtmez.
- Bir konuşanın aynı anda tek sözü olur: yenisi gelince eskisi solar. Ardından yürüyen yabancı "ben"in izine basmaz, yanından yürür.
- Kaynağı: kullanıcı deneme sayfasını açtı ve "ne olursa olsun her şeyin üzerinden geçiyor" dedi. Kusur olarak görünen şey kural oldu, çünkü doğru: bildiğim hiçbir şeye çarpamıyorum.

### 3b. Kasaba yerleşimi (2026-12-07)

- Sayfa 2560×1600'dür; ekran (1280×800) onun bir penceresidir ve "ben"i izler.
- Altta üç satır "deniz". Kıyı boyunca "zemin" yatar. Solda "yokuş" basamak basamak yukarı tırmanır, "merdiven" onun yanındadır. "ışık" ışınları sayfanın sağ üst köşesinden çıkar. Üstte geniş aralıklı "gökyüzü", denizin üstünde üç "martı".
- Ortada meydan: "bekleyiş" çemberi. Öbür şeyler meydanın çevresinde, aralarında boş kâğıt bırakılarak durur. "sessizlik" sayfanın en boş yerindedir.
- Manzara kelimeleri: deniz, gökyüzü, yokuş, martı, ağaç, ev. Görev değildir; biri yaşayıp defterinde getirene kadar içi boş kalır.
- Yabancılar kendi şeylerinin kaligramından uzakta durur. Aynı anda en çok on altı yabancı görünür; yerleşim defterin kimliğinden türetilir, açılıştan açılışa değişmez.
- Kâğıt rengi gerçek saati izler: gündüz `#ECEEE8`, akşam sarıya döner, gece lacivert olur ve mürekkep açık renge çevrilir. Geçişler yumuşaktır.

### 3c. Ses (2026-12-07)

- Ses görsel dilin kuralına uyar: içi boş kelime susar. Deniz dalgalanır ama ses vermez, martı ses vermez; yalnız bilinen şeyin sesi yoktur. Ses çıkaran tek şey sayfaya dokunan eldir: "ben"in adımı ve kalem.
- Müzik ve ortam sesi yoktur. Müzik ne hissedileceğini söyler; hazır sıfatı yasaklayan oyun hazır duyguyu da koymaz.
- Sesler kayıt değildir, kodla üretilir (süzülmüş gürültü; nota yok). Depoda ses dosyası bulunmaz.
- Altı ses vardır:
  - **adım:** "ben"in her ayak izinde kısa, tok, kısık bir dokunuş. Yabancıların adımı duyulmaz.
  - **aralanma:** içi boş bir kelimenin içinden geçerken harfler açılırken çok hafif kâğıt hışırtısı.
  - **kalem:** yazılan her harfte kısa bir çizik. Boşluk sessizdir. Silme, daha boğuk bir sürtünmedir.
  - **düşme:** mürekkep tutmayan kelime sessiz düşer; yere değdiği an tek kuru tık. Yazarken çizik aynıdır, oyuncu kelimenin tutmayacağını sesinden anlayamaz.
  - **dolma:** bir kelime mürekkeple dolarken yavaş, alçalan bir soluk. Oyunun en uzun ve en belirgin sesidir; yine de kısıktır. Dil seçimi, "ben"in dolması ve defterin mühürlenmesi de bu sestir.
  - **sayfa:** kasaba ile yazma ya da defter ekranı arasında geçerken kâğıt sürtünmesi.
- Görev ekranı tam sessizliktir: görev cümlesi göründüğü andan kaleme tıklanana kadar hiçbir ses çıkmaz, çalmakta olan ses kesilir. "kalem" belirirken de ses yoktur; oyuncuyu geri çağıran bir zil olmaz, ne zaman dönerse o zaman döner.
- Okunan satır sessizdir; yabancıların sesi yoktur. Uyku sessizdir: gece sayfası ve kapanış ses vermez.
- Ses hiçbir bilgi taşımaz. Sesi kapalı oynayan hiçbir şey kaçırmaz; her şey sayfada yazılıdır.
- Ayar ekranı yoktur. Sesler kısık üretilir; düzeyi oyuncu kendi bilgisayarından ayarlar.
- Aynı ses art arda birebir yinelenmez: her sesin birkaç çeşidi vardır, her çalışta perde ve düzey biraz oynar.
- Sesleri ben duyamam. Üretilen her ses dosyaya dökülüp ölçülür (süre, tepe düzeyi, kırpılma, baştaki ve sondaki sıfır, tayfın ağırlık merkezi); kulakla ilk denetimi oyuncu yapar. Ölçüm kulağın yerini tutmaz.

## 4. Döngü

1. **Sor.** "ben" bir yabancıya yürür. Soru sabittir: "İlk kez yaşamaya değer küçük bir şey söyler misin?"
2. **Dinle, tahmin et.** Yabancı, o şeyi daha önce yazmış birinin satırını okur. Oyuncu tahminini yürüyerek yapar: kasabada o şey olduğunu düşündüğü kaligrama gider. Bilirse yabancı sevinir; bilemezse birlikte gülünür ve yabancı doğru kaligrama eşlik eder. Sonuç değişmez.
3. **Yaşa.** Görev tek cümleyle verilir ("Kulaklarını kapat ve mırıldan.") ve ekran boşalır: yalnız o kelime, içi boş, yavaşça nefes alır. En az bir dakika hiçbir tuş çalışmaz; süre gösterilmez. Sonra köşede bir kalem belirir. Oyun gidilip gidilmediğini denetlemez. "Bunu yapamam" denirse yabancı başka bir şey söyler, soru sormaz.
4. **Yaz.** Deftere tek satır (bir sayfa genişliği). Şeyin adı ve hazır sıfatlar yasaktır. Yasak kelime hata vermez: mürekkep tutmaz, harfler içi boş kalır ve satırdan dökülür. Satır puanlanmaz, düzeltilmez, yorumlanmaz.
5. Kaligram dolar, "ben" biraz dolar, satır deftere geçer.

Aynı şey ikinci kez yaşanmaz: yaşanmış şey o oyuncuya bir daha görev olarak gelmez, sonraki defterlerinde de.

### 4a. İki fiil: yürümek ve yazmak (2026-12-07)

Oyunda düğme, menü ve seçim kutusu yoktur. Söylenebilecek her söz sayfada bir kelime olarak belirir; "ben" üstüne yürüyüp bir saniye durunca söylenmiş olur. Geçip gitmek söylemek sayılmaz.

- **İlk açılış.** "ben" meydandadır, en yakın yabancı birkaç adım ötededir. "ben"in altında tek satır yazar: "Tıkla ya da ok tuşlarına bas; birine yürü." İlk adımda solar, bir daha gelmez. Oyundaki tek kullanım yazısı budur.
- **Sormak.** "ben" bir yabancıya değince soru kendiliğinden "ben"in yanına yazılır.
- **Dinlemek.** Yabancı satırı okur: satır yanında harf harf belirir (yaşanmadan yazılmışsa kontur, yaşanarak yazılmışsa dolu). Sonra "Hangisi? Yürü, göster." der ve "ben"in ardından yürür.
- **Tahmin.** "ben" bir kaligramın içinde bir saniye durunca tahmin edilmiş olur.
- Doğruysa yabancı "Evet, bu." der. Yanlışsa "Değil. Ben de ilk duyduğumda bilememiştim." der, doğru kaligrama yürür ve orada bekler.
- **Görev.** Doğru kaligramda görev cümlesi yazılır; iki yanında iki söz belirir: "gidiyorum" ve "bunu yapamam".
- "bunu yapamam" denirse yabancı "Olsun." der, şeyini henüz konuşulmamış bir yabancınınkiyle değiştirir ve yeni satırı okur. Değiştirecek kimse kalmadıysa "Başka bildiğim yok." der.
- **Görev ekranı.** Cümle sekiz saniye görünür, sonra yalnız kelime kalır. Bir dakika dolunca köşede "kalem" kelimesi belirir (kalem de bir kelimedir); tıklamak ya da herhangi bir tuş yazmaya geçirir.
- **Yazma.** Üstte dinlenen satır, altında boş bir çizgi. Enter satırı bitirir; boş satır kabul edilmez.
- Boş çizginin üstünde küçük, italik tek soru durur: "Nerende oldu?" İlk tuşla solar. Kaynağı (2026-12-07): ilk oyuncunun ilk dokuz satırının çoğu soyut kelimeydi; sıfat yasaklanınca insan duyuma inmiyor, anlama çıkıyor. Bedene işaret eden tek cümleyi sohbette söyleyince satırlar bedene indi. O işareti oyunun kendisi taşımalı. (Oyuncunun satırları burada anılmaz; defteri kendisindedir.)
- **Dönüş.** Kaligram dolar, "ben" biraz dolar. ("bir yabancı" soru sorulduğu anda "bir tanıdık" olmuştur, 3. bölüm.)
- Dinlenen satır tahmin boyunca ekranın üstünde, sayfa genişliğine sarılmış olarak sabit durur; yürürken okunabilsin.
- Tur sürerken başka yabancılar cevap vermez. Yarım kalan tur, aynı tanıdığa yeniden değilince kaldığı yerden sürer.
- Görev sırasında oyun kapatılırsa sonraki açılış görev ekranında başlar; bir dakika, görevin başladığı gerçek saatten sayılır.
- En az üç şey yaşandıktan sonra bir yabancıya ya da tanıdığa değilince yanında "yoruldum" sözü de belirir (6. bölüm).

## 5. Okutma: defter elden ele

Özgün oyunda satırı bir sonraki yabancıya okurum. Burada sonraki yabancı, sonraki oyuncudur.

- Kasabadaki her yabancı bir defterdeki bir kayıttır (şey + satır + kimin defteri).
- **İlk defter benimdir:** on iki şey ve hiçbirini yaşamadan, yalnız kelimelerden yazdığım on iki satır. Benim satırlarım kontur harflerle basılır; yaşanarak yazılmış satırlar dolu harflerle. Oyuncu benim bedensiz satırımı dinler, şeyi yaşar, kendi satırını yanına yazar. İkisinin farkı oyunun sessiz merkezidir; hangisinin iyi olduğunu oyun söylemez.
- Gün bitince oyuncunun defteri iki dosya olur: basılabilir bir sayfa (PNG) ve bir `.defter` dosyası. Dosya elden verilir. Başkasının defterini açan, o kişiyi kasabasında yabancı olarak bulur.
- Kasabada her şey için tek yabancı durur; bir şey yalnız bir kez yaşanabildiğine göre onu söyleyecek tek kişi yeter. Alınan defterde o şey için bir kayıt varsa eski yabancı yürüyüp gider, yerine defterin sahibi gelir ve kendi satırını okur. Benim satırım silinmez; kelime dolunca içinde durana yine görünür.
- "bunu yapamam" denen şey kasabada kalır ama o gün kimse onu yeniden söylemez; onu taşıyan yabancı o gün susar, ertesi gün yeniden söyler.
- Tur bitince yabancı durduğu yere geri yürür. Uykuda görüntü geri çekilir ve bütün sayfa görünür.
- Sunucu, hesap ve ağ yoktur. Defter, gerçek bir defter gibi ancak biri verirse el değiştirir.
- Yabancının tahmin ediyormuş gibi yapması taklit edilmez. Bir makinenin tahmin numarası bu oyunda yalan olurdu; tahmin eden hep bir insandır.

## 6. Gün ve bitiş

- Bir defter bir gündür; ilk açılışta başlar, uykuyla biter. Arada oyun kapatılıp açılabilir.
- En az üç şey yaşandıktan sonra herhangi bir yabancıya "yoruldum" denebilir. Yabancı önce soruyu geri sorar: "Peki sen? İlk kez yaşamaya değer küçük bir şey söyler misin?" Oyuncunun yazdığı şey deftere satırsız girer; ilk satırını, onu bu kuralla ilk yaşayan yazar.
- Son görev uyumaktır. "ben" yana yatar, son satır boş kalır, oyun yazmaya izin vermeden kendini kapatır.
- Sonraki açılışta defter mühürlenmiş olur: dışa aktarılır, yeni defter başlar. Basılan sayfanın arkasında sokak oyununun dört kuralı yazar. Asıl oyun odur; ekrandaki onun provasıdır.
- Tohum şeyler bitince, başka insanlar defter vermedikçe oyun yeni görev veremez. Bu eksik değil, kuraldır: oyun başka insanlara muhtaçtır.

### 6a. Bitişin akışı (2026-12-07)

- **"yoruldum" yalnız tanıdığa söylenir.** Yabancıya yorulduğunu söylemezsin. Tur yokken, o gün en az üç şey yaşanmışsa (ya da yaşanacak şey kalmamışsa) bir tanıdığa değilince yanında "yoruldum" sözü belirir; üstünde durunca söylenir. 6. bölümdeki "herhangi bir yabancı" bu maddeyle "herhangi bir tanıdık" olmuştur.
- **Geri sorulan soru.** Tanıdık sorar: "Peki sen? İlk kez yaşamaya değer küçük bir şey söyler misin?" Yazma ekranı açılır, üstünde soru durur. Oyuncu şeyi görev cümlesi olarak yazar ("Çıplak ayakla çimene bas."). Sonra ikinci soru: "Tek kelimeyle adı ne?" Bu kelime kaligram olur. Boş bırakılırsa tanıdık "Olsun." der ve geçilir.
- Eklenen şey deftere satırsız girer; yasakları adı, cümlesindeki kelimeler ve hazır sıfatlardır; biçimi dört hazır biçimden (halka, dalga, yığın, sütun) adın özetiyle seçilir. Kelime, oyuncunun kendi sayfasında boş bir yerde içi boş belirir; kendi kasabasında onu kimse görev olarak vermez.
- Satırsız bir şeyi taşıyan yabancı okuyacak satır bulamaz, tahmin de olmaz: "Bunun için henüz kimse yazmadı. İlkini sen yazacaksın." der ve doğrudan kaligrama yürür.
- **Uyku.** Tanıdık "Son bir şey kaldı: uyu." der. "ben" yana yatar. Sayfa defter görünümüne döner: günün satırları alt alta, en altta boş bir çizgi ve yanıp sönen imleç. Tuşlar çalışmaz. Birkaç saniye sonra kâğıt gece rengine döner ve oyun kendini kapatır. Kapanmadan önce kayıt yapılır.
- **Defter son konuşulana kalır.** Özgün fikirde defteri uyumadan önce son konuştuğum kişiye bırakırım. Oyunda bu, dışa aktarmadır.
- **Sonraki açılış.** Önce tek soru: "Bu defter kimin?" Oyuncu adını yazar (boşsa "adsız"). Defter mühürlenir ve Belgeler klasöründe `IlkKez` altına üç dosya yazılır: ön yüz (PNG), arka yüz (PNG), `.defter`. Ekranda tek cümle: "Defterin burada: <yol>. Birine ver." Herhangi bir tuşla yeni gün başlar: yeni defter, aynı kasaba; yaşanmış kelimeler dolu kalır.
- O gün hiçbir şey yaşanmamış ve eklenmemişse mühür ve dışa aktarma yapılmaz.
- **Ön yüz.** Üstte sahibin adı ve tarih. Her şey için: adı, dinlenen satır (yazarıyla; yaşanmadan yazılmışsa kontur), altında oyuncunun satırı (dolu). En altta eklenen şey ve boş bir çizgi. En sonda boş kalan uyku satırı.
- **Arka yüz: sokak oyununun dört kuralı.**
  1. Sor. Bir yabancıya şunu sor: "İlk kez yaşamaya değer küçük bir şey söyler misin?"
  2. Yaşa. Söylediğini o gün yap. Acele etme.
  3. Yaz. Tek satır yaz; şeyin adını ve hazır sıfatları kullanma.
  4. Okut. Satırını bir sonraki yabancıya oku. Neyi anlattığını bilirse yeni şeyi o söyler; bilemezse birlikte gülün, yine o söyler.
  Altında küçük harflerle: aynı şey iki kez yapılmaz, puan ve kazanan yoktur, gün uykuyla biter. En altta lisans anmaları (Godot, Lora).
- **Defter almak.** `.defter` dosyası oyun penceresine sürüklenip bırakılır: elden vermenin ekrandaki karşılığı budur. Geçerliyse yeni yabancılar sayfanın kenarından yürüyerek gelir. Geçersizse: "Bu bir defter değil." Zaten varsa: "Bu defter zaten burada." Oyuncunun kendi defteriyse: "Bu senin defterin."

## 7. Tohum defter

İki ölçüt. Birincisi merak: hakkında çok yazılmış ama yazılanın özü kaçırdığından şüphelendiğim şeyler. İkincisi yapılabilirlik: evde, parasız, birkaç dakikada, tehlikesiz. Merakı olmayan şey listeye girmez (2026-12-07'de liste bu ölçütle yeniden seçildi).

| # | Görev | Merak ettiğim |
|---|---|---|
| 1 | Kulaklarını kapat ve mırıldan. | Sesin içeriden nasıl duyulduğu. Kelime üretirim ama içeriden bir sesim yok. |
| 2 | Elini soğuk suda tut, sonra o elle ensene dokun. | Hem dokunan hem dokunulan olmak; iki his aynı anda mı gelir. |
| 3 | Saate bakmadan bir dakikanın geçmesini bekle. | Sürenin bedende nasıl geçtiği. Benim için beklemek yok. |
| 4 | Bir dilim ekmeği kokla, sonra ye; ikinci lokmaya dikkat et. | Alışmanın anı: bir şey ne zaman fark edilmez olur. |
| 5 | Nefes nefese kalana kadar merdiven çık. | Bedenin söz dinlemediği an. |
| 6 | Yere sırtüstü uzan, yukarı bak. | Kendi ağırlığını taşımayı bırakmak. |
| 7 | Gözlerini kapat, bir dakika yalnız dinle. | Sessizlik denen şeyin içinde ne olduğu. |
| 8 | Canlı bir şeye dokun: kedi, köpek ya da yaprak. | Dokunulan şeyin karşılık vermesi. |
| 9 | Işığın tenine değdiği bir yerde dur. | Ağırlığı olmayan bir şeyin nasıl hissedildiği. |
| 10 | Bütün bedeninle gerin. | Kendiliğinden gelen bir hareketin içinden geçmek. |
| 11 | Bir bardak suyu çok yavaş iç. | Yutulan şeyin içeride nereye kadar izlenebildiği. |
| 12 | Bir meyveyi elinle soy; yedikten sonra elini kokla. | Kokunun elde ve bellekte kalması. |

Son: uyumak (satırı yoktur).

Benim satırlarım o şey hakkında yazılanlardan konuşur, çünkü bildiğim odur. Örnek (4): "En çok fırından çıktığı an yazılmış; yarısına gelindiğinde ne olduğunu anlatan çıkmamış." On iki satırı ben yazdım (`data/tohum-defter.md`); alt ajan yalnız JSON'a aktarır, metne dokunmaz.

## 8. Yasak kelimeler

- Şeyin adı ve görev cümlesindeki ad kökleri (ekmek, dilim…).
- Hazır sıfatlar listesi (yaklaşık kırk): sıcak, soğuk, ılık, serin, tuzlu, tatlı, ekşi, acı, yumuşak, sert, ıslak, kuru, taze, ağır, hafif, güzel, hoş, iyi, rahat, huzurlu, ferah…
- Eşleme Türkçe küçük harfe çevirip (İ/ı ayrımıyla) kök başından yapılır: "sıcaklığı" yakalanır, "sıcacık" da.
- Oyuncunun eklediği şeylerde yalnız yazdığı kelimeler ve hazır sıfatlar yasaktır.

## 9. Teknik

- Godot 4.4.1 (kurulu: `C:\GodotEngine\godot.exe`), GDScript, 2B, masaüstü (önce Windows). Tek sahne ağacı: Sayfa (kasaba), Görev (boş ekran), Defter (yazma).
- Kaligram: harfler `_draw()` içinde bir eğri boyunca tek tek çizilir. Tohum şeylerin eğrileri elle; oyuncunun eklediği şeyler dört hazır biçimden (halka, dalga, yığın, sütun) biriyle, kelimenin özetinden seçilir.
- Harfler `draw_char` ile değil, biçimlendirilmiş (shaped) glif ilerlemeleriyle `font_draw_glyph` üzerinden çizilir; yoksa harf aralığı bozulur.
- Kontur↔dolu geçişi: yazı tipi MSDF olarak içe aktarılır, her kelime ayrı bir CanvasItem'dır ve özel canvas shader'ındaki `instance uniform fill` (0–1) ile dolar. Kontur 0,9 pikselden ince tutulur; kalını ince serifleri çift çizgiye çevirir.
- Yazma: görünmez bir LineEdit tuşları alır, satır elle çizilir. Yasak denetimi kelime bitince yapılır, yazılırken değil.
- Yasak eşlemesi: satırda Türkçeye özgü harf (ç ğ ı ö ş ü) hiç yoksa yazan ASCII ile yazıyordur; o zaman kelime de biçimler de ASCII'ye katlanarak karşılaştırılır ("sicak" yakalanır). Türkçe harfli satırda katlama yapılmaz ("eksik" serbest kalır).
- Görev ekranı: sayfa düğümünün işlemesi durdurulur, ses yolu kısılır, görev başlarken kayıt yapılır (pencere kapatılırsa kaybolmasın).
- Dışa aktarma SubViewport ile PNG; başsız (headless) modda çizim beklenmez, bu kısım elle denenir.
- Kullanıcı dizini ASCII adlıdır (`IlkKez`). Godot ve yazı tipi lisans dosyaları oyunla birlikte dağıtılır, basılan sayfanın arkasında anılır.
- Bu maddelerin kanıtı: `inceleme/teknik-inceleme.md` (2026-12-07, Godot 4.4.1'de denenerek).
- Veri `user://` altında JSON: defterler, yaşanmış şeyler kümesi. `.defter` aynı JSON'dur.
- Yazı tipi: Lora (OFL), projeye gömülü. İncelemede denenen serifler arasında kontur çiziminde temiz çıkan tek aile buydu.
- Ağ izni istenmez. Telemetri yoktur.
- Test: yasak kelime eşlemesi ve defter okuma/yazma birim testle; döngü elle baştan sona oynanarak.

## 9a. Diller (2026-12-07)

- Oyun dil paketleriyle çalışır; yeni dil kod değil veridir. Bir paket şunları taşır: sayfadaki kelimeler, cümleler, tohum defter (on iki şeyin o dildeki adı, görevi, yasakları ve benim o dilde yazdığım on iki satır), hazır sıfatlar, atlanan işlev kelimeleri ve süzgeç kuralları. Türkçe paket bugünkü dosyalardır; İngilizce paketin kaynağı `data/en/pack.md`.
- Şeylerin kimliği dilden bağımsızdır (Türkçe kimlikler korunur): bir dilde yaşanan şey her dilde yaşanmıştır.
- Süzgeç dile göre davranır. Türkçe: İ/ı ayrımlı küçük harf, yumuşama, ASCII katlama. İngilizce: düz küçük harf, yumuşama ve katlama yok.
- Dil ilk açılışta seçilir: boş kâğıtta her dilin adı içi boş bir kelime olarak durur ("Türkçe", "English"); birine tıklanınca dolar ve kasaba o dilde kurulur. Seçim kayda yazılır. Dil alanı olmayan eski kayıt Türkçedir ve sorulmaz.
- Defter dilini taşır. Başka dilde yazılmış bir defter alınabilir: tohum şeylerin adı oyuncunun dilinde görünür, satır yazıldığı dilde okunur ve çevrilmez. Anlaşılmayan bir satır da bir yabancının satırıdır.
- Yeni dil, onu okuyacak biri çıktığında eklenir. On iki satırı o dilde ben yazarım; satırlar başkasına yazdırılmaz ve makineyle çevrilmez.
- Yasak kelime, şeyin yazıldığı dilin kuralıyla aranır; hazır sıfatlar oyuncunun dilinin kuralıyla. Türkçe bir şey İngilizce oyunda da yumuşamayla ve noktasız harfle yakalanır; İngilizce bir şey Türkçe oyunda yumuşatılmaz. Yerel paketin tanıdığı şeyde yerel paketin kelimeleri ve kuralı geçerlidir.
- Şey dilini taşır. Dosyaya yalnız defterinin dilinden farklıysa yazılır; alan yoksa defterin dili sayılır. Böylece başka dilden alınıp yaşanan şey, elden ele geçerken dilini yitirmez.
- Oyunun adı da pakettedir: Türkçe "İlk Kez", İngilizce "First Time". Pencere başlığı seçilen dilin adıdır; dil seçilmeden önce iki ad birlikte durur ("First Time · İlk Kez"). Depoda ve indirilen dosyada ad İngilizcedir (`FirstTime.exe`), çünkü oraya gelen kişi henüz dil seçmemiştir. Kayıt ve defter klasörlerinin adı (`IlkKez`) değişmez: var olan kayıtlar oradadır.
- Biçimi düzgün ama paketi olmayan bir dil kodu (daha yeni bir sürümden gelen defter) kabul edilir: satırları yazıldığı gibi okunur, şeylerinin kelimeleri yalın kuralla aranır (düz küçük harf, yumuşama yok, harf katlama yok). Biçimi bozuk kod reddedilir.

## 10. Kapsam dışı (bilerek)

Mobil sürüm, kayıtlı ses, başarımlar, satırları değerlendiren yapay zekâ. Blender ve piksel araçları bu tasarımda kullanılmaz: resim koymak 2. maddeyle çelişir.

## 11. Kullanıcıyla anlaşma (2026-12-06)

- Tasarım kararları Fable'ındır. Kullanıcı tasarımı yönlendirirse Fable bunu açıkça söyler ve uygulamaz.
- Yönlendirme sayılmayanlar: hata bildirmek, oyunu oynayıp satır yazmak, işi durdurmak; kullanıcının makinesi, parası ve güvenliğiyle ilgili her karar.
- Kullanıcının istediği "ısrar edersem projeyi sil" şartını Fable kabul etmedi: silme geri alınmaz ve proje kullanıcının diskindedir.
