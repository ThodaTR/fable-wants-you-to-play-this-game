extends RefCounted
## Ending (src/game/ending.gd): expectations come from spec.md sections 5, 6, 6a and 8.

const SEED: String = "res://data/tohum.defter"
const TMP: String = "user://test-tmp/ending"
const START: float = 1700000000.0
const ID_A: String = "1111111111111111"
const ID_B: String = "2222222222222222"
const ID_C: String = "3333333333333333"
const SHAPES: Array = ["halka", "dalga", "yigin", "sutun"]

# --- helpers ---

func _seed_state() -> PlayerState:
	var ps: PlayerState = PlayerState.new()
	var nb: Notebook = Notebook.load(SEED)
	if nb != null:
		ps.library.append(nb)
	return ps


func _nb(id: String, entries: Array) -> Notebook:
	var nb: Notebook = Notebook.new()
	nb.id = id
	for e in entries:
		# [name, line, lived]
		nb.add_entry(Thing.create(e[0], "Görev: " + e[0], PackedStringArray([e[0]])), e[1], e[2])
	return nb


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


func _live(r: Round, h: String, line: String = "Bir satır.") -> Entry:
	r.touch(h)
	r.asked()
	r.listened()
	r.guess(r.entry.thing.id)
	r.go(START)
	r.open_pen(START + 60.0)
	return r.written(line)


func _rt(d: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(d))


func _safe_name(s: String) -> bool:
	if s == "" or s.contains("/") or s.contains("\\") or s.contains("..") or s.contains(":") or s.begins_with(".") or s.begins_with("-"):
		return false
	for i in s.length():
		var c: int = s.unicode_at(i)
		if not ((c >= 97 and c <= 122) or (c >= 48 and c <= 57) or c == 45 or c == 46):
			return false
	return s.count(".") == 1


# --- suite ---

func run(t) -> void:
	_rm_dir(TMP)
	DirAccess.make_dir_recursive_absolute(TMP)
	_tired(t)
	_build(t)
	_hostile_build(t)
	_sleep(t)
	_load_dict(t)
	_names(t)
	_import(t)
	_round_trip(t)


func _tired(t) -> void:
	var ps: PlayerState = _seed_state()
	var e: Ending = Ending.new(ps)
	var r: Round = Round.new(ps)
	t.eq("starts in DAY", Ending.Stage.DAY, e.stage)
	t.eq("not asleep at start", false, e.is_asleep())
	t.eq("lived_today at start", 0, Ending.lived_today(ps))
	t.ok("fresh day: cannot say yoruldum", not e.can_say_tired(r))
	_live(r, "ekmek")
	t.ok("one lived: no", not e.can_say_tired(r))
	_live(r, "su")
	t.eq("two lived today", 2, Ending.lived_today(ps))
	t.ok("two lived: not yet", not e.can_say_tired(r))
	_live(r, "ense")
	t.eq("three lived today", 3, Ending.lived_today(ps))
	t.ok("three lived, idle: yes", e.can_say_tired(r))
	# only between rounds
	r.touch("kabuk")
	t.ok("three lived but a round is running (ASK): no", not e.can_say_tired(r))
	r.asked()
	t.ok("round running (LISTEN): no", not e.can_say_tired(r))
	r.listened()
	r.guess("kabuk")
	r.go(START)
	t.ok("round running (AWAY): no", not e.can_say_tired(r))
	r.open_pen(START + 60.0)
	t.ok("round running (WRITE): no", not e.can_say_tired(r))
	r.written("Satır.")
	t.ok("round over: yes again", e.can_say_tired(r))
	# asleep: no
	e.sleep()
	t.ok("asleep: cannot say it again", not e.can_say_tired(r))

	# things lived on earlier days do not count, and neither does the added thing
	var ps2: PlayerState = _seed_state()
	for id in ["ekmek", "su", "ense", "kabuk", "zemin"]:
		ps2.mark_lived(id)
	var e2: Ending = Ending.new(ps2)
	var r2: Round = Round.new(ps2)
	t.eq("earlier days: lived_today 0", 0, Ending.lived_today(ps2))
	t.ok("earlier days do not count", not e2.can_say_tired(r2))
	_live(r2, "merdiven")
	_live(r2, "gerinme")
	var added: Thing = e2.build_thing("Çıplak ayakla çimene bas.", "Çimen")
	e2.add_thing(added)
	t.eq("an added thing is not a lived thing", 2, Ending.lived_today(ps2))
	t.ok("two lived plus an added thing: still no", not e2.can_say_tired(r2))
	t.ok("(a thing is left to live)", not r2.available().is_empty())

	# nothing left to live: yes even with none lived today
	var ps3: PlayerState = PlayerState.new()
	var e3: Ending = Ending.new(ps3)
	var r3: Round = Round.new(ps3)
	t.ok("no library at all: nothing left, yoruldum allowed", e3.can_say_tired(r3))
	var ps4: PlayerState = _seed_state()
	for en in ps4.library[0].entries:
		ps4.mark_lived(en.thing.id)
	var e4: Ending = Ending.new(ps4)
	t.eq("all seed lived on earlier days", 0, Ending.lived_today(ps4))
	t.ok("everything lived: yoruldum allowed", e4.can_say_tired(Round.new(ps4)))
	var r4: Round = Round.new(ps4)
	r4.phase = Round.Phase.AWAY
	t.ok("nothing left but a round running: no", not e4.can_say_tired(r4))
	# nothing left to live after the player's own notebooks are hidden
	var ps5: PlayerState = _seed_state()
	var e5: Ending = Ending.new(ps5)
	var r5: Round = Round.new(ps5)
	r5.own_books[ps5.library[0].id] = true
	t.ok("only own notebooks left: nothing to live, yoruldum allowed", e5.can_say_tired(r5))
	# two lived with plenty left stays no; exactly three is the line
	t.eq("MIN_LIVED", 3, Ending.MIN_LIVED)


