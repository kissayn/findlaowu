class_name RSPalette
extends RefCounted

const PAPER := Color("f3f0e7")
const INK := Color("293f36")
const MUTED := Color("697468")
const LINE := Color("d3d4c7")
const GREEN := Color("38634f")
const LIGHT_GREEN := Color("e1e8d8")
const CLAY := Color("ae583c")
const GOLD := Color("b58435")
const TILE := Color("fcfaf4")
const PATH := Color("e8e4d7")

static func box(color: Color, radius: int = 12, border: Color = Color.TRANSPARENT, width: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(width)
	return s
