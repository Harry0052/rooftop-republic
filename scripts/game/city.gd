class_name City
extends RefCounted
## The rules of Rooftop Republic: plain data in, plain data out. No nodes, no
## autoloads and no clock of its own - whoever owns a City tells it what time
## it is (advance) and what the player did (place, build_bridge, collect ...).
##
## `s` is the saved city (Save.data["city"]) and is changed in place, so the
## save file is always what the rules say. Every action returns a Dictionary
## with at least {"ok": bool}; a refused action changes nothing - above all it
## spends nothing - and carries "why" (a short code) and "text" (what to tell
## the player).
##
## Blueprint subsystems: RoofGrid = roofs/cells, BuildingData = db.buildings,
## BridgeGraph = bridges/links, ConnectivityCheck = reached(), CitizenHappiness
## = happiness(), EconomyClock = advance()/collect(), DistrictSave = repair().

const REASONS: PackedStringArray = ["connected", "green", "water", "food"]
const REASON_TEXT := {
	"connected": "A route to the Commons",
	"green": "A garden nearby",
	"water": "Water nearby",
	"food": "Somewhere to eat nearby",
}
const EARNERS: PackedStringArray = ["shop", "cafe"]

var db: Dictionary
var s: Dictionary
## Things that just happened, for whoever draws and plays sounds. Drain it every frame.
var events: Array[Dictionary] = []
## advance() calls so far (watchdogs).
var tick: int = 0

var _districts: Dictionary = {}
var _district_ids: PackedStringArray = []
var _roofs: Dictionary = {}       # district id -> {roof id -> roof def}
var _links: Dictionary = {}       # district id -> {"a|b" -> link def (with geometry)}
var _types: Dictionary = {}
var _type_ids: PackedStringArray = []
var _quests: Array = []


func _init(p_db: Dictionary, state: Dictionary) -> void:
	db = p_db
	s = state
	for d in db["districts"]:
		var did := str(d["id"])
		_districts[did] = d
		_district_ids.append(did)
		var roofs := {}
		for r in d["roofs"]:
			roofs[str(r["id"])] = r
		_roofs[did] = roofs
		var links := {}
		for l in d["links"]:
			var def: Dictionary = (l as Dictionary).duplicate()
			def.merge(_geometry(roofs[str(l["a"])], roofs[str(l["b"])]))
			links[_key(str(l["a"]), str(l["b"]))] = def
		_links[did] = links
	for b in db["buildings"]:
		_types[str(b["id"])] = b
		_type_ids.append(str(b["id"]))
	_quests = db["quests"]
	repair()
	events.clear()


# ---- content ------------------------------------------------------------------------
func tuning() -> Dictionary:
	return db["tuning"]


func district_ids() -> PackedStringArray:
	return _district_ids


func district(did: String) -> Dictionary:
	return _districts.get(did, {})


func roofs(did: String) -> Array:
	return district(did).get("roofs", [])


func roof(did: String, rid: String) -> Dictionary:
	return (_roofs.get(did, {}) as Dictionary).get(rid, {})


func roof_name(did: String, rid: String) -> String:
	return str(roof(did, rid).get("name", rid))


func commons(did: String) -> String:
	for r in roofs(did):
		if bool(r.get("commons", false)):
			return str(r["id"])
	return ""


func type_def(type: String) -> Dictionary:
	return _types.get(type, {})


func type_ids() -> PackedStringArray:
	return _type_ids


func type_name(type: String) -> String:
	return str(type_def(type).get("name", type))


func cost_of(type: String) -> int:
	return int(type_def(type).get("cost", 0))


func quests() -> Array:
	return _quests


