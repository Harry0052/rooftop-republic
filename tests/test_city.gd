extends TestCase
## The city rules: the blueprint tests (T01-T05; T06 is in test_view) and the
## everyday rules around them - placing, bridges, happiness, income, quests,
## district goals, the daily gift and save repair.

const T0 := CityFixtures.T0
const D1 := "old_quarter"
const D2 := "canal_heights"


func test_the_content_matches_the_blueprint() -> void:
	var db := GameData.db()
	eq((db["districts"] as Array).size(), 2, "two districts")
	eq((db["buildings"] as Array).size(), 5, "five building types")
	eq((db["quests"] as Array).size(), 3, "three quests")
	eq(GameData.db()["districts"][0]["roofs"].size(), 6, "the first district has six rooftops")
	var c := CityFixtures.fresh()
	var steel_links := 0
	for did in c.district_ids():
		ok(not c.commons(did).is_empty(), "%s has a Commons" % did)
		for l in c.links(did):
			# a link joins two roofs that really face each other across its gap
			var ra := c.roof(did, str(l["a"]))
			var rb := c.roof(did, str(l["b"]))
			var span := (l["to"] as Vector2) - (l["from"] as Vector2)
			near(span.length(), float(l["gap"]), 0.001, "%s: the bridge %s-%s spans its gap" % [did, str(l["a"]), str(l["b"])])
			ok(not ra.is_empty() and not rb.is_empty(), "both ends of %s-%s are roofs" % [str(l["a"]), str(l["b"])])
			if c.bridge_kind(int(l["gap"])) == "steel":
				steel_links += 1
	ok(steel_links >= 2, "some gaps need the steel upgrade (%d)" % steel_links)


func test_a_new_city() -> void:
	var c := CityFixtures.fresh()
	eq(c.coins(), int(GameData.tuning()["start_coins"]), "starting coins from the tuning file")
	eq(c.s["open"], [D1], "only the Old Quarter is open")
	eq(c.s["unlocked"], ["house", "garden", "shop"], "house, garden and shop to start")
	eq(c.reached(D1).keys(), ["commons"], "only the Commons is reached")
	eq(c.buildings().size(), 0, "no buildings")
	eq(CityFixtures.broken(c), "", "a new city is sound")
	eq(c.goal(D1), "Drag a House onto the Commons", "the first goal")


# ---- T01 -------------------------------------------------------------------------------
func test_t01_cannot_build_across_unconnected_nodes() -> void:
	var c := CityFixtures.rich()
	var coins := c.coins()
	# a building on a roof with no route
	var r := c.place("house", D1, "bakers", Vector2i(0, 0))
	no(bool(r["ok"]), "a house on an unreached roof is refused")
	eq(str(r["why"]), "unconnected", "because it has no route")
	ok(str(r["text"]).contains("Bakers Row") and str(r["text"]).contains("bridge"), "and the text says what to do: %s" % str(r["text"]))
	# a bridge between two roofs that are both unreached
	r = c.build_bridge(D1, "chimney", "bakers")
	no(bool(r["ok"]), "a bridge between two unreached roofs is refused")
	eq(str(r["why"]), "unconnected", "because neither end has a route")
	# a bridge between roofs that do not face each other
	r = c.build_bridge(D1, "commons", "chimney")
	eq(str(r["why"]), "not_facing", "roofs that do not face each other cannot be bridged")
	eq(c.coins(), coins, "nothing was spent on refusals")
	eq(c.buildings().size() + (c.s["bridges"] as Array).size(), 0, "and nothing was built")
	# from the Commons outward it works, one step at a time
	ok(bool(c.build_bridge(D1, "commons", "bakers")["ok"]), "Commons to Bakers Row")
	ok(bool(c.build_bridge(D1, "bakers", "chimney")["ok"]), "then Bakers Row to Chimney Top")
	ok(bool(c.place("house", D1, "chimney", Vector2i(0, 0))["ok"]), "now a house on Chimney Top is fine")


