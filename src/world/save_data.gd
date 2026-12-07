class_name SaveData
extends RefCounted
## What the town needs from disk: the player's state (with the seed notebook in the library)
## and the town file (first-hint flag, what the strangers remember, a pending task).
## `dir` == "" means nothing is read from or written to disk.

const SEED_FILE: String = "res://data/tohum.defter"
const TOWN_FILE: String = "town.json"
## Stage 1 kept only the hint flag, in this file.
const OLD_UI_FILE: String = "ui.json"

var dir: String = ""
var state: PlayerState = PlayerState.new()
var hint_seen: bool = false
## Round.to_dict() as last saved (read by Round.load_dict at launch).
var town: Dictionary = {}
## Ending.to_dict() as last saved (the end of the day: asleep, own notebooks, added thing).
var ending: Dictionary = {}
var seed_id: String = ""
## The language of this save (spec 9a), "" while a new save has not chosen one yet. A save
## from before languages existed is Turkish.
var lang: String = ""


static func open(data_dir: String) -> SaveData:
	var sd: SaveData = SaveData.new()
	sd.dir = data_dir
	if data_dir == "":
		sd.lang = LangPack.current_code()
	else:
		sd.lang = _saved_lang(data_dir)
		if sd.lang != "" and not LangPack.use(sd.lang):
			push_warning("the save's language '%s' has no pack; using %s" % [sd.lang, LangPack.DEFAULT])
			sd.lang = LangPack.DEFAULT
			LangPack.use(sd.lang)
		sd.state = PlayerState.load(data_dir)
		var t: Variant = Notebook.read_json(data_dir.path_join(TOWN_FILE))
		if typeof(t) != TYPE_DICTIONARY:
			t = Notebook.read_json(data_dir.path_join(OLD_UI_FILE))
		if typeof(t) == TYPE_DICTIONARY:
			var td: Dictionary = t
			var hv: Variant = td.get("hint_seen", false)
			sd.hint_seen = typeof(hv) == TYPE_BOOL and hv
			var rv: Variant = td.get("round", {})
			if typeof(rv) == TYPE_DICTIONARY:
				sd.town = rv
			var ev: Variant = td.get("ending", {})
			if typeof(ev) == TYPE_DICTIONARY:
				sd.ending = ev
	sd._ensure_seed()
	return sd


## The language kept in the town file; Turkish for a save from before languages; "" when there
## is no save at all yet (the first launch asks).
static func _saved_lang(data_dir: String) -> String:
	var t: Variant = Notebook.read_json(data_dir.path_join(TOWN_FILE))
	if typeof(t) == TYPE_DICTIONARY:
		var lv: Variant = (t as Dictionary).get("lang")
		if typeof(lv) == TYPE_STRING and LangPack.is_valid_code(lv):
			return lv
		return LangPack.DEFAULT
	if FileAccess.file_exists(data_dir.path_join(OLD_UI_FILE)) or FileAccess.file_exists(data_dir.path_join("state.json")):
		return LangPack.DEFAULT
	return ""


## The first launch's choice: the pack is used from now on, the seed is that language's seed,
## and the choice is written down.
func choose_lang(code: String) -> bool:
	if not LangPack.use(code):
		return false
	lang = code
	if state.current.entries.is_empty():
		state.current.lang = code
	for nb in state.library.duplicate():
		if nb.id == seed_id:
			state.library.erase(nb)
	_ensure_seed()
	_write_town()
	return true


## The seed notebook of the save's language always sits in the library (in memory; it ships
## with the game). Turkish: SEED_FILE.
func _ensure_seed() -> void:
	var path: String = LangPack.current().seed_path
	var seed_book: Notebook = Notebook.load(path)
	if seed_book == null:
		push_error("seed notebook could not be loaded: %s" % path)
		return
	seed_id = seed_book.id
	if state.current.id == seed_book.id:
		return
	for nb in state.library:
		if nb.id == seed_book.id:
			return
	state.library.push_front(seed_book)


func mark_hint_seen() -> void:
	if hint_seen:
		return
	hint_seen = true
	_write_town()


## Saves everything: the player's notebooks and lived things (not the seed, it ships with the
## game) and the town file with `round_data` (Round.to_dict()) and `ending_data`
## (Ending.to_dict(); the last one is kept when empty).
func save_all(round_data: Dictionary, ending_data: Dictionary = {}) -> Error:
	town = round_data
	if not ending_data.is_empty():
		ending = ending_data
	if dir == "":
		return OK
	var seed_book: Notebook = null
	for nb in state.library:
		if nb.id == seed_id:
			seed_book = nb
	if seed_book != null:
		state.library.erase(seed_book)
	var err: Error = state.save(dir)
	if seed_book != null:
		state.library.push_front(seed_book)
	if err != OK:
		push_error("could not save the notebook: %s" % error_string(err))
		return err
	return _write_town()


func _write_town() -> Error:
	if dir == "":
		return OK
	var err: Error = Notebook.write_json_atomic(dir.path_join(TOWN_FILE),
			{"version": 1, "lang": lang, "hint_seen": hint_seen, "round": town, "ending": ending})
	if err != OK:
		push_warning("could not save the town: %s" % error_string(err))
	return err


## Every thing that has a calligram in town, first appearance order, unique by id.
func things() -> Array[Thing]:
	var seen: Dictionary = {}
	var out: Array[Thing] = []
	for nb in _all_books():
		for e in nb.entries:
			if not seen.has(e.thing.id):
				seen[e.thing.id] = true
				out.append(e.thing)
	return out


## Lines written for a thing: unlived (hollow) lines first, then lived (filled) ones.
func lines_for(thing_id: String) -> Array[Entry]:
	var hollow: Array[Entry] = []
	var filled: Array[Entry] = []
	for nb in _all_books():
		for e in nb.entries:
			if e.thing.id != thing_id or e.line == "":
				continue
			if e.lived:
				filled.append(e)
			else:
				hollow.append(e)
	hollow.append_array(filled)
	return hollow


## Stable seed for the town layout. Only the seed notebook counts, so the town stays the
## same town when days are sealed and notebooks are dropped in (spec 6a "aynı kasaba").
func layout_key() -> String:
	return seed_id


func lived_count(things_in_town: Array[Thing]) -> int:
	var n: int = 0
	for t in things_in_town:
		if state.has_lived(t.id):
			n += 1
	return n


func _all_books() -> Array[Notebook]:
	var out: Array[Notebook] = []
	out.append_array(state.library)
	out.append(state.current)
	return out
