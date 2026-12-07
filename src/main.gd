class_name Main
extends Node
## The one scene tree (spec 9): the page (town), the task screen and the writing screen, and
## the end of the day (spec 6a): the returned question, sleep, and on the next launch the
## owner's name, the seal and the export. Owns the save, the round, the ending and the clock.
## The page stops processing while a screen is up.

const REAL_SAVE_DIR: String = "user://"
const EXPORT_FOLDER: String = "IlkKez"
const PAGE_SCENE: PackedScene = preload("res://scenes/page.tscn")
## The calligram fills, and "ben" a little, over this long when the page comes back.
const FILL_SECONDS: float = 2.0
## The end of the day, in seconds.
const QUESTION_PAUSE: float = 2.6
const AFTER_ADDED: float = 1.8
const LIE_SECONDS: float = 1.4
## Sleep: "Son bir şey kaldı: uyu." at normal size, then (once it has faded) the zoom-out.
const SLEEP_SAY: float = 3.2
const SLEEP_FADE: float = 0.5
const SLEEP_ZOOM_SECONDS: float = 2.4
const SLEEP_AFTER_ZOOM: float = 0.8
const NOTEBOOK_BEFORE_NIGHT: float = 3.0
const NIGHT_HOUR: float = 23.5
const AFTER_NIGHT: float = 1.5
const SLEEP_ZOOM: float = 0.5

var debug: DebugArgs = null
var save: SaveData = null
var game_round: Round = null
var ending: Ending = null
var clock: ClockPalette = null
var page: Page = null
var task_screen: TaskScreen = null
var writing: WritingScreen = null
var question: WritingScreen = null
var notebook_view: NotebookView = null
var message: MessageScreen = null
var language: LanguageScreen = null
var exporter: Exporter = null
var sound: SoundPlayer = null
## What the end of the day is doing now (debug_state): "", "asked", "named", "sleeping",
## "notebook", "naming", "exported".
var end_step: String = ""
var exported: PackedStringArray = PackedStringArray()


func _ready() -> void:
	debug = DebugArgs.from_cmdline()
	if debug.dump_sounds != "":
		var err: Error = SoundDump.dump(debug.dump_sounds)
		print("SOUNDS %s %s" % [debug.dump_sounds, error_string(err)])
		get_tree().quit(0 if err == OK else 1)
		return
	sound = SoundPlayer.new()
	add_child(sound)
	if debug.check_contrast:
		var low: Array = ClockPalette.lowest_contrast()
		print("CONTRAST lowest %.2f at %.2f h (minimum %.1f)" % [low[0], low[1], ClockPalette.MIN_CONTRAST])
		get_tree().quit()
		return
	save = SaveData.open(debug.save_dir(REAL_SAVE_DIR))
	clock = ClockPalette.new()
	clock.hour_override = debug.hour
	add_child(clock)
	if debug.lang != "" and (save.lang == "" or save.dir == ""):
		if not save.choose_lang(debug.lang):
			push_warning("no language pack '%s'" % debug.lang)
	elif debug.lang != "" and debug.lang != save.lang:
		push_warning("--lang=%s ignored: this save is in '%s'" % [debug.lang, save.lang])
	if save.lang == "":
		_choose_language()
		return
	_start()


## The first launch (spec 9a): the language, then the town in it.
func _choose_language() -> void:
	# No language yet: every pack's name for the game (the project name, spec 9a).
	get_window().title = String(ProjectSettings.get_setting("application/config/name"))
	language = LanguageScreen.new()
	language.chosen.connect(func(code: String) -> void:
		save.choose_lang(code)
		language.queue_free()
		language = null
		_start())
	add_child(language)
	if debug.play_script != "":
		SelfPlay.start(self, debug.play_script)


func _start() -> void:
	get_window().title = LangPack.text("title")
	debug.apply_state(save)
	ending = Ending.new(save.state)
	ending.load_dict(save.ending)
	game_round = Round.new(save.state)
	game_round.own_books = ending.own
	if debug.lock >= 0.0:
		game_round.lock_seconds = debug.lock
	game_round.load_dict(save.town)
	game_round.new_day(save.state.current.id)
	exporter = Exporter.new()
	add_child(exporter)
	page = PAGE_SCENE.instantiate()
	page.setup(save, debug, game_round, ending)
	add_child(page)
	page.round_view.going.connect(_on_going)
	page.round_view.changed.connect(_save)
	page.round_view.tired.connect(_on_tired)
	get_window().files_dropped.connect(_on_files_dropped)
	if ending.is_asleep():
		if ending.should_seal():
			_open_naming()
		else:
			_new_day()
	elif game_round.phase == Round.Phase.AWAY or game_round.phase == Round.Phase.WRITE:
		_open_task()
	if debug.active:
		page.start_debug(self)