# ---- T02 ----------------------------------------------------------------------------------
func test_t02_removing_a_bridge_recalculates_the_route() -> void:
	var c := CityFixtures.rich()
	c.build_bridge(D1, "commons", "bakers")
	c.build_bridge(D1, "bakers", "chimney")
	c.build_bridge(D1, "commons", "clock")
	c.place("house", D1, "chimney", Vector2i(0, 0))
	c.place("shop", D1, "chimney", Vector2i(1, 0))
	var house: Dictionary = c.buildings_in(D1)[0]
	var shop: Dictionary = c.buildings_in(D1)[1]
	ok(c.has_route(house), "the house has a route")
	eq(c.would_cut(D1, "commons", "bakers"), ["bakers", "chimney"], "taking down Commons-Bakers would cut Bakers Row and Chimney Top")
	eq(c.reached(D1).size(), 4, "the warning changed nothing")
	var coins := c.coins()
	var r := c.remove_bridge(D1, "commons", "bakers")
	ok(bool(r["ok"]), "the bridge comes down")
	eq(c.coins(), coins + int(c.bridge_cost(D1, "commons", "bakers") / 2), "half the rope bridge's price back")
	no(c.has_route(house), "the house lost its route at once")
	no(c.is_reached(D1, "chimney"), "Chimney Top is unreached")
	no(bool(c.happiness(house)["reasons"]["connected"]), "and the house no longer counts it")
	eq(c.income_per_minute(shop), 0.0, "the shop stops earning")
	# another way round restores the route
	ok(bool(c.build_bridge(D1, "clock", "chimney")["ok"]), "a bridge from Clock Lane to Chimney Top")
	ok(c.has_route(house), "the house has a route again, the long way")
	ok(c.income_per_minute(shop) > 0.0, "and the shop earns again")
	eq(str(c.remove_bridge(D1, "commons", "bakers")["why"]), "none", "a bridge that is not there cannot be taken down")


# ---- T03 -----------------------------------------------------------------------------------
func test_t03_a_disconnected_shop_earns_nothing() -> void:
	var c := CityFixtures.rich()
	c.advance(T0)
	c.build_bridge(D1, "commons", "laundry")
	c.place("house", D1, "commons", Vector2i(0, 0))
	c.place("house", D1, "commons", Vector2i(1, 0))
	c.place("shop", D1, "laundry", Vector2i(0, 0))
	var shop: Dictionary = c.buildings_in(D1)[2]
	var per := float(c.type_def("shop")["income_per_resident"])
	eq(c.income_per_minute(shop), per * 6.0, "a connected shop earns for each of six residents")
	c.advance(T0 + 60.0)
	near(float(shop["stored"]), per * 6.0, 0.001, "a minute's earnings")
	c.collect(int(shop["id"]))
	c.remove_bridge(D1, "commons", "laundry")
	c.advance(T0 + 3600.0)
	eq(float(shop["stored"]), 0.0, "an hour without a route earns nothing")
	var r := c.collect(int(shop["id"]))
	eq(str(r["why"]), "closed", "and tapping it says it is closed")
	# houses with no route are not customers either
	c.build_bridge(D1, "commons", "laundry")
	c.remove_bridge(D1, "commons", "laundry")
	c.build_bridge(D1, "commons", "laundry")
	c.build_bridge(D1, "commons", "bakers")
	c.place("house", D1, "bakers", Vector2i(0, 0))
	c.remove_bridge(D1, "commons", "bakers")
	eq(int(c.stats(D1)["connected_residents"]), 6, "only the six connected residents count")
	eq(c.income_per_minute(shop), per * 6.0, "the cut-off house adds nothing")
	# the street market on the Commons always works
	c.advance(T0 + 3700.0)
	ok(c.market_stored(D1) > 0.0, "the street market earns")


