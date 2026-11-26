class_name Pal
extends RefCounted
## Rooftop Republic palette. The four blueprint tokens are CHARCOAL, SAGE,
## AMBER and CREAM; everything else is derived to sit with them. Bridges are
## previewed in TEAL. Each happiness reason also has its own symbol, so
## nothing depends on colour alone.

const CHARCOAL := Color("273D4C")
const SAGE := Color("8FC7B3")
const AMBER := Color("EFC17B")
const CREAM := Color("F6F2E8")

const INK := CHARCOAL                  # text and outlines
const INK_SOFT := Color("5E7383")      # secondary text
const CHARCOAL_DEEP := Color("1B2B36")
const SAGE_DEEP := Color("5E9E87")
const SAGE_PALE := Color("D8EDE4")
const AMBER_DEEP := Color("D49A45")
const AMBER_PALE := Color("F8E5C4")
const CREAM_DEEP := Color("E6DFCF")
const TEAL := Color("2FB3A8")
const TEAL_DEEP := Color("1E8C83")
const CORAL := Color("E3735E")
const BRICK := Color("B8664E")
const BRICK_DEEP := Color("8E4C3A")
const SLATE := Color("7C8E9C")
const SKY_TOP := Color("F3D9B0")
const SKY_LOW := Color("F6F2E8")
const HAZE := Color("C9D3D6")
const WHITE := Color("FFFFFF")
const SHADOW := Color("1B2B36")
const GOLD := Color("F2B33D")

## Facade colours per district theme: [wall, wall in shade, roof top, parapet].
const THEMES := {
	"brick": [Color("C98A6A"), Color("A86C52"), Color("E9DCC4"), Color("B8A68C")],
	"canal": [Color("8FA9B8"), Color("6F8B9C"), Color("E3E6DC"), Color("A3B1A8")],
}

const REASON := {"connected": TEAL_DEEP, "green": SAGE_DEEP, "water": Color("4F95C9"), "food": AMBER_DEEP}


static func ui() -> Dictionary:
	return {
		"bg": CREAM,
		"surface": WHITE.lerp(CREAM, 0.5),
		"surface_alt": SAGE_PALE,
		"primary": AMBER,
		"on_primary": INK,
		"accent": SAGE,
		"on_accent": INK,
		"text": INK,
		"text_dim": INK_SOFT,
		"danger": CORAL,
		"success": SAGE_DEEP,
		"outline": Color(INK.r, INK.g, INK.b, 0.18),
	}
