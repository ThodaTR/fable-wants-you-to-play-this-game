class_name TownLayout
extends RefCounted
## Builds the town page (spec 3b): seed calligrams around the square, landscape words,
## strangers. Positions are page pixels on a 2560x1600 page.

const PAGE_SIZE: Vector2 = Vector2(2560.0, 1600.0)
const SQUARE: Vector2 = Vector2(1280.0, 720.0)
## "ben" starts in the square, left of centre; the nearest stranger stands a few steps right.
const START: Vector2 = Vector2(1235.0, 700.0)
const NEAR_STRANGER: Vector2 = Vector2(1520.0, 705.0)

## Per shape id: where the calligram stands, its extent in px, font size, repeat along the path.
const SEED_SETUP: Dictionary = {
	"cember": {"at": Vector2(1280.0, 720.0), "size": 680.0, "font": 40, "repeat": true},
	"huzme": {"at": Vector2(2560.0, 0.0), "size": 0.0, "font": 34, "repeat": true},
	"dalga": {"at": Vector2(1530.0, 250.0), "size": 420.0, "font": 40, "repeat": true},
	"kavis": {"at": Vector2(1010.0, 290.0), "size": 340.0, "font": 40, "repeat": true},
	"somun": {"at": Vector2(1930.0, 700.0), "size": 360.0, "font": 44, "repeat": true},
	"basamak": {"at": Vector2(470.0, 690.0), "size": 0.0, "font": 32, "repeat": false},
	"yatay": {"at": Vector2(1280.0, 1335.0), "size": 1100.0, "font": 40, "repeat": true},
	"aralik": {"at": Vector2(560.0, 250.0), "size": 520.0, "font": 34, "repeat": false},
	"kivrim": {"at": Vector2(1800.0, 1130.0), "size": 320.0, "font": 38, "repeat": true},
	"yay": {"at": Vector2(2250.0, 1230.0), "size": 420.0, "font": 40, "repeat": true},
	"damla": {"at": Vector2(2350.0, 830.0), "size": 300.0, "font": 36, "repeat": true},
	"sarmal": {"at": Vector2(760.0, 1090.0), "size": 340.0, "font": 28, "repeat": true},
}
## Shapes for things a player adds later (four generic shapes) and where they may stand.
const GENERIC_SETUP: Dictionary = {
	"halka": {"size": 260.0, "font": 34, "repeat": true},
	"dalga": {"size": 360.0, "font": 36, "repeat": true},
	"yigin": {"size": 300.0, "font": 32, "repeat": true},
	"sutun": {"size": 280.0, "font": 32, "repeat": true},
}
const EXTRA_PLACES: Array[Vector2] = [
	Vector2(1500.0, 1180.0), Vector2(1000.0, 1180.0), Vector2(2300.0, 480.0), Vector2(250.0, 380.0),
]

const STAIR_STEPS: int = 5
const STAIR_GAP: float = 14.0
const STAIR_RISE: float = 46.0
const RAY_INNER: float = 260.0
const RAY_OUTER: float = 660.0

## Strangers (at most Round.MAX_STRANGERS): each at least FAR px from its own calligram's centre.
const FAR: float = 540.0
const STRANGER_AREA: Rect2 = Rect2(60.0, 200.0, 2440.0, 1100.0)
const STRANGER_MARGIN: float = 22.0
## "sessizlik" keeps this much empty paper around it.
const SILENCE_ROOM: float = 80.0
const TRIES: int = 3000
## Free spots compared per stranger (best-candidate spreading).
const CANDIDATES: int = 30

var calligrams: Array[Calligram] = []
var landscape: Array[Calligram] = []
var strangers: Array[Stranger] = []
var start: Vector2 = START


func build(parent: Node2D, save: SaveData, game_round: Round) -> void:
	_build_landscape(parent)
	var extra: int = 0
	for thing in save.things():
		var c: Calligram = _thing_calligram(thing, extra)
		if c == null:
			continue
		if not SEED_SETUP.has(thing.shape):
			extra += 1
		c.set_lived(save.state.has_lived(thing.id))
		parent.add_child(c)
		calligrams.append(c)
	_place_strangers(parent, save, game_round)


