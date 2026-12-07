extends RefCounted
## WritingLine (src/game/writing_line.gd): expectations come from spec.md sections 4, 4a, 8 and 9.

const SEED: String = "res://data/tohum.defter"
const ZWSP: String = "​"

# --- helpers ---

func _seed_thing(id: String) -> Thing:
	var nb: Notebook = Notebook.load(SEED)
	if nb == null:
		return null
	for e in nb.entries:
		if e.thing.id == id:
			return e.thing
	return null


## thing == null: the ready adjectives only.
func _mk(thing: Thing) -> WritingLine:
	if thing == null:
		return WritingLine.new(WordFilter.new(WritingLine.adjectives()))
	return WritingLine.for_thing(thing)


## Types a text the way the screen does: one character at a time, the field always shows wl.text.
func _type(wl: WritingLine, s: String) -> void:
	for i in s.length():
		wl.input(wl.text + s[i])


## True when the word, finished by a space, falls off a line that starts with `ctx`.
func _falls(thing: Thing, word: String, ctx: String) -> bool:
	var wl: WritingLine = _mk(thing)
	wl.input(ctx + word + " ")
	return wl.dropped.has(word) and wl.text == ctx


func _check_words(t, thing: Thing, ctx: String, words: Array, expect_dropped: bool, label: String) -> void:
	for w: String in words:
		var wl: WritingLine = _mk(thing)
		wl.input(ctx + w + " ")
		if expect_dropped:
			t.ok("%s: '%s' dropped" % [label, w], wl.dropped.has(w) and wl.text == ctx)
		else:
			t.ok("%s: '%s' kept" % [label, w], wl.dropped.is_empty() and wl.text == ctx + w + " ")


# --- suite ---

func run(t) -> void:
	_data(t)
	_while_typing(t)
	_forms(t)
	_ascii(t)
	_limits(t)
	_finish(t)
	_odd_input(t)


func _data(t) -> void:
	var adj: PackedStringArray = WritingLine.adjectives()
	t.ok("adjectives load", adj.size() > 40)
	t.ok("adjectives has sıcak", Array(adj).has("sıcak"))
	t.ok("adjectives keep the exact marker", Array(adj).has("=iyi"))
	t.eq("MAX_CHARS", 120, WritingLine.MAX_CHARS)
	# forms_for: adjectives + banned + name parts (short ones exact)
	var th: Thing = Thing.create("Ay ışığı", "", PackedStringArray(["gece", "=ay"]))
	var forms: Array = Array(WritingLine.forms_for(th, PackedStringArray(["sıcak", "=iyi"])))
	t.ok("forms: adjectives first", forms[0] == "sıcak" and forms[1] == "=iyi")
	t.ok("forms: banned included", forms.has("gece") and forms.has("=ay"))
	t.ok("forms: 2-letter name part exact", forms.has("=Ay"))
	t.ok("forms: long name part as stem", forms.has("ışığı"))
	t.ok("forms: 3-letter part exact", Array(WritingLine.forms_for(Thing.create("kar", "", PackedStringArray()), PackedStringArray())).has("=kar"))
	t.ok("forms: 4-letter part stem", Array(WritingLine.forms_for(Thing.create("kara", "", PackedStringArray()), PackedStringArray())).has("kara"))
	t.eq("forms: empty name adds nothing", 0, WritingLine.forms_for(Thing.create("", "", PackedStringArray()), PackedStringArray()).size())
	t.eq("forms: spaces-only name adds nothing", 0, WritingLine.forms_for(Thing.create("   ", "", PackedStringArray()), PackedStringArray()).size())
	var adj_before: int = adj.size()
	WritingLine.forms_for(th, adj)
	t.eq("forms_for does not grow the shared adjective list", adj_before, WritingLine.adjectives().size())
	# the filter built for a real seed thing
	var ekmek: Thing = _seed_thing("ekmek")
	t.ok("seed thing ekmek found", ekmek != null)
	if ekmek != null:
		var wl: WritingLine = WritingLine.for_thing(ekmek)
		t.ok("for_thing: filter set", wl.filter != null)
		t.eq("fresh line is empty", "", wl.text)
		t.eq("fresh line: nothing dropped", 0, wl.dropped.size())
		t.eq("fresh line: accepted empty", "", wl.accepted_text())
		t.ok("fits unset by default", not wl.fits.is_valid())


