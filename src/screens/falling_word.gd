class_name FallingWord
extends Node2D
## A banned word leaving the line (spec 4, 8): the ink does not hold, the letters turn
## hollow, then the word falls, tilts and fades in under a second.

const HOLLOW_SECONDS: float = 0.15
const FALL_SECONDS: float = 0.8
const FALL_PX: float = 70.0
const TILT: float = 0.3

var tilt: float = TILT


static func make(word: String, font_size: int, centre: Vector2, tilt_right: bool) -> FallingWord:
	var f: FallingWord = FallingWord.new()
	var w: WordNode = WordNode.new()
	w.text = word
	w.font_size = font_size
	w.fill = 1.0
	f.add_child(w)
	f.position = centre
	f.tilt = TILT if tilt_right else -TILT
	return f


func _ready() -> void:
	var w: WordNode = get_child(0)
	w.fill_to(0.0, HOLLOW_SECONDS)
	var t: Tween = create_tween()
	t.tween_interval(HOLLOW_SECONDS)
	t.tween_property(self, "position:y", position.y + FALL_PX, FALL_SECONDS).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.parallel().tween_property(self, "rotation", tilt, FALL_SECONDS)
	t.parallel().tween_property(self, "modulate:a", 0.0, FALL_SECONDS).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void: SoundPlayer.cue("fall")) # silent fall, one tick where it lands (spec 3c)
	t.tween_callback(queue_free)
