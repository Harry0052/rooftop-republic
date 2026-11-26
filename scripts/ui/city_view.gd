class_name CityView
extends Control
## One district as an isometric toy city above a hazy street: rooftops of
## different heights, the bridges between them, the buildings on them, and
## the commuters walking the bridges.
##
## It draws what the rules say and nothing else, and it owns the one mapping
## between the district plane and the screen (to_screen / pick), with zoom and
## pan, so what is touched is always what is drawn (blueprint T06).

const FLOOR := 0.3              ## how tall one floor is, in tile widths
const BRIDGE_W := 0.42          ## bridge deck width, in tiles
const MIN_ZOOM := 1.0
const MAX_ZOOM := 2.4

var city: City
var did: String = ""
## Where the district goes (this control's coordinates); it is fitted into this at zoom 1.
var area: Rect2 = Rect2(0, 0, 390, 600)
var zoom: float = 1.0
var pan: Vector2 = Vector2.ZERO

## Previews while the player drags: a building card over a cell, or a bridge from a roof.
var ghost_type: String = ""
var ghost_pos: Vector2 = Vector2.ZERO
var bridge_from: String = ""
var bridge_pos: Vector2 = Vector2.ZERO
## The building or bridge being inspected (drawn with a ring).
var selected_id: int = 0
var selected_bridge: Array = []
## False on the home screen: no coin bubbles or faces, just the city.
var decorate: bool = true
## Roofs to flash after a route change (roof id -> seconds left).
var flash: Dictionary = {}

var _t: float = 0.0
var _commuters: Array[Dictionary] = []
var _bounds := Rect2()
var _bounds_for: String = ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_t += delta
	for k in flash.keys():
		flash[k] = float(flash[k]) - delta
		if float(flash[k]) <= 0.0:
			flash.erase(k)
	var keep: Array[Dictionary] = []
	for c in _commuters:
		c["u"] = float(c["u"]) + delta * float(c["speed"])
		if float(c["u"]) < 1.0:
			keep.append(c)
	_commuters = keep
	queue_redraw()


# ---- the mapping (T06) --------------------------------------------------------------------
func _plane_uv(p: Vector2, elev: float) -> Vector2:
	return Vector2((p.x - p.y) * 0.5, (p.x + p.y) * 0.25 - elev * FLOOR)


## The district's extent in tile units (rooftops, the street under them, and room for what stands on top).
func _extent() -> Rect2:
	if _bounds_for == did:
		return _bounds
	var r := Rect2()
	var first := true
	for roof in city.roofs(did):
		var a := Vector2(float(roof["at"][0]), float(roof["at"][1]))
		var sz := Vector2(float(roof["size"][0]), float(roof["size"][1]))
		for corner in [a, a + Vector2(sz.x, 0), a + Vector2(0, sz.y), a + sz]:
			for e in [0.0, float(roof["floors"])]:
				var q := _plane_uv(corner, e)
				if first:
					r = Rect2(q, Vector2.ZERO)
					first = false
				else:
					r = r.expand(q)
	r = r.grow_individual(0.3, 0.75, 0.3, 0.1)
	_bounds = r
	_bounds_for = did
	return r


## The tile width at zoom 1 (the whole district fits the area).
func fit_tile() -> float:
	var e := _extent()
	return clampf(minf(area.size.x / maxf(1.0, e.size.x), area.size.y / maxf(1.0, e.size.y)), 18.0, 140.0)


func tile() -> float:
	return fit_tile() * zoom


func to_screen(p: Vector2, elev: float) -> Vector2:
	var e := _extent()
	var uv := _plane_uv(p, elev) - e.get_center()
	return area.get_center() + pan + uv * tile()


## The district plane point under a screen point, on a surface at this elevation.
func to_plane(screen: Vector2, elev: float) -> Vector2:
	var e := _extent()
	var uv := (screen - area.get_center() - pan) / tile() + e.get_center()
	uv.y += elev * FLOOR
	# u = (x - y) / 2, v = (x + y) / 4
	return Vector2(uv.x + 2.0 * uv.y, 2.0 * uv.y - uv.x)