## Everything drawn on the page, things and landscape, for hit tests and parting.
func all_groups() -> Array[Calligram]:
	var out: Array[Calligram] = []
	out.append_array(calligrams)
	out.append_array(landscape)
	out.append_array(strangers)
	return out


func calligram_for(thing_id: String) -> Calligram:
	for c in calligrams:
		if c.thing.id == thing_id:
			return c
	return null


# --- Things ---

func _thing_calligram(thing: Thing, extra_index: int) -> Calligram:
	var shape: String = thing.shape
	var setup: Dictionary = {}
	var at: Vector2
	if SEED_SETUP.has(shape):
		setup = SEED_SETUP[shape]
		at = setup["at"]
	else:
		if not GENERIC_SETUP.has(shape):
			shape = Shapes.generic_for(thing.name)
		if extra_index >= EXTRA_PLACES.size():
			push_warning("no room on the page for '%s'" % thing.name)
			return null
		setup = GENERIC_SETUP[shape]
		at = EXTRA_PLACES[extra_index]
	var c: Calligram = Calligram.new()
	c.thing = thing
	c.position = at
	var strokes: Array[Curve2D] = []
	match shape:
		"basamak":
			var run: float = WordNode.measure(thing.name, setup["font"]) + STAIR_GAP
			strokes = Shapes.stairs(STAIR_STEPS, run, STAIR_RISE)
		"huzme":
			strokes = Shapes.rays(Vector2.ZERO, Shapes.RAY_ANGLES, RAY_INNER, RAY_OUTER)
		_:
			strokes = Shapes.curves(shape, setup["size"])
	for stroke in strokes:
		var w: WordNode = WordNode.new()
		w.text = thing.name
		w.font_size = setup["font"]
		if shape == "sutun":
			# Upright letters stacked down the stroke, the name as often as it fits.
			w.stacked = true
			w.position = (stroke.get_point_position(0) + stroke.get_point_position(stroke.point_count - 1)) * 0.5
			var per: float = (thing.name.length() * WordNode.STACK_STEP + WordNode.STACK_SPACE) * float(setup["font"])
			var times: int = maxi(1, int(stroke.get_baked_length() / per))
			var parts: PackedStringArray = PackedStringArray()
			for i in times:
				parts.append(thing.name)
			w.text = " ".join(parts)
		else:
			w.curve = stroke
			w.repeat_text = setup["repeat"]
		w.letter_spacing = Shapes.letter_spacing_for(shape)
		c.add_word(w)
	return c


## A thing added while the page is up (a player's own added thing, or one from a dropped
## notebook): its calligram appears hollow on the next free place. Null if there is none.
func add_thing(parent: Node2D, thing: Thing, lived: bool) -> Calligram:
	if calligram_for(thing.id) != null:
		return calligram_for(thing.id)
	var extra: int = 0
	for c in calligrams:
		if not SEED_SETUP.has(c.thing.shape):
			extra += 1
	var c: Calligram = _thing_calligram(thing, extra)
	if c == null:
		return null
	c.set_lived(lived)
	parent.add_child(c)
	calligrams.append(c)
	return c


## A stranger who arrives while the page is up: placed on free paper (far from its own
## calligram), it starts at the nearest page edge and walks in. Null if there is no room.
func add_stranger(parent: Node2D, shown: Dictionary, avoid: Array[Rect2]) -> Stranger:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = str(shown["home"]).hash()
	var size: Vector2 = Stranger.footprint()
	var points: Array = []
	for c in all_groups():
		points.append_array(c.glyph_points())
	var taken: Array[Rect2] = avoid.duplicate()
	for s in strangers:
		taken.append(_stranger_rect(s.position, size))
	var keep_out: Array[Rect2] = []
	var square: Calligram = calligram_for_shape("cember")
	if square != null:
		keep_out.append(square.global_bounds())
	for t in TRIES:
		var p: Vector2 = Vector2(
			rng.randf_range(STRANGER_AREA.position.x, STRANGER_AREA.end.x),
			rng.randf_range(STRANGER_AREA.position.y + size.y * 0.5, STRANGER_AREA.end.y - size.y * 0.5))
		if not _far_enough(shown["home"], p) or not _is_free(Rect2(p - size * 0.5, size), points, keep_out, taken):
			continue
		_put_stranger(parent, shown, p)
		return strangers[strangers.size() - 1]
	return null