func _while_typing(t) -> void:
	var ekmek: Thing = _seed_thing("ekmek")
	# a banned word is kept while it is being typed, every prefix of it
	var wl: WritingLine = _mk(null)
	_type(wl, "Hava ")
	t.eq("typed: Hava + space kept", "Hava ", wl.text)
	var word: String = "sıcaklığı"
	for i in range(1, word.length() + 1):
		wl.input(wl.text.substr(0, 5) + word.substr(0, i))
		t.eq("while typing '%s' nothing falls" % word.substr(0, i), "Hava " + word.substr(0, i), wl.text)
		t.eq("while typing '%s': no drops reported" % word.substr(0, i), 0, wl.last_drops.size())
	t.eq("nothing dropped yet", 0, wl.dropped.size())
	# the space ends the word: it falls
	var drops: Array[Dictionary] = wl.input(wl.text + " ")
	t.eq("space ends the word: text", "Hava ", wl.text)
	t.eq("one drop", 1, drops.size())
	t.eq("drop word", "sıcaklığı", drops[0]["word"])
	t.eq("drop index in typed text", 5, drops[0]["at"])
	t.eq("dropped list", ["sıcaklığı"], Array(wl.dropped))
	t.eq("last_drops mirrors the return", 1, wl.last_drops.size())

	# punctuation ends it too
	for p in [".", ",", ";", "!", "?", ")", "-", "'", "1", "\""]:
		var wp: WritingLine = _mk(null)
		wp.input("Hava sıcak" + p)
		t.ok("punctuation '%s' finishes the word" % p, wp.dropped.has("sıcak") and not wp.text.contains("sıcak"))
	# the last word is checked on finish
	var wf: WritingLine = _mk(null)
	wf.input("Hava sıcak")
	t.eq("unfinished last word kept", "Hava sıcak", wf.text)
	t.ok("finish keeps something", wf.finish())
	t.eq("finish dropped the last word", "Hava", wf.text)
	t.eq("accepted after finish", "Hava", wf.accepted_text())
	t.eq("finish: last_drops word", "sıcak", wf.last_drops[0]["word"])
	t.eq("finish: last_drops index", 5, wf.last_drops[0]["at"])
	t.eq("finish: dropped list", ["sıcak"], Array(wf.dropped))
	t.ok("finish twice is stable", wf.finish())
	t.eq("finish twice: text", "Hava", wf.text)
	t.eq("finish twice: not dropped again", 1, wf.dropped.size())

	# a whole sentence typed character by character: no banned word survives
	if ekmek != null:
		var ws: WritingLine = _mk(ekmek)
		_type(ws, "Bugün hava sıcaktı ve ekmek taze. Güzel, ama ekmeği hiç yemedim")
		ws.finish()
		var acc: String = ws.accepted_text()
		for bad in ["sıcak", "ekmek", "taze", "Güzel", "ekmeği"]:
			t.ok("sentence: '%s' gone" % bad, not acc.contains(bad))
		for good in ["Bugün", "hava", "ve", "ama", "hiç", "yemedim"]:
			t.ok("sentence: '%s' kept" % good, acc.contains(good))
		t.ok("sentence: no double space", not acc.contains("  "))
		t.ok("sentence: no edge spaces", acc == acc.strip_edges())
		t.eq("sentence: five words dropped", 5, ws.dropped.size())

	# pasted multi-word input: all at once, in order, with their positions
	var wp2: WritingLine = _mk(null)
	var dr: Array[Dictionary] = wp2.input("Hava iyi ve sıcak ")
	t.eq("paste: two drops", 2, dr.size())
	t.eq("paste: first word", "iyi", dr[0]["word"])
	t.eq("paste: first index", 5, dr[0]["at"])
	t.eq("paste: second word", "sıcak", dr[1]["word"])
	t.eq("paste: second index", 12, dr[1]["at"])
	t.eq("paste: text", "Hava ve ", wp2.text)
	t.eq("paste: dropped order", ["iyi", "sıcak"], Array(wp2.dropped))
	var wp3: WritingLine = _mk(null)
	wp3.input("sıcak soğuk ılık güzel ")
	t.eq("paste of only banned words leaves nothing", "", wp3.text)
	t.eq("paste of only banned words: four drops", 4, wp3.dropped.size())
	t.ok("paste of only banned words: finish refused", not wp3.finish())
	var wp4: WritingLine = _mk(null)
	wp4.input("a sıcak soğuk b ")
	t.eq("paste: banned run in the middle", "a b ", wp4.text)
	var wp5: WritingLine = _mk(null)
	wp5.input("iyi sıcak")
	t.eq("paste: finished banned goes, unfinished stays", "sıcak", wp5.text)
	t.ok("paste: finish then refuses", not wp5.finish())
	t.eq("paste: finish leaves empty text", "", wp5.text)
	var wp6: WritingLine = _mk(null)
	wp6.input("a iyi sıcak")
	wp6.finish()
	t.eq("paste: two banned words at the end", "a", wp6.accepted_text())

	# backspacing over an earlier word: shortening an earlier word until it IS banned drops it
	var wb: WritingLine = _mk(null)
	wb.input("kuruş yeni")
	t.eq("kuruş is innocent", "kuruş yeni", wb.text)
	wb.input("kuru yeni")
	t.eq("backspace turns an earlier word into 'kuru': it falls", "yeni", wb.text)
	t.eq("backspace drop word", ["kuru"], Array(wb.dropped))
	# backspace of the word being typed is harmless
	var wb2: WritingLine = _mk(null)
	_type(wb2, "Hava sıcak")
	wb2.input("Hava sıca")
	t.eq("backspace inside the last word", "Hava sıca", wb2.text)
	wb2.input("Hava sı")
	wb2.input("Hava sıcağ")
	t.eq("retyping a banned stem is still unfinished", "Hava sıcağ", wb2.text)
	wb2.input("Hava ")
	t.eq("backspace over the whole word", "Hava ", wb2.text)
	t.eq("nothing dropped by backspacing", 0, wb2.dropped.size())
	# deleting everything
	wb2.input("")
	t.eq("select-all delete", "", wb2.text)
	t.eq("select-all delete: no drops", 0, wb2.last_drops.size())
	# editing an earlier word of a line with an unfinished banned last word
	var wb3: WritingLine = _mk(null)
	wb3.input("ab sıcak")
	wb3.input("abc sıcak")
	t.eq("editing an earlier word keeps the unfinished last word", "abc sıcak", wb3.text)


