class_name Exporter
extends Node
## Prints a sealed day (spec 5, 6, 6a): the front page, the back page (the street game's four
## rules) and the `.defter` file. Pages are drawn in a SubViewport at PAGE_SIZE, always in
## day colours, whatever the clock says. Needs a window (nothing is drawn headless).

const PAGE_SIZE: Vector2i = Vector2i(1240, 1754)
const MARGIN: float = 110.0
const OWNER_SIZE: int = 52
const DATE_SIZE: int = 24
const NAME_SIZE: int = 24
const LINE_SIZE: int = 28
const AUTHOR_SIZE: int = 18
const ROW_STEP: float = 1.32
const BLOCK_GAP: float = 40.0
const RULE_ALPHA: float = 0.55
## Hollow words must survive a home printer: a wider, darker ring than on screen (0.62-0.82),
## but no wider: at 24-28 px a thicker ring closes the stems and the letters print solid.
const PRINT_RING_PX: float = 1.0
const PRINT_RING_GAMMA: float = 0.7
## The licence line: at least 20 px high on the 1240 x 1754 page.
const LICENSE_SIZE: int = 24
const SLEEP_LABEL: String = "uyumak"

const RULES_TITLE: String = "Sokak oyunu"
const RULES: Array[String] = [
	"1. Sor. Bir yabancıya şunu sor: \"İlk kez yaşamaya değer küçük bir şey söyler misin?\"",
	"2. Yaşa. Söylediğini o gün yap. Acele etme.",
	"3. Yaz. Tek satır yaz; şeyin adını ve hazır sıfatları kullanma.",
	"4. Okut. Satırını bir sonraki yabancıya oku. Neyi anlattığını bilirse yeni şeyi o söyler; bilemezse birlikte gülün, yine o söyler.",
]
const SMALL_PRINT: String = "aynı şey iki kez yapılmaz, puan ve kazanan yoktur, gün uykuyla biter."
const LICENSES: String = "Godot Engine (MIT lisansı) · Lora yazı tipi (SIL Open Font License 1.1)"


## Writes the three files into `dir` under `names` ([front, back, defter]). Returns the paths
## written, or an empty array if anything failed.
func export_day(nb: Notebook, game_round: Round, added: String, dir: String, names: PackedStringArray) -> PackedStringArray:
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		push_error("export: cannot make %s" % dir)
		return PackedStringArray()
	var paths: PackedStringArray = PackedStringArray()
	for n in names:
		paths.append(dir.path_join(n))
	if nb.save(paths[2]) != OK:
		push_error("export: cannot write %s" % paths[2])
		return PackedStringArray()
	if await _render(_front(nb, game_round, added), paths[0]) != OK:
		return PackedStringArray()
	if await _render(_back(), paths[1]) != OK:
		return PackedStringArray()
	return paths


func _render(content: Node2D, path: String) -> Error:
	var vp: SubViewport = SubViewport.new()
	vp.size = PAGE_SIZE
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.add_child(content)
	add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	var err: Error = img.save_png(path) if img != null else FAILED
	if err != OK:
		push_error("export: cannot write %s (%s)" % [path, error_string(err)])
	vp.queue_free()
	return err


# --- Front: owner and date; per thing its name, the line heard (hollow if written without
# living it) with its author, the player's line (filled); the added thing with an empty
# ruled line; last the empty line of sleep ---

