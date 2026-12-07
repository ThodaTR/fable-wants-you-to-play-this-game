class_name RoundView
extends Node2D
## A round on the page (spec 4, 4a): shows what is said, moves the stranger and turns what
## "ben" does into Round events. The rules live in Round; this node only draws and forwards.

## "gidiyorum" was said: the caller starts the task (saves, opens the task screen).
signal going
## The town memory changed (a stranger was spoken to, things were swapped): save it.
signal changed
## "yoruldum" was said to this tanıdık (spec 6a): the caller runs the end of the day.
signal tired(to: Stranger)

## What is said: pack keys (LangPack.text).
const QUESTION: String = "question"
const WHICH: String = "which"
const RIGHT: String = "right"
const WRONG: String = "wrong"
const NEVER_MIND: String = "never_mind"
const NOTHING_LEFT: String = "nothing_else"

## "ben" touches a stranger when its letters come this close.
const TOUCH_DISTANCE: float = 40.0
const ASK_SECONDS: float = 1.5
const QUESTION_STAYS: float = 4.5
const AFTER_LINE: float = 0.8
const WHICH_SECONDS: float = 1.4
const SAY_SECONDS: float = 3.2
const RIGHT_PAUSE: float = 1.2
const STAND_SECONDS: float = 1.0
## How close to a letter "ben" must be to stand in a calligram.
const GUESS_REACH: float = 6.0
const OFFER_REACH: float = 30.0
## Letters of the calligram "ben" stands in fill this much just before the guess.
const REACT_FILL: float = 0.35
## Free paper kept between the stranger and "ben" while it follows.
const FOLLOW_GAP: float = 80.0
const STRANGER_SPEED: float = 240.0
## Paper the stranger keeps from "ben" while it waits.
const KEEP_APART: float = 36.0
const SAY_WIDTH: float = 460.0
const LINE_WIDTH: float = 520.0
const SPEECH_GAP: float = 34.0
const PIN_WIDTH: float = 900.0
const PIN_MARGIN: float = 40.0
const PIN_TOP: float = 30.0
const PIN_SECONDS: float = 0.9
const VIEW_MARGIN: float = 24.0
## Speakers, for one sentence each at a time.
const BEN: String = "ben"
const STRANGER: String = "stranger"
## How far back (along the trail) the following stranger stays, against how far aside.
const FOLLOW_BACK: float = 0.35

var page: Page = null
var game_round: Round = null
var ending: Ending = null
var stranger: Stranger = null
## "yoruldum" on free paper beside a tanıdık, and the tanıdık it is said to.
var _tired_word: WordNode = null
## Where the round's stranger stood when it was asked (it walks back there afterwards).
var _stood: Vector2 = Vector2.INF
var _tired_to: Stranger = null
var _tired_stand: float = 0.0
var _tired_said: bool = false
var _announce: Speech = null
var _question: Speech = null
var _line: Speech = null
var _pinned: Speech = null
var _pin_layer: CanvasLayer = null
var _offer: TaskOffer = null
var _offer_ready: bool = false
var _following: bool = false
var _walk_to: Vector2 = Vector2.INF
var _stand_on: Calligram = null
var _stand: float = 0.0
var _spoken: Array[Speech] = []
var _tweens: Array[Tween] = []
var _last_lived: String = ""
## Which way "ben" last moved (the stranger walks beside its trail).
var _ben_dir: Vector2 = Vector2.ZERO
var _ben_last: Vector2 = Vector2.INF
## Which side of the trail the stranger walks on (+1 / -1).
var _side: float = 1.0
## The last sentence of each speaker (BEN, STRANGER).
var _last_said: Dictionary = {}


func setup(owner_page: Page, the_round: Round) -> void:
	page = owner_page
	game_round = the_round


func _ready() -> void:
	z_index = Stranger.Z_SAID # what is said stays over the people it is said by
	_pin_layer = CanvasLayer.new()
	_pin_layer.layer = 5
	add_child(_pin_layer)


func _process(delta: float) -> void:
	var p: Vector2 = page.walker.global_position
	if _ben_last.is_finite() and _ben_last.distance_to(p) > 0.5:
		_ben_dir = (p - _ben_last).normalized()
	_ben_last = p
	match game_round.phase:
		Round.Phase.IDLE:
			_check_touch()
			if game_round.phase == Round.Phase.IDLE:
				_check_tired(p, delta)
		Round.Phase.GUESS:
			if _following:
				_follow(delta)
			_check_guess(p, delta)
		Round.Phase.TASK:
			_walk_stranger(delta)
			_check_offer(p)