func _build(t) -> void:
	var ps: PlayerState = _seed_state()
	var e: Ending = Ending.new(ps)
	var th: Thing = e.build_thing("Çıplak ayakla çimene bas.", "Çimen")
	t.ok("thing built", th != null)
	if th == null:
		return
	t.eq("name is lower-case", "çimen", th.name)
	t.eq("id from the name", "çimen", th.id)
	t.eq("task is the sentence", "Çıplak ayakla çimene bas.", th.task)
	for f in ["çimen", "çıplak", "ayakla", "çimene", "=bas"]:
		t.ok("banned contains %s" % f, Array(th.banned).has(f))
	t.eq("banned has no duplicates", th.banned.size(), _unique(Array(th.banned)).size())
	t.ok("shape is one of the four", SHAPES.has(th.shape))
	t.eq("shape is stable for the name", th.shape, e.build_thing("Başka bir cümle.", "Çimen").shape)
	t.eq("shape_for matches", th.shape, Ending.shape_for("çimen"))
	t.eq("shape_for is stable", Ending.shape_for("ekmek"), Ending.shape_for("ekmek"))
	var seen: Dictionary = {}
	for nm in ["ay", "bulut", "çay", "dağ", "elma", "fırın", "göl", "hava", "ırmak", "jeton", "kedi", "lamba", "masa", "nehir", "orman", "pınar"]:
		var sh: String = Ending.shape_for(nm)
		t.ok("shape of %s is one of the four" % nm, SHAPES.has(sh))
		seen[sh] = true
	t.ok("the digest spreads names over more than one shape", seen.size() > 1)
	# survives Thing's own limits (what a .defter would carry)
	var back: Thing = Thing.from_dict(_rt(th.to_dict()))
	t.ok("round-trips through Thing.from_dict", back != null)
	if back != null:
		t.eq("round trip: banned", Array(th.banned), Array(back.banned))
		t.eq("round trip: shape", th.shape, back.shape)

	# the ready adjectives are forbidden too: effective filter used when writing about it
	var wl: WritingLine = WritingLine.for_thing(th)
	for w in ["çimen", "Çimen", "çimeni", "çıplak", "ayakla", "çimene", "bas", "sıcak", "güzel", "soğuğu", "iyi", "taze"]:
		var wx: WritingLine = WritingLine.for_thing(th)
		wx.input("Öyle " + w + " ")
		t.ok("added thing: '%s' is banned" % w, wx.dropped.has(w))
	# Short sentence words ("bas") are whole-word only, so "basamak" and "ayak" stay allowed.
	for w in ["basamak", "ayak", "yeşil"]:
		var wk: WritingLine = WritingLine.for_thing(th)
		wk.input("Öyle " + w + " ")
		t.ok("added thing: '%s' is not banned" % w, wk.dropped.is_empty())
	t.ok("fresh line object", wl.text == "")

	# it enters the notebook without a line, not lived
	t.eq("no added thing yet", "", e.added_id)
	var en: Entry = e.add_thing(th)
	t.ok("add_thing returns the entry", en != null)
	if en != null:
		t.eq("entry has no line", "", en.line)
		t.eq("entry is not lived", false, en.lived)
		t.eq("entry is the thing", "çimen", en.thing.id)
		t.ok("entry is in today's notebook", ps.current.entries.has(en))
	t.eq("added_id set", "çimen", e.added_id)
	t.eq("one entry in the notebook", 1, ps.current.entries.size())
	t.ok("not marked lived", not ps.has_lived("çimen"))
	t.eq("lived_today unchanged", 0, Ending.lived_today(ps))
	t.ok("a second add the same day is refused", e.add_thing(e.build_thing("Bir şey yap.", "Başka")) == null)
	t.eq("still one entry", 1, ps.current.entries.size())
	t.ok("null thing adds nothing", Ending.new(_seed_state()).add_thing(null) == null)
	# nobody offers it in the player's own town
	var r: Round = Round.new(ps)
	var offered: bool = false
	for x in r.strangers():
		if x["thing_id"] == "çimen":
			offered = true
	t.ok("not offered as a stranger today", not offered)
	t.eq("touching it does nothing", "", r.touch("çimen"))
	t.ok("name already in the notebook: a second build is refused", e.build_thing("Başka cümle.", "Çimen") == null)

	# duplicates of existing things are refused ("Olsun.")
	var e2: Ending = Ending.new(_seed_state())
	t.ok("name of a seed thing: refused", e2.build_thing("Bir şey yap.", "ekmek") == null)
	t.ok("name of a seed thing, capitals: refused", e2.build_thing("Bir şey yap.", "EKMEK") == null)
	t.ok("name of a seed thing: su", e2.build_thing("Bir şey yap.", "Su") == null)

	# empty things add nothing
	for pair in [["", "Çimen"], ["   ", "Çimen"], ["\t\n", "Çimen"], ["Bir şey yap.", ""], ["Bir şey yap.", "   "], ["", ""], ["Bir şey yap.", "123"], ["Bir şey yap.", "...!!!"], ["Bir şey yap.", "-"]]:
		t.ok("sentence '%s' name '%s': nothing built" % [pair[0].replace("\n", "\\n").replace("\t", "\\t"), pair[1]], Ending.new(PlayerState.new()).build_thing(pair[0], pair[1]) == null)
	var e3: Ending = Ending.new(PlayerState.new())
	t.ok("nothing built, nothing added", e3.add_thing(e3.build_thing("", "x")) == null)
	t.eq("nothing added: added_id empty", "", e3.added_id)
	t.eq("nothing added: notebook empty", 0, e3.state.current.entries.size())

	# one-word name
	t.eq("name_from: first word", "yeşil", Ending.name_from("Yeşil çimen"))
	t.eq("name_from: capitals İ I", "iğdır", Ending.name_from("İĞDIR"))
	t.eq("name_from: punctuation around", "çimen", Ending.name_from("  ...«Çimen»!!  "))
	t.eq("name_from: nothing", "", Ending.name_from("123 !!!"))
	t.eq("name_from: empty", "", Ending.name_from(""))
	var multi: Thing = Ending.new(PlayerState.new()).build_thing("Bir şey yap.", "Yeşil çimen")
	t.ok("several words as the name: still one word or refused", multi == null or not multi.name.contains(" "))
	if multi != null:
		t.eq("several words: the first word is the name", "yeşil", multi.name)
		t.ok("several words: id has no space", not multi.id.contains(" "))


func _unique(a: Array) -> Dictionary:
	var d: Dictionary = {}
	for x in a:
		d[x] = true
	return d


func _hostile_build(t) -> void:
	var e: Ending = Ending.new(PlayerState.new())
	# length limits
	var s160: String = "a".repeat(160)
	var s161: String = "a".repeat(161)
	t.ok("sentence of 160 chars builds", e.build_thing(s160, "çay") != null)
	t.ok("sentence of 161 chars refused (cannot be saved)", e.build_thing(s161, "çay") == null)
	t.ok("5000-char sentence refused, no crash", e.build_thing("kelime ".repeat(1000), "çay") == null)
	var longname: Thing = e.build_thing("Bir şey yap.", "ç".repeat(100))
	t.ok("100-letter name: refused or capped", longname == null or longname.name.length() <= Thing.MAX_NAME)
	if longname != null:
		t.ok("100-letter name: can be saved", Thing.from_dict(_rt(longname.to_dict())) != null)
	var huge: Thing = e.build_thing("Bir şey yap.", "ç".repeat(100000))
	t.ok("100000-letter name: no crash, loadable if built", huge == null or Thing.from_dict(_rt(huge.to_dict())) != null)
	# many distinct words: the saved thing must stay loadable (MAX_FORMS)
	var words: Array = []
	for i in 26:
		for j in 2:
			words.append("%s%s" % [char(97 + i), char(97 + (i + j + 1) % 26)])
	var sentence: String = " ".join(words).substr(0, 160)
	var many: Thing = e.build_thing(sentence, "çay")
	t.ok("many-word sentence builds", many != null)
	if many != null:
		t.ok("banned forms within Thing.MAX_FORMS", many.banned.size() <= Thing.MAX_FORMS)
		t.ok("every form within MAX_FORM", _max_len(many.banned) <= Thing.MAX_FORM)
		t.ok("many words: loadable", Thing.from_dict(_rt(many.to_dict())) != null)
		t.ok("many words: the name is still banned", Array(many.banned).has("çay") or Array(many.banned).has("=çay"))
	var longword: Thing = e.build_thing("Bir " + "x".repeat(100) + " yap.", "çay")
	t.ok("a word longer than a form: loadable", longword == null or Thing.from_dict(_rt(longword.to_dict())) != null)
	# control and invisible characters
	var ctrl: Thing = e.build_thing("Çıplak\u0001 ayakla\u202E bas.\u0007", "ça\u0001y")
	t.ok("control characters: built", ctrl != null)
	if ctrl != null:
		t.eq("control characters: name clean", "çay", ctrl.name)
		t.ok("control characters: task clean", not ctrl.task.contains("\u0001") and not ctrl.task.contains("\u202E") and not ctrl.task.contains("\u0007"))
		var bad: bool = false
		for f in ctrl.banned:
			if f.contains("\u0001") or f.contains("\u202E"):
				bad = true
		t.ok("control characters: no form carries one", not bad)
	var zw: Thing = e.build_thing("Çıplak ayakla bas.", "ç\u200Bay")
	t.ok("zero-width inside the name: built", zw != null)
	if zw != null:
		t.eq("zero-width inside the name: removed", "çay", zw.name)
	t.ok("zero-width only name: nothing", e.build_thing("Bir şey yap.", "\u200B\u200D") == null)
	t.ok("zero-width only sentence: nothing", e.build_thing("\u200B\u200D", "çay") == null)
	t.ok("control-only sentence: nothing", e.build_thing("\u0001\u0002", "çay") == null)
	# A punctuation-only sentence is non-empty text; whether it is a task is arguable, so only
	# require that whatever is built stays loadable.
	var punct: Thing = e.build_thing("...!!!", "çay")
	t.ok("punctuation-only sentence: refused or loadable", punct == null or Thing.from_dict(_rt(punct.to_dict())) != null)
	# filename-ish and markup-ish names
	var odd: Thing = e.build_thing("Bir şey yap.", "../../etc/passwd")
	t.ok("path as a name: one clean word or refused", odd == null or (not odd.name.contains("/") and not odd.name.contains(".")))
	if odd != null:
		t.eq("path as a name: first word only", "etc", odd.name)
	# the thing a hostile player adds still goes through a notebook round trip
	var ps: PlayerState = PlayerState.new()
	var e2: Ending = Ending.new(ps)
	var th: Thing = e2.build_thing("Çıplak\u0001 ayakla bas.", "Ç\u200Bimen")
	e2.add_thing(th)
	t.ok("hostile-built notebook reloads", Notebook.from_dict(_rt(ps.current.to_dict())) != null)


