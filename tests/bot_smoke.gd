extends Bot
## Play-test bot: starts the real game and plays it with real touch events -
## the three guided actions, refusals that spend nothing, collecting, a bridge
## taken down and the route rebuilt another way, pinch zoom, the panels, the
## daily gift, both districts finished, the app sent to the background and
## time away - checking the rules against what is on screen and in the save
## file, and auditing the layout of every still screen.
##   tools/run_bot.sh bot_smoke.gd <shots dir> 390x844

const D1 := "old_quarter"
const D2 := "canal_heights"


func _game() -> Control:
	return App.current


func _city() -> City:
	return _game().get("city")


func _view() -> CityView:
	return _game().get("view")


func _text(node_name: String) -> String:
	var n := find(node_name)
	if n is Label:
		return (n as Label).text
	if n is Button:
		return (n as Button).text
	return ""


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.store.path, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


## Drags a catalog card onto a roof cell with a real finger (the building is held just above the finger).
func _drag_card(type: String, rid: String, cell: Vector2i) -> void:
	var c := await wait_for("Card%s" % type.to_pascal_case())
	if c == null:
		return
	var to := _view().cell_center(rid, cell) + Vector2(0, 36.0)
	await drag(c.get_global_rect().get_center(), to, 0.45, 16)
	await wait(0.3)


## Drags from one rooftop to another.
func _drag_bridge(a: String, b: String) -> void:
	await drag(_view().roof_center(a), _view().roof_center(b), 0.45, 16)
	await wait(0.4)


func _building_on(rid: String, cell: Vector2i) -> Dictionary:
	return _city().building_at(str(_game().get("district_id")), rid, cell)


func _tap_building(b: Dictionary) -> void:
	await tap(_view().building_rect(b).get_center())
	await wait(0.4)


## Two fingers moving apart (or together) about a point.
func _pinch(center: Vector2, from_gap: float, to_gap: float) -> void:
	touch_down(center + Vector2(-from_gap * 0.5, 0), 0)
	touch_down(center + Vector2(from_gap * 0.5, 0), 1)
	await wait_frames(2)
	for k in 12:
		var g := lerpf(from_gap, to_gap, float(k + 1) / 12.0)
		touch_move(center + Vector2(-g * 0.5, 0), 0)
		touch_move(center + Vector2(g * 0.5, 0), 1)
		await wait_frames(1)
	touch_up(center + Vector2(-to_gap * 0.5, 0), 0)
	touch_up(center + Vector2(to_gap * 0.5, 0), 1)
	await wait_frames(3)


