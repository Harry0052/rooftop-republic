extends Screen
## The city: Rooftop Republic's game screen. It tells the rules what time it
## is, turns touches into actions, shows what happened, and keeps the save
## current. All the rules live in City.
##
## Touches: drag a catalog card onto a roof cell (or tap a card, then a cell);
## drag from one rooftop to the one beside it to build a bridge; tap a shop,
## cafe or the street market to collect; tap anything to inspect it; pinch to
## zoom and drag the sky to look around.

const DRAG_START := 14.0
const TAP_SLOP := 22.0

## The rules (also reachable as `sim`, which the shared soak bot looks for).
var city: City
var sim: City
var view: CityView
var hud: CityHud
var sheet: RoofSheet
## The reference player builds (play-test bot, store screenshots).
var autoplay: bool = false
var district_id: String = "old_quarter"
## The building type picked by tapping its card ("" = none): the next tapped cell gets it.
var armed: String = ""

var _coach: Coach
var _burst: Burst
var _note: PanelContainer
var _note_label: Label
var _note_left: float = 0.0
var _sheet_kind: String = ""
var _sheet_id: Variant = null
var _live: Array[Callable] = []
var _status: Label
var _status_left: float = 0.0
var _touches: Dictionary = {}       # index -> position, for pinching
var _press: Dictionary = {}         # the one-finger gesture on the city
var _card_press: Dictionary = {}    # a finger on a catalog card
var _pinch: Dictionary = {}
var _pilot_wait: float = 0.0
var _save_wait: float = 0.0
var _pending_away: Dictionary = {}
var _leaving: bool = false


func _enter() -> void:
	city = Progress.city(Save.data)
	sim = city
	district_id = str(screen_args.get("district", city.s["district"]))
	if not city.is_open(district_id):
		district_id = city.district_ids()[0]

	add_child(SkylineBackdrop.new())
	view = CityView.new()
	view.name = "CityView"
	view.city = city
	view.did = district_id
	add_child(view)
	_burst = Burst.new()
	add_child(_burst)
	hud = CityHud.new(city)
	hud.name = "Hud"
	add_child(hud)
	hud.pause_pressed.connect(func() -> void: App.pause())
	hud.goal_pressed.connect(_open_objectives)
	hud.coins_pressed.connect(_open_economy)
	hud.gift_pressed.connect(_claim_gift)
	hud.fit_pressed.connect(func() -> void:
		view.zoom = 1.0
		view.pan = Vector2.ZERO)
	hud.district_step.connect(_step_district)
	hud.card_pressed.connect(_on_card)
	sheet = RoofSheet.new()
	sheet.name = "SheetLayer"
	add_child(sheet)
	sheet.closed.connect(_on_sheet_closed)
	_build_note()
	_coach = Coach.new()
	_coach.max_width = 260.0
	_coach.font_size = 16.0
	add_child(_coach)

	var in_tutorial := not bool(Save.data["tutorial_complete"])
	App.set_state("TUTORIAL" if in_tutorial else "PLAYING")
	Audio.play_music("theme")
	var away := city.advance(App.clock.now())
	city.events.clear()
	_layout()
	hud.refresh.call_deferred(city, district_id, false, _today())
	if float(away["counted"]) >= float(city.tuning()["away_notice"]) and not in_tutorial:
		_pending_away = away
	Save.commit()


func _today() -> int:
	return Progress.day_of(App.clock.now())


# ---- every frame --------------------------------------------------------------------------
func _process(delta: float) -> void:
	if _leaving:
		return
	var passed := city.advance(App.clock.now())
	if float(passed["counted"]) >= float(city.tuning()["away_notice"]) and App.state == "PLAYING":
		_pending_away = passed
	if not _pending_away.is_empty() and App.state == "PLAYING" and App.modal_count() == 0:
		var away := _pending_away
		_pending_away = {}
		_welcome_back(away)
	if autoplay and App.state == "PLAYING":
		_pilot_wait -= delta
		if _pilot_wait <= 0.0:
			_pilot_wait = 0.3
			_autoplay_step()
	for e in city.events:
		_on_event(e)
	city.events.clear()
	_layout()
	hud.refresh(city, district_id, view.zoom > CityView.MIN_ZOOM + 0.01, _today())
	for fn in _live:
		fn.call()
	if _status_left > 0.0:
		_status_left -= delta
	_update_note(delta)
	_update_tutorial()
	_save_wait -= delta
	if _save_wait <= 0.0:
		_save_wait = 15.0
		Save.commit()


