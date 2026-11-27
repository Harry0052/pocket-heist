extends Node
## Boot: load content and the save file, configure the UI kit, start the flow.

const HOW_TO_PLAY := "Plan first, then sneak. Draw a route from the thief by dragging square to square (or tap the square next to the end of your route). WAIT adds a pause where you are. Drag back over your route, or tap Undo, to take steps back. Walls can't be crossed.\n\nGuards walk the same patrol every time; their sight is the red cone. Cameras sweep the gold cone - but they only notice movement: stand still and the thief hides under a cardboard box. Drag the timeline under the board to see where everyone will be on any tick.\n\nPress PLAY: the thief follows your route one tick at a time. Seen for one tick, a ! warns you. Seen two ticks in a row, the alarm goes off and you're back to planning - your route is kept, nothing is lost.\n\nGrab the treasure and reach the exit. Stars: one for escaping, one for every coin too, one for doing it within three tries without the hint. Some heists give you a smoke bomb: tap Smoke, then a square on your route - for five ticks nobody can see into its cloud.\n\nEvery treasure goes on the wall of your cardboard hideout."


func _ready() -> void:
	GameData.load_all()
	Save.setup(Progress.DEFAULTS, Progress.SAVE_VERSION, Callable(), Progress.sanitize)
	var body: FontFile = load("res://assets/fonts/Nunito-Variable.ttf")
	var display: FontFile = load("res://assets/fonts/LilitaOne-Regular.ttf")
	UI.configure(Pal.ui(), UI.weight(body, 700), UI.weight(body, 800), display, 18.0)
	UI.text_scale = 1.15 if bool(Save.setting("large_text", false)) else 1.0
	App.start(self, {
		"screens": {
			"home": load("res://scenes/home.tscn"),
			"map": load("res://scenes/map.tscn"),
			"heist": load("res://scenes/heist.tscn"),
			"hideout": load("res://scenes/hideout.tscn"),
		},
		"first": "home",
		"bg": Pal.NAVY,
		"pause_modal": _pause_modal,
		"how_to_play": _how_to_play,
		"version": "Pocket Heist %s" % str(ProjectSettings.get_setting("application/config/version", "1.0.0")),
		"credits": "Pocket Heist\nGame design, heists, code, art and sound are original to this project.\n\nFonts: Nunito and Lilita One, used under the SIL Open Font License 1.1.",
	})


func _how_to_play() -> void:
	App.push_modal(Panels.text_modal("How to play", HOW_TO_PLAY))


## The pause menu: play on, back to planning, settings, or the map.
static func _pause_modal() -> KitModal:
	var m := KitModal.new("Paused", true, 340.0)
	m.add_button("Resume", "primary", "resume", Callable(), "play")
	if App.current != null and App.current.has_method("replan"):
		m.add_action("Back to planning", "secondary", func() -> void:
			m.close("replan")
			App.resume()
			App.current.call("replan"), "undo", "PauseReplan")
	m.add_action("Settings", "secondary", func() -> void: Panels.open_settings(), "gear")
	m.add_action("Heist map", "ghost", func() -> void:
		m.close("map")
		App.resume()
		if App.current != null and App.current.has_method("leave_to_map"):
			App.current.call("leave_to_map")
		else:
			App.go("map", {}), "grid", "PauseMap")
	return m
