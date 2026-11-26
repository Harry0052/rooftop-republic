extends Bot
## Captures the store-listing screenshots at full device resolution.
##   tools/run_bot.sh bot_store_shots.gd store/screenshots 430x932
## (430x932 has the same aspect ratio as the 1290x2796 output.)
## The city is built by the reference player through the real screen; the
## clock is moved on in small steps so it need not wait for coins.

const SIZE := Vector2i(1290, 2796)
const D1 := "old_quarter"
const D2 := "canal_heights"


func _city() -> City:
	return App.current.get("city")


func _view() -> CityView:
	return App.current.get("view")


func _pass(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		App.clock.travel(minf(45.0, left))
		left -= 45.0
		await wait_frames(2)


func _quiet() -> void:
	for i in 3:
		for b in ["OkButton", "StayButton", "SheetCloseButton"]:
			if find(b) != null:
				await tap_node(b)
				await wait(0.3)
	await wait(3.2)  # banners and pops fade


func run() -> void:
	await wait_state("HOME")
	await wait(1.6)
	await shot_hires("01_home", SIZE)

	step("the first bridge")
	await tap_node("PlayButton")
	await wait_screen("city")
	await wait(0.6)
	var c := _city()
	c.place("house", D1, "commons", Vector2i(0, 0))
	await wait(0.6)
	await drag(_view().roof_center("commons"), _view().roof_center("bakers"), 0.45, 16)
	await wait(0.5)
	await shot_hires("02_first_bridge", SIZE)
	c.place("shop", D1, "commons", Vector2i(1, 0))
	await wait(0.5)

	step("building up the Old Quarter")
	App.current.set("autoplay", true)
	var guard := 0
	while c.count_of("house", D1) < 4 and guard < 200:
		guard += 1
		await _pass(20.0)
		await wait(0.1)
	App.current.set("autoplay", false)
	await _quiet()
	# a card on its way to a roof
	var card := await wait_for("CardGarden")
	var free := c.free_cells(D1, "pigeon") if c.is_reached(D1, "pigeon") else c.free_cells(D1, "commons")
	var rid := "pigeon" if c.is_reached(D1, "pigeon") else "commons"
	if card != null and not free.is_empty():
		var to := _view().cell_center(rid, free[0]) + Vector2(0, 36.0)
		touch_down(card.get_global_rect().get_center(), 0)
		await wait_frames(2)
		for k in 14:
			touch_move(card.get_global_rect().get_center().lerp(to, float(k + 1) / 14.0), 0)
			await wait_frames(1)
		await wait(0.4)
		await shot_hires("03_drag_to_build", SIZE)
		touch_up(to, 0)
		await wait(0.5)
	await _quiet()

	step("a happy house")
	var best := {}
	for b in c.buildings_in(D1):
		if str(b["type"]) == "house" and (best.is_empty() or int(c.happiness(b)["score"]) > int(c.happiness(best)["score"])):
			best = b
	if not best.is_empty():
		await tap(_view().building_rect(best).get_center())
		await wait(0.8)
		await shot_hires("04_happy_house", SIZE)
		await tap_node("SheetCloseButton")
		await wait(0.3)

	step("the Old Quarter complete")
	App.current.set("autoplay", true)
	guard = 0
	while not c.goal_done(D1) and guard < 300:
		guard += 1
		await _pass(20.0)
		await wait(0.1)
	App.current.set("autoplay", false)
	await wait(0.8)
	await shot_hires("05_district_complete", SIZE)
	if find("StayButton") != null:
		await tap_node("StayButton")
	await _quiet()
	await shot_hires("06_old_quarter", SIZE)

	step("zoomed in on the Commons")
	_view().zoom_at(2.0, _view().roof_center("commons"))
	await wait(1.0)
	await shot_hires("07_close_up", SIZE)
	_view().zoom = 1.0
	_view().pan = Vector2.ZERO

	step("Canal Heights with its steel bridges")
	App.current.call("show_district", D2)
	App.current.set("autoplay", true)
	guard = 0
	while not c.complete() and guard < 400:
		guard += 1
		await _pass(20.0)
		await wait(0.1)
		if find("OkButton") != null and guard % 4 == 0:
			await tap_node("OkButton")
	App.current.set("autoplay", false)
	await _quiet()
	await shot_hires("08_canal_heights", SIZE)
