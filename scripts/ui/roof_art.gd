class_name RoofArt
extends RefCounted
## Every building and symbol, drawn with plain shapes into any CanvasItem.
## `at` is the middle of the cell's top face on screen, `s` the tile width;
## buildings stand up from there. Shared by the city view, the catalog cards,
## the inspector and the icons, so a house always looks like the same house.

## A low-poly box standing on a diamond footprint: left face, right face, top.
static func box(ci: CanvasItem, at: Vector2, hw: float, h: float, top: Color, left: Color, right: Color, depth_k: float = 0.5) -> void:
	var hd := hw * depth_k
	var l := at + Vector2(-hw, 0)
	var r := at + Vector2(hw, 0)
	var f := at + Vector2(0, hd)
	var b := at + Vector2(0, -hd)
	var up := Vector2(0, -h)
	ci.draw_colored_polygon(PackedVector2Array([l, f, f + up, l + up]), left)
	ci.draw_colored_polygon(PackedVector2Array([f, r, r + up, f + up]), right)
	ci.draw_colored_polygon(PackedVector2Array([l + up, b + up, r + up, f + up]), top)


static func shadow(ci: CanvasItem, at: Vector2, s: float, k: float = 0.36) -> void:
	Draw.ellipse(ci, at + Vector2(0, s * 0.04), Vector2(s * k, s * k * 0.45), Draw.alpha(Pal.SHADOW, 0.18), 16)


