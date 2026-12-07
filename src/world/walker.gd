class_name Walker
extends Node2D
## The player: the word "ben". Walks with arrows/WASD or by clicking, leaves fading ink dots.
## The page sets `speed_scale` (half speed inside a filled word).

## Emitted on the first frame "ben" moves after standing still.
signal stepped

const SPEED: float = 220.0
const DOT_SPACING: float = 28.0
const DOT_LIFE: float = 4.0
const DOT_RADIUS: float = 2.6
const MAX_DOTS: int = 64
const ARRIVE_DISTANCE: float = 3.0
const HOP_HEIGHT: float = 16.0
const HOP_SECONDS: float = 0.4

## Walking area; the walker's centre is clamped inside it.
var page_rect: Rect2 = Rect2(0.0, 0.0, 2560.0, 1600.0)
var lived_count: int = 0:
	set(value):
		lived_count = maxi(value, 0)
		_update_ink()
## Multiplies SPEED; the page lowers it while "ben" is inside a filled word.
var speed_scale: float = 1.0
## Seconds since "ben" last moved.
var still_seconds: float = 0.01
## Distance moved in the last physics frame (for tests and the debug harness).
var last_step: float = 0.0
var total: int = 0:
	set(value):
		total = maxi(value, 0)
		_update_ink()

var ink_level: float:
	get:
		if total <= 0:
			return 0.0
		return clampf(float(lived_count) / float(total), 0.0, 1.0)

var _word: WordNode = null
var _target: Vector2 = Vector2.ZERO
var _has_target: bool = false
var _since_dot: float = 0.0
## Ring buffer of dots: world position and age in seconds.
var _dot_pos: PackedVector2Array = PackedVector2Array()
var _dot_age: PackedFloat32Array = PackedFloat32Array()
var _dot_next: int = 0


func _ready() -> void:
	_word = WordNode.new()
	_word.text = LangPack.text("player")
	_word.font_size = 52
	_word.fill = 1.0
	add_child(_word)
	z_index = Stranger.Z_BEN
	_dot_pos.resize(MAX_DOTS)
	_dot_age.resize(MAX_DOTS)
	_dot_age.fill(DOT_LIFE)
	_update_ink()


func _unhandled_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_target = get_viewport().get_canvas_transform().affine_inverse() * click.position
		_has_target = true


func _physics_process(delta: float) -> void:
	var dir: Vector2 = Vector2(
		float(Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D))
		- float(Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S))
		- float(Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W)))
	var step: Vector2 = Vector2.ZERO
	var speed: float = SPEED * speed_scale
	if dir != Vector2.ZERO:
		_has_target = false
		step = dir.normalized() * speed * delta
	elif _has_target:
		var to_target: Vector2 = _target - global_position
		if to_target.length() <= ARRIVE_DISTANCE:
			_has_target = false
		else:
			step = to_target.limit_length(speed * delta)
	last_step = 0.0
	if step != Vector2.ZERO:
		var before: Vector2 = global_position
		global_position = Vector2(
			clampf(global_position.x + step.x, page_rect.position.x, page_rect.end.x),
			clampf(global_position.y + step.y, page_rect.position.y, page_rect.end.y))
		last_step = global_position.distance_to(before)
	if last_step > 0.0:
		if still_seconds > 0.0:
			stepped.emit()
		still_seconds = 0.0
		_since_dot += last_step
		if _since_dot >= DOT_SPACING:
			_since_dot = 0.0
			_drop_dot()
			SoundPlayer.cue("step") # one footprint, one step (spec 3c); strangers make none
	else:
		still_seconds += delta
	_age_dots(delta)
	queue_redraw()


## The paper under "ben" is kept clean (spec 3a), lying down too.
func _process(_delta: float) -> void:
	var r: Rect2 = _word.get_global_transform() * _word.local_bounds().grow(-_word.font_size * 0.1)
	WordNode.set_zone(get_instance_id(), r.grow(Stranger.CLEAR_PAD), 1.0)


func _exit_tree() -> void:
	WordNode.drop_zone(get_instance_id())


func is_walking() -> bool:
	return last_step > 0.0


## A small hop of the word (a right guess).
func hop() -> void:
	var t: Tween = create_tween()
	t.tween_property(_word, "position:y", -HOP_HEIGHT, HOP_SECONDS * 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(_word, "position:y", 0.0, HOP_SECONDS * 0.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


## One more thing lived: "ben" fills a little, over `seconds`.
func grow_ink(new_lived_count: int, seconds: float) -> void:
	var from: float = ink_level
	lived_count = new_lived_count
	var to: float = ink_level
	_word.ink_level = from
	create_tween().tween_property(_word, "ink_level", to, seconds)


## Stops a click-walk (meeting someone).
func stop() -> void:
	_has_target = false


## Sleep (spec 6): "ben" lies down on its side and walks no more.
func lie_down(seconds: float) -> void:
	_has_target = false
	set_process_unhandled_input(false)
	set_physics_process(false)
	var t: Tween = create_tween().set_parallel(true)
	t.tween_property(_word, "rotation", PI * 0.5, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(_word, "position:y", _word.font_size * 0.3, seconds)


func is_lying() -> bool:
	return not is_physics_processing()


## Debug harness: walk (really walk) to a page point, as a click would.
func debug_walk_to(p: Vector2) -> void:
	_target = p
	_has_target = true


## The letters of "ben", page space (about the ink, not the layout margin).
func word_rect() -> Rect2:
	var r: Rect2 = _word.local_bounds().grow(-_word.font_size * 0.25)
	r.position += global_position + _word.position
	return r


func has_target() -> bool:
	return _has_target


func _drop_dot() -> void:
	_dot_pos[_dot_next] = global_position
	_dot_age[_dot_next] = 0.0
	_dot_next = (_dot_next + 1) % MAX_DOTS


func _age_dots(delta: float) -> void:
	for i in MAX_DOTS:
		if _dot_age[i] < DOT_LIFE:
			_dot_age[i] += delta


func _draw() -> void:
	for i in MAX_DOTS:
		var age: float = _dot_age[i]
		if age >= DOT_LIFE:
			continue
		var c: Color = Palette.ink
		c.a = 1.0 - age / DOT_LIFE
		draw_circle(_dot_pos[i] - global_position, DOT_RADIUS, c)


func _update_ink() -> void:
	if _word != null:
		_word.ink_level = ink_level
