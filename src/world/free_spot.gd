class_name FreeSpot
extends RefCounted
## Where to put a block next to something without covering other words: tries places
## around the anchor (in the given order of preference) and keeps the one over the fewest
## letters. Rectangles and points are in the same (page or screen) space.

const SIDES: Array[String] = ["right", "left", "above", "below",
		"right_up", "right_down", "left_up", "left_down"]
## Extra score per step down the preference list (a letter covered weighs 10).
const ORDER_COST: float = 1.0
const RECT_COST: float = 1000.0
## Paper kept between the block and any letter (the block's own paper edge).
const MARGIN: float = 14.0
## Search grid and reach for nearest_free().
const STEP: float = 24.0
const REACH: float = 420.0


## Top-left for a block of `size` beside `anchor`, `gap` px away, kept inside `bounds`.
## `points` = [[Vector2, font size], ...] (glyph centres); `avoid` = rectangles not to cover.
static func beside(anchor: Rect2, size: Vector2, gap: float, bounds: Rect2, points: Array,
		avoid: Array[Rect2], prefer: Array[String] = SIDES) -> Vector2:
	var near: Array = _near_points(points, bounds.grow(80.0))
	var best: Vector2 = anchor.position
	var best_score: float = INF
	var first: Vector2 = Vector2.INF
	var order: Array[String] = prefer.duplicate()
	for side in SIDES:
		if not order.has(side):
			order.append(side)
	for i in order.size():
		var p: Vector2 = _clamp(_place(order[i], anchor, size, gap), size, bounds)
		if i == 0:
			first = p
		var score: float = i * ORDER_COST + _cost(Rect2(p, size), near, avoid)
		if score < best_score:
			best_score = score
			best = p
	if best_score < 10.0:
		return best
	# Every side covers something: look for the nearest free paper around the first choice.
	var free: Vector2 = nearest_free(first + size * 0.5, size, bounds, near, avoid, [anchor])
	return free if free.is_finite() else best


## Top-left of the free rectangle of `size` whose centre is nearest to `centre` (searched on
## a grid, out to REACH). INF if there is none. `also_avoid` is kept clear like `avoid`.
static func nearest_free(centre: Vector2, size: Vector2, bounds: Rect2, points: Array,
		avoid: Array[Rect2], also_avoid: Array[Rect2] = []) -> Vector2:
	var near: Array = _near_points(points, bounds.grow(80.0))
	var all_avoid: Array[Rect2] = avoid.duplicate()
	all_avoid.append_array(also_avoid)
	var rings: int = int(REACH / STEP)
	for ring in rings + 1:
		var best: Vector2 = Vector2.INF
		for ix in range(-ring, ring + 1):
			for iy in range(-ring, ring + 1):
				if maxi(absi(ix), absi(iy)) != ring:
					continue
				var c: Vector2 = centre + Vector2(ix, iy) * STEP
				var p: Vector2 = _clamp(c - size * 0.5, size, bounds)
				if not p.is_equal_approx(c - size * 0.5):
					continue
				if _cost(Rect2(p, size), near, all_avoid) > 0.0:
					continue
				if not best.is_finite() or (p + size * 0.5).distance_to(centre) < (best + size * 0.5).distance_to(centre):
					best = p
		if best.is_finite():
			return best
	return Vector2.INF


static func _cost(r: Rect2, points: Array, avoid: Array[Rect2]) -> float:
	var score: float = 10.0 * _letters_under(r, points)
	for a in avoid:
		if a.intersects(r):
			score += RECT_COST
	return score


static func _near_points(points: Array, area: Rect2) -> Array:
	var out: Array = []
	for gp in points:
		if area.has_point(gp[0]):
			out.append(gp)
	return out


static func _place(side: String, a: Rect2, s: Vector2, gap: float) -> Vector2:
	var c: Vector2 = a.get_center()
	match side:
		"right": return Vector2(a.end.x + gap, c.y - s.y * 0.5)
		"left": return Vector2(a.position.x - gap - s.x, c.y - s.y * 0.5)
		"above": return Vector2(c.x - s.x * 0.5, a.position.y - gap - s.y)
		"below": return Vector2(c.x - s.x * 0.5, a.end.y + gap)
		"right_up": return Vector2(a.end.x + gap, a.position.y - gap - s.y * 0.5)
		"right_down": return Vector2(a.end.x + gap, a.end.y + gap - s.y * 0.5)
		"left_up": return Vector2(a.position.x - gap - s.x, a.position.y - gap - s.y * 0.5)
		"left_down": return Vector2(a.position.x - gap - s.x, a.end.y + gap - s.y * 0.5)
	return a.position


static func _clamp(p: Vector2, s: Vector2, bounds: Rect2) -> Vector2:
	return Vector2(
		clampf(p.x, bounds.position.x, maxf(bounds.position.x, bounds.end.x - s.x)),
		clampf(p.y, bounds.position.y, maxf(bounds.position.y, bounds.end.y - s.y)))


static func _letters_under(r: Rect2, points: Array) -> int:
	var n: int = 0
	for gp in points:
		if r.grow(float(gp[1]) * 0.5 + MARGIN).has_point(gp[0]):
			n += 1
	return n
