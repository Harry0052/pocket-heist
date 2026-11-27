extends TestCase
## Boots the real main scene headless and walks the whole flow: BOOT -> HOME
## -> PLAY (the first heist, guided: TUTORIAL) -> a route planned (saved at
## once) -> PLAY -> the getaway card (stars saved, the next heist opens) ->
## the next heist -> the plain walk, caught (back to planning, route kept,
## one try counted) -> the app closed and reopened (the plan is still there)
## -> pause -> the reference route -> the heist map -> the hideout ->
## settings -> reset progress.

var _main: Node


func _wait(cond: Callable, max_frames: int = 1800) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await tree.process_frame
	return bool(cond.call())


func _button(node_name: String) -> BaseButton:
	for n in tree.root.find_children(node_name, "BaseButton", true, false):
		if (n as BaseButton).is_visible_in_tree():
			return n
	return null


func _press(node_name: String) -> bool:
	var b := _button(node_name)
	if b == null or b.disabled:
		return false
	b.pressed.emit()
	await tree.process_frame
	return true


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.path_override, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


func _boot() -> void:
	App.reset_for_tests()
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	add(_main)


func _close_app() -> void:
	Save.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_main.queue_free()
	await tree.process_frame
	await tree.process_frame
	App.reset_for_tests()


func _on(screen: String) -> bool:
	return await _wait(func() -> bool: return App.screen_name == screen and not App.transitioning)


func _modal(n: String) -> bool:
	return await _wait(func() -> bool: return App.modal_count() > 0 and App.top_modal().name == n)


func _scr() -> Node:
	return App.current


func _enter_route(moves: String) -> void:
	for ch in moves:
		_scr().call("add_step", ch)


func test_full_screen_flow_and_state_machine() -> void:
	Save.path_override = temp_path("flow")
	App.clock.synthetic = true
	App.clock.reset()
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "boots to HOME")
	ok(App.state_log.has("BOOT>HOME"), "BOOT>HOME transition recorded")
	ok(await _press("PlayButton"), "PLAY")
	ok(await _on("heist"), "the first heist straight away")
	eq(str(_scr().get("hid")), "practice", "Practice Run")
	eq(App.state, "TUTORIAL", "the first heist is guided")
	var bk := Progress.book(Save.data)
	var sol := str(bk.heist("practice")["solution"]["route"])
	_enter_route(sol)
	eq(str(_scr().call("route")), sol, "a route planned")
	eq(str(_disk()["heist"]["plans"]["practice"]["route"]), sol, "saved at once")
	ok(await _press("PlayButton"), "PLAY")
	eq(str(_scr().get("mode")), "play", "sneaking")
	ok(await _wait(func() -> bool: return App.modal_count() > 0 and App.top_modal().name == "EscapeModal", 3000), "got away")
	eq(App.state, "RESULTS", "RESULTS")
	bk = Progress.book(Save.data)
	eq(bk.stars("practice"), 3, "three stars")
	eq(int(_disk()["heist"]["done"]["practice"]["stars"]), 3, "saved")
	ok(bool(Save.data["tutorial_complete"]), "the guide is done")
	ok(bk.unlocked("camera_sweep"), "the next heist opens")
	ok(await _press("NextButton"), "Next heist")
	ok(await _wait(func() -> bool: return App.screen_name == "heist" and not App.transitioning and str(_scr().get("hid")) == "camera_sweep"), "Camera Sweep")

	# ---- caught: back to planning, the route kept
	var map: HeistMap = _scr().get("map")
	var walk := HeistSolver.plain_walk(map)
	_enter_route(walk)
	ok(await _press("PlayButton"), "PLAY the plain walk")
	ok(await _wait(func() -> bool: return str(_scr().get("mode")) == "caught", 3000), "spotted")
	eq(App.state, "RESULTS", "the alarm is the RESULTS step (alarm / redo)")
	ok(await _wait(func() -> bool: return str(_scr().get("mode")) == "plan", 3000), "back to planning")
	eq(str(_scr().call("route")), walk, "the route is kept")
	eq(int(Progress.book(Save.data).plan("camera_sweep")["attempts"]), 1, "one try counted")
	eq(App.state, "PLAYING", "and planning again is PLAYING")

	# ---- closed and reopened
	await _close_app()
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "reopened")
	ok(await _press("PlayButton"), "CONTINUE")
	ok(await _on("map"), "the heist map")
	ok(await _press("Heist2Button"), "heist 2")
	ok(await _on("heist"), "the heist")
	eq(str(_scr().call("route")), walk, "the plan is still there")
	eq(int(_scr().get("plan")["attempts"]), 1, "and the try count")

	# ---- regression (found by the soak): a route that stops short, then "Back to planning" while it waits
	ok(await _press("ClearButton"), "clear")
	_scr().call("add_step", "U")
	ok(await _press("PlayButton"), "PLAY a one-step route that stops short")
	ok(await _wait(func() -> bool: return str(_scr().get("mode")) == "caught", 3000), "it stops short")
	eq(bool((_scr().get("frames") as Array)[-1]["ended"]), true, "because the route ended, not an alarm")
	# back to planning during the wait, then PLAY again at once: the old wait ends while the new run has stopped too
	_scr().call("replan")
	ok(await _press("PlayButton"), "PLAY again straight away")
	for i in 240:
		await tree.process_frame
	eq(str(_scr().get("mode")), "plan", "the overlapping waits leave the heist working")
	eq(str(_scr().call("route")), "U", "with the route as it was")

	# ---- pause
	App.pause()
	eq(App.state, "PAUSED", "paused")
	ok(tree.paused, "the scene tree is frozen")
	App.resume()
	ok(await _wait(func() -> bool: return App.state == "PLAYING"), "resumed")

	# ---- the reference route
	ok(await _press("ClearButton"), "clear")
	eq(str(_scr().call("route")), "", "cleared")
	_enter_route(str(Progress.book(Save.data).heist("camera_sweep")["solution"]["route"]))
	ok(await _press("PlayButton"), "PLAY")
	ok(await _wait(func() -> bool: return App.modal_count() > 0 and App.top_modal().name == "EscapeModal", 3000), "away")
	eq(Progress.book(Save.data).stars("camera_sweep"), 3, "three stars (two tries, no hint)")
	ok(await _press("MapButton"), "the heist map")
	ok(await _on("map"), "map")
	ok((tree.root.find_children("HeistCount", "Label", true, false)[0] as Label).text.begins_with("2 of 12"), "two of twelve heists")
	ok(await _press("HideoutButton"), "the hideout")
	ok(await _on("hideout"), "the hideout")

	# ---- settings
	App.go("home", {})
	ok(await _on("home"), "home")
	ok(await _press("SettingsButton"), "the gear")
	ok(await _modal("SettingsModal"), "the settings")

	# ---- reset progress
	Save.reset_progress()
	var b3 := Progress.book(Save.data)
	eq(b3.total_stars(), 0, "no stars after a reset")
	eq((b3.s["plans"] as Dictionary).size(), 0, "no plans")

	App.reset_for_tests()
	App.clock.synthetic = false
	App.clock.reset()
	Save.path_override = ""