# --- The loop ---

func _on_going() -> void:
	game_round.go(Time.get_unix_time_from_system())
	_save() # before the screen changes: a closed window must not lose the task
	_open_task()


func _open_task() -> void:
	_hide_page()
	task_screen = TaskScreen.new()
	task_screen.setup(game_round)
	task_screen.pen_taken.connect(_open_writing)
	add_child(task_screen)


func _open_writing() -> void:
	if not game_round.open_pen(Time.get_unix_time_from_system()):
		return
	_save() # the lock may have restarted on a clock that went back
	task_screen.queue_free()
	task_screen = null
	SoundPlayer.hush(false) # the task screen's silence ends with the pen (spec 3c)
	SoundPlayer.cue("page")
	writing = WritingScreen.new()
	writing.setup(game_round.entry)
	writing.written.connect(_on_written)
	add_child(writing)


func _on_written(text: String) -> void:
	var thing_id: String = game_round.entry.thing.id
	if game_round.written(text) == null:
		return
	_save()
	writing.queue_free()
	writing = null
	_show_page()
	SoundPlayer.cue("page")
	page.on_lived(thing_id, FILL_SECONDS)


# --- The end of the day (spec 6a) ---

## "yoruldum" was said to a tanıdık: it asks the question back.
func _on_tired(to: Stranger) -> void:
	end_step = "asked"
	page.walker.stop()
	page.round_view.say_as(to, LangPack.text("returned"), QUESTION_PAUSE + 1.0)
	_after(QUESTION_PAUSE, func() -> void:
		_ask(LangPack.text("returned"), Thing.MAX_TASK, func(sentence: String) -> void: _on_sentence(to, sentence)))


func _on_sentence(to: Stranger, sentence: String) -> void:
	if not Ending.has_letter(sentence): # empty, or only punctuation and digits
		page.round_view.say_as(to, LangPack.text("never_mind"), 2.0)
		_after(AFTER_ADDED, func() -> void: _go_to_sleep(to))
		return
	_ask(LangPack.text("name_question"), Thing.MAX_NAME, func(typed: String) -> void: _on_name(to, sentence, typed))


func _on_name(to: Stranger, sentence: String, typed: String) -> void:
	end_step = "named"
	var thing: Thing = ending.build_thing(sentence, typed)
	if thing == null:
		page.round_view.say_as(to, LangPack.text("never_mind"), 2.0)
	else:
		ending.add_thing(thing)
		page.show_added(thing)
		_save()
	_after(AFTER_ADDED, func() -> void: _go_to_sleep(to))


## The last task: sleep. "ben" lies down, the day is saved as over, then the notebook.
func _go_to_sleep(to: Stranger) -> void:
	end_step = "sleeping"
	page.round_view.say_as(to, LangPack.text("sleep_say"), SLEEP_SAY)
	page.walker.lie_down(LIE_SECONDS)
	ending.sleep()
	_save()
	_after(SLEEP_SAY + SLEEP_FADE, func() -> void:
		page.camera.create_tween().tween_property(page.camera, "zoom", Vector2.ONE * SLEEP_ZOOM, SLEEP_ZOOM_SECONDS) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_after(SLEEP_ZOOM_SECONDS + SLEEP_AFTER_ZOOM, _show_notebook))


func _show_notebook() -> void:
	end_step = "notebook"
	_hide_page()
	SoundPlayer.cue("page")
	notebook_view = NotebookView.new()
	notebook_view.setup(save.state.current)
	add_child(notebook_view)
	_after(NOTEBOOK_BEFORE_NIGHT, func() -> void:
		clock.hour_override = NIGHT_HOUR
		clock.refresh()
		_after(ClockPalette.BLEND_SECONDS + AFTER_NIGHT, _close))


## The game closes itself, only once the save is on disk.
func _close() -> void:
	var err: Error = _save()
	if err != OK:
		push_error("not closing: the day could not be saved (%s)" % error_string(err))
		return
	get_tree().call_group(SelfPlay.GROUP, "stop") # debug only: no group member in play
	get_tree().quit()


# --- The next launch: name, seal, export, new day ---

func _open_naming() -> void:
	end_step = "naming"
	_ask(LangPack.text("whose"), Notebook.MAX_AUTHOR, _on_owner)