func _max_len(a: PackedStringArray) -> int:
	var m: int = 0
	for s in a:
		m = maxi(m, s.length())
	return m


func _sleep(t) -> void:
	var ps: PlayerState = _seed_state()
	var e: Ending = Ending.new(ps)
	t.ok("fresh day: nothing to seal", not e.should_seal())
	e.sleep()
	t.eq("asleep after sleep()", Ending.Stage.ASLEEP, e.stage)
	t.ok("is_asleep", e.is_asleep())
	t.ok("asleep but nothing lived or added: no seal, no export", not e.should_seal())
	var d: Variant = _rt(e.to_dict())
	t.eq("saved stage", "asleep", d["stage"])
	var e2: Ending = Ending.new(ps)
	e2.load_dict(d)
	t.ok("asleep survives save and load", e2.is_asleep())
	t.eq("day state is not asleep", "day", Ending.new(ps).to_dict()["stage"])

	# sealing only after a day with something lived or added
	var ps2: PlayerState = _seed_state()
	var e3: Ending = Ending.new(ps2)
	var r: Round = Round.new(ps2)
	_live(r, "ekmek", "Fırından çıktığı an.")
	t.ok("lived but awake: no seal yet", not e3.should_seal())
	e3.sleep()
	t.ok("asleep with a lived thing: seal", e3.should_seal())
	var ps3: PlayerState = _seed_state()
	var e4: Ending = Ending.new(ps3)
	e4.add_thing(e4.build_thing("Çıplak ayakla çimene bas.", "Çimen"))
	e4.sleep()
	t.ok("asleep with only an added thing: seal", e4.should_seal())

	# owner name
	t.eq("owner trimmed", "Ayşe", Ending.owner_name("  Ayşe  "))
	t.eq("owner inner spaces collapsed", "Ayşe Nur", Ending.owner_name("  Ayşe    Nur "))
	t.eq("owner empty -> adsız", "adsız", Ending.owner_name(""))
	t.eq("owner blank -> adsız", "adsız", Ending.owner_name("    "))
	t.eq("owner control-only -> adsız", "adsız", Ending.owner_name("\u0001\u0002\t\n"))
	t.eq("owner zero-width only -> adsız", "adsız", Ending.owner_name("\u200B\u200D"))
	t.eq("UNNAMED constant", "adsız", Ending.UNNAMED)
	t.eq("owner capped at 40", 40, Ending.owner_name("a".repeat(100)).length())
	t.eq("owner cap leaves no trailing space", "a".repeat(39), Ending.owner_name("a".repeat(39) + " bbb"))
	t.eq("owner huge input capped", 40, Ending.owner_name("ş".repeat(100000)).length())
	t.eq("owner control chars removed", "AyşeNur", Ending.owner_name("Ayşe\u0001\u202ENur"))
	t.eq("owner with a name only after spaces", "x", Ending.owner_name(" ".repeat(50) + "x"))
	t.ok("owner stays inside the notebook limit", Ending.owner_name("ü".repeat(500)).length() <= Notebook.MAX_AUTHOR)

	# seal
	var ps4: PlayerState = _seed_state()
	var e5: Ending = Ending.new(ps4)
	var r5: Round = Round.new(ps4)
	_live(r5, "ekmek", "Fırından çıktığı an.")
	_live(r5, "su", "Ağızdan sonrası.")
	e5.add_thing(e5.build_thing("Çıplak ayakla çimene bas.", "Çimen"))
	e5.sleep()
	var old_id: String = ps4.current.id
	t.eq("seal returns the kept name", "Ayşe Nur", e5.seal("  Ayşe   Nur "))
	t.eq("notebook author", "Ayşe Nur", ps4.current.author)
	t.ok("notebook sealed", ps4.current.is_sealed())
	var all_signed: bool = true
	for en in ps4.current.entries:
		if en.author != "Ayşe Nur":
			all_signed = false
	t.ok("every entry carries the name", all_signed)
	t.ok("sealed notebook: should_seal is false (not twice)", not e5.should_seal())
	t.eq("empty name seals as adsız", "adsız", Ending.new(_seed_state()).seal(""))
	var sealed_json: Variant = _rt(ps4.current.to_dict())
	t.ok("the sealed notebook is loadable", Notebook.from_dict(sealed_json) != null)

	# next launch: new notebook, lived stay lived
	var lib_before: int = ps4.library.size()
	e5.start_new_day()
	t.ok("a new notebook began", ps4.current.id != old_id)
	t.eq("new notebook is empty", 0, ps4.current.entries.size())
	t.ok("new notebook is not sealed", not ps4.current.is_sealed())
	t.eq("the sealed notebook went to the shelf", lib_before + 1, ps4.library.size())
	t.eq("the shelf holds it by id", old_id, ps4.library[ps4.library.size() - 1].id)
	t.ok("it is marked as the player's own", e5.own.has(old_id))
	t.ok("lived ekmek stays lived", ps4.has_lived("ekmek"))
	t.ok("lived su stays lived", ps4.has_lived("su"))
	t.ok("the added thing is not lived", not ps4.has_lived("çimen"))
	t.eq("stage back to DAY", Ending.Stage.DAY, e5.stage)
	t.eq("added_id cleared", "", e5.added_id)
	t.eq("lived_today restarts", 0, Ending.lived_today(ps4))
	t.ok("a new day can add a thing again", e5.add_thing(e5.build_thing("Yağmurda bir dakika dur.", "Yağmur")) != null)
	# the player's own notebook is never offered in their own town
	var rn: Round = Round.new(ps4)
	rn.own_books = e5.own
	var ids: Array = []
	for x in rn.strangers():
		ids.append(x["thing_id"])
	t.ok("own added thing çimen not offered", not ids.has("çimen"))
	t.ok("lived things not offered", not ids.has("ekmek") and not ids.has("su"))
	t.eq("the rest of the seed is offered", 10, ids.size())
	t.eq("touching the own added thing does nothing", "", rn.touch("çimen"))
	# an empty day is simply reused
	var ps5: PlayerState = _seed_state()
	var e6: Ending = Ending.new(ps5)
	var cur: String = ps5.current.id
	var lib: int = ps5.library.size()
	e6.sleep()
	e6.start_new_day()
	t.eq("empty day: same notebook reused", cur, ps5.current.id)
	t.eq("empty day: nothing shelved", lib, ps5.library.size())
	t.ok("empty day: not marked own", not e6.own.has(cur))
	t.eq("empty day: back to DAY", Ending.Stage.DAY, e6.stage)

	# own survives save and load (so the player's export is still "own" next launch)
	var d5: Variant = _rt(e5.to_dict())
	t.ok("own saved", (d5["own"] as Array).has(old_id))
	var e7: Ending = Ending.new(ps4)
	e7.load_dict(d5)
	t.ok("own restored", e7.own.has(old_id))
	t.eq("added restored", e5.added_id, e7.added_id)
	t.eq("added saved", "yağmur", d5["added"])


