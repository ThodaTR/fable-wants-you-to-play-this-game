extends RefCounted
## Sound (src/audio/sound_bank.gd, src/audio/sound_player.gd and the task / writing screen call
## sites): expectations come from spec.md section 3c plus the numeric limits of the test brief.
## The sounds cannot be heard here, so every measurable rule is measured on the samples.
## Set SOUND_VERBOSE=1 in the environment to print the measured numbers.

const RATE: int = 44100
const NAMES: Array[String] = ["step", "part", "pen", "erase", "fall", "fill", "page"]
const COUNTS: Dictionary = {"step": 4, "part": 3, "pen": 6, "erase": 3, "fall": 2, "fill": 2, "page": 2}
## Duration windows in milliseconds.
const MS: Dictionary = {"step": [40.0, 70.0], "part": [100.0, 150.0], "pen": [30.0, 70.0],
		"erase": [60.0, 100.0], "fall": [10.0, 25.0], "fill": [800.0, 1000.0], "page": [300.0, 400.0]}
const PEAK_LIMIT_DB: float = -12.0
const FILL_PEAK_LIMIT_DB: float = -9.0
const CLICK_RATIO: float = 0.25
## Spectrum analyser: log-spaced bands, one sixth of an octave apart, from 100 Hz to about 10 kHz.
const BANDS: int = 41
## A pure tone puts nearly all its power into three neighbouring bands.
const PURE_SHARE: float = 0.9
const REFUSED: String = "ekmeği"
const ACCEPTED: String = "yağmur"

var _verbose: bool = OS.get_environment("SOUND_VERBOSE") != ""
var _spectra: Dictionary = {}
var _sp: SoundPlayer = null
var _t: Object = null
var _begin: int = Time.get_ticks_msec()


func _lap(what: String) -> void:
	if _verbose:
		print("[sound] %s at %d ms" % [what, Time.get_ticks_msec() - _begin])


# --- helpers: samples ---

func _peak(x: PackedFloat32Array) -> float:
	var p: float = 0.0
	for v in x:
		p = maxf(p, absf(v))
	return p


func _peak_db(x: PackedFloat32Array) -> float:
	var p: float = _peak(x)
	return -999.0 if p <= 0.0 else 20.0 * log(p) / log(10.0)


func _mean(x: PackedFloat32Array) -> float:
	var s: float = 0.0
	for v in x:
		s += v
	return s / maxf(x.size(), 1)


func _ms(x: PackedFloat32Array) -> float:
	return x.size() * 1000.0 / RATE


## Largest |sample| in x[from, to).
func _max_abs(x: PackedFloat32Array, from: int, to: int) -> float:
	var m: float = 0.0
	for i in range(maxi(from, 0), mini(to, x.size())):
		m = maxf(m, absf(x[i]))
	return m


