extends SceneTree
## Balance report: the reference player plays the whole game, and the report
## says when each quest and district goal was reached, what was built, and how
## much waiting there was. Also plays in short visits with hours away between.
##   godot --headless --path . --script res://tools/city_report.gd
## Writes docs/city_report.txt.

const T0 := 1900000000.0

var _out: PackedStringArray = []


func _initialize() -> void:
	GameData.load_all()
	_say("Rooftop Republic balance report. Game time in minutes:seconds. The reference player (scripts/game/city_pilot.gd) checks every 2 seconds and does whatever it can afford. SHORT VISITS plays three minutes, then stays away three hours (two of which count), again and again.")
	_say("")
	var ok_all := true
	for label in ["STRAIGHT THROUGH", "SHORT VISITS"]:
		var c := City.new(GameData.db(), (Progress.DEFAULTS["city"] as Dictionary).duplicate(true))
		var now := T0
		c.advance(now)
		var waits := 0
		var actions := 0
		var visit := 0
		var finished := -1.0
		var visit_left := 180.0
		while visit < 40 and now - T0 < 200.0 * 3600.0 and finished < 0.0:
			var guard := 0
			while guard < 50:
				var a := CityPilot.next_action(c)
				if str(a["do"]) == "wait":
					break
				CityPilot.perform(c, a)
				actions += 1
				guard += 1
			for e in c.events:
				match str(e["type"]):
					"quest":
						_say("  %s  quest '%s' done (+%d coins%s)" % [_clock(now - T0), str(e["title"]), int(e["coins"]), _unl(e)])
					"district":
						_say("  %s  district %s complete (+%d coins%s)" % [_clock(now - T0), str(e["name"]), int(e["coins"]), _unl(e)])
			c.events.clear()
			if c.complete():
				finished = now - T0
				break
			waits += 1
			if label == "SHORT VISITS":
				visit_left -= 2.0
				if visit_left <= 0.0:
					visit += 1
					visit_left = 180.0
					now += 3.0 * 3600.0
					c.advance(now)
					continue
			now += 2.0
			c.advance(now)
		var st1 := c.stats("old_quarter")
		var st2 := c.stats("canal_heights")
		if finished >= 0.0:
			_say("%s: finished in %s%s; %d actions; built %d buildings and %d bridges; happiness %d / %d; coins left %d" % [label, _clock(finished), (" over %d visits" % (visit + 1)) if label == "SHORT VISITS" else "", actions, int(c.s["counts"]["built"]), int(c.s["counts"]["bridges"]), int(st1["happiness"]), int(st2["happiness"]), c.coins()])
		else:
			ok_all = false
			_say("%s: NOT FINISHED (%d visits)" % [label, visit + 1])
		_say("")
	_say("RESULT: %s" % ("the reference player finished in every style" if ok_all else "the game could not be finished"))
	var f := FileAccess.open("res://docs/city_report.txt", FileAccess.WRITE)
	f.store_string("\n".join(_out) + "\n")
	f.close()
	quit(0 if ok_all else 1)


func _unl(e: Dictionary) -> String:
	var u: Array = e.get("unlocked", [])
	return "" if u.is_empty() else ", opens " + ", ".join(u)


static func _clock(sec: float) -> String:
	return "%d:%02d" % [int(sec) / 60, int(sec) % 60]


func _say(line: String) -> void:
	_out.append(line)
	print(line)