func _forms(t) -> void:
	# --- ready adjectives: dropped, suffixed and softened forms too ---
	var drop_adj: Array = [
		"sıcak", "Sıcak", "SICAK", "sıcaklığı", "sıcağı", "sıcacık", "soğuk", "Soğuktu", "soğuğu", "ılık", "ILIK", "ılığı",
		"serin", "serinlik", "tuzlu", "tuzluyu", "tatlı", "tatlıya", "tatsız", "ekşi", "ekşisi", "lezzet", "lezzeti", "nefis",
		"yumuşak", "yumuşacık", "sert", "serti", "sertleşti", "ıslak", "ıslağı", "ıslandı", "kuru", "Kuru", "kurudu",
		"pürüzlü", "kaygan", "keskin", "ağır", "ağırlığı", "hafif", "hafifçe", "parlak", "parlaklık",
		"karanlık", "karanlığı", "aydınlık", "sessiz", "sessizce", "gürültü", "gürültüsü", "güzel", "güzellik",
		"hoş", "hoşuma", "iyi", "İyi", "iyiydi", "iyilik", "kötü", "kötüydü", "taze", "tazelik", "rahat", "rahatlık",
		"huzur", "huzurlu", "ferah", "ferahlık", "harika", "muhteşem", "muhteşemdi", "garip", "garibi", "tuhaf", "tuhaftı",
		"acı", "acısı", "acıyor", "acım",
	]
	_check_words(t, null, "Çok ", drop_adj, true, "adjective")
	# innocent words that merely contain a form or look like one
	var keep_adj: Array = [
		"kurul", "kuruş", "kurumak", "iyimser", "acıkmış", "acıktı", "hoşça", "hoşgörü", "sertifika", "serçe", "seri",
		"tatil", "tuz", "yumurta", "ağıt", "ağız", "ağaç", "aydın", "hafıza", "nefes", "ılıman", "taşıt", "elma", "ekmek",
		"öyle", "bugün", "hava", "kar", "çok",
	]
	_check_words(t, null, "Öyle ", keep_adj, false, "innocent")
	# exact entries do not extend: the "=" rule
	t.ok("=hoş is exact: hoşça kept", not _falls(null, "hoşça", "Çok ") and _falls(null, "hoş", "Çok "))
	t.ok("=acı is exact: acıkmış kept", not _falls(null, "acıkmış", "Çok ") and _falls(null, "acı", "Çok "))
	t.ok("=sert exact, sertl prefix", _falls(null, "sert", "Çok ") and _falls(null, "sertlik", "Çok ") and not _falls(null, "sertifika", "Çok "))

	# --- the thing's own name and banned forms ---
	var ekmek: Thing = _seed_thing("ekmek")
	if ekmek != null:
		_check_words(t, ekmek, "Çok ", ["ekmek", "Ekmek", "EKMEK", "ekmeği", "EKMEĞİ", "ekmekçi", "dilim", "dilimi", "lokma", "koku", "kokusu", "kokladım"], true, "ekmek")
		_check_words(t, ekmek, "Çok ", ["ekme", "elma", "fırın", "kokteyl", "dilek", "lokanta"], false, "ekmek innocent")
		# sıcak is an adjective so even with the thing's filter it falls
		t.ok("ready adjectives apply to every thing", _falls(ekmek, "sıcak", "Çok "))
	var su: Thing = _seed_thing("su")
	t.ok("seed thing su found", su != null)
	if su != null:
		_check_words(t, su, "Çok ", ["su", "Su", "SU", "suyu", "suya", "suda", "sular", "içme", "içti", "yavaşça", "iç", "bardak", "yut"], true, "su")
		_check_words(t, su, "Çok ", ["susam", "sus", "suç", "için", "içim", "yutmak", "sulu"], false, "su innocent")
	var ense: Thing = _seed_thing("ense")
	t.ok("seed thing ense found", ense != null)
	if ense != null:
		_check_words(t, ense, "Çok ", ["ense", "ensesi", "el", "eli", "elim", "elde", "ellerim", "dokun", "dokundum"], true, "ense")
		_check_words(t, ense, "Çok ", ["elma", "elbise", "ens"], false, "ense innocent")
	# multi-word and short names, capitals
	var deniz: Thing = Thing.create("deniz kenarı", "", PackedStringArray())
	_check_words(t, deniz, "Çok ", ["deniz", "denizi", "DENİZ", "Denizde", "kenarı"], true, "deniz kenarı")
	_check_words(t, deniz, "Çok ", ["denim"], false, "deniz kenarı innocent")
	var ay: Thing = Thing.create("Ay ışığı", "", PackedStringArray())
	_check_words(t, ay, "Çok ", ["ay", "Ay", "AY", "ışığı", "ışığını"], true, "ay ışığı")
	_check_words(t, ay, "Çok ", ["aydın", "ayna", "ayak"], false, "ay ışığı innocent")
	var ilk: Thing = Thing.create("İlk bahar", "", PackedStringArray())
	_check_words(t, ilk, "Çok ", ["ilk", "İlk", "İLK", "bahar", "baharı"], true, "ilk bahar")
	_check_words(t, ilk, "Çok ", ["ilkel", "ilke"], false, "ilk bahar innocent")
	var padded: Thing = Thing.create("  ekmek  ", "", PackedStringArray())
	t.ok("name with padding: stem still banned", _falls(padded, "ekmeği", "Çok "))
	var nameless: Thing = Thing.create("", "", PackedStringArray())
	t.ok("empty name bans nothing but adjectives", not _falls(nameless, "ekmek", "Çok ") and _falls(nameless, "sıcak", "Çok "))
	# blank/odd banned forms are ignored, they must not ban everything
	var odd: Thing = Thing.create("", "", PackedStringArray(["", "=", "  "]))
	var wo: WritingLine = WritingLine.new(WordFilter.new(WritingLine.forms_for(odd, PackedStringArray())))
	wo.input("herhangi bir şey ")
	t.eq("blank forms ban nothing", "herhangi bir şey ", wo.text)
	t.eq("blank forms: no drops", 0, wo.dropped.size())

	# capitals: İ and I keep their own lower case in a line with Turkish letters
	var wc: WritingLine = _mk(null)
	wc.input("ÇOK ILIK İYİ ")
	t.eq("capitals: ILIK and İYİ fall", "ÇOK ", wc.text)
	var wc2: WritingLine = _mk(null)
	wc2.input("Çok İLİK ")
	t.eq("capital İLİK is 'ilik', not 'ılık': kept in a Turkish line", "Çok İLİK ", wc2.text)
	var wc3: WritingLine = _mk(null)
	wc3.input("Çok SICAK ")
	t.eq("capital SICAK in a Turkish line", "Çok ", wc3.text)
	var wc4: WritingLine = _mk(null)
	wc4.input("İyi ")
	t.eq("İyi alone", "", wc4.text)
	var wc5: WritingLine = _mk(null)
	wc5.input("Işık Sıcak ")
	t.ok("Işık kept (not banned), Sıcak falls", wc5.text == "Işık " and wc5.dropped.has("Sıcak"))

	# the ışık seed thing: capital I words
	var isik: Thing = _seed_thing("ışık")
	t.ok("seed thing ışık found", isik != null)
	if isik != null:
		_check_words(t, isik, "Çok ", ["ışık", "Işık", "IŞIK", "ışığı", "güneş", "lamba", "ten", "teni"], true, "ışık")
		_check_words(t, isik, "Çok ", ["ışın", "tent"], false, "ışık innocent")


