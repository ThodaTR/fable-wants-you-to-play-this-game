extends RefCounted
## Round (src/game/round.gd): expectations come from spec.md sections 4, 4a, 6 and 9.

const SEED: String = "res://data/tohum.defter"
const START: float = 1700000000.0
const TMP: String = "user://test-tmp/round"

# --- helpers ---

func _seed_state() -> PlayerState:
	var ps: PlayerState = PlayerState.new()
	var nb: Notebook = Notebook.load(SEED)
	if nb != null:
		ps.library.append(nb)
	return ps


## n things "kuş00".."kuşNN" in one notebook (real Thing/Notebook objects).
func _synth_state(n: int) -> PlayerState:
	var ps: PlayerState = PlayerState.new()
	var nb: Notebook = Notebook.new()
	nb.id = "aaaaaaaaaaaaaaaa"
	for i in n:
		nb.add_entry(Thing.create("kuş%02d" % i, "Görev %d." % i, PackedStringArray()), "Satır %d" % i, false)
	ps.library.append(nb)
	return ps


func _to_guess(r: Round, h: String) -> void:
	r.touch(h)
	r.asked()
	r.listened()


func _to_task(r: Round, h: String, right: bool = true) -> void:
	_to_guess(r, h)
	r.guess(r.entry.thing.id if right else "başka-şey")


func _to_away(r: Round, h: String) -> void:
	_to_task(r, h)
	r.go(START)


func _to_write(r: Round, h: String) -> void:
	_to_away(r, h)
	r.open_pen(START + 60.0)


func _tuples(r: Round) -> Array:
	var out: Array = []
	for s in r.strangers():
		out.append([s["home"], s["thing_id"], s["known"]])
	return out


func _homes(r: Round) -> Array:
	var out: Array = []
	for s in r.strangers():
		out.append(s["home"])
	return out


