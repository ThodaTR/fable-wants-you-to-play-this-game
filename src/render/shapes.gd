class_name Shapes
extends RefCounted
## Calligram paths. Every path is centred on (0, 0) and fits about `size` pixels.
## Closed shapes end on their start point. Reading direction is clockwise on screen.

const GENERICS: Array[String] = ["halka", "yigin", "sutun", "dalga"]
const WIDE_SPACING: float = 30.0
## Ray directions (degrees, screen space) for a light source at the top-right: down-left fan.
const RAY_ANGLES: Array[float] = [118.0, 131.0, 144.0, 157.0, 170.0]


static func curve(shape_id: String, size: float) -> Curve2D:
	return curves(shape_id, size)[0]


## Some shapes are several strokes (huzme, yigin); all others return one curve.
static func curves(shape_id: String, size: float) -> Array[Curve2D]:
	var out: Array[Curve2D] = []
	match shape_id:
		"dalga":
			out.append(_wave(size))
		"kavis":
			out.append(_neck(size))
		"cember":
			out.append(_ellipse(size * 0.5, size * 0.5, 0.0, 1.0))
		"halka":
			# A ring with a body: an outer and an inner loop, a little wider than tall.
			out.append(_ellipse(size * 0.5, size * 0.4, 0.0, 1.0))
			out.append(_ellipse(size * 0.3, size * 0.22, 0.0, 1.0))
		"somun":
			out.append(_loaf(size))
		"basamak":
			out.append_array(stairs(5, size / 5.0, size * 0.085))
		"yatay", "aralik":
			out.append(_poly([Vector2(-size * 0.5, 0.0), Vector2(size * 0.5, 0.0)]))
		"kivrim":
			out.append(_curl(size))
		"huzme":
			out.append_array(rays(Vector2(size * 0.5, -size * 0.5), RAY_ANGLES, size * 0.35, size))
		"yay":
			out.append(_bow(size))
		"damla":
			out.append(_drop(size))
		"sarmal":
			out.append(_spiral(size))
		"yigin":
			out.append_array(heap(4, size))
		"sutun":
			out.append_array(column_strokes(size))
		_:
			out.append(_poly([Vector2(-size * 0.5, 0.0), Vector2(size * 0.5, 0.0)]))
	return out


## A heap: rows that get shorter towards the top, each bowed up a little like a mound,
## read left to right, from the top row down.
static func heap(rows: int, size: float) -> Array[Curve2D]:
	var out: Array[Curve2D] = []
	for i in rows:
		var k: int = rows - 1 - i # 0 = bottom row
		var half: float = size * (0.5 - 0.1 * k)
		var y: float = size * (0.27 - 0.18 * k)
		var bow: float = size * 0.035
		var pts: Array[Vector2] = []
		var n: int = 32
		for j in n + 1:
			var u: float = float(j) / n
			pts.append(Vector2(lerpf(-half, half, u), y - bow * sin(u * PI)))
		out.append(_poly(pts))
	return out


## A column: two upright strokes side by side (letters are stacked upright along them; the
## caller sets WordNode.stacked). Returned as straight vertical paths, centre on x.
static func column_strokes(size: float) -> Array[Curve2D]:
	var out: Array[Curve2D] = []
	for x in [-size * 0.12, size * 0.12]:
		out.append(_poly([Vector2(x, -size * 0.5), Vector2(x, size * 0.5)]))
	return out


static func letter_spacing_for(shape_id: String) -> float:
	return WIDE_SPACING if shape_id == "aralik" else 0.0


## One of the four generic shapes, stable for a given name.
static func generic_for(name: String) -> String:
	var digest: String = name.sha256_text()
	return GENERICS[digest.substr(0, 8).hex_to_int() % GENERICS.size()]


static func _poly(points: Array[Vector2]) -> Curve2D:
	var c: Curve2D = Curve2D.new()
	c.bake_interval = 2.0
	for p in points:
		c.add_point(p)
	return c


static func _wave(size: float) -> Curve2D:
	var pts: Array[Vector2] = []
	var n: int = 96
	for i in n + 1:
		var u: float = float(i) / n
		pts.append(Vector2((u - 0.5) * size, sin(u * TAU * 2.0) * size * 0.11))
	return _poly(pts)


## Single soft S, read from the bottom up.
static func _neck(size: float) -> Curve2D:
	var pts: Array[Vector2] = []
	var n: int = 64
	for i in n + 1:
		var u: float = float(i) / n
		pts.append(Vector2(sin((u - 0.5) * TAU) * size * 0.2, (0.5 - u) * size))
	return _poly(pts)


## Ellipse arc from angle fraction a0 to a1 of a full turn, starting at the top, clockwise.
static func _ellipse(rx: float, ry: float, a0: float, a1: float) -> Curve2D:
	var pts: Array[Vector2] = []
	var n: int = 128
	for i in n + 1:
		var a: float = -PI * 0.5 + TAU * lerpf(a0, a1, float(i) / n)
		pts.append(Vector2(cos(a) * rx, sin(a) * ry))
	return _poly(pts)