func _layout() -> void:
	var vp := App.viewport_size()
	var in_tutorial := App.state == "TUTORIAL" or (App.state == "PAUSED" and not bool(Save.data["tutorial_complete"]))
	hud.set_bottom_visible(not sheet.showing or in_tutorial)
	if in_tutorial and sheet.showing:
		sheet.close_sheet()
	var top := hud.top_reserved()
	var bottom := minf(hud.bottom_reserved(), sheet.top_y() - 6.0)
	view.area = Rect2(8.0, top, vp.x - 16.0, maxf(120.0, bottom - top))
	view.clamp_pan()
	view.selected_id = int(_sheet_id) if _sheet_kind == "building" else 0
	view.selected_bridge = _sheet_id if _sheet_kind == "bridge" else []
	hud.select_card(armed)


## The reference player's next move, done through the same actions a player's touches make.
func _autoplay_step() -> void:
	for i in 4:
		var a := CityPilot.next_action(city)
		if str(a["do"]) == "wait":
			return
		var where := str(a.get("district", district_id))
		if where != district_id and city.is_open(where):
			show_district(where)
		CityPilot.perform(city, a)
		_after_action()


# ---- touches ------------------------------------------------------------------------------
func _input(event: InputEvent) -> void:
	if _leaving or App.state == "PAUSED" or App.modal_count() > 0:
		return
	# a finger on a catalog card: a tap is the card's own button press; a drag carries the building out
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _card_press.is_empty() and _press.is_empty():
			var type := hud.card_at(touch.position)
			if not type.is_empty():
				_card_press = {"index": touch.index, "type": type, "from": touch.position, "dragging": false}
		elif not touch.pressed and not _card_press.is_empty() and touch.index == int(_card_press["index"]):
			var press := _card_press
			_card_press = {}
			if bool(press["dragging"]):
				view.ghost_type = ""
				_drop_card(str(press["type"]), touch.position)
				# the release still goes on to the card's button, so it lets go of the finger
				# (marking it handled would leave the button holding every later drag)
	elif event is InputEventScreenDrag and not _card_press.is_empty():
		var drag := event as InputEventScreenDrag
		if drag.index != int(_card_press["index"]):
			return
		if not bool(_card_press["dragging"]) and drag.position.distance_to(_card_press["from"]) > DRAG_START:
			_card_press["dragging"] = true
			var type := str(_card_press["type"])
			if not city.is_unlocked(type):
				_card_press = {}
				_refuse("%s is not unlocked yet. %s" % [city.type_name(type), city.unlock_hint(type)])
				return
			armed = ""
			view.ghost_type = type
			Audio.play("pop")
			App.haptic(8)
			if sheet.showing:
				sheet.close_sheet()
		if bool(_card_press["dragging"]):
			view.ghost_pos = drag.position + Vector2(0, -36.0)   # held a little above the finger, so it can be seen
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _leaving or App.state == "PAUSED" or not _card_press.is_empty():
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_touches[touch.index] = touch.position
			if _touches.size() == 2:
				_start_pinch()
			elif _touches.size() == 1:
				var hit := view.pick(touch.position)
				_press = {"index": touch.index, "from": touch.position, "at": touch.position, "hit": hit, "mode": "", "pan0": view.pan}
		else:
			_touches.erase(touch.index)
			if not _pinch.is_empty():
				if _touches.size() < 2:
					_pinch = {}
					_press = {}
				return
			if _press.is_empty() or touch.index != int(_press["index"]):
				return
			var press := _press
			_press = {}
			match str(press["mode"]):
				"bridge":
					var from := view.bridge_from
					view.bridge_from = ""
					_drop_bridge(from, touch.position)
				"pan":
					pass
				_:
					if touch.position.distance_to(press["from"]) <= TAP_SLOP:
						_tap(press["hit"])
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_touches[drag.index] = drag.position
		if not _pinch.is_empty():
			_update_pinch()
			return
		if _press.is_empty() or drag.index != int(_press["index"]):
			return
		_press["at"] = drag.position
		if str(_press["mode"]).is_empty() and drag.position.distance_to(_press["from"]) > DRAG_START:
			var hit: Dictionary = _press["hit"]
			var rid := str(hit.get("roof", ""))
			if not rid.is_empty() and str(hit["kind"]) != "bridge":
				_press["mode"] = "bridge"
				view.bridge_from = rid
				Audio.play("pop")
				App.haptic(8)
				if sheet.showing:
					sheet.close_sheet()
			else:
				_press["mode"] = "pan"
		match str(_press["mode"]):
			"bridge":
				view.bridge_pos = drag.position
			"pan":
				view.pan = (_press["pan0"] as Vector2) + drag.position - (_press["from"] as Vector2)
				view.clamp_pan()


