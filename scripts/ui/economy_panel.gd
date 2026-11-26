class_name EconomyPanel
extends RefCounted
## Economy details: what each earner makes a minute (and why one makes
## nothing), what it is holding, the district's total, and the daily gift.


static func build(city: City, did: String, today: int) -> KitModal:
	var m := KitModal.new("Economy", true, 380.0)
	m.name = "EconomyModal"
	var wallet := UI.hbox(8)
	wallet.add_child(Glyph.new("coin", 26.0))
	var w := UI.label("%d coins" % city.coins(), 20, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	w.name = "EconomyCoins"
	wallet.add_child(w)
	m.add(wallet)
	for d in city.district_ids():
		if not city.is_open(d):
			continue
		var head := UI.label("%s: %s a minute" % [str(city.district(d)["name"]), _num(city.district_income(d))], 16, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
		head.name = "EconomyTotal%s" % d.to_pascal_case()
		head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m.add(head)
		m.add(_line("Street market (%s)" % city.roof_name(d, city.commons(d)), "%s/min, holding %d" % [_num(city.market_per_minute()), int(floor(city.market_stored(d)))], true))
		for b in city.buildings_in(d):
			if not City.EARNERS.has(str(b["type"])):
				continue
			var on := city.has_route(b)
			var where := "%s on %s" % [city.type_name(str(b["type"])), city.roof_name(d, str(b["roof"]))]
			var value := "%s/min, holding %d" % [_num(city.income_per_minute(b)), int(floor(float(b["stored"])))] if on else "closed: no route"
			m.add(_line(where, value, on))
	var help := UI.label("Shops and cafes earn from every resident with a route to the Commons, up to what they can hold. Tap them to collect.", 13, Pal.INK_SOFT, false, HORIZONTAL_ALIGNMENT_LEFT)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.add(help)
	if city.can_claim_daily(today):
		m.add_button("Claim today's gift (+%d)" % int(city.tuning()["daily_gift"]), "accent", "claim", Callable(), "star")
	else:
		var later := UI.label("Today's gift is collected. Another tomorrow.", 14, Pal.INK_SOFT, true, HORIZONTAL_ALIGNMENT_LEFT)
		later.name = "GiftLater"
		later.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m.add(later)
	m.add_button("Close", "primary", "close")
	return m


static func _line(what: String, value: String, ok: bool) -> Control:
	var row := UI.hbox(8)
	var l := UI.label(what, 14, Pal.INK, false, HORIZONTAL_ALIGNMENT_LEFT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(l)
	var v := UI.label(value, 14, Pal.TEAL_DEEP if ok else Pal.CORAL, true, HORIZONTAL_ALIGNMENT_RIGHT)
	v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.custom_minimum_size.x = 120
	row.add_child(v)
	return row


static func _num(v: float) -> String:
	return str(snappedf(v, 0.1)).trim_suffix(".0")
