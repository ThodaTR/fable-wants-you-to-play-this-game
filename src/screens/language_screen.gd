class_name LanguageScreen
extends CanvasLayer
## The first launch (spec 9a): empty paper and each language's own name as a hollow word
## ("Türkçe", "English"). Clicking one fills it; then `chosen` fires with its pack code.
## No other text: the names say what they are.

signal chosen(code: String)

const WORD_SIZE: int = 48
const GAP: float = 140.0
## How close to a letter a click must land.
const REACH: float = 18.0
const FILL_SECONDS: float = 0.9
const AFTER_FILL: float = 0.5

var codes: PackedStringArray = PackedStringArray()
var words: Array[WordNode] = []
var _done: bool = false


func _ready() -> void:
	layer = 10
	codes = LangPack.available()
	var view: Vector2 = get_viewport().get_visible_rect().size
	var widths: Array[float] = []
	var total: float = 0.0
	for code in codes:
		var w: WordNode = WordNode.new()
		w.text = LangPack.load_code(code).name
		w.font_size = WORD_SIZE
		w.fill = 0.0
		widths.append(w.word_width())
		total += w.word_width()
		words.append(w)
	total += GAP * maxf(words.size() - 1, 0)
	var x: float = (view.x - total) * 0.5
	for i in words.size():
		words[i].position = Vector2(x + widths[i] * 0.5, view.y * 0.5)
		x += widths[i] + GAP
		add_child(words[i])


func _input(event: InputEvent) -> void:
	if _done or not (event is InputEventMouseButton) or not event.is_pressed():
		return
	var at: Vector2 = (event as InputEventMouseButton).position
	for i in words.size():
		var w: WordNode = words[i]
		if w.local_bounds().grow(REACH).has_point(w.to_local(at)):
			get_viewport().set_input_as_handled()
			_pick(i)
			return


func _pick(i: int) -> void:
	_done = true
	SoundPlayer.cue("fill") # the chosen name fills (spec 3c)
	var t: Tween = create_tween()
	t.tween_property(words[i], "fill", 1.0, FILL_SECONDS)
	t.tween_interval(AFTER_FILL)
	t.tween_callback(func() -> void: chosen.emit(codes[i]))


## Debug harness: screen point of each language's word.
func debug_points() -> Dictionary:
	var out: Dictionary = {}
	for i in words.size():
		out[codes[i]] = [words[i].position.x, words[i].position.y]
	return out