func _start_pinch() -> void:
	var pts: Array = _touches.values()
	_press = {}
	view.bridge_from = ""
	_pinch = {"d0": maxf(1.0, (pts[0] as Vector2).distance_to(pts[1])), "z0": view.zoom, "mid0": ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5, "pan0": view.pan}


func _update_pinch() -> void:
	var pts: Array = _touches.values()
	if pts.size() < 2:
		return
	var d := (pts[0] as Vector2).distance_to(pts[1])
	var mid := ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5
	view.pan = _pinch["pan0"]
	view.zoom = float(_pinch["z0"])
	view.zoom_at(float(_pinch["z0"]) * d / float(_pinch["d0"]), _pinch["mid0"])
	view.pan += mid - (_pinch["mid0"] as Vector2)
	view.clamp_pan()


## A finger left the screen in a way the game never saw (pause, a dialog): forget it.
func _cancel_touch() -> void:
	_press = {}
	_card_press = {}
	_pinch = {}
	_touches.clear()
	if view != null:
		view.bridge_from = ""
		view.ghost_type = ""


func _tap(hit: Dictionary) -> void:
	var kind := str(hit["kind"])
	if not armed.is_empty() and kind == "cell":
		_place(armed, str(hit["roof"]), hit["cell"])
		return
	if App.state == "TUTORIAL" and kind in ["cell", "roof", "bridge", "building"]:
		return  # the three guided touches first; inspecting comes after
	match kind:
		"building":
			var b := city.building(int(hit["id"]))
			if City.EARNERS.has(str(b["type"])) and float(b["stored"]) >= 1.0:
				_collect(int(hit["id"]))
			else:
				_open_building(int(hit["id"]))
		"market":
			if city.market_stored(district_id) >= 1.0:
				var r := city.collect_market(district_id)
				if bool(r["ok"]):
					_after_action()
			else:
				_open_market()
		"bridge":
			_open_bridge(str(hit["a"]), str(hit["b"]))
		"cell", "roof":
			_open_roof(str(hit["roof"]))
		_:
			if not armed.is_empty():
				armed = ""
			elif sheet.showing:
				Audio.play("back")
				sheet.close_sheet()


func _on_card(type: String) -> void:
	if not city.is_unlocked(type):
		_refuse("%s is not unlocked yet. %s" % [city.type_name(type), city.unlock_hint(type)])
		return
	if armed == type:
		armed = ""
		Audio.play("back")
		return
	armed = type
	Audio.play("tap")
	if sheet.showing:
		sheet.close_sheet()
	say("Tap a free cell on a roof with a route to place the %s. Tap the card again to cancel." % city.type_name(type).to_lower(), false)


func _drop_card(type: String, at: Vector2) -> void:
	var hit := view.cell_at(at + Vector2(0, -36.0))
	if hit.is_empty():
		Audio.play("back")
		return
	_place(type, str(hit["roof"]), hit["cell"])


