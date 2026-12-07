class_name WordNode
extends Node2D
## One word drawn glyph by glyph (shaped advances, kerning kept), hollow or filled with ink.
## The node origin is the visual centre of the word (curve points are relative to it).
## Letters can part around a point (something passing through) and settle back.

const FONT_ROMAN: String = "res://assets/fonts/Lora-Roman.ttf"
const FONT_ITALIC: String = "res://assets/fonts/Lora-Italic.ttf"
const WEIGHT: float = 500.0
## Baseline sits this share of the font size below the node origin (centres the x-height).
const BASELINE_SHIFT: float = 0.25
## Letter height used for ink_level: from just under the baseline to ascender height.
const INK_BOTTOM: float = 0.04
const INK_HEIGHT: float = 0.79
const NO_CUT: float = -100000.0
## Stacked (vertical) words: line step as a share of the font size; a space is a shorter step.
const STACK_STEP: float = 0.88
const STACK_SPACE: float = 0.5
## Parting: letters within PART_RADIUS of the point move up to PART_PX away from it.
const PART_RADIUS: float = 95.0
const PART_PX: float = 11.0
## Ring half-width in screen px by font size (small words get a thinner ring). Max 0.9.
const RING_SMALL: float = 0.62
const RING_LARGE: float = 0.82

static var _material: ShaderMaterial = null
static var _fonts: Dictionary = {}

## Clear zones (spec 3a "söylenen söze sayfa yer açar"): rectangles in page (canvas) space
## where something is being read. Letters of `clearable` words inside one almost vanish.
## key -> {"rect": Rect2, "amount": 0..1}
static var _zones: Dictionary = {}
static var _zone_version: int = 0
## Recent zone changes [version, page rect touched]: a word redraws only if one touches it.
static var _changes: Array = []
const MAX_CHANGES: int = 512
## How much of a letter is left inside a fully cleared zone.
const CLEARED_ALPHA: float = 0.06

## World letters (calligrams, landscape, strangers) give way to what is read.
var clearable: bool = false:
	set(value):
		clearable = value
		set_process(value)
## A clearable word that is itself read (a block of lines) ignores its own block's zone.
var zone_skip: int = 0
var _seen_zones: int = -1
## Ring half-width in pixels when > 0 (the printed page wants a stronger outline than the screen).
var ring_px: float = 0.0

@export var text: String = "":
	set(value):
		text = value
		_shape_dirty = true
		_invalidate()
@export var font_size: int = 48:
	set(value):
		font_size = maxi(value, 4)
		_shape_dirty = true
		_push_ink()
		_push_ring()
		_invalidate()
@export var italic: bool = false:
	set(value):
		italic = value
		_shape_dirty = true
		_invalidate()
## 0 = outline only, 1 = solid ink; in between blends smoothly.
@export_range(0.0, 1.0) var fill: float = 0.0:
	set(value):
		fill = clampf(value, 0.0, 1.0)
		_push_fill()
## Null = straight, centred baseline.
@export var curve: Curve2D = null:
	set(value):
		if curve != null and curve.changed.is_connected(_invalidate):
			curve.changed.disconnect(_invalidate)
		curve = value
		if curve != null:
			curve.changed.connect(_invalidate)
		_invalidate()
## Repeat the word with a space along the whole curve (whole words only).
@export var repeat_text: bool = false:
	set(value):
		repeat_text = value
		_invalidate()
@export var letter_spacing: float = 0.0:
	set(value):
		letter_spacing = value
		_shape_dirty = true
		_invalidate()
## Letters stacked top to bottom, each upright (ignores curve).
@export var stacked: bool = false:
	set(value):
		stacked = value
		_invalidate()
## 1 = the whole word may fill. Below 1 only that bottom share of the letter height can fill
## (straight words only); the rest stays hollow. Fill is `fill` within that band.
@export_range(0.0, 1.0) var ink_level: float = 1.0:
	set(value):
		ink_level = clampf(value, 0.0, 1.0)
		_push_ink()

## How many letters are drawn, in reading order (-1 = all). For letter-by-letter reading.
var reveal: int = -1:
	set(value):
		if value != reveal:
			reveal = value
			queue_redraw()