## Closed loaf: wide oval, domed top, bottom flattened.
static func _loaf(size: float) -> Curve2D:
	var pts: Array[Vector2] = []
	var n: int = 128
	for i in n + 1:
		var a: float = -PI + TAU * float(i) / n # starts at the left, passes over the top
		var y: float = sin(a)
		var squash: float = 0.3 if y > 0.0 else 0.5
		pts.append(Vector2(cos(a) * size * 0.5, y * size * squash))
	return _poly(pts)


## Separate horizontal treads rising to the right, one word per tread, no risers.
## Tread i is centred at (i * run, -i * rise), the whole flight centred on (0, 0).
static func stairs(steps: int, run: float, rise: float) -> Array[Curve2D]:
	var out: Array[Curve2D] = []
	var centre: Vector2 = Vector2(run * (steps - 1) * 0.5, -rise * (steps - 1) * 0.5)
	for i in steps:
		var mid: Vector2 = Vector2(i * run, -i * rise) - centre
		out.append(_poly([mid - Vector2(run * 0.5, 0.0), mid + Vector2(run * 0.5, 0.0)]))
	return out


## Straight rays from one common origin. Each ray runs from radius r1 in towards r0 so the
## text reads towards the source; angles in degrees, screen space.
static func rays(origin: Vector2, angles_deg: Array[float], r0: float, r1: float) -> Array[Curve2D]:
	var out: Array[Curve2D] = []
	for a in angles_deg:
		var dir: Vector2 = Vector2.from_angle(deg_to_rad(a))
		out.append(_poly([origin + dir * r1, origin + dir * r0]))
	return out


## Tail rising on the left, ending in a clockwise curl.
static func _curl(size: float) -> Curve2D:
	var c: Curve2D = Curve2D.new()
	c.bake_interval = 2.0
	var centre: Vector2 = Vector2(size * 0.1, -size * 0.2)
	var r0: float = size * 0.22
	var r1: float = size * 0.07
	var turns: float = 1.35
	var start: Vector2 = centre + Vector2(-r0, 0.0)
	var tail_from: Vector2 = Vector2(-size * 0.3, size * 0.5)
	c.add_point(tail_from, Vector2.ZERO, Vector2(size * 0.35, -size * 0.2))
	c.add_point(start, Vector2(0.0, size * 0.3), Vector2.ZERO)
	var n: int = 90
	for i in range(1, n + 1):
		var u: float = float(i) / n
		var a: float = PI + TAU * turns * u
		var r: float = lerpf(r0, r1, u)
		c.add_point(centre + Vector2(cos(a), sin(a)) * r)
	return c


static func _bow(size: float) -> Curve2D:
	var pts: Array[Vector2] = []
	var n: int = 64
	var rise: float = size * 0.28
	for i in n + 1:
		var u: float = float(i) / n
		var x: float = (u - 0.5) * size
		pts.append(Vector2(x, rise * 0.5 - rise * (1.0 - pow(2.0 * u - 1.0, 2.0))))
	return _poly(pts)


## Teardrop with its point up, starting on the left side.
static func _drop(size: float) -> Curve2D:
	var pts: Array[Vector2] = []
	var n: int = 128
	for i in n + 1:
		var t: float = fposmod(PI * 1.5 + TAU * float(i) / n, TAU)
		var x: float = sin(t) * pow(sin(t * 0.5), 0.7)
		var y: float = -cos(t)
		pts.append(Vector2(x * size * 0.5, y * size * 0.5))
	return _poly(pts)


## Spiral, 2.5 turns, from the outside in, clockwise.
static func _spiral(size: float) -> Curve2D:
	var pts: Array[Vector2] = []
	var n: int = 240
	var turns: float = 2.5
	var r0: float = size * 0.5
	var r1: float = size * 0.1
	for i in n + 1:
		var u: float = float(i) / n
		var a: float = -PI * 0.5 + TAU * turns * u
		var r: float = lerpf(r0, r1, u)
		pts.append(Vector2(cos(a), sin(a)) * r)
	return _poly(pts)


# --- Landscape paths (the town's unlived words) ---

## House: up the left wall, over the pitched roof, down the right wall (the ground is the floor).
static func house(w: float, h: float) -> Curve2D:
	var eave: float = 0.0
	return _poly([Vector2(-w * 0.5, h * 0.5), Vector2(-w * 0.5, eave), Vector2(0.0, -h * 0.5),
		Vector2(w * 0.5, eave), Vector2(w * 0.5, h * 0.5)])


## Gull: two shallow wing arcs meeting in a dip, read left to right.
static func gull(w: float) -> Curve2D:
	var pts: Array[Vector2] = []
	var n: int = 40
	for i in n + 1:
		var u: float = float(i) / n
		var x: float = (u - 0.5) * w
		var wing: float = sin(fposmod(u * 2.0, 1.0) * PI)
		pts.append(Vector2(x, -wing * w * 0.16 + absf(u - 0.5) * w * 0.12))
	return _poly(pts)


## Gentle concave climb from `from` to `to` (a hill side), read upwards.
static func slope(from: Vector2, to: Vector2, sag: float) -> Curve2D:
	var pts: Array[Vector2] = []
	var n: int = 48
	var normal: Vector2 = (to - from).orthogonal().normalized()
	for i in n + 1:
		var u: float = float(i) / n
		pts.append(from.lerp(to, u) + normal * sin(u * PI) * sag)
	return _poly(pts)