func _on_owner(typed: String) -> void:
	var owner: String = ending.seal(typed)
	_save()
	SoundPlayer.cue("fill") # the notebook is sealed (spec 3c)
	var dir: String = debug.export_to(OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS).path_join(EXPORT_FOLDER))
	var where: String = dir
	if dir != "":
		var existing: PackedStringArray = DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray()
		var today: String = Time.get_date_string_from_system()
		var names: PackedStringArray = Ending.export_names(owner, Ending.day_of(save.state.current, today), existing)
		_hide_page()
		exported = await exporter.export_day(save.state.current, game_round, ending.added_id, dir, names)
		if exported.is_empty():
			push_error("export failed: %s" % dir)
	end_step = "exported"
	_hide_page()
	message = MessageScreen.new()
	var shown: String = ProjectSettings.globalize_path(where) if where != "" else "-"
	if OS.get_name() == "Windows":
		shown = shown.replace("/", "\\")
	message.setup(Ending.here_lines(shown))
	message.dismissed.connect(_on_message_dismissed)
	add_child(message)


func _on_message_dismissed() -> void:
	message.queue_free()
	message = null
	_new_day()


## A new notebook in the same town; lived words stay filled.
func _new_day() -> void:
	ending.start_new_day()
	game_round.new_day(save.state.current.id)
	_save()
	end_step = ""
	_show_page()


# --- Dropping a notebook on the window (spec 6a "Defter almak") ---

func _on_files_dropped(files: PackedStringArray) -> void:
	if not page.visible or game_round.phase != Round.Phase.IDLE or end_step != "":
		return
	for path in files:
		var verdict: String = ending.import_file(path)
		print("IMPORT %s -> %s" % [path.get_file(), verdict])
		if verdict == Ending.ACCEPTED:
			_save()
			page.welcome_strangers()
		else:
			page.round_view.announce(Ending.verdict_text(verdict), 4.0)


# --- Helpers ---

## A question on the writing screen; `answer` gets the text ("" allowed).
func _ask(prompt: String, limit: int, answer: Callable) -> void:
	_hide_page()
	question = WritingScreen.new()
	question.setup_question(prompt, limit)
	question.written.connect(func(text: String) -> void:
		question.queue_free()
		question = null
		_show_page()
		answer.call(text)
		# back to the town (the next question makes its own sound; the owner's name leads to
		# the seal and the message, not the town)
		if question == null and end_step != "naming":
			SoundPlayer.cue("page"))
	SoundPlayer.cue("page")
	add_child(question)


func _hide_page() -> void:
	page.process_mode = Node.PROCESS_MODE_DISABLED
	page.visible = false


func _show_page() -> void:
	page.visible = true
	page.process_mode = Node.PROCESS_MODE_INHERIT


func _after(seconds: float, cb: Callable) -> void:
	get_tree().create_timer(seconds).timeout.connect(cb)


func _save() -> Error:
	return save.save_all(game_round.to_dict(), ending.to_dict())


# --- Debug harness ---

func debug_state() -> Dictionary:
	if page == null:
		return {"screen": "language" if language != null else "", "langs": language.debug_points() if language != null else {},
				"lang": save.lang if save != null else "", "title": get_window().title}
	var d: Dictionary = page.debug_state()
	d["lang"] = save.lang
	d["title"] = get_window().title
	d["phase"] = Round.Phase.keys()[game_round.phase]
	var screen: String = "page"
	if task_screen != null:
		screen = "task"
	elif writing != null:
		screen = "write"
	elif question != null:
		screen = "question"
	elif notebook_view != null:
		screen = "notebook"
	elif message != null:
		screen = "message"
	d["screen"] = screen
	d["end"] = end_step
	d["stage"] = "asleep" if ending.is_asleep() else "day"
	d["lived_today"] = Ending.lived_today(save.state)
	d["can_tire"] = ending.can_say_tired(game_round)
	d["added"] = ending.added_id
	d["exported"] = Array(exported)
	d["library"] = save.state.library.size()
	d["thing"] = game_round.entry.thing.name if game_round.entry != null else ""
	d["guesses"] = game_round.guesses
	d["right"] = game_round.last_guess_right
	d["known"] = game_round.known.size()
	d["lived"] = save.state.lived_ids.size()
	d["entries"] = save.state.current.entries.size()
	d["pen"] = task_screen != null and task_screen.pen_visible()
	d["silence"] = sound != null and sound.silenced
	d["sound_events"] = sound.events.size() if sound != null else 0
	d["since_task"] = snappedf(Time.get_unix_time_from_system() - game_round.task_started, 0.1) if game_round.task_started >= 0.0 else -1.0
	if writing != null:
		d.merge(writing.debug_state())
	if question != null:
		d.merge(question.debug_state())
	return d
