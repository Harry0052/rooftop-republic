class_name CityHud
extends Control
## The city's fixed controls. Top: the wallet (tap for the economy), the
## daily gift when there is one, pause, and the goal line (tap for the
## district's objectives). Bottom, under the thumbs: the district switcher and
## the build catalog.

signal pause_pressed
signal goal_pressed
signal coins_pressed
signal gift_pressed
signal fit_pressed
signal district_step(dir: int)
signal card_pressed(type: String)

var cards: Dictionary = {}

var _top: Control
var _bottom: Control
var _coins: KitButton
var _coin_label: Label
var _gift: KitButton
var _fit: KitButton
var _goal: KitButton
var _goal_label: Label
var _name: Label
var _dots: Control
var _prev: KitButton
var _next: KitButton
var _float_host: Control
var _shown_coins: int = -1
var _index: int = 0
var _count: int = 1
var _open: Array = []
var _recent: Array[Dictionary] = []
var _clock: float = 0.0
var _banner_at: float = -100.0
var _banner_slot: int = 0
var _city: City


func _init(p_city: City) -> void:
	_city = p_city
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_float_host = Control.new()
	_float_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_float_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_float_host)

	var safe := UI.safe_area(10.0, 560.0)
	add_child(safe)
	var col := UI.vbox(6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(col)

	# ---- top
	_top = UI.vbox(6)
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_top)
	var row := UI.hbox(8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_child(row)
	_coins = UI.button(" ", "secondary")
	_coins.name = "CoinsButton"
	_coins.custom_minimum_size = Vector2(120.0, 52.0)
	_coins.pressed.connect(func() -> void: coins_pressed.emit())
	row.add_child(_coins)
	var coin_icon := Control.new()
	coin_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin_icon.position = Vector2(12, 12)
	coin_icon.size = Vector2(28, 28)
	coin_icon.draw.connect(func() -> void: RoofArt.reason_symbol(coin_icon, Vector2(14, 14), 11.0, "coin", Pal.GOLD))
	_coins.add_child(coin_icon)
	_coin_label = UI.label("0", 20, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	_coin_label.name = "CoinCount"
	_coin_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_coin_label.offset_left = 46
	_coin_label.offset_right = -8
	_coin_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_coins.add_child(_coin_label)
	_gift = UI.button("Gift", "accent", "star")
	_gift.name = "GiftButton"
	_gift.custom_minimum_size = Vector2(0, 52.0)
	_gift.pressed.connect(func() -> void: gift_pressed.emit())
	row.add_child(_gift)
	row.add_child(UI.spacer(true))
	_fit = UI.icon_button("grid", 52.0, "secondary")
	_fit.name = "FitButton"
	_fit.pressed.connect(func() -> void: fit_pressed.emit())
	row.add_child(_fit)
	var pause := UI.icon_button("pause", 52.0, "secondary")
	pause.name = "PauseButton"
	pause.pressed.connect(func() -> void: pause_pressed.emit())
	row.add_child(pause)

	_goal = UI.button(" ", "secondary", "flag")
	_goal.name = "GoalButton"
	_goal.custom_minimum_size.y = 52.0 + 8.0 * (UI.text_scale - 1.0) / 0.15
	_goal.pressed.connect(func() -> void: goal_pressed.emit())
	_top.add_child(_goal)
	_goal_label = UI.label("", 15, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	_goal_label.name = "GoalLabel"
	_goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal_label.max_lines_visible = 2
	_goal_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_goal_label.offset_left = 50
	_goal_label.offset_right = -12
	_goal_label.offset_top = 2
	_goal_label.offset_bottom = -6
	_goal_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_goal.add_child(_goal_label)

	col.add_child(UI.spacer(true))

	# ---- bottom
	_bottom = UI.vbox(6)
	_bottom.name = "BottomBar"
	_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_bottom)
	var districts := UI.hbox(8)
	districts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom.add_child(districts)
	_prev = UI.icon_button("back", 44.0, "secondary")
	_prev.name = "PrevDistrictButton"
	_prev.pressed.connect(func() -> void: district_step.emit(-1))
	districts.add_child(_prev)
	var mid := UI.vbox(0)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	districts.add_child(mid)
	_name = UI.fit(UI.label("", 18, Pal.INK, true))
	_name.name = "DistrictName"
	mid.add_child(_name)
	_dots = Control.new()
	_dots.name = "DistrictDots"
	_dots.custom_minimum_size = Vector2(60, 10)
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.draw.connect(_draw_dots)
	mid.add_child(_dots)
	_next = UI.icon_button("forward", 44.0, "secondary")
	_next.name = "NextDistrictButton"
	_next.pressed.connect(func() -> void: district_step.emit(1))
	districts.add_child(_next)

	var catalog := UI.hbox(6)
	catalog.name = "Catalog"
	catalog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom.add_child(catalog)
	for type in _city.type_ids():
		var card := BuildCard.new(type, _city)
		card.name = "Card%s" % type.to_pascal_case()
		var t := type
		card.pressed.connect(func() -> void: card_pressed.emit(t))
		catalog.add_child(card)
		cards[type] = card


func _process(delta: float) -> void:
	_clock += delta


# ---- what the screen needs to know ----------------------------------------------------
## The y under which the city may be drawn.
func top_reserved() -> float:
	return _top.get_global_rect().end.y + 4.0 if _top != null else 130.0


## The y above which the city may be drawn.
func bottom_reserved() -> float:
	if _bottom != null and _bottom.visible:
		return _bottom.get_global_rect().position.y - 4.0
	var m := App.safe_margins()
	return App.viewport_size().y - float(m["bottom"]) - 10.0


func goal_text() -> String:
	return _goal_label.text if _goal_label != null else ""


func set_bottom_visible(on: bool) -> void:
	if _bottom != null and _bottom.visible != on:
		_bottom.visible = on


func coins_pos() -> Vector2:
	return _coins.get_global_rect().get_center() if _coins != null else Vector2.ZERO


## The catalog card under a screen point ("" if none).
func card_at(screen: Vector2) -> String:
	if _bottom == null or not _bottom.visible:
		return ""
	for type in cards:
		var c: BuildCard = cards[type]
		if c.is_visible_in_tree() and c.get_global_rect().has_point(screen):
			return str(type)
	return ""


func select_card(type: String) -> void:
	for t in cards:
		var c: BuildCard = cards[t]
		c.selected = str(t) == type


# ---- refresh --------------------------------------------------------------------------------
func refresh(city: City, did: String, zoomed: bool, day: int) -> void:
	if city.coins() != _shown_coins:
		var first := _shown_coins < 0
		_shown_coins = city.coins()
		_coin_label.text = str(_shown_coins)
		if not first:
			Fx.punch(_coins, 0.1, 0.2)
	var goal := city.goal(did)
	if _goal_label.text != goal:
		_goal_label.text = goal
	var gift := city.can_claim_daily(day) and App.state != "TUTORIAL"
	if _gift.visible != gift:
		_gift.visible = gift
	if _fit.visible != zoomed:
		_fit.visible = zoomed
	var ids := city.district_ids()
	_count = ids.size()
	_index = maxi(0, ids.find(did))
	_open.clear()
	for d in ids:
		_open.append(city.is_open(d))
	var title := str(city.district(did).get("name", ""))
	if not city.is_open(did):
		title += " (locked)"
	if _name.text != title:
		_name.text = title
		UI.refit(_name)
	_dots.queue_redraw()
	_prev.disabled = _index <= 0
	_next.disabled = _index >= _count - 1


# ---- feedback --------------------------------------------------------------------------------
## A small text that rises and fades ("+12"); several at once stack instead of overlapping.
func pop(screen_pos: Vector2, text: String, color: Color, size_px: float = 20.0) -> void:
	var sz := App.viewport_size()
	var p := Vector2(clampf(screen_pos.x, 60.0, sz.x - 60.0), clampf(screen_pos.y, top_reserved() + 20.0, sz.y - 120.0))
	_recent = _recent.filter(func(r: Dictionary) -> bool: return _clock - float(r["at"]) < 0.7)
	var moved := true
	while moved:
		moved = false
		for r in _recent:
			var other: Vector2 = r["pos"]
			if absf(other.x - p.x) < 120.0 and absf(other.y - p.y) < 26.0:
				p.y = other.y - 26.0
				moved = true
	p.y = maxf(p.y, top_reserved() + 20.0)
	_recent.append({"pos": p, "at": _clock})
	Fx.float_text(_float_host, p, text, color, size_px, 46.0, Pal.CREAM)


func banner(text: String, color: Color, size_px: float = 24.0) -> void:
	var sz := App.viewport_size()
	_banner_slot = (_banner_slot + 1) % 3 if _clock - _banner_at < 1.3 else 0
	_banner_at = _clock
	Fx.float_text(_float_host, Vector2(sz.x * 0.5, top_reserved() + 36.0 + 36.0 * float(_banner_slot)), text, color, size_px, 24.0, Pal.CREAM)


## One dot per district: filled for the one on screen, a ring for open ones, a small lock for locked ones.
func _draw_dots() -> void:
	var c := _dots
	var gap := 16.0
	var x0 := c.size.x * 0.5 - gap * float(_count - 1) * 0.5
	for i in _count:
		var at := Vector2(x0 + gap * float(i), c.size.y * 0.5)
		var open := i < _open.size() and bool(_open[i])
		if i == _index:
			c.draw_circle(at, 4.5, Pal.TEAL_DEEP)
		elif open:
			Draw.ring(c, at, 4.0, Pal.TEAL_DEEP, 2.0)
		else:
			c.draw_rect(Rect2(at.x - 3.5, at.y - 2.0, 7.0, 6.0), Pal.INK_SOFT)
			Draw.arc(c, at + Vector2(0, -2.0), 2.6, PI, TAU, Pal.INK_SOFT, 1.6)
