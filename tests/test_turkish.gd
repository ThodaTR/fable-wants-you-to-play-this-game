extends RefCounted

func run(t) -> void:
	t.eq("lower I", "ı", Turkish.lower("I"))
	t.eq("lower İ", "i", Turkish.lower("İ"))
	t.eq("lower I+dot", "i", Turkish.lower("I\u0307"))
	t.eq("lower ISIK", "ısık", Turkish.lower("ISIK"))
	t.eq("lower İSTANBUL", "istanbul", Turkish.lower("İSTANBUL"))
	t.eq("lower ÇĞÖŞÜ", "çğöşü", Turkish.lower("ÇĞÖŞÜ"))
	t.eq("lower empty", "", Turkish.lower(""))
	t.eq("lower mixed", "ılık ev", Turkish.lower("ILIK Ev"))
	t.eq("lower I+dot in word", "iyi", Turkish.lower("I\u0307yi"))

	var w: Array[Dictionary] = Turkish.words("Kar, ağaç; çiğ_şu 12 üç.")
	var texts: Array = []
	for x in w:
		texts.append(x["text"])
	t.eq("words texts", ["Kar", "ağaç", "çiğ", "şu", "üç"], texts)
	t.eq("words start", 0, w[0]["start"])
	t.eq("words end exclusive", 3, w[0]["end"])
	t.eq("words index into original", "ağaç", "Kar, ağaç; çiğ_şu 12 üç.".substr(w[1]["start"], w[1]["end"] - w[1]["start"]))

	var a: Array[Dictionary] = Turkish.words("o'nun 3kez ev")
	var at: Array = []
	for x in a:
		at.append(x["text"])
	t.eq("apostrophe/digit separate", ["o", "nun", "kez", "ev"], at)

	var u: Array[Dictionary] = Turkish.words("İnşâ ıslık îkâz û")
	var ut: Array = []
	for x in u:
		ut.append(x["text"])
	t.eq("special letters", ["İnşâ", "ıslık", "îkâz", "û"], ut)

	t.eq("words empty", 0, Turkish.words("").size())
	t.eq("words only punct", 0, Turkish.words(" ,.;'123\n\t").size())
	t.eq("words newline/tab separate", 2, Turkish.words("a\nb").size())
