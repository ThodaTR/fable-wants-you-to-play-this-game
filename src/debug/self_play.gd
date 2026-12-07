class_name SelfPlay
extends Node
## Debug-only self-play: reads a script and feeds synthetic input through
## Input.parse_input_event, printing state and taking screenshots on the way.
## One command per line ('#' starts a comment):
##   wait <s> | press <key> | release <key> | tap <key> <s> | click <sx> <sy> (screen px)
##   clickpage <x> <y> (page px) | goto <x> <y> or goto <target> | shot <png> | log <label> | quit
##   walk <target> [timeout]  really walk to a RoundView.debug_targets() name or to x,y
##   until <key> <value> [timeout]  wait until debug_state()[key] reads <value>
##   type <text>  type characters, "_" for a space (unicode key events) | pen  click the pen on the task screen
##   drop <path>  drop a file on the window | exported <i> <png>  copy the i-th exported file
##   lang <code>  click a language's name on the first-launch screen
##   sounds <label>  print the sound events (SoundPlayer.events) since the last `sounds`
## Keys: left right up down w a s d enter space escape backspace.

const KEYS: Dictionary = {
	"left": KEY_LEFT, "right": KEY_RIGHT, "up": KEY_UP, "down": KEY_DOWN,
	"w": KEY_W, "a": KEY_A, "s": KEY_S, "d": KEY_D,
	"enter": KEY_ENTER, "space": KEY_SPACE, "escape": KEY_ESCAPE, "backspace": KEY_BACKSPACE,
}
const TYPE_GAP: float = 0.06

## Emitted every frame. The script awaits only this signal (never the tree's timers or
## frames), so `stop()` can run a waiting script to its end at once: a call still suspended
## when the game quits itself crashes Godot 4.4.1 on exit.
signal tick(delta: float)

const GROUP: StringName = &"self_play"

var main: Main = null
var script_path: String = ""
var _stopped: bool = false
var _sounds_seen: int = 0


## Starts the script once per run (under `main`, so it lives through the language choice).
static func start(main_node: Main, path: String) -> void:
	if not main_node.get_tree().get_nodes_in_group(GROUP).is_empty():
		return
	var sp: SelfPlay = SelfPlay.new()
	sp.main = main_node
	sp.script_path = path
	main_node.add_child(sp)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(GROUP)
	_run.call_deferred()


## The game is closing itself: end every wait now and run no more commands.
func stop() -> void:
	if _stopped:
		return
	_stopped = true
	print("SELFPLAY stopped: the game closed itself")
	for i in 64:
		tick.emit(INF)


func _process(delta: float) -> void:
	tick.emit(delta)


func _sleep(seconds: float) -> void:
	var left: float = seconds
	while left > 0.0:
		left -= await tick