# --- Asking and listening ---

func _check_touch() -> void:
	var ben: Rect2 = page.walker.word_rect()
	for s in page.town.strangers:
		if _near(ben, s) and game_round.touch(s.home) == "ask":
			_start(s)
			return


func _near(ben: Rect2, s: Stranger) -> bool:
	for gp in s.glyph_points():
		var q: Vector2 = gp[0]
		var d: Vector2 = Vector2(maxf(maxf(ben.position.x - q.x, q.x - ben.end.x), 0.0),
				maxf(maxf(ben.position.y - q.y, q.y - ben.end.y), 0.0))
		if d.length() <= TOUCH_DISTANCE + float(gp[1]) * 0.4:
			return true
	return false


# --- "yoruldum" (spec 6a): only to a tanıdık, between rounds ---

const TIRED_SIZE: int = 34
const TIRED_GAP: float = 40.0
## "yoruldum" goes when "ben" walks this far from the tanıdık.
const TIRED_LEAVE: float = 420.0


func _check_tired(p: Vector2, delta: float) -> void:
	if _tired_said or ending == null:
		return
	if _tired_word == null:
		if not ending.can_say_tired(game_round):
			return
		var ben: Rect2 = page.walker.word_rect()
		for s in page.town.strangers:
			if s.known and _near(ben, s):
				_show_tired(s)
				return
		return
	if not is_instance_valid(_tired_to) or _tired_to.global_position.distance_to(p) > TIRED_LEAVE \
			or not ending.can_say_tired(game_round):
		_hide_tired()
		return
	Speech.clear_under(_tired_word, _tired_word.local_bounds().grow(-TIRED_SIZE * 0.3), _tired_word.modulate.a)
	var on: bool = _tired_word.touches(_tired_word.to_local(p), TaskOffer.ON_WORD) and not page.walker.is_walking()
	_tired_stand = _tired_stand + delta if on else 0.0
	_tired_word.fill = smoothstep(0.0, 1.0, _tired_stand / STAND_SECONDS)
	if _tired_stand >= STAND_SECONDS:
		_tired_said = true
		var to: Stranger = _tired_to
		_hide_tired()
		tired.emit(to)


func _show_tired(s: Stranger) -> void:
	_tired_to = s
	_tired_stand = 0.0
	_tired_word = WordNode.new()
	_tired_word.text = LangPack.text("tired")
	_tired_word.font_size = TIRED_SIZE
	var size: Vector2 = _tired_word.local_bounds().size
	var r: Rect2 = s.global_bounds()
	var spot: Vector2 = FreeSpot.beside(r, size, TIRED_GAP, _bounds(), _points(), _avoid(), ["left", "right", "below", "above"])
	_tired_word.position = spot + size * 0.5
	_tired_word.modulate.a = 0.0
	add_child(_tired_word)
	create_tween().tween_property(_tired_word, "modulate:a", 1.0, 0.6)


func _hide_tired() -> void:
	if is_instance_valid(_tired_word):
		WordNode.drop_zone(_tired_word.get_instance_id())
		var w: WordNode = _tired_word
		var t: Tween = w.create_tween()
		t.tween_property(w, "modulate:a", 0.0, 0.5)
		t.tween_callback(w.queue_free)
	_tired_word = null
	_tired_to = null


## The tanıdık speaks during the end of the day (Main drives the order).
func say_as(s: Stranger, text: String, seconds: float) -> Speech:
	var r: Rect2 = s.global_bounds().grow(-Stranger.FONT_SIZE * 0.4) if is_instance_valid(s) else page.walker.word_rect()
	return _say(text, r, seconds, STRANGER)


## A sentence pinned at the top of the screen for a while (import verdicts).
func announce(text: String, seconds: float) -> void:
	if is_instance_valid(_announce):
		_announce.fade_out()
	var view: Vector2 = get_viewport_rect().size
	_announce = Speech.said(text, minf(PIN_WIDTH, view.x - PIN_MARGIN * 2.0))
	_announce.position = Vector2((view.x - _announce.size.x) * 0.5, PIN_TOP)
	_pin_layer.add_child(_announce)
	_announce.say_for(seconds)