# ---- T04 -------------------------------------------------------------------------------------
func test_t04_coins_never_go_negative() -> void:
	var c := CityFixtures.fresh()
	var house := c.cost_of("house")
	c.s["coins"] = house - 1
	var r := c.place("house", D1, "commons", Vector2i(0, 0))
	no(bool(r["ok"]), "a house with one coin too few is refused")
	eq(str(r["why"]), "coins", "for lack of coins")
	ok(str(r["text"]).contains(str(house)) and str(r["text"]).contains(str(house - 1)), "the text says the price and what you have: %s" % str(r["text"]))
	eq(c.coins(), house - 1, "nothing was spent")
	var rope := c.bridge_cost(D1, "commons", "bakers")
	c.s["coins"] = rope - 1
	eq(str(c.build_bridge(D1, "commons", "bakers")["why"]), "coins", "a bridge with one coin too few is refused")
	eq(c.coins(), rope - 1, "nothing was spent")
	c.s["coins"] = house
	ok(bool(c.place("house", D1, "commons", Vector2i(0, 0))["ok"]), "exactly enough is enough")
	eq(c.coins(), 0, "down to zero, not below")
	ok(bool(c.claim_daily(1)["ok"]), "today's gift can be claimed")
	var gift := int(GameData.tuning()["daily_gift"])
	eq(c.coins(), gift, "and pays the gift")
	eq(str(c.claim_daily(1)["why"]), "claimed", "but only once a day")
	eq(c.coins(), gift, "the second try pays nothing")
	ok(bool(c.claim_daily(2)["ok"]), "the next day it can be claimed again")
	c.s["coins"] = 0
	# a save that says otherwise is repaired
	c.s["coins"] = -40
	c.repair()
	eq(c.coins(), 0, "negative coins in a save become zero")


func test_random_play_never_breaks_the_city() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var c := CityFixtures.fresh()
	var now := T0
	c.advance(now)
	for i in 6000:
		now += rng.randf_range(0.0, 30.0)
		c.advance(now)
		var did := str(c.district_ids()[rng.randi_range(0, 1)])
		var roofs := c.roofs(did)
		var r: Dictionary = roofs[rng.randi_range(0, roofs.size() - 1)]
		var cell := Vector2i(rng.randi_range(-1, 2), rng.randi_range(-1, 3))
		match rng.randi_range(0, 7):
			0, 1:
				c.place(str(c.type_ids()[rng.randi_range(0, 4)]), did, str(r["id"]), cell)
			2, 3:
				var links := c.links(did)
				var l: Dictionary = links[rng.randi_range(0, links.size() - 1)]
				c.build_bridge(did, str(l["a"]), str(l["b"]))
			4:
				var links := c.links(did)
				var l: Dictionary = links[rng.randi_range(0, links.size() - 1)]
				c.remove_bridge(did, str(l["a"]), str(l["b"]))
			5:
				if not c.buildings().is_empty() and rng.randf() < 0.3:
					c.demolish(int(c.buildings()[rng.randi_range(0, c.buildings().size() - 1)]["id"]))
			6:
				for b in c.buildings():
					c.collect(int(b["id"]))
				c.collect_market(did)
			7:
				c.claim_daily(Progress.day_of(now))
		var wrong := CityFixtures.broken(c)
		if not wrong.is_empty():
			fail("after step %d: %s" % [i, wrong])
			return
	ok(true, "6000 random actions, never broken")
	ok(c.coins() >= 0, "coins never negative")
	# and the game can still be finished from wherever random play left it
	var left := CityFixtures.play_through(c, now, 4.0 * 3600.0)
	ok(left >= 0.0, "the reference player finishes from there (%.0f s)" % left)


# ---- T05 is in test_flow (real save file) and here (the dictionary round trip) ---------------
func test_t05_save_and_reload_keep_the_bridge_graph() -> void:
	var c := CityFixtures.rich()
	c.build_bridge(D1, "commons", "bakers")
	c.build_bridge(D1, "bakers", "chimney")
	c.build_bridge(D1, "commons", "pigeon")
	c.place("house", D1, "chimney", Vector2i(1, 1))
	var text := JSON.stringify(c.s)
	var back: Variant = JSON.parse_string(text)
	var again := City.new(GameData.db(), back)
	eq((again.s["bridges"] as Array).size(), 3, "three bridges after a reload")
	eq(again.reached(D1).keys(), c.reached(D1).keys(), "the same roofs are reached")
	ok(again.has_bridge(D1, "chimney", "bakers"), "a bridge is found from either end")
	ok(again.has_route(again.buildings()[0]), "the house still has its route")
	eq(JSON.stringify(again.s), text, "a reloaded city is byte for byte the city that was saved")


