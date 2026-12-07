class_name DebugArgs
extends RefCounted
## Debug-build-only command-line switches (after `--`). In a release build nothing is read.
## Any switch makes the run a debug run: it never touches the real save. Such a run reads and
## writes only `--data=<dir>` if given, otherwise it keeps everything in memory.
##   --shot=<png>      screenshot after a short delay, then quit
##   --shot-all        zoom out to the whole page      --zoom=<z>    camera zoom
##   --at=<x>,<y>      start "ben" here (page px)      --hour=<h>    fixed clock hour (0..24)
##   --lived=<n>       first n things count as lived   --fill-all    every word filled (look only)
##   --player-line=<t> a lived line <t> for each thing marked by --lived
##   --play=<file>     self-play script (see SelfPlay)  --check-layout  report overlapping letters
##   --glyphs          Turkish glyph sheet around "ben"
##   --data=<dir>      save directory for this debug run
##   --lock=<s>        task screen lock in seconds (release builds always lock 60 s)
##   --check-contrast  print the lowest paper/ink contrast over a day, then quit
##   --export=<dir>    where the sealed notebook is exported (never the real Documents folder)
##   --lang=<code>     language of a new save (skips the language choice); in-memory runs
##                     without it are Turkish
##   --dump-sounds=<dir>  write every sound variant as WAV + sounds.json (measurements), quit

var active: bool = false
var data_dir: String = ""
var shot_path: String = ""
var shot_all: bool = false
var zoom: float = 0.0
var at: Vector2 = Vector2(-1.0, -1.0)
var hour: float = -1.0
var lived: int = 0
var fill_all: bool = false
var player_line: String = ""
var play_script: String = ""
var check_layout: bool = false
var glyphs: bool = false
var lock: float = -1.0
var check_contrast: bool = false
var export_dir: String = ""
var lang: String = ""
var dump_sounds: String = ""


static func from_cmdline() -> DebugArgs:
	var d: DebugArgs = DebugArgs.new()
	if not OS.is_debug_build():
		return d
	for arg in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1) if arg.contains("=") else ""
		match arg.get_slice("=", 0):
			"--shot": d.shot_path = value
			"--shot-all": d.shot_all = true
			"--zoom": d.zoom = value.to_float()
			"--at":
				var xy: PackedStringArray = value.split(",")
				if xy.size() == 2:
					d.at = Vector2(xy[0].to_float(), xy[1].to_float())
			"--hour": d.hour = value.to_float()
			"--lived": d.lived = value.to_int()
			"--fill-all": d.fill_all = true
			"--player-line": d.player_line = arg.substr(arg.find("=") + 1)
			"--play": d.play_script = value
			"--check-layout": d.check_layout = true
			"--glyphs": d.glyphs = true
			"--data": d.data_dir = value
			"--lock": d.lock = maxf(value.to_float(), 0.0)
			"--check-contrast": d.check_contrast = true
			"--export": d.export_dir = value
			"--lang": d.lang = value
			"--dump-sounds": d.dump_sounds = value
			_:
				push_warning("unknown debug switch: %s" % arg)
				continue
		d.active = true
	return d


## The directory the game should use: the real one, or only the debug one.
func save_dir(real: String) -> String:
	return data_dir if active else real


## Where a sealed notebook is exported. A debug run never writes to the real folder: it uses
## --export, else <--data>/export, else nothing ("").
func export_to(real: String) -> String:
	if not active:
		return real
	if export_dir != "":
		return export_dir
	return data_dir.path_join("export") if data_dir != "" else ""


## In-memory changes to the loaded state (never saved by this run unless --data is given).
func apply_state(save: SaveData) -> void:
	if not active:
		return
	var things: Array[Thing] = save.things()
	for i in mini(lived, things.size()):
		save.state.mark_lived(things[i].id)
		if player_line != "":
			save.state.current.add_entry(things[i], player_line, true)
