class_name WritingScreen
extends CanvasLayer
## Writing (spec 4, 4a, 8, 9): paper; on top the line that was listened to, with its author;
## under it one thin ruled line. An invisible LineEdit takes the keys (so dead keys and AltGr
## work) and the text is drawn by hand on the ruled line with a thin blinking caret. The rules
## are WritingLine's: a banned finished word turns hollow and falls off the line. Enter on a
## non-empty line ends it. No score, no comment, no correction.

signal written(text: String)

const TEXT_SIZE: int = 30
const RULE_WIDTH: float = 900.0
const SIDE_MARGIN: float = 80.0
const LINE_TOP: float = 120.0
const RULE_BELOW_LINE: float = 150.0
const CARET_BLINK: float = 0.53
const CARET_WIDTH: float = 1.5
const RULE_ALPHA: float = 0.55
## "Nerende oldu?" (spec 4a): small, italic, just above the empty rule; fades at the first key.
const WHERE_SIZE: int = 20
const WHERE_ABOVE: float = 62.0
const WHERE_FADE: float = 0.5
## Time for the last falling word before the page comes back.
const LEAVE_DELAY: float = 1.0

var entry: Entry = null
var line: WritingLine = null
## Question mode (spec 6a): a spoken question on top instead of a listened line; nothing is
## banned; Enter on an empty line is an answer too (written("")).
var prompt: String = ""
var allow_empty: bool = false
var max_chars: int = WritingLine.MAX_CHARS
var _edit: LineEdit = null
var _paper: Node2D = null
var _text: WordNode = null
var _where: WordNode = null
var _left: float = 0.0
var _rule_y: float = 0.0
var _width: float = RULE_WIDTH
var _caret_x: float = 0.0
var _caret_col: int = 0
var _blink: float = 0.0
var _done: bool = false


func setup(listened: Entry) -> void:
	entry = listened
	line = WritingLine.for_thing(listened.thing)


## A question to answer on the ruled line ("Peki sen? …", "Tek kelimeyle adı ne?",
## "Bu defter kimin?"). `limit` caps the characters.
func setup_question(question: String, limit: int) -> void:
	prompt = question
	allow_empty = true
	max_chars = mini(limit, WritingLine.MAX_CHARS)
	line = WritingLine.new(WordFilter.new(PackedStringArray()))


func _ready() -> void:
	layer = 10
	var view: Vector2 = get_viewport().get_visible_rect().size
	_width = minf(RULE_WIDTH, view.x - SIDE_MARGIN * 2.0)
	_left = (view.x - _width) * 0.5
	line.fits = func(s: String) -> bool:
		return s.length() <= max_chars and WordNode.measure(s, TEXT_SIZE) <= _width
	var heard: Speech = null
	if prompt != "":
		heard = Speech.said(prompt, _width)
	elif entry.line == "": # the added thing nobody has written for yet: what was heard instead
		heard = Speech.said(LangPack.text("no_line"), _width)
	else:
		heard = Speech.line(entry, _width)
	heard.position = Vector2((view.x - heard.size.x) * 0.5, LINE_TOP)
	add_child(heard)
	_rule_y = LINE_TOP + heard.size.y + RULE_BELOW_LINE
	_paper = Node2D.new()
	_paper.draw.connect(_draw_paper)
	add_child(_paper)
	if prompt == "": # a line about a thing; never for the questions of the end of the day
		_where = WordNode.new()
		_where.text = LangPack.text("where")
		_where.font_size = WHERE_SIZE
		_where.italic = true
		_where.fill = 1.0
		_where.position = Vector2(_left + _where.word_width() * 0.5, _rule_y - WHERE_ABOVE)
		add_child(_where)
	_text = WordNode.new()
	_text.font_size = TEXT_SIZE
	_text.fill = 1.0
	add_child(_text)
	_edit = LineEdit.new()
	_edit.max_length = max_chars
	_edit.modulate.a = 0.0
	_edit.context_menu_enabled = false
	_edit.position = Vector2(_left, _rule_y - TEXT_SIZE)
	_edit.size = Vector2(_width, TEXT_SIZE)
	_edit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if "keep_editing_on_text_submit" in _edit:
		_edit.set("keep_editing_on_text_submit", true)
	_edit.text_changed.connect(_on_text_changed)
	_edit.text_submitted.connect(_on_submitted)
	_edit.focus_exited.connect(_keep_focus)
	add_child(_edit)
	_keep_focus()
	_refresh()