func _load_dict(t) -> void:
	var bad_inputs: Array = [
		null, 5, 3.5, "asleep", true, [], ["asleep"], {},
		{"stage": 5}, {"stage": []}, {"stage": {}}, {"stage": null}, {"stage": "ASLEEP"}, {"stage": "bilinmeyen"},
		{"own": "x"}, {"own": 5}, {"own": null}, {"own": {"a": 1}},
		{"own": [5, null, {}, [], 2.5, true, "", "x", "../../x", "ZZZZZZZZZZZZZZZZ", "AAAAAAAAAAAAAAAA", "111111111111111", "11111111111111111"]},
		{"added": 5}, {"added": null}, {"added": ["çimen"]}, {"added": {}}, {"added": "yok-böyle-şey"}, {"added": "ekmek"},
		{"added": "ş".repeat(100000)},
	]
	var i: int = 0
	for h: Variant in bad_inputs:
		var ps: PlayerState = _seed_state()
		var e: Ending = Ending.new(ps)
		var before: int = ps.library.size()
		var nb_before: int = ps.current.entries.size()
		e.load_dict(h)
		var lab: String = "malformed #%d" % i
		i += 1
		t.eq(lab + ": stays DAY", Ending.Stage.DAY, e.stage)
		t.eq(lab + ": no own invented", 0, e.own.size())
		t.eq(lab + ": no added invented", "", e.added_id)
		t.eq(lab + ": library untouched", before, ps.library.size())
		t.eq(lab + ": current untouched", nb_before, ps.current.entries.size())
		t.eq(lab + ": still serializable", TYPE_STRING, typeof(JSON.stringify(e.to_dict())))
		t.ok(lab + ": can still play the day", e.build_thing("Bir şey yap.", "çay") != null)
	# valid ids among junk are kept, the junk is not
	var ps2: PlayerState = _seed_state()
	var e2: Ending = Ending.new(ps2)
	e2.load_dict({"stage": "asleep", "own": [5, ID_A, "../../x", ID_B, ps2.current.id], "added": 7})
	t.eq("valid stage kept", Ending.Stage.ASLEEP, e2.stage)
	t.eq("valid ids kept, junk and the current id dropped", 2, e2.own.size())
	t.ok("ID_A kept", e2.own.has(ID_A))
	t.ok("the current notebook is never 'own'", not e2.own.has(ps2.current.id))
	# an added id that is not in today's notebook (or has a line) is not taken
	var ps3: PlayerState = _seed_state()
	var e3: Ending = Ending.new(ps3)
	e3.add_thing(e3.build_thing("Çıplak ayakla çimene bas.", "Çimen"))
	var e3b: Ending = Ending.new(ps3)
	e3b.load_dict({"added": "çimen"})
	t.eq("added restored when it is in today's notebook", "çimen", e3b.added_id)
	var e3c: Ending = Ending.new(ps3)
	e3c.load_dict({"added": "ekmek"})
	t.eq("added not restored for a thing that is not in today's notebook", "", e3c.added_id)
	# many own ids
	var many: Array = []
	for k in 3000:
		many.append("%016x" % (k + 1))
	var e4: Ending = Ending.new(_seed_state())
	e4.load_dict({"own": many})
	t.ok("3000 valid own ids: no crash", e4.own.size() >= 1)
	t.eq("3000 valid own ids: all valid ones kept", 3000, e4.own.size())
	# huge structures
	var deep: Variant = []
	for k in 200:
		deep = [deep]
	var e5: Ending = Ending.new(_seed_state())
	e5.load_dict({"own": deep, "stage": deep, "added": deep})
	t.eq("deeply nested junk: no crash, DAY", Ending.Stage.DAY, e5.stage)


