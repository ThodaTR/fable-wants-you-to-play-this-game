class_name SoundBank
extends RefCounted
## The six sounds of spec 3c, made from seeded filtered noise: no tones, no sound files.
## Pure synthesis (no nodes): every variant is the same on every run.
##
##   SoundBank.samples("pen", 2)   # PackedFloat32Array, -1..1, mono, RATE Hz
##   SoundBank.stream("pen", 2)    # AudioStreamWAV, 16-bit mono
##
## Every buffer starts and ends at exactly zero (short raised-cosine fades), has no DC offset
## (the mean is taken out under the fade window) and is scaled to a fixed peak well below
## full scale, so nothing clips. "adım" (step) and "aralanma" (part) are the quietest,
## "dolma" (fill) the loudest and longest.

const RATE: int = 44100
## Sound name -> number of variants.
const VARIANTS: Dictionary = {"step": 4, "part": 3, "pen": 6, "erase": 3, "fall": 2, "fill": 2, "page": 2}
## Peak level of each sound, dBFS.
const PEAK_DB: Dictionary = {"step": -16.0, "part": -21.0, "pen": -15.0, "erase": -16.0,
		"fall": -14.0, "fill": -10.0, "page": -15.0}
## Coefficients are recomputed this often (samples) while a filter sweeps.
const SWEEP_BLOCK: int = 16

static var _samples: Dictionary = {}
static var _streams: Dictionary = {}


static func names() -> PackedStringArray:
	return PackedStringArray(VARIANTS.keys())


static func variant_count(sound: String) -> int:
	return int(VARIANTS.get(sound, 0))


## The finished samples of one variant (cached). Empty for an unknown name or variant.
static func samples(sound: String, variant: int) -> PackedFloat32Array:
	if variant < 0 or variant >= variant_count(sound):
		return PackedFloat32Array()
	var key: String = "%s:%d" % [sound, variant]
	if not _samples.has(key):
		_samples[key] = _make(sound, variant)
	return _samples[key]


static func stream(sound: String, variant: int) -> AudioStreamWAV:
	var key: String = "%s:%d" % [sound, variant]
	if not _streams.has(key):
		var s: AudioStreamWAV = AudioStreamWAV.new()
		s.format = AudioStreamWAV.FORMAT_16_BITS
		s.mix_rate = RATE
		s.stereo = false
		s.data = to_pcm16(samples(sound, variant))
		_streams[key] = s
	return _streams[key]


## Little-endian signed 16-bit PCM.
static func to_pcm16(x: PackedFloat32Array) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(x.size() * 2)
	for i in x.size():
		out.encode_s16(i * 2, clampi(roundi(x[i] * 32767.0), -32768, 32767))
	return out


# --- The six sounds ---

