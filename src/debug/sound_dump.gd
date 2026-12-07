class_name SoundDump
extends RefCounted
## Debug only (spec 3c, "Sesleri ben duyamam"): writes every SoundBank variant as a WAV file
## and sounds.json with its measurements, taken from the 16-bit samples that are played:
## duration_ms, peak_dbfs, rms_dbfs, dc_offset, first_sample, last_sample, clipped,
## centroid_hz (magnitude-weighted spectral centroid of the whole buffer, zero-padded FFT).

static func dump(dir: String) -> Error:
	var err: Error = DirAccess.make_dir_recursive_absolute(dir)
	if err != OK:
		return err
	var table: Array = []
	for sound in SoundBank.names():
		for v in SoundBank.variant_count(sound):
			var file: String = "%s-%d.wav" % [sound, v]
			err = SoundBank.stream(sound, v).save_to_wav(dir.path_join(file))
			if err != OK:
				return err
			var m: Dictionary = measure(SoundBank.to_pcm16(SoundBank.samples(sound, v)))
			m["sound"] = sound
			m["variant"] = v
			m["file"] = file
			table.append(m)
	var f: FileAccess = FileAccess.open(dir.path_join("sounds.json"), FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify({"rate": SoundBank.RATE, "bits": 16, "channels": 1, "sounds": table}, "\t", false) + "\n")
	f.close()
	return OK


static func measure(pcm: PackedByteArray) -> Dictionary:
	var n: int = pcm.size() / 2
	var x: PackedFloat64Array = PackedFloat64Array()
	x.resize(n)
	var clipped: int = 0
	var peak: float = 0.0
	var sum: float = 0.0
	var sq: float = 0.0
	for i in n:
		var s: int = pcm.decode_s16(i * 2)
		if s >= 32767 or s <= -32768:
			clipped += 1
		var v: float = s / 32768.0
		x[i] = v
		peak = maxf(peak, absf(v))
		sum += v
		sq += v * v
	return {
		"duration_ms": snappedf(n * 1000.0 / SoundBank.RATE, 0.01),
		"peak_dbfs": snappedf(linear_to_db(peak), 0.01) if peak > 0.0 else -INF,
		"rms_dbfs": snappedf(linear_to_db(sqrt(sq / maxf(n, 1))), 0.01) if sq > 0.0 else -INF,
		"dc_offset": sum / maxf(n, 1),
		"first_sample": pcm.decode_s16(0) if n > 0 else 0,
		"last_sample": pcm.decode_s16((n - 1) * 2) if n > 0 else 0,
		"clipped": clipped,
		"centroid_hz": snappedf(centroid(x, SoundBank.RATE), 1.0),
	}


## Magnitude-weighted mean frequency of the spectrum (DC excluded).
static func centroid(x: PackedFloat64Array, rate: int) -> float:
	var size: int = 1
	while size < x.size():
		size *= 2
	var re: PackedFloat64Array = x.duplicate()
	re.resize(size) # zero-padded
	var im: PackedFloat64Array = PackedFloat64Array()
	im.resize(size)
	_fft(re, im)
	var num: float = 0.0
	var den: float = 0.0
	for k in range(1, size / 2 + 1):
		var mag: float = sqrt(re[k] * re[k] + im[k] * im[k])
		num += mag * (float(k) * rate / size)
		den += mag
	return num / den if den > 0.0 else 0.0


## In-place iterative radix-2 FFT (size a power of two).
static func _fft(re: PackedFloat64Array, im: PackedFloat64Array) -> void:
	var n: int = re.size()
	var j: int = 0
	for i in range(1, n):
		var bit: int = n >> 1
		while j & bit:
			j ^= bit
			bit >>= 1
		j |= bit
		if i < j:
			var tr: float = re[i]
			re[i] = re[j]
			re[j] = tr
			var ti: float = im[i]
			im[i] = im[j]
			im[j] = ti
	var length: int = 2
	while length <= n:
		var ang: float = -TAU / length
		var wr: float = cos(ang)
		var wi: float = sin(ang)
		var half: int = length / 2
		var start: int = 0
		while start < n:
			var cr: float = 1.0
			var ci: float = 0.0
			for k in half:
				var a: int = start + k
				var b: int = a + half
				var xr: float = re[b] * cr - im[b] * ci
				var xi: float = re[b] * ci + im[b] * cr
				re[b] = re[a] - xr
				im[b] = im[a] - xi
				re[a] += xr
				im[a] += xi
				var ncr: float = cr * wr - ci * wi
				ci = cr * wi + ci * wr
				cr = ncr
			start += length
		length *= 2