## The page edge nearest to a point, just outside the paper.
static func edge_point(p: Vector2) -> Vector2:
	var d: Array[float] = [p.x, PAGE_SIZE.x - p.x, p.y, PAGE_SIZE.y - p.y]
	var i: int = d.find(d.min())
	match i:
		0: return Vector2(-60.0, p.y)
		1: return Vector2(PAGE_SIZE.x + 60.0, p.y)
		2: return Vector2(p.x, -60.0)
	return Vector2(p.x, PAGE_SIZE.y + 60.0)


# --- Landscape (always hollow) ---

func _build_landscape(parent: Node2D) -> void:
	var sea: Sea = Sea.make(PAGE_SIZE.x)
	parent.add_child(sea)
	landscape.append(sea)
	# Sky: wide-spaced, across the top, clear of the light's rays.
	_landscape_word(parent, LangPack.text("sky"), 40, Vector2(860.0, 92.0), _line(1560.0), true, 26.0)
	# Hill on the left, climbing word by word.
	var hill: Calligram = Calligram.new()
	_add(hill, LangPack.text("slope"), 36, Shapes.slope(Vector2(70.0, 1250.0), Vector2(560.0, 880.0), 34.0), true)
	parent.add_child(hill)
	landscape.append(hill)
	# Gulls over the sea.
	var gulls: Calligram = Calligram.new()
	for p: Vector2 in [Vector2(300.0, 1335.0), Vector2(470.0, 1290.0), Vector2(2470.0, 1350.0)]:
		var g: WordNode = _add(gulls, LangPack.text("gull"), 30, Shapes.gull(150.0), false)
		g.position = p
	parent.add_child(gulls)
	landscape.append(gulls)
	# Two houses by the shore.
	var houses: Calligram = Calligram.new()
	for p: Vector2 in [Vector2(1030.0, 1195.0), Vector2(1215.0, 1205.0)]:
		var h: WordNode = _add(houses, LangPack.text("house"), 30, Shapes.house(140.0, 190.0), true)
		h.position = p
	parent.add_child(houses)
	landscape.append(houses)
	# A tree: a crown of words on a trunk read upwards.
	var tree: Calligram = Calligram.new()
	var crown: WordNode = _add(tree, LangPack.text("tree"), 28, Shapes.curve("halka", 150.0), true)
	crown.position = Vector2(190.0, 400.0)
	var trunk: WordNode = _add(tree, LangPack.text("tree"), 28, _line(120.0), false)
	trunk.position = Vector2(190.0, 525.0)
	trunk.rotation = -PI * 0.5
	parent.add_child(tree)
	landscape.append(tree)


func _landscape_word(parent: Node2D, word: String, size: int, at: Vector2, path: Curve2D,
		repeat: bool, spacing: float = 0.0) -> void:
	var c: Calligram = Calligram.new()
	var w: WordNode = _add(c, word, size, path, repeat)
	w.letter_spacing = spacing
	c.position = at
	parent.add_child(c)
	landscape.append(c)


func _add(c: Calligram, word: String, size: int, path: Curve2D, repeat: bool) -> WordNode:
	var w: WordNode = WordNode.new()
	w.text = word
	w.font_size = size
	w.curve = path
	w.repeat_text = repeat
	return c.add_word(w)


func _line(length: float) -> Curve2D:
	var c: Curve2D = Curve2D.new()
	c.add_point(Vector2(-length * 0.5, 0.0))
	c.add_point(Vector2(length * 0.5, 0.0))
	return c


# --- Strangers ---