func _start(s: Stranger) -> void:
	_hide_tired()
	_clear()
	stranger = s
	_stood = s.global_position
	s.set_known(true)
	page.walker.stop()
	changed.emit()
	_question = _say(LangPack.text(QUESTION), page.walker.word_rect(), QUESTION_STAYS, BEN)
	_later(ASK_SECONDS, _read_line)


func _read_line() -> void:
	game_round.asked()
	if game_round.phase != Round.Phase.LISTEN or stranger == null:
		return
	if game_round.has_no_line():
		# Nothing to read, nothing to guess: it walks straight to the calligram (spec 6a).
		game_round.skip_guess()
		_say(LangPack.text("no_line"), _stranger_rect(), SAY_SECONDS + 2.0)
		var target: Calligram = page.town.calligram_for(game_round.entry.thing.id)
		_walk_to = _spot_by(target) if target != null else Vector2.INF
		_offer_ready = true
		return
	_line = Speech.line(game_round.entry, LINE_WIDTH)
	_line.position = FreeSpot.beside(_stranger_rect(), _line.size, SPEECH_GAP, _bounds(), _points(), _avoid())
	add_child(_line)
	_line.revealed.connect(func() -> void: _later(AFTER_LINE, _which))
	_line.reveal_letters()


func _which() -> void:
	if game_round.phase != Round.Phase.LISTEN:
		return
	_say(LangPack.text(WHICH), _stranger_rect(), SAY_SECONDS)
	_later(WHICH_SECONDS, _begin_guess)


func _begin_guess() -> void:
	if game_round.phase != Round.Phase.LISTEN:
		return
	game_round.listened()
	_pin_line()
	_following = true
	_stand_on = null
	_stand = 0.0


## The line moves to the top of the screen and stays there while the player looks.
func _pin_line() -> void:
	var view: Vector2 = get_viewport_rect().size
	var sp: Speech = Speech.line(game_round.entry, minf(PIN_WIDTH, view.x - PIN_MARGIN * 2.0))
	var target: Vector2 = Vector2((view.x - sp.size.x) * 0.5, PIN_TOP)
	sp.position = target
	if is_instance_valid(_line):
		sp.position = get_viewport().get_canvas_transform() * _line.position
		_line.fade_out()
		_line = null
	_pin_layer.add_child(sp)
	create_tween().tween_property(sp, "position", target, PIN_SECONDS) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pinned = sp


# --- Guessing ---

func _check_guess(p: Vector2, delta: float) -> void:
	var on: Calligram = null
	for c in page.town.calligrams:
		if game_round.can_guess(c.thing.id) and c.touches(p, GUESS_REACH):
			on = c
			break
	if on != _stand_on:
		_react(_stand_on, 0.0)
		_stand_on = on
		_stand = 0.0
	if on == null:
		return
	_stand = 0.0 if page.walker.is_walking() else _stand + delta
	_react(on, REACT_FILL * smoothstep(0.0, 1.0, _stand / STAND_SECONDS))
	if _stand >= STAND_SECONDS:
		_guess(on)


func _react(c: Calligram, amount: float) -> void:
	if c == null:
		return
	for w in c.words:
		w.fill = amount


func _guess(c: Calligram) -> void:
	_stand_on = null
	for w in c.words:
		w.fill_to(0.0, 0.5)
	var right: bool = game_round.guess(c.thing.id)
	_following = false
	if is_instance_valid(_pinned):
		_pinned.fade_out()
	_pinned = null
	if right:
		_say(LangPack.text(RIGHT), _stranger_rect(), SAY_SECONDS)
		page.walker.hop()
		_offer_ready = false
		_later(RIGHT_PAUSE, func() -> void: _offer_ready = true)
	else:
		_say(LangPack.text(WRONG), _stranger_rect(), SAY_SECONDS + 1.5)
		var target: Calligram = page.town.calligram_for(game_round.entry.thing.id)
		_walk_to = _spot_by(target) if target != null else Vector2.INF
		_offer_ready = true


# --- The task ---

