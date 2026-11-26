extends TestCase
## Boots the real main scene headless and walks the whole flow:
## BOOT -> HOME -> TUTORIAL (three guided actions) -> PLAYING -> PAUSED ->
## PLAYING -> app closed and reopened -> HOME -> reset. On the way it checks,
## through the real screens and the real save file, that the bridge graph and
## the buildings survive a restart (blueprint T05), that refusals spend
## nothing (T01, T04) and that a pause loses nothing.

var _main: Node


func _wait(cond: Callable, max_frames: int = 1800) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await tree.process_frame
	return bool(cond.call())


func _button(node_name: String) -> BaseButton:
	for n in tree.root.find_children(node_name, "BaseButton", true, false):
		if (n as BaseButton).is_visible_in_tree():
			return n
	return null


func _press(node_name: String) -> bool:
	var b := _button(node_name)
	if b == null or b.disabled:
		return false
	b.pressed.emit()
	await tree.process_frame
	return true


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.path_override, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


func _boot() -> void:
	App.reset_for_tests()
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	add(_main)


func _close_app() -> void:
	Save.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_main.queue_free()
	await tree.process_frame
	await tree.process_frame
	App.reset_for_tests()


func _city() -> City:
	return App.current.get("city")


func _on(screen: String) -> bool:
	return await _wait(func() -> bool: return App.screen_name == screen and not App.transitioning)


func test_full_screen_flow_and_state_machine() -> void:
	Save.path_override = temp_path("flow")
	App.clock.synthetic = true
	App.clock.reset()
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "boots to HOME")
	eq((_button("PlayButton") as Button).text, "PLAY", "a new player is offered PLAY")
	ok(App.state_log.has("BOOT>HOME"), "BOOT>HOME transition recorded")
	Save.set_setting("reduced_motion", true)
	ok(Save.flush(), "settings flushed")
	eq(bool(_disk()["settings"]["reduced_motion"]), true, "a setting survives a reload")
	Save.set_setting("reduced_motion", false)

	ok(await _press("PlayButton"), "PLAY")
	ok(await _on("city"), "the city")
	eq(App.state, "TUTORIAL", "a first visit is guided")
	var c := _city()
	var screen := App.current

	# T01 / T04 through the screen: refusals spend nothing
	var coins := c.coins()
	screen.call("_place", "house", "bakers", Vector2i(0, 0))
	eq(c.count_of("house"), 0, "a house on an unreached roof is refused (T01)")
	screen.call("_drop_bridge", "chimney", Vector2(-1000, -1000))
	eq((c.s["bridges"] as Array).size(), 0, "a bridge dropped on nothing is not built")
	eq(c.coins(), coins, "nothing was spent")

	# the three guided actions
	screen.call("_place", "house", "commons", Vector2i(0, 0))
	ok(c.count_of("house") == 1, "1: a house on the Commons")
	var r := c.build_bridge("old_quarter", "commons", "bakers")
	ok(bool(r["ok"]), "2: a bridge to Bakers Row")
	screen.call("_place", "shop", "commons", Vector2i(1, 0))
	ok(c.count_of("shop") == 1, "3: a shop")
	ok(await _wait(func() -> bool: return App.state == "PLAYING"), "the tutorial is over")
	ok(bool(_disk()["tutorial_complete"]), "and that is saved at once")

	# pause freezes nothing that matters and loses nothing
	App.handle_back()
	eq(App.state, "PAUSED", "with nothing open, the back button pauses")
	ok(tree.paused, "the scene tree is paused")
	ok(await _press("ResumeButton"), "Resume")
	ok(await _wait(func() -> bool: return App.state == "PLAYING"), "playing again")

	# build a little more, then close the app
	c.s["coins"] = 100
	c.build_bridge("old_quarter", "bakers", "chimney")
	c.build_bridge("old_quarter", "commons", "pigeon")
	screen.call("_place", "garden", "chimney", Vector2i(1, 1))
	App.clock.travel(30.0)
	for i in 4:
		await tree.process_frame
	var bridges := JSON.stringify(c.s["bridges"])
	var buildings := c.buildings().size()
	var reached := c.reached("old_quarter").keys()
	await _close_app()

	# ---- T05: reopened
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "reopened to HOME")
	eq((_button("PlayButton") as Button).text, "CONTINUE", "CONTINUE is offered")
	ok(await _press("PlayButton"), "CONTINUE")
	ok(await _on("city"), "the city again")
	eq(App.state, "PLAYING", "the tutorial is not repeated")
	c = _city()
	eq(JSON.stringify(c.s["bridges"]), bridges, "the bridge graph is exactly as it was (T05)")
	eq(c.reached("old_quarter").keys(), reached, "so the same roofs have a route")
	eq(c.buildings().size(), buildings, "and the buildings are all there")
	ok(c.quest_done("first_bridge"), "the quest stays done")

	# leaving through the pause menu saves
	App.handle_back()
	ok(await _press("PauseHomeButton"), "Save & go home")
	ok(await _on("home"), "home")
	no(tree.paused, "leaving un-pauses the scene tree")

	# ---- reset
	Save.reset_progress()
	App.go("city", {})
	ok(await _on("city"), "the city after a reset")
	eq(App.state, "TUTORIAL", "the tutorial is offered again")
	eq(_city().buildings().size() + (_city().s["bridges"] as Array).size(), 0, "an empty city")
	eq(_city().coins(), int(GameData.tuning()["start_coins"]), "with the starting coins")

	App.reset_for_tests()
	App.clock.synthetic = false
	App.clock.reset()
	Save.path_override = ""
