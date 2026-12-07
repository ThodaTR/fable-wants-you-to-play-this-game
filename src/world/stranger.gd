class_name Stranger
extends Calligram
## "bir yabancı": an upright stacked word standing for one notebook entry. Once spoken to it
## reads "bir tanıdık" (spec 3). `home` is the thing id it was laid out for (Round's key).

## Pack keys of the two words ("bir yabancı", "bir tanıdık" in Turkish).
const TEXT: String = "stranger"
const TEXT_KNOWN: String = "acquaintance"
const FONT_SIZE: int = 28
## Draw order on the page (spec 3a: people always sit on clean paper): world letters 0,
## strangers 1, "ben" 2, what is said 3.
const Z_STRANGER: int = 1
const Z_BEN: int = 2
const Z_SAID: int = 3
## World letters under a person fade as under spoken text; this much paper around the word.
const CLEAR_PAD: float = 4.0

var entry: Entry = null
var home: String = ""
var known: bool = false


static func make(for_entry: Entry, home_id: String = "", is_known: bool = false) -> Stranger:
	var s: Stranger = Stranger.new()
	s.entry = for_entry
	s.home = home_id
	var w: WordNode = WordNode.new()
	w.text = LangPack.text(TEXT)
	w.font_size = FONT_SIZE
	w.stacked = true
	s.add_word(w)
	w.clearable = false # a person is never cleared away
	s.z_index = Z_STRANGER
	s.set_known(is_known)
	return s


## Standing, walking or following: the paper under the word is kept clean.
func _process(_delta: float) -> void:
	if words.is_empty() or not is_inside_tree():
		return
	WordNode.set_zone(get_instance_id(), global_bounds().grow(CLEAR_PAD),
			modulate.a if is_visible_in_tree() else 0.0)


func _exit_tree() -> void:
	WordNode.drop_zone(get_instance_id())


func set_known(value: bool) -> void:
	known = value
	words[0].text = LangPack.text(TEXT_KNOWN if value else TEXT)


## Size of the standing word (width, height) before it is placed. The longer of both texts.
static func footprint() -> Vector2:
	var probe: Stranger = make(null)
	var r: Rect2 = probe.words[0].local_bounds()
	probe.set_known(true)
	r = r.merge(probe.words[0].local_bounds())
	probe.free()
	return r.size
