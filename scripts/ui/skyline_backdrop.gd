class_name SkylineBackdrop
extends Control
## The sky behind the rooftops: a warm evening gradient with a far skyline of
## other roofs and chimneys, and a haze where the street should be.

var _t: float = 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if App.reduced_motion():
		return
	_t += delta
	queue_redraw()


func _draw() -> void:
	var sz := size
	Draw.v_gradient(self, Rect2(Vector2.ZERO, sz), [Pal.SKY_TOP, Pal.SKY_LOW, Pal.HAZE])
	# the sun, low and warm
	Draw.glow(self, Vector2(sz.x * 0.78, sz.y * 0.2), sz.x * 0.22, Draw.alpha(Pal.AMBER, 0.45))
	draw_circle(Vector2(sz.x * 0.78, sz.y * 0.2), sz.x * 0.06, Draw.alpha(Color("FFE3B0"), 0.9))
	# two layers of far roofs
	for layer in 2:
		var base := sz.y * (0.62 + 0.12 * float(layer))
		var col := Draw.alpha(Pal.SLATE, 0.18 + 0.12 * float(layer))
		var x := -20.0 + fposmod(_t * (2.0 + 2.0 * float(layer)), 40.0) - 40.0
		var k := layer * 7
		var pts := PackedVector2Array([Vector2(x, sz.y)])
		while x < sz.x + 40.0:
			var w := 26.0 + float((k * 37) % 23)
			var h := 30.0 + float((k * 53) % 70)
			pts.append(Vector2(x, base - h))
			if k % 3 == 0:
				pts.append(Vector2(x + w * 0.3, base - h))
				pts.append(Vector2(x + w * 0.3, base - h - 14.0))
				pts.append(Vector2(x + w * 0.42, base - h - 14.0))
				pts.append(Vector2(x + w * 0.42, base - h))
			pts.append(Vector2(x + w, base - h))
			x += w
			k += 1
		pts.append(Vector2(x, sz.y))
		draw_colored_polygon(pts, col)
	# a few birds
	if not App.reduced_motion():
		for i in 3:
			var p := Vector2(fposmod(_t * 18.0 + float(i) * 140.0, sz.x + 80.0) - 40.0, sz.y * (0.14 + 0.05 * float(i)))
			var flap := sin(_t * 6.0 + float(i)) * 4.0
			draw_polyline(PackedVector2Array([p + Vector2(-7, flap), p, p + Vector2(7, flap)]), Draw.alpha(Pal.CHARCOAL, 0.45), 2.0, true)