# ---- placing ----------------------------------------------------------------------------------
func test_placing_follows_the_grid() -> void:
	var c := CityFixtures.rich()
	eq(str(c.place("house", D1, "commons", Vector2i(1, 1))["why"]), "stairs", "not on the stairway")
	eq(str(c.place("house", D1, "commons", Vector2i(2, 0))["why"]), "off_roof", "not off the edge of the roof")
	eq(str(c.place("water", D1, "commons", Vector2i(0, 0))["why"]), "locked", "not a locked type")
	ok(str(c.place("water", D1, "commons", Vector2i(0, 0))["text"]).contains("Happy homes"), "and it says which quest opens it")
	ok(bool(c.place("garden", D1, "commons", Vector2i(0, 0))["ok"]), "a garden on a free cell")
	eq(str(c.place("house", D1, "commons", Vector2i(0, 0))["why"]), "taken", "not on a taken cell")
	eq(c.free_cells(D1, "commons").size(), 2, "two free cells left on the Commons")
	var coins := c.coins()
	var id := int(c.buildings()[0]["id"])
	var half := int(c.cost_of("garden") / 2)
	eq(int(c.demolish(id)["coins"]), half, "demolishing a garden gives half its price back")
	eq(c.coins(), coins + half, "into the wallet")
	eq(str(c.demolish(id)["why"]), "gone", "and only once")


# ---- happiness -----------------------------------------------------------------------------------
func test_happiness_has_four_reasons() -> void:
	var c := CityFixtures.rich()
	c.place("house", D1, "commons", Vector2i(0, 0))
	var house: Dictionary = c.buildings()[0]
	eq(int(c.happiness(house)["score"]), 40, "a house with only a route: 20 + 20")
	c.build_bridge(D1, "commons", "bakers")
	c.place("garden", D1, "bakers", Vector2i(0, 0))
	eq(int(c.happiness(house)["score"]), 60, "a garden one bridge away counts")
	c.build_bridge(D1, "commons", "clock")
	c.build_bridge(D1, "clock", "chimney")
	c.place("shop", D1, "chimney", Vector2i(0, 0))
	eq(int(c.happiness(house)["score"]), 60, "a shop two bridges away does not")
	c.place("shop", D1, "commons", Vector2i(1, 0))
	eq(int(c.happiness(house)["score"]), 80, "one on the same roof does")
	c.s["unlocked"].append("water")
	c.place("water", D1, "clock", Vector2i(0, 0))
	eq(int(c.happiness(house)["score"]), 100, "water one bridge away: 100")
	eq(c.happiness(house)["reasons"], {"connected": true, "green": true, "water": true, "food": true}, "all four reasons")


# ---- quests and goals ---------------------------------------------------------------------------
func test_quests_pay_once_and_unlock_what_they_say() -> void:
	var c := CityFixtures.rich(200)
	var rope := c.bridge_cost(D1, "commons", "bakers")
	c.build_bridge(D1, "commons", "bakers")
	ok(c.quest_done("first_bridge"), "the first bridge completes 'First commute'")
	eq(c.coins(), 200 - rope + 15, "and pays 15")
	c.remove_bridge(D1, "commons", "bakers")
	c.build_bridge(D1, "commons", "bakers")
	eq(c.coins(), 200 - rope + 15 + int(rope / 2) - rope, "building a bridge again pays nothing more")
	# happy homes: two houses with a route, a garden and a shop nearby (80 each)
	c.place("house", D1, "commons", Vector2i(0, 0))
	c.place("house", D1, "commons", Vector2i(1, 0))
	c.place("shop", D1, "commons", Vector2i(0, 1))
	no(c.quest_done("happy_homes"), "60 is not happy enough")
	c.place("garden", D1, "bakers", Vector2i(0, 0))
	ok(c.quest_done("happy_homes"), "six residents at 80 complete 'Happy homes'")
	ok(c.is_unlocked("water"), "the water tower is unlocked")
	var unlocked := (c.s["unlocked"] as Array).size()
	c._check_progress()
	c._check_progress()
	eq((c.s["unlocked"] as Array).size(), unlocked, "checking again changes nothing")
	# open for business: 40 coins collected from shops
	c.advance(T0)
	c.advance(T0 + 600.0)
	var shop: Dictionary = c.buildings_in(D1)[2]
	c.collect(int(shop["id"]))
	ok(c.quest_done("open_for_business"), "40 coins collected complete 'Open for business'")
	ok(c.is_unlocked("steel"), "steel cables are unlocked")