func _check_offer(p: Vector2) -> void:
	if _offer != null or not _offer_ready:
		return
	var c: Calligram = page.town.calligram_for(game_round.entry.thing.id)
	if c != null and not c.touches(p, OFFER_REACH):
		return
	var view: Rect2 = _bounds()
	var anchor: Rect2 = page.walker.word_rect()
	if c != null:
		var visible_part: Rect2 = c.global_bounds().intersection(view.grow(-60.0))
		if visible_part.has_area():
			anchor = visible_part
	_hush(STRANGER) # the task sentence is the stranger's: its last sentence goes
	_offer = TaskOffer.new()
	_offer.walker = page.walker
	_offer.setup(LangPack.local(game_round.entry.thing).task, page.walker.word_rect(), anchor, view, _points(), _avoid())
	_offer.chosen.connect(_on_chosen)
	add_child(_offer)


func _on_chosen(word: String) -> void:
	if word == TaskOffer.GO:
		going.emit()
		return
	_offer.fade_out()
	_offer = null
	_offer_ready = false
	_say(LangPack.text(NEVER_MIND), _stranger_rect(), SAY_SECONDS)
	var mine: Vector2 = stranger.global_position
	var others: Array[Stranger] = page.town.strangers.duplicate()
	others.sort_custom(func(a: Stranger, b: Stranger) -> bool:
		return a.global_position.distance_to(mine) < b.global_position.distance_to(mine))
	var order: Array[String] = []
	for s in others:
		order.append(s.home)
	var swapped: String = game_round.decline(order)
	_sync_strangers()
	changed.emit()
	_walk_to = Vector2.INF
	if swapped != "":
		_later(1.6, _read_line)
	else:
		var rect: Rect2 = _stranger_rect()
		_later(1.4, func() -> void: _say(LangPack.text(NOTHING_LEFT), rect, SAY_SECONDS))
		stranger = null


## After a swap each stranger reads what it now holds.
func _sync_strangers() -> void:
	for s in page.town.strangers:
		var tid: String = game_round.held_thing(s.home)
		var e: Entry = game_round.entry_for(tid)
		s.entry = e if e != null else game_round.any_entry(tid)


## The task is done and written: the page is back, nothing of the round stays.
func finish(thing_id: String = "") -> void:
	_clear()
	if is_instance_valid(stranger) and _stood.is_finite():
		# Back to where it stood before the round, off the calligram's letters.
		var t: Tween = stranger.create_tween()
		t.tween_property(stranger, "global_position", _stood,
				stranger.global_position.distance_to(_stood) / STRANGER_SPEED).set_trans(Tween.TRANS_SINE)
	stranger = null
	_stood = Vector2.INF
	_last_lived = thing_id


func _clear() -> void:
	for t in _tweens:
		if t.is_valid():
			t.kill()
	_tweens.clear()
	for sp: Variant in [_question, _line, _pinned]:
		if is_instance_valid(sp):
			(sp as Speech).fade_out()
	_question = null
	_line = null
	_pinned = null
	if is_instance_valid(_offer):
		_offer.fade_out()
	_offer = null
	_offer_ready = false
	_following = false
	_walk_to = Vector2.INF
	_react(_stand_on, 0.0)
	_stand_on = null


# --- The stranger ---

func _follow(delta: float) -> void:
	if stranger == null:
		return
	var p: Vector2 = page.walker.global_position
	var d: Vector2 = stranger.global_position - p
	if d.length() < 1.0:
		d = -_ben_dir if _ben_dir != Vector2.ZERO else Vector2.LEFT
	if _ben_dir == Vector2.ZERO:
		return # "ben" has not moved yet: the stranger waits where it is
	# Beside the trail, a little behind, never on it (spec 3a). Keep the side it is on.
	var aside: Vector2 = _ben_dir.orthogonal()
	var along: float = d.dot(aside)
	if absf(along) > 20.0:
		_side = signf(along)
	var dir: Vector2 = (aside * _side - _ben_dir * FOLLOW_BACK).normalized()
	var reach: float = FOLLOW_GAP + _extent(page.walker.word_rect(), dir) + _extent(_stranger_rect(), dir)
	var target: Vector2 = p + dir * reach
	if stranger.global_position.distance_to(target) > 6.0:
		stranger.global_position = stranger.global_position.move_toward(target, STRANGER_SPEED * delta)


