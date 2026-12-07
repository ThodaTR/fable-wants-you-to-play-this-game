class_name NotebookView
extends CanvasLayer
## Sleep (spec 6a): the page turns into the notebook. The day's lines one under another (the
## added thing has no line yet: an empty rule under its name), at the bottom "uyumak" and an
## empty ruled line with a blinking caret, as on the printed page. Keys do nothing: the last
## line stays empty. The caller turns the paper to night and closes the game.

const TEXT_SIZE: int = 30
const NAME_SIZE: int = 20
const WIDTH: float = 900.0
const TOP: float = 90.0
const ROW_STEP: float = 1.35
const ENTRY_GAP: float = 26.0
## The sleep line, as printed on the front page (spec 7 "Son: uyumak").
## Pack key of the last, empty line ("uyumak").
const SLEEP_NAME: String = "sleep"
const CARET_BLINK: float = 0.53
const RULE_ALPHA: float = 0.55

var _entries: Array[Entry] = []
var _paper: Node2D = null
var _left: float = 0.0
var _rule_y: float = 0.0
## Empty rules under lineless entries (no caret).
var _rules: PackedFloat32Array = PackedFloat32Array()
var _width: float = WIDTH
var _blink: float = 0.0


func setup(day: Notebook) -> void:
	_entries = day.entries


func _ready() -> void:
	layer = 10
	var view: Vector2 = get_viewport().get_visible_rect().size
	_width = minf(WIDTH, view.x - 160.0)
	_left = (view.x - _width) * 0.5
	var y: float = TOP
	for e in _entries:
		y = _name(e.thing.name, y)
		if e.line != "":
			for row in Speech.wrap_rows(e.line, TEXT_SIZE, false, _width):
				var w: WordNode = _word(row, TEXT_SIZE, false, 1.0 if e.lived else 0.0)
				w.position = Vector2(_left + w.word_width() * 0.5, y + TEXT_SIZE * 0.5)
				y += TEXT_SIZE * ROW_STEP
		else:
			_rules.append(y + TEXT_SIZE * 1.1)
			y += TEXT_SIZE * ROW_STEP
		y += ENTRY_GAP
	y = _name(LangPack.text(SLEEP_NAME), y)
	_rule_y = y + TEXT_SIZE * 1.1
	_paper = Node2D.new()
	_paper.draw.connect(_draw_paper)
	add_child(_paper)


func _name(text: String, y: float) -> float:
	var name_word: WordNode = _word(text, NAME_SIZE, true, 1.0)
	name_word.position = Vector2(_left + name_word.word_width() * 0.5, y + NAME_SIZE * 0.5)
	return y + NAME_SIZE * ROW_STEP


func _word(text: String, size: int, italic: bool, fill: float) -> WordNode:
	var w: WordNode = WordNode.new()
	w.text = text
	w.font_size = size
	w.italic = italic
	w.fill = fill
	add_child(w)
	return w


func _process(delta: float) -> void:
	_blink += delta
	_paper.queue_redraw()


## Nothing can be written any more.
func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()


func _draw_paper() -> void:
	var rule: Color = Palette.ink
	rule.a = RULE_ALPHA
	for ry in _rules:
		_paper.draw_line(Vector2(_left, ry), Vector2(_left + _width, ry), rule, 1.0)
	_paper.draw_line(Vector2(_left, _rule_y), Vector2(_left + _width, _rule_y), rule, 1.0)
	if fmod(_blink, CARET_BLINK * 2.0) < CARET_BLINK:
		_paper.draw_line(Vector2(_left, _rule_y - TEXT_SIZE * 1.05), Vector2(_left, _rule_y - 4.0), Palette.ink, 1.5)