func roof_elev(rid: String) -> float:
	return float(city.roof(did, rid).get("floors", 1.0))


func cell_center(rid: String, cell: Vector2i) -> Vector2:
	var r := city.roof(did, rid)
	var p := Vector2(float(r["at"][0]) + float(cell.x) + 0.5, float(r["at"][1]) + float(cell.y) + 0.5)
	return to_screen(p, roof_elev(rid))


func roof_center(rid: String) -> Vector2:
	var r := city.roof(did, rid)
	var p := Vector2(float(r["at"][0]) + float(r["size"][0]) * 0.5, float(r["at"][1]) + float(r["size"][1]) * 0.5)
	return to_screen(p, roof_elev(rid))


## Zooms about a screen point: what is under it stays under it.
func zoom_at(new_zoom: float, focus: Vector2) -> void:
	var z := clampf(new_zoom, MIN_ZOOM, MAX_ZOOM)
	var before := (focus - area.get_center() - pan) / tile()
	zoom = z
	pan = focus - area.get_center() - before * tile()
	clamp_pan()


func clamp_pan() -> void:
	if zoom <= MIN_ZOOM + 0.001:
		pan = Vector2.ZERO
		return
	var e := _extent()
	var half := e.size * tile() * 0.5
	var room := (half - area.size * 0.5).max(Vector2.ZERO) + area.size * 0.25
	pan = pan.clamp(-room, room)


## Roofs from the front to the back (for picking: the nearest roof wins).
func _roofs_front_to_back() -> Array:
	var list := city.roofs(did).duplicate()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _depth(a) > _depth(b))
	return list


static func _depth(r: Dictionary) -> float:
	return float(r["at"][0]) + float(r["size"][0]) * 0.5 + float(r["at"][1]) + float(r["size"][1]) * 0.5


## The rooftop cell under a screen point: {"roof", "cell"} or {}.
func cell_at(screen: Vector2) -> Dictionary:
	for r in _roofs_front_to_back():
		var rid := str(r["id"])
		var p := to_plane(screen, roof_elev(rid)) - Vector2(float(r["at"][0]), float(r["at"][1]))
		if p.x >= 0.0 and p.y >= 0.0 and p.x < float(r["size"][0]) and p.y < float(r["size"][1]):
			return {"roof": rid, "cell": Vector2i(int(floor(p.x)), int(floor(p.y)))}
	return {}


## The roof under a screen point, its top or its walls ("" if none).
func roof_at(screen: Vector2) -> String:
	var hit := cell_at(screen)
	if not hit.is_empty():
		return str(hit["roof"])
	for r in _roofs_front_to_back():
		var rid := str(r["id"])
		if Geometry2D.is_point_in_polygon(screen, _roof_outline(r)):
			return rid
	return ""


## The whole silhouette of a roof block on screen (top and walls).
func _roof_outline(r: Dictionary) -> PackedVector2Array:
	var a := Vector2(float(r["at"][0]), float(r["at"][1]))
	var sz := Vector2(float(r["size"][0]), float(r["size"][1]))
	var e := float(r["floors"])
	return PackedVector2Array([
		to_screen(a, e), to_screen(a + Vector2(sz.x, 0), e), to_screen(a + Vector2(sz.x, 0), 0.0),
		to_screen(a + sz, 0.0), to_screen(a + Vector2(0, sz.y), 0.0), to_screen(a + Vector2(0, sz.y), e),
	])


## The box a building can be touched in: its cell and the shape standing on it.
func building_rect(b: Dictionary) -> Rect2:
	var c := cell_center(str(b["roof"]), Vector2i(int(b["cell"][0]), int(b["cell"][1])))
	var s := tile()
	return Rect2(c.x - s * 0.42, c.y - s * 0.62, s * 0.84, s * 0.86)


