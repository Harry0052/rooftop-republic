class_name Progress
extends RefCounted
## SaveV1: what Rooftop Republic keeps between sessions. The city itself
## (coins, buildings, bridges, quests, districts) is one dictionary owned by
## the rules in City; this file gives it its defaults and repairs a loaded
## save before anything reads it.

const SAVE_VERSION := 1

const DEFAULTS := {
	"settings": {},
	"city": {
		"started": false,
		"clock": 0.0,
		"coins": 0,
		"next_id": 1,
		"daily": -1,
		"district": "old_quarter",
		"counts": {"built": 0, "bridges": 0, "collected": 0, "removed": 0, "demolished": 0},
		"quests": [],
		"goals": [],
		"open": [],
		"unlocked": [],
		"bridges": [],
		"buildings": [],
		"market": {},
	},
}


## Repairs a loaded save in place (see City.repair). A fresh save gets its starting coins here.
static func sanitize(d: Dictionary) -> void:
	if typeof(d.get("city")) != TYPE_DICTIONARY:
		d["city"] = (DEFAULTS["city"] as Dictionary).duplicate(true)
	City.new(GameData.db(), d["city"])
	# the blueprint's generic lists always contain what the city has opened and completed
	if typeof(d.get("unlocked_content_ids")) == TYPE_ARRAY:
		for id in (d["city"]["open"] as Array) + (d["city"]["unlocked"] as Array):
			if not (d["unlocked_content_ids"] as Array).has(id):
				(d["unlocked_content_ids"] as Array).append(id)
	if typeof(d.get("completed_level_ids")) == TYPE_ARRAY:
		for id in (d["city"]["goals"] as Array) + (d["city"]["quests"] as Array):
			if not (d["completed_level_ids"] as Array).has(id):
				(d["completed_level_ids"] as Array).append(id)


## The rules bound to this save.
static func city(d: Dictionary) -> City:
	return City.new(GameData.db(), d["city"])


## True once the player has done anything at all (the home button says CONTINUE).
static func has_played(d: Dictionary) -> bool:
	return int(d["city"]["counts"]["built"]) > 0 or bool(d.get("tutorial_complete", false))


## Today, as a whole number of days (the daily gift), from the game's clock.
static func day_of(seconds: float) -> int:
	return int(floor(seconds / 86400.0))
