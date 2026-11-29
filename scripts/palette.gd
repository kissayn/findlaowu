class_name RSPalette
extends RefCounted

const PAPER := Color("eaf3f9")
const INK := Color("2a4055")
const MUTED := Color("6b8397")
const LINE := Color("c6d8e4")
const GREEN := Color("3a7298")
const LIGHT_GREEN := Color("d9eaf4")
const CLAY := Color("ae583c")
const GOLD := Color("b58435")
const TILE := Color("f3f9fd")
const PATH := Color("dcebf3")

static func box(color: Color, radius: int = 12, border: Color = Color.TRANSPARENT, width: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(width)
	return s