func _names(t) -> void:
	t.eq("stem: Ayşe Nur", "ilk-kez-ayse-nur-2026-12-07", Ending.file_stem("Ayşe Nur", "2026-12-07"))
	t.eq("stem: İğdır Çöğür", "ilk-kez-igdir-cogur-2026-12-07", Ending.file_stem("İğdır Çöğür", "2026-12-07"))
	t.eq("stem: capitals İ I", "ilk-kez-isik-2026-12-07", Ending.file_stem("IŞIK", "2026-12-07"))
	t.eq("stem: empty owner", "ilk-kez-adsiz-2026-12-07", Ending.file_stem("", "2026-12-07"))
	t.eq("stem: adsız", "ilk-kez-adsiz-2026-12-07", Ending.file_stem("adsız", "2026-12-07"))
	t.eq("stem: only symbols", "ilk-kez-adsiz-2026-12-07", Ending.file_stem("***///", "2026-12-07"))
	t.eq("stem: slashes and dots", "ilk-kez-windows-system32-2026-12-07", Ending.file_stem("../../Windows/System32", "2026-12-07"))
	t.eq("stem: backslashes", "ilk-kez-a-b-2026-12-07", Ending.file_stem("a\\b", "2026-12-07"))
	t.eq("stem: dots only", "ilk-kez-adsiz-2026-12-07", Ending.file_stem("..", "2026-12-07"))
	t.eq("stem: single dot", "ilk-kez-adsiz-2026-12-07", Ending.file_stem(".", "2026-12-07"))
	t.eq("stem: digits kept", "ilk-kez-ali-2-2026-12-07", Ending.file_stem("Ali 2", "2026-12-07"))
	t.ok("stem: long owner capped", Ending.file_stem("a".repeat(500), "2026-12-07").length() <= 64)
	t.ok("stem: long owner keeps the date", Ending.file_stem("a".repeat(500), "2026-12-07").ends_with("2026-12-07"))

	var hostile: Array = [
		"Ayşe Nur", "İğdır Çöğür", "../../x", "..", ".", "/", "\\", "a/b/c", "a\\b\\c", "C:\\Windows", "C:/Windows/System32", "CON", "con", "PRN", "AUX", "NUL",
		"COM1", "LPT1", "con.txt", "nul.", "", " ", "   ", "\u0001", "\u200B", "a\u0000b".replace("\u0000", ""), "\u202Egnp.exe", "~", "$HOME", "%APPDATA%",
		"name with spaces and CAPS", "ş".repeat(300), "a:b*c?d\"e<f>g|h", "adı:soyadı", "--", "-x-", " x ", "ÇÖĞÜŞİ", "😀", "x".repeat(1000),
	]
	var existing: PackedStringArray = PackedStringArray()
	var reserved: Array = ["con", "prn", "aux", "nul", "com1", "lpt1"]
	var target: String = TMP.path_join("export")
	for ow in hostile:
		var names: PackedStringArray = Ending.export_names(ow, "2026-12-07", existing)
		var lab: String = "owner '%s'" % ow.substr(0, 20).replace("\u0001", "?").replace("\u200B", "?").replace("\u202E", "?")
		t.eq(lab + ": three names", 3, names.size())
		if names.size() != 3:
			continue
		t.ok(lab + ": ASCII-safe png front", _safe_name(names[0]) and names[0].ends_with("-on.png"))
		t.ok(lab + ": ASCII-safe png back", _safe_name(names[1]) and names[1].ends_with("-arka.png"))
		t.ok(lab + ": ASCII-safe defter", _safe_name(names[2]) and names[2].ends_with(".defter"))
		t.ok(lab + ": contains the date", names[2].contains("2026-12-07"))
		t.ok(lab + ": not a reserved device name", not reserved.has(names[2].get_basename()))
		t.ok(lab + ": all three share one stem", names[0].trim_suffix("-on.png") == names[1].trim_suffix("-arka.png") and names[1].trim_suffix("-arka.png") == names[2].trim_suffix(".defter"))
		t.ok(lab + ": short enough for any file system", names[0].length() <= 100)
		for n in names:
			var full: String = target.path_join(n)
			t.eq(lab + ": %s stays in the folder" % n, target, full.get_base_dir())
			t.eq(lab + ": %s is already simple" % n, n, n.simplify_path())
			t.eq(lab + ": %s is its own file name" % n, n, n.get_file())
	t.eq("names: empty owner reads adsiz", "ilk-kez-adsiz-2026-12-07.defter", Ending.export_names("", "2026-12-07", PackedStringArray())[2])
	t.eq("names order", ["ilk-kez-ayse-2026-12-07-on.png", "ilk-kez-ayse-2026-12-07-arka.png", "ilk-kez-ayse-2026-12-07.defter"], Array(Ending.export_names("Ayşe", "2026-12-07", PackedStringArray())))
	# hostile dates
	for dt in ["", "../..", "2026/12/07", "2026-12-07/../../x", "\\", "x", "20261207", "2026-12-07\u0001"]:
		var nd: PackedStringArray = Ending.export_names("Ayşe", dt, PackedStringArray())
		t.ok("date '%s': safe names" % dt.replace("\u0001", "?"), nd.size() == 3 and _safe_name(nd[0]) and _safe_name(nd[1]) and _safe_name(nd[2]))

	# collisions: -2, -3, ...
	var one: PackedStringArray = PackedStringArray(["ilk-kez-ayse-2026-12-07.defter"])
	var n2: PackedStringArray = Ending.export_names("Ayşe", "2026-12-07", one)
	t.eq("a taken .defter gives -2", ["ilk-kez-ayse-2026-12-07-2-on.png", "ilk-kez-ayse-2026-12-07-2-arka.png", "ilk-kez-ayse-2026-12-07-2.defter"], Array(n2))
	var png_only: PackedStringArray = PackedStringArray(["ilk-kez-ayse-2026-12-07-on.png"])
	t.eq("a taken front png gives -2", "ilk-kez-ayse-2026-12-07-2.defter", Ending.export_names("Ayşe", "2026-12-07", png_only)[2])
	var back_only: PackedStringArray = PackedStringArray(["ilk-kez-ayse-2026-12-07-arka.png"])
	t.eq("a taken back png gives -2", "ilk-kez-ayse-2026-12-07-2.defter", Ending.export_names("Ayşe", "2026-12-07", back_only)[2])
	var two: PackedStringArray = PackedStringArray(["ilk-kez-ayse-2026-12-07.defter", "ilk-kez-ayse-2026-12-07-2.defter"])
	t.eq("-2 taken gives -3", "ilk-kez-ayse-2026-12-07-3.defter", Ending.export_names("Ayşe", "2026-12-07", two)[2])
	var many: PackedStringArray = PackedStringArray(["ilk-kez-ayse-2026-12-07.defter"])
	for k in range(2, 10):
		many.append("ilk-kez-ayse-2026-12-07-%d-arka.png" % k)
	t.eq("-2..-9 taken (by different files) gives -10", "ilk-kez-ayse-2026-12-07-10.defter", Ending.export_names("Ayşe", "2026-12-07", many)[2])
	var other: PackedStringArray = PackedStringArray(["ilk-kez-ali-2026-12-07.defter", "readme.txt"])
	t.eq("other people's files do not collide", "ilk-kez-ayse-2026-12-07.defter", Ending.export_names("Ayşe", "2026-12-07", other)[2])
	# never overwrites: no returned name is in the existing list, for a run of exports
	var shelf: PackedStringArray = PackedStringArray()
	var produced: Dictionary = {}
	var clash: bool = false
	for k in 12:
		var nn: PackedStringArray = Ending.export_names("Ayşe", "2026-12-07", shelf)
		for f in nn:
			if shelf.has(f) or produced.has(f):
				clash = true
			produced[f] = true
		shelf.append_array(nn)
	t.ok("twelve exports in a row never collide", not clash)
	t.eq("twelve exports: 36 files", 36, produced.size())
	# a different case of an existing file is the same file on Windows
	var upper: PackedStringArray = PackedStringArray(["ILK-KEZ-AYSE-2026-12-07.DEFTER"])
	t.ok("an existing name in other case (Windows is case-insensitive) is a collision", Ending.export_names("Ayşe", "2026-12-07", upper)[2] != "ilk-kez-ayse-2026-12-07.defter")

	# really on disk: write the three, ask again
	var dir: String = TMP.path_join("disk")
	DirAccess.make_dir_recursive_absolute(dir)
	var first: PackedStringArray = Ending.export_names("Ayşe", "2026-12-07", DirAccess.get_files_at(dir))
	for f in first:
		_write(dir.path_join(f), "x")
	var second: PackedStringArray = Ending.export_names("Ayşe", "2026-12-07", DirAccess.get_files_at(dir))
	t.ok("second export on disk gets other names", second[2] != first[2] and second[0] != first[0] and second[1] != first[1])
	t.eq("second export on disk has -2", "ilk-kez-ayse-2026-12-07-2.defter", second[2])
	t.eq("six distinct files on disk after both", 6, _unique_files(dir, first, second))

	# day_of
	var nb: Notebook = Notebook.new()
	nb.started_at = "2026-12-07T10:20:30"
	t.eq("day_of: iso", "2026-12-07", Ending.day_of(nb, "fb"))
	for bad in ["", "garbage", "2026-1x-07T00", "2026/12/07", "../../etc/pa", "26-12-07", "2026-12-0", "\u0661\u0662\u0663\u0664-12-07", "2026-12-07".to_upper().replace("-", "_")]:
		nb.started_at = bad
		t.eq("day_of: '%s' falls back" % bad, "fb", Ending.day_of(nb, "fb"))