func _keep_focus() -> void:
	if not _done and is_instance_valid(_edit):
		_edit.grab_focus.call_deferred()


func _process(delta: float) -> void:
	_blink += delta
	if _edit.caret_column != _caret_col:
		_refresh() # the caret moved without typing (arrows, Home, End)
	_paper.queue_redraw()


func _on_text_changed(new_text: String) -> void:
	_fade_where()
	var caret: int = _edit.caret_column
	var before: String = line.text
	var drops: Array[Dictionary] = line.input(new_text)
	_scratch(before, new_text, caret, line.text != before or not drops.is_empty())
	_drop(drops, new_text)
	if line.text != new_text:
		_edit.text = line.text
		_edit.caret_column = clampi(caret - (new_text.length() - line.text.length()), 0, line.text.length())
	_refresh()


func _on_submitted(_submitted: String) -> void:
	if _done:
		return
	if line.accepted_text() == "":
		if allow_empty:
			_done = true
			_edit.editable = false
			written.emit.call_deferred("")
		return
	var before: String = line.text
	var ok: bool = line.finish()
	_drop(line.last_drops, before)
	_edit.text = line.text
	_edit.caret_column = line.text.length()
	_refresh()
	if not ok:
		return
	_done = true
	_edit.editable = false
	var text: String = line.accepted_text()
	var t: Tween = create_tween()
	t.tween_interval(LEAVE_DELAY if not line.last_drops.is_empty() else 0.3)
	t.tween_callback(func() -> void: written.emit(text))


## The pen (spec 3c): a scratch for each accepted letter, nothing for a space, a duller rub
## when something is erased. A word that will not hold sounds the same while it is written.
func _scratch(before: String, typed: String, caret: int, accepted: bool) -> void:
	if typed.length() < before.length():
		SoundPlayer.cue("erase")
	elif typed.length() > before.length() and accepted:
		var ch: String = typed.substr(clampi(caret - 1, 0, typed.length() - 1), 1)
		if ch.strip_edges() != "" and not WritingLine.is_zero_width(ch.unicode_at(0)):
			SoundPlayer.cue("pen")


func _fade_where() -> void:
	if _where == null:
		return
	var w: WordNode = _where
	_where = null
	var t: Tween = w.create_tween()
	t.tween_property(w, "modulate:a", 0.0, WHERE_FADE)
	t.tween_callback(w.queue_free)


## Banned words fall from where they stood on the line.
func _drop(drops: Array[Dictionary], typed: String) -> void:
	for d in drops:
		var word: String = d["word"]
		var x: float = _left + WordNode.measure(typed.substr(0, d["at"]), TEXT_SIZE)
		var w: float = WordNode.measure(word, TEXT_SIZE)
		var f: FallingWord = FallingWord.make(word, TEXT_SIZE, Vector2(x + w * 0.5, _rule_y - TEXT_SIZE * 0.45), randf() < 0.5)
		add_child(f)


func _refresh() -> void:
	_text.text = line.text
	var w: float = _text.word_width() if line.text != "" else 0.0
	_text.position = Vector2(_left + w * 0.5, _rule_y - TEXT_SIZE * 0.45)
	var col: int = clampi(_edit.caret_column, 0, line.text.length())
	_caret_col = _edit.caret_column
	_caret_x = _left + (WordNode.measure(line.text.substr(0, col), TEXT_SIZE) if col > 0 else 0.0)
	_blink = 0.0


func _draw_paper() -> void:
	var ink: Color = Palette.ink
	var rule: Color = ink
	rule.a = RULE_ALPHA
	_paper.draw_line(Vector2(_left, _rule_y), Vector2(_left + _width, _rule_y), rule, 1.0)
	if not _done and fmod(_blink, CARET_BLINK * 2.0) < CARET_BLINK:
		var top: float = _rule_y - TEXT_SIZE * 1.05
		_paper.draw_line(Vector2(_caret_x, top), Vector2(_caret_x, _rule_y - 4.0), ink, CARET_WIDTH)


## Debug harness.
func debug_state() -> Dictionary:
	return {"typed": line.text, "dropped": Array(line.dropped), "focus": _edit.has_focus(),
			"where": _where != null}