static func _make(sound: String, variant: int) -> PackedFloat32Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("ilk-kez:%s:%d" % [sound, variant])
	var x: PackedFloat32Array = PackedFloat32Array()
	var fade_ms: float = 2.0
	match sound:
		"step": # adım: short, dull, low touch
			var n: int = _len(rng.randf_range(40.0, 70.0))
			var f: float = rng.randf_range(520.0, 700.0)
			x = _noise(rng, n)
			x = _biquad(x, "lp", f, f * 0.7, 0.7)
			x = _biquad(x, "lp", f, f * 0.7, 0.7)
			_shape(x, 0.04, 0.22)
		"part": # aralanma: a faint high rustle
			var n2: int = _len(rng.randf_range(100.0, 150.0))
			var hp: float = rng.randf_range(3600.0, 4400.0)
			x = _noise(rng, n2)
			x = _biquad(x, "hp", hp, hp, 0.7)
			x = _biquad(x, "hp", hp, hp, 0.7)
			x = _biquad(x, "lp", 11000.0, 11000.0, 0.7)
			_hump(x, 1.0)
			_jitter(rng, x, 6.0, 0.45)
			fade_ms = 4.0
		"pen": # kalem: a graphite scratch with uneven pressure
			var n3: int = _len(rng.randf_range(30.0, 70.0))
			var c: float = rng.randf_range(2600.0, 3800.0)
			x = _noise(rng, n3)
			x = _biquad(x, "bp", c, c * rng.randf_range(0.85, 1.15), 1.3)
			x = _biquad(x, "hp", 1800.0, 1800.0, 0.7)
			x = _biquad(x, "lp", 5200.0, 5200.0, 0.7)
			x = _biquad(x, "lp", 5200.0, 5200.0, 0.7)
			_shape(x, 0.03, 0.35)
			_jitter(rng, x, 3.0, 0.6)
		"erase": # silme: a duller rub
			var n4: int = _len(rng.randf_range(60.0, 100.0))
			var c2: float = rng.randf_range(850.0, 1250.0)
			x = _noise(rng, n4)
			x = _biquad(x, "bp", c2, c2 * 0.9, 0.8)
			x = _biquad(x, "lp", 2400.0, 2400.0, 0.7)
			_hump(x, 1.5)
			_jitter(rng, x, 8.0, 0.35)
		"fall": # düşme: one dry tick
			var n5: int = _len(rng.randf_range(10.0, 25.0))
			var c3: float = rng.randf_range(1900.0, 2600.0)
			x = _noise(rng, n5)
			x = _biquad(x, "bp", c3, c3, 1.5)
			x = _biquad(x, "lp", 4500.0, 4500.0, 0.7)
			_shape(x, 0.03, 0.18)
			fade_ms = 1.0
		"fill": # dolma: a slow breath, its filter falling
			var n6: int = _len(rng.randf_range(800.0, 1000.0))
			var top: float = rng.randf_range(2400.0, 2900.0)
			var low: float = rng.randf_range(320.0, 420.0)
			x = _noise(rng, n6)
			x = _biquad(x, "lp", top, low, 0.7)
			x = _biquad(x, "lp", top, low, 0.7)
			_breath(x, 0.28, 0.45)
			fade_ms = 12.0
		"page": # sayfa: paper sliding, the filter moving
			var n7: int = _len(rng.randf_range(300.0, 400.0))
			var a: float = rng.randf_range(1300.0, 1700.0)
			var b: float = rng.randf_range(3000.0, 3800.0)
			x = _noise(rng, n7)
			x = _biquad(x, "bp", a if variant % 2 == 0 else b, b if variant % 2 == 0 else a, 0.9)
			x = _biquad(x, "hp", 600.0, 600.0, 0.7)
			x = _biquad(x, "lp", 5000.0, 5000.0, 0.7)
			_hump(x, 1.2)
			_jitter(rng, x, 20.0, 0.3)
			fade_ms = 6.0
		_:
			return PackedFloat32Array()
	_finish(x, PEAK_DB[sound], fade_ms)
	return x


static func _len(ms: float) -> int:
	return int(round(ms * RATE / 1000.0))


static func _noise(rng: RandomNumberGenerator, n: int) -> PackedFloat32Array:
	var x: PackedFloat32Array = PackedFloat32Array()
	x.resize(n)
	for i in n:
		x[i] = rng.randf_range(-1.0, 1.0)
	return x