func _rm_dir(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	for sub in DirAccess.get_directories_at(dir):
		_rm_dir(dir.path_join(sub))
	DirAccess.remove_absolute(dir)


func _rt(d: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(d))


# --- suite ---

func run(t) -> void:
	t.ok("seed notebook loads", Notebook.load(SEED) != null)
	_strangers(t)
	_touch(t)
	_guess(t)
	_decline(t)
	_lock(t)
	_written(t)
	_save_load(t)
	_hostile(t)


func _strangers(t) -> void:
	var ps: PlayerState = _seed_state()
	var r: Round = Round.new(ps)
	var s: Array[Dictionary] = r.strangers()
	t.eq("seed: one stranger per entry", 12, s.size())
	var seen: Dictionary = {}
	var any_known: bool = false
	var wrong_entry: bool = false
	for x in s:
		seen[x["thing_id"]] = true
		if x["known"]:
			any_known = true
		t.eq("seed: stranger stands at its thing: " + x["home"], x["home"], x["thing_id"])
		var en: Entry = x["entry"]
		if en == null or en.thing.id != x["thing_id"]:
			wrong_entry = true
	t.ok("seed: nobody known at start", not any_known)
	t.ok("seed: entry matches thing id", not wrong_entry)
	t.eq("seed: all things distinct", 12, seen.size())
	t.eq("seed: known dict empty", 0, r.known.size())
	t.eq("seed: starts idle", Round.Phase.IDLE, r.phase)
	t.eq("seed: home empty", "", r.home)
	t.ok("seed: entry null", r.entry == null)
	t.eq("seed: task_started -1", -1.0, r.task_started)

	# touching makes known; list stays 12, known first
	t.eq("touch ekmek asks", "ask", r.touch("ekmek"))
	var s2: Array[Dictionary] = r.strangers()
	t.eq("after touch: still 12", 12, s2.size())
	t.eq("after touch: known stranger first", "ekmek", s2[0]["home"])
	t.ok("after touch: first is known", s2[0]["known"])
	var known_count: int = 0
	for x in s2:
		if x["known"]:
			known_count += 1
	t.eq("after touch: exactly one known", 1, known_count)

	# lived things and things in the current notebook are not strangers
	var ps2: PlayerState = _seed_state()
	ps2.mark_lived("ekmek")
	ps2.current.add_entry(Thing.create("Su", "", PackedStringArray()), "", false)
	var ids2: Array = []
	for x in Round.new(ps2).strangers():
		ids2.append(x["thing_id"])
	t.eq("lived + current excluded: 10 left", 10, ids2.size())
	t.ok("lived ekmek not a stranger", not ids2.has("ekmek"))
	t.ok("current su not a stranger", not ids2.has("su"))

	# at most 16
	for n: int in [0, 1, 15, 16, 17, 20, 40]:
		var rs: Round = Round.new(_synth_state(n))
		t.eq("cap: %d things -> %d strangers" % [n, mini(n, 16)], mini(n, 16), rs.strangers().size())
	t.eq("MAX_STRANGERS is 16", 16, Round.MAX_STRANGERS)
	var r20: Round = Round.new(_synth_state(20))
	var nobody_known: bool = true
	for x in r20.strangers():
		if x["known"]:
			nobody_known = false
	t.ok("cap: none known at start (20 things)", nobody_known)
	var homes_a: Array = _homes(r20)
	var homes_b: Array = _homes(Round.new(_synth_state(20)))
	t.eq("layout stable across two launches", homes_a, homes_b)
	t.eq("20 things: homes distinct", 16, _unique(homes_a).size())
	# a known stranger always shows, even if it stood beyond the first 16
	t.eq("touch the 19th", "ask", r20.touch("kuş18"))
	var s20: Array[Dictionary] = r20.strangers()
	t.eq("known beyond 16 still capped at 16", 16, s20.size())
	t.eq("known beyond 16 listed first", "kuş18", s20[0]["home"])
	t.ok("known beyond 16 flagged known", s20[0]["known"])
	# lived ones drop out and later ones take their place
	var ps20: PlayerState = _synth_state(20)
	for i in 4:
		ps20.mark_lived("kuş%02d" % i)
	var after: Array = _homes(Round.new(ps20))
	t.eq("20 minus 4 lived is still 16", 16, after.size())
	var has_lived: bool = false
	for h in after:
		if ps20.has_lived(h):
			has_lived = true
	t.ok("lived never shown (20 things)", not has_lived)


func _unique(a: Array) -> Dictionary:
	var d: Dictionary = {}
	for x in a:
		d[x] = true
	return d


func _check_busy(t, r: Round, label: String) -> void:
	var ph: int = r.phase
	var h: String = r.home
	var kn: int = r.known.size()
	t.eq(label + ": other stranger does not answer", "", r.touch("su"))
	t.eq(label + ": another does not answer", "", r.touch("kabuk"))
	t.eq(label + ": unknown id does not answer", "", r.touch("yok-böyle-biri"))
	t.eq(label + ": same stranger resumes", "resume", r.touch(h))
	t.eq(label + ": phase untouched", ph, r.phase)
	t.eq(label + ": home untouched", h, r.home)
	t.eq(label + ": nobody else became known", kn, r.known.size())
	t.ok(label + ": su not known", not r.known.has("su"))


func _touch(t) -> void:
	var ps: PlayerState = _seed_state()
	var r: Round = Round.new(ps)
	t.eq("touch unknown id idle", "", r.touch("yok-böyle-biri"))
	t.eq("touch empty id idle", "", r.touch(""))
	t.eq("still idle after bad touches", Round.Phase.IDLE, r.phase)
	t.eq("bad touches make nobody known", 0, r.known.size())
	t.eq("touch ekmek", "ask", r.touch("ekmek"))
	t.eq("phase ASK", Round.Phase.ASK, r.phase)
	t.eq("home set", "ekmek", r.home)
	t.eq("entry is the stranger's", "ekmek", r.entry.thing.id)
	t.ok("ekmek known", r.known.has("ekmek"))
	t.eq("guesses zero", 0, r.guesses)
	_check_busy(t, r, "ASK")
	r.asked()
	t.eq("phase LISTEN", Round.Phase.LISTEN, r.phase)
	_check_busy(t, r, "LISTEN")
	r.listened()
	t.eq("phase GUESS", Round.Phase.GUESS, r.phase)
	_check_busy(t, r, "GUESS")
	r.guess("su")
	t.eq("phase TASK", Round.Phase.TASK, r.phase)
	_check_busy(t, r, "TASK")
	r.go(START)
	t.eq("phase AWAY", Round.Phase.AWAY, r.phase)
	_check_busy(t, r, "AWAY")
	r.open_pen(START + 61.0)
	t.eq("phase WRITE", Round.Phase.WRITE, r.phase)
	_check_busy(t, r, "WRITE")

	# out-of-order calls do nothing
	var r2: Round = Round.new(_seed_state())
	r2.asked()
	r2.listened()
	t.eq("asked() while idle is a no-op", Round.Phase.IDLE, r2.phase)
	t.eq("guess() while idle", false, r2.guess("ekmek"))
	t.eq("decline() while idle", "", r2.decline())
	r2.go(START)
	t.eq("go() while idle is a no-op", Round.Phase.IDLE, r2.phase)
	t.eq("go() while idle keeps task_started", -1.0, r2.task_started)
	t.ok("open_pen() while idle is false", not r2.open_pen(START + 1000.0))
	t.ok("written() while idle is null", r2.written("bir satır") == null)
	r2.touch("ekmek")
	r2.listened()
	t.eq("listened() in ASK is a no-op", Round.Phase.ASK, r2.phase)
	r2.go(START)
	t.eq("go() in ASK is a no-op", Round.Phase.ASK, r2.phase)
	t.eq("go() in ASK keeps task_started", -1.0, r2.task_started)
	t.eq("guess() in ASK", false, r2.guess("ekmek"))
	t.eq("guess() in ASK keeps phase", Round.Phase.ASK, r2.phase)
	t.eq("guess() in ASK counts nothing", 0, r2.guesses)
	r2.asked()
	t.eq("guess() in LISTEN", false, r2.guess("ekmek"))
	t.eq("guess() in LISTEN keeps phase", Round.Phase.LISTEN, r2.phase)
	t.eq("decline() in LISTEN", "", r2.decline())
	t.eq("decline() in LISTEN keeps phase", Round.Phase.LISTEN, r2.phase)
	t.ok("written() in LISTEN is null", r2.written("bir satır") == null)
	t.ok("nothing lived by a refused write", not r2.state.has_lived("ekmek"))

	# a quiet stranger stays quiet; a lived thing is not a stranger to touch
	var ps3: PlayerState = _seed_state()
	ps3.mark_lived("su")
	t.eq("touching a lived thing's stranger does nothing", "", Round.new(ps3).touch("su"))
	t.eq("after round ends the same stranger is quiet", "", _finished_round_touch_again())
	# after a round ends, other strangers answer again
	var r4: Round = Round.new(_seed_state())
	_to_write(r4, "ekmek")
	r4.written("Bir satır.")
	t.eq("after the round another answers", "ask", r4.touch("su"))
	t.eq("the new round is su's", "su", r4.entry.thing.id)


func _finished_round_touch_again() -> String:
	var r: Round = Round.new(_seed_state())
	_to_write(r, "ekmek")
	r.written("Bir satır.")
	return r.touch("ekmek")


func _guess(t) -> void:
	var ps: PlayerState = _seed_state()
	var r: Round = Round.new(ps)
	t.ok("can_guess false while idle", not r.can_guess("su"))
	r.touch("ekmek")
	t.ok("can_guess false in ASK", not r.can_guess("su"))
	r.asked()
	t.ok("can_guess false in LISTEN", not r.can_guess("su"))
	r.listened()
	t.ok("can_guess true in GUESS (hollow thing)", r.can_guess("su"))
	t.ok("can_guess true for the right thing", r.can_guess("ekmek"))
	ps.mark_lived("su")
	t.ok("a lived thing cannot be guessed", not r.can_guess("su"))
	t.ok("an unlived one still can", r.can_guess("kabuk"))

	# right guess
	t.eq("right guess returns true", true, r.guess("ekmek"))
	t.eq("right guess ends in TASK", Round.Phase.TASK, r.phase)
	t.eq("right guess recorded", true, r.last_guess_right)
	t.eq("one guess counted", 1, r.guesses)
	t.eq("entry still ekmek", "ekmek", r.entry.thing.id)
	t.ok("can_guess false in TASK", not r.can_guess("kabuk"))
	t.eq("second guess refused", false, r.guess("ekmek"))
	t.eq("second guess keeps phase", Round.Phase.TASK, r.phase)
	t.eq("second guess counts nothing", 1, r.guesses)

	# wrong guess: same road to the task
	var rw: Round = Round.new(_seed_state())
	_to_guess(rw, "ekmek")
	t.eq("wrong guess returns false", false, rw.guess("kabuk"))
	t.eq("wrong guess still ends in TASK", Round.Phase.TASK, rw.phase)
	t.eq("wrong guess recorded", false, rw.last_guess_right)
	t.eq("wrong guess counted", 1, rw.guesses)
	t.eq("wrong guess: entry unchanged", "ekmek", rw.entry.thing.id)
	t.eq("wrong guess: home unchanged", "ekmek", rw.home)
	rw.go(START)
	t.eq("wrong guess: go works", Round.Phase.AWAY, rw.phase)
	rw.open_pen(START + 60.0)
	var ew: Entry = rw.written("Bir satır.")
	t.ok("wrong guess: outcome unchanged, entry written", ew != null)
	if ew != null:
		t.eq("wrong guess: same thing as the right-guess road", "ekmek", ew.thing.id)

	# a nonsense id is just a wrong guess
	var rn: Round = Round.new(_seed_state())
	_to_guess(rn, "ekmek")
	t.eq("nonsense guess is wrong, no crash", false, rn.guess(""))
	t.eq("nonsense guess still reaches the task", Round.Phase.TASK, rn.phase)


func _decline(t) -> void:
	# basic swap with an explicit order
	var ps: PlayerState = _seed_state()
	var r: Round = Round.new(ps)
	r.new_day("2026-12-07")
	_to_task(r, "ekmek", false)
	var got: String = r.decline(["merdiven"])
	t.eq("decline swaps with the first named stranger", "merdiven", got)
	t.eq("after decline: LISTEN", Round.Phase.LISTEN, r.phase)
	t.eq("after decline: entry is the new thing", "merdiven", r.entry.thing.id)
	t.eq("after decline: same stranger speaks", "ekmek", r.home)
	t.eq("after decline: guesses reset", 0, r.guesses)
	t.eq("after decline: last guess reset", false, r.last_guess_right)
	t.eq("stranger now holds merdiven", "merdiven", r.held_thing("ekmek"))
	t.eq("other stranger holds the declined ekmek", "ekmek", r.held_thing("merdiven"))
	t.eq("declined thing is held by merdiven's stranger", "merdiven", r.holder_of("ekmek"))
	t.eq("merdiven is held by the first stranger", "ekmek", r.holder_of("merdiven"))
	var held: Dictionary = {}
	for x in r.strangers():
		held[x["thing_id"]] = x["home"]
	t.eq("12 strangers after the swap", 12, r.strangers().size())
	t.ok("declined ekmek is still in town", held.has("ekmek"))
	t.eq("declined ekmek stands with the other stranger", "merdiven", held.get("ekmek", ""))
	t.ok("ekmek not lived", not ps.has_lived("ekmek"))
	t.ok("merdiven not marked lived by the swap", not ps.has_lived("merdiven"))
	t.ok("the other stranger was not spoken to", not r.known.has("merdiven"))
	# continue the round on the new thing
	r.listened()
	t.eq("round continues: GUESS", Round.Phase.GUESS, r.phase)
	t.eq("round continues: right guess is the new thing", true, r.guess("merdiven"))
	r.go(START)
	r.open_pen(START + 60.0)
	var e: Entry = r.written("Yarıda kesilen bir cümle.")
	t.ok("written after a swap", e != null)
	if e != null:
		t.eq("entry is about the swapped-in thing", "merdiven", e.thing.id)
	t.ok("merdiven lived", ps.has_lived("merdiven"))
	t.ok("declined ekmek not lived", not ps.has_lived("ekmek"))
	t.eq("the first stranger now holds a lived thing and is quiet", "", r.touch("ekmek"))
	# a thing declined today stays in town but nobody offers it again today (another choice exists)
	t.ok("the declined thing is remembered as declined", r.declined.has("ekmek"))
	t.eq("its holder stays quiet today", "", r.touch("merdiven"))
	t.eq("quiet holder starts no round", Round.Phase.IDLE, r.phase)
	t.ok("quiet holder was not made known", not r.known.has("merdiven"))
	t.ok("the declined thing is still in town, held by someone", held.has("ekmek"))
	t.eq("holder still holds it", "merdiven", r.holder_of("ekmek"))
	r.new_day("2026-12-07")
	t.ok("calling the same day again forgets nothing", r.declined.has("ekmek"))
	t.eq("saved: the declined set is kept", true, (r.to_dict().get("declined", []) as Array).has("ekmek"))
	# on a new day it is offered again
	var r_day: Round = Round.new(ps)
	r_day.load_dict(_rt(r.to_dict()))
	t.eq("after relaunch the same day: still quiet", "", r_day.touch("merdiven"))
	r.new_day("2026-12-08")
	t.eq("a new day forgets what was declined", 0, r.declined.size())
	t.eq("a new day: the holder answers again", "ask", r.touch("merdiven"))
	t.ok("a new day: the round is about the declined thing", r.entry != null)
	if r.entry != null:
		t.eq("a new day: it is the declined thing", "ekmek", r.entry.thing.id)

	# order priority; self and nonsense in order are skipped
	var r2: Round = Round.new(_seed_state())
	_to_task(r2, "ekmek")
	t.eq("order: first usable wins", "kabuk", r2.decline(["yok-böyle", "", "ekmek", "kabuk", "su"]))
	t.eq("order with junk: no crash, LISTEN", Round.Phase.LISTEN, r2.phase)

	# default order: some other thing, never itself
	var r3: Round = Round.new(_seed_state())
	_to_task(r3, "su")
	var g3: String = r3.decline()
	t.ok("default order gives another thing", g3 != "" and g3 != "su")
	t.eq("default order: entry matches", g3, r3.entry.thing.id)

	# decline only in TASK
	var r4: Round = Round.new(_seed_state())
	_to_guess(r4, "ekmek")
	t.eq("decline in GUESS refused", "", r4.decline())
	t.eq("decline in GUESS keeps phase", Round.Phase.GUESS, r4.phase)
	t.eq("decline in GUESS swaps nothing", 0, r4.holds.size())
	r4.guess("ekmek")
	r4.go(START)
	t.eq("decline in AWAY refused", "", r4.decline())
	t.eq("decline in AWAY keeps phase", Round.Phase.AWAY, r4.phase)
	t.eq("decline in AWAY swaps nothing", 0, r4.holds.size())

	# nobody left: only one thing
	var r5: Round = Round.new(_synth_state(1))
	_to_task(r5, "kuş00")
	t.eq("nobody left: empty answer", "", r5.decline())
	t.eq("nobody left: round ends", Round.Phase.IDLE, r5.phase)
	t.eq("nobody left: home cleared", "", r5.home)
	t.ok("nobody left: entry cleared", r5.entry == null)
	t.ok("nobody left: stranger is spent", r5.spent.has("kuş00"))
	t.eq("nobody left: that stranger now says nothing", "", r5.touch("kuş00"))
	t.ok("nobody left: thing not lived", not r5.state.has_lived("kuş00"))
	t.eq("nobody left: nothing was swapped", 0, r5.holds.size())

	# nobody left: the only other stranger was already spoken to
	var ps6: PlayerState = _synth_state(2)
	var r6: Round = Round.new(ps6)
	_to_write(r6, "kuş00")
	r6.written("Bir satır.")
	t.eq("second stranger asks", "ask", r6.touch("kuş01"))
	r6.asked()
	r6.listened()
	r6.guess("kuş01")
	t.eq("only a known stranger left: empty answer", "", r6.decline())
	t.eq("only a known stranger left: round ends", Round.Phase.IDLE, r6.phase)
	t.ok("kuş01 spent", r6.spent.has("kuş01"))
	t.eq("kuş01 silent afterwards", "", r6.touch("kuş01"))
	t.eq("kuş00 silent (lived)", "", r6.touch("kuş00"))

	# a known (spoken to) stranger is never a swap partner even if named
	var ps7: PlayerState = _synth_state(3)
	var r7: Round = Round.new(ps7)
	_to_write(r7, "kuş00")
	r7.written("Bir satır.")
	_to_task(r7, "kuş01")
	var g7: String = r7.decline(["kuş00", "kuş02"])
	t.eq("known stranger skipped in order", "kuş02", g7)
	t.ok("kuş00 still known and untouched", r7.known.has("kuş00") and r7.held_thing("kuş00") == "kuş00")

	# declining again must not hand the declined thing straight back (soft expectation: spec 4a
	# "başka bir şey"; the declined thing should not return to the same stranger at once)
	var r8: Round = Round.new(_synth_state(3))
	_to_task(r8, "kuş00")
	var first: String = r8.decline(["kuş01"])
	t.eq("ping-pong setup: first swap", "kuş01", first)
	r8.listened()
	r8.guess(first)
	var second: String = r8.decline()
	t.ok("second decline is a real thing", second != "")
	t.ok("second decline does not hand back the first declined thing", second != "kuş00")
	t.ok("second decline is not the thing just declined", second != first)
	t.eq("second decline goes to the one never offered", "kuş02", second)

	# when the declined thing is the only choice left, its holder answers again
	var ps9: PlayerState = _synth_state(2)
	var r9: Round = Round.new(ps9)
	r9.new_day("2026-12-07")
	_to_task(r9, "kuş00")
	t.eq("only-choice setup: swap", "kuş01", r9.decline(["kuş01"]))
	r9.listened()
	r9.guess("kuş01")
	r9.go(START)
	r9.open_pen(START + 60.0)
	t.ok("only-choice setup: written", r9.written("Bir satır.") != null)
	t.ok("only-choice setup: kuş00 declined", r9.declined.has("kuş00"))
	t.eq("nothing else left: the holder of the declined thing answers", "ask", r9.touch("kuş01"))
	t.ok("only-choice: entry is not null", r9.entry != null)
	if r9.entry != null:
		t.eq("only-choice: it is the declined thing", "kuş00", r9.entry.thing.id)


func _away_round() -> Round:
	var r: Round = Round.new(_seed_state())
	_to_away(r, "ekmek")
	return r


func _lock(t) -> void:
	t.eq("lock constant", 60.0, Round.LOCK_SECONDS)
	t.eq("default lock_seconds", 60.0, Round.new(_seed_state()).lock_seconds)
	var r: Round = Round.new(_seed_state())
	_to_task(r, "ekmek")
	t.eq("task_started -1 before go", -1.0, r.task_started)
	t.ok("pen never ready before go", not r.pen_ready(START + 100000.0))
	r.go(START)
	t.eq("go -> AWAY", Round.Phase.AWAY, r.phase)
	t.eq("go records the real time", START, r.task_started)
	t.ok("not ready at 0 s", not r.pen_ready(START))
	t.ok("not ready at 1 s", not r.pen_ready(START + 1.0))
	t.ok("not ready at 30 s", not r.pen_ready(START + 30.0))
	t.ok("not ready at 59.9 s", not r.pen_ready(START + 59.9))
	t.ok("not ready at 59.999 s", not r.pen_ready(START + 59.999))
	t.ok("ready at 60 s", r.pen_ready(START + 60.0))
	t.ok("ready at 60.1 s", r.pen_ready(START + 60.1))
	t.ok("ready after an hour", r.pen_ready(START + 3600.0))
	t.ok("ready after a week", r.pen_ready(START + 604800.0))
	# the pen cannot be opened early
	t.ok("open_pen at 0 s refused", not r.open_pen(START))
	t.ok("open_pen at 59.9 s refused", not r.open_pen(START + 59.9))
	t.eq("still AWAY after early tries", Round.Phase.AWAY, r.phase)
	t.ok("written() before the pen is null", r.written("erken yazılmış satır") == null)
	t.ok("early write did not mark lived", not r.state.has_lived("ekmek"))
	t.eq("no entry written early", 0, r.state.current.entries.size())
	# a second go() must not move the clock
	r.go(START + 50.0)
	t.eq("second go keeps the first start", START, r.task_started)
	t.ok("second go did not shorten the wait", not r.pen_ready(START + 59.9))
	# opening
	t.ok("open_pen at 60 s", r.open_pen(START + 60.0))
	t.eq("WRITE", Round.Phase.WRITE, r.phase)
	t.ok("open_pen stays true once open", r.open_pen(START + 61.0))

	# a custom (debug) lock length is honoured
	var rd: Round = Round.new(_seed_state())
	rd.lock_seconds = 5.0
	_to_away(rd, "ekmek")
	t.ok("debug lock: 4.9 s not ready", not rd.pen_ready(START + 4.9))
	t.ok("debug lock: 5 s ready", rd.pen_ready(START + 5.0))

	# a clock behind the saved start: never unlocked early; the 60 s restart from that reading
	for back: float in [1.0, 4.0, 30.0, 3600.0, 86400.0]:
		var rb: Round = _away_round()
		var base: float = START - back
		var lab: String = "clock %s s behind" % str(back)
		t.ok(lab + ": not ready at the first reading", not rb.pen_ready(base))
		t.ok(lab + ": not ready 1 s after it", not rb.pen_ready(base + 1.0))
		t.ok(lab + ": not ready 59.9 s after it", not rb.pen_ready(base + 59.9))
		t.ok(lab + ": ready 60 s after it", rb.pen_ready(base + 60.0))
		t.ok(lab + ": and it stays ready", rb.pen_ready(base + 3600.0))
		var rb2: Round = _away_round()
		t.ok(lab + ": open_pen at the first reading refused", not rb2.open_pen(base))
		t.eq(lab + ": still AWAY", Round.Phase.AWAY, rb2.phase)
		t.ok(lab + ": open_pen 59.9 s after it refused", not rb2.open_pen(base + 59.9))
		t.eq(lab + ": still AWAY after 59.9 s", Round.Phase.AWAY, rb2.phase)
		t.ok(lab + ": open_pen 60 s after it opens", rb2.open_pen(base + 60.0))
		t.eq(lab + ": WRITE", Round.Phase.WRITE, rb2.phase)
	var rb3: Round = _away_round()
	t.ok("written() with a clock behind and the pen shut is refused", rb3.written("satır") == null)
	t.ok("a clock back and forth still needs the full minute", not rb3.pen_ready(START + 59.9))
	# a clock that is not a number never unlocks anything
	var rn: Round = _away_round()
	t.ok("NAN clock: not ready", not rn.pen_ready(NAN))
	t.ok("INF clock: not ready", not rn.pen_ready(INF))
	t.ok("-INF clock: not ready", not rn.pen_ready(-INF))
	t.ok("the real start is untouched by unreadable clocks", not rn.pen_ready(START + 59.9) and rn.pen_ready(START + 60.0))

	# the start time must be a real time: weird values must not hand out a free pen
	var rz: Round = Round.new(_seed_state())
	_to_task(rz, "ekmek")
	rz.go(0.0)
	t.ok("start at time 0: not ready at 59.9 s", not rz.pen_ready(59.9))
	t.ok("start at time 0: ready at 60 s", rz.pen_ready(60.0))


func _written(t) -> void:
	var ps: PlayerState = _seed_state()
	var r: Round = Round.new(ps)
	_to_write(r, "ekmek")
	t.eq("WRITE reached", Round.Phase.WRITE, r.phase)
	t.ok("empty line refused", r.written("") == null)
	t.ok("blank line refused", r.written("   \t  ") == null)
	t.eq("still WRITE after refusals", Round.Phase.WRITE, r.phase)
	t.eq("refusals wrote nothing", 0, ps.current.entries.size())
	t.ok("refusals did not mark lived", not ps.has_lived("ekmek"))
	var e: Entry = r.written("  Sıcak değil, yalnızca bir şey.  ")
	t.ok("line accepted", e != null)
	if e != null:
		t.eq("entry has the same thing id", "ekmek", e.thing.id)
		t.eq("entry carries the player's line", "Sıcak değil, yalnızca bir şey.", e.line)
		t.eq("entry is lived", true, e.lived)
		t.ok("entry is in the current notebook", ps.current.entries.has(e))
	t.eq("exactly one entry in current", 1, ps.current.entries.size())
	t.ok("thing marked lived in PlayerState", ps.has_lived("ekmek"))
	t.eq("round idle after writing", Round.Phase.IDLE, r.phase)
	t.eq("home cleared", "", r.home)
	t.ok("entry cleared", r.entry == null)
	t.eq("task_started cleared", -1.0, r.task_started)
	t.ok("pen not ready when idle", not r.pen_ready(START + 1000.0))
	t.ok("second written() refused", r.written("bir daha") == null)
	t.eq("still one entry", 1, ps.current.entries.size())
	# never offered again
	var unknown_ekmek: bool = false
	for x in r.strangers():
		if x["thing_id"] == "ekmek" and not x["known"]:
			unknown_ekmek = true
	t.ok("no unknown stranger holds ekmek any more", not unknown_ekmek)
	t.eq("touching the lived stranger says nothing", "", r.touch("ekmek"))
	t.eq("a fresh Round on the same state: no ekmek", "", Round.new(ps).touch("ekmek"))
	t.eq("fresh Round: 11 strangers", 11, Round.new(ps).strangers().size())
	for en in ps.available_entries():
		t.ok("available_entries never has ekmek", en.thing.id != "ekmek")

	# play the whole seed notebook, right and wrong guesses, every thing exactly once
	var ps2: PlayerState = _seed_state()
	var r2: Round = Round.new(ps2)
	var order: Array = _homes(r2)
	var lived_seen: Dictionary = {}
	var i: int = 0
	for h: String in order:
		_to_task(r2, h, i % 2 == 0)
		r2.go(START + i * 1000.0)
		r2.open_pen(START + i * 1000.0 + 60.0)
		var en2: Entry = r2.written("Satır %d." % i)
		t.ok("seed loop: written %d" % i, en2 != null)
		if en2 != null:
			t.ok("seed loop: %s only once" % en2.thing.id, not lived_seen.has(en2.thing.id))
			lived_seen[en2.thing.id] = true
		i += 1
	t.eq("seed loop: 12 lived", 12, lived_seen.size())
	t.eq("seed loop: 12 entries", 12, ps2.current.entries.size())
	t.eq("seed loop: lived_ids", 12, ps2.lived_ids.size())
	t.eq("seed loop: nothing left to offer", 0, ps2.available_entries().size())
	var any_answer: bool = false
	for h: String in order:
		if r2.touch(h) != "":
			any_answer = true
	t.ok("seed loop: nobody answers any more (spec 6: no new tasks)", not any_answer)
	t.eq("seed loop: still idle", Round.Phase.IDLE, r2.phase)

	# a line longer than a page (Entry.MAX_LINE) must not poison the notebook on reload
	var ps3: PlayerState = _seed_state()
	var r3: Round = Round.new(ps3)
	_to_write(r3, "ekmek")
	var long_line: String = "a".repeat(Entry.MAX_LINE + 1)
	var el: Entry = r3.written(long_line)
	if el != null:
		t.ok("overlong line: current notebook still loads from its own dict", Notebook.from_dict(ps3.current.to_dict()) != null)
	else:
		t.ok("overlong line: refused (acceptable)", true)


func _save_load(t) -> void:
	# --- to_dict shape and phases ---
	var r: Round = Round.new(_seed_state())
	var d0: Dictionary = r.to_dict()
	t.ok("to_dict has holds", d0.has("holds"))
	t.ok("to_dict has known", d0.has("known"))
	t.ok("to_dict has spent", d0.has("spent"))
	t.ok("to_dict has pending", d0.has("pending"))
	t.ok("idle: no pending", d0["pending"] == null)
	r.touch("ekmek")
	t.ok("ASK: not saved", r.to_dict()["pending"] == null)
	r.asked()
	t.ok("LISTEN: not saved", r.to_dict()["pending"] == null)
	r.listened()
	t.ok("GUESS: not saved", r.to_dict()["pending"] == null)
	r.guess("ekmek")
	t.ok("TASK: not saved", r.to_dict()["pending"] == null)
	var kn: Array = r.to_dict()["known"]
	t.eq("known saved from the touch", ["ekmek"], kn)
	var r_fresh: Round = Round.new(_seed_state())
	r_fresh.load_dict(_rt(r.to_dict()))
	t.eq("a round before gidiyorum is not kept", Round.Phase.IDLE, r_fresh.phase)
	t.ok("but the stranger stays known", r_fresh.known.has("ekmek"))
	t.eq("known first in the list after reload", "ekmek", r_fresh.strangers()[0]["home"])
	r.go(START)
	var p: Variant = r.to_dict()["pending"]
	t.eq("AWAY: pending saved", TYPE_DICTIONARY, typeof(p))
	if typeof(p) == TYPE_DICTIONARY:
		var pd: Dictionary = p
		t.eq("pending thing", "ekmek", pd.get("thing"))
		t.eq("pending home", "ekmek", pd.get("home"))
		t.eq("pending notebook", "fab1e00000000001", pd.get("notebook"))
		t.eq("pending started", START, pd.get("started"))

	# --- relaunch: through JSON text and a PlayerState reloaded from disk ---
	var ps: PlayerState = _seed_state()
	var ra: Round = Round.new(ps)
	_to_away(ra, "ekmek")
	var dir: String = TMP + "/relaunch"
	_rm_dir(dir)
	t.eq("state saves", OK, ps.save(dir))
	var saved: Variant = _rt(ra.to_dict())
	var ps2: PlayerState = PlayerState.load(dir)
	t.eq("state reloads the seed notebook", 1, ps2.library.size())
	var rb: Round = Round.new(ps2)
	rb.load_dict(saved)
	t.eq("pending task survives: AWAY", Round.Phase.AWAY, rb.phase)
	t.eq("pending task survives: home", "ekmek", rb.home)
	t.ok("pending task survives: entry", rb.entry != null and rb.entry.thing.id == "ekmek")
	t.ok("the entry is the reloaded library's own", ps2.library.size() == 1 and ps2.library[0].entries.has(rb.entry))
	t.eq("pending task survives: start time", START, rb.task_started)
	t.ok("stranger known after reload", rb.known.has("ekmek"))
	t.ok("minute counts from the real start: 59.9", not rb.pen_ready(START + 59.9))
	t.ok("minute counts from the real start: 60", rb.pen_ready(START + 60.0))
	t.ok("pen cannot be opened early after reload", not rb.open_pen(START + 10.0))
	t.ok("pen opens at 60 s after reload", rb.open_pen(START + 60.0))
	var eb: Entry = rb.written("Yeniden açılıştan sonra yazıldı.")
	t.ok("written after relaunch", eb != null)
	t.ok("relaunch: lived", ps2.has_lived("ekmek"))
	t.eq("relaunch: one entry in current", 1, ps2.current.entries.size())
	# reloading the same dict twice changes nothing further
	var rc: Round = Round.new(_seed_state())
	rc.load_dict(saved)
	rc.load_dict(saved)
	t.eq("double load: AWAY", Round.Phase.AWAY, rc.phase)
	t.eq("double load: known once", 1, rc.known.size())

	# --- WRITE phase is saved too and comes back as AWAY (the pen is open by then) ---
	var rw: Round = Round.new(_seed_state())
	_to_write(rw, "su")
	var dw: Variant = _rt(rw.to_dict())
	t.eq("WRITE: pending saved", TYPE_DICTIONARY, typeof(dw["pending"]))
	var rw2: Round = Round.new(_seed_state())
	rw2.load_dict(dw)
	t.eq("WRITE reloaded as AWAY", Round.Phase.AWAY, rw2.phase)
	t.ok("reloaded WRITE: pen open once the minute is over", rw2.open_pen(START + 60.0))

	# --- int start time is fine (JSON may give ints) ---
	var ri: Round = Round.new(_seed_state())
	ri.load_dict({"pending": {"home": "ekmek", "thing": "ekmek", "notebook": "fab1e00000000001", "started": 1700000000}})
	t.eq("int start: AWAY", Round.Phase.AWAY, ri.phase)
	t.eq("int start: stored as float", TYPE_FLOAT, typeof(ri.task_started))
	t.ok("int start: 59 s locked", not ri.pen_ready(START + 59.0))
	t.ok("int start: 60 s open", ri.pen_ready(START + 60.0))

	# --- swaps, known and spent survive JSON; pending after a swap ---
	var ps3: PlayerState = _seed_state()
	var r3: Round = Round.new(ps3)
	_to_task(r3, "ekmek")
	r3.decline(["merdiven"])
	r3.listened()
	r3.guess("merdiven")
	r3.go(START)
	var before: Array = _tuples(r3)
	var d3: Variant = _rt(r3.to_dict())
	var r3b: Round = Round.new(ps3)
	r3b.load_dict(d3)
	t.eq("swap survives: same town", before, _tuples(r3b))
	t.eq("swap survives: holds", "merdiven", r3b.held_thing("ekmek"))
	t.eq("swap survives: partner holds the declined thing", "ekmek", r3b.held_thing("merdiven"))
	t.eq("swap survives: pending task is the swapped-in thing", "merdiven", r3b.entry.thing.id)
	t.ok("swap survives: the open pen and write", r3b.open_pen(START + 60.0))
	var e3: Entry = r3b.written("Yarıda kesiliyor.")
	t.ok("swap survives: written", e3 != null)
	if e3 != null:
		t.eq("swap survives: entry thing", "merdiven", e3.thing.id)
	t.ok("swap survives: declined ekmek still not lived", not ps3.has_lived("ekmek"))

	# spent survives
	var ps4: PlayerState = _synth_state(2)
	var r4: Round = Round.new(ps4)
	_to_write(r4, "kuş00")
	r4.written("Bir satır.")
	r4.touch("kuş01")
	r4.asked()
	r4.listened()
	r4.guess("kuş01")
	r4.decline()
	var d4: Variant = _rt(r4.to_dict())
	t.eq("spent saved", ["kuş01"], d4["spent"])
	var r4b: Round = Round.new(ps4)
	r4b.load_dict(d4)
	t.ok("spent stranger quiet after reload", r4b.is_quiet("kuş01"))
	t.eq("spent stranger says nothing after reload", "", r4b.touch("kuş01"))
	# known survives, order too
	var k_a: Array = d4["known"].duplicate()
	k_a.sort()
	t.eq("known saved", ["kuş00", "kuş01"], k_a)

	# to_dict returns copies: changing them does not change the round
	var r5: Round = Round.new(_seed_state())
	_to_task(r5, "ekmek")
	r5.decline(["su"])
	var d5: Dictionary = r5.to_dict()
	d5["holds"]["ekmek"] = "kabuk"
	t.eq("to_dict holds is a copy", "su", r5.held_thing("ekmek"))


func _count_strangers_after(d: Variant) -> int:
	var r: Round = Round.new(_seed_state())
	r.load_dict(d)
	return r.strangers().size()


func _hostile(t) -> void:
	var good_pending: Dictionary = {"home": "ekmek", "thing": "ekmek", "notebook": "fab1e00000000001", "started": START}
	var hostile: Array = [
		null, 42, 3.5, "x", true, [], [1, 2], {},
		{"holds": 5}, {"holds": "x"}, {"holds": [1]}, {"holds": null},
		{"holds": {"a": 5, 7: "b", "ekmek": [], "su": null, "kabuk": {}}},
		{"known": "ekmek"}, {"known": 5}, {"known": null}, {"known": {"a": true}},
		{"known": [1, null, {}, [], 2.5, true]},
		{"spent": "x"}, {"spent": 5}, {"spent": [3, null]},
		{"pending": 5}, {"pending": "x"}, {"pending": []}, {"pending": {}}, {"pending": false},
		{"pending": {"thing": 5, "notebook": [], "started": "x", "home": {}}},
		{"pending": {"home": "ekmek", "thing": "ekmek", "notebook": "fab1e00000000001", "started": "zzz"}},
		{"pending": {"home": "ekmek", "thing": "ekmek", "notebook": "fab1e00000000001", "started": true}},
		{"pending": {"home": "ekmek", "thing": "ekmek", "notebook": "fab1e00000000001", "started": null}},
		{"pending": {"home": "ekmek", "thing": "ekmek", "notebook": "fab1e00000000001", "started": []}},
		{"pending": {"home": "ekmek", "thing": "yok-böyle-şey", "notebook": "fab1e00000000001", "started": START}},
		{"pending": {"home": "ekmek", "thing": "ekmek", "notebook": "ffffffffffffffff", "started": START}},
		{"pending": {"home": "ekmek", "thing": "ekmek", "notebook": "../../x", "started": START}},
		{"pending": {"home": "ekmek", "thing": 5, "notebook": "fab1e00000000001", "started": START}},
		{"pending": {"home": "ekmek", "thing": ["ekmek"], "notebook": "fab1e00000000001", "started": START}},
		{"pending": {"home": "ekmek", "thing": "", "notebook": "", "started": START}},
	]
	var idx: int = 0
	for h: Variant in hostile:
		var r: Round = Round.new(_seed_state())
		r.load_dict(h)
		var lab: String = "hostile #%d" % idx
		idx += 1
		t.eq(lab + ": stays idle", Round.Phase.IDLE, r.phase)
		t.eq(lab + ": nothing became known", 0, r.known.size())
		t.eq(lab + ": nobody spent", 0, r.spent.size())
		t.eq(lab + ": no holds invented", 0, r.holds.size())
		t.eq(lab + ": town unharmed (12 strangers)", 12, r.strangers().size())
		t.eq(lab + ": still serializable", TYPE_STRING, typeof(JSON.stringify(r.to_dict())))
		t.eq(lab + ": a fresh round still starts", "ask", r.touch("ekmek"))

	# the good pending is accepted (control for the cases above)
	var rg: Round = Round.new(_seed_state())
	rg.load_dict({"pending": good_pending})
	t.eq("control: good pending accepted", Round.Phase.AWAY, rg.phase)

	# pending for a thing that has been lived meanwhile is dropped
	var psl: PlayerState = _seed_state()
	psl.mark_lived("ekmek")
	var rl: Round = Round.new(psl)
	rl.load_dict({"pending": good_pending})
	t.eq("pending of a lived thing is dropped", Round.Phase.IDLE, rl.phase)
	t.ok("pending of a lived thing: no entry", rl.entry == null)

	# valid strings among junk are still taken, the junk is not
	var rm: Round = Round.new(_seed_state())
	rm.load_dict({"known": [1, "ekmek", null, "su"], "spent": ["kabuk", 2], "holds": {"ekmek": "su", "su": "ekmek", "x": 3}})
	t.ok("junk known: strings kept", rm.known.has("ekmek") and rm.known.has("su"))
	t.eq("junk known: only strings", 2, rm.known.size())
	t.eq("junk spent: only strings", 1, rm.spent.size())
	t.eq("junk holds: only string pairs", 2, rm.holds.size())
	t.eq("valid swap loaded: ekmek holds su", "su", rm.held_thing("ekmek"))
	t.eq("12 strangers with a valid swap", 12, rm.strangers().size())

	# holds that point at nothing / duplicate a thing must not make real things vanish
	var nonsense_holds: Array = [
		{"holds": {"ekmek": "yok-böyle-şey"}},
		{"holds": {"ekmek": "su"}},
		{"holds": {"ekmek": "ekmek", "su": "ekmek"}},
		{"holds": {"yok-böyle-biri": "su"}},
		{"holds": {"": ""}},
	]
	var j: int = 0
	for hd: Variant in nonsense_holds:
		t.eq("inconsistent holds #%d: every thing still has a stranger" % j, 12, _count_strangers_after(hd))
		j += 1

	# huge values
	var big: String = "ş".repeat(100000)
	var rh: Round = Round.new(_seed_state())
	rh.load_dict({"known": [big], "spent": [big], "holds": {big: big}, "pending": {"home": big, "thing": big, "notebook": big, "started": 1e300}})
	t.eq("huge strings: idle", Round.Phase.IDLE, rh.phase)
	t.ok("huge strings: strangers capped", rh.strangers().size() <= 16)
	t.eq("huge strings: 12 real things still offered", 12, rh.strangers().size())

	# huge numbers
	for st: Variant in [1e300, -1e300, INF, -INF, NAN, 9223372036854775807, -9223372036854775807]:
		var rn: Round = Round.new(_seed_state())
		rn.load_dict({"pending": {"home": "ekmek", "thing": "ekmek", "notebook": "fab1e00000000001", "started": st}})
		var lab2: String = "start %s" % str(st)
		t.ok(lab2 + ": no crash, phase is a real phase", rn.phase == Round.Phase.IDLE or rn.phase == Round.Phase.AWAY)
		if rn.phase == Round.Phase.AWAY:
			t.eq(lab2 + ": still serializable", TYPE_STRING, typeof(JSON.stringify(rn.to_dict())))

	# negative or missing start: either ignored, or the pen must not be locked for ever
	for variant: Dictionary in [
			{"home": "ekmek", "thing": "ekmek", "notebook": "fab1e00000000001", "started": -100.0},
			{"home": "ekmek", "thing": "ekmek", "notebook": "fab1e00000000001", "started": -1},
			{"home": "ekmek", "thing": "ekmek", "notebook": "fab1e00000000001"}]:
		var rneg: Round = Round.new(_seed_state())
		rneg.load_dict({"pending": variant})
		var vlab: String = "start %s" % str(variant.get("started", "missing"))
		t.eq(vlab + ": the task screen is kept (AWAY)", Round.Phase.AWAY, rneg.phase)
		# the lock restarts from the first clock reading
		t.ok(vlab + ": not ready at the first reading", not rneg.pen_ready(START))
		t.ok(vlab + ": not ready 59.9 s after it", not rneg.pen_ready(START + 59.9))
		t.ok(vlab + ": ready 60 s after it (never locked for ever)", rneg.pen_ready(START + 60.0))
		t.ok(vlab + ": open_pen then works", rneg.open_pen(START + 61.0))
		var rneg2: Round = Round.new(_seed_state())
		rneg2.load_dict({"pending": variant})
		t.ok(vlab + ": open_pen at the first reading refused", not rneg2.open_pen(START))
		t.ok(vlab + ": open_pen 60 s after it opens", rneg2.open_pen(START + 60.0))
		t.eq(vlab + ": WRITE", Round.Phase.WRITE, rneg2.phase)

	# many entries: no crash, no hang worth noticing, still at most 16 shown
	var many_known: Array = []
	var many_holds: Dictionary = {}
	for i in 3000:
		many_known.append("kimse-%d" % i)
		many_holds["kimse-%d" % i] = "bir-şey-%d" % i
	var t0: int = Time.get_ticks_msec()
	var rmany: Round = Round.new(_seed_state())
	rmany.load_dict({"known": many_known, "spent": many_known, "holds": many_holds})
	var n_str: int = rmany.strangers().size()
	var dt: int = Time.get_ticks_msec() - t0
	t.ok("3000 junk entries: at most 16 strangers", n_str <= 16)
	t.eq("3000 junk entries: the 12 real things still shown", 12, n_str)
	t.ok("3000 junk entries: under 3 s (%d ms)" % dt, dt < 3000)
	t.eq("3000 junk entries: a round still starts", "ask", rmany.touch("ekmek"))
