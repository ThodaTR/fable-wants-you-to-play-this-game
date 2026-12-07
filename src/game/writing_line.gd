class_name WritingLine
extends RefCounted
## The one line the player writes (spec 4, 4a, 8). No nodes: feed it the raw typed text, it
## checks every finished word against the banned forms and drops the banned ones.
## A word is finished when any non-letter follows it (space, punctuation) or on finish().
## Usage:
##   var wl := WritingLine.for_thing(thing)          # name + its banned forms + ready adjectives
##   var drops := wl.input(line_edit.text)           # -> [{"word": String, "at": int}]
##   line_edit.text = wl.text                        # banned words removed, limits applied
##   if wl.finish(): save(wl.accepted_text())        # Enter; false while the line is empty

const MAX_CHARS: int = 120
const ADJECTIVES_FILE: String = "res://data/hazir-sifatlar.txt"

var filter: WordFilter = null
## What stays on the line: accepted words and the word being typed.
var text: String = ""
## Every word that fell off the line, in order.
var dropped: PackedStringArray = PackedStringArray()
## Words that fell in the last input()/finish() call: [{"word": String, "at": int}].
var last_drops: Array[Dictionary] = []
## Optional width check: (String) -> bool. Text that does not fit is refused.
var fits: Callable = Callable()

func _init(word_filter: WordFilter) -> void:
	filter = word_filter


## Filter for one thing: its name, its banned forms and the ready-made adjectives of the
## player's pack. A thing from a notebook in another language is filtered as the player's pack
## knows it; a thing the pack does not know keeps its own forms, matched under the rules of the
## language it was written in, while the adjectives keep the player's rules (spec 9a).
static func for_thing(thing: Thing) -> WritingLine:
	var pack: LangPack = LangPack.current()
	var local: Thing = LangPack.local(thing)
	if local != thing or thing.lang == "" or thing.lang == pack.code:
		return WritingLine.new(pack.filter(forms_for(local, adjectives())))
	var own: WordFilter = WordFilter.new(forms_for(thing, PackedStringArray()), LangPack.rules_for(thing.lang))
	return WritingLine.new(own.also(pack.filter(adjectives())))


static func forms_for(thing: Thing, adjective_forms: PackedStringArray) -> PackedStringArray:
	var forms: PackedStringArray = adjective_forms.duplicate()
	forms.append_array(thing.banned)
	for part in thing.name.split(" ", false):
		# Short names (su) must match whole words only; longer ones match as a stem.
		forms.append(("=" + part) if part.length() <= 3 else part)
	return forms


## The ready-made adjectives of the player's pack (Turkish: ADJECTIVES_FILE).
static func adjectives() -> PackedStringArray:
	return LangPack.current().adjectives()


## Takes the whole typed text. Applies the length/width limit (a refused edit keeps the old
## text), then removes banned finished words. Returns the words that fell, with their start
## index in the typed text (for the falling animation).
func input(raw: String) -> Array[Dictionary]:
	raw = _clean(raw)
	if raw.length() > MAX_CHARS or (fits.is_valid() and not fits.call(raw)):
		return []
	return _apply(raw, false)


## Enter: checks the last word too. True when something is left to keep.
func finish() -> bool:
	_apply(text, true)
	return accepted_text() != ""


## The line as it goes into the notebook (zero-width characters are not content).
func accepted_text() -> String:
	var t: String = ""
	for i in text.length():
		if not is_zero_width(text.unicode_at(i)):
			t += text[i]
	t = t.strip_edges()
	while t.contains("  "):
		t = t.replace("  ", " ")
	return t


func _apply(raw: String, final: bool) -> Array[Dictionary]:
	var drops: Array[Dictionary] = []
	var spans: Array[Vector2i] = filter.banned_spans(raw)
	var out: String = raw
	# Remove from the end so earlier indices stay valid.
	for i in range(spans.size() - 1, -1, -1):
		var sp: Vector2i = spans[i]
		if not final and _only_zero_width(raw.substr(sp.y)):
			continue # the word is still being typed (a zero-width character ends nothing)
		drops.push_front({"word": raw.substr(sp.x, sp.y - sp.x), "at": sp.x})
		var cut_end: int = sp.y
		# Take one following space with the word so no double space is left behind.
		if cut_end < out.length() and out[cut_end] == " ":
			cut_end += 1
		elif sp.x > 0 and out[sp.x - 1] == " " and cut_end >= out.length():
			sp.x -= 1
		out = out.substr(0, sp.x) + out.substr(cut_end)
	for d in drops:
		dropped.append(d["word"])
	text = out.lstrip(" ")
	last_drops = drops
	return drops


## Control characters never reach the line; tabs and line breaks become spaces so pasted
## words are not glued together.
static func _clean(s: String) -> String:
	var out: String = ""
	for i in s.length():
		var code: int = s.unicode_at(i)
		if code == 9 or code == 10 or code == 13 or code == 0x0B or code == 0x0C \
				or code == 0x2028 or code == 0x2029:
			out += " "
			continue
		if code < 32 or (code >= 0x7F and code <= 0x9F):
			continue
		out += s[i]
	return out


## Characters that take no room and carry no letter (spec 8: not content); Thing's list.
static func is_zero_width(code: int) -> bool:
	return Thing.is_invisible(code)


static func _only_zero_width(s: String) -> bool:
	for i in s.length():
		if not is_zero_width(s.unicode_at(i)):
			return false
	return true