## Point (node-local) the letters part around, and how far they have parted (0..1).
var part_point: Vector2 = Vector2.ZERO:
	set(value):
		part_point = value
		if part_amount > 0.0:
			queue_redraw()
var part_amount: float = 0.0:
	set(value):
		var v: float = clampf(value, 0.0, 1.0)
		if v != part_amount:
			part_amount = v
			queue_redraw()

var _glyphs: Array[Dictionary] = []
var _word_width: float = 0.0
var _space_width: float = 0.0
var _shape_dirty: bool = true
## Placed glyphs: {"g": glyph, "at": Vector2 (glyph centre on the baseline path), "angle": float}.
var _placed: Array[Dictionary] = []
var _layout_dirty: bool = true
var _bounds: Rect2 = Rect2()
var _tween: Tween = null


func _init() -> void:
	material = _shared_material()


func _ready() -> void:
	_push_fill()
	_push_ink()
	_push_ring()
	set_process(clearable)


func _process(_delta: float) -> void:
	if _seen_zones == _zone_version:
		return
	var since: int = _seen_zones
	_seen_zones = _zone_version
	if _changes.is_empty() or int(_changes[0][0]) > since + 1:
		queue_redraw() # too far behind to know what changed
		return
	var mine: Rect2 = global_transform * local_bounds().grow(font_size * 0.5)
	for i in range(_changes.size() - 1, -1, -1):
		var c: Array = _changes[i]
		if int(c[0]) <= since:
			break
		if (c[1] as Rect2).intersects(mine):
			queue_redraw()
			return


## Sets (or moves) a clear zone. `amount` 0 = letters untouched, 1 = nearly invisible.
static func set_zone(key: int, rect: Rect2, amount: float) -> void:
	var old: Variant = _zones.get(key)
	if old != null and (old["rect"] as Rect2).is_equal_approx(rect) and is_equal_approx(old["amount"], amount):
		return
	_zones[key] = {"rect": rect, "amount": clampf(amount, 0.0, 1.0)}
	_zone_version += 1
	_changed(rect.merge(old["rect"]) if old != null else rect)


static func drop_zone(key: int) -> void:
	var old: Variant = _zones.get(key)
	if _zones.erase(key):
		_zone_version += 1
		_changed(old["rect"])


static func _changed(rect: Rect2) -> void:
	_changes.append([_zone_version, rect])
	if _changes.size() > MAX_CHANGES:
		_changes = _changes.slice(_changes.size() - MAX_CHANGES / 2)


## 1 for a letter in the open, down to CLEARED_ALPHA inside a cleared zone.
static func zone_alpha(page_point: Vector2, margin: float, skip: int = 0) -> float:
	var a: float = 1.0
	for key: int in _zones:
		if key == skip:
			continue
		var z: Dictionary = _zones[key]
		if (z["rect"] as Rect2).grow(margin).has_point(page_point):
			a = minf(a, lerpf(1.0, CLEARED_ALPHA, z["amount"]))
	return a


## Width of one copy of the word including letter spacing.
func word_width() -> float:
	_ensure_shaped()
	return _word_width


## Width of `s` at `size`, without making a node.
static func measure(s: String, size: int) -> float:
	var probe: WordNode = WordNode.new()
	probe.text = s
	probe.font_size = size
	var w: float = probe.word_width()
	probe.free()
	return w