func market_rect() -> Rect2:
	var rid := city.commons(did)
	var r := city.roof(did, rid)
	var c := cell_center(rid, Vector2i(int(r["stairs"][0]), int(r["stairs"][1])))
	var s := tile()
	return Rect2(c.x - s * 0.42, c.y - s * 0.62, s * 0.84, s * 0.86)


func bridge_ends(a: String, b: String) -> Array:
	var l := city.link(did, a, b)
	if l.is_empty():
		return []
	var from_is_a := str(l["a"]) == a
	var pa := to_screen(l["from"], roof_elev(str(l["a"])))
	var pb := to_screen(l["to"], roof_elev(str(l["b"])))
	return [pa, pb] if from_is_a else [pb, pa]


## What is under a finger: a building, the street market, a bridge, a roof cell, a roof, or nothing.
## Buildings stand up from their cells, so they are checked first, nearest first.
func pick(screen: Vector2) -> Dictionary:
	var list := city.buildings_in(did).duplicate()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _bdepth(a) > _bdepth(b))
	for b in list:
		if building_rect(b).has_point(screen):
			return {"kind": "building", "id": int(b["id"]), "roof": str(b["roof"])}
	if city.is_open(did) and market_rect().has_point(screen):
		return {"kind": "market", "roof": city.commons(did)}
	for br in city.bridges_in(did):
		var ends := bridge_ends(str(br["a"]), str(br["b"]))
		var q := Geometry2D.get_closest_point_to_segment(screen, ends[0], ends[1])
		if q.distance_to(screen) < maxf(16.0, tile() * 0.3) and q.distance_to(ends[0]) > tile() * 0.15 and q.distance_to(ends[1]) > tile() * 0.15:
			return {"kind": "bridge", "a": str(br["a"]), "b": str(br["b"])}
	var hit := cell_at(screen)
	if not hit.is_empty():
		return {"kind": "cell", "roof": str(hit["roof"]), "cell": hit["cell"]}
	var rid := roof_at(screen)
	if not rid.is_empty():
		return {"kind": "roof", "roof": rid}
	return {"kind": "none"}


func _bdepth(b: Dictionary) -> float:
	var r := city.roof(did, str(b["roof"]))
	return float(r["at"][0]) + float(b["cell"][0]) + float(r["at"][1]) + float(b["cell"][1])


## The commuters' first walk over a new bridge (the signature moment).
func celebrate_bridge(a: String, b: String, from: String) -> void:
	var calm := App.reduced_motion()
	for i in (4 if calm else 12):
		_commuters.append({"a": from, "b": b if from == a else a, "u": -float(i) * 0.12, "speed": 0.45 + 0.05 * float(i % 3), "first": true})


# ---- drawing ------------------------------------------------------------------------------
func _draw() -> void:
	if city == null or did.is_empty():
		return
	var s := tile()
	var calm := App.reduced_motion()
	var theme: Array = Pal.THEMES.get(str(city.district(did).get("theme", "brick")), Pal.THEMES["brick"])
	var reach := city.reached(did)
	var dragging_building := not ghost_type.is_empty()
	# the street far below: a haze nobody walks in
	var street := to_screen(Vector2.ZERO, 0.0).y
	var roofs := city.roofs(did).duplicate()
	roofs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _depth(a) < _depth(b))
	for r in roofs:
		_draw_roof(r, s, theme, reach.has(str(r["id"])), dragging_building)
	_draw_bridges(s, calm)
	var hover := cell_at(ghost_pos) if dragging_building else {}
	# buildings, back to front, then their bubbles on top of everything
	var list := city.buildings_in(did).duplicate()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _bdepth(a) < _bdepth(b))
	var stairs_drawn := false
	var commons := city.commons(did)
	var cr := city.roof(did, commons)
	var stairs_depth := float(cr["at"][0]) + float(cr["stairs"][0]) + float(cr["at"][1]) + float(cr["stairs"][1])
	for b in list:
		if not stairs_drawn and _bdepth(b) > stairs_depth:
			_draw_stairs(s)
			stairs_drawn = true
		var on := reach.has(str(b["roof"]))
		var at := cell_center(str(b["roof"]), Vector2i(int(b["cell"][0]), int(b["cell"][1])))
		RoofArt.building(self, str(b["type"]), at, s, {"t": _t, "calm": calm, "dim": not on})
		if int(b["id"]) == selected_id:
			Draw.ring(self, at + Vector2(0, -s * 0.18), s * 0.5, Pal.TEAL, maxf(2.0, s * 0.05))
	if not stairs_drawn:
		_draw_stairs(s)
	if not hover.is_empty():
		_draw_ghost(hover, s)
	if not bridge_from.is_empty():
		_draw_bridge_preview(s)
	if decorate:
		_draw_bubbles(list, s, reach)


