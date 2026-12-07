extends SceneTree
## Builds a language pack's data files from its source text, `data/<code>/pack.md` (spec 9a):
## pack.json, hazir-sifatlar.txt (the ready-made adjectives) and tohum.defter (the seed
## notebook, written through Notebook/Thing/Entry). Lines, tasks, names and banned forms are
## copied unchanged; the tool stops if any of them would not survive the notebook's own loading.
## It also reports seed lines caught by their own filter (they are reported, never changed).
##
##   godot --headless --path . --script res://tools/pack_from_md.gd -- --code=en --name=English
##       [--lower=plain|turkish] [--soften=false] [--fold=false]
##
## The seed notebook keeps the Turkish seed's id and dates: the town is laid out from the seed's
## id, so every language gets the same town, and thing ids are the Turkish ids.

const TURKISH_SEED: String = "res://data/tohum.defter"

var _errors: PackedStringArray = PackedStringArray()


func _init() -> void:
	var args: Dictionary = {"code": "", "name": "", "lower": "plain", "soften": "false", "fold": "false"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			args[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
	var code: String = args["code"]
	if not LangPack.is_valid_code(code) or args["name"] == "":
		printerr("usage: -- --code=<code> --name=<own name> [--lower=plain|turkish] [--soften=false] [--fold=false]")
		quit(2)
		return
	var dir: String = "res://data".path_join(code)
	var f: FileAccess = FileAccess.open(dir.path_join("pack.md"), FileAccess.READ)
	if f == null:
		printerr("cannot read %s" % dir.path_join("pack.md"))
		quit(2)
		return
	var sections: Dictionary = _sections(f.get_as_text())
	f.close()
	var pack: Dictionary = {
		"code": code,
		"name": args["name"],
		"filter": {"lower": args["lower"], "soften": args["soften"] == "true", "fold": args["fold"] == "true"},
		"seed": "tohum.defter",
		"adjectives": "hazir-sifatlar.txt",
		"function_word_max": 2,
		"function_words": _function_words(_find(sections, "Function words")),
		"words": _table(_find(sections, "Words on the page")),
		"sentences": _table(_find(sections, "Sentences")),
		"back": _back(_find(sections, "Back of the printed page")),
	}
	var adjectives: String = _code_block(_find(sections, "Ready-made adjectives"))
	var seed: Notebook = _seed(_find(sections, "Seed notebook"), _author(sections.get("", [])), code)
	if not _errors.is_empty():
		for e in _errors:
			printerr("ERROR " + e)
		quit(1)
		return
	var out: FileAccess = FileAccess.open(dir.path_join("pack.json"), FileAccess.WRITE)
	out.store_string(JSON.stringify(pack, "\t", false) + "\n")
	out.close()
	out = FileAccess.open(dir.path_join("hazir-sifatlar.txt"), FileAccess.WRITE)
	out.store_string(adjectives)
	out.close()
	if seed.save(dir.path_join("tohum.defter")) != OK:
		printerr("cannot write the seed notebook")
		quit(1)
		return
	_check(dir, seed, pack, adjectives)
	quit(0 if _errors.is_empty() else 1)


# --- Reading pack.md ---

## "## Heading" -> lines under it ("" holds the lines before the first heading).
func _sections(text: String) -> Dictionary:
	var out: Dictionary = {"": []}
	var current: String = ""
	for line in text.split("\n"):
		var l: String = line.trim_suffix("\r")
		if l.begins_with("## "):
			current = l.substr(3).strip_edges()
			out[current] = []
		else:
			(out[current] as Array).append(l)
	return out


func _find(sections: Dictionary, prefix: String) -> Array:
	for k: String in sections:
		if k.begins_with(prefix):
			return sections[k]
	_errors.append("pack.md has no section '%s'" % prefix)
	return []


## "| key | ... | text |" rows -> key: last column.
func _table(lines: Array) -> Dictionary:
	var out: Dictionary = {}
	for l: String in lines:
		if not l.begins_with("|") or l.begins_with("|---") or l.begins_with("| Key"):
			continue
		var cols: PackedStringArray = l.strip_edges().trim_prefix("|").trim_suffix("|").split("|")
		if cols.size() >= 2:
			out[cols[0].strip_edges()] = cols[cols.size() - 1].strip_edges()
	return out


func _back(lines: Array) -> Dictionary:
	var out: Dictionary = {"title": "", "rules": [], "small_print": "", "licence": ""}
	for l: String in lines:
		if l.begins_with("Title: "):
			out["title"] = l.substr(7)
		elif l.begins_with("Small print: "):
			out["small_print"] = l.substr(13)
		elif l.begins_with("Licence line: "):
			out["licence"] = l.substr(14)
		elif l.length() > 3 and l[0] >= "1" and l[0] <= "9" and l.substr(1, 2) == ". ":
			(out["rules"] as Array).append(l)
	for k in ["title", "small_print", "licence"]:
		if out[k] == "":
			_errors.append("back of the page: no %s" % k)
	if (out["rules"] as Array).size() != 4:
		_errors.append("back of the page: %d rules, not 4" % (out["rules"] as Array).size())
	return out


func _function_words(lines: Array) -> Array:
	for l: String in lines:
		if l.strip_edges() != "":
			return Array(l.strip_edges().split(" ", false))
	_errors.append("no function words")
	return []


func _code_block(lines: Array) -> String:
	var inside: bool = false
	var out: String = ""
	for l: String in lines:
		if l.begins_with("```"):
			if inside:
				return out
			inside = true
		elif inside:
			out += l + "\n"
	_errors.append("no adjective block")
	return out


func _author(head: Array) -> String:
	for l: String in head:
		var at: int = l.find("Author of the seed notebook: `")
		if at >= 0:
			var start: int = at + "Author of the seed notebook: `".length()
			return l.substr(start, l.find("`", start) - start)
	_errors.append("no seed author")
	return ""


## "### N. id `x`" blocks with "- Name:", "- Shape:", "- Task:", "- Banned:", "- Line:".
func _seed(lines: Array, author: String, code: String) -> Notebook:
	var turkish: Notebook = Notebook.load(TURKISH_SEED)
	var nb: Notebook = Notebook.new()
	nb.lang = code
	nb.author = author
	if turkish != null:
		nb.id = turkish.id
		nb.started_at = turkish.started_at
		nb.sealed_at = turkish.sealed_at
	else:
		_errors.append("cannot read %s" % TURKISH_SEED)
	var cur: Dictionary = {}
	var blocks: Array[Dictionary] = []
	for l: String in lines:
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
	for b in blocks:
		for key in ["Name", "Shape", "Task", "Banned", "Line"]:
			if not b.has(key):
				_errors.append("seed %s: no %s" % [b["id"], key])
		if _errors.size() > 0:
			continue
		var t: Thing = Thing.create(b["Name"], b["Task"], PackedStringArray(b["Banned"].split(" ", false)), b["Shape"])
		t.id = b["id"]
		var e: Entry = Entry.new()
		e.thing = t
		e.line = b["Line"]
		e.lived = false
		e.author = author
		nb.entries.append(e)
	if turkish != null and turkish.entries.size() != nb.entries.size():
		_errors.append("seed: %d entries, the Turkish seed has %d" % [nb.entries.size(), turkish.entries.size()])
	return nb


# --- Checking what was written ---

func _check(dir: String, written: Notebook, pack: Dictionary, adjectives: String) -> void:
	var back: Notebook = Notebook.load(dir.path_join("tohum.defter"))
	if back == null or back.entries.size() != written.entries.size():
		_errors.append("the seed notebook does not load back")
		return
	var turkish: Notebook = Notebook.load(TURKISH_SEED)
	for i in back.entries.size():
		var a: Entry = written.entries[i]
		var b: Entry = back.entries[i]
		if a.line != b.line or a.thing.name != b.thing.name or a.thing.task != b.thing.task \
				or a.thing.banned != b.thing.banned or a.thing.id != b.thing.id or a.thing.shape != b.thing.shape:
			_errors.append("seed %s changed on loading (a length limit?)" % a.thing.id)
		if turkish != null and turkish.entries[i].thing.id != b.thing.id:
			_errors.append("seed %d: id %s, the Turkish seed has %s" % [i + 1, b.thing.id, turkish.entries[i].thing.id])
		if turkish != null and turkish.entries[i].thing.shape != b.thing.shape:
			_errors.append("seed %s: shape %s, the Turkish seed has %s" % [b.thing.id, b.thing.shape, turkish.entries[i].thing.shape])
	# Lines caught by their own filter are reported, not changed.
	var forms: PackedStringArray = WordFilter.parse_forms(adjectives)
	for e in back.entries:
		var wf: WordFilter = WordFilter.new(WritingLine.forms_for(e.thing, forms), pack["filter"])
		for sp in wf.banned_spans(e.line):
			print("CAUGHT %s (%s): \"%s\" in: %s" % [e.thing.id, e.thing.name, e.line.substr(sp.x, sp.y - sp.x), e.line])
	print("PACK %s: %d words, %d sentences, %d function words, %d adjective forms, %d seed entries" % [
		pack["code"], (pack["words"] as Dictionary).size(), (pack["sentences"] as Dictionary).size(),
		(pack["function_words"] as Array).size(), forms.size(), back.entries.size()])