func fill_to(target: float, seconds: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if seconds <= 0.0:
		fill = target
		return
	_tween = create_tween()
	_tween.tween_property(self, "fill", clampf(target, 0.0, 1.0), seconds)


## Glyph centres in node-local coordinates (unparted).
func glyph_centres() -> PackedVector2Array:
	_ensure_layout()
	var out: PackedVector2Array = PackedVector2Array()
	for p in _placed:
		out.append(p["at"])
	return out


## Number of letters drawn when fully revealed.
func glyph_count() -> int:
	_ensure_layout()
	return _placed.size()


## Node-local rectangle around every glyph (unparted, about one font size of margin).
func local_bounds() -> Rect2:
	_ensure_layout()
	return _bounds


## True if `local_point` lies on a letter (within about half a letter of a glyph centre).
func touches(local_point: Vector2, extra: float = 0.0) -> bool:
	_ensure_layout()
	if not _bounds.grow(extra).has_point(local_point):
		return false
	var r: float = font_size * 0.5 + extra
	var r2: float = r * r
	for p in _placed:
		if (p["at"] as Vector2).distance_squared_to(local_point) <= r2:
			return true
	return false


## A material of its own with a fixed ink (printed pages are always in day colours).
static func fixed_material(color: Color) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = _shared_material().shader
	m.set_shader_parameter("ink_color", color)
	return m


static func set_ink_color(color: Color) -> void:
	_shared_material().set_shader_parameter("ink_color", color)


static func _shared_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://src/render/word.gdshader")
		_material.set_shader_parameter("ink_color", Palette.ink)
	return _material


static func _font(use_italic: bool) -> FontVariation:
	var path: String = FONT_ITALIC if use_italic else FONT_ROMAN
	if not _fonts.has(path):
		var variation: FontVariation = FontVariation.new()
		variation.base_font = load(path)
		var ts: TextServer = TextServerManager.get_primary_interface()
		variation.variation_opentype = {ts.name_to_tag("wght"): WEIGHT}
		_fonts[path] = variation
	return _fonts[path]


func _invalidate() -> void:
	_layout_dirty = true
	queue_redraw()


func _push_fill() -> void:
	if is_inside_tree():
		set_instance_shader_parameter("fill", fill)


## Thinner ring on small words: a thick ring turns small serifs into double lines.
func _push_ring() -> void:
	if is_inside_tree():
		var half: float = clampf(remap(font_size, 24.0, 56.0, RING_SMALL, RING_LARGE), RING_SMALL, RING_LARGE)
		if ring_px > 0.0:
			half = ring_px
		set_instance_shader_parameter("ring_half_px", half)


func _push_ink() -> void:
	if not is_inside_tree():
		return
	var cut: float = NO_CUT
	if ink_level < 1.0:
		var baseline: float = BASELINE_SHIFT * font_size
		cut = baseline + INK_BOTTOM * font_size - ink_level * INK_HEIGHT * font_size
	set_instance_shader_parameter("ink_cut", cut)


func _shape_run(s: String) -> Array[Dictionary]:
	var ts: TextServer = TextServerManager.get_primary_interface()
	var font: FontVariation = _font(italic)
	var rid: RID = ts.create_shaped_text()
	ts.shaped_text_add_string(rid, s, font.get_rids(), font_size, {ts.name_to_tag("liga"): 0}, "tr")
	var out: Array[Dictionary] = []
	for g: Dictionary in ts.shaped_text_get_glyphs(rid):
		out.append({
			"font_rid": g["font_rid"],
			"size": g["font_size"],
			"index": g["index"],
			"advance": float(g["advance"]),
			"x_off": float((g["offset"] as Vector2).x),
			"y_off": float((g["offset"] as Vector2).y),
			"space": s.substr(int(g["start"]), maxi(int(g["end"]) - int(g["start"]), 1)) == " ",
		})
	ts.free_rid(rid)
	return out


func _ensure_shaped() -> void:
	if not _shape_dirty:
		return
	_shape_dirty = false
	_layout_dirty = true
	_glyphs = _shape_run(text)
	_word_width = 0.0
	for g in _glyphs:
		_word_width += g["advance"] + letter_spacing
	var space: Array[Dictionary] = _shape_run(" ")
	_space_width = 0.0
	for g in space:
		_space_width += g["advance"]
	_space_width += letter_spacing


func _ensure_layout() -> void:
	_ensure_shaped()
	if not _layout_dirty:
		return
	_layout_dirty = false
	_placed.clear()
	if _glyphs.is_empty():
		_bounds = Rect2()
		return
	if stacked:
		_layout_stacked()
	elif curve == null or curve.point_count < 2:
		_layout_straight()
	else:
		_layout_on_curve()
	var r: Rect2 = Rect2()
	var first: bool = true
	for p in _placed:
		var at: Vector2 = p["at"]
		if first:
			r = Rect2(at, Vector2.ZERO)
			first = false
		else:
			r = r.expand(at)
	_bounds = r.grow(font_size * 0.6)


func _layout_straight() -> void:
	var x: float = -(_word_width - letter_spacing) * 0.5
	for g in _glyphs:
		var adv: float = g["advance"]
		_placed.append({"g": g, "at": Vector2(x + adv * 0.5, 0.0), "angle": 0.0})
		x += adv + letter_spacing


func _layout_stacked() -> void:
	var steps: Array[float] = []
	var total: float = 0.0
	for g in _glyphs:
		var step: float = font_size * (STACK_SPACE if g["space"] else STACK_STEP)
		steps.append(step)
		total += step
	var y: float = -total * 0.5
	for i in _glyphs.size():
		var g: Dictionary = _glyphs[i]
		if not g["space"]:
			_placed.append({"g": g, "at": Vector2(0.0, y + steps[i] * 0.5), "angle": 0.0})
		y += steps[i]


func _layout_on_curve() -> void:
	var length: float = curve.get_baked_length()
	if length <= 0.0:
		return
	for start in _word_starts(length):
		var s: float = start
		for g in _glyphs:
			var adv: float = g["advance"]
			var mid: float = s + adv * 0.5
			var p0: Vector2 = _point_at(mid - adv * 0.5, length)
			var p1: Vector2 = _point_at(mid + adv * 0.5, length)
			_placed.append({"g": g, "at": _point_at(mid, length), "angle": (p1 - p0).angle()})
			s += adv + letter_spacing


func _draw() -> void:
	_ensure_layout()
	if _placed.is_empty():
		return
	var canvas: RID = get_canvas_item()
	var ts: TextServer = TextServerManager.get_primary_interface()
	var y: float = BASELINE_SHIFT * font_size
	var n: int = 0
	var zoned: bool = clearable and not _zones.is_empty()
	var xf: Transform2D = global_transform
	var tint: Color = Color.WHITE
	for p in _placed:
		if reveal >= 0 and n >= reveal:
			break
		n += 1
		var g: Dictionary = p["g"]
		var at: Vector2 = p["at"]
		if part_amount > 0.0:
			at += _part_offset(at, p["angle"])
		if zoned:
			tint.a = zone_alpha(xf * at, font_size * 0.35, zone_skip)
			if tint.a <= 0.0:
				continue
		draw_set_transform(at, p["angle"], Vector2.ONE)
		var pos: Vector2 = Vector2(-g["advance"] * 0.5 + g["x_off"], y + g["y_off"])
		ts.font_draw_glyph(g["font_rid"], canvas, g["size"], pos, g["index"], tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## How far a letter at `at` moves away from part_point.
func _part_offset(at: Vector2, angle: float) -> Vector2:
	var d: Vector2 = at - part_point
	var dist: float = d.length()
	if dist >= PART_RADIUS:
		return Vector2.ZERO
	var k: float = 1.0 - dist / PART_RADIUS
	var dir: Vector2 = d / dist if dist > 0.5 else Vector2.from_angle(angle + PI * 0.5)
	return dir * PART_PX * part_amount * k * k * (3.0 - 2.0 * k)


## Where each copy of the word starts along the curve. Whole words only.
func _word_starts(length: float) -> PackedFloat32Array:
	var starts: PackedFloat32Array = PackedFloat32Array()
	var w: float = _word_width - letter_spacing
	if not repeat_text:
		starts.append((length - w) * 0.5)
		return starts
	var gap: float = _space_width
	var count: int = int(floor((length + gap) / (w + gap)))
	if count < 1:
		return starts
	var closed: bool = curve.get_point_position(0).distance_to(curve.get_point_position(curve.point_count - 1)) < 1.0
	if closed:
		# Spread the leftover evenly so the seam looks like every other gap.
		var step: float = length / count
		for i in count:
			starts.append(i * step + (step - w) * 0.5)
	else:
		var block: float = count * w + (count - 1) * gap
		var first: float = (length - block) * 0.5
		for i in count:
			starts.append(first + i * (w + gap))
	return starts


## Point on the curve at arc length s; extrapolates straight past both ends.
func _point_at(s: float, length: float) -> Vector2:
	if s < 0.0:
		var d0: Vector2 = (curve.sample_baked(1.0, true) - curve.sample_baked(0.0, true)).normalized()
		return curve.sample_baked(0.0, true) + d0 * s
	if s > length:
		var d1: Vector2 = (curve.sample_baked(length, true) - curve.sample_baked(length - 1.0, true)).normalized()
		return curve.sample_baked(length, true) + d1 * (s - length)
	return curve.sample_baked(s, true)