func _drop_bridge(from: String, at: Vector2) -> void:
	var to := view.roof_at(at)
	if to.is_empty() or to == from:
		Audio.play("back")
		return
	var r := city.build_bridge(district_id, from, to)
	if not bool(r["ok"]):
		_refuse(str(r["text"]))
		view.flash[to] = 0.8
		return
	_after_action()


func _place(type: String, rid: String, cell: Vector2i) -> void:
	var r := city.place(type, district_id, rid, cell)
	if not bool(r["ok"]):
		_refuse(str(r["text"]))
		if str(r["why"]) == "unconnected":
			view.flash[rid] = 1.0
		return
	if not armed.is_empty() and city.coins() < city.cost_of(armed):
		armed = ""
	_after_action()


func _collect(id: int) -> void:
	var r := city.collect(id)
	if not bool(r["ok"]):
		_refuse(str(r["text"]))
		return
	_after_action()


func _claim_gift() -> void:
	var r := city.claim_daily(_today())
	if not bool(r["ok"]):
		_refuse(str(r["text"]))
		return
	_after_action()


func _after_action() -> void:
	_save_wait = minf(_save_wait, 0.4)


## A refusal: said in the open sheet if there is one, else in a note above the catalog.
func _refuse(text: String) -> void:
	Audio.play("nope")
	App.haptic(20)
	if sheet.showing and _status != null and is_instance_valid(_status):
		_status_left = 3.0
		_status.text = text
		_status.add_theme_color_override("font_color", Pal.CORAL)
		Fx.punch(_status, 0.06, 0.2)
	else:
		say(text, false)


func say(text: String, with_sound: bool = true) -> void:
	if with_sound:
		Audio.play("nope")
	_note_label.text = text
	_note_left = 3.4
	_note.visible = true
	_note.modulate.a = 1.0


# ---- what the rules report ---------------------------------------------------------------------
func _on_event(e: Dictionary) -> void:
	var here := str(e.get("district", district_id)) == district_id
	match str(e["type"]):
		"built":
			Audio.play("build")
			App.haptic(12)
			if here:
				var at := view.cell_center(str(e["roof"]), Vector2i(int(e["cell"][0]), int(e["cell"][1])))
				_burst.dust(at, Pal.CREAM_DEEP, 10)
				hud.pop(at + Vector2(0, -view.tile() * 0.8), "-%d" % int(e["cost"]), Pal.INK_SOFT, 18.0)
		"bridge":
			Audio.play("bridge")
			App.haptic(20)
			if here:
				view.celebrate_bridge(str(e["a"]), str(e["b"]), str(e["from"]))
				for rid in e["opened"]:
					view.flash[str(rid)] = 1.2
				var ends := view.bridge_ends(str(e["a"]), str(e["b"]))
				if not ends.is_empty():
					var mid := ((ends[0] as Vector2) + (ends[1] as Vector2)) * 0.5
					_burst.sparkle(mid, Pal.TEAL, 12)
					if not (e["opened"] as Array).is_empty():
						hud.pop(mid + Vector2(0, -40.0), "%s has a route!" % city.roof_name(district_id, str(e["opened"][0])), Pal.TEAL_DEEP, 18.0)
		"unbridge":
			Audio.play("unbridge")
			App.haptic(15)
			if here:
				for rid in e["cut"]:
					view.flash[str(rid)] = 1.5
				if not (e["cut"] as Array).is_empty():
					var names: PackedStringArray = []
					for rid in e["cut"]:
						names.append(city.roof_name(district_id, str(rid)))
					say("%s lost %s route to the Commons." % [" and ".join(names), "its" if names.size() == 1 else "their"], false)
		"demolished":
			Audio.play("demolish")
			App.haptic(15)
			if here:
				var at := view.cell_center(str(e["roof"]), Vector2i(int(e["cell"][0]), int(e["cell"][1])))
				_burst.dust(at, Pal.SLATE, 12)
				if int(e["coins"]) > 0:
					hud.pop(at + Vector2(0, -view.tile() * 0.6), "+%d" % int(e["coins"]), Pal.AMBER_DEEP, 18.0)
		"collect":
			Audio.play("coin")
			App.haptic(10)
			if here:
				var at: Vector2
				if bool(e.get("market", false)):
					at = view.market_rect().get_center()
				else:
					at = view.cell_center(str(e["roof"]), Vector2i(int(e["cell"][0]), int(e["cell"][1])))
				_burst.sparkle(at + Vector2(0, -view.tile() * 0.5), Pal.GOLD, 8)
				hud.pop(at + Vector2(0, -view.tile() * 0.9), "+%d" % int(e["coins"]), Pal.AMBER_DEEP, 20.0)
		"daily":
			Audio.play("gift")
			hud.banner("Daily gift: +%d coins" % int(e["coins"]), Pal.AMBER_DEEP)
		"quest":
			Audio.play("quest")
			App.haptic(25)
			var extra := _unlock_words(e["unlocked"])
			hud.banner("Quest done: %s" % str(e["title"]), Pal.TEAL_DEEP)
			if not extra.is_empty() or int(e["coins"]) > 0:
				hud.banner("+%d coins%s" % [int(e["coins"]), (". " + extra) if not extra.is_empty() else ""], Pal.AMBER_DEEP, 18.0)
		"district":
			_district_done(e)