func test_a_district_goal_completes_once_and_opens_the_next() -> void:
	var c := CityFixtures.rich(1000)
	for l in [["commons", "bakers"], ["commons", "clock"], ["commons", "laundry"], ["commons", "pigeon"], ["bakers", "chimney"]]:
		c.build_bridge(D1, str(l[0]), str(l[1]))
	eq(c.reached(D1).size(), 6, "every roof reached")
	for spot in [["bakers", 0, 0], ["clock", 0, 0], ["laundry", 0, 0], ["pigeon", 0, 0], ["laundry", 1, 0]]:
		c.place("house", D1, str(spot[0]), Vector2i(int(spot[1]), int(spot[2])))
	no(c.goal_done(D1), "five houses at 40 are not enough")
	c.place("garden", D1, "commons", Vector2i(0, 0))
	c.place("shop", D1, "commons", Vector2i(1, 0))
	eq(int(c.stats(D1)["happiness"]), 80, "a garden and a shop on the Commons make every house 80")
	ok(c.goal_done(D1), "the Old Quarter is complete")
	ok(c.is_open(D2), "Canal Heights opens")
	ok(c.is_unlocked("cafe"), "and the cafe")
	var coins := c.coins()
	c._check_progress()
	eq(c.coins(), coins, "the district reward is paid once")
	# taking a bridge down later does not take the reward back, and the goal stays done
	c.remove_bridge(D1, "commons", "pigeon")
	ok(c.goal_done(D1) and c.is_open(D2), "a completed district stays complete")
	eq(c.goal(D1), "Next: Canal Heights", "the goal line points onward")


func test_steel_bridges_need_the_upgrade() -> void:
	var c := CityFixtures.rich()
	c.s["open"].append(D2)
	var r := c.build_bridge(D2, "landing", "bell")
	eq(str(r["why"]), "steel", "a two-tile gap needs steel cables")
	ok(str(r["text"]).contains("Open for business"), "and the text names the quest")
	c.s["unlocked"].append("steel")
	r = c.build_bridge(D2, "landing", "bell")
	ok(bool(r["ok"]), "with the upgrade it is built")
	eq(int(r["cost"]), int(GameData.tuning()["bridges"]["steel"]["cost"]), "for the steel price")
	eq(str(c.bridge(D2, "landing", "bell")["kind"]), "steel", "as a steel bridge")


# ---- time ----------------------------------------------------------------------------------------
func test_time_away_counts_for_at_most_two_hours() -> void:
	var c := CityFixtures.rich()
	c.place("house", D1, "commons", Vector2i(0, 0))
	c.place("shop", D1, "commons", Vector2i(1, 0))
	c.advance(T0)
	var out := c.advance(T0 + 10.0 * 3600.0)
	ok(bool(out["capped"]), "ten hours away is capped")
	near(float(out["counted"]), 7200.0, 0.001, "to two hours")
	eq(float(c.buildings()[1]["stored"]), float(c.type_def("shop")["cap"]), "and the shop is full at its cap")
	eq(c.market_stored(D1), float(c.market_cap()), "the market at its cap")
	# the clock set back: nothing lost, nothing gained
	var stored := float(c.buildings()[1]["stored"])
	c.advance(T0)
	eq(float(c.buildings()[1]["stored"]), stored, "a clock set back takes nothing away")


func test_the_same_time_gives_the_same_city_at_any_step() -> void:
	var results: Array = []
	for step in [1.0 / 60.0, 1.0 / 30.0, 0.25, 1.0, 90.0]:
		var c := CityFixtures.rich()
		c.place("house", D1, "commons", Vector2i(0, 0))
		c.place("shop", D1, "commons", Vector2i(1, 0))
		c.advance(T0)
		var t := 0.0
		while t < 300.0 - 0.0001:
			t = minf(300.0, t + float(step))
			c.advance(T0 + t)
		results.append(snappedf(float(c.buildings()[1]["stored"]), 0.001))
	for r in results:
		near(float(r), float(results[0]), 0.01, "the same earnings at every step size (%s)" % str(results))


