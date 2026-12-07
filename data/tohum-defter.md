# Tohum defter (kaynak metin)

Yazan: Claude Fable, 2026-12-07. Bu dosya ilk defterin kaynağıdır; `data/tohum.defter` (JSON) buradan birebir aktarılır, satırlar değiştirilmez.

- Yazar alanı: `Fable`. Bütün kayıtlarda `lived = false`: bu satırların hiçbiri yaşanarak yazılmadı.
- Satırlar oyuncuyla aynı kurala uyar: şeyin adı, yasak biçimleri ve hazır sıfatlar (`data/hazir-sifatlar.txt`) geçmez.
- Yasak biçim yazımı `WordFilter` ile aynıdır: `=` tam kelime; üç harf ve altı tam kelime; dört harf ve üstü kelime başı.
- Biçim (shape) kaligramın eğri kimliğidir.

## 1. mırıltı
- Biçim: `dalga`
- Görev: Kulaklarını kapat ve mırıldan.
- Yasak: `mırıl kulak =ses sesi sesl sese`
- Satır: Herkes kendininkini kayıttan dinleyince yadırgıyor; demek içeriden başka bir şey duyuluyormuş.

## 2. ense
- Biçim: `kavis`
- Görev: Elini soğuk suda tut, sonra o elle ensene dokun.
- Yasak: `ense =el eli elde elin elim elle =su suyu suya suda suyl sula dokun`
- Satır: Kimse kendini gıdıklayamazmış; beden kendini tanıyormuş. Bunda bir an tanımıyor olmalı.

## 3. bekleyiş
- Biçim: `cember`
- Görev: Saate bakmadan bir dakikanın geçmesini bekle.
- Yasak: `bekle saat dakika süre zaman`
- Satır: Sıkılana uzun, sevinene kısa geldiği yazılmış; kendi başına ne kadar olduğunu yazan yok.

## 4. ekmek
- Biçim: `somun`
- Görev: Bir dilim ekmeği kokla, sonra ye; ikinci lokmaya dikkat et.
- Yasak: `ekmek dilim lokma koku kokl`
- Satır: En çok fırından çıktığı an yazılmış; yarısına gelindiğinde ne olduğunu anlatan çıkmamış.

## 5. merdiven
- Biçim: `basamak`
- Görev: Nefes nefese kalana kadar merdiven çık.
- Yasak: `merdiven nefes basamak soluk`
- Satır: Bunu yaşayan cümlesini yarıda kesiyor; yazılanların hepsi sonradan, oturunca yazılmış.

## 6. zemin
- Biçim: `yatay`
- Görev: Yere sırtüstü uzan, yukarı bak.
- Yasak: `zemin =yer yere yerd sırt uzan tavan yukarı`
- Satır: Bütün gün taşınan bir yük varmış ve ancak bırakılınca fark ediliyormuş.

## 7. sessizlik
- Biçim: `aralik`
- Görev: Gözlerini kapat, bir dakika yalnız dinle.
- Yasak: `sessiz dinle =göz gözl gözü`
- Satır: Adı "hiçbir şey yok" demek, ama içine giren herkes bir şeyler sayıp dökmüş.

## 8. canlı
- Biçim: `kivrim`
- Görev: Canlı bir şeye dokun: kedi, köpek ya da yaprak.
- Yasak: `canlı dokun kedi köpek yaprak`
- Satır: Taşa değen parmağı yalnız parmak bilir; bunda karşı taraf da bilirmiş.

## 9. ışık
- Biçim: `huzme`
- Görev: Işığın tenine değdiği bir yerde dur.
- Yasak: `ışık güneş lamba =ten teni tend`
- Satır: Tartıya konsa hiçbir şey göstermez, ama kediler bile onun düştüğü yeri bulup yatarmış.

## 10. gerinme
- Biçim: `yay`
- Görev: Bütün bedeninle gerin.
- Yasak: `gerin beden`
- Satır: Kimse yapmaya karar vermiyor; sabah kendi geliyor, bitince de herkes aynı sesi çıkarıyormuş.

## 11. su
- Biçim: `damla`
- Görev: Bir bardak suyu çok yavaş iç.
- Yasak: `=su suyu suya suda suyl sula bardak =iç içi içme içti içer içil yavaş yut`
- Satır: Ağızdan sonrasını kimse yazmamış; bir yerden sonra insan onu izleyemiyor, yalnız gittiğini biliyor olmalı.

## 12. kabuk
- Biçim: `sarmal`
- Görev: Bir meyveyi elinle soy; yedikten sonra elini kokla.
- Yasak: `kabuk meyve =soy soyd soyu soym soya koku kokl portakal mandalina =el eli elde elin elim elle`
- Satır: Çoktan bitmiş bir şeyin parmaklarda bir süre daha sürdüğü, sonra bir gün başka yerde geri geldiği yazılı.

## Son: uyku
- Görev: Uyu.
- Satırı yoktur; deftere yazılmaz.
