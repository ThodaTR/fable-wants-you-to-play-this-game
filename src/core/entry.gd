class_name Entry
extends RefCounted
## One notebook entry: a thing and (maybe) a line written about it.

const MAX_LINE: int = 120
const MAX_AUTHOR: int = 40

var thing: Thing = null
var line: String = ""
var lived: bool = false
var author: String = ""


func to_dict() -> Dictionary:
	return { "thing": thing.to_dict(), "line": line, "lived": lived, "author": author }


static func from_dict(d: Variant) -> Entry:
	if typeof(d) != TYPE_DICTIONARY:
		return null
	var dict: Dictionary = d
	var ln: Variant = dict.get("line", "")
	var lv: Variant = dict.get("lived", false)
	var au: Variant = dict.get("author", "")
	if typeof(ln) != TYPE_STRING or typeof(lv) != TYPE_BOOL or typeof(au) != TYPE_STRING:
		return null
	var t: Thing = Thing.from_dict(dict.get("thing"))
	if t == null:
		return null
	var line_c: String = Thing.clean(ln)
	var author_c: String = Thing.clean(au)
	if line_c.length() > MAX_LINE or author_c.length() > MAX_AUTHOR:
		return null
	var e: Entry = Entry.new()
	e.thing = t
	e.line = line_c
	e.lived = lv
	e.author = author_c
	return e
