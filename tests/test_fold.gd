extends RefCounted

func _wf(forms: Array) -> WordFilter:
	return WordFilter.new(PackedStringArray(forms))

func _cnt(f: WordFilter, line: String) -> int:
	return f.banned_spans(line).size()

func run(t) -> void:
	t.eq("fold IŞIĞI", "isigi", Turkish.fold("IŞIĞI"))
	t.eq("fold İÇ", "ic", Turkish.fold("İÇ"))
	t.eq("fold all", "cgiosuaiu", Turkish.fold("çğıöşüâîû"))
	t.eq("fold ascii", "abc", Turkish.fold("ABC"))
	t.eq("fold empty", "", Turkish.fold(""))
	for c in ["ç", "ğ", "ı", "ö", "ş", "ü", "Ç", "Ğ", "İ", "Ö", "Ş", "Ü"]:
		t.ok("has_tr " + c, Turkish.has_turkish_letter("ab" + c + "cd"))
	t.ok("SICAGI no tr", not Turkish.has_turkish_letter("SICAGI"))
	t.ok("plain I no tr", not Turkish.has_turkish_letter("Iii I"))
	t.ok("empty no tr", not Turkish.has_turkish_letter(""))

	var f: WordFilter = _wf(["sıcak"])
	t.eq("sicak caught", 1, _cnt(f, "bu sicak"))
	t.eq("SICAGI caught", 1, _cnt(f, "bu SICAGI"))
	t.eq("sicak not caught w/ tr letter", 0, _cnt(f, "sicak bir gün"))
	t.eq("sıcak caught normal", 1, _cnt(f, "sıcak bir gün"))
	t.eq("ekmegi folded", 1, _cnt(_wf(["ekmek"]), "ekmegi yedim"))
	var e: WordFilter = _wf(["ekşi"])
	t.eq("eksi caught", 1, _cnt(e, "eksi tat"))
	t.eq("eksik caught (accepted FP)", 1, _cnt(e, "eksik kaldi"))
	t.eq("eksik not caught with tr letter", 0, _cnt(e, "bir şey eksik kaldı"))
	t.ok("is_banned never folds", not f.is_banned("sicak"))
	t.ok("is_banned_folded folds", f.is_banned_folded("sicak"))
	t.ok("is_banned_folded SICAGI", f.is_banned_folded("SICAGI"))
	# exact stays exact
	var ex: WordFilter = _wf(["=acı"])
	t.eq("=acı catches aci", 1, _cnt(ex, "bu aci"))
	t.eq("=acı not acil", 0, _cnt(ex, "bu acil"))
	# strip folded
	t.eq("strip folded", "bu", f.strip_banned("bu sicak"))

	# hidden chars
	var m: WordFilter = _wf(["ekmek"])
	for hc in [0x200B, 0x200C, 0x200D, 0x2060, 0xFEFF, 0xAD]:
		var line: String = "bir ek" + char(hc) + "mek var"
		var sp: Array[Vector2i] = m.banned_spans(line)
		t.eq("hidden %X count" % hc, 1, sp.size())
		if sp.size() == 1:
			t.eq("hidden %X span" % hc, Vector2i(4, 10), sp[0])
		t.eq("hidden %X strip" % hc, "bir var", m.strip_banned(line))
	var hs: Array[Vector2i] = m.banned_spans("\u200Bekmek\u200B")
	t.eq("hidden at edges count", 1, hs.size())
	# decomposed
	t.eq("s+cedilla", 1, _cnt(_wf(["şey"]), "bu s\u0327ey") if false else _cnt(_wf(["=şey"]), "bu s\u0327ey"))
	t.eq("c+cedilla", 1, _cnt(_wf(["=çok"]), "c\u0327ok"))
	t.eq("g+breve", 1, _cnt(_wf(["=ağa"]), "ag\u0306a"))
	t.eq("o+diaeresis", 1, _cnt(_wf(["=göz"]), "go\u0308z"))
	t.eq("u+diaeresis", 1, _cnt(_wf(["=gül"]), "gu\u0308l"))
	t.eq("S+cedilla capital", 1, _cnt(_wf(["=şey"]), "S\u0327EY"))
	t.eq("I+dot above", 1, _cnt(_wf(["=iyi"]), "I\u0307Y\u0130"))
	t.eq("decomposed counts as tr letter (no fold)", 0, _cnt(_wf(["=sey"]), "s\u0327ey"))
	var ds: Array[Vector2i] = _wf(["=şey"]).banned_spans("bu s\u0327ey ve")
	if ds.size() == 1:
		t.eq("decomposed span covers original", Vector2i(3, 7), ds[0])
	else:
		t.eq("decomposed span count", 1, ds.size())
	t.eq("decomposed strip", "bu ve", _wf(["=şey"]).strip_banned("bu s\u0327ey ve"))
