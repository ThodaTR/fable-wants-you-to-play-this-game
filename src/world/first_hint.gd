class_name FirstHint
extends Node2D
## The only usage text in the game (spec 4a): one line under "ben" on the very first launch.
## Fades on the first step; `faded` fires once so the caller can remember it.

signal faded

const TEXT: String = "Tıkla ya da ok tuşlarına bas; birine yürü."
const FONT_SIZE: int = 26
const BELOW: float = 62.0
const FADE_SECONDS: float = 1.4

var _fading: bool = false


func _ready() -> void:
	var w: WordNode = WordNode.new()
	w.text = TEXT
	w.font_size = FONT_SIZE
	w.fill = 1.0
	add_child(w)


func place_under(ben: Vector2) -> void:
	position = ben + Vector2(0.0, BELOW)


## Starts the fade (once). Safe to call every frame.
func fade() -> void:
	if _fading:
		return
	_fading = true
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, FADE_SECONDS)
	tween.tween_callback(_done)


func _done() -> void:
	faded.emit()
	queue_free()