func _run() -> void:
	var f: FileAccess = FileAccess.open(script_path, FileAccess.READ)
	if f == null:
		push_error("self-play: cannot open %s" % script_path)
		get_tree().quit(1)
		return
	var lines: PackedStringArray = f.get_as_text().split("\n")
	f.close()
	f = null
	# Let the page settle (fonts, first frames) before the first command.
	await _sleep(0.5)
	for raw in lines:
		if _stopped:
			return
		var line: String = raw.get_slice("#", 0).strip_edges()
		if line == "":
			continue
		var a: PackedStringArray = line.split(" ", false)
		match a[0]:
			"wait":
				await _sleep(a[1].to_float())
			"press":
				_key(a[1], true)
			"release":
				_key(a[1], false)
			"tap":
				_key(a[1], true)
				await _sleep(a[2].to_float())
				_key(a[1], false)
			"click":
				_click(Vector2(a[1].to_float(), a[2].to_float()))
			"clickpage":
				var page_point: Vector2 = Vector2(a[1].to_float(), a[2].to_float())
				_click(get_viewport().get_canvas_transform() * page_point)
			"goto":
				if a.size() == 2: # a RoundView.debug_targets() name
					var to: Vector2 = main.page.round_view.debug_targets().get(a[1], Vector2.INF)
					if to.is_finite():
						main.page.debug_teleport(to)
				else:
					main.page.debug_teleport(Vector2(a[1].to_float(), a[2].to_float()))
			"walk":
				await _walk(a[1], a[2].to_float() if a.size() > 2 else 30.0)
			"until":
				await _until(a[1], a[2], a[3].to_float() if a.size() > 3 else 30.0)
			"type":
				await _type(line.substr(5).replace("_", " "))
			"lang": # lang <code>: click that language's name on the first-launch screen
				if main.language != null:
					var xy: Variant = main.language.debug_points().get(a[1])
					if xy != null:
						_click(Vector2(xy[0], xy[1]))
			"sounds":
				var ev: Array = main.sound.events.slice(_sounds_seen) if main.sound != null else []
				_sounds_seen += ev.size()
				print("SELFPLAY sounds %s %s" % [a[1] if a.size() > 1 else "-", JSON.stringify(ev)])
			"pen":
				if main.task_screen != null:
					_click(main.task_screen.pen_point())
			"drop": # a file dropped on the window (same path as files_dropped)
				main._on_files_dropped(PackedStringArray([line.substr(5).strip_edges()]))
			"copy": # copy <from> <to>: keep an exported file for review
				var err: Error = DirAccess.copy_absolute(a[1], a[2])
				print("SELFPLAY copy %s %s" % [a[2], error_string(err)])
			"exported": # exported <index> <to>: copy the n-th exported file
				var files: PackedStringArray = main.exported
				var i: int = a[1].to_int()
				var err2: Error = DirAccess.copy_absolute(files[i], a[2]) if i < files.size() else ERR_DOES_NOT_EXIST
				print("SELFPLAY exported %d -> %s %s" % [i, a[2], error_string(err2)])
			"shot":
				await _shot(line.substr(5).strip_edges())
			"log":
				print("SELFPLAY %s %s" % [a[1] if a.size() > 1 else "-", JSON.stringify(main.debug_state())])
			"close": # the game's own close (save, then quit) while this script still waits
				main._close()
			"quit":
				break
			_:
				push_warning("self-play: unknown command '%s'" % line)
	get_tree().quit()


func _walk(target: String, timeout: float) -> void:
	var p: Vector2 = Vector2.INF
	if target.contains(","):
		p = Vector2(target.get_slice(",", 0).to_float(), target.get_slice(",", 1).to_float())
	else:
		var targets: Dictionary = main.page.round_view.debug_targets()
		p = targets.get(target, Vector2.INF)
	if not p.is_finite():
		print("SELFPLAY walk %s: no such target" % target)
		return
	main.page.walker.debug_walk_to(p)
	var left: float = timeout
	while main.page.walker.has_target() and left > 0.0:
		left -= await tick
	if not _stopped:
		print("SELFPLAY walk %s -> %s (%s)" % [target, p, "arrived" if not main.page.walker.has_target() else "timeout"])


func _until(key: String, value: String, timeout: float) -> void:
	var left: float = timeout
	while str(main.debug_state().get(key, "")) != value and left > 0.0:
		left -= await tick
	if not _stopped:
		print("SELFPLAY until %s=%s %s" % [key, value, "ok" if left > 0.0 else "TIMEOUT"])


func _type(text: String) -> void:
	for i in text.length():
		for down in [true, false]:
			var e: InputEventKey = InputEventKey.new()
			e.unicode = text.unicode_at(i)
			e.pressed = down
			Input.parse_input_event(e)
		await _sleep(TYPE_GAP)


func _key(name: String, down: bool) -> void:
	if not KEYS.has(name):
		push_warning("self-play: unknown key %s" % name)
		return
	var e: InputEventKey = InputEventKey.new()
	e.keycode = KEYS[name]
	e.physical_keycode = KEYS[name]
	e.pressed = down
	Input.parse_input_event(e)


func _click(screen: Vector2) -> void:
	for down in [true, false]:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = screen
		e.global_position = screen
		e.pressed = down
		Input.parse_input_event(e)


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var err: Error = get_viewport().get_texture().get_image().save_png(path)
	print("SELFPLAY shot %s %s" % [path, error_string(err)])