func _ascii(t) -> void:
	# a line without any Turkish-specific letter is typed in ASCII: forms are folded
	var a: WritingLine = _mk(null)
	a.input("bugun hava sicak ")
	t.eq("ascii: sicak falls", "bugun hava ", a.text)
	t.eq("ascii: dropped word", ["sicak"], Array(a.dropped))
	for w in ["sicak", "SICAK", "Sicak", "sicakligi", "sogukta", "ilik", "ILIK", "eksi", "yumusak", "guzel", "IYI", "iyi", "tuzlu", "nefis", "kotu"]:
		var wa: WritingLine = _mk(null)
		wa.input("bu " + w + " ")
		t.ok("ascii line: '%s' falls" % w, wa.dropped.has(w) and wa.text == "bu ")
	# ascii: the word being typed does not fall until it ends
	var au: WritingLine = _mk(null)
	_type(au, "bu sicak")
	t.eq("ascii: unfinished kept", "bu sicak", au.text)
	au.finish()
	t.eq("ascii: finish drops it", "bu", au.accepted_text())

	# a line WITH a Turkish letter is not folded
	var b: WritingLine = _mk(null)
	b.input("Çok sicak ")
	t.eq("turkish line: sicak is kept", "Çok sicak ", b.text)
	var b2: WritingLine = _mk(null)
	b2.input("Çok eksik ")
	t.eq("turkish line: eksik is kept (not ekşi)", "Çok eksik ", b2.text)
	var b3: WritingLine = _mk(null)
	b3.input("bugün hava sicak ")
	t.eq("a single ü makes the line Turkish: sicak kept", "bugün hava sicak ", b3.text)
	var b4: WritingLine = _mk(null)
	b4.input("Çok ekşi ")
	t.eq("turkish line: real ekşi falls", "Çok ", b4.text)
	# capital I without a dot above is not a Turkish-specific letter
	var c: WritingLine = _mk(null)
	c.input("ILIK ")
	t.eq("ascii: ILIK falls (I is ASCII)", "", c.text)
	var c2: WritingLine = _mk(null)
	c2.input("IYI ")
	t.eq("ascii: IYI falls", "", c2.text)
	# thing forms are folded as well
	var ekmek: Thing = _seed_thing("ekmek")
	if ekmek != null:
		var d: WritingLine = _mk(ekmek)
		d.input("bu ekmegi ")
		t.eq("ascii: ekmegi (ekmeği) falls", "bu ", d.text)
		var d2: WritingLine = _mk(ekmek)
		d2.input("bu ekmek ")
		t.eq("ascii: ekmek falls", "bu ", d2.text)
		var d3: WritingLine = _mk(ekmek)
		d3.input("bu lokma ve kokusu ")
		t.eq("ascii: other forms fall", "bu ve ", d3.text)
	var isik: Thing = _seed_thing("ışık")
	if isik != null:
		var e: WritingLine = _mk(isik)
		e.input("bu isik ")
		t.eq("ascii: isik falls for ışık", "bu ", e.text)
		var e2: WritingLine = _mk(isik)
		e2.input("bu ISIK ")
		t.eq("ascii: ISIK falls for ışık", "bu ", e2.text)
		var e3: WritingLine = _mk(isik)
		e3.input("bu IŞIK ")
		t.eq("a Turkish-letter line: IŞIK falls", "bu ", e3.text)
	var su: Thing = _seed_thing("su")
	if su != null:
		for w in ["su", "SU", "suyu", "ic", "icme"]:
			var f: WritingLine = _mk(su)
			f.input("bir " + w + " ")
			t.ok("ascii su thing: '%s' falls" % w, f.dropped.has(w))
		for w in ["susam", "sus", "icin", "icim", "yutmak"]:
			var f2: WritingLine = _mk(su)
			f2.input("bir " + w + " ")
			t.ok("ascii su thing: '%s' kept" % w, f2.dropped.is_empty() and f2.text == "bir " + w + " ")


