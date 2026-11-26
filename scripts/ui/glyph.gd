class_name Glyph
extends Control
## A small drawn picture for a container: a building, a happiness face, a
## happiness reason (with a tick or a cross), a coin.
##   Glyph.new("building", 56.0, {"type": "house"})   Glyph.new("mood", 32.0, {"score": 80})
##   Glyph.new("reason", 24.0, {"reason": "water", "got": true})   Glyph.new("coin", 22.0)

var kind: String = "building"
var args: Dictionary = {}


func _init(p_kind: String = "building", p_size: float = 48.0, p_args: Dictionary = {}) -> void:
	kind = p_kind
	args = p_args
	custom_minimum_size = Vector2(p_size, p_size)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	match kind:
		"building":
			RoofArt.building(self, str(args.get("type", "house")), c + Vector2(0, s * 0.22), s * 0.95, {"calm": true})
		"mood":
			RoofArt.mood(self, c, s * 0.46, int(args.get("score", 50)))
		"reason":
			var got := bool(args.get("got", true))
			var reason := str(args.get("reason", "green"))
			var col: Color = Pal.REASON.get(reason, Pal.INK)
			draw_circle(c, s * 0.48, Draw.alpha(col, 0.16) if got else Draw.alpha(Pal.SLATE, 0.12))
			RoofArt.reason_symbol(self, c + Vector2(-s * 0.06, 0), s * 0.26, reason, col if got else Pal.SLATE)
			# a tick or a cross in the corner: never colour alone
			var m := c + Vector2(s * 0.3, s * 0.28)
			draw_circle(m, s * 0.17, Pal.CREAM)
			if got:
				draw_polyline(PackedVector2Array([m + Vector2(-s * 0.08, 0), m + Vector2(-s * 0.02, s * 0.06), m + Vector2(s * 0.09, -s * 0.07)]), Pal.SAGE_DEEP, maxf(1.5, s * 0.07), true)
			else:
				draw_line(m + Vector2(-s * 0.06, -s * 0.06), m + Vector2(s * 0.06, s * 0.06), Pal.CORAL, maxf(1.5, s * 0.07), true)
				draw_line(m + Vector2(s * 0.06, -s * 0.06), m + Vector2(-s * 0.06, s * 0.06), Pal.CORAL, maxf(1.5, s * 0.07), true)
		"coin":
			RoofArt.reason_symbol(self, c, s * 0.42, "coin", Pal.GOLD)