func _unlock_words(list: Array) -> String:
	var words: PackedStringArray = []
	for u in list:
		var id := str(u)
		if id == "steel":
			words.append("Steel cables unlocked")
		elif id.begins_with("district:"):
			words.append("%s is open" % str(city.district(id.substr(9)).get("name", "")))
		else:
			words.append("%s unlocked" % city.type_name(id))
	return ", ".join(words)


## The nonblocking success panel: the district is complete.
func _district_done(e: Dictionary) -> void:
	Audio.play("district")
	App.haptic(40)
	_burst.confetti(Vector2(App.viewport_size().x * 0.5, App.viewport_size().y * 0.35), [Pal.TEAL, Pal.AMBER, Pal.SAGE, Pal.CORAL], 60)
	_cancel_touch()
	var m := KitModal.new("%s is complete!" % str(e["name"]), true, 340.0)
	m.name = "DistrictModal"
	var text := "Every building has a route and the residents are happy. +%d coins." % int(e["coins"])
	var extra := _unlock_words(e["unlocked"])
	if not extra.is_empty():
		text += " " + extra + "."
	m.add_text(text)
	var next := ""
	for u in e["unlocked"]:
		if str(u).begins_with("district:"):
			next = str(u).substr(9)
	if not next.is_empty():
		var go := next
		m.add_button("Go to %s" % str(city.district(next)["name"]), "primary", "go", func() -> void: show_district(go))
		m.add_button("Stay here", "secondary", "stay")
	else:
		m.add_button("Wonderful", "primary", "ok")
	App.push_modal(m)


# ---- the tutorial: three touches --------------------------------------------------------------
func _update_tutorial() -> void:
	if App.state != "TUTORIAL":
		_coach.hide_hint()
		return
	var houses := city.count_of("house")
	var bridges := (city.s["bridges"] as Array).size()
	var shops := city.count_of("shop") + city.count_of("cafe")
	if houses > 0 and bridges > 0 and shops > 0:
		_finish_tutorial()
		return
	if not _card_press.is_empty() or not _press.is_empty() or not _pinch.is_empty():
		_coach.hide_hint()
		return
	var commons := city.commons(district_id)
	if houses == 0 or (shops == 0 and bridges > 0):
		var type := "house" if houses == 0 else "shop"
		var free := city.free_cells(district_id, commons)
		var card: BuildCard = hud.cards[type]
		if free.is_empty() or card == null:
			_coach.hide_hint()
			return
		var target := view.cell_center(commons, free[0])
		_coach.path_to = target
		_coach.gap = 70.0
		_coach.show_hint("Drag the %s onto the Commons" % city.type_name(type), card.get_global_rect().get_center(), "path", "above")
		return
	# a bridge from the Commons to the roof beside it
	var to := "bakers" if not city.roof(district_id, "bakers").is_empty() else str(city.links(district_id)[0]["b"])
	_coach.path_to = view.roof_center(to)
	_coach.gap = 90.0
	_coach.show_hint("Now drag from the Commons to %s to build a bridge" % city.roof_name(district_id, to), view.roof_center(commons), "path", "above")


