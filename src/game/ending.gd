class_name Ending
extends RefCounted
## The end of a day (spec 6, 6a). No nodes and no clock: callers pass dates and file lists.
##
## Day -> "yoruldum" (said to a tanıdık) -> the returned question (a task sentence, then a
## one-word name; the added thing enters the notebook without a line) -> sleep (ASLEEP is
## saved, the game closes itself) -> next launch: name, seal, export -> new day.
## Also: export file names and the verdict on a dropped notebook.

enum Stage { DAY, ASLEEP }

## Things that must be lived today before "yoruldum" can be said.
const MIN_LIVED: int = 3
const UNNAMED: String = "adsız"
const TIRED: String = "yoruldum"
const RETURNED_QUESTION: String = "Peki sen? İlk kez yaşamaya değer küçük bir şey söyler misin?"
const NAME_QUESTION: String = "Tek kelimeyle adı ne?"
const NEVER_MIND: String = "Olsun."
const SLEEP: String = "Son bir şey kaldı: uyu."
const NO_LINE: String = "Bunun için henüz kimse yazmadı. İlkini sen yazacaksın."
const WHOSE: String = "Bu defter kimin?"
## "Defterin burada: <yol>. Birine ver." on three lines, the path alone on the middle one, so
## the full stop cannot be read as part of the path.
const HERE_LINES: PackedStringArray = ["Defterin burada:", "%s", "Birine ver."]

## Import verdicts and what is said for each.
const ACCEPTED: String = "accepted"
const NOT_NOTEBOOK: String = "not_notebook"
const ALREADY_HERE: String = "already_here"
const OWN: String = "own"
const VERDICT_TEXT: Dictionary = {
	NOT_NOTEBOOK: "Bu bir defter değil.",
	ALREADY_HERE: "Bu defter zaten burada.",
	OWN: "Bu senin defterin.",
}
const EXPORT_PREFIX: String = "ilk-kez"
const MAX_STEM_NAME: int = 32
## Words this short are banned as whole words only (a stem would catch too much: "bir").
const SHORT_WORD: int = 3
## Words of the sentence that are never banned: up to this many letters, and this list.
const FUNCTION_WORD_MAX: int = 2
const FUNCTION_WORDS: PackedStringArray = ["bir", "ve", "ile", "bu", "şu", "için", "gibi", "çok",
		"sonra", "önce", "kadar", "her", "ama", "hem", "daha"]

var state: PlayerState = null
var stage: Stage = Stage.DAY
## Ids of the player's own earlier notebooks: never offered in their own town, and a drop of
## one of them is "Bu senin defterin.". Shared with Round.own_books.
var own: Dictionary = {}
## The thing added today ("" if none).
var added_id: String = ""


func _init(player_state: PlayerState) -> void:
	state = player_state


# --- The day ---

## Entries lived today: lived lines in the current notebook.
static func lived_today(player_state: PlayerState) -> int:
	var n: int = 0
	for e in player_state.current.entries:
		if e.lived:
			n += 1
	return n


## "yoruldum" may be said (to a tanıdık, between rounds) once three things are lived today,
## or when nothing is left to live.
func can_say_tired(game_round: Round) -> bool:
	if stage != Stage.DAY or game_round.phase != Round.Phase.IDLE:
		return false
	return lived_today(state) >= MIN_LIVED or game_round.available().is_empty()


# --- The returned question ---

## The added thing, from the task sentence and the one-word name, or null when either is
## empty or the name already belongs to a thing (the tanıdık says "Olsun.").
func build_thing(sentence: String, typed_name: String) -> Thing:
	var task: String = Thing.clean(sentence)
	var thing_name: String = name_from(typed_name)
	if not has_letter(task) or thing_name == "" or task.length() > Thing.MAX_TASK:
		return null
	if _thing_ids().has(Thing.make_id(thing_name)):
		return null
	return Thing.create(thing_name, task, banned_for(task, thing_name), shape_for(thing_name))


## A sentence with no letter in it (only punctuation, digits, spaces) counts as no answer.
static func has_letter(text: String) -> bool:
	for i in text.length():
		var c: String = text[i]
		if c.to_upper() != c.to_lower():
			return true
	return false


## The first word typed, lower-case, letters only; "" if there is none.
static func name_from(typed: String) -> String:
	var ws: Array[Dictionary] = Turkish.words(Thing.clean(typed))
	if ws.is_empty():
		return ""
	return Turkish.lower(ws[0]["text"]).substr(0, Thing.MAX_NAME)


