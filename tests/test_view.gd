extends TestCase
## The city view's one mapping between the district and the screen: at any
## zoom and pan, what is touched is what is drawn there (blueprint T06).

const D1 := "old_quarter"
const D2 := "canal_heights"


func _view(c: City, did: String) -> CityView:
	var v := CityView.new()
	v.city = c
	v.did = did
	v.area = Rect2(8, 120, 374, 560)
	add(v)
	return v


func _built_city() -> City:
	var c := CityFixtures.rich(2000)
	c.s["unlocked"].append_array(["water", "cafe", "steel"])
	c.s["open"].append(D2)
	for did in [D1, D2]:
		var reach := c.reached(did)
		var guard := 0
		while reach.size() < c.roofs(did).size() and guard < 20:
			guard += 1
			for l in c.links(did):
				c.build_bridge(did, str(l["a"]), str(l["b"]))
			reach = c.reached(did)
		var types := ["house", "garden", "shop", "water", "cafe"]
		var k := 0
		for r in c.roofs(did):
			for cell in c.free_cells(did, str(r["id"])):
				if k % 2 == 0:
					c.place(str(types[k % types.size()]), did, str(r["id"]), cell)
				k += 1
	return c


func test_t06_zoom_does_not_shift_touch_targets() -> void:
	var c := _built_city()
	for did in [D1, D2]:
		var v := _view(c, did)
		var checked := 0
		var wrong: PackedStringArray = []
		for z in [1.0, 1.37, 1.8, 2.4]:
			for pan in [Vector2.ZERO, Vector2(60, -40), Vector2(-90, 75)]:
				v.zoom = 1.0
				v.pan = Vector2.ZERO
				v.zoom_at(float(z), v.area.get_center() + (pan as Vector2) * 0.5)
				v.pan += pan
				v.clamp_pan()
				for r in c.roofs(did):
					var rid := str(r["id"])
					for j in int(r["size"][1]):
						for i in int(r["size"][0]):
							var cell := Vector2i(i, j)
							var at := v.cell_center(rid, cell)
							var hit := v.cell_at(at)
							checked += 1
							if hit.is_empty() or str(hit["roof"]) != rid or hit["cell"] != cell:
								wrong.append("%s %s at zoom %.2f" % [rid, str(cell), float(z)])
				for b in c.buildings_in(did):
					var p := v.pick(v.building_rect(b).get_center())
					checked += 1
					if str(p["kind"]) != "building" or int(p["id"]) != int(b["id"]):
						wrong.append("building %d at zoom %.2f: %s" % [int(b["id"]), float(z), str(p)])
		ok(wrong.is_empty(), "%s: every cell and building is found where it is drawn, at four zooms and three pans (%d checks)%s" % [did, checked, "" if wrong.is_empty() else ": " + ", ".join(wrong.slice(0, 4))])


func test_the_screen_and_the_plane_are_inverse() -> void:
	var c := _built_city()
	var v := _view(c, D1)
	for z in [1.0, 1.6, 2.4]:
		v.zoom = float(z)
		for e in [0.0, 1.4, 2.6]:
			for p in [Vector2(0.5, 0.5), Vector2(4.25, 5.75), Vector2(8.9, 1.1)]:
				var back := v.to_plane(v.to_screen(p, float(e)), float(e))
				near(back.distance_to(p), 0.0, 0.0001, "plane %s at height %.1f, zoom %.1f comes back" % [str(p), float(e), float(z)])


func test_zooming_keeps_the_point_under_the_fingers() -> void:
	var c := _built_city()
	var v := _view(c, D1)
	var focus := v.cell_center("bakers", Vector2i(0, 0))
	var before := v.cell_at(focus)
	v.zoom_at(2.0, focus)
	eq(v.cell_at(focus), before, "the cell under the pinch is still under it after zooming in")
	near(v.cell_center("bakers", Vector2i(0, 0)).distance_to(focus), 0.0, 0.01, "to the pixel")
	v.zoom_at(1.0, focus)
	eq(v.pan, Vector2.ZERO, "zooming all the way out recentres the district")


func test_the_whole_district_fits_at_zoom_one() -> void:
	var c := _built_city()
	for did in [D1, D2]:
		var v := _view(c, did)
		var outside := 0
		for r in c.roofs(did):
			for j in int(r["size"][1]):
				for i in int(r["size"][0]):
					if not v.area.grow(1.0).has_point(v.cell_center(str(r["id"]), Vector2i(i, j))):
						outside += 1
		eq(outside, 0, "%s: every cell is inside the view area at zoom 1" % did)
		ok(v.tile() >= 40.0, "%s: a tile is at least 40 px wide on a 390 px phone (%.0f)" % [did, v.tile()])