## One stranger per entry Round shows (at most 16), far from its own calligram, never on a
## letter. Every thing gets a fixed spot from the notebook ids, so strangers stay put between
## launches; only the nearest one (in the square) is chosen among those shown, and a stranger
## that was spoken to keeps it.
func _place_strangers(parent: Node2D, save: SaveData, game_round: Round) -> void:
	var shown: Array[Dictionary] = game_round.strangers()
	if shown.is_empty():
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = save.layout_key().sha256_text().substr(0, 15).hex_to_int()
	var ids: Array[String] = []
	for c in calligrams:
		ids.append(c.thing.id)
	_shuffle(ids, rng)
	var spots: Dictionary = _stranger_spots(ids, rng)
	var by_home: Dictionary = {}
	for s in shown:
		by_home[s["home"]] = s
	var near_id: String = ""
	for id in ids:
		if by_home.has(id) and _far_enough(id, NEAR_STRANGER):
			near_id = id
			_put_stranger(parent, by_home[id], NEAR_STRANGER)
			break
	for id in ids:
		if id == near_id or not by_home.has(id):
			continue
		if spots.has(id):
			_put_stranger(parent, by_home[id], spots[id])
		else:
			push_warning("no free spot for the stranger of '%s'" % id)


func stranger_for(home: String) -> Stranger:
	for s in strangers:
		if s.home == home:
			return s
	return null


## A spot per thing id: best of several free spots, the one farthest from every spot taken
## so far, so strangers spread over the page instead of bunching up.
func _stranger_spots(ids: Array[String], rng: RandomNumberGenerator) -> Dictionary:
	var size: Vector2 = Stranger.footprint()
	var points: Array = []
	for c in all_groups():
		points.append_array(c.glyph_points())
	var keep_out: Array[Rect2] = []
	var square: Calligram = calligram_for_shape("cember")
	if square != null:
		keep_out.append(square.global_bounds())
	var silence: Calligram = calligram_for_shape("aralik")
	if silence != null:
		keep_out.append(silence.global_bounds().grow(SILENCE_ROOM))
	var taken: Array[Rect2] = [_stranger_rect(NEAR_STRANGER, size)]
	var used: Array[Vector2] = [START, NEAR_STRANGER]
	var spots: Dictionary = {}
	for id in ids:
		var best: Vector2 = Vector2.INF
		var best_gap: float = -1.0
		var found: int = 0
		for t in TRIES:
			var p: Vector2 = Vector2(
				rng.randf_range(STRANGER_AREA.position.x, STRANGER_AREA.end.x),
				rng.randf_range(STRANGER_AREA.position.y + size.y * 0.5, STRANGER_AREA.end.y - size.y * 0.5))
			if not _far_enough(id, p) or not _is_free(Rect2(p - size * 0.5, size), points, keep_out, taken):
				continue
			var gap: float = INF
			for u in used:
				gap = minf(gap, p.distance_to(u))
			if gap > best_gap:
				best_gap = gap
				best = p
			found += 1
			if found >= CANDIDATES:
				break
		if found > 0:
			spots[id] = best
			used.append(best)
			taken.append(_stranger_rect(best, size))
	return spots


func _stranger_rect(p: Vector2, size: Vector2) -> Rect2:
	return Rect2(p - size * 0.5, size).grow(STRANGER_MARGIN * 2.0)


func calligram_for_shape(shape: String) -> Calligram:
	for c in calligrams:
		if c.thing.shape == shape:
			return c
	return null


func _put_stranger(parent: Node2D, shown: Dictionary, p: Vector2) -> void:
	var s: Stranger = Stranger.make(shown["entry"], shown["home"], shown["known"])
	s.position = p
	parent.add_child(s)
	strangers.append(s)


func _far_enough(thing_id: String, p: Vector2) -> bool:
	var own: Calligram = calligram_for(thing_id)
	return own == null or own.centre().distance_to(p) >= FAR


func _is_free(r: Rect2, points: Array, keep_out: Array[Rect2], taken: Array[Rect2]) -> bool:
	for k in keep_out:
		if k.intersects(r):
			return false
	for t in taken:
		if t.intersects(r):
			return false
	for gp in points:
		if r.grow(float(gp[1]) * 0.6 + STRANGER_MARGIN).has_point(gp[0]):
			return false
	return true


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
