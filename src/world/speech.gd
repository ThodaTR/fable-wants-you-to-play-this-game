class_name Speech
extends Node2D
## Words said on the page (spec 4a). A spoken sentence is Lora Italic, small, filled ink.
## A read line is roman: hollow if written without living it, filled if lived, with the
## author's name small beneath. `position` is the top-left of the block; `size` its extent.

signal revealed

const SAID_SIZE: int = 26
const LINE_SIZE: int = 28
const AUTHOR_SIZE: int = 20
const ROW_STEP: float = 1.3
const AUTHOR_GAP: float = 6.0
## Paper behind the words, so lines stay readable over hollow letters.
const PAD: float = 12.0
const BACK_ALPHA: float = 0.88
const FADE_RATE: float = 2.5
const LETTER_SECONDS: float = 0.045

var size: Vector2 = Vector2.ZERO
var _rows: Array[WordNode] = []
var _letters: int = 0
var _shown: float = -1.0
var _target_alpha: float = 1.0
var _free_when_hidden: bool = false
var _life: float = -1.0


## A spoken sentence, wrapped to `max_width`.
static func said(text: String, max_width: float) -> Speech:
	var s: Speech = Speech.new()
	s._build(text, SAID_SIZE, true, 1.0, max_width)
	return s


## A line read aloud from a notebook, with its author.
static func line(e: Entry, max_width: float) -> Speech:
	var s: Speech = Speech.new()
	s._build(e.line, LINE_SIZE, false, 1.0 if e.lived else 0.0, max_width)
	if e.author != "":
		s._add_author(e.author)
	return s


func _ready() -> void:
	modulate.a = 0.0


## The block's rectangle in the parent's space.
func rect() -> Rect2:
	return Rect2(position, size)


## Shows the letters one by one; `revealed` fires when all are there.
func reveal_letters() -> void:
	_shown = 0.0
	_apply_reveal()


func is_revealing() -> bool:
	return _shown >= 0.0


## Fades out after `seconds` and frees itself.
func say_for(seconds: float) -> void:
	_life = seconds


func fade_out() -> void:
	_target_alpha = 0.0
	_free_when_hidden = true


func _process(delta: float) -> void:
	if _shown >= 0.0:
		_shown += delta / LETTER_SECONDS
		_apply_reveal()
		if _shown >= _letters:
			_shown = -1.0
			_apply_reveal()
			revealed.emit()
	if _life >= 0.0:
		_life -= delta
		if _life < 0.0:
			fade_out()
	modulate.a = move_toward(modulate.a, _target_alpha, FADE_RATE * delta)
	queue_redraw() # the paper behind follows the clock
	clear_under(self, Rect2(Vector2(-PAD, -PAD), size + Vector2(PAD, PAD) * 2.0), modulate.a)
	if _free_when_hidden and modulate.a <= 0.0:
		queue_free()


func _exit_tree() -> void:
	WordNode.drop_zone(get_instance_id())


## The page makes room for what is read (spec 3a): world letters under `local_rect` (in
## `node`'s space, page or screen) fade by `amount`. Call every frame; drop the zone with
## WordNode.drop_zone(node.get_instance_id()) when the node goes.
static func clear_under(node: CanvasItem, local_rect: Rect2, amount: float) -> void:
	if not node.is_inside_tree():
		return
	var xf: Transform2D = node.get_global_transform()
	if node.get_canvas_layer_node() != null:
		xf = node.get_viewport().get_canvas_transform().affine_inverse() * xf
	WordNode.set_zone(node.get_instance_id(), xf * local_rect, amount if node.is_visible_in_tree() else 0.0)


func _draw() -> void:
	var back: Color = Palette.paper
	back.a = BACK_ALPHA
	draw_rect(Rect2(Vector2(-PAD, -PAD), size + Vector2(PAD, PAD) * 2.0), back)


func _apply_reveal() -> void:
	var left: int = int(_shown) if _shown >= 0.0 else -1
	for w in _rows:
		if left < 0:
			w.reveal = -1
		else:
			var n: int = w.glyph_count()
			w.reveal = mini(left, n)
			left = maxi(left - n, 0)


func _build(text: String, font_size: int, italic: bool, fill: float, max_width: float) -> void:
	var y: float = 0.0
	var width: float = 0.0
	for row in wrap_rows(text, font_size, italic, max_width):
		var w: WordNode = _word(row, font_size, italic, fill)
		var rw: float = w.word_width()
		w.position = Vector2(rw * 0.5, y + font_size * 0.5)
		width = maxf(width, rw)
		y += font_size * ROW_STEP
		_letters += w.glyph_count()
		_rows.append(w)
	size = Vector2(width, y - font_size * (ROW_STEP - 1.0))


func _add_author(author: String) -> void:
	var w: WordNode = _word(author, AUTHOR_SIZE, false, 1.0)
	var rw: float = w.word_width()
	var y: float = size.y + AUTHOR_GAP
	w.position = Vector2(rw * 0.5, y + AUTHOR_SIZE * 0.5)
	_letters += w.glyph_count()
	_rows.append(w)
	size = Vector2(maxf(size.x, rw), y + AUTHOR_SIZE)


func _word(text: String, font_size: int, italic: bool, fill: float) -> WordNode:
	var w: WordNode = WordNode.new()
	w.text = text
	w.font_size = font_size
	w.italic = italic
	w.fill = fill
	add_child(w)
	return w


## Greedy word wrap.
static func wrap_rows(text: String, font_size: int, italic: bool, max_width: float) -> PackedStringArray:
	var probe: WordNode = WordNode.new()
	probe.font_size = font_size
	probe.italic = italic
	var rows: PackedStringArray = PackedStringArray()
	var current: String = ""
	for word in text.split(" ", false):
		var trial: String = word if current == "" else current + " " + word
		probe.text = trial
		if current != "" and probe.word_width() > max_width:
			rows.append(current)
			current = word
		else:
			current = trial
	if current != "":
		rows.append(current)
	probe.free()
	return rows
