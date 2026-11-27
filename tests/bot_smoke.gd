extends Bot
## Play-test bot: plays Pocket Heist with real touch - the first heist's route
## drawn with a finger square by square (a drag into a wall adds nothing: T01),
## the timeline dragged, PLAY, the getaway and its stars; then Camera Sweep:
## the plain walk (caught by the camera after two ticks: T04, back to
## planning with the route kept), cleared and replanned with the reference
## route, escaped; pause; the app sent to the background (the plan is on
## disk); the heist map, the hideout and the settings. Routes after the first
## are entered with the same planning calls a tap makes. On every screen,
## every piece of text is checked for size and contrast, every button for
## size, and nothing may lead out.
##   tools/run_bot.sh bot_smoke.gd <shots dir> 390x844

const MIN_PX := 16


func _book() -> HeistBook:
	return Progress.book(Save.data)


func _scr() -> Node:
	return App.current


func _center(tile: Vector2i) -> Vector2:
	return (find("Board") as Control).call("tile_center", tile)


## Draws a route with one finger: down on the thief, then through each square.
func _draw_route(moves: String) -> void:
	var map: HeistMap = _scr().get("map")
	var at: Vector2i = _scr().call("end_tile")
	touch_down(_center(at))
	await wait_frames(2)
	for ch in moves:
		var nxt: Vector2i = at + HeistMap.DIRS[ch] if ch != "W" else at
		if ch == "W":
			continue
		var a := _center(at)
		var b := _center(nxt)
		for k in 4:
			touch_move(a.lerp(b, (k + 1) / 4.0))
			await wait_frames(1)
		at = nxt
	touch_up(_center(at))
	await wait(0.2)


func _enter_route(moves: String) -> void:
	for ch in moves:
		_scr().call("add_step", ch)
	await wait_frames(2)


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.store.path, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


func _audit_text(where: String) -> void:
	var small: PackedStringArray = []
	var faint: PackedStringArray = []
	var outward: PackedStringArray = []
	for n in App.get_tree().root.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.modulate.a < 0.5 or c.get_global_rect().size.x < 1.0:
			continue
		var text := ""
		if c is Label:
			text = (c as Label).text
		elif c is Button:
			text = (c as Button).text
		if text.strip_edges().is_empty():
			continue
		for w in ["www", "http", "Rate", "Buy", "Shop", "Share", "Website", "More games"]:
			if text.contains(w):
				outward.append(text.left(24))
		var px := c.get_theme_font_size("font_size")
		var least := 13 if where in ["SettingsModal"] else MIN_PX
		if px < least:
			small.append("'%s' %d px" % [text.left(24), px])
		var fg := c.get_theme_color("font_color")
		var ratio := _contrast(fg, _background(c))
		var need := 3.0 if px >= 19 else 4.5
		if ratio < need:
			faint.append("'%s' %.1f:1" % [text.left(24), ratio])
	expect(small.is_empty(), "%s: no text smaller than %d px %s" % [where, MIN_PX, ", ".join(small)])
	expect(faint.is_empty(), "%s: every text has enough contrast %s" % [where, ", ".join(faint)])
	expect(outward.is_empty(), "%s: nothing leads outside the game %s" % [where, ", ".join(outward)])


