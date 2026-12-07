class_name Round
extends RefCounted
## The rules of one round of the loop (spec 4, 4a) and what the town remembers about its
## strangers. No nodes and no clock of its own: callers pass `now` (unix seconds).
##
## A stranger is known by its "home": the id of the thing it held when the page was first
## laid out (that is also where it stands). `holds` records swaps; `known` the strangers
## spoken to (they show as "bir tanıdık"); `spent` those who had nothing left to give.
##
## Phases: IDLE -> ASK -> LISTEN -> GUESS -> TASK -> AWAY (task screen) -> WRITE -> IDLE.
## TASK --decline()--> LISTEN (swapped) or IDLE (nobody left to swap with).

enum Phase { IDLE, ASK, LISTEN, GUESS, TASK, AWAY, WRITE }

const LOCK_SECONDS: float = 60.0
const MAX_STRANGERS: int = 16

var state: PlayerState = null
## Seconds the task screen stays locked. Only a debug build may lower it.
var lock_seconds: float = LOCK_SECONDS
var phase: Phase = Phase.IDLE
## The stranger of the current round ("" when idle) and the entry it read.
var home: String = ""
var entry: Entry = null
## Guesses made in this round, and whether the last one was right.
var guesses: int = 0
var last_guess_right: bool = false
## Unix time the task began (AWAY/WRITE), else -1.
var task_started: float = -1.0

var holds: Dictionary = {} # home -> thing id it holds now (only when changed)
var known: Dictionary = {} # home -> true
var spent: Dictionary = {} # home -> true
## Things declined on `day` ("bunu yapamam"): nobody offers them again that day while
## something else is left. Cleared by new_day().
var declined: Dictionary = {} # thing id -> true
var day: String = ""
## The player's own earlier notebooks (Ending.own): their entries are never offered here.
var own_books: Dictionary = {}
## thing id -> id of the notebook whose line was heard before living it (for the printed page).
var heard: Dictionary = {}


func _init(player_state: PlayerState) -> void:
	state = player_state


## Entries that can be offered: PlayerState.available_entries() without the player's own
## notebooks (spec 6a: an added thing is never given as a task in its own town).
func available() -> Array[Entry]:
	if own_books.is_empty():
		return state.available_entries()
	var in_current: Dictionary = {}
	for e in state.current.entries:
		in_current[e.thing.id] = true
	var best: Dictionary = {}
	var order: Array[String] = []
	for nb in state.library:
		if own_books.has(nb.id):
			continue
		for e in nb.entries:
			var tid: String = e.thing.id
			if state.has_lived(tid) or in_current.has(tid):
				continue
			if not best.has(tid):
				best[tid] = e
				order.append(tid)
			elif _score(e) > _score(best[tid]):
				best[tid] = e
	var out: Array[Entry] = []
	for tid in order:
		out.append(best[tid])
	return out


static func _score(e: Entry) -> int:
	return (2 if e.line != "" else 0) + (1 if e.lived else 0)


## The entry has no line to read (a thing someone added): no guess, the stranger walks
## straight to the calligram and the task follows (spec 6a).
func has_no_line() -> bool:
	return entry != null and entry.line == ""


## For a thing without a line: skip listening and guessing, go straight to the task.
func skip_guess() -> void:
	if (phase == Phase.ASK or phase == Phase.LISTEN) and has_no_line():
		last_guess_right = false
		phase = Phase.TASK


# --- The town's strangers ---

func held_thing(h: String) -> String:
	return holds.get(h, h)


## Strangers to show, known ones first: [{"home", "thing_id", "entry", "known"}]. Unknown
## strangers stand for available entries (not lived, not in the current notebook), at most
## MAX_STRANGERS in all.
func strangers() -> Array[Dictionary]:
	var avail: Dictionary = {}
	var order: Array[String] = []
	for e in available():
		avail[e.thing.id] = e
		order.append(e.thing.id)
	var homes: Array[String] = []
	for h: String in known:
		homes.append(h)
	for tid in order:
		if not homes.has(tid):
			homes.append(tid)
	for h: String in holds:
		if not homes.has(h):
			homes.append(h)
	var out: Array[Dictionary] = []
	for h in homes:
		var tid: String = held_thing(h)
		var is_known: bool = known.has(h)
		var e: Entry = avail.get(tid)
		if e == null and is_known:
			e = any_entry(tid)
		if e == null:
			continue
		if not is_known and holder_of(tid) != h:
			continue # the thing moved to someone else in a swap
		if out.size() >= MAX_STRANGERS:
			break
		out.append({"home": h, "thing_id": tid, "entry": e, "known": is_known})
	return out


## Which home currently holds a thing (by default its own home).
func holder_of(thing_id: String) -> String:
	for h: String in holds:
		if holds[h] == thing_id:
			return h
	return "" if holds.has(thing_id) else thing_id