# ---- the reference player -------------------------------------------------------------------------
func test_the_reference_player_finishes_the_game() -> void:
	var c := CityFixtures.fresh()
	var took := CityFixtures.play_through(c, T0, 3.0 * 3600.0)
	ok(took >= 0.0, "both districts complete (in %.0f s of game time)" % took)
	ok(took > 300.0, "and it is not over in five minutes")
	eq(CityFixtures.broken(c), "", "the city is sound at the end")
	ok(c.quest_done("first_bridge") and c.quest_done("happy_homes") and c.quest_done("open_for_business"), "every quest done on the way")


# ---- DistrictSave -----------------------------------------------------------------------------------
func test_repair_leaves_a_sound_city_alone() -> void:
	var c := CityFixtures.fresh()
	CityFixtures.play_through(c, T0, 1200.0)
	var before := JSON.stringify(c.s)
	var bridges: Array = c.s["bridges"]
	var first: Dictionary = c.buildings()[0]
	c.repair()
	eq(JSON.stringify(c.s), before, "repair changes nothing in a sound city")
	ok(is_same(c.s["bridges"], bridges) and is_same(c.buildings()[0], first), "not even the objects")


func test_broken_save_data_is_repaired() -> void:
	var state: Dictionary = (Progress.DEFAULTS["city"] as Dictionary).duplicate(true)
	state["started"] = true
	state["coins"] = "lots"
	state["open"] = ["old_quarter", "nowhere", "old_quarter"]
	state["quests"] = ["first_bridge", 7]
	state["unlocked"] = ["house", "rocket"]
	state["bridges"] = [
		{"district": "old_quarter", "a": "commons", "b": "bakers", "kind": "steel"},
		{"district": "old_quarter", "a": "bakers", "b": "commons", "kind": "rope"},
		{"district": "old_quarter", "a": "commons", "b": "chimney", "kind": "rope"},
		"bridge",
	]
	state["buildings"] = [
		{"id": 4, "type": "house", "district": "old_quarter", "roof": "commons", "cell": [0, 0], "stored": 0.0},
		{"id": 4, "type": "shop", "district": "old_quarter", "roof": "commons", "cell": [1, 0], "stored": 999.0},
		{"id": 9, "type": "house", "district": "old_quarter", "roof": "commons", "cell": [0, 0], "stored": 0.0},
		{"id": 10, "type": "house", "district": "old_quarter", "roof": "commons", "cell": [1, 1], "stored": 0.0},
		{"id": 11, "type": "castle", "district": "old_quarter", "roof": "commons", "cell": [0, 1], "stored": 0.0},
		{"id": 12, "type": "house", "district": "canal_heights", "roof": "landing", "cell": [1, 1], "stored": 0.0},
	]
	var c := City.new(GameData.db(), state)
	eq(c.coins(), 0, "nonsense coins become zero")
	eq(c.s["open"], ["old_quarter"], "unknown and repeated districts dropped")
	eq(c.s["unlocked"], ["house", "garden", "shop"], "unknown unlocks dropped, the starting ones kept")
	eq(c.s["quests"], ["first_bridge"], "only real quests")
	eq((c.s["bridges"] as Array).size(), 1, "one bridge Commons-Bakers; the duplicate, the impossible one and the junk dropped")
	eq(str(c.s["bridges"][0]["kind"]), "rope", "of the kind its gap takes")
	eq(c.buildings().size(), 2, "the house and the shop are kept; the double-booked cell, the stairs, the unknown type and the closed district are not")
	ne(int(c.buildings()[0]["id"]), int(c.buildings()[1]["id"]), "ids are made unique")
	eq(float(c.buildings()[1]["stored"]), float(c.type_def("shop")["cap"]), "stored coins capped")
	eq(CityFixtures.broken(c), "", "the repaired city is sound")
	ok(c.complete() == false and CityFixtures.play_through(c, T0, 4.0 * 3600.0) >= 0.0, "and can still be finished")
