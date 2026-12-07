class_name SoundPlayer
extends Node
## Plays SoundBank sounds (spec 3c) from a small pool of players. The same sound never plays
## the same variant twice in a row, and every play moves pitch and level a little.
## The silence gate (the task screen) stops what is playing and makes play() do nothing until
## it is lifted. Debug builds keep a log of what played, for self-play and tests.
##
##   SoundPlayer.cue("pen")        # through the game's one player (nothing if there is none)
##   SoundPlayer.hush(true)        # the gate on that player

const POOL: int = 8
## Pitch moves by up to this fraction, level by up to this many dB, either way.
const PITCH_SPREAD: float = 0.06
const LEVEL_SPREAD_DB: float = 2.0
const GATE: String = "silence"

## The game's player (set by the first one to enter the tree).
static var main: SoundPlayer = null

var silenced: bool = false
## Debug builds: {"name", "variant", "t"} per sound played; {"name": "silence", "on", "t"}
## when the gate changes. `t` is seconds since this player was made.
var events: Array[Dictionary] = []
var log_events: bool = OS.is_debug_build()
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _last: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _born: int = Time.get_ticks_msec()


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	for i in POOL:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		_players.append(p)
		add_child(p)


func _enter_tree() -> void:
	if main == null:
		main = self


func _exit_tree() -> void:
	if main == self:
		main = null


static func cue(sound: String) -> void:
	if main != null and is_instance_valid(main):
		main.play(sound)


static func hush(on: bool) -> void:
	if main != null and is_instance_valid(main):
		main.silence(on)


## Plays a variant of `sound`; returns the variant, or -1 when nothing played (gate on,
## unknown name).
func play(sound: String) -> int:
	var count: int = SoundBank.variant_count(sound)
	if silenced or count == 0:
		return -1
	var v: int = _rng.randi_range(0, count - 1)
	if count > 1 and v == int(_last.get(sound, -1)):
		v = (v + 1 + _rng.randi_range(0, count - 2)) % count
	_last[sound] = v
	var p: AudioStreamPlayer = _pick_player()
	p.stream = SoundBank.stream(sound, v)
	p.pitch_scale = 1.0 + _rng.randf_range(-PITCH_SPREAD, PITCH_SPREAD)
	p.volume_db = _rng.randf_range(-LEVEL_SPREAD_DB, LEVEL_SPREAD_DB)
	if p.is_inside_tree():
		p.play()
	_log({"name": sound, "variant": v})
	return v


## The gate: on stops every sound now and keeps play() silent until it is lifted.
func silence(on: bool) -> void:
	if on == silenced:
		return
	silenced = on
	if on:
		for p in _players:
			p.stop()
	_log({"name": GATE, "on": on})


func is_playing() -> bool:
	for p in _players:
		if p.playing:
			return true
	return false


func _pick_player() -> AudioStreamPlayer:
	for i in POOL:
		var p: AudioStreamPlayer = _players[(_next + i) % POOL]
		if not p.playing:
			_next = (_next + i + 1) % POOL
			return p
	var oldest: AudioStreamPlayer = _players[_next] # every one busy: the next in turn is cut
	_next = (_next + 1) % POOL
	return oldest


func _log(e: Dictionary) -> void:
	if not log_events:
		return
	e["t"] = snappedf((Time.get_ticks_msec() - _born) / 1000.0, 0.001)
	events.append(e)