func _finish_tutorial() -> void:
	_coach.hide_hint()
	Save.data["tutorial_complete"] = true
	App.set_state("PLAYING")
	Save.flush()
	hud.banner("Your city has begun!", Pal.TEAL_DEEP, 26.0)
	Audio.play("quest")


# ---- sheets -----------------------------------------------------------------------------------
func _start_sheet(kind: String, id: Variant, title: String, subtitle: String, icon: Control) -> VBoxContainer:
	_sheet_kind = kind
	_sheet_id = id
	_live.clear()
	_status = null
	_status_left = 0.0
	armed = ""
	return sheet.begin(title, subtitle, icon)


func _on_sheet_closed() -> void:
	_sheet_kind = ""
	_sheet_id = null
	_live.clear()
	_status = null


func _add_status(body: VBoxContainer, text: String) -> Label:
	_status = UI.label(text, 14, Pal.INK_SOFT, false, HORIZONTAL_ALIGNMENT_LEFT)
	_status.name = "SheetStatus"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = UI.fs(14) * 2.4
	body.add_child(_status)
	return _status


func _set_status(text: String) -> void:
	if _status == null or not is_instance_valid(_status) or _status_left > 0.0:
		return
	if _status.text != text:
		_status.text = text
		_status.add_theme_color_override("font_color", Pal.INK_SOFT)


func _icon(type: String) -> Control:
	return Glyph.new("building", 56.0, {"type": type})


func _open_building(id: int) -> void:
	var b := city.building(id)
	if b.is_empty():
		return
	var type := str(b["type"])
	var def := city.type_def(type)
	var body := _start_sheet("building", id, str(def["name"]), "On %s" % city.roof_name(district_id, str(b["roof"])), _icon(type))
	if type == "house":
		var h := city.happiness(b)
		var mood := UI.hbox(8)
		mood.name = "HappinessRow"
		var face := Glyph.new("mood", 34.0, {"score": int(h["score"])})
		mood.add_child(face)
		var score := UI.label("Happiness %d of 100" % int(h["score"]), 17, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
		score.name = "HappinessLabel"
		score.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mood.add_child(score)
		body.add_child(mood)
		# the four reasons, each with its own symbol and a tick or a cross
		var grid := GridContainer.new()
		grid.name = "Reasons"
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 4)
		body.add_child(grid)
		for reason in City.REASONS:
			var got := bool(h["reasons"][reason])
			var row := UI.hbox(5)
			row.name = "Reason%s" % reason.to_pascal_case()
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(Glyph.new("reason", 24.0, {"reason": reason, "got": got}))
			var l := UI.label(str(City.REASON_TEXT[reason]), 13, Pal.INK if got else Pal.INK_SOFT, got, HORIZONTAL_ALIGNMENT_LEFT)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(l)
			grid.add_child(row)
		_add_status(body, _house_hint(h))
	elif City.EARNERS.has(type):
		_add_status(body, "")
		_live.append(func() -> void:
			var bb := city.building(id)
			if bb.is_empty():
				return
			if not city.has_route(bb):
				_set_status("Closed: no route to the Commons. Rebuild a bridge to open it again.")
			else:
				_set_status("Earns %s a minute from %d residents with a route. Holding %d of %d." % [_per_min(city.income_per_minute(bb)), int(city.stats(district_id)["connected_residents"]), int(floor(float(bb["stored"]))), city.income_cap(bb)]))
	else:
		_add_status(body, "%s Houses on this roof and on roofs one bridge away count it." % str(def["blurb"]))
	var demolish := UI.button("Demolish (+%d coins)" % city.refund_of(b), "ghost", "trash")
	demolish.name = "DemolishButton"
	demolish.pressed.connect(func() -> void: _demolish(id))
	body.add_child(demolish)


