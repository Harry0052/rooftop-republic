class_name BuildCard
extends Button
## One building in the catalog at the bottom of the city: its picture, name
## and price. Drag it onto a roof cell, or tap it and then tap a cell. A locked
## card shows a padlock; one you cannot afford shows its price in red.

var type: String
var city: City
var selected: bool = false
var _t: float = 0.0


func _init(p_type: String, p_city: City) -> void:
	type = p_type
	city = p_city
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(60.0, 84.0 + 12.0 * (UI.text_scale - 1.0) / 0.15)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_text = true
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var open := city.is_unlocked(type)
	var afford := city.coins() >= city.cost_of(type)
	Draw.shadow(self, r, 14.0, Vector2(0, 3), 5.0, 0.16)
	Draw.rounded_rect(self, r, Pal.CREAM if open else Pal.CREAM_DEEP, 14.0)
	if selected:
		Draw.rounded_outline(self, r.grow(-1.5), Pal.TEAL, 13.0, 3.5)
	elif button_pressed:
		Draw.rounded_rect(self, r, Draw.alpha(Pal.INK, 0.08), 14.0)
	var s := minf(size.x * 0.9, 58.0)
	var art_at := Vector2(size.x * 0.5, size.y * 0.5 - 2.0)
	if open:
		RoofArt.building(self, type, art_at, s, {"t": _t, "calm": true})
	else:
		RoofArt.building(self, type, art_at, s, {"dim": true, "alpha": 0.6, "calm": true})
		_lock(Vector2(size.x - 14.0, 16.0))
	if UI.font_bold == null:
		return
	var name_px := UI.fs(12)
	var label := city.type_name(type)
	var w := UI.font_bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, name_px).x
	while w > size.x - 6.0 and name_px > 9:
		name_px -= 1
		w = UI.font_bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, name_px).x
	draw_string(UI.font_bold, Vector2((size.x - w) * 0.5, size.y - 22.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, name_px, Pal.INK if open else Pal.INK_SOFT)
	var price := str(city.cost_of(type)) if open else "locked"
	var ppx := UI.fs(12)
	var pw := UI.font_bold.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, ppx).x + (14.0 if open else 0.0)
	var px0 := (size.x - pw) * 0.5
	if open:
		RoofArt.reason_symbol(self, Vector2(px0 + 5.0, size.y - 10.0), 5.0, "coin", Pal.GOLD)
		px0 += 14.0
	draw_string(UI.font_bold, Vector2(px0, size.y - 5.0), price, HORIZONTAL_ALIGNMENT_LEFT, -1, ppx, (Pal.INK if afford else Pal.CORAL) if open else Pal.INK_SOFT)


func _lock(c: Vector2) -> void:
	Draw.rounded_rect(self, Rect2(c - Vector2(7, 3), Vector2(14, 11)), Pal.INK_SOFT, 3.0)
	Draw.arc(self, c + Vector2(0, -3), 4.5, PI, TAU, Pal.INK_SOFT, 2.5)
