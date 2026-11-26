class_name CityFixtures
extends RefCounted
## Shared set-ups for the city tests.

const T0 := 1900000000.0


## A city on its very first day.
static func fresh() -> City:
	var state: Dictionary = (Progress.DEFAULTS["city"] as Dictionary).duplicate(true)
	return City.new(GameData.db(), state)


## A first-day city with plenty of coins.
static func rich(amount: int = 1000) -> City:
	var c := fresh()
	c.s["coins"] = amount
	return c


## A city built on a deep copy of another one's state.
static func copy(c: City) -> City:
	return City.new(GameData.db(), c.s.duplicate(true))


## What is wrong with a city, or "" when it is sound.
static func broken(c: City) -> String:
	if c.coins() < 0:
		return "negative coins"
	var cells := {}
	var ids := {}
	for b in c.buildings():
		var where := "%s:%s:%d:%d" % [str(b["district"]), str(b["roof"]), int(b["cell"][0]), int(b["cell"][1])]
		if cells.has(where):
			return "two buildings on %s" % where
		cells[where] = true
		if ids.has(int(b["id"])):
			return "id %d twice" % int(b["id"])
		ids[int(b["id"])] = true
		if c.is_stairs(str(b["district"]), str(b["roof"]), Vector2i(int(b["cell"][0]), int(b["cell"][1]))):
			return "a building on the stairs"
		if float(b["stored"]) < 0.0 or float(b["stored"]) > float(c.income_cap(b)) + 0.001:
			return "stored coins out of range"
		if float(b["stored"]) > 0.0 and not City.EARNERS.has(str(b["type"])):
			return "%s holds coins" % str(b["type"])
	var bridges := {}
	for br in c.s["bridges"]:
		var k := str(br["district"]) + ":" + City._key(str(br["a"]), str(br["b"]))
		if bridges.has(k):
			return "bridge twice: %s" % k
		bridges[k] = true
		if c.link(str(br["district"]), str(br["a"]), str(br["b"])).is_empty():
			return "bridge on no link: %s" % k
	return ""


## Lets the reference player play until it finishes or `limit` seconds pass. Returns seconds used (-1 if not finished).
static func play_through(c: City, start: float, limit: float = 7200.0, step: float = 2.0) -> float:
	var now := start
	c.advance(now)
	while now - start < limit:
		var guard := 0
		while CityPilot.act(c) and guard < 50:
			guard += 1
		if c.complete():
			return now - start
		now += step
		c.advance(now)
	return -1.0
