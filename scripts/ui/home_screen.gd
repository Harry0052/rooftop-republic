extends Screen
## Home: the title, one big PLAY / CONTINUE button, how far the city has come,
## and the settings. The player's own city stands behind it - or, before
## there is one, a city the reference player built, to show what is possible.

var _view: CityView
var _city: City


func _enter() -> void:
	App.set_state("HOME")
	Audio.play_music("theme")
	_city = Progress.city(Save.data)
	add_child(SkylineBackdrop.new())
	_view = CityView.new()
	_view.name = "HomeCity"
	_view.decorate = false
	if _city.buildings().size() >= 4:
		_view.city = _city
		_view.did = str(_city.s["district"])
	else:
		_view.city = _demo_city()
		_view.did = "old_quarter"
	add_child(_view)

	var safe := UI.safe_area(20.0, 520.0)
	add_child(safe)
	var col := UI.vbox(8)
	safe.add_child(col)

	var top := UI.hbox(8)
	col.add_child(top)
	var badge := UI.card(0.0, Draw.alpha(Pal.CREAM, 0.94), false)
	badge.name = "CoinBadge"
	var bsb := badge.get_theme_stylebox("panel") as StyleBoxFlat
	bsb.set_corner_radius_all(26)
	bsb.content_margin_left = 12
	bsb.content_margin_right = 16
	bsb.content_margin_top = 8
	bsb.content_margin_bottom = 8
	var brow := UI.hbox(6)
	brow.add_child(Glyph.new("coin", 22.0))
	var count := UI.label("%d coins" % _city.coins(), 16, Pal.INK, true)
	count.name = "CoinCount"
	brow.add_child(count)
	badge.add_child(brow)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(badge)
	top.add_child(UI.spacer(true))
	var settings := UI.icon_button("gear", 52.0, "secondary")
	settings.name = "SettingsButton"
	settings.pressed.connect(func() -> void: Panels.open_settings())
	top.add_child(settings)

	col.add_child(UI.spacer(false, Vector2(0, 4)))
	# the logo keeps its size with "Larger text" (it is big already) and shrinks to fit a narrow screen
	var logo := UI.vbox(0)
	logo.name = "Logo"
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(logo)
	var t1 := UI.fit(UI.title("ROOFTOP", 58.0 / UI.text_scale, Pal.CHARCOAL))
	logo.add_child(UI.snug(t1, 0.8))
	var t2 := UI.fit(UI.title("REPUBLIC", 46.0 / UI.text_scale, Pal.AMBER_DEEP))
	logo.add_child(UI.snug(t2, 0.8))
	var tag := UI.label("Build a city above the streets.", 16, Pal.INK, true)
	tag.name = "Tagline"
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(tag)
	col.add_child(UI.spacer(true))

	var next := UI.card(10.0, Draw.alpha(Pal.CREAM, 0.95), false)
	next.name = "NextCard"
	var nrow := UI.hbox(8)
	nrow.add_child(KitIcon.new("flag", Pal.TEAL_DEEP, 22))
	var goal := UI.label(_progress_line(), 15, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	goal.name = "ProgressLine"
	goal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nrow.add_child(goal)
	next.add_child(nrow)
	col.add_child(next)

	var play := UI.button("CONTINUE" if Progress.has_played(Save.data) else "PLAY", "primary", "play")
	play.name = "PlayButton"
	play.custom_minimum_size.y = 68
	play.pressed.connect(func() -> void: App.go("city", {}))
	col.add_child(play)
	Fx.rise_in(play, 0.05)


## A city the reference player built in a few minutes of play (the backdrop before there is one).
static func _demo_city() -> City:
	var c := City.new(GameData.db(), (Progress.DEFAULTS["city"] as Dictionary).duplicate(true))
	var now := WorldClock.SYNTHETIC_EPOCH
	c.advance(now)
	for i in 180:
		var guard := 0
		while CityPilot.act(c) and guard < 20:
			guard += 1
		now += 2.0
		c.advance(now)
	c.events.clear()
	return c


func _progress_line() -> String:
	if not Progress.has_played(Save.data):
		return "Six empty rooftops are waiting for their first homes."
	if _city.complete():
		return "Every district is complete: the Rooftop Republic stands!"
	var done := (_city.s["goals"] as Array).size()
	var did := str(_city.s["district"])
	return "%d of %d districts complete. Next in %s: %s." % [done, _city.district_ids().size(), str(_city.district(did)["name"]), _city.goal(did).to_lower() if not _city.goal(did).begins_with("Next") else _city.goal(did)]


func _process(_delta: float) -> void:
	# the city stands in the gap between the title and the buttons
	var vp := App.viewport_size()
	var tag := find_child("Tagline", true, false) as Control
	var next := find_child("NextCard", true, false) as Control
	if tag == null or next == null:
		return
	var top := tag.get_global_rect().end.y + 4.0
	var bottom := next.get_global_rect().position.y - 4.0
	_view.area = Rect2(10.0, top, vp.x - 20.0, maxf(100.0, bottom - top))


func on_back() -> bool:
	return false
