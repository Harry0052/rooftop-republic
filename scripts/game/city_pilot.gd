class_name CityPilot
extends RefCounted
## The reference player: a plain, sensible way to play, used by the tests (can
## the whole game be finished from here?), the balance report and the menu
## backdrop. It never cheats: it only does what a player could, through the
## same City actions, and waits for coins when it cannot afford anything.

## The next thing worth doing, or {"do": "wait"}.
static func next_action(c: City) -> Dictionary:
	# 1. coins waiting to be collected
	# (a handful at a time, like a player: not every single coin the moment it appears)
	for b in c.buildings():
		if City.EARNERS.has(str(b["type"])) and float(b["stored"]) >= minf(5.0, float(c.income_cap(b))):
			return {"do": "collect", "id": int(b["id"])}
	for did in c.s["open"]:
		if c.market_stored(str(did)) >= minf(5.0, float(c.market_cap())):
			return {"do": "market", "district": str(did)}
	var did := _working_district(c)
	if did.is_empty():
		return {"do": "wait"}
	# 2. every roof reached (cheapest bridge first)
	var reach := c.reached(did)
	var best_bridge := {}
	for l in c.links(did):
		var a := str(l["a"])
		var b := str(l["b"])
		if reach.has(a) == reach.has(b):
			continue
		var check := c.can_bridge(did, a, b)
		if str(check.get("why", "")) == "steel":
			continue
		var cost := c.bridge_cost(did, a, b)
		if best_bridge.is_empty() or cost < int(best_bridge["cost"]):
			best_bridge = {"do": "bridge", "district": did, "a": a, "b": b, "cost": cost}
	# 3. an income first: one shop where houses will be
	if c.count_of("shop", did) + c.count_of("cafe", did) == 0 and c.count_of("house", did) > 0:
		var spot := _best_spot(c, did, "shop")
		if not spot.is_empty():
			return _afford(c, {"do": "place", "type": "shop", "district": did, "roof": spot["roof"], "cell": spot["cell"]}, c.cost_of("shop"))
	if not best_bridge.is_empty() and c.count_of("house", did) > 0:
		return _afford(c, best_bridge, int(best_bridge["cost"]))
	# 4. houses up to the goal
	var g := c.goal_progress(did)
	if int(g["houses"][0]) < int(g["houses"][1]):
		var spot := _best_spot(c, did, "house")
		if not spot.is_empty():
			return _afford(c, {"do": "place", "type": "house", "district": did, "roof": spot["roof"], "cell": spot["cell"]}, c.cost_of("house"))
	if not best_bridge.is_empty():
		return _afford(c, best_bridge, int(best_bridge["cost"]))
	# 5. happiness: give the unhappiest house the reason it lacks
	var need := _missing_reason(c, did)
	if not need.is_empty():
		var type := str(need["type"])
		var spot := _spot_near(c, did, str(need["roof"]))
		if not spot.is_empty():
			return _afford(c, {"do": "place", "type": type, "district": did, "roof": spot["roof"], "cell": spot["cell"]}, c.cost_of(type))
		# no room nearby: one more house somewhere better
		var other := _best_spot(c, did, "house")
		if not other.is_empty():
			return _afford(c, {"do": "place", "type": "house", "district": did, "roof": other["roof"], "cell": other["cell"]}, c.cost_of("house"))
	return {"do": "wait"}


static func _afford(c: City, action: Dictionary, cost: int) -> Dictionary:
	return action if c.coins() >= cost else {"do": "wait", "for": action}


## The district being worked on: the first open one whose goal is not met.
static func _working_district(c: City) -> String:
	for did in c.district_ids():
		if c.is_open(did) and not c.goal_done(did):
			return did
	return ""


## The giver type a house lacks most, and where that house is.
static func _missing_reason(c: City, did: String) -> Dictionary:
	var order := {"green": "garden", "food": "shop", "water": "water"}
	var worst := {}
	var worst_score := 1000
	for b in c.buildings_in(did):
		if str(b["type"]) != "house":
			continue
		var h := c.happiness(b)
		for reason in ["green", "food", "water"]:
			var type: String = order[reason]
			if reason == "food" and c.is_unlocked("cafe") and c.count_of("shop", did) > 0:
				type = "cafe"
			if not bool(h["reasons"][reason]) and c.is_unlocked(type) and int(h["score"]) < worst_score:
				worst_score = int(h["score"])
				worst = {"type": type, "roof": str(b["roof"])}
	return worst


## A free cell on a reached roof, preferring roofs with room and with givers nearby.
static func _best_spot(c: City, did: String, type: String) -> Dictionary:
	var reach := c.reached(did)
	var best := {}
	var best_score := -1000
	for r in c.roofs(did):
		var rid := str(r["id"])
		if not reach.has(rid):
			continue
		var free := c.free_cells(did, rid)
		if free.is_empty():
			continue
		var score := free.size()
		if type == "house":
			for other in c.buildings_in(did):
				if c.nearby_roofs(did, rid).has(str(other["roof"])) and str(other["type"]) != "house":
					score += 3
		else:
			for other in c.buildings_in(did):
				if str(other["roof"]) == rid and str(other["type"]) == "house":
					score += 2
		if score > best_score:
			best_score = score
			best = {"roof": rid, "cell": free[0]}
	return best


## A free cell on this roof or a reached roof one bridge away.
static func _spot_near(c: City, did: String, rid: String) -> Dictionary:
	var reach := c.reached(did)
	for near in c.nearby_roofs(did, rid):
		if not reach.has(str(near)):
			continue
		var free := c.free_cells(did, str(near))
		if not free.is_empty():
			return {"roof": str(near), "cell": free[0]}
	return {}


static func perform(c: City, action: Dictionary) -> Dictionary:
	match str(action.get("do", "wait")):
		"collect":
			return c.collect(int(action["id"]))
		"market":
			return c.collect_market(str(action["district"]))
		"bridge":
			return c.build_bridge(str(action["district"]), str(action["a"]), str(action["b"]))
		"place":
			var cell: Vector2i = action["cell"]
			return c.place(str(action["type"]), str(action["district"]), str(action["roof"]), cell)
	return {"ok": false, "why": "wait"}


## Does one thing (or nothing). True if something was done.
static func act(c: City) -> bool:
	var a := next_action(c)
	if str(a["do"]) == "wait":
		return false
	return bool(perform(c, a).get("ok", false))