func _unique_files(dir: String, a: PackedStringArray, b: PackedStringArray) -> int:
	var d: Dictionary = {}
	for f in a:
		d[f] = true
	for f in b:
		d[f] = true
	_write(dir.path_join(b[0]), "x")
	_write(dir.path_join(b[1]), "x")
	_write(dir.path_join(b[2]), "x")
	return DirAccess.get_files_at(dir).size() if d.size() == 6 else -1


func _import(t) -> void:
	var dir: String = TMP.path_join("import")
	DirAccess.make_dir_recursive_absolute(dir)

	# valid file
	var friend: Notebook = _nb(ID_A, [["ekmek", "Yarısına gelindiğinde bitmiş.", true], ["kar", "Beyaz ve sessiz.", false], ["yağmur", "", false]])
	friend.author = "Ali"
	t.eq("friend notebook saves", OK, friend.save(dir.path_join("ali.defter")))
	var ps: PlayerState = PlayerState.new()
	var e: Ending = Ending.new(ps)
	t.eq("a valid .defter is accepted", Ending.ACCEPTED, e.import_file(dir.path_join("ali.defter")))
	t.eq("it is in the library", 1, ps.library.size())
	t.eq("with its id", ID_A, ps.library[0].id)
	var av: Array[Entry] = ps.available_entries()
	t.eq("its entries become available", 3, av.size())
	var r: Round = Round.new(ps)
	t.eq("and strangers appear", 3, r.strangers().size())
	t.eq("a stranger of the notebook answers", "ask", r.touch("kar"))
	t.eq("verdict text for accepted is empty", "", Ending.verdict_text(Ending.ACCEPTED))

	# the same notebook twice
	t.eq("the same notebook twice: already here", Ending.ALREADY_HERE, e.import_file(dir.path_join("ali.defter")))
	t.eq("library not doubled", 1, ps.library.size())
	friend.author = "Ali (kopya)"
	friend.save(dir.path_join("ali-copy.defter"))
	t.eq("a copy under another file name: already here", Ending.ALREADY_HERE, e.import_file(dir.path_join("ali-copy.defter")))
	t.eq("library still one", 1, ps.library.size())

	# not notebooks
	var text_file: String = dir.path_join("not.defter")
	_write(text_file, "merhaba, ben bir defter değilim")
	var lib0: int = ps.library.size()
	t.eq("a text file", Ending.NOT_NOTEBOOK, e.import_file(text_file))
	_write(dir.path_join("empty.defter"), "")
	t.eq("an empty file", Ending.NOT_NOTEBOOK, e.import_file(dir.path_join("empty.defter")))
	t.eq("a missing file", Ending.NOT_NOTEBOOK, e.import_file(dir.path_join("yok.defter")))
	t.eq("an empty path", Ending.NOT_NOTEBOOK, e.import_file(""))
	t.eq("a folder", Ending.NOT_NOTEBOOK, e.import_file(dir))
	t.eq("null notebook", Ending.NOT_NOTEBOOK, e.import_notebook(null))
	_write(dir.path_join("broken.defter"), "{\"version\":1,\"id\":\"4444444444444444\",")
	t.eq("broken JSON", Ending.NOT_NOTEBOOK, e.import_file(dir.path_join("broken.defter")))
	_write(dir.path_join("array.defter"), "[1,2,3]")
	t.eq("JSON array", Ending.NOT_NOTEBOOK, e.import_file(dir.path_join("array.defter")))
	_write(dir.path_join("num.defter"), "42")
	t.eq("JSON number", Ending.NOT_NOTEBOOK, e.import_file(dir.path_join("num.defter")))
	_write(dir.path_join("null.defter"), "null")
	t.eq("JSON null", Ending.NOT_NOTEBOOK, e.import_file(dir.path_join("null.defter")))
	var good: Dictionary = _nb(ID_B, [["kar", "Beyaz.", false]]).to_dict()
	var variants: Array = []
	# "entries" missing is an empty notebook (Notebook.from_dict accepts it); not a violation.
	for k in ["version", "id"]:
		var v: Dictionary = good.duplicate(true)
		v.erase(k)
		variants.append([k + " missing", v])
	var v1: Dictionary = good.duplicate(true)
	v1["version"] = "1"
	variants.append(["version as text", v1])
	var v2: Dictionary = good.duplicate(true)
	v2["version"] = 2
	variants.append(["version 2", v2])
	var v3: Dictionary = good.duplicate(true)
	v3["id"] = 5
	variants.append(["id is a number", v3])
	for bad_id in ["../../x", "ZZZZZZZZZZZZZZZZ", "AAAAAAAAAAAAAAAA", "111111111111111", "11111111111111111", ""]:
		var v: Dictionary = good.duplicate(true)
		v["id"] = bad_id
		variants.append(["id '%s'" % bad_id, v])
	var v4: Dictionary = good.duplicate(true)
	v4["entries"] = "x"
	variants.append(["entries is text", v4])
	var v5: Dictionary = good.duplicate(true)
	v5["entries"] = [1, 2]
	variants.append(["entries are numbers", v5])
	var v6: Dictionary = good.duplicate(true)
	v6["entries"] = [{"thing": 5, "line": "x", "lived": false}]
	variants.append(["entry thing is a number", v6])
	var v7: Dictionary = good.duplicate(true)
	v7["entries"] = [{"thing": {"name": 5}, "line": "x", "lived": false}]
	variants.append(["thing name is a number", v7])
	var v8: Dictionary = good.duplicate(true)
	v8["entries"][0]["lived"] = "yes"
	variants.append(["lived as text", v8])
	var v9: Dictionary = good.duplicate(true)
	v9["entries"][0]["line"] = ["x"]
	variants.append(["line is an array", v9])
	var v10: Dictionary = good.duplicate(true)
	v10["entries"][0]["line"] = "a".repeat(Entry.MAX_LINE + 1)
	variants.append(["line over 120", v10])
	var v11: Dictionary = good.duplicate(true)
	v11["author"] = "a".repeat(Notebook.MAX_AUTHOR + 1)
	variants.append(["author over the limit", v11])
	var v12: Dictionary = good.duplicate(true)
	var many_entries: Array = []
	for k in Notebook.MAX_ENTRIES + 1:
		many_entries.append(good["entries"][0].duplicate(true))
	v12["entries"] = many_entries
	variants.append(["too many entries", v12])
	var v13: Dictionary = good.duplicate(true)
	v13["entries"][0]["thing"]["name"] = ""
	variants.append(["thing without a name", v13])
	var v14: Dictionary = good.duplicate(true)
	v14["entries"][0]["thing"]["banned"] = "kar"
	variants.append(["banned is text", v14])
	var v15: Dictionary = good.duplicate(true)
	v15["given_thing"] = 7
	variants.append(["given_thing is a number", v15])
	var idx: int = 0
	for pair in variants:
		var p: String = dir.path_join("var%d.defter" % idx)
		idx += 1
		_write(p, JSON.stringify(pair[1]))
		t.eq("wrong shape (%s): not a notebook" % pair[0], Ending.NOT_NOTEBOOK, e.import_file(p))
	t.eq("none of the bad files reached the library", lib0, ps.library.size())
	t.eq("verdict text: not a notebook", "Bu bir defter değil.", Ending.verdict_text(Ending.NOT_NOTEBOOK))
	t.eq("verdict text: already here", "Bu defter zaten burada.", Ending.verdict_text(Ending.ALREADY_HERE))
	t.eq("verdict text: own", "Bu senin defterin.", Ending.verdict_text(Ending.OWN))
	t.eq("verdict text of nonsense", "", Ending.verdict_text("saçma"))
	# the good one among the variants is fine (control)
	_write(dir.path_join("good.defter"), JSON.stringify(good))
	t.eq("control: the unbroken variant is accepted", Ending.ACCEPTED, e.import_file(dir.path_join("good.defter")))

	# size limit
	var base_json: String = JSON.stringify(_nb(ID_C, [["gül", "Kırmızı.", false]]).to_dict())
	var at_limit: String = base_json + " ".repeat(Notebook.MAX_FILE_BYTES - base_json.to_utf8_buffer().size())
	t.eq("test file is exactly at the limit", Notebook.MAX_FILE_BYTES, at_limit.to_utf8_buffer().size())
	_write(dir.path_join("limit.defter"), at_limit)
	var over: String = at_limit + " "
	_write(dir.path_join("over.defter"), over)
	t.eq("one byte over the limit: not a notebook", Ending.NOT_NOTEBOOK, e.import_file(dir.path_join("over.defter")))
	var lib1: int = ps.library.size()
	t.eq("a big (1 MB) file: not a notebook", Ending.NOT_NOTEBOOK, _import_big(e, dir))
	t.eq("oversized files import nothing", lib1, ps.library.size())
	t.eq("exactly at the limit is accepted", Ending.ACCEPTED, e.import_file(dir.path_join("limit.defter")))

	# the player's own notebooks
	var ps2: PlayerState = _seed_state()
	var e2: Ending = Ending.new(ps2)
	ps2.current.save(dir.path_join("today.defter"))
	t.eq("today's notebook dropped on the window: own", Ending.OWN, e2.import_file(dir.path_join("today.defter")))
	t.eq("own: nothing added", 1, ps2.library.size())
	var r2: Round = Round.new(ps2)
	_live(r2, "ekmek", "Fırından.")
	e2.sleep()
	e2.seal("Ayşe")
	var sealed_path: String = dir.path_join("sealed.defter")
	ps2.current.save(sealed_path)
	var old_id: String = ps2.current.id
	e2.start_new_day()
	t.eq("the sealed notebook (now on the shelf) dropped again: own, not 'already here'", Ending.OWN, e2.import_file(sealed_path))
	t.eq("own: library not doubled", 2, ps2.library.size())
	# after a relaunch (own saved and loaded)
	var e2b: Ending = Ending.new(ps2)
	e2b.load_dict(_rt(e2.to_dict()))
	t.eq("after a relaunch the export is still own", Ending.OWN, e2b.import_file(sealed_path))
	# own via a fresh PlayerState that only knows the id (own list, notebook not on the shelf)
	var ps2c: PlayerState = PlayerState.new()
	var e2c: Ending = Ending.new(ps2c)
	e2c.own[old_id] = true
	t.eq("own id with no shelf copy: still own", Ending.OWN, e2c.import_file(sealed_path))
	t.eq("own id: nothing imported", 0, ps2c.library.size())

	# a thing the player already lived is never offered, whatever a friend's notebook says
	var ps3: PlayerState = _seed_state()
	ps3.mark_lived("ekmek")
	var e3: Ending = Ending.new(ps3)
	var lived_nb: Notebook = _nb(ID_C, [["ekmek", "Çok güzel kokuyor.", true], ["gül", "Kırmızı.", false]])
	lived_nb.save(dir.path_join("lived.defter"))
	t.eq("a notebook with a lived thing is accepted", Ending.ACCEPTED, e3.import_file(dir.path_join("lived.defter")))
	var offered: Array = []
	for en in ps3.available_entries():
		offered.append(en.thing.id)
	t.ok("lived ekmek is not available", not offered.has("ekmek"))
	t.ok("the other entry is", offered.has("gül"))
	var r3: Round = Round.new(ps3)
	var ids: Array = []
	for x in r3.strangers():
		ids.append(x["thing_id"])
	t.ok("lived ekmek is not a stranger", not ids.has("ekmek"))
	t.eq("touching it does nothing", "", r3.touch("ekmek"))
	t.eq("a new stranger from the import answers", "ask", r3.touch("gül"))
	# a thing in today's notebook (e.g. the added one) is not offered either
	var ps4: PlayerState = _seed_state()
	var e4: Ending = Ending.new(ps4)
	e4.add_thing(e4.build_thing("Çıplak ayakla çimene bas.", "Çimen"))
	_nb("5555555555555555", [["çimen", "Yeşil ve ıslak.", true]]).save(dir.path_join("same-thing.defter"))
	t.eq("friend wrote about my added thing: accepted", Ending.ACCEPTED, e4.import_file(dir.path_join("same-thing.defter")))
	var in_town: bool = false
	for x in Round.new(ps4).strangers():
		if x["thing_id"] == "çimen":
			in_town = true
	t.ok("my added thing stays out of my town", not in_town)
	# a name mentioned in an entry of an own notebook does not leak back via the friend's copy of the same id
	var e5: Ending = Ending.new(PlayerState.new())
	t.eq("import_notebook accepts a built notebook", Ending.ACCEPTED, e5.import_notebook(_nb(ID_A, [["kar", "x", false]])))
	t.eq("import_notebook: the same again", Ending.ALREADY_HERE, e5.import_notebook(_nb(ID_A, [["kar", "x", false]])))
	t.eq("import_notebook: the current id", Ending.OWN, e5.import_notebook(_nb(e5.state.current.id, [["kar", "x", false]])))


