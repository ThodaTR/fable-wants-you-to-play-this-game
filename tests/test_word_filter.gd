extends RefCounted

func _wf(forms: Array) -> WordFilter:
	return WordFilter.new(PackedStringArray(forms))

func run(t) -> void:
	# parse_forms
	var pf: PackedStringArray = WordFilter.parse_forms("# yorum\nsıcak  soğu\n\n  # bir daha\n=iyi\tx\n")
	t.eq("parse_forms comment/whitespace", ["sıcak", "soğu", "=iyi\tx"], Array(pf))
	t.eq("parse_forms empty", 0, WordFilter.parse_forms("").size())
	t.eq("parse_forms only comments", 0, WordFilter.parse_forms("# a b\n# c").size())
	t.eq("parse_forms CRLF", ["a1", "b2"], Array(WordFilter.parse_forms("a1 b2\r\n")))

	# exact-only for <=3
	var f1: WordFilter = _wf(["kar"])
	t.ok("short exact hit", f1.is_banned("kar"))
	t.ok("short exact no prefix", not f1.is_banned("karga"))
	t.ok("short exact case", f1.is_banned("KAR"))
	var f1b: WordFilter = _wf(["sut"])
	t.ok("short no softening", not f1b.is_banned("sud"))
	# = exact
	var f2: WordFilter = _wf(["=ekmek"])
	t.ok("= exact hit", f2.is_banned("ekmek"))
	t.ok("= exact no prefix", not f2.is_banned("ekmekçi"))
	t.ok("= exact no softening", not f2.is_banned("ekmeği"))
	# prefix 4+
	var f3: WordFilter = _wf(["ekmek"])
	t.ok("prefix soften k->ğ", f3.is_banned("ekmeği"))
	t.ok("prefix plain", f3.is_banned("ekmekçi"))
	t.ok("prefix other not", not f3.is_banned("ekme"))
	var f4: WordFilter = _wf(["renk"])
	t.ok("nk->ng", f4.is_banned("rengi"))
	t.ok("nk not ğ", not f4.is_banned("reni") and not f4.is_banned("reğ"))
	t.ok("nk plain", f4.is_banned("renkli"))
	t.ok("kitap->kitabı", _wf(["kitap"]).is_banned("kitabı"))
	t.ok("ağaç->ağacı", _wf(["ağaç"]).is_banned("ağacı"))
	t.ok("kurt->kurdu", _wf(["kurt"]).is_banned("kurdu"))
	t.ok("ıslak case İ/I", _wf(["ılık"]).is_banned("ILIK"))
	t.ok("İyi case", _wf(["işte"]).is_banned("İŞTE"))
	t.ok("I dotless vs i", not _wf(["ılık"]).is_banned("ilik"))
	t.ok("empty word not banned", not _wf(["ekmek"]).is_banned(""))
	t.ok("empty filter", not _wf([]).is_banned("ekmek"))
	t.ok("form '=' alone ignored", not _wf(["="]).is_banned(""))
	# form given upper case
	t.ok("form uppercase", _wf(["EKMEK"]).is_banned("ekmeği"))
	# 4-letter boundary
	t.ok("len 4 is prefix", _wf(["abcd"]).is_banned("abcde"))
	t.ok("len 3 exact", not _wf(["abc"]).is_banned("abcd"))

	# spans
	var f5: WordFilter = _wf(["sıcak", "=iyi"])
	var line: String = "Hava sıcaktı, iyi ve iyiydi."
	var spans: Array[Vector2i] = f5.banned_spans(line)
	t.eq("spans count", 2, spans.size())
	if spans.size() == 2:
		t.eq("span1", Vector2i(5, 12), spans[0])
		t.eq("span2", Vector2i(14, 17), spans[1])
		t.eq("span1 text", "sıcaktı", line.substr(spans[0].x, spans[0].y - spans[0].x))
	t.eq("spans none", 0, f5.banned_spans("hiçbir şey").size())

	# strip
	t.eq("strip collapse+trim", "Hava ve", _wf(["sıcak", "=iyi"]).strip_banned("sıcak  Hava iyi ve sıcak"))
	t.eq("strip punctuation kept", "Hava, ve.", f5.strip_banned("Hava, iyi ve."))
	t.eq("strip all", "", f5.strip_banned("iyi sıcak"))
	t.eq("strip none", "a b", f5.strip_banned("a b"))
	t.eq("strip inner double spaces collapse", "a b", f5.strip_banned("a    b"))
