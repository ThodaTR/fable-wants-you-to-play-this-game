class_name Thing
extends RefCounted
## Something to live in the world, with its task and banned word forms.

const MAX_NAME: int = 40
const MAX_TASK: int = 160
const MAX_FORM: int = 40
const MAX_FORMS: int = 32
const MAX_SHAPE: int = 40

var id: String = ""
var name: String = ""
var task: String = ""
var banned: PackedStringArray = PackedStringArray()
var shape: String = ""
## Language the thing was written in ("" = the player's own). Stored by Notebook only when it
## differs from the notebook's language; a missing field means the notebook's.
var lang: String = ""


static func make_id(thing_name: String) -> String:
	var parts: PackedStringArray = Turkish.lower(thing_name).split(" ", false)
	return " ".join(parts)


## Characters that take no room and carry no letter: soft hyphen, zero-width space/joiners,
## direction marks and overrides, word joiner, byte-order mark. The one list for Thing.clean,
## WordFilter (ignored while matching) and WritingLine (not content).
static func is_invisible(code: int) -> bool:
	return code == 0x00AD or (code >= 0x200B and code <= 0x200F) or (code >= 0x202A and code <= 0x202E) \
			or code == 0x2060 or (code >= 0x2066 and code <= 0x2069) or code == 0xFEFF


static func clean(s: String) -> String:
	var out: String = ""
	for i in s.length():
		var code: int = s.unicode_at(i)
		if code < 32 or (code >= 0x7F and code <= 0x9F) or is_invisible(code):
			continue
		out += s[i]
	return out.strip_edges()


static func create(thing_name: String, thing_task: String, thing_banned: PackedStringArray, thing_shape: String = "") -> Thing:
	var t: Thing = Thing.new()
	t.name = thing_name
	t.id = make_id(thing_name)
	t.task = thing_task
	t.banned = thing_banned
	t.shape = thing_shape
	return t


func to_dict() -> Dictionary:
	return { "id": id, "name": name, "task": task, "banned": Array(banned), "shape": shape }


static func from_dict(d: Variant) -> Thing:
	if typeof(d) != TYPE_DICTIONARY:
		return null
	var dict: Dictionary = d
	var n: Variant = dict.get("name")
	var tk: Variant = dict.get("task", "")
	var sh: Variant = dict.get("shape", "")
	var bn: Variant = dict.get("banned", [])
	var iv: Variant = dict.get("id", "")
	if typeof(n) != TYPE_STRING or typeof(tk) != TYPE_STRING or typeof(sh) != TYPE_STRING:
		return null
	if typeof(bn) != TYPE_ARRAY:
		return null
	var name_c: String = clean(n)
	var task_c: String = clean(tk)
	var shape_c: String = clean(sh)
	if name_c == "" or name_c.length() > MAX_NAME or task_c.length() > MAX_TASK or shape_c.length() > MAX_SHAPE:
		return null
	var forms_in: Array = bn
	if forms_in.size() > MAX_FORMS:
		return null
	var forms: PackedStringArray = PackedStringArray()
	for f in forms_in:
		if typeof(f) != TYPE_STRING:
			return null
		var fc: String = clean(f)
		if fc.length() > MAX_FORM:
			return null
		if fc != "":
			forms.append(fc)
	var t: Thing = create(name_c, task_c, forms, shape_c)
	# Ids are language-free (spec 9a): "bread" in an English notebook is still "ekmek". A stored
	# id is kept when it is well formed; otherwise the id comes from the name, as before.
	if typeof(iv) == TYPE_STRING:
		var id_c: String = clean(iv)
		if id_c != "" and id_c.length() <= MAX_NAME and make_id(id_c) == id_c:
			t.id = id_c
	return t