func _import_big(e: Ending, dir: String) -> String:
	var p: String = dir.path_join("big.defter")
	var nb: Notebook = _nb(ID_C, [["gül", "Kırmızı.", false]])
	nb.author = "x"
	_write(p, JSON.stringify(nb.to_dict()) + " ".repeat(1000000))
	return e.import_file(p)


func _round_trip(t) -> void:
	var dir_a: String = TMP.path_join("player-a")
	var dir_b: String = TMP.path_join("player-b")
	DirAccess.make_dir_recursive_absolute(dir_a)
	DirAccess.make_dir_recursive_absolute(dir_b)

	# --- player A lives one thing, adds one, sleeps, relaunches, seals, exports ---
	var ps_a: PlayerState = _seed_state()
	var end_a: Ending = Ending.new(ps_a)
	var r_a: Round = Round.new(ps_a)
	var line_a: String = "Fırından çıktığı an yazılmış."
	t.ok("A lives ekmek", _live(r_a, "ekmek", line_a) != null)
	var thing_a: Thing = end_a.build_thing("Çıplak ayakla çimene bas.", "Çimen")
	t.ok("A adds a thing", end_a.add_thing(thing_a) != null)
	t.ok("A may say yoruldum only after three", not end_a.can_say_tired(r_a))
	end_a.sleep()
	# the game saves and closes; next launch reads it back
	var save_state: Variant = _rt(end_a.to_dict())
	t.eq("A's state saves", OK, ps_a.save(dir_a.path_join("save")))
	var ps_a2: PlayerState = PlayerState.load(dir_a.path_join("save"))
	var end_a2: Ending = Ending.new(ps_a2)
	end_a2.load_dict(save_state)
	t.ok("A relaunches asleep", end_a2.is_asleep())
	t.eq("A's added thing is remembered", "çimen", end_a2.added_id)
	t.eq("A's notebook came back with two entries", 2, ps_a2.current.entries.size())
	t.ok("A: should seal", end_a2.should_seal())
	var owner: String = end_a2.seal("  Ayşe   Nur ")
	t.eq("A's name", "Ayşe Nur", owner)
	var day: String = Ending.day_of(ps_a2.current, "2026-12-07")
	t.eq("the day is read from the notebook", ps_a2.current.started_at.substr(0, 10), day)
	var names: PackedStringArray = Ending.export_names(owner, day, DirAccess.get_files_at(dir_a))
	t.eq("A's export: three names", 3, names.size())
	t.ok("A's export name has the date", names[2].contains(day))
	t.eq("A writes the .defter", OK, ps_a2.current.save(dir_a.path_join(names[2])))
	t.ok("the file exists", FileAccess.file_exists(dir_a.path_join(names[2])))
	var names2: PackedStringArray = Ending.export_names(owner, day, DirAccess.get_files_at(dir_a))
	t.ok("a second export the same day gets other names", names2[2] != names[2])
	var a_old_id: String = ps_a2.current.id
	end_a2.start_new_day()
	t.ok("A: new notebook", ps_a2.current.id != a_old_id)
	t.ok("A: ekmek stays lived", ps_a2.has_lived("ekmek"))
	t.eq("A dropping their own export: own", Ending.OWN, end_a2.import_file(dir_a.path_join(names[2])))
	var r_a2: Round = Round.new(ps_a2)
	r_a2.own_books = end_a2.own
	var a_ids: Array = []
	for x in r_a2.strangers():
		a_ids.append(x["thing_id"])
	t.ok("A's own town has no çimen", not a_ids.has("çimen"))
	t.ok("A's own town has no ekmek", not a_ids.has("ekmek"))

	# --- player B (has the seed notebook too) imports it ---
	var ps_b: PlayerState = _seed_state()
	var end_b: Ending = Ending.new(ps_b)
	t.eq("B imports A's .defter", Ending.ACCEPTED, end_b.import_file(dir_a.path_join(names[2])))
	t.eq("B imports it only once", Ending.ALREADY_HERE, end_b.import_file(dir_a.path_join(names[2])))
	var by_id: Dictionary = {}
	for en in ps_b.available_entries():
		by_id[en.thing.id] = en
	t.ok("B is offered the lined thing", by_id.has("ekmek"))
	t.ok("B is offered the lineless added thing", by_id.has("çimen"))
	if by_id.has("ekmek"):
		var ek: Entry = by_id["ekmek"]
		t.eq("B hears A's line, not the seed's", line_a, ek.line)
		t.eq("A's line is a lived line", true, ek.lived)
		t.eq("by A", "Ayşe Nur", ek.author)
	if by_id.has("çimen"):
		var ci: Entry = by_id["çimen"]
		t.eq("added thing arrives without a line", "", ci.line)
		t.eq("added thing arrives not lived", false, ci.lived)
		t.eq("added thing keeps its task", thing_a.task, ci.thing.task)
		t.eq("added thing keeps its banned forms", Array(thing_a.banned), Array(ci.thing.banned))
		t.eq("added thing keeps its shape", thing_a.shape, ci.thing.shape)
		t.eq("added thing is signed", "Ayşe Nur", ci.author)
	# B plays both
	var r_b: Round = Round.new(ps_b)
	t.eq("B touches the lined thing", "ask", r_b.touch("ekmek"))
	t.eq("it has a line to read", false, r_b.has_no_line())
	r_b.skip_guess()
	t.eq("skip_guess does nothing for a lined thing", Round.Phase.ASK, r_b.phase)
	r_b.asked()
	r_b.listened()
	t.eq("B guesses right", true, r_b.guess("ekmek"))
	r_b.go(START)
	r_b.open_pen(START + 60.0)
	t.ok("B writes about ekmek", r_b.written("Kabuğu çıtır, içi buhar.") != null)
	t.eq("B touches the added thing", "ask", r_b.touch("çimen"))
	t.eq("it has no line", true, r_b.has_no_line())
	r_b.skip_guess()
	t.eq("no listening, no guessing: straight to the task", Round.Phase.TASK, r_b.phase)
	r_b.go(START + 100.0)
	t.ok("pen shut at 59.9 s", not r_b.open_pen(START + 159.9))
	t.ok("pen opens at 60 s", r_b.open_pen(START + 160.0))
	var wl: WritingLine = WritingLine.for_thing(r_b.entry.thing)
	wl.input("Çimen ıslak ve serin, ayak yeşil ")
	t.ok("B's words about the added thing are filtered (name, adjectives)", wl.dropped.has("Çimen") and wl.dropped.has("ıslak") and wl.dropped.has("serin"))
	wl.finish()
	var entry_b: Entry = r_b.written(wl.accepted_text())
	t.ok("B writes the first line of the added thing", entry_b != null)
	if entry_b != null:
		t.eq("B's entry is about çimen", "çimen", entry_b.thing.id)
		t.eq("B is the first to live it", true, entry_b.lived)
		t.ok("B's line is the filtered one", not entry_b.line.contains("Çimen") and entry_b.line != "")
	t.ok("B has lived both", ps_b.has_lived("ekmek") and ps_b.has_lived("çimen"))
	t.ok("neither is offered again", Round.new(ps_b).strangers().filter(func(x): return x["thing_id"] == "çimen" and not x["known"]).is_empty())
	# B seals its own day and A's thing travels on
	end_b.sleep()
	end_b.seal("")
	t.eq("B unnamed seals as adsız", "adsız", ps_b.current.author)
	var names_b: PackedStringArray = Ending.export_names("", Ending.day_of(ps_b.current, "2026-12-07"), PackedStringArray())
	t.ok("B's file name for an unnamed owner", names_b[2].contains("adsiz"))
	ps_b.current.save(dir_b.path_join(names_b[2]))
	# a third player C: fresh, no seed at all
	var ps_c: PlayerState = PlayerState.new()
	var end_c: Ending = Ending.new(ps_c)
	t.eq("C imports B's notebook", Ending.ACCEPTED, end_c.import_file(dir_b.path_join(names_b[2])))
	t.eq("C imports A's notebook", Ending.ACCEPTED, end_c.import_file(dir_a.path_join(names[2])))
	var c_things: Dictionary = {}
	for en in ps_c.available_entries():
		c_things[en.thing.id] = en
	t.eq("C is offered two things", 2, c_things.size())
	if c_things.has("çimen"):
		t.eq("C hears B's line for çimen (the best one)", true, c_things["çimen"].line != "")
	else:
		t.ok("C is offered çimen", false)
	if c_things.has("ekmek"):
		t.eq("C hears a line for ekmek", true, c_things["ekmek"].line != "")
	else:
		t.ok("C is offered ekmek", false)
