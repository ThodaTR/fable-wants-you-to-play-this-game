class_name WordFilter
extends RefCounted
## Matches words against banned forms (exact-only or prefix with consonant softening).
## Rules per language (spec 9a): {"lower": "turkish"|"plain", "soften": bool, "fold": bool}.
## Without rules it is the Turkish filter: İ/ı-aware lower-casing, softening, ASCII folding.

const TURKISH_RULES: Dictionary = {"lower": "turkish", "soften": true, "fold": true}
## A language with no pack here (a newer build's notebook): plain lower-casing only.
const PLAIN_RULES: Dictionary = {"lower": "plain", "soften": false, "fold": false}

var _turkish_lower: bool = true
## Filters with other rules that also apply to the same line (see also()).
var _also: Array[WordFilter] = []
var _soften: bool = true
var _fold: bool = true
# Each matcher: { "prefix": bool, "variants": PackedStringArray, "folded": PackedStringArray }
# (variants lowered; folded = the same variants run through Turkish.fold)
var _matchers: Array[Dictionary] = []


static func parse_forms(text: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for raw_line in text.split("\n", false):
		var line: String = raw_line.strip_edges()
		if line.begins_with("#"):
			continue
		for part in line.split(" ", false):
			var tok: String = part.strip_edges()
			if tok != "":
				out.append(tok)
	return out


static func _variants(lowered: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray([lowered])
	if lowered.length() < 2:
		return out
	var head: String = lowered.substr(0, lowered.length() - 1)
	match lowered[lowered.length() - 1]:
		"k":
			if lowered.ends_with("nk"):
				out.append(head + "g")
			else:
				out.append(head + "ğ")
		"p":
			out.append(head + "b")
		"ç":
			out.append(head + "c")
		"t":
			out.append(head + "d")
	return out


static func _fold_all(vs: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for v in vs:
		out.append(Turkish.fold(v))
	return out


func _init(forms: PackedStringArray, rules: Dictionary = TURKISH_RULES) -> void:
	_turkish_lower = rules.get("lower", "turkish") == "turkish"
	_soften = rules.get("soften", false) == true
	_fold = rules.get("fold", false) == true
	for form in forms:
		var f: String = form.strip_edges()
		var exact: bool = false
		if f.begins_with("="):
			exact = true
			f = f.substr(1)
		elif f.length() <= 3:
			exact = true
		if f == "":
			continue
		var low: String = _lower(f)
		if exact:
			var ex: PackedStringArray = PackedStringArray([low])
			_matchers.append({ "prefix": false, "variants": ex, "folded": _fold_all(ex) })
		else:
			var vs: PackedStringArray = _variants(low) if _soften else PackedStringArray([low])
			_matchers.append({ "prefix": true, "variants": vs, "folded": _fold_all(vs) })


func _lower(s: String) -> String:
	return Turkish.lower(s) if _turkish_lower else s.to_lower()


## Adds a filter whose forms are matched under its own rules on the same line (a thing's
## forms in its language, the player's adjectives in theirs). Returns self.
func also(other: WordFilter) -> WordFilter:
	if other != null and other != self:
		_also.append(other)
	return self


func is_banned(word: String) -> bool:
	for f in _also:
		if f.is_banned(word):
			return true
	return _is_banned_own(word)


func is_banned_folded(word: String) -> bool:
	for f in _also:
		if f.is_banned_folded(word):
			return true
	return _is_banned_own_folded(word)


func _is_banned_own(word: String) -> bool:
	var w: String = _lower(word)
	for m in _matchers:
		var variants: PackedStringArray = m["variants"]
		for v in variants:
			if m["prefix"]:
				if w.begins_with(v):
					return true
			elif w == v:
				return true
	return false


func _is_banned_own_folded(word: String) -> bool:
	var w: String = Turkish.fold(word)
	for m in _matchers:
		var folded: PackedStringArray = m["folded"]
		for v in folded:
			if m["prefix"]:
				if w.begins_with(v):
					return true
			elif w == v:
				return true
	return false


static func _compose(base: String, mark: int) -> String:
	match mark:
		0x327:
			match base:
				"s": return "ş"
				"S": return "Ş"
				"c": return "ç"
				"C": return "Ç"
		0x306:
			match base:
				"g": return "ğ"
				"G": return "Ğ"
		0x308:
			match base:
				"o": return "ö"
				"O": return "Ö"
				"u": return "ü"
				"U": return "Ü"
		0x307:
			if base == "I":
				return "İ"
	return ""


## Drops invisible characters and composes decomposed letters. Returns the
## normalized text plus, per normalized char, its start/end in the original.
static func _normalize(line: String) -> Dictionary:
	var text: String = ""
	var starts: PackedInt32Array = PackedInt32Array()
	var ends: PackedInt32Array = PackedInt32Array()
	for i in line.length():
		var code: int = line.unicode_at(i)
		if Thing.is_invisible(code):
			continue
		if text != "" and (code == 0x327 or code == 0x306 or code == 0x308 or code == 0x307):
			var composed: String = _compose(text[text.length() - 1], code)
			if composed != "":
				text = text.substr(0, text.length() - 1) + composed
				ends[ends.size() - 1] = i + 1
				continue
		text += line[i]
		starts.append(i)
		ends.append(i + 1)
	return { "text": text, "starts": starts, "ends": ends }


func banned_spans(line: String) -> Array[Vector2i]:
	var norm: Dictionary = _normalize(line)
	var text: String = norm["text"]
	var starts: PackedInt32Array = norm["starts"]
	var ends: PackedInt32Array = norm["ends"]
	var ascii_mode: bool = _fold and not Turkish.has_turkish_letter(text)
	var spans: Array[Vector2i] = []
	for w in Turkish.words(text):
		var hit: bool = _is_banned_own_folded(w["text"]) if ascii_mode else _is_banned_own(w["text"])
		if hit:
			spans.append(Vector2i(starts[w["start"]], ends[w["end"] - 1]))
	if _also.is_empty():
		return spans
	# Every filter splits the same normalised text into the same words: merge by start.
	var by_start: Dictionary = {}
	for sp in spans:
		by_start[sp.x] = sp
	for f in _also:
		for sp in f.banned_spans(line):
			by_start[sp.x] = sp
	var keys: Array = by_start.keys()
	keys.sort()
	var out: Array[Vector2i] = []
	for k in keys:
		out.append(by_start[k])
	return out


func strip_banned(line: String) -> String:
	var spans: Array[Vector2i] = banned_spans(line)
	var out: String = ""
	var pos: int = 0
	for sp in spans:
		out += line.substr(pos, sp.x - pos)
		pos = sp.y
	out += line.substr(pos)
	while out.contains("  "):
		out = out.replace("  ", " ")
	return out.strip_edges()
