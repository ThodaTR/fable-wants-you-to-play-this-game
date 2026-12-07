class_name Calligram
extends Node2D
## A group of WordNodes that are one thing on the page (a seed thing, a landscape word or a
## stranger). Hollow words let "ben" through and part around it; filled words have a body.

## Parting: starts when "ben" is this close to a letter (beyond half a letter); eases in fast,
## settles back slowly (amount per second).
const PART_REACH: float = 40.0
const PART_IN: float = 5.0
const PART_OUT: float = 1.5
## How far filled letters part, against hollow ones (1).
const FILLED_PART: float = 0.5

## The thing this calligram stands for; null for landscape words.
var thing: Thing = null
var words: Array[WordNode] = []
var lived: bool = false


func add_word(word: WordNode) -> WordNode:
	word.clearable = true
	words.append(word)
	add_child(word)
	return word


func set_lived(value: bool, seconds: float = 0.0) -> void:
	lived = value
	for w in words:
		w.fill_to(1.0 if value else 0.0, seconds)


func is_filled() -> bool:
	return lived


## True if the global point lies on one of the letters.
func touches(global_point: Vector2, extra: float = 0.0) -> bool:
	for w in words:
		if w.touches(w.to_local(global_point), extra):
			return true
	return false


## Letters near the point move aside and settle back when it has gone. Filled letters give
## way reluctantly: half as far as hollow ones (spec 3a). True when a hollow word starts to
## part in this call (it was at rest).
func update_parting(global_point: Vector2, delta: float) -> bool:
	var started: bool = false
	for w in words:
		var local: Vector2 = w.to_local(global_point)
		if w.touches(local, PART_REACH):
			var most: float = FILLED_PART if w.fill >= 0.5 else 1.0
			if w.part_amount == 0.0 and w.fill < 0.5:
				started = true
			w.part_point = local
			var rate: float = PART_IN if w.part_amount < most else PART_OUT
			w.part_amount = move_toward(w.part_amount, most, rate * delta)
		elif w.part_amount > 0.0:
			w.part_amount = move_toward(w.part_amount, 0.0, PART_OUT * delta)
	return started


func global_bounds() -> Rect2:
	var r: Rect2 = Rect2()
	var first: bool = true
	for w in words:
		var b: Rect2 = w.local_bounds()
		b.position += w.global_position
		if first:
			r = b
			first = false
		else:
			r = r.merge(b)
	return r


## Every glyph centre in global coordinates, paired with its font size: [Vector2, float].
func glyph_points() -> Array:
	var out: Array = []
	for w in words:
		var xf: Transform2D = w.global_transform
		for p in w.glyph_centres():
			out.append([xf * p, float(w.font_size)])
	return out


## Centroid of the letters, global.
func centre() -> Vector2:
	var sum: Vector2 = Vector2.ZERO
	var n: int = 0
	for gp in glyph_points():
		sum += gp[0]
		n += 1
	return sum / n if n > 0 else global_position