func _draw_roof(r: Dictionary, s: float, theme: Array, reached: bool, highlight_free: bool) -> void:
	var rid := str(r["id"])
	var a := Vector2(float(r["at"][0]), float(r["at"][1]))
	var sz := Vector2(float(r["size"][0]), float(r["size"][1]))
	var e := float(r["floors"])
	var wall: Color = theme[0]
	var shade: Color = theme[1]
	var top: Color = theme[2]
	var rim: Color = theme[3]
	if not reached:
		wall = wall.lerp(Pal.HAZE, 0.45)
		shade = shade.lerp(Pal.HAZE, 0.45)
		top = top.lerp(Pal.HAZE, 0.5)
	var p00 := to_screen(a, e)
	var p10 := to_screen(a + Vector2(sz.x, 0), e)
	var p01 := to_screen(a + Vector2(0, sz.y), e)
	var p11 := to_screen(a + sz, e)
	var g01 := to_screen(a + Vector2(0, sz.y), 0.0)
	var g11 := to_screen(a + sz, 0.0)
	var g10 := to_screen(a + Vector2(sz.x, 0), 0.0)
	# the two walls that face us, fading into the street haze
	draw_colored_polygon(PackedVector2Array([p01, p11, g11, g01]), wall)
	draw_colored_polygon(PackedVector2Array([p11, p10, g10, g11]), shade)
	_draw_windows(p01, p11, g01, e, s, Draw.darken(wall, 0.22))
	_draw_windows(p11, p10, g11, e, s, Draw.darken(shade, 0.2))
	var haze_h := s * 0.5
	draw_polygon(PackedVector2Array([g01 + Vector2(0, -haze_h), g11 + Vector2(0, -haze_h), g11, g01]), PackedColorArray([Draw.alpha(Pal.HAZE, 0.0), Draw.alpha(Pal.HAZE, 0.0), Pal.HAZE, Pal.HAZE]))
	draw_polygon(PackedVector2Array([g11 + Vector2(0, -haze_h), g10 + Vector2(0, -haze_h), g10, g11]), PackedColorArray([Draw.alpha(Pal.HAZE, 0.0), Draw.alpha(Pal.HAZE, 0.0), Pal.HAZE, Pal.HAZE]))
	# the roof top, a parapet, and the cell grid
	var top_poly := PackedVector2Array([p00, p10, p11, p01])
	draw_colored_polygon(top_poly, top)
	var lip := s * 0.05
	draw_colored_polygon(PackedVector2Array([p01, p11, p11 + Vector2(0, -lip), p01 + Vector2(0, -lip)]), rim)
	draw_colored_polygon(PackedVector2Array([p11, p10, p10 + Vector2(0, -lip), p11 + Vector2(0, -lip)]), Draw.darken(rim, 0.12))
	var outline := top_poly.duplicate()
	outline.append(p00)
	draw_polyline(outline, Draw.darken(rim, 0.25), maxf(1.0, s * 0.02), true)
	for i in range(1, int(sz.x)):
		draw_line(to_screen(a + Vector2(i, 0), e), to_screen(a + Vector2(i, sz.y), e), Draw.alpha(rim, 0.55), maxf(1.0, s * 0.012), true)
	for j in range(1, int(sz.y)):
		draw_line(to_screen(a + Vector2(0, j), e), to_screen(a + Vector2(sz.x, j), e), Draw.alpha(rim, 0.55), maxf(1.0, s * 0.012), true)
	if not reached:
		Draw.dashed_line(self, p00, p10, Pal.SLATE, 1.5, 6.0, 5.0)
		Draw.dashed_line(self, p10, p11, Pal.SLATE, 1.5, 6.0, 5.0)
		Draw.dashed_line(self, p11, p01, Pal.SLATE, 1.5, 6.0, 5.0)
		Draw.dashed_line(self, p01, p00, Pal.SLATE, 1.5, 6.0, 5.0)
	if flash.has(rid):
		var k := clampf(float(flash[rid]), 0.0, 1.0)
		draw_colored_polygon(top_poly, Draw.alpha(Pal.TEAL if reached else Pal.CORAL, 0.35 * k))
	# while a building card is dragged: every free cell it could go on
	if highlight_free and reached:
		for c in city.free_cells(did, rid):
			var cc := cell_center(rid, c)
			var d := _diamond(cc, s * 0.42)
			draw_colored_polygon(d, Draw.alpha(Pal.SAGE, 0.35))
			d.append(d[0])
			draw_polyline(d, Pal.SAGE_DEEP, maxf(1.5, s * 0.03), true)