static func _key(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a


## Where a bridge between two facing roofs runs, on the district plane.
static func _geometry(ra: Dictionary, rb: Dictionary) -> Dictionary:
	var a0 := Vector2(float(ra["at"][0]), float(ra["at"][1]))
	var a1 := a0 + Vector2(float(ra["size"][0]), float(ra["size"][1]))
	var b0 := Vector2(float(rb["at"][0]), float(rb["at"][1]))
	var b1 := b0 + Vector2(float(rb["size"][0]), float(rb["size"][1]))
	if a1.x <= b0.x or b1.x <= a0.x:
		var y := (maxf(a0.y, b0.y) + minf(a1.y, b1.y)) * 0.5
		var fx := a1.x if a1.x <= b0.x else a0.x
		var tx := b0.x if a1.x <= b0.x else b1.x
		return {"from": Vector2(fx, y), "to": Vector2(tx, y), "axis": "x"}
	var x := (maxf(a0.x, b0.x) + minf(a1.x, b1.x)) * 0.5
	var fy := a1.y if a1.y <= b0.y else a0.y
	var ty := b0.y if a1.y <= b0.y else b1.y
	return {"from": Vector2(x, fy), "to": Vector2(x, ty), "axis": "y"}


func link(did: String, a: String, b: String) -> Dictionary:
	return (_links.get(did, {}) as Dictionary).get(_key(a, b), {})


func links(did: String) -> Array:
	return (_links.get(did, {}) as Dictionary).values()


## The bridge kind a gap takes, and what it costs.
func bridge_kind(gap: int) -> String:
	return "rope" if gap <= int(tuning()["bridges"]["rope"]["max_gap"]) else "steel"


func bridge_cost(did: String, a: String, b: String) -> int:
	var l := link(did, a, b)
	if l.is_empty():
		return 0
	return int(tuning()["bridges"][bridge_kind(int(l["gap"]))]["cost"])


# ---- state ----------------------------------------------------------------------------
func coins() -> int:
	return int(s["coins"])


func is_open(did: String) -> bool:
	return (s["open"] as Array).has(did)


func is_unlocked(type_or_upgrade: String) -> bool:
	return (s["unlocked"] as Array).has(type_or_upgrade)


func buildings() -> Array:
	return s["buildings"]


func buildings_in(did: String) -> Array:
	var out: Array = []
	for b in s["buildings"]:
		if str(b["district"]) == did:
			out.append(b)
	return out


func building(id: int) -> Dictionary:
	for b in s["buildings"]:
		if int(b["id"]) == id:
			return b
	return {}


func building_at(did: String, rid: String, cell: Vector2i) -> Dictionary:
	for b in s["buildings"]:
		if str(b["district"]) == did and str(b["roof"]) == rid and int(b["cell"][0]) == cell.x and int(b["cell"][1]) == cell.y:
			return b
	return {}


func bridges_in(did: String) -> Array:
	var out: Array = []
	for br in s["bridges"]:
		if str(br["district"]) == did:
			out.append(br)
	return out


func has_bridge(did: String, a: String, b: String) -> bool:
	return not bridge(did, a, b).is_empty()


func bridge(did: String, a: String, b: String) -> Dictionary:
	var k := _key(a, b)
	for br in s["bridges"]:
		if str(br["district"]) == did and _key(str(br["a"]), str(br["b"])) == k:
			return br
	return {}


func count_of(type: String, did: String = "") -> int:
	var n := 0
	for b in s["buildings"]:
		if str(b["type"]) == type and (did.is_empty() or str(b["district"]) == did):
			n += 1
	return n


# ---- ConnectivityCheck ---------------------------------------------------------------------
## The roofs with a route to the Commons over built bridges (a set: roof id -> true).
func reached(did: String) -> Dictionary:
	var start := commons(did)
	var seen := {}
	if start.is_empty():
		return seen
	seen[start] = true
	var todo: Array[String] = [start]
	while not todo.is_empty():
		var at: String = todo.pop_back()
		for br in bridges_in(did):
			var other := ""
			if str(br["a"]) == at:
				other = str(br["b"])
			elif str(br["b"]) == at:
				other = str(br["a"])
			if not other.is_empty() and not seen.has(other):
				seen[other] = true
				todo.append(other)
	return seen


func is_reached(did: String, rid: String) -> bool:
	return reached(did).has(rid)


func has_route(b: Dictionary) -> bool:
	return is_reached(str(b["district"]), str(b["roof"]))


## The roof itself and the roofs one built bridge away.
func nearby_roofs(did: String, rid: String) -> Array:
	var out: Array = [rid]
	for br in bridges_in(did):
		if str(br["a"]) == rid and not out.has(str(br["b"])):
			out.append(str(br["b"]))
		elif str(br["b"]) == rid and not out.has(str(br["a"])):
			out.append(str(br["a"]))
	return out


# ---- CitizenHappiness ---------------------------------------------------------------------
## How happy a house is (0..100) and which of the four reasons it has.
func happiness(b: Dictionary) -> Dictionary:
	var h: Dictionary = tuning()["happiness"]
	var did := str(b["district"])
	var reasons := {"connected": has_route(b), "green": false, "water": false, "food": false}
	var near := nearby_roofs(did, str(b["roof"]))
	for other in buildings_in(did):
		if not near.has(str(other["roof"])):
			continue
		var gives := str(type_def(str(other["type"])).get("gives", ""))
		if reasons.has(gives):
			reasons[gives] = true
	var score := int(h["base"])
	for r in REASONS:
		if bool(reasons[r]):
			score += int(h[r])
	return {"score": score, "reasons": reasons}


func residents_of(b: Dictionary) -> int:
	return int(type_def(str(b["type"])).get("residents", 0))


## District numbers: houses, residents, average happiness, who is happy, what is connected.
func stats(did: String) -> Dictionary:
	var good := int(tuning()["happiness"]["good"])
	var houses := 0
	var residents := 0
	var connected_residents := 0
	var happy_residents := 0
	var total := 0
	var all_connected := true
	var reach := reached(did)
	for b in buildings_in(did):
		var on := reach.has(str(b["roof"]))
		all_connected = all_connected and on
		if str(b["type"]) != "house":
			continue
		houses += 1
		var n := residents_of(b)
		residents += n
		if on:
			connected_residents += n
		var score := int(happiness(b)["score"])
		total += score
		if score >= good:
			happy_residents += n
	return {
		"houses": houses, "residents": residents, "connected_residents": connected_residents,
		"happy_residents": happy_residents, "happiness": int(round(float(total) / float(houses))) if houses > 0 else 0,
		"all_connected": all_connected, "roofs_reached": reach.size(), "roofs": roofs(did).size(),
	}


# ---- EconomyClock --------------------------------------------------------------------------
## Coins a shop or cafe makes per minute right now: nothing without a route to the Commons (T03).
func income_per_minute(b: Dictionary) -> float:
	var def := type_def(str(b["type"]))
	if not def.has("income_per_resident") or not has_route(b):
		return 0.0
	return float(def["income_per_resident"]) * float(stats(str(b["district"]))["connected_residents"])


func income_cap(b: Dictionary) -> int:
	return int(type_def(str(b["type"])).get("cap", 0))


func market_per_minute() -> float:
	return float(tuning()["market"]["per_minute"])


func market_cap() -> int:
	return int(tuning()["market"]["cap"])


func market_stored(did: String) -> float:
	return float((s["market"] as Dictionary).get(did, 0.0))


## Everything the city makes per minute, in one district.
func district_income(did: String) -> float:
	var total := market_per_minute() if is_open(did) else 0.0
	for b in buildings_in(did):
		total += income_per_minute(b)
	return total


## Tells the city what time it is. Earnings accrue for the time since the last call, but a
## long absence counts for at most income_minutes_cap minutes. A clock set back loses nothing.
func advance(now: float) -> Dictionary:
	tick += 1
	var out := {"raw": 0.0, "counted": 0.0, "capped": false, "earned": 0}
	var last := float(s["clock"])
	if last <= 0.0 or now <= last:
		s["clock"] = maxf(now, 0.0)
		return out
	var raw := now - last
	var cap := float(tuning()["income_minutes_cap"]) * 60.0
	var dt := minf(raw, cap)
	out["raw"] = raw
	out["counted"] = dt
	out["capped"] = raw > cap
	s["clock"] = now
	var earned := 0.0
	for b in s["buildings"]:
		var rate := income_per_minute(b)
		if rate <= 0.0:
			continue
		var had := float(b["stored"])
		b["stored"] = minf(float(income_cap(b)), had + rate * dt / 60.0)
		earned += float(b["stored"]) - had
		if had < 1.0 and float(b["stored"]) >= 1.0:
			events.append({"type": "ready", "id": int(b["id"])})
	for did in s["open"]:
		var had := market_stored(str(did))
		s["market"][did] = minf(float(market_cap()), had + market_per_minute() * dt / 60.0)
		earned += float(s["market"][did]) - had
	out["earned"] = int(floor(earned + 0.0001))
	return out


## Taps a shop or cafe: its whole coins go to the wallet.
func collect(id: int) -> Dictionary:
	var b := building(id)
	if b.is_empty() or not EARNERS.has(str(b["type"])):
		return _no("nothing", "There is nothing to collect here.")
	var n := int(floor(float(b["stored"]) + 0.0001))
	if n <= 0:
		if not has_route(b):
			return _no("closed", "%s is closed: it has no route to the Commons." % type_name(str(b["type"])))
		return _no("empty", "Nothing to collect yet. It earns %s a minute." % _rate_text(income_per_minute(b)))
	b["stored"] = maxf(0.0, float(b["stored"]) - float(n))
	s["coins"] = coins() + n
	s["counts"]["collected"] = int(s["counts"]["collected"]) + n
	events.append({"type": "collect", "id": id, "coins": n, "district": str(b["district"]), "roof": str(b["roof"]), "cell": b["cell"]})
	_check_progress()
	return {"ok": true, "coins": n}


## Taps the street market on a Commons.
func collect_market(did: String) -> Dictionary:
	if not is_open(did):
		return _no("closed", "That district is not open yet.")
	var n := int(floor(market_stored(did) + 0.0001))
	if n <= 0:
		return _no("empty", "The street market has nothing yet. It makes %s a minute." % _rate_text(market_per_minute()))
	s["market"][did] = maxf(0.0, market_stored(did) - float(n))
	s["coins"] = coins() + n
	events.append({"type": "collect", "id": 0, "coins": n, "district": did, "roof": commons(did), "market": true})
	_check_progress()
	return {"ok": true, "coins": n}


static func _rate_text(per_minute: float) -> String:
	if per_minute <= 0.0:
		return "nothing"
	return "%d coin%s" % [int(round(per_minute)), "" if int(round(per_minute)) == 1 else "s"] if per_minute >= 1.0 else "under a coin"


## The daily gift: once per calendar day (day = days since the epoch, from the game's clock).
func can_claim_daily(day: int) -> bool:
	return int(s["daily"]) != day


func claim_daily(day: int) -> Dictionary:
	if not can_claim_daily(day):
		return _no("claimed", "Today's gift is already yours. Come back tomorrow.")
	s["daily"] = day
	var n := int(tuning()["daily_gift"])
	s["coins"] = coins() + n
	events.append({"type": "daily", "coins": n})
	return {"ok": true, "coins": n}


# ---- RoofGrid: building ------------------------------------------------------------------
func cell_in_roof(did: String, rid: String, cell: Vector2i) -> bool:
	var r := roof(did, rid)
	return not r.is_empty() and cell.x >= 0 and cell.y >= 0 and cell.x < int(r["size"][0]) and cell.y < int(r["size"][1])


func is_stairs(did: String, rid: String, cell: Vector2i) -> bool:
	var r := roof(did, rid)
	return r.has("stairs") and int(r["stairs"][0]) == cell.x and int(r["stairs"][1]) == cell.y


func free_cells(did: String, rid: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var r := roof(did, rid)
	if r.is_empty():
		return out
	for j in int(r["size"][1]):
		for i in int(r["size"][0]):
			var c := Vector2i(i, j)
			if not is_stairs(did, rid, c) and building_at(did, rid, c).is_empty():
				out.append(c)
	return out


## Can this building go on this cell? A refusal says exactly why and costs nothing.
func can_place(type: String, did: String, rid: String, cell: Vector2i) -> Dictionary:
	var def := type_def(type)
	if def.is_empty():
		return _no("unknown", "There is no such building.")
	if not is_unlocked(type):
		return _no("locked", "%s is not unlocked yet. %s" % [str(def["name"]), unlock_hint(type)])
	if not is_open(did):
		return _no("district", "That district is not open yet.")
	if not cell_in_roof(did, rid, cell):
		return _no("off_roof", "Buildings go on a rooftop cell.")
	if is_stairs(did, rid, cell):
		return _no("stairs", "That is the stairway from the street. Pick another cell.")
	if not building_at(did, rid, cell).is_empty():
		return _no("taken", "That cell is taken. Pick an empty one.")
	if not is_reached(did, rid):
		return _no("unconnected", "%s has no route to %s yet. Build a bridge to it first." % [roof_name(did, rid), roof_name(did, commons(did))])
	if coins() < int(def["cost"]):
		return _no("coins", "A %s costs %d coins. You have %d." % [str(def["name"]).to_lower(), int(def["cost"]), coins()])
	return {"ok": true, "why": "", "text": "", "cost": int(def["cost"])}


func place(type: String, did: String, rid: String, cell: Vector2i) -> Dictionary:
	var check := can_place(type, did, rid, cell)
	if not bool(check["ok"]):
		return check
	var id := int(s["next_id"])
	s["next_id"] = id + 1
	s["coins"] = coins() - int(check["cost"])
	var b := {"id": id, "type": type, "district": did, "roof": rid, "cell": [cell.x, cell.y], "stored": 0.0}
	(s["buildings"] as Array).append(b)
	s["counts"]["built"] = int(s["counts"]["built"]) + 1
	events.append({"type": "built", "id": id, "building": type, "district": did, "roof": rid, "cell": [cell.x, cell.y], "cost": int(check["cost"])})
	_check_progress()
	return {"ok": true, "id": id, "cost": int(check["cost"])}


## What demolishing gives back: half the price, plus anything a shop is holding.
func refund_of(b: Dictionary) -> int:
	return int(floor(float(cost_of(str(b["type"]))) * float(tuning()["refund"])))


func demolish(id: int) -> Dictionary:
	var b := building(id)
	if b.is_empty():
		return _no("gone", "That building is already gone.")
	var back := refund_of(b) + int(floor(float(b["stored"]) + 0.0001))
	(s["buildings"] as Array).erase(b)
	s["coins"] = coins() + back
	s["counts"]["demolished"] = int(s["counts"]["demolished"]) + 1
	events.append({"type": "demolished", "id": id, "building": str(b["type"]), "district": str(b["district"]), "roof": str(b["roof"]), "cell": b["cell"], "coins": back})
	_check_progress()
	return {"ok": true, "coins": back}


# ---- BridgeGraph -------------------------------------------------------------------------
## Can a bridge join these two roofs? Never from a roof that has no route itself (T01).
func can_bridge(did: String, a: String, b: String) -> Dictionary:
	if not is_open(did):
		return _no("district", "That district is not open yet.")
	if roof(did, a).is_empty() or roof(did, b).is_empty() or a == b:
		return _no("no_roof", "Bridges join two rooftops.")
	var l := link(did, a, b)
	if l.is_empty():
		return _no("not_facing", "%s and %s do not face each other. Bridges join roofs side by side." % [roof_name(did, a), roof_name(did, b)])
	if has_bridge(did, a, b):
		return _no("built", "There is already a bridge there.")
	var reach := reached(did)
	if not reach.has(a) and not reach.has(b):
		return _no("unconnected", "Neither roof has a route to %s yet. Start from a roof that does." % roof_name(did, commons(did)))
	var kind := bridge_kind(int(l["gap"]))
	if kind == "steel" and not is_unlocked("steel"):
		return _no("steel", "That gap is too wide for rope. Steel cables open with the quest 'Open for business'.")
	var cost := int(tuning()["bridges"][kind]["cost"])
	if coins() < cost:
		return _no("coins", "A %s costs %d coins. You have %d." % [str(tuning()["bridges"][kind]["name"]).to_lower(), cost, coins()])
	return {"ok": true, "why": "", "text": "", "cost": cost, "kind": kind}


func build_bridge(did: String, a: String, b: String) -> Dictionary:
	var check := can_bridge(did, a, b)
	if not bool(check["ok"]):
		return check
	var before := reached(did)
	s["coins"] = coins() - int(check["cost"])
	(s["bridges"] as Array).append({"district": did, "a": a, "b": b, "kind": str(check["kind"])})
	s["counts"]["bridges"] = int(s["counts"]["bridges"]) + 1
	var now_reached: Array = []
	for rid in reached(did):
		if not before.has(rid):
			now_reached.append(rid)
	# the commuters start from the end that already had a route
	var from := a if before.has(a) else b
	events.append({"type": "bridge", "district": did, "a": a, "b": b, "from": from, "kind": str(check["kind"]), "cost": int(check["cost"]), "opened": now_reached})
	_check_progress()
	return {"ok": true, "cost": int(check["cost"]), "opened": now_reached}


## Takes a bridge down (half its price back). Routes are worked out again at once (T02):
## whatever loses its route to the Commons stops earning and its houses lose that reason.
func remove_bridge(did: String, a: String, b: String) -> Dictionary:
	var br := bridge(did, a, b)
	if br.is_empty():
		return _no("none", "There is no bridge there.")
	var before := reached(did)
	(s["bridges"] as Array).erase(br)
	var kind := str(br["kind"])
	var back := int(floor(float(tuning()["bridges"][kind]["cost"]) * float(tuning()["refund"])))
	s["coins"] = coins() + back
	s["counts"]["removed"] = int(s["counts"]["removed"]) + 1
	var cut: Array = []
	var after := reached(did)
	for rid in before:
		if not after.has(rid):
			cut.append(rid)
	events.append({"type": "unbridge", "district": did, "a": a, "b": b, "coins": back, "cut": cut})
	_check_progress()
	return {"ok": true, "coins": back, "cut": cut}


## What taking a bridge down would cut off (for the warning before doing it).
func would_cut(did: String, a: String, b: String) -> Array:
	var br := bridge(did, a, b)
	if br.is_empty():
		return []
	var before := reached(did)
	var at := (s["bridges"] as Array).find(br)
	(s["bridges"] as Array).remove_at(at)
	var after := reached(did)
	(s["bridges"] as Array).insert(at, br)
	var cut: Array = []
	for rid in before:
		if not after.has(rid):
			cut.append(rid)
	return cut


# ---- objectives -----------------------------------------------------------------------------
func quest_done(qid: String) -> bool:
	return (s["quests"] as Array).has(qid)


## How far a quest has come: {"have", "need"}.
func quest_progress(q: Dictionary) -> Dictionary:
	var need: Dictionary = q["need"]
	if need.has("bridges"):
		return {"have": mini(int(need["bridges"]), int(s["counts"]["bridges"])), "need": int(need["bridges"])}
	if need.has("happy_residents"):
		var happy := 0
		for did in s["open"]:
			happy += int(stats(str(did))["happy_residents"])
		return {"have": mini(happy, int(need["happy_residents"])), "need": int(need["happy_residents"])}
	if need.has("collected"):
		return {"have": mini(int(s["counts"]["collected"]), int(need["collected"])), "need": int(need["collected"])}
	return {"have": 0, "need": 1}


func goal_done(did: String) -> bool:
	return (s["goals"] as Array).has(did)


## A district's goal, item by item: {"houses": [have, need], "roofs": [...], "happiness": [...], "connected": bool, "met": bool}.
func goal_progress(did: String) -> Dictionary:
	var g: Dictionary = district(did).get("goal", {})
	var st := stats(did)
	var out := {
		"houses": [int(st["houses"]), int(g.get("houses", 0))],
		"roofs": [int(st["roofs_reached"]), int(g.get("roofs", 0))],
		"happiness": [int(st["happiness"]), int(g.get("happiness", 0))],
		"connected": bool(st["all_connected"]),
	}
	out["met"] = int(st["houses"]) >= int(g.get("houses", 0)) and int(st["roofs_reached"]) >= int(g.get("roofs", 0)) \
		and int(st["happiness"]) >= int(g.get("happiness", 0)) and bool(st["all_connected"])
	return out


## Completes whatever quests and district goals are now met, each exactly once.
func _check_progress() -> void:
	for q in _quests:
		var qid := str(q["id"])
		if quest_done(qid):
			continue
		var p := quest_progress(q)
		if int(p["have"]) >= int(p["need"]):
			(s["quests"] as Array).append(qid)
			var got := _grant(q.get("reward", {}))
			events.append({"type": "quest", "id": qid, "title": str(q["title"]), "coins": int(got["coins"]), "unlocked": got["unlocked"]})
	for did in _district_ids:
		if goal_done(did) or not is_open(did):
			continue
		if bool(goal_progress(did)["met"]):
			(s["goals"] as Array).append(did)
			var got := _grant(district(did).get("reward", {}))
			events.append({"type": "district", "id": did, "name": str(district(did)["name"]), "coins": int(got["coins"]), "unlocked": got["unlocked"]})


func _grant(reward: Dictionary) -> Dictionary:
	var n := int(reward.get("coins", 0))
	s["coins"] = coins() + n
	var opened: Array = []
	for u in reward.get("unlocks", []):
		var id := str(u)
		if id.begins_with("district:"):
			var did := id.substr(9)
			if _districts.has(did) and not is_open(did):
				(s["open"] as Array).append(did)
				opened.append(id)
		elif not is_unlocked(id):
			(s["unlocked"] as Array).append(id)
			opened.append(id)
	return {"coins": n, "unlocked": opened}


## What opens a locked building type or upgrade, in words.
func unlock_hint(id: String) -> String:
	for q in _quests:
		if (q.get("reward", {}).get("unlocks", []) as Array).has(id):
			return "It opens with the quest '%s'." % str(q["title"])
	for did in _district_ids:
		if (district(did).get("reward", {}).get("unlocks", []) as Array).has(id):
			return "It opens when %s is complete." % str(district(did)["name"])
	return ""


func district_hint(did: String) -> String:
	for other in _district_ids:
		if (district(other).get("reward", {}).get("unlocks", []) as Array).has("district:" + did):
			return "Complete %s to open it." % str(district(other)["name"])
	return ""


func complete() -> bool:
	for did in _district_ids:
		if not goal_done(did):
			return false
	return true


## The one thing to do next, in a few words (the goal line at the top of the city).
func goal(did: String) -> String:
	if not is_open(did):
		return district_hint(did)
	var st := stats(did)
	var reach := reached(did)
	if (s["bridges"] as Array).is_empty() and count_of("house") == 0:
		return "Drag a House onto the Commons"
	if bridges_in(did).is_empty():
		return "Drag from the Commons to a roof beside it to build a bridge"
	if goal_done(did):
		for other in _district_ids:
			if is_open(other) and not goal_done(other):
				return "Next: %s" % str(district(other)["name"])
		return "Every district is complete. Enjoy the rooftops!"
	var p := goal_progress(did)
	if not bool(p["connected"]):
		return "Reconnect the buildings that lost their route"
	if int(p["roofs"][0]) < int(p["roofs"][1]):
		return "Bridge every roof: %d of %d reached" % [reach.size(), int(p["roofs"][1])]
	if int(p["houses"][0]) < int(p["houses"][1]):
		return "Build houses: %d of %d" % [int(st["houses"]), int(p["houses"][1])]
	return "Raise happiness to %d: now %d" % [int(p["happiness"][1]), int(p["happiness"][0])]


# ---- DistrictSave: repair ---------------------------------------------------------------------
## Makes a loaded city valid, in place. A valid city is left exactly as it was (same objects,
## same order). A fresh one gets its starting coins and the first district.
func repair() -> void:
	var t := tuning()
	var fresh := not (typeof(s.get("started")) == TYPE_BOOL and bool(s["started"]))
	s["started"] = true
	s["clock"] = maxf(0.0, _num(s.get("clock"), 0.0))
	s["coins"] = int(t["start_coins"]) if fresh else maxi(0, int(_num(s.get("coins"), 0.0)))
	s["next_id"] = maxi(1, int(_num(s.get("next_id"), 1.0)))
	s["daily"] = int(_num(s.get("daily"), -1.0)) if not fresh else -1
	s["district"] = str(s.get("district", "")) if typeof(s.get("district")) == TYPE_STRING and _districts.has(str(s.get("district", ""))) else _district_ids[0]

	var counts: Dictionary = s["counts"] if typeof(s.get("counts")) == TYPE_DICTIONARY else {}
	for k in ["built", "bridges", "collected", "removed", "demolished"]:
		counts[k] = maxi(0, int(_num(counts.get(k), 0.0)))
	for k in counts.keys():
		if not ["built", "bridges", "collected", "removed", "demolished"].has(k):
			counts.erase(k)
	s["counts"] = counts

	s["quests"] = _clean_list(s.get("quests"), _quest_ids())
	s["goals"] = _clean_list(s.get("goals"), _district_ids)
	# what is open and unlocked: the start set, plus whatever the completed quests and goals gave
	var open: Array = _clean_list(s.get("open"), _district_ids)
	if not open.has(_district_ids[0]):
		open.insert(0, _district_ids[0])
	var unlocked: Array = _clean_list(s.get("unlocked"), PackedStringArray(_type_ids + PackedStringArray(["steel"])))
	for id in _type_ids:
		if bool(_types[id].get("start", false)) and not unlocked.has(id):
			unlocked.append(id)
	var granted: Array = []
	for q in _quests:
		if (s["quests"] as Array).has(str(q["id"])):
			granted.append_array(q.get("reward", {}).get("unlocks", []))
	for did in s["goals"]:
		granted.append_array(district(str(did)).get("reward", {}).get("unlocks", []))
	for u in granted:
		var id := str(u)
		if id.begins_with("district:"):
			if _districts.has(id.substr(9)) and not open.has(id.substr(9)):
				open.append(id.substr(9))
		elif not unlocked.has(id) and (id == "steel" or _types.has(id)):
			unlocked.append(id)
	s["open"] = open
	s["unlocked"] = unlocked
	if not is_open(str(s["district"])):
		s["district"] = _district_ids[0]

	# bridges: on a real link of an open district, once each, of the kind the gap takes
	var bridges: Array = s["bridges"] if typeof(s.get("bridges")) == TYPE_ARRAY else []
	var seen := {}
	for br in bridges.duplicate():
		var keep := typeof(br) == TYPE_DICTIONARY
		if keep:
			var did := str(br.get("district", ""))
			var a := str(br.get("a", ""))
			var b := str(br.get("b", ""))
			var l := link(did, a, b)
			keep = not l.is_empty() and is_open(did) and not seen.has(did + ":" + _key(a, b))
			if keep:
				seen[did + ":" + _key(a, b)] = true
				var kind := bridge_kind(int(l["gap"]))
				if str(br.get("kind", "")) != kind:
					br["kind"] = kind
				for k in (br as Dictionary).keys():
					if not ["district", "a", "b", "kind"].has(k):
						br.erase(k)
		if not keep:
			bridges.erase(br)
	s["bridges"] = bridges

	# buildings: known type, real free cell of an open district, unique id, sane stored coins
	var list: Array = s["buildings"] if typeof(s.get("buildings")) == TYPE_ARRAY else []
	var ids := {}
	var cells := {}
	for b in list.duplicate():
		var keep := typeof(b) == TYPE_DICTIONARY and _types.has(str(b.get("type", ""))) and typeof(b.get("cell")) == TYPE_ARRAY and (b["cell"] as Array).size() == 2
		if keep:
			var did := str(b.get("district", ""))
			var rid := str(b.get("roof", ""))
			var cell := Vector2i(int(_num(b["cell"][0], -1.0)), int(_num(b["cell"][1], -1.0)))
			var where := "%s:%s:%d:%d" % [did, rid, cell.x, cell.y]
			keep = is_open(did) and cell_in_roof(did, rid, cell) and not is_stairs(did, rid, cell) and not cells.has(where)
			if keep:
				cells[where] = true
				if typeof(b["cell"][0]) != TYPE_INT or typeof(b["cell"][1]) != TYPE_INT:
					b["cell"] = [cell.x, cell.y]
				var id := int(_num(b.get("id"), 0.0))
				if id <= 0 or ids.has(id):
					id = int(s["next_id"])
					s["next_id"] = id + 1
				if typeof(b.get("id")) != TYPE_INT or int(b["id"]) != id:
					b["id"] = id
				ids[id] = true
				s["next_id"] = maxi(int(s["next_id"]), id + 1)
				var stored := clampf(_num(b.get("stored"), 0.0), 0.0, float(income_cap(b)))
				if typeof(b.get("stored")) != TYPE_FLOAT or float(b["stored"]) != stored:
					b["stored"] = stored
				for k in (b as Dictionary).keys():
					if not ["id", "type", "district", "roof", "cell", "stored"].has(k):
						b.erase(k)
		if not keep:
			list.erase(b)
	s["buildings"] = list

	var market: Dictionary = s["market"] if typeof(s.get("market")) == TYPE_DICTIONARY else {}
	for k in market.keys():
		if not is_open(str(k)):
			market.erase(k)
	for did in s["open"]:
		var v := clampf(_num(market.get(did), 0.0), 0.0, float(market_cap()))
		if typeof(market.get(did)) != TYPE_FLOAT or float(market[did]) != v:
			market[did] = v
	s["market"] = market
	for k in s.keys():
		if not ["started", "clock", "coins", "next_id", "daily", "district", "counts", "quests", "goals", "open", "unlocked", "bridges", "buildings", "market"].has(k):
			s.erase(k)


func _quest_ids() -> PackedStringArray:
	var out: PackedStringArray = []
	for q in _quests:
		out.append(str(q["id"]))
	return out


## A list of known ids, each once, in the order it was saved (repaired in place when it can be).
static func _clean_list(v: Variant, known: PackedStringArray) -> Array:
	var out: Array = v if typeof(v) == TYPE_ARRAY else []
	var seen := {}
	for item in out.duplicate():
		var id := str(item)
		if typeof(item) != TYPE_STRING or not known.has(id) or seen.has(id):
			out.erase(item)
		else:
			seen[id] = true
	return out


static func _num(v: Variant, fallback: float) -> float:
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		var f := float(v)
		return f if is_finite(f) else fallback
	return fallback


func _no(why: String, text: String) -> Dictionary:
	return {"ok": false, "why": why, "text": text}
