extends RefCounted

const TMP: String = "user://test-tmp/nb"

func _good() -> Dictionary:
	return {"version": 1, "id": "0123456789abcdef", "author": "A", "started_at": "s", "sealed_at": "", "entries": []}

func _entry(n: String, line: String = "", lived: bool = false) -> Dictionary:
	return {"thing": {"name": n, "task": "t", "banned": ["x"]}, "line": line, "lived": lived, "author": "au"}

func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func run(t) -> void:
	DirAccess.make_dir_recursive_absolute(TMP)
	# round trip
	var nb: Notebook = Notebook.new()
	nb.author = "Ayşe"
	nb.add_entry(Thing.create("Kar", "görev", PackedStringArray(["a", "b"]), "s"), "bir satır", true)
	nb.given_thing = Thing.create("Taş", "", PackedStringArray())
	var back: Notebook = Notebook.from_dict(nb.to_dict())
	t.ok("roundtrip", back != null)
	if back:
		t.eq("rt id", nb.id, back.id)
		t.eq("rt author", "Ayşe", back.author)
		t.eq("rt entries", 1, back.entries.size())
		t.eq("rt line", "bir satır", back.entries[0].line)
		t.eq("rt lived", true, back.entries[0].lived)
		t.eq("rt given", "taş", back.given_thing.id if back.given_thing else "")
	# JSON string round trip (floats for ints)
	var viajson: Variant = JSON.parse_string(JSON.stringify(nb.to_dict()))
	t.ok("json roundtrip", Notebook.from_dict(viajson) != null)

	# invalid inputs
	t.ok("non dict", Notebook.from_dict([1]) == null)
	t.ok("null", Notebook.from_dict(null) == null)
	t.ok("good baseline", Notebook.from_dict(_good()) != null)
	var d: Dictionary = _good(); d["version"] = 2
	t.ok("unknown version", Notebook.from_dict(d) == null)
	d = _good(); d.erase("version")
	t.ok("missing version", Notebook.from_dict(d) == null)
	d = _good(); d["version"] = "1"
	t.ok("version string", Notebook.from_dict(d) == null)
	d = _good(); d["id"] = "../../evil"
	t.ok("bad id", Notebook.from_dict(d) == null)
	d = _good(); d["id"] = "0123456789ABCDEF"
	t.ok("uppercase id", Notebook.from_dict(d) == null)
	d = _good(); d["id"] = "0123456789abcde"
	t.ok("short id", Notebook.from_dict(d) == null)
	d = _good(); d["author"] = 5
	t.ok("author int", Notebook.from_dict(d) == null)
	d = _good(); d["author"] = "x".repeat(41)
	t.ok("author 41", Notebook.from_dict(d) == null)
	d = _good(); d["author"] = "x".repeat(40)
	t.ok("author 40", Notebook.from_dict(d) != null)
	d = _good(); d["entries"] = "no"
	t.ok("entries not array", Notebook.from_dict(d) == null)
	d = _good(); d["entries"] = [5]
	t.ok("entry not dict", Notebook.from_dict(d) == null)
	d = _good(); d["entries"] = []
	for i in 64: d["entries"].append(_entry("e%d" % i))
	t.ok("64 entries ok", Notebook.from_dict(d) != null)
	d["entries"].append(_entry("e64"))
	t.ok("65 entries rejected", Notebook.from_dict(d) == null)
	d = _good(); d["entries"] = [_entry("a", "x".repeat(121))]
	t.ok("line 121 rejected", Notebook.from_dict(d) == null)
	d = _good(); d["entries"] = [_entry("a", "x".repeat(120))]
	t.ok("line 120 ok", Notebook.from_dict(d) != null)
	d = _good(); d["entries"] = [{"thing": {"name": "a"}, "line": 3}]
	t.ok("line int", Notebook.from_dict(d) == null)
	d = _good(); d["entries"] = [{"thing": {"name": "a"}, "lived": "yes"}]
	t.ok("lived string", Notebook.from_dict(d) == null)
	d = _good(); d["entries"] = [{"thing": {"name": "a"}, "author": "y".repeat(41)}]
	t.ok("entry author 41", Notebook.from_dict(d) == null)
	d = _good(); d["entries"] = [{"line": "x"}]
	t.ok("entry without thing", Notebook.from_dict(d) == null)
	d = _good(); d["entries"] = [{"thing": {"name": "a"}, "line": "l\u0007i\u0085ne"}]
	var cn: Notebook = Notebook.from_dict(d)
	t.ok("control chars entry parsed", cn != null)
	if cn: t.eq("control chars in line stripped", "line", cn.entries[0].line)
	d = _good(); d["bogus"] = {"a": 1}
	t.ok("unknown keys ignored", Notebook.from_dict(d) != null)
	d = _good(); d["given_thing"] = 5
	t.ok("given_thing bad", Notebook.from_dict(d) == null)
	d = _good(); d["given_thing"] = null
	t.ok("given_thing null ok", Notebook.from_dict(d) != null)

	# seal
	var s: Notebook = Notebook.new()
	t.ok("not sealed", not s.is_sealed())
	s.seal()
	t.ok("sealed", s.is_sealed())
	s.sealed_at = "FIXED"
	s.seal()
	t.eq("seal once", "FIXED", s.sealed_at)

	# save / load
	var p: String = TMP + "/a.json"
	t.eq("save ok", OK, nb.save(p))
	t.ok("load ok", Notebook.load(p) != null)
	nb.author = "Değişti"
	t.eq("overwrite ok", OK, nb.save(p))
	var l2: Notebook = Notebook.load(p)
	t.eq("overwrite content", "Değişti", l2.author if l2 else "<null>")
	t.ok("no tmp left", not FileAccess.file_exists(p + ".tmp"))
	t.ok("missing file", Notebook.load(TMP + "/nope.json") == null)
	_write(TMP + "/bad.json", "{not json")
	t.ok("invalid json", Notebook.load(TMP + "/bad.json") == null)
	_write(TMP + "/arr.json", "[1,2]")
	t.ok("json array", Notebook.load(TMP + "/arr.json") == null)
	_write(TMP + "/inv.json", JSON.stringify({"version": 9}))
	t.ok("invalid content", Notebook.load(TMP + "/inv.json") == null)
	_write(TMP + "/empty.json", "")
	t.ok("empty file", Notebook.load(TMP + "/empty.json") == null)
	# oversize: valid notebook padded with whitespace > 256 KB
	var big: Dictionary = _good()
	_write(TMP + "/big.json", JSON.stringify(big) + " ".repeat(262144))
	t.ok("oversize rejected", Notebook.load(TMP + "/big.json") == null)
	_write(TMP + "/ok-pad.json", JSON.stringify(big) + " ".repeat(1000))
	t.ok("small padded ok", Notebook.load(TMP + "/ok-pad.json") != null)
	t.ok("fresh id valid", Notebook.is_valid_id(Notebook.new().id))