static func building(ci: CanvasItem, type: String, at: Vector2, s: float, look: Dictionary = {}) -> void:
	var a := float(look.get("alpha", 1.0))
	var t := float(look.get("t", 0.0))
	var dim := bool(look.get("dim", false))
	var mod := func(c: Color) -> Color:
		var out := c.lerp(Pal.SLATE, 0.55) if dim else c
		return Draw.alpha(out, out.a * a)
	shadow(ci, at, s)
	match type:
		"house":
			var hw := s * 0.3
			box(ci, at, hw, s * 0.3, mod.call(Pal.CREAM), mod.call(Color("E7D6B8")), mod.call(Color("CDB894")))
			# pitched roof
			var top := at + Vector2(0, -s * 0.3)
			var ridge := Vector2(0, -s * 0.2)
			ci.draw_colored_polygon(PackedVector2Array([top + Vector2(-hw * 1.08, 0), top + Vector2(0, hw * 0.56), top + Vector2(0, hw * 0.56) + ridge, top + Vector2(-hw * 0.5, -hw * 0.28) + ridge]), mod.call(Pal.CORAL))
			ci.draw_colored_polygon(PackedVector2Array([top + Vector2(hw * 1.08, 0), top + Vector2(0, hw * 0.56), top + Vector2(0, hw * 0.56) + ridge, top + Vector2(hw * 0.5, -hw * 0.28) + ridge]), mod.call(Pal.BRICK))
			# door and a lit window
			ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-hw * 0.62, hw * 0.14), at + Vector2(-hw * 0.34, hw * 0.3), at + Vector2(-hw * 0.34, hw * 0.3 - s * 0.15), at + Vector2(-hw * 0.62, hw * 0.14 - s * 0.15)]), mod.call(Pal.CHARCOAL))
			ci.draw_colored_polygon(PackedVector2Array([at + Vector2(hw * 0.3, hw * 0.3 - s * 0.1), at + Vector2(hw * 0.7, hw * 0.1 - s * 0.1), at + Vector2(hw * 0.7, hw * 0.1 - s * 0.2), at + Vector2(hw * 0.3, hw * 0.3 - s * 0.2)]), mod.call(Pal.AMBER))
		"garden":
			box(ci, at, s * 0.36, s * 0.06, mod.call(Color("8DBF6A")), mod.call(Color("7A6A55")), mod.call(Color("5F5243")))
			var g := at + Vector2(0, -s * 0.06)
			Draw.ellipse(ci, g + Vector2(-s * 0.12, s * 0.02), Vector2(s * 0.08, s * 0.035), mod.call(Color("B7D98F")), 12)
			for tree in [[Vector2(s * 0.1, -s * 0.02), 0.13], [Vector2(-s * 0.05, -s * 0.07), 0.1]]:
				var p: Vector2 = g + (tree[0] as Vector2)
				var r: float = s * float(tree[1])
				var sway := 0.0 if look.get("calm", false) else sin(t * 1.6 + p.x * 0.1) * s * 0.01
				ci.draw_line(p, p + Vector2(0, -r * 1.2), mod.call(Color("6E5440")), maxf(1.5, s * 0.025), true)
				ci.draw_circle(p + Vector2(sway, -r * 1.7), r, mod.call(Pal.SAGE_DEEP))
				ci.draw_circle(p + Vector2(sway - r * 0.3, -r * 1.95), r * 0.55, mod.call(Pal.SAGE))
			ci.draw_circle(g + Vector2(-s * 0.2, s * 0.03), s * 0.03, mod.call(Pal.CORAL))
			ci.draw_circle(g + Vector2(-s * 0.15, s * 0.07), s * 0.025, mod.call(Pal.AMBER))
		"shop":
			var hw := s * 0.32
			box(ci, at, hw, s * 0.27, mod.call(Pal.CREAM), mod.call(Color("A9C8D8")), mod.call(Color("86A9BB")))
			# striped awning over the left face
			var y0 := -s * 0.2
			for i in 4:
				var u0 := float(i) / 4.0
				var u1 := float(i + 1) / 4.0
				var p0 := at + Vector2(-hw, 0).lerp(Vector2(0, hw * 0.5), u0) + Vector2(0, y0)
				var p1 := at + Vector2(-hw, 0).lerp(Vector2(0, hw * 0.5), u1) + Vector2(0, y0)
				ci.draw_colored_polygon(PackedVector2Array([p0, p1, p1 + Vector2(-s * 0.03, s * 0.08), p0 + Vector2(-s * 0.03, s * 0.08)]), mod.call(Pal.AMBER if i % 2 == 0 else Pal.CREAM))
			ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-hw * 0.7, hw * 0.15), at + Vector2(-hw * 0.3, hw * 0.35), at + Vector2(-hw * 0.3, hw * 0.35 - s * 0.1), at + Vector2(-hw * 0.7, hw * 0.15 - s * 0.1)]), mod.call(Pal.CHARCOAL))
			# a sign on top
			var sign := at + Vector2(0, -s * 0.27 - s * 0.07)
			Draw.rounded_rect(ci, Rect2(sign - Vector2(s * 0.12, s * 0.06), Vector2(s * 0.24, s * 0.11)), mod.call(Pal.CORAL), s * 0.03)
			ci.draw_circle(sign + Vector2(0, -s * 0.005), s * 0.025, mod.call(Pal.CREAM))
		"water":
			var legs := s * 0.26
			for dx in [-0.17, 0.0, 0.17]:
				var x: float = float(dx) * s
				ci.draw_line(at + Vector2(x, x * -0.1 + s * 0.04), at + Vector2(x * 0.7, -legs), mod.call(Color("6E5440")), maxf(1.5, s * 0.03), true)
			var c := at + Vector2(0, -legs)
			var r := s * 0.2
			var h := s * 0.24
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r, 0), c + Vector2(r, 0), c + Vector2(r, -h), c + Vector2(-r, -h)]), mod.call(Color("5D9CC7")))
			Draw.ellipse(ci, c, Vector2(r, r * 0.45), mod.call(Color("4F86AD")), 18)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r, 0), c + Vector2(0, 0), c + Vector2(0, -h), c + Vector2(-r, -h)]), mod.call(Color("6FB0D9")))
			Draw.ellipse(ci, c + Vector2(0, -h), Vector2(r, r * 0.45), mod.call(Color("9ACFEB")), 18)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.05, -h), c + Vector2(r * 1.05, -h), c + Vector2(0, -h - s * 0.13)]), mod.call(Pal.CHARCOAL))
			reason_symbol(ci, c + Vector2(0, -h * 0.5), s * 0.07, "water", mod.call(Pal.CREAM))
		"cafe":
			box(ci, at + Vector2(s * 0.08, -s * 0.03), s * 0.17, s * 0.2, mod.call(Pal.CREAM), mod.call(Color("C98A6A")), mod.call(Color("A86C52")))
			# a table with a parasol
			var tbl := at + Vector2(-s * 0.13, s * 0.06)
			ci.draw_line(tbl, tbl + Vector2(0, -s * 0.34), mod.call(Pal.CHARCOAL), maxf(1.2, s * 0.02), true)
			ci.draw_colored_polygon(PackedVector2Array([tbl + Vector2(-s * 0.2, -s * 0.28), tbl + Vector2(s * 0.2, -s * 0.28), tbl + Vector2(0, -s * 0.42)]), mod.call(Pal.CORAL))
			ci.draw_colored_polygon(PackedVector2Array([tbl + Vector2(-s * 0.2, -s * 0.28), tbl + Vector2(-s * 0.07, -s * 0.28), tbl + Vector2(0, -s * 0.42)]), mod.call(Pal.CREAM))
			Draw.ellipse(ci, tbl + Vector2(0, -s * 0.1), Vector2(s * 0.09, s * 0.035), mod.call(Pal.CREAM), 12)
			ci.draw_circle(tbl + Vector2(0, -s * 0.12), s * 0.02, mod.call(Pal.AMBER_DEEP))
		"stairs":
			# the stairway hut from the street, with the market stall beside it
			box(ci, at + Vector2(s * 0.06, -s * 0.02), s * 0.2, s * 0.26, mod.call(Color("D9CDB5")), mod.call(Color("9AA6A8")), mod.call(Color("7C8A8D")))
			ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-s * 0.08, s * 0.05), at + Vector2(s * 0.04, s * 0.11), at + Vector2(s * 0.04, s * 0.11 - s * 0.17), at + Vector2(-s * 0.08, s * 0.05 - s * 0.17)]), mod.call(Pal.CHARCOAL))
			var stall := at + Vector2(-s * 0.24, s * 0.04)
			box(ci, stall, s * 0.1, s * 0.08, mod.call(Color("B8875A")), mod.call(Color("8E6844")), mod.call(Color("775537")))
			ci.draw_circle(stall + Vector2(-s * 0.03, -s * 0.1), s * 0.03, mod.call(Pal.CORAL))
			ci.draw_circle(stall + Vector2(s * 0.03, -s * 0.11), s * 0.03, mod.call(Pal.AMBER))
			ci.draw_circle(stall + Vector2(0, -s * 0.13), s * 0.028, mod.call(Pal.SAGE_DEEP))