## After a wrong guess the stranger walks to the right calligram; then it only keeps a
## little paper between itself and "ben".
func _walk_stranger(delta: float) -> void:
	if stranger == null:
		return
	if _walk_to.is_finite():
		stranger.global_position = stranger.global_position.move_toward(_walk_to, STRANGER_SPEED * delta)
		if stranger.global_position.distance_to(_walk_to) < 1.0:
			_walk_to = Vector2.INF
		return
	var p: Vector2 = page.walker.global_position
	var d: Vector2 = stranger.global_position - p
	var dir: Vector2 = d.normalized() if d.length() > 1.0 else Vector2.RIGHT
	var reach: float = KEEP_APART + _extent(page.walker.word_rect(), dir) + _extent(_stranger_rect(), dir)
	if d.length() < reach - 4.0:
		stranger.global_position = stranger.global_position.move_toward(p + dir * reach, STRANGER_SPEED * delta)


## Free paper beside the calligram's letter nearest to the stranger, on the stranger's side.
func _spot_by(c: Calligram) -> Vector2:
	var from: Vector2 = stranger.global_position
	var best: Vector2 = c.centre()
	for gp in c.glyph_points():
		if (gp[0] as Vector2).distance_to(from) < best.distance_to(from):
			best = gp[0]
	var dir: Vector2 = (from - best).normalized() if from.distance_to(best) > 1.0 else Vector2.RIGHT
	var size: Vector2 = _stranger_rect().size
	var want: Vector2 = best + dir * (_extent(_stranger_rect(), dir) + 30.0)
	var points: Array = []
	var avoid: Array[Rect2] = []
	for g in page.town.all_groups():
		if g == stranger:
			continue
		if g is Stranger:
			avoid.append(g.global_bounds())
		else:
			points.append_array(g.glyph_points())
	var page_rect: Rect2 = Rect2(Vector2.ZERO, TownLayout.PAGE_SIZE).grow(-40.0)
	var p: Vector2 = FreeSpot.nearest_free(want, size, page_rect, points, avoid)
	if p.is_finite():
		return p + size * 0.5 - (_stranger_rect().get_center() - stranger.global_position)
	return want.clamp(page_rect.position, page_rect.end)


## Half the size of a rectangle measured along a direction.
static func _extent(r: Rect2, dir: Vector2) -> float:
	return absf(dir.x) * r.size.x * 0.5 + absf(dir.y) * r.size.y * 0.5


func _stranger_rect() -> Rect2:
	if stranger == null:
		return page.walker.word_rect()
	var r: Rect2 = stranger.words[0].local_bounds()
	r.position += stranger.global_position
	return r.grow(-Stranger.FONT_SIZE * 0.2)


# --- Speech placement ---

## One sentence per speaker at a time (spec 3a): a new one fades the speaker's last one.
## `who` is BEN or STRANGER.
func _say(text: String, speaker: Rect2, seconds: float, who: String = STRANGER) -> Speech:
	_hush(who)
	var sp: Speech = Speech.said(text, SAY_WIDTH)
	sp.position = FreeSpot.beside(speaker, sp.size, SPEECH_GAP, _bounds(), _points(), _avoid())
	add_child(sp)
	sp.say_for(seconds)
	_spoken.append(sp)
	_last_said[who] = sp
	return sp


## The speaker's last sentence fades now.
func _hush(who: String) -> void:
	var old: Variant = _last_said.get(who)
	if is_instance_valid(old):
		(old as Speech).fade_out()
	_last_said.erase(who)


func _bounds() -> Rect2:
	var page_rect: Rect2 = Rect2(Vector2.ZERO, TownLayout.PAGE_SIZE)
	return page.view_rect().grow(-VIEW_MARGIN).intersection(page_rect)


func _points() -> Array:
	var out: Array = []
	for c in page.town.all_groups():
		out.append_array(c.glyph_points())
	return out


func _avoid() -> Array[Rect2]:
	var out: Array[Rect2] = [page.walker.word_rect().grow(8.0)]
	if stranger != null:
		out.append(_stranger_rect().grow(8.0))
	var alive: Array[Speech] = []
	for sp: Variant in _spoken:
		if is_instance_valid(sp):
			alive.append(sp)
			out.append((sp as Speech).rect().grow(Speech.PAD))
	_spoken = alive
	for sp: Variant in [_question, _line]:
		if is_instance_valid(sp):
			out.append((sp as Speech).rect().grow(Speech.PAD))
	if is_instance_valid(_pinned):
		var to_page: Transform2D = get_viewport().get_canvas_transform().affine_inverse()
		out.append(to_page * _pinned.rect().grow(Speech.PAD))
	return out


func _later(seconds: float, cb: Callable) -> void:
	var t: Tween = create_tween()
	t.tween_interval(seconds)
	t.tween_callback(cb)
	_tweens.append(t)