## Banned forms of an added thing (spec 8): its name and the words of its sentence, except
## function words (so a normal line can still be written). The ready adjectives are added by
## WritingLine.forms_for() when someone writes about it.
static func banned_for(task: String, thing_name: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var words: Array[String] = [thing_name]
	for w in Turkish.words(task):
		var word: String = Turkish.lower(w["text"])
		if word.length() > FUNCTION_WORD_MAX and not FUNCTION_WORDS.has(word):
			words.append(word)
	for w in words:
		var form: String = ("=" + w) if w.length() <= SHORT_WORD else w
		if w == "" or form.length() > Thing.MAX_FORM or out.has(form):
			continue
		out.append(form)
		if out.size() >= Thing.MAX_FORMS:
			break
	return out


## One of the four generic shapes, chosen from the name's digest (same rule as the town).
static func shape_for(thing_name: String) -> String:
	return Shapes.generic_for(thing_name)


## The added thing enters today's notebook without a line.
func add_thing(thing: Thing) -> Entry:
	if thing == null or added_id != "":
		return null
	state.current.add_entry(thing, "", false)
	added_id = thing.id
	return state.current.entries[state.current.entries.size() - 1]


## The last task: sleep. Save right after this, then close.
func sleep() -> void:
	stage = Stage.ASLEEP


func is_asleep() -> bool:
	return stage == Stage.ASLEEP


# --- The next launch ---

## Seal and export only after a day in which something was lived or added (spec 6a).
func should_seal() -> bool:
	if stage != Stage.ASLEEP or state.current.is_sealed():
		return false
	return not state.current.entries.is_empty()


## The owner's name as kept: cleaned, at most Notebook.MAX_AUTHOR, "adsız" when empty.
static func owner_name(typed: String) -> String:
	var n: String = Thing.clean(typed)
	while n.contains("  "):
		n = n.replace("  ", " ")
	n = n.substr(0, Notebook.MAX_AUTHOR).strip_edges()
	return n if n != "" else UNNAMED


## Seals today's notebook under the owner's name (every entry carries it). Returns the name.
func seal(typed_name: String) -> String:
	var n: String = owner_name(typed_name)
	state.current.author = n
	for e in state.current.entries:
		e.author = n
	state.current.seal()
	return n


## A new day: today's notebook goes on the shelf (it stays the player's own), a new one
## begins. Lived words stay filled (lived ids are kept). An empty notebook is simply reused.
func start_new_day() -> void:
	if not state.current.entries.is_empty():
		own[state.current.id] = true
		state.library.append(state.current)
		state.current = Notebook.new()
	stage = Stage.DAY
	added_id = ""


# --- Export ---

## The date part (YYYY-MM-DD) of a notebook's start, or `fallback`.
static func day_of(nb: Notebook, fallback: String) -> String:
	var d: String = nb.started_at.substr(0, 10)
	var ok: bool = d.length() == 10 and d[4] == "-" and d[7] == "-"
	for i in [0, 1, 2, 3, 5, 6, 8, 9]:
		ok = ok and d.unicode_at(i) >= 48 and d.unicode_at(i) <= 57
	return d if ok else fallback


## ASCII-safe file stem from the owner's name and the date: "ilk-kez-ayse-2026-12-07".
static func file_stem(owner: String, date: String) -> String:
	var folded: String = Turkish.fold(owner)
	var ascii: String = ""
	for i in folded.length():
		var c: int = folded.unicode_at(i)
		if (c >= 97 and c <= 122) or (c >= 48 and c <= 57):
			ascii += folded[i]
		elif not ascii.ends_with("-"):
			ascii += "-"
	ascii = ascii.substr(0, MAX_STEM_NAME).strip_edges().trim_prefix("-").trim_suffix("-")
	if ascii == "":
		ascii = "adsiz"
	var safe_date: String = ""
	for i in date.length():
		var c: int = date.unicode_at(i)
		if (c >= 48 and c <= 57) or c == 45:
			safe_date += date[i]
	return "%s-%s-%s" % [EXPORT_PREFIX, ascii, safe_date] if safe_date != "" else "%s-%s" % [EXPORT_PREFIX, ascii]


## The three export file names [front PNG, back PNG, .defter]. Never overwrites: if any of
## them is already in `existing`, "-2", "-3"... is added to the stem.
static func export_names(owner: String, date: String, existing: PackedStringArray) -> PackedStringArray:
	var stem: String = file_stem(owner, date)
	# Windows file names ignore case: "ILK-KEZ-....DEFTER" is the same file.
	var taken: Dictionary = {}
	for f in existing:
		taken[f.to_lower()] = true
	var n: int = 1
	while true:
		var s: String = stem if n == 1 else "%s-%d" % [stem, n]
		var names: PackedStringArray = PackedStringArray([s + "-on.png", s + "-arka.png", s + ".defter"])
		var free: bool = true
		for f in names:
			if taken.has(f.to_lower()):
				free = false
		if free:
			return names
		n += 1
	return PackedStringArray()


# --- Import ---

## What a dropped file is: ACCEPTED (then it is in the library), NOT_NOTEBOOK, ALREADY_HERE
## or OWN. Validation is Notebook's own loading with its limits.
func import_file(path: String) -> String:
	return import_notebook(Notebook.load(path))


func import_notebook(nb: Notebook) -> String:
	if nb == null:
		return NOT_NOTEBOOK
	if nb.id == state.current.id or own.has(nb.id):
		return OWN
	for existing in state.library:
		if existing.id == nb.id:
			return ALREADY_HERE
	state.library.append(nb)
	return ACCEPTED


static func verdict_text(verdict: String) -> String:
	return VERDICT_TEXT.get(verdict, "")


# --- Saving ---

func to_dict() -> Dictionary:
	return {
		"stage": "asleep" if stage == Stage.ASLEEP else "day",
		"own": own.keys(),
		"added": added_id,
	}


func load_dict(d: Variant) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	var dict: Dictionary = d
	var sv: Variant = dict.get("stage", "")
	stage = Stage.ASLEEP if typeof(sv) == TYPE_STRING and sv == "asleep" else Stage.DAY
	var ov: Variant = dict.get("own", [])
	if typeof(ov) == TYPE_ARRAY:
		for x: Variant in ov:
			if typeof(x) == TYPE_STRING and Notebook.is_valid_id(x) and x != state.current.id:
				own[x] = true
	var av: Variant = dict.get("added", "")
	if typeof(av) == TYPE_STRING:
		for e in state.current.entries:
			if e.thing.id == av and e.line == "":
				added_id = av


func _thing_ids() -> Dictionary:
	var ids: Dictionary = {}
	var books: Array[Notebook] = [state.current]
	books.append_array(state.library)
	for nb in books:
		for e in nb.entries:
			ids[e.thing.id] = true
	return ids