func _limits(t) -> void:
	# 120 characters
	var block: String = "abc "
	var full: String = block.repeat(30)
	t.eq("test string is 120 chars", 120, full.length())
	var wl: WritingLine = _mk(null)
	wl.input(full)
	t.eq("120 chars accepted", full, wl.text)
	t.eq("accepted_text of 120 chars", full.strip_edges(), wl.accepted_text())
	var r: Array[Dictionary] = wl.input(full + "z")
	t.eq("121 chars refused: old text kept", full, wl.text)
	t.eq("121 chars refused: no drops reported", 0, r.size())
	# a refused edit with a banned word in it must not drop anything
	var refused: Array[Dictionary] = wl.input(full + "sıcak ")
	t.eq("refused edit keeps old text", full, wl.text)
	t.eq("refused edit drops nothing", 0, refused.size())
	t.eq("refused edit adds nothing to dropped", 0, wl.dropped.size())
	# typing one by one: the 121st key is refused
	var wt: WritingLine = _mk(null)
	_type(wt, "ç".repeat(120))
	t.eq("typed 120 chars", 120, wt.text.length())
	_type(wt, "ç")
	t.eq("typed 121st char refused", 120, wt.text.length())
	_type(wt, " x")
	t.eq("nothing more fits", 120, wt.text.length())
	# deleting makes room again
	wt.input(wt.text.substr(0, 119))
	t.eq("backspace works at the limit", 119, wt.text.length())
	wt.input(wt.text + "ç")
	t.eq("room again after backspace", 120, wt.text.length())
	# a huge paste is refused whole
	var wp: WritingLine = _mk(null)
	wp.input("kısa")
	wp.input("ş".repeat(5000))
	t.eq("5000-char paste refused whole", "kısa", wp.text)
	wp.input("ab ".repeat(100))
	t.eq("300-char multiword paste refused whole", "kısa", wp.text)
	# control characters are not counted and never reach the line
	var wc: WritingLine = _mk(null)
	wc.input("a".repeat(119) + "\u0001" + "b")
	t.eq("control char stripped, 120 chars fit", 120, wc.text.length())
	t.ok("control char not in the text", not wc.text.contains("\u0001"))
	var wc2: WritingLine = _mk(null)
	wc2.input("a\u0001b\u007Fc\u0085d")
	t.eq("control, DEL and C1 characters removed", "abcd", wc2.text)

	# width callback
	var ww: WritingLine = _mk(null)
	ww.fits = func(s: String) -> bool: return s.length() <= 10
	ww.input("abcdefghij")
	t.eq("fits: 10 chars ok", "abcdefghij", ww.text)
	ww.input("abcdefghijk")
	t.eq("fits: 11 chars refused, old text kept", "abcdefghij", ww.text)
	ww.input("abcdefgh")
	t.eq("fits: shorter edit accepted", "abcdefgh", ww.text)
	ww.input("abcdefgh sıcak ")
	t.eq("fits: refused edit with banned word keeps old text", "abcdefgh", ww.text)
	t.eq("fits: nothing dropped by a refused edit", 0, ww.dropped.size())
	var seen: Array = []
	var w2: WritingLine = _mk(null)
	w2.fits = func(s: String) -> bool:
		seen.append(s)
		return true
	w2.input("ab\u0001c")
	t.eq("fits is asked once per input", 1, seen.size())
	t.eq("fits gets the cleaned text", "abc", seen[0])
	var w3: WritingLine = _mk(null)
	w3.fits = func(_s: String) -> bool: return false
	w3.input("a")
	t.eq("a width that refuses everything keeps the line empty", "", w3.text)
	t.ok("refusing everything: finish refused", not w3.finish())
	# the width is judged on the typed text before drops
	var w4: WritingLine = _mk(null)
	w4.fits = func(s: String) -> bool: return s.length() <= 8
	w4.input("sıcak ve")
	t.eq("width check sees the typed text; 8 fits, sıcak falls", "ve", w4.text)
	w4.input("sıcak ve ")
	t.eq("9 typed chars refused although a drop would make it fit", "ve", w4.text)
	# an invalid (unset) callable never refuses
	var w5: WritingLine = _mk(null)
	w5.fits = Callable()
	w5.input("hiç sorun yok")
	t.eq("unset fits: accepted", "hiç sorun yok", w5.text)