func _draw_windows(top_l: Vector2, top_r: Vector2, ground_l: Vector2, floors: float, s: float, color: Color) -> void:
	var rows := int(floor(floors))
	var down := ground_l - top_l
	var along := top_r - top_l
	var cols := int(round(along.length() / (s * 0.34)))
	for row in rows:
		var v := (float(row) + 0.45) / maxf(floors, 1.0)
		if v > 0.85:
			continue
		for col in cols:
			var u := (float(col) + 0.5) / float(cols)
			var c := top_l + along * u + down * v
			var w := along.normalized() * s * 0.07
			var h := Vector2(0, s * 0.08)
			draw_colored_polygon(PackedVector2Array([c - w - h, c + w - h, c + w + h, c - w + h]), color)


func _diamond(c: Vector2, hw: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(0, -hw * 0.5), c + Vector2(hw, 0), c + Vector2(0, hw * 0.5), c + Vector2(-hw, 0)])


func _draw_stairs(s: float) -> void:
	var rid := city.commons(did)
	var r := city.roof(did, rid)
	var at := cell_center(rid, Vector2i(int(r["stairs"][0]), int(r["stairs"][1])))
	RoofArt.building(self, "stairs", at, s, {"t": _t})


## A bridge deck's four corners on screen, from roof a's end to roof b's: worked out on the
## district plane (the deck's width runs along the other axis), then each end at its roof's height.
func _deck(a: String, b: String) -> PackedVector2Array:
	var l := city.link(did, a, b)
	if l.is_empty():
		return PackedVector2Array()
	var p0: Vector2 = l["from"]
	var p1: Vector2 = l["to"]
	var e0 := roof_elev(str(l["a"]))
	var e1 := roof_elev(str(l["b"]))
	if str(l["a"]) != a:
		var tp := p0
		p0 = p1
		p1 = tp
		var te := e0
		e0 = e1
		e1 = te
	var off := Vector2(0, BRIDGE_W * 0.5) if str(l["axis"]) == "x" else Vector2(BRIDGE_W * 0.5, 0)
	return PackedVector2Array([to_screen(p0 - off, e0), to_screen(p1 - off, e1), to_screen(p1 + off, e1), to_screen(p0 + off, e0)])