## RBJ biquad ("lp", "hp", "bp" with 0 dB peak), its frequency moving geometrically from
## `f_from` to `f_to` over the buffer.
static func _biquad(x: PackedFloat32Array, kind: String, f_from: float, f_to: float, q: float) -> PackedFloat32Array:
	var n: int = x.size()
	var y: PackedFloat32Array = PackedFloat32Array()
	y.resize(n)
	var x1: float = 0.0
	var x2: float = 0.0
	var y1: float = 0.0
	var y2: float = 0.0
	var b0: float = 0.0
	var b1: float = 0.0
	var b2: float = 0.0
	var a1: float = 0.0
	var a2: float = 0.0
	for i in n:
		if i % SWEEP_BLOCK == 0:
			var t: float = float(i) / maxf(n - 1, 1)
			var f: float = clampf(f_from * pow(f_to / f_from, t), 20.0, RATE * 0.45)
			var w0: float = TAU * f / RATE
			var cw: float = cos(w0)
			var alpha: float = sin(w0) / (2.0 * q)
			var a0: float = 1.0 + alpha
			match kind:
				"lp":
					b0 = (1.0 - cw) * 0.5
					b1 = 1.0 - cw
					b2 = b0
				"hp":
					b0 = (1.0 + cw) * 0.5
					b1 = -(1.0 + cw)
					b2 = b0
				_: # "bp"
					b0 = alpha
					b1 = 0.0
					b2 = -alpha
			b0 /= a0
			b1 /= a0
			b2 /= a0
			a1 = -2.0 * cw / a0
			a2 = (1.0 - alpha) / a0
		var v: float = b0 * x[i] + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = x[i]
		y2 = y1
		y1 = v
		y[i] = v
	return y


## Fast attack (fraction of the length), then exponential decay with `tau` (fraction).
static func _shape(x: PackedFloat32Array, attack: float, tau: float) -> void:
	var n: int = x.size()
	var att: float = maxf(attack * n, 1.0)
	for i in n:
		var e: float = (float(i) / att) if i < att else exp(-(float(i) - att) / (tau * n))
		x[i] *= e


## A smooth rise and fall: sin(pi t) ^ power.
static func _hump(x: PackedFloat32Array, power: float) -> void:
	var n: int = x.size()
	for i in n:
		x[i] *= pow(sin(PI * float(i) / maxf(n - 1, 1)), power)


## A breath: eased rise over `rise`, eased fall over the last `fall` of the length.
static func _breath(x: PackedFloat32Array, rise: float, fall: float) -> void:
	var n: int = x.size()
	for i in n:
		var t: float = float(i) / maxf(n - 1, 1)
		var e: float = 1.0
		if t < rise:
			e = 0.5 - 0.5 * cos(PI * t / rise)
		elif t > 1.0 - fall:
			e = 0.5 + 0.5 * cos(PI * (t - (1.0 - fall)) / fall)
		x[i] *= e


## Uneven pressure: a gain that moves between random points every `seg_ms`, by up to `depth`.
static func _jitter(rng: RandomNumberGenerator, x: PackedFloat32Array, seg_ms: float, depth: float) -> void:
	var seg: int = maxi(_len(seg_ms), 2)
	var a: float = 1.0 - rng.randf() * depth
	var b: float = 1.0 - rng.randf() * depth
	for i in x.size():
		if i > 0 and i % seg == 0:
			a = b
			b = 1.0 - rng.randf() * depth
		var k: float = float(i % seg) / seg
		x[i] *= lerpf(a, b, k)


## Fades to exactly zero at both ends, takes out the mean under the fade window (so both ends
## stay zero), then scales to the peak level.
static func _finish(x: PackedFloat32Array, peak_db: float, fade_ms: float) -> void:
	var n: int = x.size()
	if n < 4:
		x.fill(0.0)
		return
	var f: int = clampi(_len(fade_ms), 2, n / 2)
	var w: PackedFloat32Array = PackedFloat32Array()
	w.resize(n)
	w.fill(1.0)
	for i in f:
		var g: float = 0.5 - 0.5 * cos(PI * float(i) / f)
		w[i] = g
		w[n - 1 - i] = g
	var sx: float = 0.0
	var sw: float = 0.0
	for i in n:
		x[i] *= w[i]
		sx += x[i]
		sw += w[i]
	var mean: float = sx / sw
	var peak: float = 0.0
	for i in n:
		x[i] -= mean * w[i]
		peak = maxf(peak, absf(x[i]))
	var gain: float = db_to_linear(peak_db) / peak if peak > 0.0 else 0.0
	for i in n:
		x[i] *= gain
	x[0] = 0.0
	x[n - 1] = 0.0