func _audit_targets(where: String) -> void:
	var small: PackedStringArray = []
	var count := 0
	for n in App.get_tree().root.find_children("*Button", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		if c is BaseButton and (c as BaseButton).disabled:
			continue
		count += 1
		var sz := c.get_global_rect().size
		if sz.x < 47.5 or sz.y < 47.5:
			small.append("%s %dx%d" % [c.name, int(sz.x), int(sz.y)])
	expect(small.is_empty() and count > 0, "%s: every button is at least 48 px (%d checked) %s" % [where, count, ", ".join(small)])


func _background(c: Control) -> Color:
	var node: Node = c
	while node != null:
		if node is Button:
			var sb := (node as Button).get_theme_stylebox("normal")
			if sb is StyleBoxFlat and (sb as StyleBoxFlat).bg_color.a > 0.5:
				return (sb as StyleBoxFlat).bg_color
		if node is PanelContainer:
			var sb := (node as PanelContainer).get_theme_stylebox("panel")
			if sb is StyleBoxFlat and (sb as StyleBoxFlat).bg_color.a > 0.5:
				return (sb as StyleBoxFlat).bg_color
		node = node.get_parent()
	return Pal.NAVY


static func _lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * float(f.call(c.r)) + 0.7152 * float(f.call(c.g)) + 0.0722 * float(f.call(c.b))


static func _contrast(a: Color, b: Color) -> float:
	var la := _lum(a)
	var lb := _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _screen() -> void:
	audit_layout(48.0)
	var where := App.screen_name if App.modal_count() == 0 else str(App.top_modal().name)
	_audit_text(where)
	_audit_targets(where)


func run() -> void:
	step("cold start: home")
	await wait_state("HOME")
	await wait(0.8)
	_screen()
	await shot("home")

	step("the first heist: drawing a route")
	await tap_node("PlayButton")
	await wait_screen("heist")
	await wait(0.8)
	expect(App.state == "TUTORIAL", "the first heist is guided")
	_screen()
	await shot("plan_start")
	# a drag straight into the wall below the thief adds nothing (T01)
	var start: Vector2i = _scr().call("end_tile")
	touch_down(_center(start))
	await wait_frames(2)
	touch_move(_center(start) + Vector2(0, 60))
	await wait_frames(3)
	touch_up(_center(start) + Vector2(0, 60))
	await wait(0.2)
	expect(str(_scr().call("route")) == "", "a drag into a wall draws nothing (T01)")
	var sol: String = str(_book().heist("practice")["solution"]["route"])
	await _draw_route(sol)
	expect(str(_scr().call("route")) == sol, "the route drawn by finger, square by square (%s)" % str(_scr().call("route")))
	await shot("plan_drawn")
	var sl := find("TimelineSlider") as Control
	await tap(sl.get_global_rect().position + Vector2(sl.size.x * 0.3, sl.size.y * 0.5))
	await wait(0.2)
	expect(int(_scr().get("preview_t")) > 0 and int(_scr().get("preview_t")) < sol.length(), "the timeline previews a tick in the middle")
	await tap_node("PlayButton")
	await wait(0.3)
	expect(str(_scr().get("mode")) == "play", "PLAY: the thief sets off")
	await wait(1.4)
	await shot("sneaking")
	expect(await wait_for("EscapeModal", 12.0) != null, "got away")
	await wait(0.6)
	expect(_book().stars("practice") == 3, "three stars: escaped, every coin, first try")
	_screen()
	await shot("escaped")
	await tap_node("NextButton")
	await wait(0.8)

	step("Camera Sweep: caught, then planned again")
	expect(str(_scr().get("hid")) == "camera_sweep", "the next heist")
	var map: HeistMap = _scr().get("map")
	await _enter_route(HeistSolver.plain_walk(map))
	await tap_node("PlayButton")
	var caught := false
	for i in 300:
		if str(_scr().get("mode")) == "caught":
			caught = true
			break
		await wait_frames(2)
	expect(caught, "the plain walk is spotted (two ticks in sight: T04)")
	await wait(0.2)
	await shot("spotted")
	await wait(1.6)
	expect(str(_scr().get("mode")) == "plan", "back to planning")
	expect(str(_scr().call("route")) == HeistSolver.plain_walk(map), "with the route kept")
	expect(int(_scr().get("plan")["attempts"]) == 1, "one try counted")
	_screen()
	await shot("replan")
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await wait(0.2)
	expect(str(_disk()["heist"]["plans"]["camera_sweep"]["route"]) == HeistSolver.plain_walk(map), "the plan is on disk")
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await tap_node("PauseButton")
	expect(await wait_for("PauseModal") != null, "the pause menu")
	await wait(0.3)
	_screen()
	await tap_node("ResumeButton")
	await wait(0.4)
	await tap_node("ClearButton")
	await wait(0.2)
	expect(str(_scr().call("route")) == "", "the route cleared")
	var ref: Dictionary = _book().heist("camera_sweep")["solution"]
	await _enter_route(str(ref["route"]))
	await tap_node("PlayButton")
	expect(await wait_for("EscapeModal", 15.0) != null, "away with the reference route")
	await wait(0.4)
	expect(_book().done("camera_sweep"), "Camera Sweep done")
	await tap_node("MapButton")
	await wait_screen("map")
	await wait(0.6)
	_screen()
	await shot("map")

	step("the hideout")
	await tap_node("HideoutButton")
	await wait_screen("hideout")
	await wait(0.6)
	_screen()
	await shot("hideout")
	await tap_node("HomeButton")
	await wait_screen("home")
	await wait(0.4)

	step("the settings")
	await tap_node("SettingsButton")
	expect(await wait_for("SettingsModal") != null, "the settings")
	await wait(0.4)
	_screen()
	await shot("settings")
