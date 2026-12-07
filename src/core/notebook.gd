class_name Notebook
extends RefCounted
## A notebook of entries; serialized as JSON. Files may come from untrusted sources.

const VERSION: int = 1
const MAX_ENTRIES: int = 64
const MAX_AUTHOR: int = 40
const MAX_DATE: int = 40
const MAX_FILE_BYTES: int = 262144

var version: int = VERSION
var id: String = ""
var author: String = ""
var started_at: String = ""
var sealed_at: String = ""
var entries: Array[Entry] = []
var given_thing: Thing = null
## Language the lines are written in (spec 9a). A file without it is Turkish.
var lang: String = LangPack.DEFAULT


func _init() -> void:
	lang = LangPack.current_code()
	id = Crypto.new().generate_random_bytes(8).hex_encode()
	started_at = Time.get_datetime_string_from_system(false)


static func is_valid_id(s: String) -> bool:
	if s.length() != 16:
		return false
	for i in 16:
		var c: int = s.unicode_at(i)
		if not ((c >= 48 and c <= 57) or (c >= 97 and c <= 102)):
			return false
	return true


func add_entry(thing: Thing, line: String, lived: bool) -> void:
	var e: Entry = Entry.new()
	e.thing = thing
	e.line = line
	e.lived = lived
	e.author = author
	entries.append(e)


func seal() -> void:
	if sealed_at == "":
		sealed_at = Time.get_datetime_string_from_system(false)


func is_sealed() -> bool:
	return sealed_at != ""


func to_dict() -> Dictionary:
	var arr: Array = []
	for e in entries:
		var ed: Dictionary = e.to_dict()
		_put_lang(ed["thing"], e.thing)
		arr.append(ed)
	var gd: Variant = null
	if given_thing != null:
		gd = given_thing.to_dict()
		_put_lang(gd, given_thing)
	return {
		"version": version,
		"id": id,
		"lang": lang,
		"author": author,
		"started_at": started_at,
		"sealed_at": sealed_at,
		"entries": arr,
		"given_thing": gd,
	}


## A thing's language is written only when it differs from the notebook's (spec 9a), so a
## notebook in one language stays byte-identical to the files written before languages.
func _put_lang(thing_dict: Dictionary, thing: Thing) -> void:
	if thing.lang != "" and thing.lang != lang:
		thing_dict["lang"] = thing.lang


## The language of a stored thing: its own "lang" field, else the notebook's. "" when the
## field is there but not a well-formed code (the notebook is refused).
static func _thing_lang(thing_dict: Variant, notebook_lang: String) -> String:
	if typeof(thing_dict) != TYPE_DICTIONARY or not (thing_dict as Dictionary).has("lang"):
		return notebook_lang
	var lg: Variant = (thing_dict as Dictionary)["lang"]
	if typeof(lg) != TYPE_STRING or not LangPack.is_valid_code(lg):
		return ""
	return lg


static func from_dict(d: Variant) -> Notebook:
	if typeof(d) != TYPE_DICTIONARY:
		return null
	var dict: Dictionary = d
	var ver: Variant = dict.get("version")
	if typeof(ver) != TYPE_INT and typeof(ver) != TYPE_FLOAT:
		return null
	if float(ver) != float(VERSION):
		return null
	var nid: Variant = dict.get("id")
	var au: Variant = dict.get("author", "")
	var st: Variant = dict.get("started_at", "")
	var se: Variant = dict.get("sealed_at", "")
	var ents: Variant = dict.get("entries", [])
	var lg: Variant = dict.get("lang", LangPack.DEFAULT)
	if typeof(lg) != TYPE_STRING or not LangPack.is_valid_code(lg):
		return null
	if typeof(nid) != TYPE_STRING or typeof(au) != TYPE_STRING or typeof(st) != TYPE_STRING \
			or typeof(se) != TYPE_STRING or typeof(ents) != TYPE_ARRAY:
		return null
	if not is_valid_id(nid):
		return null
	var author_c: String = Thing.clean(au)
	var st_c: String = Thing.clean(st)
	var se_c: String = Thing.clean(se)
	if author_c.length() > MAX_AUTHOR or st_c.length() > MAX_DATE or se_c.length() > MAX_DATE:
		return null
	var ents_arr: Array = ents
	if ents_arr.size() > MAX_ENTRIES:
		return null
	var nb: Notebook = Notebook.new()
	nb.id = nid
	nb.author = author_c
	nb.started_at = st_c
	nb.sealed_at = se_c
	nb.lang = lg
	for raw in ents_arr:
		var e: Entry = Entry.from_dict(raw)
		if e == null:
			return null
		e.thing.lang = _thing_lang((raw as Dictionary).get("thing"), nb.lang)
		if e.thing.lang == "":
			return null
		nb.entries.append(e)
	var gt: Variant = dict.get("given_thing")
	if gt != null:
		var t: Thing = Thing.from_dict(gt)
		if t == null:
			return null
		t.lang = _thing_lang(gt, nb.lang)
		if t.lang == "":
			return null
		nb.given_thing = t
	return nb


## Atomic JSON write helper (also used by PlayerState).
static func write_json_atomic(path: String, data: Dictionary) -> Error:
	var base: String = path.get_base_dir()
	var mk: Error = DirAccess.make_dir_recursive_absolute(base)
	if mk != OK:
		return mk
	var tmp: String = path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	var r: Error = DirAccess.rename_absolute(tmp, path)
	if r != OK and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
		r = DirAccess.rename_absolute(tmp, path)
	if r != OK:
		DirAccess.remove_absolute(tmp)
	return r


## Reads a size-capped JSON file; returns null on any problem.
static func read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	if f.get_length() > MAX_FILE_BYTES:
		return null
	var text: String = f.get_as_text()
	f.close()
	var parser: JSON = JSON.new()
	if parser.parse(text) != OK:
		return null
	return parser.data


func save(path: String) -> Error:
	return write_json_atomic(path, to_dict())


static func load(path: String) -> Notebook:
	return from_dict(read_json(path))
