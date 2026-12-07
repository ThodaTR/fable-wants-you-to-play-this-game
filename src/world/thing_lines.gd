class_name ThingLines
extends Node2D
## The lines written for one thing, shown beside "ben": unlived lines hollow on top, lived
## lines filled below. Fades in when shown, fades out when hidden.

const FONT_SIZE: int = 28
const MAX_WIDTH: float = 520.0
const ROW_STEP: float = 1.3
const BLOCK_GAP: float = 22.0
const FADE_IN: float = 1.6
const FADE_OUT: float = 1.2
const PAD: float = 18.0
## Distance from "ben" to the near edge of the block.
const SIDE_GAP: float = 70.0

var thing_id: String = ""
var _target: float = 0.0
var _size: Vector2 = Vector2.ZERO


func _ready() -> void:
	modulate.a = 0.0


func is_showing() -> bool:
	return _target > 0.0 and modulate.a > 0.0


## Shows the lines next to `anchor`, on whichever side of it the view has room.
func show_lines(id: String, entries: Array[Entry], anchor: Vector2, view: Rect2) -> void:
	if id != thing_id or get_child_count() == 0:
		thing_id = id
		modulate.a = 0.0
		_rebuild(entries)
	var right: bool = anchor.x + SIDE_GAP + _size.x <= view.end.x - PAD
	var x: float = anchor.x + SIDE_GAP if right else anchor.x - SIDE_GAP - _size.x
	x = clampf(x, view.position.x + PAD, view.end.x - PAD - _size.x)
	var y: float = clampf(anchor.y - _size.y * 0.5, view.position.y + PAD, view.end.y - PAD - _size.y)
	position = Vector2(x, y)
	_target = 1.0


func hide_lines() -> void:
	_target = 0.0


func _process(delta: float) -> void:
	var rate: float = FADE_IN if _target > modulate.a else FADE_OUT
	modulate.a = move_toward(modulate.a, _target, rate * delta)
	visible = modulate.a > 0.0
	if visible:
		queue_redraw()
	Speech.clear_under(self, Rect2(Vector2(-PAD, -PAD), _size + Vector2(PAD, PAD) * 2.0), modulate.a)


func _exit_tree() -> void:
	WordNode.drop_zone(get_instance_id())


func _draw() -> void:
	if get_child_count() == 0:
		return
	var back: Color = Palette.paper
	back.a = 0.88
	draw_rect(Rect2(Vector2(-PAD, -PAD), _size + Vector2(PAD, PAD) * 2.0), back)


func _rebuild(entries: Array[Entry]) -> void:
	for child in get_children():
		child.queue_free()
	var y: float = 0.0
	var width: float = 0.0
	var first: bool = true
	for e in entries:
		if not first:
			y += BLOCK_GAP
		first = false
		for row in _wrap(e.line):
			var w: WordNode = WordNode.new()
			w.text = row
			w.font_size = FONT_SIZE
			w.fill = 1.0 if e.lived else 0.0
			# People walk over the block (spec 3a: people sit on clean paper).
			w.clearable = true
			w.zone_skip = get_instance_id()
			var rw: float = w.word_width()
			w.position = Vector2(rw * 0.5, y + FONT_SIZE * 0.5)
			add_child(w)
			width = maxf(width, rw)
			y += FONT_SIZE * ROW_STEP
	_size = Vector2(width, y)


## Greedy word wrap to MAX_WIDTH.
static func _wrap(line: String) -> PackedStringArray:
	var rows: PackedStringArray = PackedStringArray()
	var current: String = ""
	for word in line.split(" ", false):
		var trial: String = word if current == "" else current + " " + word
		if current != "" and WordNode.measure(trial, FONT_SIZE) > MAX_WIDTH:
			rows.append(current)
			current = word
		else:
			current = trial
	if current != "":
		rows.append(current)
	return rows
