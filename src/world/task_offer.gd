class_name TaskOffer
extends Node2D
## The task at the right calligram (spec 4a): the task sentence above it and two words on
## free paper on either side, "gidiyorum" and "bunu yapamam". Standing still on a word for
## STAND_SECONDS says it (`chosen` fires once). Children are placed in page space.

## `word` is the pack key of the word said: GO or DECLINE.
signal chosen(word: String)

## Pack keys of the two words ("gidiyorum", "bunu yapamam" in Turkish).
const GO: String = "going"
const DECLINE: String = "cannot"
const WORD_SIZE: int = 34
const STAND_SECONDS: float = 1.0
const GAP: float = 46.0
## Paper between "ben" and each word.
const SIDE_GAP: float = 120.0
## How close to a letter "ben" must be to stand on the word.
const ON_WORD: float = 10.0
const SENTENCE_WIDTH: float = 560.0
const KEYS: Array[String] = [GO, DECLINE]

var walker: Walker = null
var sentence: Speech = null
var words: Array[WordNode] = []
var _stand: Array[float] = [0.0, 0.0]
var _done: bool = false


## `ben`: where "ben" stands; `anchor`: the visible part of the calligram; `bounds`: where
## things may go (the view). The sentence goes above, the words left and right of "ben".
func setup(task: String, ben: Rect2, anchor: Rect2, bounds: Rect2, points: Array, avoid: Array[Rect2]) -> void:
	sentence = Speech.said(task, SENTENCE_WIDTH)
	var top: float = minf(ben.position.y, anchor.position.y) - GAP - sentence.size.y * 0.5
	sentence.position = _spot(Vector2(ben.get_center().x, top), sentence.size, bounds, points, avoid)
	add_child(sentence)
	var taken: Array[Rect2] = avoid.duplicate()
	taken.append(sentence.rect().grow(Speech.PAD))
	for i in 2:
		var w: WordNode = WordNode.new()
		w.text = LangPack.text(KEYS[i])
		w.font_size = WORD_SIZE
		var size: Vector2 = w.local_bounds().size
		var side: float = -1.0 if i == 0 else 1.0
		var want: Vector2 = ben.get_center() + Vector2(side * (ben.size.x * 0.5 + SIDE_GAP + size.x * 0.5), 0.0)
		var top_left: Vector2 = _spot(want, size, bounds, points, taken)
		w.position = top_left + size * 0.5
		taken.append(Rect2(top_left, size))
		add_child(w)
		words.append(w)


## Free paper nearest to `centre`, or `centre` itself (kept inside `bounds`) if there is none.
static func _spot(centre: Vector2, size: Vector2, bounds: Rect2, points: Array, avoid: Array[Rect2]) -> Vector2:
	var p: Vector2 = FreeSpot.nearest_free(centre, size, bounds, points, avoid)
	if p.is_finite():
		return p
	return (centre - size * 0.5).clamp(bounds.position, bounds.end - size)


func _process(delta: float) -> void:
	for w in words:
		Speech.clear_under(w, w.local_bounds().grow(-WORD_SIZE * 0.3), modulate.a)
	if _done or walker == null:
		return
	var p: Vector2 = walker.global_position
	for i in words.size():
		var w: WordNode = words[i]
		var on: bool = w.touches(w.to_local(p), ON_WORD) and not walker.is_walking()
		_stand[i] = _stand[i] + delta if on else 0.0
		w.fill = smoothstep(0.0, 1.0, _stand[i] / STAND_SECONDS)
		if _stand[i] >= STAND_SECONDS:
			_done = true
			chosen.emit(KEYS[i])
			return


func _exit_tree() -> void:
	for w in words:
		WordNode.drop_zone(w.get_instance_id())


func fade_out() -> void:
	_done = true
	sentence.fade_out()
	var t: Tween = create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.6)
	t.tween_callback(queue_free)


## Debug harness: where to stand to say a word (GO or DECLINE).
func word_point(key: String) -> Vector2:
	var i: int = KEYS.find(key)
	return words[i].global_position if i >= 0 and i < words.size() else Vector2.INF