func _draw_bridges(s: float, calm: bool) -> void:
	for br in city.bridges_in(did):
		var a := str(br["a"])
		var b := str(br["b"])
		var ends := bridge_ends(a, b)
		var pa: Vector2 = ends[0]
		var pb: Vector2 = ends[1]
		var steel := str(br["kind"]) == "steel"
		var deck := _deck(a, b)
		draw_colored_polygon(deck, Color("8C9AA3") if steel else Color("B8875A"))
		# planks or girders across the deck
		var n := int(pa.distance_to(pb) / maxf(4.0, s * 0.09))
		for i in range(1, n):
			var u := float(i) / float(n)
			draw_line(deck[0].lerp(deck[1], u), deck[3].lerp(deck[2], u), Color("6F7C85") if steel else Color("8E6844"), maxf(1.0, s * 0.015), true)
		# side rails (a rope sags a little, steel stays straight)
		for side in [[deck[0], deck[1]], [deck[3], deck[2]]]:
			var p0: Vector2 = side[0]
			var p1: Vector2 = side[1]
			var lift := Vector2(0, -s * 0.12)
			if steel:
				draw_line(p0 + lift, p1 + lift, Pal.CHARCOAL, maxf(1.5, s * 0.03), true)
			else:
				var pts := PackedVector2Array()
				for k in 9:
					var u := float(k) / 8.0
					pts.append(p0.lerp(p1, u) + lift + Vector2(0, sin(u * PI) * s * 0.05))
				draw_polyline(pts, Color("6E5440"), maxf(1.2, s * 0.022), true)
			draw_line(p0, p0 + lift, Pal.CHARCOAL, maxf(1.2, s * 0.025), true)
			draw_line(p1, p1 + lift, Pal.CHARCOAL, maxf(1.2, s * 0.025), true)
		if selected_bridge.size() == 2 and City._key(a, b) == City._key(str(selected_bridge[0]), str(selected_bridge[1])):
			var ring := deck.duplicate()
			ring.append(deck[0])
			draw_polyline(ring, Pal.TEAL, maxf(2.0, s * 0.05), true)
		# everyday commuters: a few, coming and going
		var houses := city.count_of("house", did)
		var walkers := mini(3, int(ceil(float(houses) / 2.0)))
		for i in walkers:
			var u := fposmod((0.3 if calm else _t * 0.12) + float(i) / float(maxi(1, walkers)) + float(a.length()) * 0.07, 1.0)
			if i % 2 == 1:
				u = 1.0 - u
			_draw_walker(pa.lerp(pb, u), s, i)
	for c in _commuters:
		var u := float(c["u"])
		if u < 0.0:
			continue
		var ends := bridge_ends(str(c["a"]), str(c["b"]))
		if ends.is_empty():
			continue
		var hop := 0.0 if App.reduced_motion() else absf(sin(u * 40.0)) * s * 0.03
		_draw_walker((ends[0] as Vector2).lerp(ends[1], u) + Vector2(0, -hop), s, int(u * 100.0))


func _draw_walker(at: Vector2, s: float, k: int) -> void:
	var colors := [Pal.CORAL, Pal.TEAL_DEEP, Pal.AMBER_DEEP, Pal.CHARCOAL]
	var body: Color = colors[posmod(k, colors.size())]
	var r := maxf(2.2, s * 0.05)
	draw_line(at, at + Vector2(0, -r * 2.2), body, r * 1.4, true)
	draw_circle(at + Vector2(0, -r * 3.0), r * 0.85, Color("F3D2B3"))


func _draw_ghost(hover: Dictionary, s: float) -> void:
	var rid := str(hover["roof"])
	var cell: Vector2i = hover["cell"]
	var at := cell_center(rid, cell)
	var ok := bool(city.can_place(ghost_type, did, rid, cell)["ok"])
	var d := _diamond(at, s * 0.46)
	draw_colored_polygon(d, Draw.alpha(Pal.SAGE if ok else Pal.CORAL, 0.55))
	RoofArt.building(self, ghost_type, at, s, {"alpha": 0.75 if ok else 0.4, "t": _t, "calm": true})


