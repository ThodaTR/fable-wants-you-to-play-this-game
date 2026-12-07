class_name TaskScreen
extends CanvasLayer
## The task (spec 4, 4a, 9): only paper; the thing's name large and hollow, breathing slowly;
## the task sentence under it for SENTENCE_SECONDS, then it fades. Every key and click is
## ignored until the lock is over (Round.pen_ready, counted from the real clock); then "kalem"
## appears small in the corner and a click on it or any key opens writing. Nothing shows the
## remaining time. Closing the window still works (it is not an input event).

signal pen_taken

const NAME_SIZE: int = 120
const SENTENCE_SIZE: int = 30
const SENTENCE_WIDTH: float = 1000.0
const SENTENCE_GAP: float = 120.0
const PEN_SIZE: int = 26
const SENTENCE_SECONDS: float = 8.0
const SENTENCE_FADE: float = 2.0
const BREATH_PERIOD: float = 7.0
const BREATH_SCALE: float = 0.035
const PEN_MARGIN: Vector2 = Vector2(56.0, 44.0)
const PEN_FADE: float = 1.5
## A click this close to the pen's letters counts as a click on it.
const PEN_REACH: float = 24.0

var game_round: Round = null
var _name: WordNode = null
var _sentence: Node2D = null
var _pen: WordNode = null
var _time: float = 0.0
var _taken: bool = false


func setup(the_round: Round) -> void:
	game_round = the_round


func _ready() -> void:
	layer = 10
	var view: Vector2 = get_viewport().get_visible_rect().size
	# Total silence from the moment the task sentence appears until the pen is clicked
	# (spec 3c): what is playing stops; the pen appears without a sound.
	SoundPlayer.hush(true)
	var thing: Thing = LangPack.local(game_round.entry.thing)
	_name = WordNode.new()
	_name.text = thing.name
	_name.font_size = NAME_SIZE
	_name.position = view * 0.5 + Vector2(0.0, -40.0)
	add_child(_name)
	_sentence = Node2D.new()
	var y: float = _name.position.y + SENTENCE_GAP
	for row in Speech.wrap_rows(thing.task, SENTENCE_SIZE, true, SENTENCE_WIDTH):
		var w: WordNode = WordNode.new()
		w.text = row
		w.font_size = SENTENCE_SIZE
		w.italic = true
		w.fill = 1.0
		w.position = Vector2(view.x * 0.5, y)
		_sentence.add_child(w)
		y += SENTENCE_SIZE * Speech.ROW_STEP
	add_child(_sentence)
	var t: Tween = create_tween()
	t.tween_interval(SENTENCE_SECONDS)
	t.tween_property(_sentence, "modulate:a", 0.0, SENTENCE_FADE)


## A task screen that goes away without its pen being clicked (the game closing) lifts the
## silence too; the pen click lifts it in Main before the writing screen opens.
func _exit_tree() -> void:
	SoundPlayer.hush(false)


func _process(delta: float) -> void:
	_time += delta
	_name.scale = Vector2.ONE * (1.0 + BREATH_SCALE * sin(_time * TAU / BREATH_PERIOD))
	if _pen == null and game_round.pen_ready(Time.get_unix_time_from_system()):
		_show_pen()


func _show_pen() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	_pen = WordNode.new()
	_pen.text = LangPack.text("pen")
	_pen.font_size = PEN_SIZE
	_pen.fill = 1.0
	_pen.modulate.a = 0.0
	var size: Vector2 = _pen.local_bounds().size
	_pen.position = view - PEN_MARGIN - size * 0.5
	add_child(_pen)
	create_tween().tween_property(_pen, "modulate:a", 1.0, PEN_FADE)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventMouseButton):
		return
	get_viewport().set_input_as_handled()
	if _pen == null or _taken:
		return
	var key: InputEventKey = event as InputEventKey
	var click: InputEventMouseButton = event as InputEventMouseButton
	var take: bool = key != null and key.pressed and not key.echo
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		take = _pen.touches(_pen.to_local(click.position), PEN_REACH)
	if take:
		_taken = true
		pen_taken.emit.call_deferred()


func pen_visible() -> bool:
	return _pen != null


## Debug harness: the pen's screen position.
func pen_point() -> Vector2:
	return _pen.position if _pen != null else Vector2.INF
