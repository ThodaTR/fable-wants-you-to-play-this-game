class_name FirstHint
extends Node2D
## The only usage text in the game (spec 4a): one line under "ben" on the very first launch.
## Fades on the first step; `faded` fires once so the caller can remember it.

signal faded

## Pack key of the one usage line ("Tıkla ya da ok tuşlarına bas; birine yürü.").
const TEXT: String = "hint"
const FONT_SIZE: int = 26
const BELOW: float = 62.0
const FADE_SECONDS: float = 1.4
## Wider than this, the line breaks between words so it stays inside the ring around "ben"
## (the Turkish line fits on one line).
const MAX_WIDTH: float = 520.0
const LINE_GAP: float = 1.25

var _fading: bool = false


func _ready() -> void:
	var lines: PackedStringArray = lines_for(LangPack.text(TEXT), FONT_SIZE, MAX_WIDTH)
	for i in lines.size():
		var w: WordNode = WordNode.new()
		w.text = lines[i]
		w.font_size = FONT_SIZE
		w.fill = 1.0
		w.position = Vector2(0.0, i * FONT_SIZE * LINE_GAP)
		add_child(w)


## `text` broken between words into as few lines as fit in `width`, of even length
## (a single long word stays whole).
static func lines_for(text: String, size: int, width: float) -> PackedStringArray:
	var total: float = WordNode.measure(text, size)
	if total <= width:
		return PackedStringArray([text])
	var count: int = ceili(total / width)
	if count == 2: # two lines: break after a clause mark when both halves fit
		var words: PackedStringArray = text.split(" ", false)
		var best: PackedStringArray = PackedStringArray()
		var best_w: float = INF
		for i in words.size() - 1:
			if not ";,:.".contains(words[i].right(1)):
				continue
			var a: String = " ".join(words.slice(0, i + 1))
			var b: String = " ".join(words.slice(i + 1))
			var w: float = maxf(WordNode.measure(a, size), WordNode.measure(b, size))
			if w <= width and w < best_w:
				best_w = w
				best = PackedStringArray([a, b])
		if not best.is_empty():
			return best
	var target: float = total / count
	var out: PackedStringArray = _fill(text, size, target)
	while out.size() > count and target < width:
		target += 8.0
		out = _fill(text, size, target)
	return out


static func _fill(text: String, size: int, width: float) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var line: String = ""
	for word in text.split(" ", false):
		var tried: String = word if line == "" else line + " " + word
		if line != "" and WordNode.measure(tried, size) > width:
			out.append(line)
			line = word
		else:
			line = tried
	if line != "":
		out.append(line)
	return out


func place_under(ben: Vector2) -> void:
	position = ben + Vector2(0.0, BELOW)


## Starts the fade (once). Safe to call every frame.
func fade() -> void:
	if _fading:
		return
	_fading = true
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, FADE_SECONDS)
	tween.tween_callback(_done)


func _done() -> void:
	faded.emit()
	queue_free()
