class_name Turkish
extends RefCounted
## Turkish-aware lowercase and word tokenizing.


static func lower(s: String) -> String:
	var out: String = ""
	var n: int = s.length()
	var i: int = 0
	while i < n:
		var c: String = s[i]
		if c == "I":
			if i + 1 < n and s.unicode_at(i + 1) == 0x307:
				out += "i"
				i += 2
				continue
			out += "ı"
		elif c == "İ":
			out += "i"
		else:
			out += c.to_lower()
		i += 1
	return out


static func is_letter(c: String) -> bool:
	if c.length() != 1:
		return false
	var code: int = c.unicode_at(0)
	if code < 0x80:
		return (code >= 65 and code <= 90) or (code >= 97 and code <= 122)
	return c.to_lower() != c.to_upper() or c == "ı" or c == "İ"


static func words(s: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var n: int = s.length()
	var i: int = 0
	while i < n:
		if not is_letter(s[i]):
			i += 1
			continue
		var start: int = i
		while i < n and is_letter(s[i]):
			i += 1
		result.append({ "text": s.substr(start, i - start), "start": start, "end": i })
	return result


static func fold(s: String) -> String:
	var out: String = ""
	for c in lower(s):
		match c:
			"ç": out += "c"
			"ğ": out += "g"
			"ı": out += "i"
			"ö": out += "o"
			"ş": out += "s"
			"ü": out += "u"
			"â": out += "a"
			"î": out += "i"
			"û": out += "u"
			_: out += c
	return out


static func has_turkish_letter(s: String) -> bool:
	# Checks the original characters: plain ASCII "I" must not count (lowering turns it into "ı").
	for c in s:
		if c in "çğıöşüÇĞİÖŞÜ":
			return true
	return false
