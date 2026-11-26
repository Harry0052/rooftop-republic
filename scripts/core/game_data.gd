class_name GameData
extends RefCounted
## Loads the authored JSON content: tuning, the districts and their roofs and
## links, the building catalog and the quests.

static var _db: Dictionary = {}


static func load_all() -> void:
	var districts := read_json("res://data/districts.json")
	var buildings := read_json("res://data/buildings.json")
	var quests := read_json("res://data/quests.json")
	_db = {
		"tuning": read_json("res://data/tuning.json"),
		"districts": districts.get("districts", []),
		"buildings": buildings.get("buildings", []),
		"quests": quests.get("quests", []),
	}


## Everything the rules need, as one dictionary (see City).
static func db() -> Dictionary:
	if _db.is_empty():
		load_all()
	return _db


static func tuning() -> Dictionary:
	return db()["tuning"]


static func read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("GameData: %s is missing or not a JSON object" % path)
		return {}
	return parsed
