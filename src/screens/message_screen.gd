class_name MessageScreen
extends CanvasLayer
## A few lines on paper, one under another, each centred (spec 6a: "Defterin burada:" / the
## path / "Birine ver."). Any key or click
## (after a short pause, so the key that led here does not skip it) emits `dismissed`.

signal dismissed

const TEXT_SIZE: int = 30
const WIDTH: float = 1000.0
const ROW_GAP: float = 14.0
const GRACE: float = 0.8

var rows: PackedStringArray = PackedStringArray()
var _time: float = 0.0
var _done: bool = false


func setup(lines: PackedStringArray) -> void:
	rows = lines


func _ready() -> void:
	layer = 10
	var view: Vector2 = get_viewport().get_visible_rect().size
	var said: Array[Speech] = []
	var height: float = 0.0
	for row in rows:
		var sp: Speech = Speech.said(row, minf(WIDTH, view.x - 160.0))
		said.append(sp)
		height += sp.size.y + ROW_GAP
	var y: float = (view.y - height + ROW_GAP) * 0.5
	for sp in said:
		sp.position = Vector2((view.x - sp.size.x) * 0.5, y)
		y += sp.size.y + ROW_GAP
		add_child(sp)


func _process(delta: float) -> void:
	_time += delta


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventMouseButton):
		return
	get_viewport().set_input_as_handled()
	if _done or _time < GRACE or not event.is_pressed() or event.is_echo():
		return
	_done = true
	dismissed.emit.call_deferred()
