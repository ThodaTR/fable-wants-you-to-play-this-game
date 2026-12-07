class_name LangPack
extends RefCounted
## A language pack (spec 9a): everything the player reads or writes in one language, read from
## `res://data/<code>/pack.json`. A new language is a new data folder, never new code.
##
##   LangPack.use("en")                 # chosen at the first launch, kept in the save
##   LangPack.text("which")             # a sentence or a page word of the current pack
##   LangPack.current().lower(word)     # the pack's own lower-casing
##   LangPack.current().filter(forms)   # a WordFilter with the pack's rules
##   LangPack.local(thing)              # a thing from a notebook in another language, as the
##                                      # player's pack knows it (or unchanged)
##
## pack.json: code, name (the language's own name), filter {lower: "turkish"|"plain", soften,
## fold}, seed and adjectives (paths, relative to the folder or res://), function_word_max,
## function_words, words {...}, sentences {...}, back {title, rules, small_print, licence}.

const DATA_DIR: String = "res://data"
const PACK_FILE: String = "pack.json"
const DEFAULT: String = "tr"
## A notebook's language code: lower-case letters, optionally "-" and a region.
const MAX_CODE: int = 12

var code: String = ""
## The language's own name ("Türkçe", "English").
var name: String = ""
var lower_rule: String = "turkish"
var soften: bool = true
var fold: bool = true
var seed_path: String = ""
var adjectives_path: String = ""
var function_word_max: int = 2
var function_words: PackedStringArray = PackedStringArray()
var _words: Dictionary = {}
var _sentences: Dictionary = {}
var _back: Dictionary = {}
var _adjectives: PackedStringArray = PackedStringArray()
var _adjectives_read: bool = false
## Thing id -> Thing of the pack's seed notebook.
var _seed_things: Dictionary = {}
var _seed_read: bool = false

static var _current: LangPack = null
static var _cache: Dictionary = {}


# --- Choosing ---

## The pack in use (Turkish until another one is chosen).
static func current() -> LangPack:
	if _current == null:
		_current = load_code(DEFAULT)
		if _current == null:
			push_error("the default language pack is missing: %s" % DEFAULT)
			_current = LangPack.new()
			_current.code = DEFAULT
	return _current


## Makes `lang` the pack in use. False (and nothing changes) if there is no such pack.
static func use(lang: String) -> bool:
	var p: LangPack = load_code(lang)
	if p == null:
		return false
	_current = p
	return true


static func current_code() -> String:
	return current().code


## Codes of every pack under res://data, sorted (Turkish first, it is the original).
static func available() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for d in DirAccess.get_directories_at(DATA_DIR):
		if is_valid_code(d) and FileAccess.file_exists(DATA_DIR.path_join(d).path_join(PACK_FILE)):
			out.append(d)
	out.sort()
	if out.has(DEFAULT):
		out.remove_at(out.find(DEFAULT))
		out.insert(0, DEFAULT)
	return out


## Format check for a language code from an untrusted file.
static func is_valid_code(s: String) -> bool:
	if s.length() < 2 or s.length() > MAX_CODE:
		return false
	for i in s.length():
		var c: int = s.unicode_at(i)
		var ok: bool = (c >= 97 and c <= 122) or (i >= 2 and (c == 45 or (c >= 48 and c <= 57)))
		if not ok:
			return false
	return true


static func load_code(lang: String) -> LangPack:
	if not is_valid_code(lang):
		return null
	if _cache.has(lang):
		return _cache[lang]
	var dir: String = DATA_DIR.path_join(lang)
	var raw: Variant = Notebook.read_json(dir.path_join(PACK_FILE))
	if typeof(raw) != TYPE_DICTIONARY:
		return null
	var d: Dictionary = raw
	var p: LangPack = LangPack.new()
	p.code = lang
	p.name = str(d.get("name", lang))
	var f: Variant = d.get("filter", {})
	if typeof(f) == TYPE_DICTIONARY:
		p.lower_rule = str(f.get("lower", "plain"))
		p.soften = f.get("soften", false) == true
		p.fold = f.get("fold", false) == true
	p.seed_path = _resolve(dir, str(d.get("seed", "")))
	p.adjectives_path = _resolve(dir, str(d.get("adjectives", "")))
	p.function_word_max = int(d.get("function_word_max", 2))
	p.function_words = PackedStringArray(d.get("function_words", []))
	for key in ["words", "sentences", "back"]:
		if typeof(d.get(key)) != TYPE_DICTIONARY:
			push_error("language pack %s: '%s' is missing" % [lang, key])
	p._words = d.get("words", {}) if typeof(d.get("words")) == TYPE_DICTIONARY else {}
	p._sentences = d.get("sentences", {}) if typeof(d.get("sentences")) == TYPE_DICTIONARY else {}
	p._back = d.get("back", {}) if typeof(d.get("back")) == TYPE_DICTIONARY else {}
	_cache[lang] = p
	return p


static func _resolve(dir: String, path: String) -> String:
	if path == "" or path.begins_with("res://"):
		return path
	return dir.path_join(path)


# --- Text ---

## A sentence or a page word of the current pack ("" and an error if the pack lacks it).
static func text(key: String) -> String:
	return current().get_text(key)


func get_text(key: String) -> String:
	if _sentences.has(key):
		return str(_sentences[key])
	if _words.has(key):
		return str(_words[key])
	push_error("language pack %s has no text '%s'" % [code, key])
	return ""


## Back of the printed page: "title", "small_print", "licence" (String), "rules" (Array).
func back(key: String) -> Variant:
	return _back.get(key, "")


# --- Filter rules (spec 9a) ---

func lower(s: String) -> String:
	return Turkish.lower(s) if lower_rule == "turkish" else s.to_lower()


func words(s: String) -> Array[Dictionary]:
	return Turkish.words(s)


## WordFilter.new() rules for this pack.
func rules() -> Dictionary:
	return {"lower": lower_rule, "soften": soften, "fold": fold}


## Filter rules of any language code: its pack's, the current pack's for "", plain rules for a
## well-formed code with no pack here (a notebook from a newer build).
static func rules_for(lang: String) -> Dictionary:
	if lang == "":
		return current().rules()
	var p: LangPack = load_code(lang)
	return p.rules() if p != null else WordFilter.PLAIN_RULES


func filter(forms: PackedStringArray) -> WordFilter:
	return WordFilter.new(forms, rules())


func adjectives() -> PackedStringArray:
	if not _adjectives_read:
		_adjectives_read = true
		var f: FileAccess = FileAccess.open(adjectives_path, FileAccess.READ)
		if f == null:
			push_error("cannot read %s" % adjectives_path)
		else:
			_adjectives = WordFilter.parse_forms(f.get_as_text())
			f.close()
	return _adjectives


# --- Seed and things ---

func seed_book() -> Notebook:
	return Notebook.load(seed_path)


## The pack's own thing for `id`, or null.
func seed_thing(id: String) -> Thing:
	if not _seed_read:
		_seed_read = true
		var nb: Notebook = seed_book()
		if nb != null:
			for e in nb.entries:
				_seed_things[e.thing.id] = e.thing
	return _seed_things.get(id)


## A thing from a notebook in another language, shown and filtered as the player's pack knows
## it; a thing the pack does not know keeps its own name, task and forms.
static func local(thing: Thing) -> Thing:
	if thing == null:
		return null
	var p: LangPack = current()
	if thing.lang == "" or thing.lang == p.code:
		return thing
	var own: Thing = p.seed_thing(thing.id)
	return own if own != null else thing