func _finish(t) -> void:
	var a: WritingLine = _mk(null)
	t.ok("finish refused on a fresh line", not a.finish())
	t.eq("fresh finish: accepted empty", "", a.accepted_text())
	var b: WritingLine = _mk(null)
	b.input("   ")
	t.eq("blank input: text empty", "", b.text)
	t.ok("blank line refused", not b.finish())
	var b2: WritingLine = _mk(null)
	b2.input(" \t \n ")
	t.ok("whitespace and controls refused", not b2.finish())
	var c: WritingLine = _mk(null)
	c.input("sıcak")
	t.ok("a line that is only a banned word is refused", not c.finish())
	t.eq("…and becomes empty", "", c.text)
	t.eq("…and accepted text is empty", "", c.accepted_text())
	t.eq("…the word is on the dropped list", ["sıcak"], Array(c.dropped))
	var d: WritingLine = _mk(null)
	d.input("sıcak soğuk iyi")
	t.ok("several banned words, empty line refused", not d.finish())
	t.eq("empty after finish", "", d.accepted_text())
	# accepted text is tidy
	var e: WritingLine = _mk(null)
	e.input("  a   b  c  ")
	t.eq("leading spaces never stay on the line", "a   b  c  ", e.text)
	t.eq("accepted: no double or trailing spaces", "a b c", e.accepted_text())
	t.ok("finish true for a real line", e.finish())
	var f: WritingLine = _mk(null)
	f.input("a  sıcak  b  soğuk  ")
	f.finish()
	t.eq("after drops: collapsed", "a b", f.accepted_text())
	t.ok("after drops: no double spaces", not f.accepted_text().contains("  "))
	var g: WritingLine = _mk(null)
	g.input("Hava ")
	t.eq("trailing space is stripped on accept", "Hava", g.accepted_text())
	# spaces left by dropping an ending banned word
	var h: WritingLine = _mk(null)
	h.input("bir iki sıcak")
	h.finish()
	t.eq("trailing banned word leaves no trailing space", "bir iki", h.text)
	# punctuation next to a dropped word stays, no double spaces
	var i: WritingLine = _mk(null)
	i.input("Hava, sıcak, ve iyi.")
	i.finish()
	var acc: String = i.accepted_text()
	t.ok("punctuation line: banned words gone", not acc.contains("sıcak") and not acc.contains("iyi"))
	t.ok("punctuation line: others stay", acc.contains("Hava") and acc.contains("ve"))
	t.ok("punctuation line: no double spaces", not acc.contains("  "))
	# repeated use: dropped accumulates, text does not resurrect
	var j: WritingLine = _mk(null)
	j.input("a sıcak ")
	j.input(j.text + "b soğuk ")
	t.eq("second input keeps first result", "a b ", j.text)
	t.eq("dropped accumulates", ["sıcak", "soğuk"], Array(j.dropped))
	t.eq("last_drops only holds the latest call", 1, j.last_drops.size())


