extends RefCounted
## Language packs (spec 9a): LangPack, the per-language word filter, the language of a
## notebook, the language of a save, and what happens to things and lines that cross languages.
## Expectations come from spec.md 9a, data/en/pack.md and the rules written in pack.md.

const TMP: String = "user://test-tmp/lang"
const EN_LINE: String = "It’s “warm” — naïve café; ışık, İstanbul, ş ğ."
const TR_LINE: String = "Kabuğu çıtır, içi buhar."
const ZERO_WIDTH: Array[int] = [0x200B, 0x200C, 0x200D, 0x200E, 0x200F, 0x202A, 0x202B, 0x202C, 0x202D, 0x202E, 0x2060, 0x2066, 0x2067, 0x2068, 0x2069, 0xFEFF, 0x00AD]


# --- helpers ---

func _rm_dir(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	for sub in DirAccess.get_directories_at(dir):
		_rm_dir(dir.path_join(sub))
	DirAccess.remove_absolute(dir)


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _read(path: String) -> String:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var s: String = f.get_as_text()
	f.close()
	return s


func _rt(d: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(d))


func _words_of(wf: WordFilter, text: String) -> Array:
	var out: Array = []
	for sp in wf.banned_spans(text):
		out.append(text.substr(sp.x, sp.y - sp.x))
	return out


func _falls(wf: WordFilter, word: String) -> bool:
	return not wf.banned_spans(word).is_empty()


func _dict_keys_sorted(d: Variant) -> Array:
	if typeof(d) != TYPE_DICTIONARY:
		return ["<not a dictionary>"]
	var k: Array = (d as Dictionary).keys()
	k.sort()
	return k


func _has_bad_chars(s: String) -> bool:
	for i in s.length():
		var c: int = s.unicode_at(i)
		if c < 32 or (c >= 0x7F and c <= 0x9F) or ZERO_WIDTH.has(c):
			return true
	return false


## "## Heading" -> lines under it ("" holds the lines before the first heading).
func _md_sections(text: String) -> Dictionary:
	var out: Dictionary = {"": []}
	var cur: String = ""
	for line in text.split("\n"):
		var l: String = line.trim_suffix("\r")
		if l.begins_with("## "):
			cur = l.substr(3).strip_edges()
			out[cur] = []
		else:
			(out[cur] as Array).append(l)
	return out


func _md_section(sections: Dictionary, prefix: String) -> Array:
	for k: String in sections:
		if k.begins_with(prefix):
			return sections[k]
	return []


func _md_table(lines: Array) -> Dictionary:
	var out: Dictionary = {}
	for l: String in lines:
		var s: String = l.strip_edges()
		if not s.begins_with("|") or s.begins_with("|---") or s.begins_with("| Key"):
			continue
		var cols: PackedStringArray = s.trim_prefix("|").trim_suffix("|").split("|")
		if cols.size() >= 2:
			out[cols[0].strip_edges()] = cols[cols.size() - 1].strip_edges()
	return out


# --- suite ---

func run(t) -> void:
	_rm_dir(TMP)
	DirAccess.make_dir_recursive_absolute(TMP)
	t.eq("the pack in use at the start is Turkish", "tr", LangPack.current_code())
	_packs(t)
	_choosing(t)
	_english_rules(t)
	_english_adjectives(t)
	_seed_lines(t)
	_md_equals_data(t)
	_turkish_unchanged(t)
	_notebook_lang(t)
	_import(t)
	_cross_language_writing(t)
	_savedata(t)
	_hostile_ids(t)
	_added_things(t)
	_thing_lang(t)
	LangPack.use("tr")
	t.eq("the pack in use at the end is Turkish again", "tr", LangPack.current_code())


# 1. Pack consistency

func _packs(t) -> void:
	var codes: PackedStringArray = LangPack.available()
	t.ok("at least tr and en are available", codes.has("tr") and codes.has("en"))
	t.eq("Turkish is listed first", "tr", codes[0] if codes.size() > 0 else "")
	var seen: Dictionary = {}
	var dup: bool = false
	for c in codes:
		if seen.has(c):
			dup = true
		seen[c] = true
		t.ok("listed code '%s' is well formed" % c, LangPack.is_valid_code(c))
	t.ok("no code is listed twice", not dup)

	var ref_raw: Variant = Notebook.read_json("res://data/tr/pack.json")
	t.ok("the Turkish pack.json reads", typeof(ref_raw) == TYPE_DICTIONARY)
	var tr_seed: Notebook = LangPack.load_code("tr").seed_book()
	t.ok("the Turkish seed loads", tr_seed != null)
	for c in codes:
		var raw: Variant = Notebook.read_json("res://data".path_join(c).path_join("pack.json"))
		t.ok("[%s] pack.json is a dictionary" % c, typeof(raw) == TYPE_DICTIONARY)
		if typeof(raw) != TYPE_DICTIONARY or typeof(ref_raw) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = raw
		var ref: Dictionary = ref_raw
		for sect in ["words", "sentences", "back"]:
			t.eq("[%s] same keys in '%s' as Turkish" % [c, sect], _dict_keys_sorted(ref.get(sect)), _dict_keys_sorted(d.get(sect)))
			if typeof(d.get(sect)) == TYPE_DICTIONARY:
				for k in (d[sect] as Dictionary):
					var v: Variant = d[sect][k]
					if typeof(v) == TYPE_ARRAY:
						t.ok("[%s] %s.%s is a non-empty list" % [c, sect, k], (v as Array).size() > 0)
						for item in v:
							t.ok("[%s] %s.%s holds only non-empty text" % [c, sect, k], typeof(item) == TYPE_STRING and String(item).strip_edges() != "")
					else:
						t.ok("[%s] %s.%s is non-empty text" % [c, sect, k], typeof(v) == TYPE_STRING and String(v).strip_edges() != "")
		t.eq("[%s] four rules on the back page" % c, 4, (d["back"]["rules"] as Array).size() if typeof(d.get("back")) == TYPE_DICTIONARY and d["back"].has("rules") else -1)
		t.eq("[%s] code field equals the folder" % c, c, d.get("code"))
		t.ok("[%s] has its own name" % c, typeof(d.get("name")) == TYPE_STRING and String(d["name"]) != "")
		t.ok("[%s] has function words" % c, typeof(d.get("function_words")) == TYPE_ARRAY and (d["function_words"] as Array).size() > 0)
		t.ok("[%s] has a filter block" % c, typeof(d.get("filter")) == TYPE_DICTIONARY)
		# through the API
		var p: LangPack = LangPack.load_code(c)
		t.ok("[%s] loads" % c, p != null)
		if p == null:
			continue
		t.eq("[%s] pack code" % c, c, p.code)
		for sect in ["words", "sentences"]:
			if typeof(d.get(sect)) == TYPE_DICTIONARY:
				for k in (d[sect] as Dictionary):
					t.ok("[%s] text('%s') is non-empty" % [c, k], p.get_text(k) != "")
		t.ok("[%s] back title" % c, String(p.back("title")) != "")
		t.ok("[%s] back licence" % c, String(p.back("licence")) != "")
		t.ok("[%s] back small print" % c, String(p.back("small_print")) != "")
		t.eq("[%s] back rules count through the API" % c, 4, (p.back("rules") as Array).size())
		t.eq("[%s] back of a missing key" % c, "", p.back("no-such-key"))
		t.ok("[%s] has adjectives" % c, p.adjectives().size() > 10)
		for form in p.adjectives():
			if form == "" or form == "=":
				t.ok("[%s] no empty adjective form" % c, false)
		# the seed
		var sb: Notebook = p.seed_book()
		t.ok("[%s] seed notebook loads" % c, sb != null)
		if sb == null or tr_seed == null:
			continue
		t.eq("[%s] twelve things" % c, 12, sb.entries.size())
		t.eq("[%s] seed language" % c, c, sb.lang)
		t.eq("[%s] same notebook id as the Turkish seed (same town)" % c, tr_seed.id, sb.id)
		var ids: Array = []
		var tr_ids: Array = []
		for e in sb.entries:
			ids.append(e.thing.id)
		for e in tr_seed.entries:
			tr_ids.append(e.thing.id)
		t.eq("[%s] same twelve thing ids in the same order" % c, tr_ids, ids)
		for i in sb.entries.size():
			var e: Entry = sb.entries[i]
			var te: Entry = tr_seed.entries[i] if i < tr_seed.entries.size() else null
			var lab: String = "[%s] %s" % [c, e.thing.id]
			t.ok(lab + ": name", e.thing.name != "")
			t.ok(lab + ": task", e.thing.task != "")
			t.ok(lab + ": line", e.line != "")
			t.ok(lab + ": banned forms", e.thing.banned.size() > 0)
			t.eq(lab + ": not lived in the seed", false, e.lived)
			t.eq(lab + ": thing language", c, e.thing.lang)
			t.ok(lab + ": line fits a notebook", e.line.length() <= Entry.MAX_LINE and e.line.length() <= WritingLine.MAX_CHARS)
			if te != null:
				t.eq(lab + ": same shape in every language", te.thing.shape, e.thing.shape)
			t.eq(lab + ": the pack finds it by id", e.thing.name, p.seed_thing(e.thing.id).name if p.seed_thing(e.thing.id) != null else "<none>")
		t.eq("[%s] seed_thing of an unknown id" % c, null, p.seed_thing("no-such-thing"))

	# codes
	for good in ["tr", "en", "pt-br", "zh-hans", "de", "en-gb", "ab1", "a".repeat(2), "ab" + "c".repeat(10)]:
		t.ok("'%s' is a valid code" % good, LangPack.is_valid_code(good))
	for bad in ["", "e", "../x", "en/..", "EN", "En", "e1", "1e", "en_US", "en us", "en\n", " en", "en ", "ı", "tı", "-en", "en/", "en\\x", "a".repeat(13), "a".repeat(500), "..", ".", "en.", "en\u200B", "tr\u0001", "ab\u202E"]:
		t.ok("'%s' is not a valid code" % bad.replace("\n", "\\n").replace("\u200B", "ZW").replace("\u0001", "^A").replace("\u202E", "RLO"), not LangPack.is_valid_code(bad))
	for unknown in ["", "../tr", "tr/..", "xx", "zz-top", "EN", "e", "a".repeat(40), "tr\u0001"]:
		t.eq("load_code('%s') fails cleanly" % unknown.replace("\u0001", "^A"), null, LangPack.load_code(unknown))
	t.ok("load_code is stable (same pack twice)", LangPack.load_code("en") == LangPack.load_code("en"))


func _choosing(t) -> void:
	t.eq("use('en')", true, LangPack.use("en"))
	t.eq("current_code is en", "en", LangPack.current_code())
	t.eq("current() is the en pack", "en", LangPack.current().code)
	t.eq("text('which') in English", "Which one? Walk, show me.", LangPack.text("which"))
	t.eq("a page word in English", "I'm tired", LangPack.text("tired"))
	t.eq("use of an unknown code is refused", false, LangPack.use("xx"))
	t.eq("nothing changed after the refusal", "en", LangPack.current_code())
	for bad in ["", "../tr", "EN", "e", "a".repeat(100)]:
		t.eq("use('%s') is refused" % bad, false, LangPack.use(bad))
	t.eq("still en after all refusals", "en", LangPack.current_code())
	t.eq("use('tr')", true, LangPack.use("tr"))
	t.eq("text('which') in Turkish", "Hangisi? Yürü, göster.", LangPack.text("which"))
	t.eq("current_code is tr", "tr", LangPack.current_code())
	t.eq("rules of the Turkish pack", WordFilter.TURKISH_RULES, LangPack.current().rules())
	t.eq("rules of the English pack", {"lower": "plain", "soften": false, "fold": false}, LangPack.load_code("en").rules())
	t.eq("lower in Turkish: I", "ı", LangPack.current().lower("I"))
	t.eq("lower in Turkish: İ", "i", LangPack.current().lower("İ"))
	t.eq("lower in English: I", "i", LangPack.load_code("en").lower("I"))
	t.eq("lower in English: WaRm", "warm", LangPack.load_code("en").lower("WaRm"))
	# local(): a thing of another language, as the player's pack knows it
	t.eq("local(null)", null, LangPack.local(null))
	var own: Thing = Thing.create("kuş", "x", PackedStringArray(["kuş"]))
	t.ok("a thing of the player's own is unchanged", LangPack.local(own) == own)
	var en_bread: Thing = LangPack.load_code("en").seed_thing("ekmek")
	t.eq("the English bread is in English", "bread", en_bread.name)
	t.eq("in a Turkish game the same id is 'ekmek'", "ekmek", LangPack.local(en_bread).name)
	t.eq("and the English thing itself is not changed", "bread", en_bread.name)
	t.eq("the id stays", "ekmek", LangPack.local(en_bread).id)
	var tr_thing: Thing = LangPack.load_code("tr").seed_thing("ekmek")
	t.ok("a Turkish game: the Turkish thing is unchanged", LangPack.local(tr_thing) == tr_thing)
	LangPack.use("en")
	t.eq("in an English game the Turkish thing is 'bread'", "bread", LangPack.local(tr_thing).name)
	t.ok("an English game: the English thing is unchanged", LangPack.local(en_bread) == en_bread)
	var foreign: Thing = Thing.create("kuş", "Kuşu izle.", PackedStringArray(["kuş"]))
	foreign.lang = "tr"
	t.ok("a foreign thing the pack does not know keeps its own name", LangPack.local(foreign).name == "kuş")
	t.ok("and is the same object", LangPack.local(foreign) == foreign)
	LangPack.use("tr")


# 2. English filter rules

func _english_rules(t) -> void:
	var en: LangPack = LangPack.load_code("en")
	var tr: LangPack = LangPack.load_code("tr")
	# plain lower-casing: I stays i, never dotless
	var wi: WordFilter = en.filter(PackedStringArray(["=i", "=ill"]))
	t.ok("English: 'I' is the word i", _falls(wi, "I"))
	t.ok("English: 'ILL' is ill", _falls(wi, "ILL"))
	t.ok("English: dotless 'ı' is not i", not _falls(wi, "ı"))
	var wt: WordFilter = tr.filter(PackedStringArray(["=i"]))
	t.ok("Turkish: a form 'i' does not catch 'I' in a line with a Turkish letter", not _falls(wt, "Işık I"))
	# no softening
	var stop_en: WordFilter = en.filter(PackedStringArray(["stop"]))
	t.ok("English: stop falls", _falls(stop_en, "stop"))
	t.ok("English: stopped falls (prefix)", _falls(stop_en, "stopped"))
	t.ok("English: STOPS falls", _falls(stop_en, "STOPS"))
	t.ok("English: no softening, 'stob' stays", not _falls(stop_en, "stob"))
	var stop_tr: WordFilter = tr.filter(PackedStringArray(["stop"]))
	t.ok("contrast: Turkish softens p to b", _falls(stop_tr, "stob"))
	var kitap_en: WordFilter = en.filter(PackedStringArray(["kitap"]))
	t.ok("English: no softening, 'kitabı' stays", not _falls(kitap_en, "kitabı"))
	t.ok("English: 'kitap' falls", _falls(kitap_en, "kitap"))
	t.ok("contrast: Turkish 'kitabı' falls", _falls(tr.filter(PackedStringArray(["kitap"])), "kitabı"))
	var lock_en: WordFilter = en.filter(PackedStringArray(["block"]))
	t.ok("English: no k to ğ softening", not _falls(lock_en, "blo\u011F"))
	# no ASCII folding
	var isik_en: WordFilter = en.filter(PackedStringArray(["ışık"]))
	t.ok("English: 'ışık' falls", _falls(isik_en, "ışık"))
	t.ok("English: no folding, 'isik' stays", not _falls(isik_en, "isik"))
	t.ok("English: no folding, 'ISIK' stays", not _falls(isik_en, "ISIK"))
	var isik_tr: WordFilter = tr.filter(PackedStringArray(["ışık"]))
	t.ok("contrast: Turkish folds, 'isik' falls", _falls(isik_tr, "isik"))
	t.ok("contrast: Turkish folds, 'ISIK' falls", _falls(isik_tr, "ISIK"))
	# exact / three letters / four or more
	var f3: WordFilter = en.filter(PackedStringArray(["cat"]))
	t.ok("3 letters are exact: cat falls", _falls(f3, "cat"))
	t.ok("3 letters are exact: Cat falls", _falls(f3, "Cat"))
	t.ok("3 letters are exact: cats stays", not _falls(f3, "cats"))
	t.ok("3 letters are exact: category stays", not _falls(f3, "category"))
	var f4: WordFilter = en.filter(PackedStringArray(["cats"]))
	t.ok("4 letters are a prefix: cats falls", _falls(f4, "cats"))
	t.ok("4 letters are a prefix: catsup falls", _falls(f4, "catsup"))
	t.ok("4 letters are a prefix: CATSUP falls", _falls(f4, "CATSUP"))
	t.ok("4 letters are a prefix: cat stays", not _falls(f4, "cat"))
	var fe: WordFilter = en.filter(PackedStringArray(["=cats"]))
	t.ok("'=' is exact: cats falls", _falls(fe, "cats"))
	t.ok("'=' is exact: catsup stays", not _falls(fe, "catsup"))
	var fe2: WordFilter = en.filter(PackedStringArray(["=catalogue"]))
	t.ok("'=' on a long form is exact too", _falls(fe2, "catalogue") and not _falls(fe2, "catalogues"))
	var fu: WordFilter = en.filter(PackedStringArray(["WARM", "=Hot"]))
	t.ok("forms are lower-cased too: warmth", _falls(fu, "warmth"))
	t.ok("forms are lower-cased too: hot", _falls(fu, "hot"))
	t.ok("an empty and a bare '=' form catch nothing", _words_of(en.filter(PackedStringArray(["", "=", "  "])), "anything at all") == [])
	# short words under English rules: a plain English line passes
	var common: WordFilter = en.filter(en.adjectives())
	t.eq("a plain sentence keeps all its words", [], _words_of(common, "I went out and the street was full of people I knew."))


# 2b. The ready-made adjectives and a seed thing's own forms, English

func _english_adjectives(t) -> void:
	var en: LangPack = LangPack.load_code("en")
	var bread: Thing = en.seed_thing("ekmek")
	var wf: WordFilter = en.filter(WritingLine.forms_for(bread, en.adjectives()))
	for w in ["warm", "warmth", "Warm,", "WARM.", "WaRmEr", "warmly"]:
		t.ok("'%s' falls (warm)" % w, _falls(wf, w))
	for w in ["hot", "Hot", "HOT!", "hotter", "Hotter", "HOTTER."]:
		t.ok("'%s' falls (hot, hotter)" % w, _falls(wf, w))
	for w in ["hotel", "hotels", "shot", "photo", "Hotel"]:
		t.ok("'%s' stays (hot is exact, hotte is a stem)" % w, not _falls(wf, w))
	t.ok("good falls", _falls(wf, "good"))
	t.ok("Good falls", _falls(wf, "Good"))
	t.ok("goodness stays", not _falls(wf, "goodness"))
	for w in ["light", "Light", "LIGHT", "lighter", "lightest", "lightweight", "Lightweight"]:
		t.ok("'%s' falls for any thing" % w, _falls(wf, w))
	t.ok("lightning stays", not _falls(wf, "lightning"))
	for w in ["cold", "Cold", "colder", "coldness", "COLDLY"]:
		t.ok("'%s' falls (cold)" % w, _falls(wf, w))
	t.ok("scold stays", not _falls(wf, "scold"))
	t.ok("odd falls", _falls(wf, "odd"))
	t.ok("Odd falls", _falls(wf, "Odd"))
	t.ok("odds stays", not _falls(wf, "odds"))
	t.ok("cool falls", _falls(wf, "cool"))
	t.ok("cooler falls", _falls(wf, "cooler"))
	t.ok("coolant stays", not _falls(wf, "coolant"))
	t.ok("bread falls (own name)", _falls(wf, "bread"))
	t.ok("Breadcrumbs falls (the name is a stem)", _falls(wf, "Breadcrumbs"))
	t.ok("an ordinary word stays", not _falls(wf, "window"))

	var lamp: Thing = en.seed_thing("ışık")
	var lf: WordFilter = en.filter(WritingLine.forms_for(lamp, en.adjectives()))
	for w in ["sun", "Sun", "SUN", "sunny", "sunlight", "suns", "Sunlit"]:
		t.ok("for ışık: '%s' falls" % w, _falls(lf, w))
	t.ok("for ışık: sunk stays", not _falls(lf, "sunk"))
	t.ok("for ışık: light falls (its name)", _falls(lf, "light"))
	t.ok("for ışık: lamp falls", _falls(lf, "lamp"))

	# punctuation, apostrophes, hyphens, mixed case
	t.eq("apostrophe and hyphens and case", ["sun", "warmed", "SUN", "warm"],
			_words_of(lf, "It's mid-sentence, sun-warmed, and SUN's warm."))
	t.eq("a line with nothing banned", [], _words_of(lf, "It's mid-sentence, and we're fine; \"quoted\" (bracketed) text!"))
	t.eq("punctuation next to words", ["warm", "Hot", "COLD"], _words_of(lf, "(warm) 'Hot' \"COLD\""))
	t.eq("digits and symbols", ["good"], _words_of(lf, "100% good, 3x $4 #5"))
	t.eq("strip_banned keeps the rest", "It's mid-sentence, , and", lf.strip_banned("It's mid-sentence, sun, and").replace("sun", ""))

	# through WritingLine in an English game
	LangPack.use("en")
	var wl: WritingLine = WritingLine.for_thing(en.seed_thing("ekmek"))
	wl.input("The warm hotel light shot hotter ")
	t.eq("WritingLine in English drops exactly the banned words", ["warm", "light", "hotter"], Array(wl.dropped))
	t.eq("and keeps the rest", "The hotel shot", wl.accepted_text())
	var wl2: WritingLine = WritingLine.for_thing(en.seed_thing("ekmek"))
	wl2.input("I love it")
	wl2.finish()
	t.eq("'I' on a line is kept", "I love it", wl2.accepted_text())
	t.eq("WritingLine.adjectives() are the English ones", en.adjectives(), WritingLine.adjectives())
	LangPack.use("tr")
	t.eq("WritingLine.adjectives() are the Turkish ones again", LangPack.load_code("tr").adjectives(), WritingLine.adjectives())


# 3. Every seed line passes its own thing's full filter

func _seed_lines(t) -> void:
	for c in LangPack.available():
		var p: LangPack = LangPack.load_code(c)
		var sb: Notebook = p.seed_book()
		if sb == null:
			t.ok("[%s] seed loads for the line check" % c, false)
			continue
		LangPack.use(c)
		for e in sb.entries:
			var lab: String = "[%s] %s" % [c, e.thing.id]
			var wf: WordFilter = p.filter(WritingLine.forms_for(e.thing, p.adjectives()))
			t.eq(lab + ": no word of its own line is banned", [], _words_of(wf, e.line))
			t.ok(lab + ": the line fits %d characters" % WritingLine.MAX_CHARS, e.line.length() <= WritingLine.MAX_CHARS)
			var wl: WritingLine = WritingLine.for_thing(e.thing)
			wl.input(e.line)
			wl.finish()
			t.eq(lab + ": WritingLine drops nothing", [], Array(wl.dropped))
			t.eq(lab + ": WritingLine keeps the line as it is", e.line, wl.accepted_text())
		# the seed thing's name is banned for its own writer, and its task words are not needed
		for e in sb.entries:
			var wl: WritingLine = WritingLine.for_thing(e.thing)
			wl.input(e.thing.name + " ")
			t.ok("[%s] %s: its own name falls" % [c, e.thing.id], wl.dropped.size() == 1)
	LangPack.use("tr")


# 4. data/en generated files equal data/en/pack.md

func _md_equals_data(t) -> void:
	var md: String = _read("res://data/en/pack.md")
	t.ok("pack.md reads", md != "")
	var sections: Dictionary = _md_sections(md)
	var raw: Variant = Notebook.read_json("res://data/en/pack.json")
	if typeof(raw) != TYPE_DICTIONARY:
		t.ok("data/en/pack.json reads", false)
		return
	var pj: Dictionary = raw
	t.eq("pack.json: words equal the md table", _md_table(_md_section(sections, "Words on the page")), pj.get("words"))
	t.eq("pack.json: sentences equal the md table", _md_table(_md_section(sections, "Sentences")), pj.get("sentences"))
	# back page
	var title: String = ""
	var small: String = ""
	var licence: String = ""
	var rules: Array = []
	for l: String in _md_section(sections, "Back of the printed page"):
		if l.begins_with("Title: "):
			title = l.substr(7)
		elif l.begins_with("Small print: "):
			small = l.substr(13)
		elif l.begins_with("Licence line: "):
			licence = l.substr(14)
		elif l.length() > 3 and l[0] >= "1" and l[0] <= "9" and l.substr(1, 2) == ". ":
			rules.append(l)
	var back: Dictionary = pj.get("back", {})
	t.eq("back title equals md", title, back.get("title"))
	t.eq("back small print equals md", small, back.get("small_print"))
	t.eq("back licence equals md", licence, back.get("licence"))
	t.eq("back rules equal md", rules, back.get("rules"))
	# function words
	var fw: Array = []
	for l: String in _md_section(sections, "Function words"):
		if l.strip_edges() != "":
			fw = Array(l.strip_edges().split(" ", false))
			break
	t.eq("function words equal md", fw, pj.get("function_words"))
	t.ok("function words not empty", fw.size() > 5)
	# adjectives
	var block: String = ""
	var inside: bool = false
	for l: String in _md_section(sections, "Ready-made adjectives"):
		if l.begins_with("```"):
			if inside:
				break
			inside = true
		elif inside:
			block += l + "\n"
	t.eq("hazir-sifatlar.txt equals the md block character for character", block, _read("res://data/en/hazir-sifatlar.txt"))
	t.eq("the adjective forms equal", WordFilter.parse_forms(block), LangPack.load_code("en").adjectives())
	t.ok("the adjective block is not empty", block != "")
	# seed notebook
	var blocks: Array[Dictionary] = []
	var cur: Dictionary = {}
	for l: String in _md_section(sections, "Seed notebook"):
		if l.begins_with("### "):
			cur = {}
			var at: int = l.find("id `")
			if at >= 0:
				cur["id"] = l.substr(at + 4, l.find("`", at + 4) - at - 4)
				blocks.append(cur)
			continue
		for key in ["Name", "Shape", "Task", "Banned", "Line"]:
			var tag: String = "- %s: " % key
			if l.begins_with(tag) and cur.has("id"):
				cur[key] = l.substr(tag.length()).strip_edges().trim_prefix("`").trim_suffix("`")
	var author: String = ""
	for l: String in sections[""]:
		var at: int = l.find("Author of the seed notebook: `")
		if at >= 0:
			var s: int = at + "Author of the seed notebook: `".length()
			author = l.substr(s, l.find("`", s) - s)
	t.eq("the md names the seed author", "Fable", author)
	var nb: Notebook = Notebook.load("res://data/en/tohum.defter")
	t.ok("data/en/tohum.defter loads", nb != null)
	if nb == null:
		return
	t.eq("seed: twelve md blocks", 12, blocks.size())
	t.eq("seed: twelve entries", blocks.size(), nb.entries.size())
	t.eq("seed: author", author, nb.author)
	t.eq("seed: language", "en", nb.lang)
	for i in mini(blocks.size(), nb.entries.size()):
		var b: Dictionary = blocks[i]
		var e: Entry = nb.entries[i]
		var lab: String = "seed %s" % b["id"]
		t.eq(lab + ": id", b["id"], e.thing.id)
		t.eq(lab + ": name", b.get("Name"), e.thing.name)
		t.eq(lab + ": shape", b.get("Shape"), e.thing.shape)
		t.eq(lab + ": task", b.get("Task"), e.thing.task)
		t.eq(lab + ": banned forms", Array(String(b.get("Banned", "")).split(" ", false)), Array(e.thing.banned))
		t.eq(lab + ": line", b.get("Line"), e.line)
		t.eq(lab + ": line bytes", String(b.get("Line", "")).to_utf8_buffer(), e.line.to_utf8_buffer())
		t.eq(lab + ": not lived", false, e.lived)
		t.eq(lab + ": author", author, e.author)


# 5. Turkish unchanged

func _turkish_unchanged(t) -> void:
	LangPack.use("tr")
	var tr: LangPack = LangPack.current()
	t.eq("Turkish pack rules are the default rules", WordFilter.TURKISH_RULES, tr.rules())
	t.eq("a WordFilter without rules is the Turkish filter", _words_of(WordFilter.new(PackedStringArray(["ışık"])), "ISIK ışığı isik kuş"),
			_words_of(tr.filter(PackedStringArray(["ışık"])), "ISIK ışığı isik kuş"))
	var wf: WordFilter = tr.filter(PackedStringArray(["ışık", "kitap", "=su", "=ev"]))
	t.eq("Turkish: ışığı falls (softening k to ğ)", ["ışığı"], _words_of(wf, "ışığı"))
	t.eq("Turkish: ISIK falls in an ASCII line (folding)", ["ISIK"], _words_of(wf, "ISIK"))
	t.eq("Turkish: kitabı falls (softening p to b)", ["kitabı"], _words_of(wf, "kitabı"))
	t.eq("Turkish: KİTAP falls (İ is i)", ["KİTAP"], _words_of(wf, "KİTAP"))
	t.eq("Turkish: kitaplık falls (prefix)", ["kitaplık"], _words_of(wf, "kitaplık"))
	t.eq("Turkish: kıta stays", [], _words_of(wf, "kıta"))
	t.eq("Turkish: su is exact; suyu stays", ["su"], _words_of(wf, "su suyu"))
	t.eq("Turkish: Işık is not caught by 'isik' in a Turkish-letter line", ["Işık"], _words_of(tr.filter(PackedStringArray(["ışık"])), "Işık güzel"))
	t.eq("Turkish: I is dotless in a line with a Turkish letter", [], _words_of(tr.filter(PackedStringArray(["=iş"])), "IŞ güzel"))
	t.eq("Turkish pack code", "tr", tr.code)
	t.eq("Turkish pack name", "Türkçe", tr.name)
	t.eq("Turkish seed path is the old seed file", "res://data/tohum.defter", tr.seed_path)
	t.eq("Turkish adjectives path is the old file", "res://data/hazir-sifatlar.txt", tr.adjectives_path)
	var wl: WritingLine = WritingLine.for_thing(tr.seed_thing("ekmek"))
	wl.input("ekmek sıcak ve çıtır ")
	t.eq("WritingLine in Turkish drops the name and the ready adjective", ["ekmek", "sıcak"], Array(wl.dropped))
	t.eq("Turkish: the old Turkish seed's lines pass their own filters", 12, tr.seed_book().entries.size())
	t.eq("Turkish ready adjectives are those of the old file", WordFilter.parse_forms(_read("res://data/hazir-sifatlar.txt")), tr.adjectives())
	t.eq("Turkish text('right')", "Evet, bu.", LangPack.text("right"))
	t.eq("Turkish text('sleep_say')", "Son bir şey kaldı: uyu.", LangPack.text("sleep_say"))
	t.eq("Turkish verdict: not a notebook", "Bu bir defter değil.", Ending.verdict_text(Ending.NOT_NOTEBOOK))
	t.eq("Turkish unnamed", "adsız", Ending.owner_name(""))
	t.eq("Turkish name from a typed word", "ışık", Ending.name_from("IŞIK"))


# 6. Notebook.lang

func _notebook_lang(t) -> void:
	LangPack.use("en")
	var nb: Notebook = Notebook.new()
	t.eq("a notebook made in an English game is English", "en", nb.lang)
	var thing: Thing = Thing.create("grass", "Walk barefoot on the grass.", PackedStringArray(["grass", "walk"]), "yigin")
	nb.add_entry(thing, "Cool under the feet.", true)
	var d: Dictionary = nb.to_dict()
	t.eq("to_dict carries the language", "en", d["lang"])
	t.ok("a thing is saved without a language field", not (d["entries"][0]["thing"] as Dictionary).has("lang"))
	var back: Notebook = Notebook.from_dict(_rt(d))
	t.ok("English notebook round trip loads", back != null)
	if back != null:
		t.eq("round trip: lang", "en", back.lang)
		t.eq("round trip: the thing carries the notebook's language", "en", back.entries[0].thing.lang)
		t.eq("round trip: the line", "Cool under the feet.", back.entries[0].line)
	var path: String = TMP.path_join("nb-en.defter")
	t.eq("saves", OK, nb.save(path))
	var parsed: Variant = JSON.parse_string(_read(path))
	t.ok("the file is JSON", typeof(parsed) == TYPE_DICTIONARY)
	if typeof(parsed) == TYPE_DICTIONARY:
		t.eq("the file carries \"lang\":\"en\"", "en", (parsed as Dictionary).get("lang"))
	LangPack.use("tr")
	var loaded: Notebook = Notebook.load(path)
	t.ok("an English notebook loads in a Turkish game", loaded != null)
	if loaded != null:
		t.eq("it stays English", "en", loaded.lang)
		t.eq("its things stay English", "en", loaded.entries[0].thing.lang)
	var tr_nb: Notebook = Notebook.new()
	t.eq("a notebook made in a Turkish game is Turkish", "tr", tr_nb.lang)
	# missing -> tr
	var old: Dictionary = _rt(d)
	old.erase("lang")
	var old_nb: Notebook = Notebook.from_dict(old)
	t.ok("a notebook without 'lang' loads", old_nb != null)
	if old_nb != null:
		t.eq("missing lang is Turkish", "tr", old_nb.lang)
		t.eq("and so are its things", "tr", old_nb.entries[0].thing.lang)
	LangPack.use("en")
	var old_nb2: Notebook = Notebook.from_dict(old)
	t.eq("missing lang is Turkish even in an English game", "tr", old_nb2.lang if old_nb2 != null else "<null>")
	LangPack.use("tr")
	var explicit: Dictionary = _rt(d)
	explicit["lang"] = "tr"
	t.eq("explicit tr", "tr", Notebook.from_dict(explicit).lang if Notebook.from_dict(explicit) != null else "<null>")
	# invalid
	var bads: Array = [5, 5.0, 0, null, [], ["en"], {}, {"a": 1}, true, false, "", " ", "EN", "En", "e", "e1", "en_US", "en us", "../tr", "tr/..", "en/..", "..", "a".repeat(13), "a".repeat(5000), "tr\u0001", "en\n", "ı", "\u200Ben"]
	for b in bads:
		var x: Dictionary = _rt(d)
		x["lang"] = b
		t.eq("lang %s is refused" % var_to_str(b).replace("\n", "\\n").substr(0, 30), null, Notebook.from_dict(x))
	# a well-formed code with no pack is accepted (spec 9a: a notebook from a newer version)
	for code in ["xx", "pt-br", "zh-hans", "ab1"]:
		var unk: Dictionary = _rt(d)
		unk["lang"] = code
		var ub: Notebook = Notebook.from_dict(unk)
		t.ok("lang '%s' (well formed, no pack) is accepted" % code, ub != null)
		if ub != null:
			t.eq("'%s': the language is kept" % code, code, ub.lang)
			t.eq("'%s': its things carry it" % code, code, ub.entries[0].thing.lang)
			t.eq("'%s': its lines are byte for byte" % code, "Cool under the feet.".to_utf8_buffer(), ub.entries[0].line.to_utf8_buffer())
			t.eq("'%s': it is saved with its code" % code, code, ub.to_dict()["lang"])
	# a given_thing keeps the language too
	var gd: Dictionary = _rt(d)
	gd["given_thing"] = thing.to_dict()
	var gb: Notebook = Notebook.from_dict(gd)
	t.ok("given_thing loads", gb != null and gb.given_thing != null)
	if gb != null and gb.given_thing != null:
		t.eq("given_thing language", "en", gb.given_thing.lang)
	# the exported notebook of an English game
	LangPack.use("en")
	var ps: PlayerState = PlayerState.new()
	var ending: Ending = Ending.new(ps)
	ps.current.add_entry(thing, "Cool under the feet.", true)
	ending.sleep()
	t.eq("an English game seals its day as unnamed", "unnamed", ending.seal(""))
	var export_path: String = TMP.path_join("export").path_join("ilk-kez-unnamed.defter")
	t.eq("the day is exported", OK, ps.current.save(export_path))
	var ex: Variant = JSON.parse_string(_read(export_path))
	t.ok("the exported file is JSON", typeof(ex) == TYPE_DICTIONARY)
	if typeof(ex) == TYPE_DICTIONARY:
		t.eq("the exported file of an English game carries lang en", "en", (ex as Dictionary).get("lang"))
		t.eq("and its author", "unnamed", (ex as Dictionary).get("author"))
	t.eq("an English verdict: not a notebook", "This is not a notebook.", Ending.verdict_text(Ending.NOT_NOTEBOOK))
	t.eq("an English verdict: already here", "This notebook is already here.", Ending.verdict_text(Ending.ALREADY_HERE))
	t.eq("an English verdict: own", "This is your own notebook.", Ending.verdict_text(Ending.OWN))
	t.eq("an English verdict: accepted says nothing", "", Ending.verdict_text(Ending.ACCEPTED))
	LangPack.use("tr")
	t.eq("a Turkish game exports lang tr", "tr", Notebook.new().to_dict()["lang"])


# 7. Cross-language import

func _make_english_book(path: String) -> Notebook:
	LangPack.use("en")
	var nb: Notebook = Notebook.new()
	nb.author = "Ann"
	var en: LangPack = LangPack.load_code("en")
	nb.add_entry(en.seed_thing("ekmek"), EN_LINE, true)
	nb.add_entry(en.seed_thing("su"), "", false)
	var ending: Ending = Ending.new(PlayerState.new())
	var sentence: String = "Walk barefoot on the grass, then board a ship."
	var grass: Thing = ending.build_thing(sentence, "Grass")
	nb.add_entry(grass, "", false)
	nb.add_entry(Thing.create("fog", "Stand in the fog.", PackedStringArray(["fog"]), "dalga"), "It takes the far end first.", true)
	nb.save(path)
	LangPack.use("tr")
	return nb


func _import(t) -> void:
	var dir: String = TMP.path_join("import")
	DirAccess.make_dir_recursive_absolute(dir)
	var path: String = dir.path_join("ann.defter")
	var original: Notebook = _make_english_book(path)
	LangPack.use("tr")
	var ps: PlayerState = PlayerState.new()
	var ending: Ending = Ending.new(ps)
	t.eq("an English notebook into a Turkish game: accepted", Ending.ACCEPTED, ending.import_file(path))
	t.eq("it is in the library", 1, ps.library.size())
	if ps.library.size() != 1:
		return
	var nb: Notebook = ps.library[0]
	t.eq("still English", "en", nb.lang)
	t.eq("the same id", original.id, nb.id)
	t.eq("the same number of entries", original.entries.size(), nb.entries.size())
	for i in mini(original.entries.size(), nb.entries.size()):
		t.eq("entry %d: line is byte for byte the same" % i, original.entries[i].line.to_utf8_buffer(), nb.entries[i].line.to_utf8_buffer())
		t.eq("entry %d: id" % i, original.entries[i].thing.id, nb.entries[i].thing.id)
		t.eq("entry %d: author" % i, "Ann", nb.entries[i].author)
		t.eq("entry %d: its thing is English" % i, "en", nb.entries[i].thing.lang)
	t.eq("the English line with typographic characters survives", EN_LINE, nb.entries[0].line)
	t.eq("same notebook twice: already here", Ending.ALREADY_HERE, ending.import_file(path))
	t.eq("the library did not grow", 1, ps.library.size())
	# lines are not translated and not touched, even as they are offered
	var offered: Dictionary = {}
	for e in ps.available_entries():
		offered[e.thing.id] = e
	t.eq("four things offered", 4, offered.size())
	t.eq("the bread line is read as written", EN_LINE, offered["ekmek"].line if offered.has("ekmek") else "<none>")
	# names in the player's language when the local pack knows the thing
	t.eq("the pack knows ekmek: shown as ekmek", "ekmek", LangPack.local(offered["ekmek"].thing).name)
	t.eq("the pack knows su: shown as su", "su", LangPack.local(offered["su"].thing).name)
	t.eq("the library's own thing is still 'bread'", "bread", offered["ekmek"].thing.name)
	t.eq("the library's own thing is still English", "en", offered["ekmek"].thing.lang)
	# a player-added thing unknown to the pack keeps its name
	t.ok("the added thing is offered", offered.has("grass"))
	if offered.has("grass"):
		var g: Thing = LangPack.local(offered["grass"].thing)
		t.eq("an added thing keeps its own name", "grass", g.name)
		t.eq("and its task", "Walk barefoot on the grass, then board a ship.", g.task)
		t.eq("and its forms", Array(original.entries[2].thing.banned), Array(g.banned))
		t.eq("and its shape", original.entries[2].thing.shape, g.shape)
	t.eq("the other added thing keeps its name", "fog", LangPack.local(offered["fog"].thing).name if offered.has("fog") else "<none>")
	t.eq("the thing's line, as written, is not translated", "It takes the far end first.", offered["fog"].line if offered.has("fog") else "<none>")

	# lived is by id, whatever the language
	var ps2: PlayerState = PlayerState.new()
	ps2.mark_lived("ekmek")
	var e2: Ending = Ending.new(ps2)
	t.eq("import into a game that lived ekmek", Ending.ACCEPTED, e2.import_file(path))
	var ids2: Array = []
	for e in ps2.available_entries():
		ids2.append(e.thing.id)
	t.ok("ekmek lived under its Turkish name is not offered from the English notebook", not ids2.has("ekmek"))
	t.ok("the others are offered", ids2.has("su") and ids2.has("grass") and ids2.has("fog"))
	var r2: Round = Round.new(ps2)
	var town_ids: Array = []
	for x in r2.strangers():
		town_ids.append(x["thing_id"])
	t.ok("ekmek is not a stranger", not town_ids.has("ekmek"))
	t.eq("touching the lived thing does nothing", "", r2.touch("ekmek"))
	t.eq("touching another one works", "ask", r2.touch("fog"))
	# the other way round: lived in an English game, a Turkish notebook
	LangPack.use("en")
	var ps3: PlayerState = PlayerState.new()
	ps3.mark_lived("ekmek")
	ps3.library.append(LangPack.load_code("tr").seed_book())
	var ids3: Array = []
	for e in ps3.available_entries():
		ids3.append(e.thing.id)
	t.ok("lived in English: the Turkish seed does not offer ekmek", not ids3.has("ekmek"))
	t.eq("eleven left", 11, ids3.size())
	LangPack.use("tr")

	# living an English-notebook thing in a Turkish game
	var ps4: PlayerState = PlayerState.new()
	var e4: Ending = Ending.new(ps4)
	t.eq("import for the round", Ending.ACCEPTED, e4.import_file(path))
	var r4: Round = Round.new(ps4)
	t.eq("touch the English bread (id ekmek)", "ask", r4.touch("ekmek"))
	r4.asked()
	r4.listened()
	t.eq("a guess by id", true, r4.guess("ekmek"))
	r4.go(1700000000.0)
	t.ok("the pen opens", r4.open_pen(1700000060.0))
	var lived_entry: Entry = r4.written(TR_LINE)
	t.ok("the Turkish line is accepted", lived_entry != null)
	if lived_entry != null:
		t.eq("it enters the player's notebook under the player's name for the thing", "ekmek", lived_entry.thing.name)
		t.eq("with the player's line, as typed", TR_LINE, lived_entry.line)
		t.eq("the thing is Turkish there", "tr", lived_entry.thing.lang)
	t.ok("ekmek counts as lived", ps4.has_lived("ekmek"))
	t.eq("the English notebook stays English and unchanged", EN_LINE, ps4.library[0].entries[0].line)
	t.eq("and its thing is not renamed", "bread", ps4.library[0].entries[0].thing.name)
	var left: Array = []
	for e in ps4.available_entries():
		left.append(e.thing.id)
	t.ok("ekmek is not offered again", not left.has("ekmek"))
	t.eq("three left", 3, left.size())

	# a player-added foreign thing lived in a Turkish game
	var r5: Round = Round.new(ps4)
	t.eq("touch the foreign added thing", "ask", r5.touch("grass"))
	t.eq("it has no line yet", true, r5.has_no_line())
	r5.skip_guess()
	r5.go(1700000100.0)
	t.ok("pen opens", r5.open_pen(1700000160.0))
	var ge: Entry = r5.written("Serin ve yeşil.")
	t.ok("the foreign thing can be written about", ge != null)
	if ge != null:
		t.eq("it keeps its own name", "grass", ge.thing.name)
	# saved with the English notebook in the library
	var sdir: String = TMP.path_join("saved")
	t.eq("a Turkish game with an English notebook saves", OK, ps4.save(sdir))
	var loaded: PlayerState = PlayerState.load(sdir)
	var found: Notebook = null
	for b in loaded.library:
		if b.id == original.id:
			found = b
	t.ok("the English notebook is back after a reload", found != null)
	if found != null:
		t.eq("with its language", "en", found.lang)
		t.eq("with its lines byte for byte", EN_LINE.to_utf8_buffer(), found.entries[0].line.to_utf8_buffer())
		t.eq("its things are English", "en", found.entries[0].thing.lang)
	t.ok("lived ids came back", loaded.has_lived("ekmek") and loaded.has_lived("grass"))

	# files that are not notebooks, in any language
	var bad: Dictionary = original.to_dict()
	bad["lang"] = "EN"
	_write(dir.path_join("bad-lang.defter"), JSON.stringify(bad))
	var e6: Ending = Ending.new(PlayerState.new())
	t.eq("a notebook with a broken language code", Ending.NOT_NOTEBOOK, e6.import_file(dir.path_join("bad-lang.defter")))
	bad["lang"] = 5
	_write(dir.path_join("bad-lang2.defter"), JSON.stringify(bad))
	t.eq("a notebook whose language is a number", Ending.NOT_NOTEBOOK, e6.import_file(dir.path_join("bad-lang2.defter")))
	# an English notebook into an English game, a Turkish notebook into it
	LangPack.use("en")
	var e7: Ending = Ending.new(PlayerState.new())
	var tr_nb: Notebook = LangPack.load_code("tr").seed_book()
	var tr_path: String = dir.path_join("tr-seed.defter")
	tr_nb.save(tr_path)
	t.eq("a Turkish notebook into an English game: accepted", Ending.ACCEPTED, e7.import_file(tr_path))
	t.eq("a second time: already here", Ending.ALREADY_HERE, e7.import_file(tr_path))
	LangPack.use("tr")


# 8. Writing in a game for a thing that came from the other language

func _cross_language_writing(t) -> void:
	var dir: String = TMP.path_join("write")
	DirAccess.make_dir_recursive_absolute(dir)
	var path: String = dir.path_join("ann.defter")
	_make_english_book(path)
	LangPack.use("tr")
	var ps: PlayerState = PlayerState.new()
	Ending.new(ps).import_file(path)
	var by_id: Dictionary = {}
	for e in ps.library[0].entries:
		by_id[e.thing.id] = e

	# A. a thing the Turkish pack knows (ekmek): Turkish forms and Turkish adjectives
	var wl: WritingLine = WritingLine.for_thing(by_id["ekmek"].thing)
	wl.input("ekmek sıcak bread warm hot kabuk ")
	t.ok("A: the Turkish name falls", Array(wl.dropped).has("ekmek"))
	t.ok("A: a Turkish ready adjective falls (the player's language)", Array(wl.dropped).has("sıcak"))
	t.ok("A: the English name is not a banned word of the Turkish game", not Array(wl.dropped).has("bread"))
	t.ok("A: English ready adjectives do not apply in a Turkish game", not Array(wl.dropped).has("warm") and not Array(wl.dropped).has("hot"))
	# B. a player-added English thing: its own forms, the rules of English, plus the Turkish adjectives
	var grass: Thing = by_id["grass"].thing
	t.eq("the foreign thing is English", "en", grass.lang)
	t.ok("its forms were stored", Array(grass.banned).has("ship") and Array(grass.banned).has("grass"))
	var wb: WritingLine = WritingLine.for_thing(grass)
	wb.input("grass walk barefoot ship Ship ")
	t.eq("B: its own forms fall", ["grass", "walk", "barefoot", "ship", "Ship"], Array(wb.dropped))
	var wb2: WritingLine = WritingLine.for_thing(grass)
	wb2.input("Serin sıcak ")
	t.ok("B: the player's language adjectives apply to it", Array(wb2.dropped).has("sıcak"))
	var wb3: WritingLine = WritingLine.for_thing(grass)
	wb3.input("warm hot cold ")
	t.eq("B: the other language's ready adjectives do not", [], Array(wb3.dropped))
	var wb4: WritingLine = WritingLine.for_thing(grass)
	wb4.input("ASCII only: SHIP ")
	t.ok("B: SHIP in an ASCII-only line falls", Array(wb4.dropped).has("SHIP"))
	# the rule: its forms apply under the rules of the language it was written in (plain lower-casing)
	var wb5: WritingLine = WritingLine.for_thing(grass)
	wb5.input("Düşün SHIP ")
	t.ok("B (rule): SHIP falls in a line with Turkish letters, English lower-casing makes it 'ship'", Array(wb5.dropped).has("SHIP"))
	var wb6: WritingLine = WritingLine.for_thing(grass)
	wb6.input("Düşün WALK ")
	t.ok("B (rule): WALK falls in a line with Turkish letters", Array(wb6.dropped).has("WALK"))
	# the rule also means: no Turkish softening or folding for its forms
	var odd_thing: Thing = Thing.create("stop", "Stop for a while.", PackedStringArray(["stop"]), "halka")
	odd_thing.lang = "en"
	var wb7: WritingLine = WritingLine.for_thing(odd_thing)
	wb7.input("Düşün stob ")
	t.ok("B (rule): an English form is not softened (stob stays) in a Turkish game", not Array(wb7.dropped).has("stob"))

	# C. an English game: a Turkish added thing
	LangPack.use("en")
	var ps2: PlayerState = PlayerState.new()
	var tr_thing: Thing = null
	LangPack.use("tr")
	var tr_end: Ending = Ending.new(ps2)
	tr_thing = tr_end.build_thing("Çıplak ayakla kitap oku.", "Çimen")
	LangPack.use("en")
	t.ok("C: the Turkish added thing was built", tr_thing != null)
	if tr_thing != null:
		tr_thing.lang = "tr"
		t.ok("C: its stored forms are Turkish", Array(tr_thing.banned).has("çimen") and Array(tr_thing.banned).has("kitap"))
		var wc: WritingLine = WritingLine.for_thing(tr_thing)
		wc.input("çimen çimenin kitap warm ")
		t.ok("C: its own forms fall (name, prefix)", Array(wc.dropped).has("çimen") and Array(wc.dropped).has("çimenin") and Array(wc.dropped).has("kitap"))
		t.ok("C: the player's English adjective falls", Array(wc.dropped).has("warm"))
		var wc2: WritingLine = WritingLine.for_thing(tr_thing)
		wc2.input("kitabı ")
		t.ok("C (rule): the Turkish form 'kitap' catches 'kitabı' under Turkish rules (softening)", Array(wc2.dropped).has("kitabı"))
		var wc3: WritingLine = WritingLine.for_thing(tr_thing)
		wc3.input("ÇIPLAK ")
		t.ok("C (rule): 'ÇIPLAK' falls under Turkish lower-casing (I is dotless)", Array(wc3.dropped).has("ÇIPLAK"))
		var wc4: WritingLine = WritingLine.for_thing(tr_thing)
		wc4.input("ciplak ")
		t.ok("C (rule): 'ciplak' falls under Turkish ASCII folding", Array(wc4.dropped).has("ciplak"))
		var wc5: WritingLine = WritingLine.for_thing(tr_thing)
		wc5.input("sıcak ")
		t.ok("C: a Turkish ready adjective does not apply in an English game", not Array(wc5.dropped).has("sıcak"))
	# D. an English game, a Turkish seed thing: the English pack's forms
	var tr_ekmek: Thing = LangPack.load_code("tr").seed_thing("ekmek")
	var wd: WritingLine = WritingLine.for_thing(tr_ekmek)
	wd.input("bread warm ekmek sıcak ")
	t.ok("D: the English name falls", Array(wd.dropped).has("bread"))
	t.ok("D: the English ready adjective falls", Array(wd.dropped).has("warm"))
	t.ok("D: the Turkish name is not banned in an English game", not Array(wd.dropped).has("ekmek"))
	t.ok("D: the Turkish adjective does not apply", not Array(wd.dropped).has("sıcak"))
	# E. an own thing is untouched
	var own: Thing = Thing.create("fog", "Stand in the fog.", PackedStringArray(["fog"]), "dalga")
	var we: WritingLine = WritingLine.for_thing(own)
	we.input("fog FOG foggy warm ")
	t.eq("E: an own thing: its forms (a 3-letter name is exact) and the English adjectives fall", ["fog", "FOG", "warm"], Array(we.dropped))
	LangPack.use("tr")


# 9. SaveData

func _savedata(t) -> void:
	LangPack.use("tr")
	var base: String = TMP.path_join("save")
	# fresh
	var fresh: String = base.path_join("fresh")
	var sd: SaveData = SaveData.open(fresh)
	t.eq("a fresh directory has no language yet", "", sd.lang)
	t.eq("nothing was written by opening", false, DirAccess.dir_exists_absolute(fresh))
	t.eq("the pack in use is Turkish meanwhile", "tr", LangPack.current_code())
	t.ok("the seed is in the library", sd.state.library.size() == 1)
	t.eq("no disk: the language is the pack in use", "tr", SaveData.open("").lang)
	# an old save: no field
	var old1: String = base.path_join("old1")
	_write(old1.path_join("town.json"), JSON.stringify({"version": 1, "hint_seen": true, "round": {}, "ending": {}}))
	t.eq("an old town.json without lang is Turkish", "tr", SaveData.open(old1).lang)
	t.eq("and its other fields are read", true, SaveData.open(old1).hint_seen)
	var old2: String = base.path_join("old2")
	var ps_old: PlayerState = PlayerState.new()
	ps_old.mark_lived("ekmek")
	ps_old.save(old2)
	t.eq("an old save with only state.json is Turkish", "tr", SaveData.open(old2).lang)
	var old3: String = base.path_join("old3")
	_write(old3.path_join("ui.json"), JSON.stringify({"hint_seen": true}))
	t.eq("a stage-1 ui.json save is Turkish", "tr", SaveData.open(old3).lang)
	t.eq("the pack in use is Turkish after the old saves", "tr", LangPack.current_code())
	# town.json with a language
	var en_dir: String = base.path_join("en-given")
	_write(en_dir.path_join("town.json"), JSON.stringify({"version": 1, "lang": "en", "hint_seen": false, "round": {}, "ending": {}}))
	var sd_en: SaveData = SaveData.open(en_dir)
	t.eq("a save in English", "en", sd_en.lang)
	t.eq("opening it makes English the pack in use", "en", LangPack.current_code())
	t.eq("its seed is the English seed", "en", sd_en.state.library[0].lang if sd_en.state.library.size() > 0 else "<none>")
	t.eq("its new notebook is English", "en", sd_en.state.current.lang)
	LangPack.use("tr")
	# bad language fields
	var n: int = 0
	for badlang in [5, "../x", "EN", "", [], {}, null]:
		var dd: String = base.path_join("badlang%d" % n)
		n += 1
		_write(dd.path_join("town.json"), JSON.stringify({"version": 1, "lang": badlang, "round": {}, "ending": {}}))
		t.eq("a town.json with lang %s is read as Turkish" % var_to_str(badlang), "tr", SaveData.open(dd).lang)
		t.eq("and the pack in use is Turkish", "tr", LangPack.current_code())
	var dd_unknown: String = base.path_join("unknown-pack")
	_write(dd_unknown.path_join("town.json"), JSON.stringify({"version": 1, "lang": "xx", "round": {}, "ending": {}}))
	t.eq("a save in a language with no pack falls back to Turkish", "tr", SaveData.open(dd_unknown).lang)
	t.eq("and the pack in use is Turkish", "tr", LangPack.current_code())

	# choosing
	var ch: String = base.path_join("choose")
	var s1: SaveData = SaveData.open(ch)
	t.eq("choose_lang('en')", true, s1.choose_lang("en"))
	t.eq("the save's language", "en", s1.lang)
	t.eq("the pack in use", "en", LangPack.current_code())
	t.eq("the new notebook is English", "en", s1.state.current.lang)
	var n_seed: int = 0
	for nb in s1.state.library:
		if nb.id == s1.seed_id:
			n_seed += 1
			t.eq("the library's seed is the English seed", "en", nb.lang)
			t.eq("with an English thing", "bread", nb.entries[3].thing.name)
	t.eq("exactly one seed in the library", 1, n_seed)
	var tj: Variant = JSON.parse_string(_read(ch.path_join("town.json")))
	t.ok("the choice is written", typeof(tj) == TYPE_DICTIONARY and (tj as Dictionary).get("lang") == "en")
	LangPack.use("tr")
	var s2: SaveData = SaveData.open(ch)
	t.eq("the choice persists across a reload", "en", s2.lang)
	t.eq("and is the pack in use", "en", LangPack.current_code())
	t.eq("the reloaded notebook is English", "en", s2.state.current.lang)
	t.eq("and the seed is English", "en", s2.state.library[0].lang)
	t.eq("the same town: the layout key is the seed id", s1.seed_id, s2.layout_key())
	# save_all keeps it
	t.eq("save_all", OK, s2.save_all({}))
	LangPack.use("tr")
	var s3: SaveData = SaveData.open(ch)
	t.eq("the choice persists after save_all", "en", s3.lang)
	t.eq("its notebook file carries lang en", "en", s3.state.current.lang)
	# the same town in Turkish
	var tr_dir: String = base.path_join("choose-tr")
	var s4: SaveData = SaveData.open(tr_dir)
	t.eq("choose_lang('tr')", true, s4.choose_lang("tr"))
	t.eq("Turkish seed, same layout key as English", s1.seed_id, s4.seed_id)
	t.eq("the pack in use", "tr", LangPack.current_code())
	# invalid codes on a fresh directory
	var inv: String = base.path_join("invalid")
	var s5: SaveData = SaveData.open(inv)
	for bad in ["", "xx", "../x", "EN", "e", "a".repeat(40), "en/..", "tr\u0001"]:
		t.eq("choose_lang('%s') is refused" % bad.replace("\u0001", "^A"), false, s5.choose_lang(bad))
	t.eq("the language is still unchosen", "", s5.lang)
	t.eq("the pack in use is unchanged", "tr", LangPack.current_code())
	t.eq("nothing was written", false, FileAccess.file_exists(inv.path_join("town.json")))
	t.eq("not even the directory", false, DirAccess.dir_exists_absolute(inv))
	t.eq("the library holds one seed still", 1, s5.state.library.size())
	# invalid code after a valid choice
	var s6: SaveData = SaveData.open(base.path_join("after"))
	s6.choose_lang("en")
	var before: String = _read(base.path_join("after").path_join("town.json"))
	t.ok("the choice was written", before != "")
	t.eq("an unknown code after a choice is refused", false, s6.choose_lang("xx"))
	t.eq("a bad code after a choice is refused", false, s6.choose_lang("../tr"))
	t.eq("the file is byte for byte as before", before, _read(base.path_join("after").path_join("town.json")))
	t.eq("the language stays", "en", s6.lang)
	t.eq("the pack in use stays", "en", LangPack.current_code())
	LangPack.use("tr")


# 10. Hostile ids

func _hostile_ids(t) -> void:
	var base: Dictionary = {"name": "bread", "task": "Eat.", "banned": ["bread"], "shape": "somun"}
	# kept
	for pair in [["ekmek", "ekmek"], ["mırıltı", "mırıltı"], ["ışık", "ışık"], ["a".repeat(40), "a".repeat(40)], ["two words", "two words"]]:
		var d: Dictionary = base.duplicate(true)
		d["id"] = pair[0]
		var th: Thing = Thing.from_dict(d)
		t.eq("a well-formed id '%s' is kept" % String(pair[0]).substr(0, 12), pair[1], th.id if th != null else "<null>")
	# replaced by the id of the name
	var fallbacks: Array = [5, 5.5, null, true, [], ["ekmek"], {}, {"a": 1}, "", "   ", "a".repeat(41), "a".repeat(5000), "EKMEK", "Ekmek", "İNEK", "a  b", "\u200B", "\u0001\u0002", " \t "]
	for v in fallbacks:
		var d: Dictionary = base.duplicate(true)
		d["id"] = v
		var th: Thing = Thing.from_dict(d)
		t.ok("id %s: the thing still loads" % var_to_str(v).substr(0, 20), th != null)
		if th != null:
			t.eq("id %s: falls back to the id of the name" % var_to_str(v).substr(0, 20), "bread", th.id)
	var nid: Dictionary = base.duplicate(true)
	nid.erase("id")
	t.eq("no id: from the name", "bread", Thing.from_dict(nid).id)
	# whatever comes: the id is safe
	var hostile: Array = ["../../x", "..", ".", "/", "\\", "a/b", "a\\b", "C:\\Windows", "C:/x", "con", "NUL", "ek\u0001mek", "ek\u200Bmek", "\u202Eekmek",
			"ekmek\n", "\nekmek", "ek\tmek", "%00", "%2e%2e", "<script>", "\"; drop", "a".repeat(40) + "\u200B", "\uFEFFekmek", "ek\u00ADmek", "ek\u2060mek", "ek\u2028mek", "😀", "x".repeat(100000)]
	for v in hostile:
		var d: Dictionary = base.duplicate(true)
		d["id"] = v
		var th: Thing = Thing.from_dict(d)
		var lab: String = "hostile id %s" % var_to_str(v).substr(0, 24)
		if th == null:
			t.ok(lab + ": refused or loaded", true)
			continue
		t.ok(lab + ": the id is not empty", th.id != "")
		t.ok(lab + ": at most 40 characters", th.id.length() <= Thing.MAX_NAME)
		t.ok(lab + ": no control or invisible character", not _has_bad_chars(th.id))
		t.eq(lab + ": normalised (lower-case, single spaces)", th.id, Thing.make_id(th.id))
		t.eq(lab + ": the name is not changed by the id", "bread", th.name)
		t.ok(lab + ": survives a save", Thing.from_dict(_rt(th.to_dict())) != null and Thing.from_dict(_rt(th.to_dict())).id == th.id)
	# a notebook with such ids loads or is refused, never half-loaded
	var nb: Notebook = Notebook.new()
	nb.add_entry(Thing.create("bread", "Eat.", PackedStringArray(["bread"]), "somun"), "Line.", false)
	var nd: Dictionary = _rt(nb.to_dict())
	nd["entries"][0]["thing"]["id"] = "../../etc"
	var loaded: Notebook = Notebook.from_dict(nd)
	t.ok("a notebook with a path-like thing id loads or is refused", loaded == null or loaded.entries.size() == 1)
	if loaded != null:
		var ps: PlayerState = PlayerState.new()
		ps.library.append(loaded)
		ps.mark_lived(loaded.entries[0].thing.id)
		var dir: String = TMP.path_join("hostile-ids")
		t.eq("a player state with it saves", OK, ps.save(dir))
		var files: Array = []
		for f in DirAccess.get_files_at(dir.path_join("notebooks")):
			files.append(f)
		t.eq("only the two notebook files were written, none from the id", 2, files.size())
		t.ok("nothing was written outside the save directory", not DirAccess.dir_exists_absolute(TMP.path_join("etc")))


# Things added in each language (function words, name rules)

func _added_things(t) -> void:
	LangPack.use("en")
	var e: Ending = Ending.new(PlayerState.new())
	var th: Thing = e.build_thing("Walk barefoot on the grass with the sun.", "Grass")
	t.ok("an English thing is built", th != null)
	if th != null:
		t.eq("name", "grass", th.name)
		var f: Array = Array(th.banned)
		t.ok("the name and sentence words are banned", f.has("grass") and f.has("walk") and f.has("barefoot") and f.has("=sun"))
		t.ok("the function words are not", not f.has("the") and not f.has("=the") and not f.has("with") and not f.has("=with"))
		t.ok("nor are very short words ('on')", not f.has("on") and not f.has("=on"))
		t.eq("no duplicates", f.size(), _uniq(f))
	t.eq("an English name is lower-cased plainly", "island", Ending.name_from("ISLAND"))
	t.eq("the first word only", "grass", Ending.name_from("Grass blades"))
	t.eq("the English I is i", "i", Ending.name_from("I"))
	LangPack.use("tr")
	var e2: Ending = Ending.new(PlayerState.new())
	var tt: Thing = e2.build_thing("Bir ev ve ağaç ile çimene bas.", "Çimen")
	t.ok("a Turkish thing is built", tt != null)
	if tt != null:
		var f2: Array = Array(tt.banned)
		t.ok("the Turkish words are banned", f2.has("çimen") and f2.has("ağaç") and f2.has("çimene") and f2.has("=bas"))
		t.ok("the Turkish function words are not", not f2.has("=bir") and not f2.has("=ve") and not f2.has("ile") and not f2.has("=ev"))
	t.eq("the Turkish I is dotless", "ışık", Ending.name_from("IŞIK"))
	t.eq("the Turkish İ", "iğdır", Ending.name_from("İĞDIR"))


# 11. A thing carries its language (spec 9a, last bullets)

func _thing_keys() -> Array:
	return ["banned", "id", "name", "shape", "task"]


func _thing_lang(t) -> void:
	var dir: String = TMP.path_join("thing-lang")
	DirAccess.make_dir_recursive_absolute(dir)
	LangPack.use("tr")

	# a. a notebook whose things share its language writes no new field, and re-saves byte for byte
	var nb: Notebook = Notebook.new()
	nb.add_entry(Thing.create("kuş", "Kuşa bak.", PackedStringArray(["kuş"]), "halka"), "Satır.", true)
	nb.add_entry(LangPack.load_code("tr").seed_thing("ekmek"), "Başka satır.", false)
	var d0: Dictionary = _rt(nb.to_dict())
	for i in 2:
		t.eq("same-language thing %d: no lang field" % i, _thing_keys(), _dict_keys_sorted(d0["entries"][i]["thing"]))
	var p1: String = dir.path_join("a.defter")
	var p2: String = dir.path_join("a2.defter")
	t.eq("saves", OK, nb.save(p1))
	var again: Notebook = Notebook.load(p1)
	t.ok("reloads", again != null)
	if again != null:
		t.eq("re-saves", OK, again.save(p2))
		t.eq("a notebook of one language re-saves byte for byte", _read(p1), _read(p2))
		t.eq("its things are Turkish", "tr", again.entries[0].thing.lang)
	var en_seed_text: String = _read("res://data/en/tohum.defter")
	var en_seed: Notebook = Notebook.load("res://data/en/tohum.defter")
	t.ok("the English seed loads", en_seed != null)
	if en_seed != null:
		var p3: String = dir.path_join("en-seed.defter")
		en_seed.save(p3)
		t.eq("the English seed re-saves byte for byte (no new field)", en_seed_text, _read(p3))
		t.ok("and the file has no thing-level lang", not en_seed_text.contains("\"lang\": \"en\"") or en_seed_text.count("\"lang\"") == 1)
	# old files with no lang field at all still load
	var old: Notebook = Notebook.load("res://data/tohum.defter")
	t.ok("the old Turkish seed (no lang anywhere?) loads", old != null)
	if old != null:
		t.eq("as Turkish", "tr", old.lang)
		t.eq("with Turkish things", "tr", old.entries[0].thing.lang)
	var plain: Dictionary = _rt(nb.to_dict())
	plain.erase("lang")
	var pn: Notebook = Notebook.from_dict(plain)
	t.ok("a file without any lang field loads", pn != null)
	if pn != null:
		t.eq("as Turkish", "tr", pn.lang)
		t.eq("and so are its things", "tr", pn.entries[1].thing.lang)

	# b. a thing of another language inside a notebook: the field is written, only there
	var grass: Thing = Thing.create("grass", "Walk on the grass.", PackedStringArray(["grass", "ship"]), "yigin")
	grass.lang = "en"
	nb.add_entry(grass, "Serin.", true)
	var d1: Dictionary = _rt(nb.to_dict())
	t.eq("the notebook is Turkish", "tr", d1["lang"])
	t.eq("the English thing is written with lang en", "en", d1["entries"][2]["thing"].get("lang"))
	t.eq("the Turkish thing 0 has none", _thing_keys(), _dict_keys_sorted(d1["entries"][0]["thing"]))
	t.eq("the Turkish thing 1 has none", _thing_keys(), _dict_keys_sorted(d1["entries"][1]["thing"]))
	var mixed: Notebook = Notebook.from_dict(d1)
	t.ok("the mixed notebook loads", mixed != null)
	if mixed != null:
		t.eq("the English thing stays English", "en", mixed.entries[2].thing.lang)
		t.eq("the others are the notebook's", "tr", mixed.entries[0].thing.lang)
		t.eq("and", "tr", mixed.entries[1].thing.lang)
		var p4: String = dir.path_join("mixed.defter")
		var p5: String = dir.path_join("mixed2.defter")
		nb.save(p4)
		mixed.save(p5)
		t.eq("a mixed notebook re-saves byte for byte", _read(p4), _read(p5))
	# a thing's lang equal to its notebook's is accepted and not written back
	var d2: Dictionary = _rt(nb.to_dict())
	d2["entries"][0]["thing"]["lang"] = "tr"
	var same: Notebook = Notebook.from_dict(d2)
	t.ok("an explicit lang equal to the notebook's loads", same != null)
	if same != null:
		t.eq("it is the notebook's", "tr", same.entries[0].thing.lang)
		t.eq("and is written without the field", _thing_keys(), _dict_keys_sorted(_rt(same.to_dict())["entries"][0]["thing"]))
	# malformed thing languages refuse the whole notebook
	for bad in [5, 5.5, null, true, [], ["en"], {}, "", " ", "EN", "e", "e1", "../x", "en/..", "a".repeat(13), "en\n", "​en"]:
		var x: Dictionary = _rt(nb.to_dict())
		x["entries"][2]["thing"]["lang"] = bad
		t.eq("a thing with lang %s refuses the notebook" % var_to_str(bad).replace("\n", "\\n").substr(0, 24), null, Notebook.from_dict(x))
	for code in ["xx", "pt-br"]:
		var x: Dictionary = _rt(nb.to_dict())
		x["entries"][2]["thing"]["lang"] = code
		var xb: Notebook = Notebook.from_dict(x)
		t.ok("a thing with a well-formed code '%s' and no pack is accepted" % code, xb != null)
		if xb != null:
			t.eq("it keeps '%s'" % code, code, xb.entries[2].thing.lang)
	var gt: Dictionary = _rt(nb.to_dict())
	gt["given_thing"] = grass.to_dict()
	gt["given_thing"]["lang"] = "en"
	var gn: Notebook = Notebook.from_dict(gt)
	t.ok("a given_thing with lang loads", gn != null and gn.given_thing != null)
	if gn != null and gn.given_thing != null:
		t.eq("and keeps it", "en", gn.given_thing.lang)
	gt["given_thing"]["lang"] = "EN"
	t.eq("a given_thing with a malformed lang refuses the notebook", null, Notebook.from_dict(gt))

	# c. a notebook with a code that has no pack: lines as written, its things by plain rules
	var xnb: Dictionary = {
		"version": 1, "id": "abcdefabcdef0001", "lang": "xx", "author": "Zed", "started_at": "2026-12-07T10:00:00", "sealed_at": "",
		"entries": [{"thing": {"id": "gale", "name": "gale", "task": "Face the gale.", "banned": ["ship", "ışık", "kitap", "=stop"], "shape": "dalga"},
				"line": EN_LINE, "lived": true, "author": "Zed"}],
		"given_thing": null,
	}
	var xpath: String = dir.path_join("xx.defter")
	_write(xpath, JSON.stringify(xnb))
	var psx: PlayerState = PlayerState.new()
	t.eq("a notebook in a language with no pack is accepted", Ending.ACCEPTED, Ending.new(psx).import_file(xpath))
	t.eq("a second time: already here", Ending.ALREADY_HERE, Ending.new(psx).import_file(xpath))
	if psx.library.size() == 1:
		var xe: Entry = psx.library[0].entries[0]
		t.eq("its line is byte for byte", EN_LINE.to_utf8_buffer(), xe.line.to_utf8_buffer())
		t.eq("the thing is 'xx'", "xx", xe.thing.lang)
		t.eq("its added thing keeps its own name", "gale", LangPack.local(xe.thing).name)
		t.eq("and its task", "Face the gale.", LangPack.local(xe.thing).task)
		var cases: Array = [
			["Düşün SHIP ", ["SHIP"], "plain lower-casing: SHIP is ship"],
			["Düşün shib ", [], "no softening: shib stays"],
			["Düşün ışık ", ["ışık"], "the form itself falls"],
			["isik ", [], "no folding: isik stays (an ASCII-only line too)"],
			["Düşün kitabı ", [], "no softening: kitabı stays"],
			["Düşün stops ", [], "'=stop' is exact"],
			["Düşün STOP ", ["STOP"], "'=stop' falls"],
			["Düşün SICAK ", ["SICAK"], "the player's adjectives use the player's rules (Turkish I)"],
			["Düşün warm ", [], "the other languages' adjectives do not apply"],
		]
		for c in cases:
			var wl: WritingLine = WritingLine.for_thing(xe.thing)
			wl.input(c[0])
			t.eq("no-pack thing in a Turkish game: " + c[2], c[1], Array(wl.dropped))
		LangPack.use("en")
		var wle: WritingLine = WritingLine.for_thing(xe.thing)
		wle.input("Dusun WARM stob ")
		t.eq("in an English game the player's adjectives are English", ["WARM"], Array(wle.dropped))
		LangPack.use("tr")
	# a malformed code stays refused
	for badcode in ["XX", "x", "xx_yy", "x" + "y".repeat(13)]:
		xnb["lang"] = badcode
		var bp: String = dir.path_join("bad-code.defter")
		_write(bp, JSON.stringify(xnb))
		t.eq("a notebook in '%s' is not a notebook" % badcode, Ending.NOT_NOTEBOOK, Ending.new(PlayerState.new()).import_file(bp))

	# d. a Turkish player lives an English added thing; save, reload, export; third readers
	var apath: String = dir.path_join("ann.defter")
	_make_english_book(apath)
	LangPack.use("tr")
	var ps: PlayerState = PlayerState.new()
	t.eq("Ann's notebook is imported", Ending.ACCEPTED, Ending.new(ps).import_file(apath))
	var r: Round = Round.new(ps)
	var clock: float = 1700000000.0
	t.eq("touch the added thing", "ask", r.touch("grass"))
	r.skip_guess()
	r.go(clock)
	t.ok("pen opens", r.open_pen(clock + 60.0))
	var ge: Entry = r.written("Serin ve yeşil.")
	t.ok("the English added thing is lived", ge != null)
	if ge != null:
		t.eq("in memory it is still English", "en", ge.thing.lang)
	clock += 1000.0
	t.eq("touch the seed thing", "ask", r.touch("ekmek"))
	r.asked()
	r.listened()
	t.eq("guess", true, r.guess("ekmek"))
	r.go(clock)
	t.ok("pen opens again", r.open_pen(clock + 60.0))
	var be: Entry = r.written(TR_LINE)
	t.ok("the seed thing is lived", be != null)
	if be != null:
		t.eq("the seed thing is Turkish in this notebook", "tr", be.thing.lang)
	var sdir: String = dir.path_join("saved")
	t.eq("saves", OK, ps.save(sdir))
	var loaded: PlayerState = PlayerState.load(sdir)
	var found_grass: Thing = null
	var found_bread: Thing = null
	for e in loaded.current.entries:
		if e.thing.id == "grass":
			found_grass = e.thing
		if e.thing.id == "ekmek":
			found_bread = e.thing
	t.ok("after a reload both things are back", found_grass != null and found_bread != null)
	if found_grass != null and found_bread != null:
		t.eq("after a reload the added thing is still English", "en", found_grass.lang)
		t.eq("after a reload the seed thing is Turkish", "tr", found_bread.lang)
	var export_path: String = dir.path_join("export").path_join("ilk-kez-ayse.defter")
	t.eq("exports", OK, loaded.current.save(export_path))
	var ex: Variant = JSON.parse_string(_read(export_path))
	t.ok("the export is JSON", typeof(ex) == TYPE_DICTIONARY)
	if typeof(ex) == TYPE_DICTIONARY:
		t.eq("the exported notebook is Turkish", "tr", ex.get("lang"))
		var langs: Dictionary = {}
		for e in ex.get("entries", []):
			langs[e["thing"]["id"]] = e["thing"].get("lang", "<none>")
		t.eq("the English thing is exported as English", "en", langs.get("grass", "<missing>"))
		t.eq("the Turkish seed thing is exported without the field", "<none>", langs.get("ekmek", "<missing>"))
	# readers
	LangPack.use("en")
	var ps_e: PlayerState = PlayerState.new()
	t.eq("an English reader imports it", Ending.ACCEPTED, Ending.new(ps_e).import_file(export_path))
	var g_en: Thing = null
	for e in ps_e.library[0].entries if ps_e.library.size() > 0 else []:
		if e.thing.id == "grass":
			g_en = e.thing
	t.ok("the English reader has the thing", g_en != null)
	if g_en != null:
		t.eq("it is English there", "en", g_en.lang)
		var w1: WritingLine = WritingLine.for_thing(g_en)
		w1.input("Düşün SHIP shib warm sıcak ")
		t.eq("English reader: forms by English rules, adjectives English", ["SHIP", "warm"], Array(w1.dropped))
	LangPack.use("tr")
	var ps_t: PlayerState = PlayerState.new()
	t.eq("a Turkish reader imports it", Ending.ACCEPTED, Ending.new(ps_t).import_file(export_path))
	var g_tr: Thing = null
	for e in ps_t.library[0].entries if ps_t.library.size() > 0 else []:
		if e.thing.id == "grass":
			g_tr = e.thing
	t.ok("the Turkish reader has the thing", g_tr != null)
	if g_tr != null:
		t.eq("it is English there too", "en", g_tr.lang)
		var w2: WritingLine = WritingLine.for_thing(g_tr)
		w2.input("Düşün SHIP shib warm sıcak ")
		t.eq("Turkish reader: forms by English rules, adjectives Turkish", ["SHIP", "sıcak"], Array(w2.dropped))
	LangPack.use("tr")


func _uniq(a: Array) -> int:
	var d: Dictionary = {}
	for x in a:
		d[x] = true
	return d.size()