func _draw_bridge_preview(s: float) -> void:
	var from := roof_center(bridge_from)
	var target := roof_at(bridge_pos)
	var ok := false
	var a := from
	var b := bridge_pos
	if not target.is_empty() and target != bridge_from:
		var check := city.can_bridge(did, bridge_from, target)
		ok = bool(check["ok"])
		var ends := bridge_ends(bridge_from, target)
		if not ends.is_empty():
			a = ends[0]
			b = ends[1]
	# every roof this one could be joined to, lit up
	for l in city.links(did):
		var other := ""
		if str(l["a"]) == bridge_from:
			other = str(l["b"])
		elif str(l["b"]) == bridge_from:
			other = str(l["a"])
		if other.is_empty() or city.has_bridge(did, bridge_from, other):
			continue
		var can := bool(city.can_bridge(did, bridge_from, other)["ok"])
		Draw.ring(self, roof_center(other), s * 0.3, Draw.alpha(Pal.TEAL if can else Pal.SLATE, 0.8), maxf(2.0, s * 0.04))
	var col := Pal.TEAL if ok else (Pal.CORAL if not target.is_empty() and target != bridge_from else Draw.alpha(Pal.TEAL, 0.6))
	if ok:
		draw_colored_polygon(_deck(bridge_from, target), Draw.alpha(Pal.TEAL, 0.5))
	Draw.dashed_line(self, a, b, col, maxf(3.0, s * 0.06), s * 0.16, s * 0.1, -_t * 40.0)
	draw_circle(b, maxf(6.0, s * 0.1), col)


func _draw_bubbles(list: Array, s: float, reach: Dictionary) -> void:
	var font := UI.font_bold
	var px := maxi(11, int(s * 0.2))
	for b in list:
		var at := cell_center(str(b["roof"]), Vector2i(int(b["cell"][0]), int(b["cell"][1])))
		var type := str(b["type"])
		if type == "house":
			var h := city.happiness(b)
			RoofArt.mood(self, at + Vector2(s * 0.3, -s * 0.62), maxf(7.0, s * 0.13), int(h["score"]))
		elif City.EARNERS.has(type):
			var n := int(floor(float(b["stored"]) + 0.0001))
			if not reach.has(str(b["roof"])):
				_closed_sign(at + Vector2(0, -s * 0.62), s)
			elif n >= 1:
				var bob := 0.0 if App.reduced_motion() else sin(_t * 3.0 + float(b["id"])) * s * 0.03
				RoofArt.coin_bubble(self, at + Vector2(0, -s * 0.7 + bob), maxf(14.0, s * 0.24), n, font, px)
	var m := int(floor(city.market_stored(did) + 0.0001))
	if m >= 1:
		var rid := city.commons(did)
		var r := city.roof(did, rid)
		var at := cell_center(rid, Vector2i(int(r["stairs"][0]), int(r["stairs"][1])))
		var bob := 0.0 if App.reduced_motion() else sin(_t * 3.0) * s * 0.03
		RoofArt.coin_bubble(self, at + Vector2(-s * 0.1, -s * 0.66 + bob), maxf(14.0, s * 0.24), m, font, px)


func _closed_sign(c: Vector2, s: float) -> void:
	var r := maxf(9.0, s * 0.14)
	draw_circle(c, r, Pal.CREAM)
	Draw.ring(self, c, r, Pal.CORAL, maxf(1.5, r * 0.16))
	draw_line(c + Vector2(-r * 0.5, -r * 0.5), c + Vector2(r * 0.5, r * 0.5), Pal.CORAL, maxf(1.5, r * 0.2), true)
	draw_line(c + Vector2(r * 0.5, -r * 0.5), c + Vector2(-r * 0.5, r * 0.5), Pal.CORAL, maxf(1.5, r * 0.2), true)