func _front(nb: Notebook, game_round: Round, added: String) -> Node2D:
	var page: _Page = _Page.new()
	var width: float = PAGE_SIZE.x - MARGIN * 2.0
	var y: float = MARGIN
	y = page.centred(nb.author if nb.author != "" else Ending.UNNAMED, OWNER_SIZE, false, 1.0, y, width)
	y = page.centred(Ending.day_of(nb, nb.sealed_at.substr(0, 10)), DATE_SIZE, true, 1.0, y + 6.0, width)
	y += BLOCK_GAP * 1.5
	var added_entry: Entry = null
	for e in nb.entries:
		if e.thing.id == added and e.line == "":
			added_entry = e
			continue
		if not e.lived:
			continue
		y = page.left(e.thing.name, NAME_SIZE, true, 1.0, y, width)
		var heard: Entry = game_round.heard_entry(e.thing.id)
		if heard != null:
			y = page.left(heard.line, LINE_SIZE, false, 1.0 if heard.lived else 0.0, y + 4.0, width)
			if heard.author != "":
				y = page.left(heard.author, AUTHOR_SIZE, false, 1.0, y, width)
		y = page.left(e.line, LINE_SIZE, false, 1.0, y + 8.0, width)
		y += BLOCK_GAP
	if added_entry != null:
		# The name stays hollow (nobody has lived it yet); the sentence was said, so it is ink.
		y = page.left(added_entry.thing.name, NAME_SIZE, true, 0.0, y, width)
		y = page.left(added_entry.thing.task, LINE_SIZE, false, 1.0, y + 4.0, width)
		y += LINE_SIZE * 1.6
		page.rule(y, width)
		y += BLOCK_GAP
	y = page.left(SLEEP_LABEL, NAME_SIZE, true, 1.0, y, width)
	y += LINE_SIZE * 1.6
	page.rule(y, width)
	y += MARGIN
	page.fit(y, PAGE_SIZE.y)
	return page


# --- Back: the four rules of the street game, the small print, the licences ---

func _back() -> Node2D:
	var page: _Page = _Page.new()
	var width: float = PAGE_SIZE.x - MARGIN * 2.0
	var y: float = MARGIN * 1.6
	y = page.centred(RULES_TITLE, OWNER_SIZE - 8, false, 1.0, y, width)
	y += BLOCK_GAP * 1.5
	for r in RULES:
		y = page.left(r, LINE_SIZE + 2, false, 1.0, y, width)
		y += BLOCK_GAP * 0.8
	y += BLOCK_GAP
	y = page.left(SMALL_PRINT, AUTHOR_SIZE + 2, true, 1.0, y, width)
	page.centred(LICENSES, LICENSE_SIZE, false, 1.0, PAGE_SIZE.y - MARGIN, width)
	return page


## A printed page: day paper behind, words with a fixed day ink.
class _Page:
	extends Node2D

	var _ink: ShaderMaterial = WordNode.fixed_material(Palette.INK)

	func _init() -> void:
		_ink.set_shader_parameter("ring_gamma", Exporter.PRINT_RING_GAMMA)
	var _rules: Array[Vector2] = [] # (y, width)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(Exporter.PAGE_SIZE) / scale), Palette.PAPER)
		var rule: Color = Palette.INK
		rule.a = Exporter.RULE_ALPHA
		for r in _rules:
			draw_line(Vector2(Exporter.MARGIN, r.x), Vector2(Exporter.MARGIN + r.y, r.x), rule, 1.2)

	## Wrapped rows, left-aligned from MARGIN; returns the y below them.
	func left(text: String, size: int, italic: bool, fill: float, y: float, width: float) -> float:
		for row in Speech.wrap_rows(text, size, italic, width):
			var w: WordNode = _word(row, size, italic, fill)
			w.position = Vector2(Exporter.MARGIN + w.word_width() * 0.5, y + size * 0.5)
			y += size * Exporter.ROW_STEP
		return y

	func centred(text: String, size: int, italic: bool, fill: float, y: float, width: float) -> float:
		for row in Speech.wrap_rows(text, size, italic, width):
			var w: WordNode = _word(row, size, italic, fill)
			w.position = Vector2(Exporter.MARGIN + width * 0.5, y + size * 0.5)
			y += size * Exporter.ROW_STEP
		return y

	func rule(y: float, width: float) -> void:
		_rules.append(Vector2(y, width))

	## Shrinks everything if the content runs past the page.
	func fit(content_bottom: float, page_height: float) -> void:
		if content_bottom > page_height:
			scale = Vector2.ONE * (page_height / content_bottom)

	func _word(text: String, size: int, italic: bool, fill: float) -> WordNode:
		var w: WordNode = WordNode.new()
		w.text = text
		w.font_size = size
		w.italic = italic
		w.fill = fill
		w.ring_px = Exporter.PRINT_RING_PX
		w.material = _ink
		add_child(w)
		return w