## A stranger who is known and whose thing is lived, or who has nothing left, says nothing.
## Nor does one holding a thing declined today while something else is still on offer.
func is_quiet(h: String) -> bool:
	if spent.has(h) or (known.has(h) and state.has_lived(held_thing(h))):
		return true
	return declined.has(held_thing(h)) and _offerable_left()


## Some available thing not declined today.
func _offerable_left() -> bool:
	for e in available():
		if not declined.has(e.thing.id):
			return true
	return false


## The calendar day the game is in (local date string). A new day forgets what was declined.
func new_day(today: String) -> void:
	if today != day:
		day = today
		declined.clear()


## The best available entry for a thing, else any entry about it in the library.
func entry_for(thing_id: String) -> Entry:
	for e in available():
		if e.thing.id == thing_id:
			return e
	return null


func any_entry(thing_id: String) -> Entry:
	for nb in state.library:
		for e in nb.entries:
			if e.thing.id == thing_id:
				return e
	return null


# --- The round ---

## "ben" touched a stranger. Returns "ask" (new round), "resume" (this round's stranger
## again) or "" (nothing happens: another round is on, or the stranger is quiet).
func touch(h: String) -> String:
	if phase != Phase.IDLE:
		return "resume" if h == home else ""
	if is_quiet(h):
		return ""
	var e: Entry = entry_for(held_thing(h))
	if e == null:
		return ""
	home = h
	entry = e
	known[h] = true
	guesses = 0
	last_guess_right = false
	phase = Phase.ASK
	return "ask"


## The question has been written by "ben".
func asked() -> void:
	if phase == Phase.ASK:
		phase = Phase.LISTEN


## The stranger has read the line and said "Hangisi? Yürü, göster.".
func listened() -> void:
	if phase == Phase.LISTEN:
		phase = Phase.GUESS


## "ben" stood in a hollow calligram of `thing_id`. True if it is the right one. Either way
## the round goes on to the task (a wrong guess: the stranger shows the right calligram).
func guess(thing_id: String) -> bool:
	if phase != Phase.GUESS:
		return false
	guesses += 1
	last_guess_right = thing_id == entry.thing.id
	phase = Phase.TASK
	return last_guess_right


## Thing ids that count as a guess now: hollow (not lived) things.
func can_guess(thing_id: String) -> bool:
	return phase == Phase.GUESS and not state.has_lived(thing_id)


## "bunu yapamam": swap with the first stranger in `order` (homes, nearest first is a good
## order) not yet spoken to. Returns the new thing id, or "" if nobody is left (the round
## ends and this stranger goes quiet). The declined thing stays in the town.
func decline(order: Array[String] = []) -> String:
	if phase != Phase.TASK:
		return ""
	var candidates: Array[String] = order.duplicate()
	for s in strangers():
		if not candidates.has(s["home"]):
			candidates.append(s["home"])
	var mine: String = held_thing(home)
	declined[mine] = true
	for other in candidates:
		if other == home or known.has(other) or spent.has(other):
			continue
		var theirs: String = held_thing(other)
		if theirs == mine or declined.has(theirs) or entry_for(theirs) == null or holder_of(theirs) != other:
			continue
		holds[home] = theirs
		holds[other] = mine
		entry = entry_for(theirs)
		guesses = 0
		last_guess_right = false
		phase = Phase.LISTEN
		return theirs
	spent[home] = true
	_end()
	return ""


## "gidiyorum": the task begins now. Save right after this.
func go(now: float) -> void:
	if phase != Phase.TASK:
		return
	task_started = now
	phase = Phase.AWAY


## True once the lock is over (counted from the real time the task began). A clock behind
## the start, or a start that is missing or not a real time, never unlocks: the lock starts
## again from this reading, so the wait is at most one more lock and never for ever.
## (task_started may change here; the caller saves when the pen opens.)
func pen_ready(now: float) -> bool:
	if phase != Phase.AWAY and phase != Phase.WRITE:
		return false
	if not is_finite(now):
		return false
	if not _valid_start(task_started) or now < task_started:
		task_started = now
	return now - task_started >= lock_seconds


static func _valid_start(t: float) -> bool:
	return is_finite(t) and t >= 0.0


func open_pen(now: float) -> bool:
	if phase == Phase.WRITE:
		return true
	if phase == Phase.AWAY and pen_ready(now):
		phase = Phase.WRITE
	return phase == Phase.WRITE


## The line is written: it goes into the player's notebook as lived, the thing is lived.
## Returns the new entry (null if not in WRITE, the line is empty, or it is longer than a
## notebook can reload).
func written(line: String) -> Entry:
	if phase != Phase.WRITE or line.strip_edges() == "":
		return null
	if line.strip_edges().length() > mini(Entry.MAX_LINE, WritingLine.MAX_CHARS):
		return null
	var thing: Thing = entry.thing
	var from: String = _notebook_of(entry)
	if from != "":
		heard[thing.id] = from
	# A thing heard in another language goes into the player's notebook as the player's pack
	# knows it (same id), spec 9a.
	state.current.add_entry(LangPack.local(thing), line.strip_edges(), true)
	state.mark_lived(thing.id)
	var e: Entry = state.current.entries[state.current.entries.size() - 1]
	_end()
	return e


