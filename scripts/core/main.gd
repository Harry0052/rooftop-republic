extends Node
## Boot: load content and the save file, configure the UI kit, start the flow.

const HOW_TO_PLAY := "Build a city on the rooftops: the street below is no place to live.\n\nDrag a building from the bottom of the screen onto a free cell of a rooftop (or tap its card, then tap a cell). Only roofs with a route to the Commons, where the stairs come up, can be built on.\n\nTo reach another roof, drag from a roof with a route to the roof beside it: a bridge is built and the residents start using it. Wide gaps need steel cables.\n\nHouses are happy with a route to the Commons, a garden, water and somewhere to eat on their roof or one bridge away. Tap a house to see what it has.\n\nShops and cafes earn coins from every resident with a route. Tap them, and the street market on the Commons, to collect.\n\nComplete a district: every roof reached, enough houses, every building with a route and happy residents."


func _ready() -> void:
	GameData.load_all()
	Save.setup(Progress.DEFAULTS, Progress.SAVE_VERSION, Callable(), Progress.sanitize)
	var font: FontFile = load("res://assets/fonts/Outfit-Variable.ttf")
	UI.configure(Pal.ui(), UI.weight(font, 500), UI.weight(font, 700), UI.weight(font, 800), 18.0)
	UI.text_scale = 1.15 if bool(Save.setting("large_text", false)) else 1.0

	App.start(self, {
		"screens": {
			"home": load("res://scenes/home.tscn"),
			"city": load("res://scenes/city.tscn"),
		},
		"first": "home",
		"bg": Pal.CREAM,
		"pause_modal": _pause_modal,
		"how_to_play": _how_to_play,
		"version": "Rooftop Republic %s" % str(ProjectSettings.get_setting("application/config/version", "1.0.0")),
		"credits": "Rooftop Republic\nGame design, code, art and sound are original to this project.\n\nFont: Outfit, used under the SIL Open Font License 1.1.",
	})


func _how_to_play() -> void:
	App.push_modal(Panels.text_modal("How to play", HOW_TO_PLAY))


## The city's pause menu. Nothing is lost by leaving: the city is saved as it is.
func _pause_modal() -> KitModal:
	var m := KitModal.new("Paused", true, 340.0)
	m.add_button("Resume", "primary", "resume", Callable(), "play")
	m.add_action("Objectives", "secondary", func() -> void:
		App.resume()
		if App.current != null and App.current.has_method("_open_objectives"):
			App.current.call("_open_objectives"), "flag", "PauseObjectives")
	m.add_action("Settings", "secondary", func() -> void: Panels.open_settings(), "gear")
	m.add_action("Save & go home", "ghost", func() -> void:
		if App.current != null and App.current.has_method("leave_to_home"):
			App.current.call("leave_to_home")
		else:
			App.go("home", {}), "home", "PauseHome")
	return m
