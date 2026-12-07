class_name Sea
extends Calligram
## Three lines of "deniz" across the bottom of the page, slowly waving. Always hollow.

const LINES_Y: Array[float] = [1430.0, 1500.0, 1570.0]
const STEP: float = 16.0
const FONT_SIZE: int = 44

var width: float = 2560.0
var _time: float = 0.0


static func make(page_width: float) -> Sea:
	var sea: Sea = Sea.new()
	sea.width = page_width
	for i in LINES_Y.size():
		var w: WordNode = WordNode.new()
		w.text = LangPack.text("sea")
		w.font_size = FONT_SIZE
		w.repeat_text = true
		w.position = Vector2(page_width * 0.5, LINES_Y[i])
		sea.add_word(w)
	sea._wave()
	return sea


func _process(delta: float) -> void:
	_time += delta
	_wave()


func _wave() -> void:
	for i in words.size():
		words[i].curve = _wave_curve(_time * 0.9 + i * 1.7)


func _wave_curve(phase: float) -> Curve2D:
	var c: Curve2D = Curve2D.new()
	c.bake_interval = 4.0
	var steps: int = int(width / STEP)
	for i in steps + 1:
		var x: float = -width * 0.5 + i * STEP
		c.add_point(Vector2(x, sin(x / 300.0 * TAU * 0.5 + phase) * 14.0))
	return c