## Lets game time pass while the game is open (in steps under the welcome-back threshold,
## so it counts as play, not as time away).
func _pass(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		App.clock.travel(minf(45.0, left))
		left -= 45.0
		await wait_frames(2)


func _close_sheet() -> void:
	if find("SheetCloseButton") != null:
		await tap_node("SheetCloseButton")
		await wait(0.3)


func run() -> void:
	# ---- cold start --------------------------------------------------------------------
	step("cold start: home screen")
	await wait_state("HOME")
	await wait(0.8)
	audit_layout()
	await shot("home")
	expect(_text("PlayButton") == "PLAY", "a new player is offered PLAY")

	step("settings from home")
	await tap_node("SettingsButton")
	await wait_for("SettingsModal")
	await wait(0.4)
	audit_layout()
	await shot("settings")
	await tap_node("ReducedMotionToggle")
	expect(bool(Save.setting("reduced_motion")), "reduce-motion toggle switches on")
	await tap_node("ReducedMotionToggle")
	expect(not bool(Save.setting("reduced_motion")), "and off again")
	var slider := await wait_for("SfxSlider")
	if slider != null:
		var r := slider.get_global_rect()
		await drag(Vector2(r.position.x + r.size.x * 0.9, r.get_center().y), Vector2(r.position.x + r.size.x * 0.3, r.get_center().y), 0.2)
		expect(float(Save.setting("sfx")) < 0.6, "dragging the SFX slider lowers the volume (now %.2f)" % float(Save.setting("sfx")))
	await tap_node("DoneButton")
	await wait(0.3)

	# ---- the tutorial ----------------------------------------------------------------------
	step("the first visit is guided")
	await tap_node("PlayButton")
	await wait_screen("city")
	await wait(0.9)
	audit_layout()
	await shot("tutorial_start")
	var city := _city()
	expect(App.state == "TUTORIAL", "a first visit starts in TUTORIAL state")
	expect(_text("GoalLabel") == "Drag a House onto the Commons", "the goal line says what to do: %s" % _text("GoalLabel"))
	var start := city.coins()

	step("a house on a roof with no route is refused and costs nothing (T01)")
	await _drag_card("house", "bakers", Vector2i(0, 0))
	expect(city.count_of("house") == 0, "the house is not built on Bakers Row")
	expect(_text("NoteLabel").contains("no route") and _text("NoteLabel").contains("bridge"), "the note says why: %s" % _text("NoteLabel"))
	expect(city.coins() == start, "no coins were spent")
	await shot("refused_unconnected")

	step("touch 1: a house dragged onto the Commons")
	await _drag_card("house", "commons", Vector2i(0, 0))
	expect(city.count_of("house") == 1 and not _building_on("commons", Vector2i(0, 0)).is_empty(), "the house stands on the cell it was dropped on")
	expect(city.coins() == start - city.cost_of("house"), "and cost its price")

	step("a bridge between two roofs with no route is refused (T01)")
	await _drag_bridge("chimney", "bakers")
	expect((city.s["bridges"] as Array).is_empty(), "no bridge from Chimney Top to Bakers Row")
	expect(_text("NoteLabel").contains("Neither roof"), "the note says why: %s" % _text("NoteLabel"))

	step("touch 2: a bridge from the Commons to Bakers Row, and the first commuters")
	await _drag_bridge("commons", "bakers")
	expect(city.has_bridge(D1, "commons", "bakers"), "the bridge is built")
	expect(city.is_reached(D1, "bakers"), "Bakers Row has a route")
	var walkers: Array = _view().get("_commuters")
	expect(walkers.size() > 0, "commuters take their first walk over it (%d)" % walkers.size())
	await shot("first_bridge")
	expect(city.quest_done("first_bridge"), "the first quest is done")

	step("touch 3: a shop next to the house - the tutorial is over")
	await _drag_card("shop", "commons", Vector2i(1, 0))
	expect(city.count_of("shop") == 1, "the shop is built")
	await wait(0.4)
	expect(App.state == "PLAYING", "the tutorial is over after three actions")
	expect(bool(_disk()["tutorial_complete"]), "tutorial completion is saved")
	audit_layout()
	await shot("tutorial_done")

	# ---- looking and collecting ------------------------------------------------------------------
	step("tap a house: what makes it happy")
	await _tap_building(_building_on("commons", Vector2i(0, 0)))
	expect(await wait_for("HappinessLabel") != null, "the house's sheet opens")
	var h := city.happiness(_building_on("commons", Vector2i(0, 0)))
	expect(_text("HappinessLabel") == "Happiness %d of 100" % int(h["score"]), "it shows the same happiness the rules give: %s" % _text("HappinessLabel"))
	expect(find("ReasonConnected") != null and find("ReasonWater") != null, "with all four reasons")
	audit_layout()
	await shot("house_sheet")
	await _close_sheet()

	step("money comes in: tap the shop and the street market to collect")
	await _pass(90.0)
	await wait(0.4)
	var shop := _building_on("commons", Vector2i(1, 0))
	var held := int(floor(float(shop["stored"])))
	expect(held >= 1, "the shop has coins to collect (%d)" % held)
	var before := city.coins()
	await _tap_building(shop)
	var got := city.coins() - before
	expect(got >= held and got <= held + 1 and float(shop["stored"]) < 1.0, "tapping it collects what it held (%d, then %d)" % [held, got])
	before = city.coins()
	var market := int(floor(city.market_stored(D1)))
	await tap(_view().market_rect().get_center())
	await wait(0.3)
	got = city.coins() - before
	expect(market >= 1 and got >= market and got <= market + 1, "the street market pays what it held (%d, then %d)" % [market, got])
	await shot("collected")

	step("too few coins: refused, never negative (T04)")
	city.s["coins"] = 3
	await _drag_card("garden", "bakers", Vector2i(0, 0))
	expect(city.count_of("garden") == 0 and city.coins() == 3, "a garden with 3 coins is refused and the coins stay at 3")
	expect(_text("NoteLabel").contains("You have 3"), "the note says the price and what you have: %s" % _text("NoteLabel"))
	await _drag_bridge("commons", "clock")
	expect(not city.has_bridge(D1, "commons", "clock") and city.coins() == 3, "so is a bridge")
	# the bot is given coins from here on so it need not wait for them
	city.s["coins"] = 400

	step("tap a card, then a cell: the other way to build")
	await tap_node("CardGarden")
	await wait(0.2)
	await tap(_view().cell_center("bakers", Vector2i(0, 0)))
	await wait(0.3)
	expect(not _building_on("bakers", Vector2i(0, 0)).is_empty() and str(_building_on("bakers", Vector2i(0, 0))["type"]) == "garden", "the garden stands on the tapped cell")
	expect(int(city.happiness(_building_on("commons", Vector2i(0, 0)))["score"]) == 80, "the house is happier: route, food and a garden one bridge away (80)")

	# ---- T02 and T03 ------------------------------------------------------------------------------
	step("a shop and a house beyond Bakers Row")
	await _drag_bridge("bakers", "chimney")
	await _drag_card("shop", "chimney", Vector2i(0, 0))
	await _drag_card("house", "chimney", Vector2i(1, 0))
	var far_shop := _building_on("chimney", Vector2i(0, 0))
	var far_house := _building_on("chimney", Vector2i(1, 0))
	expect(not far_shop.is_empty() and not far_house.is_empty(), "both built on Chimney Top")
	expect(city.income_per_minute(far_shop) > 0.0, "the shop earns")

	step("taking the bridge down cuts the route at once (T02)")
	var ends := _view().bridge_ends("commons", "bakers")
	await tap(((ends[0] as Vector2) + (ends[1] as Vector2)) * 0.5)
	await wait(0.4)
	expect(_text("SheetStatus").contains("cut off Bakers Row and Chimney Top"), "the bridge's sheet warns what it would cut off: %s" % _text("SheetStatus"))
	await shot("bridge_sheet")
	await tap_node("RemoveBridgeButton")
	await wait_for("ConfirmModal")
	await wait(0.3)
	await tap_node("YesButton")
	await wait(0.4)
	expect(not city.has_bridge(D1, "commons", "bakers"), "the bridge is gone")
	expect(not city.is_reached(D1, "chimney") and not city.has_route(far_house), "Chimney Top lost its route")
	expect(not bool(city.happiness(far_house)["reasons"]["connected"]), "and the house there no longer has one")
	expect(_text("NoteLabel").contains("lost"), "the note says so: %s" % _text("NoteLabel"))
	await shot("route_cut")

	step("a shop with no route earns nothing (T03)")
	var stored := float(far_shop["stored"])
	await _pass(600.0)
	await wait(0.3)
	expect(App.modal_count() == 0 and float(far_shop["stored"]) == stored, "ten minutes later it has earned nothing (%.1f)" % float(far_shop["stored"]))
	await _tap_building(far_shop)
	expect(find("SheetStatus") != null and _text("SheetStatus").contains("Closed"), "its sheet says it is closed: %s" % _text("SheetStatus"))
	await _close_sheet()

	step("another way round brings the route back (T02)")
	await _drag_bridge("commons", "clock")
	await _drag_bridge("clock", "chimney")
	expect(city.is_reached(D1, "chimney") and city.has_route(far_house), "Chimney Top has a route again, through Clock Lane")
	expect(city.income_per_minute(far_shop) > 0.0, "and the shop earns again")
	expect(city.is_reached(D1, "bakers"), "Bakers Row too, over the bridge from Chimney Top that was never taken down")

	# ---- T06 ------------------------------------------------------------------------------------
	step("pinch to zoom; touches still land where things are drawn (T06)")
	var house := _building_on("commons", Vector2i(0, 0))
	var focus := _view().building_rect(house).get_center()
	await _pinch(focus, 80.0, 190.0)
	expect(_view().zoom > 1.6, "two fingers apart zoom in (zoom %.2f)" % _view().zoom)
	audit_layout()
	await shot("zoomed")
	await _tap_building(house)
	expect(find("HappinessLabel") != null and int(_view().selected_id) == int(house["id"]), "tapping the house where it is now drawn opens that house")
	await _close_sheet()
	await _drag_card("garden", "commons", Vector2i(0, 1))
	var g := _building_on("commons", Vector2i(0, 1))
	expect(not g.is_empty() and str(g["type"]) == "garden", "a card dropped at this zoom lands on the cell under it")
	await tap_node("FitButton")
	await wait(0.3)
	expect(is_equal_approx(_view().zoom, 1.0), "the fit button shows the whole district again")

	# ---- panels ------------------------------------------------------------------------------------
	step("the objectives and the economy")
	await tap_node("GoalButton")
	await wait_for("ObjectivesModal")
	await wait(0.4)
	audit_layout()
	await shot("objectives")
	expect(_text("GoalHousesValue") == "%d of %d" % [city.count_of("house", D1), int(city.district(D1)["goal"]["houses"])], "the objectives count the houses: %s" % _text("GoalHousesValue"))
	await tap_node("CloseButton")
	await wait(0.3)
	await tap_node("CoinsButton")
	await wait_for("EconomyModal")
	await wait(0.4)
	audit_layout()
	await shot("economy")
	var wallet := city.coins()
	await tap_node("ClaimButton")
	await wait(0.4)
	expect(city.coins() == wallet + int(city.tuning()["daily_gift"]), "the daily gift pays once")
	expect(find("GiftButton") == null, "and its button is gone for today")

	# ---- the rest of the game ---------------------------------------------------------------------
	step("the reference player finishes the Old Quarter")
	_game().set("autoplay", true)
	var guard := 0
	while not city.goal_done(D1) and guard < 300:
		guard += 1
		await _pass(20.0)
		await wait(0.1)
	expect(city.goal_done(D1), "the Old Quarter is complete")
	expect(await wait_for("DistrictModal", 3.0) != null, "a success panel says so")
	_game().set("autoplay", false)
	await wait(0.6)
	audit_layout()
	await shot("district_done")
	expect(city.is_open(D2), "Canal Heights is open")
	await tap_node("GoButton")
	await wait(0.6)
	expect(str(_game().get("district_id")) == D2, "'Go to Canal Heights' shows it")
	audit_layout()
	await shot("canal_heights")

	step("a wide gap needs steel cables")
	if not city.is_unlocked("steel"):
		await _drag_bridge("landing", "bell")
		expect(not city.has_bridge(D2, "landing", "bell") and _text("NoteLabel").contains("steel"), "without the upgrade the wide gap is refused: %s" % _text("NoteLabel"))
	_game().set("autoplay", true)
	guard = 0
	while not city.complete() and guard < 400:
		guard += 1
		await _pass(20.0)
		await wait(0.1)
		if find("DistrictModal") != null and guard % 5 == 0:
			await tap_node("OkButton")
	_game().set("autoplay", false)
	expect(city.complete(), "both districts are complete")
	var steel := 0
	for br in city.bridges_in(D2):
		if str(br["kind"]) == "steel":
			steel += 1
	expect(steel >= 2, "Canal Heights has steel bridges (%d)" % steel)
	await wait(0.6)
	if find("OkButton") != null:
		await tap_node("OkButton")
		await wait(0.4)
	audit_layout()
	await shot("canal_complete")

	# ---- interruptions ------------------------------------------------------------------------------
	step("app sent to the background: paused and saved")
	App.notification(NOTIFICATION_APPLICATION_PAUSED)
	Save.notification(NOTIFICATION_APPLICATION_PAUSED)
	await wait_frames(4)
	expect(App.state == "PAUSED", "backgrounding the app pauses the city")
	var saved := _disk()
	expect(JSON.stringify(saved["city"]["bridges"]) == JSON.stringify(city.s["bridges"]), "save is flushed on background, bridges and all (T05)")

	step("back after five hours: time away counts for two")
	App.clock.travel(5.0 * 3600.0)
	await tap_node("ResumeButton")
	await wait(0.6)
	expect(await wait_for("AwayModal") != null, "a welcome-back note says what the city earned")
	expect(find("AwayCapNote") != null, "and that time away counts for up to two hours")
	audit_layout()
	await shot("welcome_back")
	await tap_node("OkButton")
	await wait(0.3)

	step("the back button: pause, then home")
	App.handle_back()
	await wait_state("PAUSED")
	audit_layout()
	await shot("paused")
	await tap_node("PauseHomeButton")
	await wait_screen("home")
	await wait(0.6)
	audit_layout()
	await shot("home_end")
	expect(_text("PlayButton") == "CONTINUE", "home offers CONTINUE")
	expect(_text("ProgressLine").contains("Republic stands"), "and says the city is complete: %s" % _text("ProgressLine"))
	saved = _disk()
	expect((saved["city"]["goals"] as Array).size() == 2, "both districts are complete in the save file")
	audit_touch_targets()
