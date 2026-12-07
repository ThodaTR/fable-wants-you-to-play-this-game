extends RefCounted

const TMP: String = "user://test-tmp/ps"

func _nb(id: String, entries: Array) -> Notebook:
	var nb: Notebook = Notebook.new()
	nb.id = id
	for e in entries:
		nb.add_entry(Thing.create(e[0], "", PackedStringArray()), e[1], e[2])
	return nb

func _ids(arr: Array[Entry]) -> Array:
	var r: Array = []
	for e in arr:
		r.append(e.thing.id)
	return r

func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func run(t) -> void:
	var ps: PlayerState = PlayerState.new()
	t.ok("not lived", not ps.has_lived("kar"))
	ps.mark_lived("kar")
	t.ok("lived", ps.has_lived("kar"))

	# available_entries
	ps = PlayerState.new()
	ps.mark_lived("kar")
	ps.current.add_entry(Thing.create("Taş", "", PackedStringArray()), "", false)
	ps.library.append(_nb("1111111111111111", [["Kar", "x", true], ["Taş", "y", true], ["Su", "", false], ["Ay", "", true]]))
	ps.library.append(_nb("2222222222222222", [["SU", "satır", false], ["Ay", "", false], ["Ay", "çizgi", false], ["Gül", "g", false]]))
	ps.library.append(_nb("3333333333333333", [["Gül", "g2", true], ["Dağ", "", false]]))
	var av: Array[Entry] = ps.available_entries()
	var ids: Array = _ids(av)
	ids.sort()
	t.eq("available ids", ["ay", "dağ", "gül", "su"], ids)
	var by: Dictionary = {}
	for e in av: by[e.thing.id] = e
	if by.has("su"): t.eq("prefers non-empty line", "satır", by["su"].line)
	if by.has("ay"): t.eq("prefers line over lived", "çizgi", by["ay"].line)
	if by.has("gül"): t.eq("among lined prefers lived", "g2", by["gül"].line)
	t.eq("unique ids", ids.size(), _ids(av).size())
	# lived marks id even if entry was lived false elsewhere
	t.ok("lived excluded", not ids.has("kar"))
	t.ok("current excluded", not ids.has("taş"))

	# import
	var dir: String = TMP + "/imp"
	DirAccess.make_dir_recursive_absolute(dir)
	var other: Notebook = _nb("abcdefabcdefabcd", [["Kar", "", false]])
	other.save(dir + "/x.json")
	var p2: PlayerState = PlayerState.new()
	t.eq("import ok", OK, p2.import_notebook(dir + "/x.json"))
	t.eq("import duplicate", ERR_ALREADY_EXISTS, p2.import_notebook(dir + "/x.json"))
	t.eq("import missing", ERR_INVALID_DATA, p2.import_notebook(dir + "/none.json"))
	_write(dir + "/junk.json", "garbage")
	t.eq("import junk", ERR_INVALID_DATA, p2.import_notebook(dir + "/junk.json"))
	p2.current.save(dir + "/cur.json")
	t.eq("import own current", ERR_ALREADY_EXISTS, p2.import_notebook(dir + "/cur.json"))
	t.eq("library size", 1, p2.library.size())

	# save / load round trip
	var sd: String = TMP + "/save"
	var a: PlayerState = PlayerState.new()
	a.mark_lived("kar")
	a.mark_lived("su")
	a.current.author = "ben"
	a.current.add_entry(Thing.create("Ay", "", PackedStringArray()), "l", false)
	a.library.append(_nb("aaaaaaaaaaaaaaaa", [["Gül", "g", true]]))
	t.eq("save ok", OK, a.save(sd))
	t.eq("save again ok", OK, a.save(sd))
	var b: PlayerState = PlayerState.load(sd)
	t.ok("lived round trip", b.has_lived("kar") and b.has_lived("su") and not b.has_lived("ay"))
	t.eq("current id", a.current.id, b.current.id)
	t.eq("current author", "ben", b.current.author)
	t.eq("current entries", 1, b.current.entries.size())
	t.eq("library size", 1, b.library.size())
	if b.library.size() == 1: t.eq("library id", "aaaaaaaaaaaaaaaa", b.library[0].id)
	t.eq("load empty dir", 0, PlayerState.load(TMP + "/does-not-exist").library.size())

	# path traversal / bad names
	var evil: String = TMP + "/evil"
	var okid: String = "bbbbbbbbbbbbbbbb"
	var nbd: Dictionary = _nb(okid, [["Kar", "", false]]).to_dict()
	_write(evil + "/state.json", JSON.stringify({"version": 1, "lived_ids": [], "current_id": "../../x"}))
	_write(evil + "/notebooks/" + okid + ".json", JSON.stringify(nbd))
	var bad_inner: Dictionary = nbd.duplicate(true)
	bad_inner["id"] = "../../../evilevilevil"
	_write(evil + "/notebooks/cccccccccccccccc.json", JSON.stringify(bad_inner))
	var mism: Dictionary = nbd.duplicate(true)
	mism["id"] = "dddddddddddddddd"
	_write(evil + "/notebooks/eeeeeeeeeeeeeeee.json", JSON.stringify(mism))
	_write(evil + "/notebooks/..evil.json", JSON.stringify(nbd))
	_write(evil + "/notebooks/BBBBBBBBBBBBBBBB.json", JSON.stringify(nbd))
	_write(evil + "/notebooks/short.json", JSON.stringify(nbd))
	var ev: PlayerState = PlayerState.load(evil)
	var found: Array = []
	for n in ev.library: found.append(n.id)
	if ev.current.id != "": found.append(ev.current.id)
	t.ok("good notebook loaded", found.has(okid) or ev.current.id == okid)
	t.ok("bad inner id not loaded", not found.has("../../../evilevilevil"))
	t.ok("mismatched id not loaded", not found.has("dddddddddddddddd"))
	t.eq("only the valid one", 1, ev.library.size())

	# saving a notebook with invalid id must not write outside
	var tr: PlayerState = PlayerState.new()
	tr.current.id = "../../../escape"
	var r: Error = tr.save(TMP + "/trav")
	t.ok("save refuses bad id", r != OK)
	t.ok("no escape file", not FileAccess.file_exists("user://escape.json"))
