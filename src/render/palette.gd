class_name Palette
extends RefCounted
## The only two colours of the game: paper and ink. PAPER/INK are the daytime pair;
## `paper` and `ink` are the live pair (they follow the clock). Read the live pair at draw time.

const PAPER: Color = Color("ECEEE8")
const INK: Color = Color("1B2030")

static var paper: Color = PAPER
static var ink: Color = INK


## Sets the live pair: clear colour, the shared word material and everything drawn after this.
static func apply(new_paper: Color, new_ink: Color) -> void:
	paper = new_paper
	ink = new_ink
	RenderingServer.set_default_clear_color(paper)
	WordNode.set_ink_color(ink)
