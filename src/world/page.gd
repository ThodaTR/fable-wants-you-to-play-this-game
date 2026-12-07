class_name Page
extends Node2D
## The town page (spec 3, 3a, 3b): builds the town, follows "ben" and applies the rules of
## hollow and filled words. The round is drawn by RoundView; Main owns save, round and clock
## and calls setup() before adding the page (run alone, the page makes its own).

const REAL_SAVE_DIR: String = "user://"
## "ben" must stand still this long inside a filled word before its lines appear.
const STILL_FOR_LINES: float = 0.6
const SLOW_INSIDE: float = 0.5
const SHOT_DELAY: float = 1.5
## Strangers from a dropped notebook walk in at this speed (px/s).
const WALK_IN_SPEED: float = 260.0
## "aralanma" plays at most this often, however many words start to part.
const PART_SOUND_GAP: float = 0.35

@onready var walker: Walker = $Walker
@onready var camera: Camera2D = $Walker/Camera

var save: SaveData = null
var game_round: Round = null
var ending: Ending = null
var round_view: RoundView = null
var town: TownLayout = null
var lines: ThingLines = null
var hint: FirstHint = null
## The filled calligram "ben" is standing in, if any.
var inside: Calligram = null

var _debug: DebugArgs = null
var _since_part: float = PART_SOUND_GAP


func setup(the_save: SaveData, debug: DebugArgs, the_round: Round, the_ending: Ending = null) -> void:
	save = the_save
	_debug = debug
	game_round = the_round
	ending = the_ending


func _ready() -> void:
	if save == null:
		_debug = DebugArgs.from_cmdline()
		save = SaveData.open(_debug.save_dir(REAL_SAVE_DIR))
		_debug.apply_state(save)
		game_round = Round.new(save.state)
		var clock: ClockPalette = ClockPalette.new()
		clock.hour_override = _debug.hour
		add_child(clock)
	town = TownLayout.new()
	town.build(self, save, game_round)
	walker.page_rect = Rect2(Vector2.ZERO, TownLayout.PAGE_SIZE)
	walker.global_position = town.start
	walker.total = town.calligrams.size()
	walker.lived_count = save.lived_count(_town_things())
	walker.stepped.connect(_on_stepped)
	camera.limit_right = int(TownLayout.PAGE_SIZE.x)
	camera.limit_bottom = int(TownLayout.PAGE_SIZE.y)
	lines = ThingLines.new()
	add_child(lines)
	round_view = RoundView.new()
	round_view.setup(self, game_round)
	round_view.ending = ending
	add_child(round_view)
	if not save.hint_seen:
		hint = FirstHint.new()
		hint.z_index = Stranger.Z_SAID
		add_child(hint)
		hint.place_under(walker.global_position)
	move_child(walker, -1) # "ben" is drawn over everything else


func _process(delta: float) -> void:
	var p: Vector2 = walker.global_position
	var parting: bool = false
	for c in town.all_groups():
		# strangers part too, without a sound: they have no voice (spec 3c)
		var started: bool = c.update_parting(p, delta)
		parting = parting or (started and not (c is Stranger))
	_since_part += delta
	if parting and _since_part >= PART_SOUND_GAP:
		_since_part = 0.0
		SoundPlayer.cue("part") # a hollow word starts to part around "ben" (spec 3c)
	inside = null
	for c in town.calligrams:
		if c.is_filled() and c.touches(p):
			inside = c
			break
	walker.speed_scale = SLOW_INSIDE if inside != null else 1.0
	# During a round filled calligrams keep their lines to themselves.
	var quiet: bool = game_round.phase != Round.Phase.IDLE
	if quiet or inside == null or inside.thing.id != lines.thing_id:
		lines.hide_lines()
	if not quiet and inside != null and walker.still_seconds >= STILL_FOR_LINES and not (lines.is_showing() and lines.thing_id == inside.thing.id):
		var written: Array[Entry] = save.lines_for(inside.thing.id)
		if not written.is_empty():
			lines.show_lines(inside.thing.id, written, p, view_rect())


## The part of the page currently on screen.
func view_rect() -> Rect2:
	var size: Vector2 = get_viewport_rect().size / camera.zoom
	return Rect2(camera.get_screen_center_position() - size * 0.5, size)


func _town_things() -> Array[Thing]:
	var out: Array[Thing] = []
	for c in town.calligrams:
		out.append(c.thing)
	return out


## A thing was lived: its calligram fills, "ben" fills a little, the round is cleared.
func on_lived(thing_id: String, seconds: float) -> void:
	var c: Calligram = town.calligram_for(thing_id)
	if c != null:
		c.set_lived(true, seconds)
	walker.grow_ink(save.lived_count(_town_things()), seconds)
	SoundPlayer.cue("fill") # the thing and "ben" fill together: one breath (spec 3c)
	round_view.finish(thing_id)