## The four happiness reasons have a shape each (colour is never the only clue).
static func reason_symbol(ci: CanvasItem, c: Vector2, r: float, reason: String, color: Color) -> void:
	match reason:
		"connected":
			# a little bridge arc
			Draw.arc(ci, c + Vector2(0, r * 0.5), r * 0.9, PI, TAU, color, maxf(1.5, r * 0.28))
			ci.draw_line(c + Vector2(-r, r * 0.5), c + Vector2(r, r * 0.5), color, maxf(1.5, r * 0.28), true)
		"green":
			# a leaf
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.8, r * 0.6), c + Vector2(-r * 0.2, -r * 0.6), c + Vector2(r * 0.8, -r * 0.8), c + Vector2(r * 0.4, r * 0.3)]), color)
		"water":
			# a drop
			ci.draw_circle(c + Vector2(0, r * 0.25), r * 0.62, color)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.58, r * 0.1), c + Vector2(0, -r * 1.0), c + Vector2(r * 0.58, r * 0.1)]), color)
		"food":
			# a bowl
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r, -r * 0.1), c + Vector2(r, -r * 0.1), c + Vector2(r * 0.6, r * 0.7), c + Vector2(-r * 0.6, r * 0.7)]), color)
			ci.draw_line(c + Vector2(-r * 0.2, -r * 0.3), c + Vector2(r * 0.5, -r * 0.95), color, maxf(1.2, r * 0.2), true)
		"coin":
			ci.draw_circle(c, r, Pal.GOLD)
			Draw.ring(ci, c, r * 0.7, Pal.AMBER_DEEP, maxf(1.0, r * 0.18))
		"house":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r, 0), c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(r * 0.7, 0), c + Vector2(r * 0.7, r * 0.85), c + Vector2(-r * 0.7, r * 0.85), c + Vector2(-r * 0.7, 0)]), color)


## A face for a house's mood: smile (70+), straight (50-69), frown (under 50). Shape and colour.
static func mood(ci: CanvasItem, c: Vector2, r: float, score: int) -> void:
	var col := Pal.SAGE_DEEP if score >= 70 else (Pal.AMBER_DEEP if score >= 50 else Pal.CORAL)
	ci.draw_circle(c, r, Pal.CREAM)
	Draw.ring(ci, c, r, col, maxf(1.5, r * 0.18))
	ci.draw_circle(c + Vector2(-r * 0.33, -r * 0.2), r * 0.12, Pal.CHARCOAL)
	ci.draw_circle(c + Vector2(r * 0.33, -r * 0.2), r * 0.12, Pal.CHARCOAL)
	var w := maxf(1.4, r * 0.16)
	if score >= 70:
		Draw.arc(ci, c + Vector2(0, r * 0.05), r * 0.45, 0.2, PI - 0.2, Pal.CHARCOAL, w)
	elif score >= 50:
		ci.draw_line(c + Vector2(-r * 0.35, r * 0.35), c + Vector2(r * 0.35, r * 0.35), Pal.CHARCOAL, w, true)
	else:
		Draw.arc(ci, c + Vector2(0, r * 0.65), r * 0.4, PI + 0.3, TAU - 0.3, Pal.CHARCOAL, w)


## A coin bubble with a number (a shop or the market holding coins).
static func coin_bubble(ci: CanvasItem, c: Vector2, r: float, n: int, font: Font, px: int) -> void:
	Draw.shadow(ci, Rect2(c - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), r, Vector2(0, 2), 4.0, 0.2)
	ci.draw_circle(c, r, Pal.CREAM)
	Draw.ring(ci, c, r, Pal.AMBER_DEEP, maxf(1.5, r * 0.12))
	reason_symbol(ci, c + Vector2(-r * 0.38, 0), r * 0.36, "coin", Pal.GOLD)
	if font != null:
		var text := str(n)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		ci.draw_string(font, Vector2(c.x + r * 0.1 - w * 0.25, c.y + font.get_ascent(px) * 0.4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Pal.CHARCOAL)