func _end() -> void:
	phase = Phase.IDLE
	home = ""
	entry = null
	task_started = -1.0


# --- Saving (only the town memory and a pending task; a round before "gidiyorum" is not
# kept across launches) ---

func to_dict() -> Dictionary:
	var pending: Variant = null
	if phase == Phase.AWAY or phase == Phase.WRITE:
		pending = {
			"home": home,
			"thing": entry.thing.id,
			"notebook": _notebook_of(entry),
			"started": task_started,
		}
	return {
		"holds": holds.duplicate(),
		"known": known.keys(),
		"spent": spent.keys(),
		"declined": declined.keys(),
		"day": day,
		"heard": heard.duplicate(),
		"pending": pending,
	}


## The entry that was heard before `thing_id` was lived (for the printed page), else the
## best line about it from someone else's notebook; null if there is none.
func heard_entry(thing_id: String) -> Entry:
	var from: String = heard.get(thing_id, "")
	var fallback: Entry = null
	for nb in state.library:
		if own_books.has(nb.id):
			continue
		for e in nb.entries:
			if e.thing.id != thing_id or e.line == "":
				continue
			if nb.id == from:
				return e
			if fallback == null or _score(e) > _score(fallback):
				fallback = e
	return fallback


func load_dict(d: Variant) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	var dict: Dictionary = d
	var hv: Variant = dict.get("holds", {})
	if typeof(hv) == TYPE_DICTIONARY:
		holds = _repaired_holds(hv)
	for key in ["known", "spent", "declined"]:
		var lv: Variant = dict.get(key, [])
		if typeof(lv) == TYPE_ARRAY:
			for x: Variant in lv:
				if typeof(x) == TYPE_STRING:
					var into: Dictionary = known if key == "known" else (spent if key == "spent" else declined)
					into[x] = true
	if typeof(dict.get("day")) == TYPE_STRING:
		day = dict["day"]
	var hd: Variant = dict.get("heard", {})
	if typeof(hd) == TYPE_DICTIONARY:
		for k: Variant in hd:
			if typeof(k) == TYPE_STRING and typeof(hd[k]) == TYPE_STRING and Notebook.is_valid_id(hd[k]):
				heard[k] = hd[k]
	var p: Variant = dict.get("pending")
	if typeof(p) == TYPE_DICTIONARY:
		var pd: Dictionary = p
		var e: Entry = _find_entry(str(pd.get("notebook", "")), str(pd.get("thing", "")))
		var started: Variant = pd.get("started", -1.0)
		if e != null and (typeof(started) == TYPE_FLOAT or typeof(started) == TYPE_INT) \
				and not state.has_lived(e.thing.id):
			home = str(pd.get("home", ""))
			entry = e
			task_started = float(started)
			known[home] = true
			phase = Phase.AWAY


## Saved swaps made consistent: every thing in the library ends with exactly one holder.
## Pairs naming unknown homes or things are dropped; a pair that takes a thing someone else
## already holds, or leaves a home with nothing, is dropped and both sides get their own
## thing back.
func _repaired_holds(raw: Dictionary) -> Dictionary:
	var things: Dictionary = {}
	for nb in state.library:
		for e in nb.entries:
			things[e.thing.id] = true
	var keys: Array[String] = []
	for k: Variant in raw:
		if typeof(k) == TYPE_STRING and typeof(raw[k]) == TYPE_STRING \
				and things.has(k) and things.has(raw[k]) and k != raw[k]:
			keys.append(k)
	keys.sort()
	var pairs: Dictionary = {} # home -> thing
	var taken: Dictionary = {} # thing -> home
	for k in keys:
		var t: String = raw[k]
		if taken.has(t):
			continue
		pairs[k] = t
		taken[t] = k
	# A home whose own thing went to someone else must have received something; if not,
	# undo the pair that took its thing, and repeat until every home holds one thing.
	var changed: bool = true
	while changed:
		changed = false
		for h: String in things:
			if pairs.has(h) or not taken.has(h):
				continue
			var taker: String = taken[h]
			taken.erase(h)
			pairs.erase(taker)
			changed = true
	return pairs


func _notebook_of(e: Entry) -> String:
	for nb in state.library:
		if nb.entries.has(e):
			return nb.id
	return ""


func _find_entry(notebook_id: String, thing_id: String) -> Entry:
	for nb in state.library:
		if nb.id != notebook_id:
			continue
		for e in nb.entries:
			if e.thing.id == thing_id:
				return e
	return null