## The thing added today appears hollow on free paper (spec 6a).
func show_added(thing: Thing) -> Calligram:
	var c: Calligram = town.add_thing(self, thing, false)
	if c != null:
		move_child(walker, -1)
	return c


## After a notebook was dropped in: every stranger the round now offers who is not on the page
## walks in from the nearest page edge; a stranger whose entry is now someone else's walks
## off and the new one walks in to its place. New things get their calligrams first.
## Strangers that walked in with a dropped notebook (debug harness targets).
var walked_in: Array[Stranger] = []


func welcome_strangers() -> int:
	for thing in save.things():
		if town.calligram_for(thing.id) == null:
			town.add_thing(self, thing, save.state.has_lived(thing.id))
	var shown: Dictionary = {}
	for s in town.strangers:
		shown[s.home] = s
	var arrived: int = 0
	for d in game_round.strangers():
		var old: Stranger = shown.get(d["home"])
		if old != null and (old.known or old.entry == d["entry"]):
			continue
		var target: Vector2 = Vector2.INF
		# The newcomer waits, unseen, until the one it replaces has left: two strangers on
		# the same spot would print over each other.
		var wait: float = 0.0
		if old != null:
			target = old.position
			town.strangers.erase(old)
			wait = _walk_off(old)
		var s: Stranger = null
		if target.is_finite():
			s = Stranger.make(d["entry"], d["home"], d["known"])
			s.position = target
			add_child(s)
			town.strangers.append(s)
		else:
			s = town.add_stranger(self, d, [walker.word_rect().grow(60.0)])
		if s == null:
			continue
		target = s.position
		s.position = TownLayout.edge_point(target)
		var t: Tween = s.create_tween()
		if wait > 0.0:
			s.modulate.a = 0.0
			t.tween_interval(wait)
			t.tween_callback(func() -> void: s.modulate.a = 1.0)
		t.tween_property(s, "position", target, s.position.distance_to(target) / WALK_IN_SPEED)
		walked_in.append(s)
		arrived += 1
	move_child(walker, -1)
	return arrived


## Walks a stranger off the nearest page edge and frees it; returns the seconds it takes.
func _walk_off(s: Stranger) -> float:
	var to: Vector2 = TownLayout.edge_point(s.position)
	var seconds: float = s.position.distance_to(to) / WALK_IN_SPEED
	var t: Tween = s.create_tween()
	t.tween_property(s, "position", to, seconds)
	t.tween_callback(s.queue_free)
	return seconds


func _on_stepped() -> void:
	if hint != null:
		save.mark_hint_seen()
		hint.fade()
		hint = null


# --- Debug (debug builds only; see DebugArgs) ---

func start_debug(main: Main) -> void:
	if _debug.at.x >= 0.0:
		debug_teleport(_debug.at)
	if _debug.shot_all:
		camera.zoom = Vector2(0.5, 0.5)
	elif _debug.zoom > 0.0:
		camera.zoom = Vector2.ONE * _debug.zoom
	if _debug.fill_all:
		for c in town.all_groups():
			for w in c.words:
				w.fill = 1.0
	if _debug.glyphs:
		DebugTools.add_glyph_sheet(self, walker.global_position)
	if _debug.check_layout:
		DebugTools.report_overlaps(town.all_groups())
	if _debug.play_script != "":
		SelfPlay.start(main, _debug.play_script) # once: it may have begun at the language choice
	elif _debug.shot_path != "":
		DebugTools.shot_and_quit(self, _debug.shot_path, SHOT_DELAY)


func debug_teleport(p: Vector2) -> void:
	walker.global_position = p
	if hint != null:
		hint.place_under(p)
	camera.reset_smoothing()


func debug_state() -> Dictionary:
	var parted: int = 0
	for c in town.all_groups():
		for w in c.words:
			if w.part_amount > 0.0:
				parted += 1
	return {
		"pos": [snappedf(walker.global_position.x, 0.1), snappedf(walker.global_position.y, 0.1)],
		"speed_scale": walker.speed_scale,
		"still": snappedf(walker.still_seconds, 0.01),
		"inside": inside.thing.name if inside != null else "",
		"lines_alpha": snappedf(lines.modulate.a, 0.01),
		"hint": is_instance_valid(hint),
		"hint_seen": save.hint_seen,
		"parted_words": parted,
		"view": [view_rect().position.x, view_rect().position.y],
	}.merged(round_view.debug_state())
