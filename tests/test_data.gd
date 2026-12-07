extends RefCounted

func _wf_for(adj: PackedStringArray, extra: PackedStringArray) -> WordFilter:
	var all: PackedStringArray = adj.duplicate()
	all.append_array(extra)
	return WordFilter.new(all)

func run(t) -> void:
	var f: FileAccess = FileAccess.open("res://data/hazir-sifatlar.txt", FileAccess.READ)
	t.ok("adjective file readable", f != null)
	if f == null:
		return
	var adj: PackedStringArray = WordFilter.parse_forms(f.get_as_text())
	f.close()
	t.ok("adjectives non-empty", adj.size() > 0)
	var wf: WordFilter = WordFilter.new(adj)
	for w in ["sıcaklığı", "sıcacık", "Soğuktu", "yumuşacık", "ILIK", "iyi", "kurudu", "tuhaftı"]:
		t.ok("banned: " + w, wf.is_banned(w))
	for w in ["kurul", "acıkmış", "iyimser", "sesi", "elma"]:
		t.ok("not banned: " + w, not wf.is_banned(w))

	var path: String = "res://data/tohum.defter"
	if not FileAccess.file_exists(path):
		t.ok("tohum.defter exists (MISSING at run time)", false)
		return
	var nb: Notebook = Notebook.load(path)
	t.ok("tohum.defter loads", nb != null)
	if nb == null:
		return
	t.eq("tohum entry count", 12, nb.entries.size())
	for e in nb.entries:
		var nm: String = e.thing.name
		t.eq("lived false: " + nm, false, e.lived)
		t.eq("author Fable: " + nm, "Fable", e.author)
		t.ok("line non-empty: " + nm, e.line != "")
		t.ok("line <=120: " + nm, e.line.length() <= 120)
		var fl: WordFilter = _wf_for(adj, e.thing.banned)
		for sp in fl.banned_spans(e.line):
			t.ok("banned word '%s' in line of '%s': %s" % [e.line.substr(sp.x, sp.y - sp.x), nm, e.line], false)
	_extra(t, adj, nb)

func _extra(t, adj: PackedStringArray, nb: Notebook) -> void:
	var wf: WordFilter = WordFilter.new(adj)
	for w in ["sert", "sertti", "sertleşti"]:
		t.ok("banned: " + w, wf.is_banned(w))
	for w in ["sertifika", "serdar"]:
		t.ok("not banned: " + w, not wf.is_banned(w))
	var forms: PackedStringArray = nb.entries[1].thing.banned
	t.eq("record 2 is ense", "ense", nb.entries[1].thing.name)
	var f2: WordFilter = _wf_for(adj, forms)
	var line: String = "elinde şu su"
	for w in ["eli", "elde", "suya", "sular"]:
		t.eq("record2 banned in tr line: " + w, 1, f2.banned_spans("ışık " + w + " var").size())