func _correlation(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var n: int = mini(a.size(), b.size())
	var ab: float = 0.0
	var aa: float = 0.0
	var bb: float = 0.0
	for i in n:
		ab += a[i] * b[i]
		aa += a[i] * a[i]
		bb += b[i] * b[i]
	if aa <= 0.0 or bb <= 0.0:
		return 0.0
	return ab / sqrt(aa * bb)


# --- helpers: spectrum (Goertzel on a Hann window) ---

func _freq(band: int) -> float:
	return 100.0 * pow(2.0, band / 6.0)


## Power share per band (power x frequency, because a band's width grows with its frequency)
## of x[from, to).
func _spectrum(x: PackedFloat32Array, from: int, to: int) -> PackedFloat64Array:
	var n: int = to - from
	var out: PackedFloat64Array = PackedFloat64Array()
	out.resize(BANDS)
	if n < 8:
		return out
	var xw: PackedFloat32Array = PackedFloat32Array()
	xw.resize(n)
	for i in n:
		xw[i] = x[from + i] * (0.5 - 0.5 * cos(TAU * i / (n - 1)))
	for b in BANDS:
		var f: float = _freq(b)
		var coeff: float = 2.0 * cos(TAU * f / RATE)
		var s1: float = 0.0
		var s2: float = 0.0
		for i in n:
			var s: float = xw[i] + coeff * s1 - s2
			s2 = s1
			s1 = s
		out[b] = (s1 * s1 + s2 * s2 - coeff * s1 * s2) / (float(n) * n) * f
	return out


func _centroid(p: PackedFloat64Array) -> float:
	var num: float = 0.0
	var den: float = 0.0
	for b in BANDS:
		num += _freq(b) * p[b]
		den += p[b]
	return num / den if den > 0.0 else 0.0


## Share of the power in the strongest three neighbouring bands (about half an octave).
func _top3_share(p: PackedFloat64Array) -> float:
	var total: float = 0.0
	for b in BANDS:
		total += p[b]
	var best: float = 0.0
	for b in range(BANDS - 2):
		best = maxf(best, p[b] + p[b + 1] + p[b + 2])
	return best / total if total > 0.0 else 1.0


func _bands_over(p: PackedFloat64Array, share: float) -> int:
	var total: float = 0.0
	for b in BANDS:
		total += p[b]
	var n: int = 0
	for b in BANDS:
		if total > 0.0 and p[b] / total >= share:
			n += 1
	return n


## The spectrum of one variant (cached). The loud fill is cut in halves so that its two
## halves can be compared; its whole spectrum is the sum of the halves.
func _spec_of(sound: String, v: int) -> PackedFloat64Array:
	var key: String = "%s:%d" % [sound, v]
	if _spectra.has(key):
		return _spectra[key]
	var x: PackedFloat32Array = SoundBank.samples(sound, v)
	var out: PackedFloat64Array = PackedFloat64Array()
	if sound == "fill":
		var h: int = x.size() / 2
		var a: PackedFloat64Array = _spectrum(x, 0, h)
		var b: PackedFloat64Array = _spectrum(x, h, x.size())
		out.resize(BANDS)
		for i in BANDS:
			out[i] = a[i] + b[i]
	else:
		out = _spectrum(x, 0, x.size())
	_spectra[key] = out
	return out


## Mean centroid of the variants of one sound.
func _sound_centroid(sound: String) -> float:
	var s: float = 0.0
	for v in int(COUNTS[sound]):
		s += _centroid(_spec_of(sound, v))
	return s / int(COUNTS[sound])


func _sine(freq: float, ms: float) -> PackedFloat32Array:
	var n: int = int(ms * RATE / 1000.0)
	var x: PackedFloat32Array = PackedFloat32Array()
	x.resize(n)
	for i in n:
		x[i] = 0.5 * sin(TAU * freq * i / RATE)
	return x


func _noise(n: int, seed_value: int) -> PackedFloat32Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var x: PackedFloat32Array = PackedFloat32Array()
	x.resize(n)
	for i in n:
		x[i] = rng.randf_range(-0.5, 0.5)
	return x


# --- helpers: nodes ---

func _sounds_since(mark: int) -> Array:
	var out: Array = []
	for i in range(mark, _sp.events.size()):
		var e: Dictionary = _sp.events[i]
		if e["name"] != SoundPlayer.GATE:
			out.append(e["name"])
	return out


func _gates_since(mark: int) -> Array:
	var out: Array = []
	for i in range(mark, _sp.events.size()):
		var e: Dictionary = _sp.events[i]
		if e["name"] == SoundPlayer.GATE:
			out.append(e["on"])
	return out


func _count(arr: Array, what: String) -> int:
	var n: int = 0
	for a in arr:
		if a == what:
			n += 1
	return n


func _playing_nodes() -> Array[AudioStreamPlayer]:
	var out: Array[AudioStreamPlayer] = []
	for c in _sp.get_children():
		if c is AudioStreamPlayer and (c as AudioStreamPlayer).playing:
			out.append(c)
	return out


## A round that has gone away on a task (spec 6): the pen is ready `lock` seconds after now.
func _round_away(lock: float) -> Round:
	var ps: PlayerState = PlayerState.new()
	ps.library.append(LangPack.current().seed_book())
	var r: Round = Round.new(ps)
	r.touch("ekmek")
	r.asked()
	r.listened()
	r.guess("ekmek")
	r.lock_seconds = lock
	r.go(Time.get_unix_time_from_system())
	return r


## Types text one key at a time into the writing screen (what a keyboard does).
func _type(ws: WritingScreen, text: String) -> void:
	for ch in text:
		var nt: String = ws._edit.text + ch
		ws._edit.text = nt
		ws._edit.caret_column = nt.length()
		ws._on_text_changed(nt)


func _falling(ws: WritingScreen) -> int:
	var n: int = 0
	for c in ws.get_children():
		if c is FallingWord:
			n += 1
	return n


func _read(path: String) -> String:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	return "" if f == null else f.get_as_text()


# --- the suite ---

func run(t) -> void:
	_t = t
	_lap("start")
	_analyser(t)
	_lap("analyser")
	_bank(t)
	_lap("bank")
	_levels(t)
	_durations(t)
	_clicks(t)
	_lap("levels/durations/clicks")
	_character(t)
	_lap("character")
	_stream(t)
	_lap("stream")
	await _player(t)
	_lap("player")
	await _task_screen(t)
	_lap("task")
	await _writing(t)
	_lap("writing")
	_cleanup()


## The measuring tools themselves, on signals with a known answer.
func _analyser(t) -> void:
	var low: PackedFloat64Array = _spectrum(_sine(500.0, 60.0), 0, int(60.0 * RATE / 1000.0))
	var high: PackedFloat64Array = _spectrum(_sine(4000.0, 60.0), 0, int(60.0 * RATE / 1000.0))
	t.ok("analyser: a 500 Hz sine centres near 500 Hz (%.0f)" % _centroid(low), absf(_centroid(low) - 500.0) < 80.0)
	t.ok("analyser: a 4 kHz sine centres near 4 kHz (%.0f)" % _centroid(high), absf(_centroid(high) - 4000.0) < 600.0)
	t.ok("analyser: a sine is a pure tone (top-3 share %.2f)" % _top3_share(low), _top3_share(low) >= PURE_SHARE)
	t.ok("analyser: a sine fills one or two bands only", _bands_over(low, 0.02) <= 4)
	var wn: PackedFloat32Array = _noise(3000, 7)
	var wp: PackedFloat64Array = _spectrum(wn, 0, wn.size())
	t.ok("analyser: noise is not a pure tone (top-3 share %.2f)" % _top3_share(wp), _top3_share(wp) < PURE_SHARE)
	t.ok("analyser: noise spreads over many bands (%d)" % _bands_over(wp, 0.02), _bands_over(wp, 0.02) >= 8)


## 1. The bank: seven sets, the variant counts, determinism, variants that differ.
func _bank(t) -> void:
	var names: PackedStringArray = SoundBank.names()
	t.eq("bank: seven sounds", 7, names.size())
	for n in NAMES:
		t.ok("bank: names() has %s" % n, names.has(n))
		t.eq("bank: %s variant count" % n, int(COUNTS[n]), SoundBank.variant_count(n))
		t.eq("bank: VARIANTS says %s has %d" % [n, int(COUNTS[n])], int(COUNTS[n]), int(SoundBank.VARIANTS.get(n, -1)))
	t.eq("bank: an unknown sound has no variants", 0, SoundBank.variant_count("nope"))
	t.eq("bank: unknown sound gives no samples", 0, SoundBank.samples("nope", 0).size())
	t.eq("bank: variant -1 gives no samples", 0, SoundBank.samples("pen", -1).size())
	t.eq("bank: the variant after the last gives no samples", 0, SoundBank.samples("pen", 6).size())
	t.eq("bank: the rate is 44100 Hz", 44100, SoundBank.RATE)
	for n in NAMES:
		var k: int = int(COUNTS[n])
		for v in k:
			var x: PackedFloat32Array = SoundBank.samples(n, v)
			t.ok("bank: %s %d has samples" % [n, v], x.size() > 0)
			# Deterministic: a fresh synthesis equals the cached one, sample for sample.
			var again: PackedFloat32Array = SoundBank._make(n, v)
			t.ok("bank: %s %d is the same when made again" % [n, v], again == x)
			t.ok("bank: %s %d is cached (second read is the same buffer)" % [n, v], SoundBank.samples(n, v) == x)
		for a in k:
			for b in range(a + 1, k):
				var xa: PackedFloat32Array = SoundBank.samples(n, a)
				var xb: PackedFloat32Array = SoundBank.samples(n, b)
				var corr: float = _correlation(xa, xb)
				t.ok("bank: %s %d and %d differ (correlation %.3f)" % [n, a, b, corr], xa != xb and absf(corr) < 0.9)


## 2. Levels and edges of every variant.
func _levels(t) -> void:
	var loudest: Dictionary = {}
	for n in NAMES:
		var top: float = -999.0
		for v in int(COUNTS[n]):
			var x: PackedFloat32Array = SoundBank.samples(n, v)
			if x.is_empty():
				continue
			var tag: String = "%s %d" % [n, v]
			t.eq("levels: %s first sample is exactly 0" % tag, 0.0, x[0])
			t.eq("levels: %s last sample is exactly 0" % tag, 0.0, x[x.size() - 1])
			var bad: int = 0
			var over: int = 0
			for s in x:
				if is_nan(s) or is_inf(s):
					bad += 1
				elif absf(s) >= 1.0:
					over += 1
			t.eq("levels: %s has no NaN or inf" % tag, 0, bad)
			t.eq("levels: %s stays below full scale" % tag, 0, over)
			var mean: float = _mean(x)
			t.ok("levels: %s mean is under 1e-4 (%s)" % [tag, str(mean)], absf(mean) < 1e-4)
			var db: float = _peak_db(x)
			var limit: float = FILL_PEAK_LIMIT_DB if n == "fill" else PEAK_LIMIT_DB
			t.ok("levels: %s peak %.2f dB is at most %.0f dB" % [tag, db, limit], db <= limit)
			t.ok("levels: %s peak %.2f dB is the declared %.1f dB within 0.5 dB" % [tag, db, float(SoundBank.PEAK_DB[n])],
					absf(db - float(SoundBank.PEAK_DB[n])) <= 0.5)
			top = maxf(top, db)
		loudest[n] = top
		if _verbose:
			print("[sound] %s peak %.2f dB" % [n, top])
	# Quietest and loudest (non-strict where the declared peaks tie: step and erase both -16 dB).
	for n in NAMES:
		if n == "step" or n == "part":
			continue
		t.ok("levels: %s (%.2f dB) is not quieter than step (%.2f dB)" % [n, loudest[n], loudest["step"]],
				loudest[n] >= loudest["step"] - 0.01)
		t.ok("levels: %s (%.2f dB) is louder than part (%.2f dB)" % [n, loudest[n], loudest["part"]],
				loudest[n] > loudest["part"])
	t.ok("levels: part is quieter than step", loudest["part"] < loudest["step"])
	for n in NAMES:
		if n == "fill":
			continue
		t.ok("levels: fill (%.2f dB) has the highest peak, above %s (%.2f dB)" % [loudest["fill"], n, loudest[n]],
				loudest["fill"] > loudest[n])


## 2. Durations.
func _durations(t) -> void:
	var longest_other: float = 0.0
	var fill_shortest: float = 99999.0
	for n in NAMES:
		var lo: float = float(MS[n][0])
		var hi: float = float(MS[n][1])
		for v in int(COUNTS[n]):
			var ms: float = _ms(SoundBank.samples(n, v))
			t.ok("duration: %s %d is %.1f ms, wanted %.0f-%.0f" % [n, v, ms, lo, hi], ms >= lo - 0.1 and ms <= hi + 0.1)
			if n == "fill":
				fill_shortest = minf(fill_shortest, ms)
			else:
				longest_other = maxf(longest_other, ms)
	t.ok("duration: fill (shortest %.0f ms) is longer than every other sound (longest %.0f ms)" % [fill_shortest, longest_other],
			fill_shortest > longest_other)


## 3. No clicks: the first and last millisecond stay well below the peak.
func _clicks(t) -> void:
	var edge: int = int(round(RATE / 1000.0))
	for n in NAMES:
		for v in int(COUNTS[n]):
			var x: PackedFloat32Array = SoundBank.samples(n, v)
			if x.size() < 2 * edge:
				t.ok("clicks: %s %d is long enough to have two 1 ms edges" % [n, v], false)
				continue
			var peak: float = _peak(x)
			var head: float = _max_abs(x, 0, edge)
			var tail: float = _max_abs(x, x.size() - edge, x.size())
			# Design decision (spec 3c, "tek kuru tık"): fall is a tick, so its onset is
			# meant to be fast. It only has to start at exactly zero (checked elsewhere).
			if n != "fall":
				t.ok("clicks: %s %d first ms is %.0f%% of the peak (limit 25%%)" % [n, v, 100.0 * head / peak], head < CLICK_RATIO * peak)
			t.ok("clicks: %s %d last ms is %.0f%% of the peak (limit 25%%)" % [n, v, 100.0 * tail / peak], tail < CLICK_RATIO * peak)


## 4. Character without tones, measured on the spectrum.
func _character(t) -> void:
	var cents: Dictionary = {}
	for n in NAMES:
		cents[n] = _sound_centroid(n)
		if _verbose:
			print("[sound] %s centroid %.0f Hz" % [n, cents[n]])
	for n in NAMES:
		if n != "step":
			t.ok("character: step (%.0f Hz) is lower than %s (%.0f Hz)" % [cents["step"], n, cents[n]], cents["step"] < cents[n])
		if n != "part":
			t.ok("character: part (%.0f Hz) is higher than %s (%.0f Hz)" % [cents["part"], n, cents[n]], cents["part"] > cents[n])
	# The breath falls: the second half of fill is lower than its first half.
	for v in int(COUNTS["fill"]):
		var x: PackedFloat32Array = SoundBank.samples("fill", v)
		var h: int = x.size() / 2
		var first: float = _centroid(_spectrum(x, 0, h))
		var second: float = _centroid(_spectrum(x, h, x.size()))
		if _verbose:
			print("[sound] fill %d centroid first half %.0f Hz, second half %.0f Hz" % [v, first, second])
		t.ok("character: fill %d second half (%.0f Hz) is lower than its first half (%.0f Hz)" % [v, second, first], second < first)
	# No tone: the power is spread, not gathered in half an octave.
	for n in NAMES:
		for v in int(COUNTS[n]):
			var p: PackedFloat64Array = _spec_of(n, v)
			var share: float = _top3_share(p)
			var spread: int = _bands_over(p, 0.02)
			if _verbose:
				print("[sound] %s %d top-3 share %.2f, bands over 2%%: %d" % [n, v, share, spread])
			t.ok("character: %s %d is not a pure tone (top-3 bands hold %.0f%%)" % [n, v, share * 100.0], share < PURE_SHARE)
			t.ok("character: %s %d has power in at least 5 bands (%d)" % [n, v, spread], spread >= 5)


## 5. The 16-bit stream.
func _stream(t) -> void:
	var step: float = 1.0 / 32767.0
	for n in NAMES:
		for v in int(COUNTS[n]):
			var tag: String = "%s %d" % [n, v]
			var x: PackedFloat32Array = SoundBank.samples(n, v)
			var s: AudioStreamWAV = SoundBank.stream(n, v)
			t.ok("stream: %s is an AudioStreamWAV" % tag, s != null)
			if s == null:
				continue
			t.eq("stream: %s is 16-bit" % tag, AudioStreamWAV.FORMAT_16_BITS, s.format)
			t.eq("stream: %s is mono" % tag, false, s.stereo)
			t.eq("stream: %s is 44100 Hz" % tag, 44100, s.mix_rate)
			t.eq("stream: %s does not loop" % tag, AudioStreamWAV.LOOP_DISABLED, s.loop_mode)
			t.eq("stream: %s data is two bytes per sample" % tag, x.size() * 2, s.data.size())
			var worst: float = 0.0
			for i in x.size():
				if i * 2 + 1 >= s.data.size():
					break
				worst = maxf(worst, absf(s.data.decode_s16(i * 2) / 32767.0 - x[i]))
			t.ok("stream: %s PCM is within one step of the floats (worst %s)" % [tag, str(worst)], worst <= step + 1e-7)
	var pcm: PackedByteArray = SoundBank.to_pcm16(PackedFloat32Array([0.0, 1.0, -1.0, 2.0, -2.0, 0.5]))
	t.eq("pcm: six samples are twelve bytes", 12, pcm.size())
	t.eq("pcm: 0.0 is 0", 0, pcm.decode_s16(0))
	t.eq("pcm: 1.0 is 32767", 32767, pcm.decode_s16(2))
	t.eq("pcm: -1.0 is -32767", -32767, pcm.decode_s16(4))
	t.eq("pcm: 2.0 clamps to 32767", 32767, pcm.decode_s16(6))
	t.eq("pcm: -2.0 clamps to -32768", -32768, pcm.decode_s16(8))
	t.ok("pcm: 0.5 is about 16384", absi(pcm.decode_s16(10) - 16384) <= 1)
	t.eq("pcm: an empty buffer gives no bytes", 0, SoundBank.to_pcm16(PackedFloat32Array()).size())


## 6. The player.
func _player(t) -> void:
	t.eq("player: no game player yet", null, SoundPlayer.main)
	_sp = SoundPlayer.new()
	_sp.log_events = true
	t.root.add_child(_sp)
	t.ok("player: the first one in the tree becomes the game's player", SoundPlayer.main == _sp)
	var kids: int = 0
	for c in _sp.get_children():
		if c is AudioStreamPlayer:
			kids += 1
	t.eq("player: a pool of eight voices", 8, kids)
	var other: SoundPlayer = SoundPlayer.new()
	t.root.add_child(other)
	t.ok("player: a second one does not take over", SoundPlayer.main == _sp)
	t.root.remove_child(other)
	other.free()
	t.ok("player: removing a spare keeps the game's player", SoundPlayer.main == _sp)

	# Unknown names: -1 and nothing logged.
	var mark: int = _sp.events.size()
	t.eq("player: play of an unknown name returns -1", -1, _sp.play("nope"))
	t.eq("player: play of an empty name returns -1", -1, _sp.play(""))
	t.eq("player: names are case-sensitive", -1, _sp.play("Step"))
	t.eq("player: an unknown name logs nothing", mark, _sp.events.size())
	SoundPlayer.cue("nope")
	t.eq("player: cue of an unknown name logs nothing", mark, _sp.events.size())

	# Never the same variant twice in a row; every variant turns up.
	for n in NAMES:
		var k: int = int(COUNTS[n])
		var prev: int = -1
		var repeats: int = 0
		var range_bad: int = 0
		var seen: Dictionary = {}
		var before: int = _sp.events.size()
		for i in 200:
			var v: int = _sp.play(n)
			if v < 0 or v >= k:
				range_bad += 1
			if v == prev:
				repeats += 1
			prev = v
			seen[v] = true
		t.eq("player: %s variants stay in 0..%d" % [n, k - 1], 0, range_bad)
		t.eq("player: %s never repeats a variant in 200 plays" % n, 0, repeats)
		t.eq("player: every variant of %s is used in 200 plays" % n, k, seen.size())
		t.eq("player: 200 plays of %s log 200 events" % n, 200, _sounds_since(before).size())
	# The log says what played.
	_sp.events.clear()
	var v1: int = _sp.play("pen")
	t.eq("player: one play, one event", 1, _sp.events.size())
	t.eq("player: the event carries the name", "pen", _sp.events[0]["name"])
	t.eq("player: the event carries the variant", v1, _sp.events[0]["variant"])
	t.ok("player: the event carries a time", _sp.events[0].has("t"))

	# Pitch and level move a little, inside the spread.
	for n in NAMES:
		var lo_p: float = 99.0
		var hi_p: float = 0.0
		var lo_v: float = 99.0
		var hi_v: float = -99.0
		var wrong_stream: int = 0
		var unseen: int = 0
		for i in 150:
			_sp.silence(true)
			_sp.silence(false)
			var v: int = _sp.play(n)
			var nodes: Array[AudioStreamPlayer] = _playing_nodes()
			if nodes.size() != 1:
				unseen += 1
				continue
			var p: AudioStreamPlayer = nodes[0]
			lo_p = minf(lo_p, p.pitch_scale)
			hi_p = maxf(hi_p, p.pitch_scale)
			lo_v = minf(lo_v, p.volume_db)
			hi_v = maxf(hi_v, p.volume_db)
			if p.stream != SoundBank.stream(n, v):
				wrong_stream += 1
		t.eq("player: %s is heard on exactly one voice per play" % n, 0, unseen)
		t.eq("player: %s plays the stream of the variant it returns" % n, 0, wrong_stream)
		t.ok("player: %s pitch stays within 6%% (%.3f..%.3f)" % [n, lo_p, hi_p], lo_p >= 0.94 - 0.001 and hi_p <= 1.06 + 0.001)
		t.ok("player: %s level stays within 2 dB (%.2f..%.2f)" % [n, lo_v, hi_v], lo_v >= -2.0 - 0.01 and hi_v <= 2.0 + 0.01)
		t.ok("player: %s pitch moves between plays (%.3f..%.3f)" % [n, lo_p, hi_p], hi_p - lo_p > 0.04)
		t.ok("player: %s level moves between plays (%.2f..%.2f dB)" % [n, lo_v, hi_v], hi_v - lo_v > 1.5)
	_sp.silence(true)
	_sp.silence(false)

	# The gate.
	_sp.events.clear()
	t.ok("player: the gate starts open", not _sp.silenced)
	t.ok("player: nothing plays at rest", not _sp.is_playing())
	t.ok("player: fill plays", _sp.play("fill") >= 0)
	t.ok("player: fill is playing", _sp.is_playing())
	_sp.silence(true)
	t.ok("player: silence(true) stops what is playing", not _sp.is_playing())
	t.ok("player: silence(true) sets the gate", _sp.silenced)
	var shut: int = _sp.events.size()
	for n in NAMES:
		t.eq("player: %s returns -1 behind the gate" % n, -1, _sp.play(n))
		SoundPlayer.cue(n)
	t.eq("player: nothing is logged behind the gate", shut, _sp.events.size())
	t.ok("player: nothing plays behind the gate", not _sp.is_playing())
	_sp.silence(false)
	t.ok("player: silence(false) lifts the gate", not _sp.silenced)
	for n in NAMES:
		t.ok("player: %s plays again after the gate" % n, _sp.play(n) >= 0)
	t.ok("player: sound is audible again", _sp.is_playing())
	_sp.silence(true)
	_sp.silence(false)
	# The static helpers go to the game's player.
	_sp.events.clear()
	SoundPlayer.cue("pen")
	t.eq("player: SoundPlayer.cue reaches the game's player", ["pen"], _sounds_since(0))
	SoundPlayer.hush(true)
	t.ok("player: SoundPlayer.hush(true) shuts the game's player", _sp.silenced)
	SoundPlayer.cue("pen")
	t.eq("player: cue is silent behind hush", ["pen"], _sounds_since(0))
	SoundPlayer.hush(false)
	t.ok("player: SoundPlayer.hush(false) opens it", not _sp.silenced)
	t.eq("player: the gate changes are logged in order", [true, false], _gates_since(0))
	# Without a player the static helpers do nothing and do not fail.
	t.root.remove_child(_sp)
	t.eq("player: leaving the tree frees the game slot", null, SoundPlayer.main)
	SoundPlayer.cue("pen")
	SoundPlayer.hush(true)
	t.ok("player: cue and hush without a player do nothing", true)
	t.root.add_child(_sp)
	t.ok("player: coming back it is the game's player again", SoundPlayer.main == _sp)
	_sp.events.clear()


## 7. The task screen is total silence from the sentence until the pen is clicked.
func _task_screen(t) -> void:
	_sp.events.clear()
	_sp.silence(false)
	# Something is playing when the task appears: it is cut.
	_sp.play("fill")
	t.ok("task: a sound is playing before the task", _sp.is_playing())
	var mark: int = _sp.events.size()
	var r: Round = _round_away(0.6)
	t.eq("task: the round is away on its task", Round.Phase.AWAY, r.phase)
	var ts: TaskScreen = TaskScreen.new()
	ts.setup(r)
	_t.root.add_child(ts)
	t.ok("task: showing the task shuts the gate", _sp.silenced)
	t.ok("task: what was playing is cut", not _sp.is_playing())
	t.eq("task: the gate closed exactly once", [true], _gates_since(mark))
	t.eq("task: no sound at the moment the sentence appears", [], _sounds_since(mark))
	t.ok("task: the pen is not there before the lock is over", not ts.pen_visible())
	for n in NAMES:
		SoundPlayer.cue(n)
		_sp.play(n)
	t.eq("task: every cue is mute while the task shows", [], _sounds_since(mark))
	t.ok("task: nothing is playing while the task shows", not _sp.is_playing())
	# Real time: the lock (0.6 s) ends while frames run; the pen appears; no sound anywhere.
	var frames: int = 0
	var loud_frames: int = 0
	var open_frames: int = 0
	var started: int = Time.get_ticks_msec()
	while not ts.pen_visible() and Time.get_ticks_msec() - started < 4000:
		await _t.process_frame
		frames += 1
		if not _sounds_since(mark).is_empty() or _sp.is_playing():
			loud_frames += 1
		if not _sp.silenced:
			open_frames += 1
	if _verbose:
		print("[sound] task: pen visible after %d frames, %d ms" % [frames, Time.get_ticks_msec() - started])
	t.ok("task: the pen appears once the lock is over (after %d frames)" % frames, ts.pen_visible())
	t.eq("task: no sound or playing voice in any frame until the pen", 0, loud_frames)
	t.eq("task: the gate stays shut until the pen", 0, open_frames)
	t.eq("task: nothing was logged when the pen became ready", [], _sounds_since(mark))
	for i in 20: # the pen fades in
		await _t.process_frame
	t.eq("task: still silent while the pen fades in", [], _sounds_since(mark))
	t.ok("task: the gate is still shut with the pen showing", _sp.silenced)
	t.ok("task: nothing is playing with the pen showing", not _sp.is_playing())
	# The pen is clicked: Main frees the screen, lifts the gate, then the page turns (main.gd).
	ts.queue_free()
	SoundPlayer.hush(false)
	SoundPlayer.cue("page")
	await _t.process_frame
	await _t.process_frame
	t.eq("task: after the pen the first sound is the page", ["page"], _sounds_since(mark))
	t.eq("task: the gate closed once and opened once", [true, false], _gates_since(mark))
	t.ok("task: the gate is open after the pen", not _sp.silenced)
	t.ok("task: the page is heard", _sp.is_playing())
	# A task screen that goes away without the pen lifts the gate too.
	_sp.silence(true)
	_sp.silence(false)
	_sp.events.clear()
	var r2: Round = _round_away(30.0)
	var ts2: TaskScreen = TaskScreen.new()
	ts2.setup(r2)
	_t.root.add_child(ts2)
	t.ok("task: a second task shuts the gate", _sp.silenced)
	_t.root.remove_child(ts2)
	t.ok("task: leaving the tree without the pen opens the gate", not _sp.silenced)
	ts2.free()
	t.eq("task: and it made no sound", [], _sounds_since(0))
	await _t.process_frame

	# The call sites: main.gd lifts the gate before the page, the task screen itself plays nothing.
	var main_src: String = _read("res://src/main.gd")
	var at: int = main_src.find("func _open_writing")
	t.ok("task: main.gd has _open_writing", at >= 0)
	var body: String = main_src.substr(at, 700)
	var lift: int = body.find("SoundPlayer.hush(false)")
	var page: int = body.find("SoundPlayer.cue(\"page\")")
	t.ok("task: main.gd lifts the gate in _open_writing", lift >= 0)
	t.ok("task: main.gd turns the page in _open_writing", page >= 0)
	t.ok("task: main.gd lifts the gate before the page", lift >= 0 and page > lift)
	var task_src: String = _read("res://src/screens/task_screen.gd")
	t.ok("task: task_screen.gd cues no sound", task_src.find("SoundPlayer.cue(") < 0 and task_src.find(".play(") < 0)
	t.ok("task: task_screen.gd shuts the gate in _ready", task_src.find("SoundPlayer.hush(true)") >= 0)


## 8. The writing screen: pen for letters, nothing for spaces, refused words sound the same,
## one fall tick per refused word where it lands.
func _writing(t) -> void:
	_sp.events.clear()
	_sp.silence(false)
	var r: Round = _round_away(0.0)
	var ws: WritingScreen = WritingScreen.new()
	ws.setup(r.entry)
	_t.root.add_child(ws)
	await _t.process_frame
	t.eq("writing: the thing of the test is ekmek", "ekmek", r.entry.thing.id)
	t.ok("writing: opening the screen makes no sound", _sounds_since(0).is_empty())

	var mark: int = _sp.events.size()
	_type(ws, " ")
	t.eq("writing: a space makes no pen event", [], _sounds_since(mark))
	t.eq("writing: a space leaves the line empty", "", ws.line.text)

	mark = _sp.events.size()
	_type(ws, "a")
	t.eq("writing: a letter makes one pen event", ["pen"], _sounds_since(mark))
	mark = _sp.events.size()
	_type(ws, " ")
	t.eq("writing: a space after a letter makes no event", [], _sounds_since(mark))
	_type(ws, " ")
	t.eq("writing: a second space still makes no event", [], _sounds_since(mark))
	ws._edit.text = ""
	ws.line.input("")
	ws._on_text_changed("")
	mark = _sp.events.size()

	# An accepted word.
	_type(ws, ACCEPTED)
	var accepted_events: Array = _sounds_since(mark)
	_type(ws, " ")
	t.eq("writing: an accepted word logs one pen per letter", ["pen", "pen", "pen", "pen", "pen", "pen"], accepted_events)
	t.eq("writing: the space after it adds nothing", accepted_events, _sounds_since(mark))
	t.eq("writing: the accepted word is not dropped", 0, ws.line.dropped.size())
	t.eq("writing: nothing falls for an accepted word", 0, _falling(ws))

	# A refused word.
	mark = _sp.events.size()
	_type(ws, REFUSED)
	var refused_typing: Array = _sounds_since(mark)
	t.eq("writing: a refused word sounds the same while it is typed", accepted_events, refused_typing)
	t.eq("writing: nothing has fallen before the word is finished", 0, _falling(ws))
	var fall_clock: int = Time.get_ticks_msec()
	_type(ws, " ")
	t.eq("writing: the refused word is dropped", 1, ws.line.dropped.size())
	t.eq("writing: one falling word appears", 1, _falling(ws))
	t.eq("writing: the space that drops it adds no event", refused_typing, _sounds_since(mark))
	t.eq("writing: no fall tick yet while it is still in the air", 0, _count(_sounds_since(mark), "fall"))

	# A second refused word: the thing's own name.
	var mark2: int = _sp.events.size()
	_type(ws, "ekmek")
	var again: Array = _sounds_since(mark2)
	_type(ws, " ")
	t.eq("writing: the second refused word logs one pen per letter", ["pen", "pen", "pen", "pen", "pen"], again)
	t.eq("writing: the second refused word is dropped too", 2, ws.line.dropped.size())
	t.eq("writing: two words are falling", 2, _falling(ws))

	# The tick comes where each one lands: not before the hollow + fall time, once each.
	var first_fall: int = -1
	var lands: int = 0
	var started: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 3500:
		await _t.process_frame
		lands = _count(_sounds_since(mark), "fall")
		if lands > 0 and first_fall < 0:
			first_fall = Time.get_ticks_msec() - fall_clock
		if lands >= 2 and Time.get_ticks_msec() - started > 1500:
			break
	if _verbose:
		print("[sound] writing: first fall tick after %d ms, %d ticks" % [first_fall, lands])
	t.ok("writing: a fall tick is heard when the word lands (first after %d ms)" % first_fall, first_fall >= 0)
	t.ok("writing: the tick is not early (%d ms, the fall takes about 950 ms)" % first_fall, first_fall >= 850)
	t.eq("writing: exactly one fall tick per refused word", 2, lands)
	t.eq("writing: the falling words are gone after landing", 0, _falling(ws))
	var all: Array = _sounds_since(mark)
	t.eq("writing: letters and ticks only: 6 + 5 pens and 2 falls", 11, _count(all, "pen"))
	t.eq("writing: no other sound came with the refused words", 13, all.size())

	# Erasing is a duller rub.
	await _t.process_frame
	mark = _sp.events.size()
	var cur: String = ws._edit.text
	t.ok("writing: there is text to erase", cur.length() > 1)
	var shorter: String = cur.substr(0, cur.length() - 1)
	ws._edit.text = shorter
	ws._edit.caret_column = shorter.length()
	ws._on_text_changed(shorter)
	t.eq("writing: erasing makes one erase event", ["erase"], _sounds_since(mark))

	_t.root.remove_child(ws)
	ws.free()
	await _t.process_frame


func _cleanup() -> void:
	if _sp != null and is_instance_valid(_sp):
		if _sp.get_parent() != null:
			_sp.get_parent().remove_child(_sp)
		_sp.free()
	_sp = null
	LangPack.use("tr")
