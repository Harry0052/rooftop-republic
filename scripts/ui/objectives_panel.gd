class_name ObjectivesPanel
extends RefCounted
## District objectives: what completes this district (item by item, with the
## happiness that counts) and the three quests with their rewards.


static func build(city: City, did: String) -> KitModal:
	var m := KitModal.new("Objectives", true, 380.0)
	m.name = "ObjectivesModal"
	var d := city.district(did)
	var head := UI.label(str(d.get("name", "")), 18, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	head.name = "ObjectivesDistrict"
	m.add(head)
	if city.goal_done(did):
		var done := UI.label("Complete! Every building has a route and the residents are happy.", 15, Pal.SAGE_DEEP, true, HORIZONTAL_ALIGNMENT_LEFT)
		done.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m.add(done)
	var g := city.goal_progress(did)
	var lines := [
		["houses", "Houses", "%d of %d" % [int(g["houses"][0]), int(g["houses"][1])], int(g["houses"][0]) >= int(g["houses"][1])],
		["roofs", "Roofs with a route", "%d of %d" % [int(g["roofs"][0]), int(g["roofs"][1])], int(g["roofs"][0]) >= int(g["roofs"][1])],
		["connected", "Every building has a route", "yes" if bool(g["connected"]) else "no", bool(g["connected"])],
		["happiness", "Average happiness", "%d (needs %d)" % [int(g["happiness"][0]), int(g["happiness"][1])], int(g["happiness"][0]) >= int(g["happiness"][1])],
	]
	for line in lines:
		m.add(_row("Goal%s" % str(line[0]).to_pascal_case(), str(line[1]), str(line[2]), bool(line[3])))
	var reward: Dictionary = d.get("reward", {})
	var reward_text := "Reward: %d coins" % int(reward.get("coins", 0))
	for u in reward.get("unlocks", []):
		var id := str(u)
		reward_text += ", %s" % (str(city.district(id.substr(9)).get("name", "")) + " opens" if id.begins_with("district:") else city.type_name(id) + " unlocked")
	var rl := UI.label(reward_text + ".", 13, Pal.INK_SOFT, false, HORIZONTAL_ALIGNMENT_LEFT)
	rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.add(rl)
	var why := UI.label("A house is happy with a route to the Commons, a garden, water and somewhere to eat on its roof or one bridge away. Tap a house to see what it has.", 13, Pal.INK_SOFT, false, HORIZONTAL_ALIGNMENT_LEFT)
	why.name = "HappinessHelp"
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.add(why)

	m.add(UI.label("QUESTS", 13, Pal.INK_SOFT, true, HORIZONTAL_ALIGNMENT_LEFT))
	for q in city.quests():
		var qid := str(q["id"])
		var done := city.quest_done(qid)
		var box := UI.card(10.0, Pal.SAGE_PALE if done else Pal.CREAM, false)
		box.name = "Quest%s" % qid.to_pascal_case()
		var col := UI.vbox(4)
		box.add_child(col)
		var top := UI.hbox(6)
		col.add_child(top)
		var t := UI.label(str(q["title"]), 16, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		top.add_child(t)
		if done:
			top.add_child(UI.badge("DONE", Pal.SAGE_DEEP, Pal.CREAM, 12))
		var text := UI.label(str(q["text"]), 13, Pal.INK_SOFT, false, HORIZONTAL_ALIGNMENT_LEFT)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(text)
		if not done:
			var p := city.quest_progress(q)
			var bar := KitBar.new()
			bar.name = "Quest%sBar" % qid.to_pascal_case()
			bar.value = float(p["have"]) / maxf(1.0, float(p["need"]))
			bar.custom_minimum_size = Vector2(0, 10)
			col.add_child(bar)
		var r: Dictionary = q.get("reward", {})
		var rt := "+%d coins" % int(r.get("coins", 0))
		for u in r.get("unlocks", []):
			rt += ", %s" % ("steel cables" if str(u) == "steel" else city.type_name(str(u)).to_lower())
		col.add_child(UI.label(rt, 12, Pal.TEAL_DEEP, true, HORIZONTAL_ALIGNMENT_LEFT))
		m.add(box)
	m.add_button("Close", "primary", "close")
	return m


static func _row(node_name: String, what: String, value: String, ok: bool) -> Control:
	var row := UI.hbox(8)
	row.name = node_name
	var mark := Control.new()
	mark.custom_minimum_size = Vector2(22, 22)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.draw.connect(func() -> void:
		var c := Vector2(11, 11)
		mark.draw_circle(c, 10.0, Pal.SAGE_PALE if ok else Pal.CREAM_DEEP)
		if ok:
			mark.draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1, 4), c + Vector2(5, -4)]), Pal.SAGE_DEEP, 2.5, true)
		else:
			Draw.ring(mark, c, 4.0, Pal.INK_SOFT, 2.0))
	row.add_child(mark)
	var l := UI.label(what, 15, Pal.INK, ok, HORIZONTAL_ALIGNMENT_LEFT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(l)
	var v := UI.label(value, 15, Pal.SAGE_DEEP if ok else Pal.INK_SOFT, true, HORIZONTAL_ALIGNMENT_RIGHT)
	v.name = node_name + "Value"
	row.add_child(v)
	row.add_child(UI.spacer(false, Vector2(10, 0)))  # clear of the scroll bar
	return row