func _odd_input(t) -> void:
	# zero-width characters inside a banned word do not hide it
	for zw in [ZWSP, "‌", "‍", "⁠", "﻿", "­"]:
		var wl: WritingLine = _mk(null)
		var w: String = "sı" + zw + "cak"
		wl.input("Çok " + w + " ve")
		t.eq("zero-width U+%04X inside sıcak: dropped" % zw.unicode_at(0), "Çok ve", wl.text)
		t.eq("zero-width U+%04X: drop word is the typed span" % zw.unicode_at(0), [w], Array(wl.dropped))
		var ekmek: Thing = _seed_thing("ekmek")
		if ekmek != null:
			var we: WritingLine = _mk(ekmek)
			we.input("Çok ek" + zw + "me" + zw + "ği ve")
			t.eq("zero-width U+%04X inside ekmeği: dropped" % zw.unicode_at(0), "Çok ve", we.text)
	# several zero-width characters in a row
	var wm: WritingLine = _mk(null)
	wm.input("Çok s" + ZWSP + ZWSP + "ı‍cak ve")
	t.eq("many zero-width characters inside a word", "Çok ve", wm.text)
	# zero-width characters at the very start of a banned word
	var wz: WritingLine = _mk(null)
	wz.input("Çok " + ZWSP + "sıcak ve")
	t.ok("zero-width before a banned word: still dropped", not wz.text.contains("sıcak"))
	# combining forms: s + cedilla, I + dot above
	var wk: WritingLine = _mk(null)
	wk.input("Çok ekşi ve")
	t.eq("decomposed ş (s + U+0327) in ekşi", "Çok ve", wk.text)
	var wi: WritingLine = _mk(null)
	wi.input("Çok İyi ve")
	t.eq("decomposed İ (I + U+0307) in İyi", "Çok ve", wi.text)
	var wg: WritingLine = _mk(null)
	wg.input("Çok soğ" + "uk ve")
	t.eq("precomposed ğ in soğuk", "Çok ve", wg.text)
	var wgd: WritingLine = _mk(null)
	wgd.input("Çok soğuk ve")
	t.eq("decomposed ğ (g + U+0306) in soğuk", "Çok ve", wgd.text)
	var wu: WritingLine = _mk(null)
	wu.input("Çok güzel ve")
	t.eq("decomposed ü (u + U+0308) in güzel", "Çok ve", wu.text)

	# a zero-width character is not punctuation: a banned word followed only by one is unfinished
	var wt: WritingLine = _mk(null)
	wt.input("Çok sıcak" + ZWSP)
	t.eq("banned word + trailing zero-width is still being typed", "Çok sıcak" + ZWSP, wt.text)

	# invisible-only lines are empty lines
	var wv: WritingLine = _mk(null)
	wv.input(ZWSP + "‍" + ZWSP)
	t.ok("a line of only zero-width characters is refused", not wv.finish())
	var wv2: WritingLine = _mk(null)
	wv2.input("sıcak" + ZWSP + " ")
	t.ok("a line left with only a zero-width char after a drop is refused", not wv2.finish())

	# tabs / newlines in pasted text are word separators, not glue
	var wn: WritingLine = _mk(null)
	wn.input("bugün\tiyi\tgeçti ")
	t.ok("tab-separated paste: 'iyi' still falls", not wn.text.contains("iyi") and wn.dropped.has("iyi"))
	var wn2: WritingLine = _mk(null)
	wn2.input("bugün\nsıcak\nhava ")
	t.ok("newline-separated paste: 'sıcak' still falls", wn2.dropped.has("sıcak"))

	# digits and symbols are separators; a banned word inside is found
	var wd: WritingLine = _mk(null)
	wd.input("3sıcak7 ve")
	t.ok("digits around a banned word: it falls", wd.dropped.has("sıcak"))
	# emoji and astral characters do not break the indices
	var wx: WritingLine = _mk(null)
	wx.input("😀 Çok sıcak ve")
	t.eq("emoji before a banned word", "😀 Çok ve", wx.text)
	t.eq("emoji: drop index counts characters", 6, wx.last_drops[0]["at"] if wx.last_drops.size() > 0 else -1)