# --- Debug harness ---

## Page points the self-play script can walk to.
func debug_targets() -> Dictionary:
	var out: Dictionary = {}
	var p: Vector2 = page.walker.global_position
	if game_round.entry != null:
		var right: Calligram = page.town.calligram_for(game_round.entry.thing.id)
		if right != null:
			out["right"] = _nearest_glyph([right], p)
		var wrong: Array[Calligram] = []
		for c in page.town.calligrams:
			if c != right and not c.is_filled():
				wrong.append(c)
		out["wrong"] = _nearest_glyph(wrong, p)
	var last: Calligram = page.town.calligram_for(_last_lived)
	if last != null:
		out["last"] = _quiet_glyph(last)
	if is_instance_valid(_offer):
		out["gidiyorum"] = _offer.word_point(TaskOffer.GO)
		out["bunu"] = _offer.word_point(TaskOffer.DECLINE)
	var best: float = INF
	var best_known: float = INF
	for s in page.town.strangers:
		var d: float = s.global_position.distance_to(p)
		if not game_round.is_quiet(s.home) and d < best:
			best = d
			out["stranger"] = s.global_position
		if s.known and game_round.is_quiet(s.home) and d < best_known:
			best_known = d
			out["tanidik"] = s.global_position
		if s.entry != null and s.entry.line == "" and not game_round.is_quiet(s.home):
			out["lineless"] = s.global_position
		if s in page.walked_in and s.entry != null and s.entry.line != "" and not game_round.is_quiet(s.home) \
				and not out.has("imported"):
			out["imported"] = s.global_position
		if s.entry != null and s.entry.line != "" and s.entry.thing.lang not in ["", LangPack.current_code()] \
				and not game_round.is_quiet(s.home) and not out.has("foreign"):
			out["foreign"] = s.global_position # a line from a notebook in another language
	if is_instance_valid(_tired_word):
		out["yoruldum"] = _tired_word.global_position
		if is_instance_valid(_tired_to): # a step back from the tanıdık, away from the word
			var c: Vector2 = _tired_to.global_bounds().get_center()
			var away: Vector2 = (c - _tired_word.global_position).normalized()
			var reach: float = _tired_to.global_bounds().size.length() * 0.5 + 70.0
			# Inside the page, as far as possible from both the tanıdık and the word.
			var inside: Rect2 = Rect2(Vector2.ZERO, TownLayout.PAGE_SIZE).grow(-120.0)
			var best_gap: float = -INF
			for dir: Vector2 in [away, away.orthogonal(), -away.orthogonal(), (away + away.orthogonal()).normalized(),
					(away - away.orthogonal()).normalized()]:
				var q: Vector2 = (c + dir * reach).clamp(inside.position, inside.end)
				var gap: float = minf(q.distance_to(c), q.distance_to(_tired_word.global_position))
				if gap > best_gap:
					best_gap = gap
					out["tired_away"] = q
	return out


## The letter of a calligram farthest from every stranger (to stand in it undisturbed).
func _quiet_glyph(c: Calligram) -> Vector2:
	var best: Vector2 = Vector2.INF
	var best_gap: float = -1.0
	for gp in c.glyph_points():
		var gap: float = INF
		for s in page.town.strangers:
			gap = minf(gap, s.global_position.distance_to(gp[0]))
		if gap > best_gap:
			best_gap = gap
			best = gp[0]
	return best


func _nearest_glyph(groups: Array[Calligram], p: Vector2) -> Vector2:
	var best: Vector2 = Vector2.INF
	for c in groups:
		for gp in c.glyph_points():
			if (gp[0] as Vector2).distance_to(p) < best.distance_to(p):
				best = gp[0]
	return best


func debug_state() -> Dictionary:
	return {
		"stranger_text": stranger.words[0].text if stranger != null else "",
		"stranger_at": [snappedf(stranger.global_position.x, 0.1), snappedf(stranger.global_position.y, 0.1)] if stranger != null else [],
		"following": _following,
		"pinned": is_instance_valid(_pinned),
		"offer": is_instance_valid(_offer),
		"tired_word": is_instance_valid(_tired_word),
		"line_revealing": is_instance_valid(_line) and _line.is_revealing(),
		"strangers": page.town.strangers.map(func(s: Stranger) -> String:
			return "%s:%s" % [s.words[0].text, s.entry.thing.name if s.entry != null else "?"]),
	}