func _house_hint(h: Dictionary) -> String:
	var r: Dictionary = h["reasons"]
	if not bool(r["connected"]):
		return "No route to the Commons: these residents are stranded. Rebuild a bridge."
	if not bool(r["green"]):
		return "A garden on this roof or one bridge away would help."
	if not bool(r["food"]):
		return "A shop or cafe on this roof or one bridge away would help."
	if not bool(r["water"]):
		return "A water tower nearby would help." if city.is_unlocked("water") else "Water towers open with the quest 'Happy homes'."
	return "Perfectly happy."


func _per_min(v: float) -> String:
	return "%s coin%s" % [str(snappedf(v, 0.1)).trim_suffix(".0"), "" if is_equal_approx(v, 1.0) else "s"]


func _demolish(id: int) -> void:
	var b := city.building(id)
	if b.is_empty():
		return
	var sure: bool = await App.confirm("Demolish the %s?" % city.type_name(str(b["type"])).to_lower(), "You get %d coins back." % (city.refund_of(b) + int(floor(float(b["stored"])))), "Demolish", "Keep it", true)
	if not sure:
		return
	var r := city.demolish(id)
	if bool(r["ok"]):
		sheet.close_sheet()
		_after_action()


func _open_market() -> void:
	var body := _start_sheet("market", district_id, "Street market", "On %s, where the stairs come up" % city.roof_name(district_id, city.commons(district_id)), _icon("stairs"))
	_add_status(body, "")
	_live.append(func() -> void:
		_set_status("The market makes %s a minute however the city is built. Holding %d of %d: tap it to collect." % [_per_min(city.market_per_minute()), int(floor(city.market_stored(district_id))), city.market_cap()]))


func _open_bridge(a: String, b: String) -> void:
	var br := city.bridge(district_id, a, b)
	if br.is_empty():
		return
	var kind := str(br["kind"])
	var body := _start_sheet("bridge", [a, b], str(city.tuning()["bridges"][kind]["name"]), "%s to %s" % [city.roof_name(district_id, a), city.roof_name(district_id, b)], null)
	var cut := city.would_cut(district_id, a, b)
	var names: PackedStringArray = []
	for rid in cut:
		names.append(city.roof_name(district_id, str(rid)))
	_add_status(body, "Taking it down would cut off %s." % " and ".join(names) if not names.is_empty() else "There is another way round: taking it down cuts nothing off.")
	var back := int(floor(float(city.tuning()["bridges"][kind]["cost"]) * float(city.tuning()["refund"])))
	var remove := UI.button("Take it down (+%d coins)" % back, "ghost", "trash")
	remove.name = "RemoveBridgeButton"
	remove.pressed.connect(func() -> void: _remove_bridge(a, b))
	body.add_child(remove)


func _remove_bridge(a: String, b: String) -> void:
	var cut := city.would_cut(district_id, a, b)
	if not cut.is_empty():
		var sure: bool = await App.confirm("Take the bridge down?", "Buildings on the roofs it cuts off lose their route: shops stop earning and houses get less happy.", "Take it down", "Keep it", true)
		if not sure:
			return
	var r := city.remove_bridge(district_id, a, b)
	if bool(r["ok"]):
		sheet.close_sheet()
		_after_action()


func _open_roof(rid: String) -> void:
	var reached := city.is_reached(district_id, rid)
	var free := city.free_cells(district_id, rid).size()
	var body := _start_sheet("roof", rid, city.roof_name(district_id, rid), ("Has a route to the Commons" if reached else "No route yet"), null)
	var text := ""
	if reached:
		text = "%d free cell%s. Drag a building from the catalog onto one, or drag from this roof to the roof beside it to build a bridge." % [free, "" if free == 1 else "s"]
	else:
		text = "Build a bridge to it: drag from a roof that has a route to this one."
	_add_status(body, text)


