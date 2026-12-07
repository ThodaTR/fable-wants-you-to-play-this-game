class_name ClockPalette
extends Node
## Paper follows the real clock: day #ECEEE8, evening yellow, night navy with light ink.
## Colours blend smoothly between key hours, but the paper never stays in the middle band of
## brightness where neither ink reads well: it is held at the band's edge and the ink turns
## once, cross-fading over a few seconds. Every hour keeps a contrast of at least MIN_CONTRAST.

const DAY: Color = Color("ECEEE8")
const EVENING: Color = Color("EEDDB2")
const NIGHT: Color = Color("1D2540")
## Between evening and night: a dark violet, so the paper does not pass through grey.
const DUSK: Color = Color("4E4866")
const INK_DARK: Color = Color("1B2030")
const INK_LIGHT: Color = Color("E6E3D6")
## (hour, paper) key points; the colour is blended between neighbours.
const KEYS: Array = [
	[0.0, NIGHT], [5.5, NIGHT], [7.0, DAY], [16.5, DAY],
	[18.0, EVENING], [19.5, EVENING], [20.25, DUSK], [21.0, NIGHT], [24.0, NIGHT],
]
## WCAG contrast ratio paper/ink kept at every hour.
const MIN_CONTRAST: float = 5.0
const REFRESH_SECONDS: float = 5.0
## Real seconds for the shown colours to reach a new target (the ink turn is one of them).
const BLEND_SECONDS: float = 2.0

## Fixed hour (0..24) for debug runs; negative = use the real clock.
var hour_override: float = -1.0
var _since: float = REFRESH_SECONDS
var _paper: Color = DAY
var _ink: Color = INK_DARK
var _from_paper: Color = DAY
var _from_ink: Color = INK_DARK
var _blend: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var pair: Array[Color] = colours_at(current_hour())
	_paper = pair[0]
	_ink = pair[1]
	_blend = 1.0
	Palette.apply(_paper, _ink)


func _process(delta: float) -> void:
	_since += delta
	if _since >= REFRESH_SECONDS:
		refresh()
	if _blend < 1.0:
		_blend = minf(1.0, _blend + delta / BLEND_SECONDS)
		var u: float = smoothstep(0.0, 1.0, _blend)
		Palette.apply(_from_paper.lerp(_paper, u), _from_ink.lerp(_ink, u))


func refresh() -> void:
	_since = 0.0
	var pair: Array[Color] = colours_at(current_hour())
	if pair[0].is_equal_approx(_paper) and pair[1].is_equal_approx(_ink):
		return
	_from_paper = Palette.paper
	_from_ink = Palette.ink
	_paper = pair[0]
	_ink = pair[1]
	_blend = 0.0


func current_hour() -> float:
	if hour_override >= 0.0:
		return fposmod(hour_override, 24.0)
	var t: Dictionary = Time.get_time_dict_from_system()
	return float(t["hour"]) + float(t["minute"]) / 60.0 + float(t["second"]) / 3600.0


## [paper, ink] for an hour.
static func colours_at(hour: float) -> Array[Color]:
	var paper: Color = paper_at(hour)
	var ink: Color = INK_DARK if contrast(paper, INK_DARK) >= contrast(paper, INK_LIGHT) else INK_LIGHT
	if contrast(paper, ink) < MIN_CONTRAST:
		paper = _push_away(paper, ink)
	return [paper, ink]


static func paper_at(hour: float) -> Color:
	for i in KEYS.size() - 1:
		var h0: float = KEYS[i][0]
		var h1: float = KEYS[i + 1][0]
		if hour >= h0 and hour <= h1:
			var u: float = 0.0 if h1 <= h0 else (hour - h0) / (h1 - h0)
			return (KEYS[i][1] as Color).lerp(KEYS[i + 1][1], smoothstep(0.0, 1.0, u))
	return NIGHT


## WCAG contrast ratio of two sRGB colours (1..21).
static func contrast(a: Color, b: Color) -> float:
	var la: float = a.srgb_to_linear().get_luminance()
	var lb: float = b.srgb_to_linear().get_luminance()
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## Moves the paper towards white (dark ink) or black (light ink), keeping its hue, just far
## enough to reach MIN_CONTRAST.
static func _push_away(paper: Color, ink: Color) -> Color:
	var towards: Color = Color.WHITE if ink == INK_DARK else Color.BLACK
	var lo: float = 0.0
	var hi: float = 1.0
	for i in 24:
		var mid: float = (lo + hi) * 0.5
		if contrast(paper.lerp(towards, mid), ink) >= MIN_CONTRAST:
			hi = mid
		else:
			lo = mid
	return paper.lerp(towards, hi)


## Debug: the lowest contrast over a day, sampled every minute. Returns [contrast, hour].
static func lowest_contrast() -> Array:
	var worst: float = INF
	var at: float = 0.0
	for m in 24 * 60:
		var h: float = m / 60.0
		var pair: Array[Color] = colours_at(h)
		var c: float = contrast(pair[0], pair[1])
		if c < worst:
			worst = c
			at = h
	return [worst, at]
