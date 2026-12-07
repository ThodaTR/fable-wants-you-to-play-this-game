class_name PlayerState
extends RefCounted
## Persistent player data: lived things, current notebook, library of notebooks.

const MAX_LIVED: int = 100000

var lived_ids: Dictionary = {}
var current: Notebook = Notebook.new()
var library: Array[Notebook] = []


func has_lived(thing_id: String) -> bool:
	return lived_ids.has(thing_id)


func mark_lived(thing_id: String) -> void:
	lived_ids[thing_id] = true


static func _score(e: Entry) -> int:
	return (2 if e.line != "" else 0) + (1 if e.lived else 0)


func available_entries() -> Array[Entry]:
	var in_current: Dictionary = {}
	for e in current.entries:
		in_current[e.thing.id] = true
	var best: Dictionary = {}
	var order: Array[String] = []
	for nb in library:
		for e in nb.entries:
			var tid: String = e.thing.id
			if lived_ids.has(tid) or in_current.has(tid):
				continue
			if not best.has(tid):
				best[tid] = e
				order.append(tid)
			elif _score(e) > _score(best[tid]):
				best[tid] = e
	var out: Array[Entry] = []
	for tid in order:
		out.append(best[tid])
	return out


func import_notebook(path: String) -> Error:
	var nb: Notebook = Notebook.load(path)
	if nb == null:
		return ERR_INVALID_DATA
	if nb.id == current.id:
		return ERR_ALREADY_EXISTS
	for existing in library:
		if existing.id == nb.id:
			return ERR_ALREADY_EXISTS
	library.append(nb)
	return OK


func save(dir: String) -> Error:
	var ids: Array = lived_ids.keys()
	ids.sort()
	var err: Error = Notebook.write_json_atomic(dir.path_join("state.json"), {
		"version": 1,
		"lived_ids": ids,
		"current_id": current.id,
	})
	if err != OK:
		return err
	var all: Array[Notebook] = [current]
	all.append_array(library)
	for nb in all:
		if not Notebook.is_valid_id(nb.id):
			return ERR_INVALID_DATA
		err = nb.save(dir.path_join("notebooks").path_join(nb.id + ".json"))
		if err != OK:
			return err
	return OK


static func load(dir: String) -> PlayerState:
	var ps: PlayerState = PlayerState.new()
	var current_id: String = ""
	var st: Variant = Notebook.read_json(dir.path_join("state.json"))
	if typeof(st) == TYPE_DICTIONARY:
		var sd: Dictionary = st
		var lv: Variant = sd.get("lived_ids", [])
		if typeof(lv) == TYPE_ARRAY:
			var lva: Array = lv
			if lva.size() <= MAX_LIVED:
				for x in lva:
					if typeof(x) == TYPE_STRING and x.length() <= 200:
						ps.lived_ids[x] = true
		var cid: Variant = sd.get("current_id", "")
		if typeof(cid) == TYPE_STRING and Notebook.is_valid_id(cid):
			current_id = cid
	var nb_dir: String = dir.path_join("notebooks")
	if not DirAccess.dir_exists_absolute(nb_dir):
		return ps
	var files: PackedStringArray = DirAccess.get_files_at(nb_dir)
	files.sort()
	for fname in files:
		if not fname.ends_with(".json"):
			continue
		var stem: String = fname.get_basename()
		if not Notebook.is_valid_id(stem):
			continue
		var nb: Notebook = Notebook.load(nb_dir.path_join(fname))
		if nb == null or nb.id != stem:
			continue
		if nb.id == current_id:
			ps.current = nb
		else:
			ps.library.append(nb)
	return ps