# ---- panels ------------------------------------------------------------------------------------
func _open_objectives() -> void:
	_cancel_touch()
	App.push_modal(ObjectivesPanel.build(city, district_id))


func _open_economy() -> void:
	_cancel_touch()
	var m := EconomyPanel.build(city, district_id, _today())
	m.closed.connect(func(result: String) -> void:
		if result == "claim":
			_claim_gift())
	App.push_modal(m)


func _welcome_back(away: Dictionary) -> void:
	if App.state != "PLAYING" or App.modal_count() > 0 or int(away["earned"]) <= 0:
		return
	_cancel_touch()
	var m := KitModal.new("Welcome back", true, 340.0)
	m.name = "AwayModal"
	m.add_text("You were away for %s. The city earned %d coins, waiting in its shops and markets." % [_time_text(float(away["raw"])), int(away["earned"])])
	if bool(away["capped"]):
		var note := UI.label("Time away counts for up to %d hours." % int(int(city.tuning()["income_minutes_cap"]) / 60), 14, Pal.INK_SOFT)
		note.name = "AwayCapNote"
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m.add(note)
	m.add_button("Lovely", "primary", "ok")
	App.push_modal(m)


static func _time_text(seconds: float) -> String:
	var minutes := int(seconds / 60.0)
	if minutes < 60:
		return "%d minute%s" % [minutes, "" if minutes == 1 else "s"]
	var hours := minutes / 60
	return "%d hour%s %d min" % [hours, "" if hours == 1 else "s", minutes % 60]


# ---- districts -----------------------------------------------------------------------------------
func _step_district(dir: int) -> void:
	var ids := city.district_ids()
	var i := clampi(ids.find(district_id) + dir, 0, ids.size() - 1)
	var next := str(ids[i])
	if not city.is_open(next):
		_refuse("%s is not open yet. %s" % [str(city.district(next)["name"]), city.district_hint(next)])
		return
	show_district(next)


func show_district(did: String) -> void:
	if not city.is_open(did) or did == district_id:
		return
	if sheet.showing:
		sheet.close_sheet()
	_cancel_touch()
	district_id = did
	city.s["district"] = did
	view.did = did
	view.zoom = 1.0
	view.pan = Vector2.ZERO
	view.flash.clear()
	Audio.play("swoosh")
	_after_action()


# ---- the note above the catalog -------------------------------------------------------------------
func _build_note() -> void:
	_note = UI.card(12.0, Pal.CREAM)
	_note.name = "Note"
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.visible = false
	_note_label = UI.label("", 15, Pal.INK, true)
	_note_label.name = "NoteLabel"
	_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.add_child(_note_label)
	add_child(_note)


func _update_note(delta: float) -> void:
	if not _note.visible:
		return
	_note_left -= delta
	if _note_left <= 0.0:
		_note.visible = false
		return
	_note.modulate.a = clampf(_note_left / 0.4, 0.0, 1.0)
	var vp := App.viewport_size()
	var w := minf(vp.x - 40.0, 340.0)
	_note.custom_minimum_size.x = w
	_note.size = Vector2(w, 0.0)
	_note.reset_size()
	var floor_y := minf(hud.bottom_reserved(), sheet.top_y() - 6.0)
	if _coach.is_showing():
		floor_y -= 64.0  # above the guide's bubble, not on it
	_note.position = Vector2((vp.x - _note.size.x) * 0.5, floor_y - _note.size.y - 6.0)


# ---- leaving ---------------------------------------------------------------------------------------
func leave_to(screen: String) -> void:
	if _leaving:
		return
	_leaving = true
	_cancel_touch()
	Save.flush()
	App.go(screen, {})


func leave_to_home() -> void:
	leave_to("home")


func on_back() -> bool:
	if not armed.is_empty():
		armed = ""
		return true
	if sheet.showing:
		Audio.play("back")
		sheet.close_sheet()
		return true
	return false


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if view != null:
			_cancel_touch()
