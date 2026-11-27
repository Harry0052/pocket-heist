extends Bot
## Captures the store-listing screenshots at full device resolution (portrait).
##   tools/run_bot.sh bot_store_shots.gd store/screenshots 430x932
## (Helpers here must not be named _start or _finish: those belong to Bot.)

const SIZE := Vector2i(1290, 2796)


func _book() -> HeistBook:
	return Progress.book(Save.data)


func _scr() -> Node:
	return App.current


## Escapes every heist before this one (heists open in order).
func _open_up_to(hid: String) -> void:
	var b := _book()
	for h in b.heists():
		if str(h["id"]) == hid:
			break
		if not b.done(str(h["id"])):
			b.record(str(h["id"]), HeistMap.new(h).coins.size())
	Save.data["tutorial_complete"] = true
	Save.flush()


## Opens a heist with this plan drawn.
func _stage(hid: String, route: String, smoke_at: int = -1) -> void:
	_open_up_to(hid)
	var p := _book().plan(hid)
	p["route"] = route
	p["smoke_at"] = smoke_at
	Save.flush()
	App.go("heist", {"heist": hid}, true)
	await wait_screen("heist")
	await wait(0.8)


## Presses PLAY and waits until the run reaches `until` (a frame test).
func _play_until(until: Callable) -> void:
	_scr().call("play")
	for i in 900:
		var fs: Array = _scr().get("frames")
		var fi := int(_scr().get("frame_i"))
		if not fs.is_empty() and bool(until.call(fs[fi])):
			break
		await wait_frames(1)
	await wait(0.28)


func run() -> void:
	await wait_state("HOME")
	await wait(1.5)
	await shot_hires("01_pocket_heist", SIZE)
	var ng: Dictionary = _book().heist("night_guard")["solution"]
	await _stage("night_guard", str(ng["route"]).substr(0, 7))
	_scr().set("preview_t", 3)
	_scr().call("_refresh")
	await wait(0.4)
	await shot_hires("02_draw_your_route", SIZE)
	var ts: Dictionary = _book().heist("two_shifts")["solution"]
	await _stage("two_shifts", str(ts["route"]).substr(0, 8))
	_scr().set("preview_t", 6)
	_scr().call("_refresh")
	await wait(0.4)
	await shot_hires("03_check_every_tick", SIZE)
	var rr: Dictionary = _book().heist("round_and_round")["solution"]
	await _stage("round_and_round", str(rr["route"]))
	await _play_until(func(f: Dictionary) -> bool: return int(f["t"]) >= 7)
	await shot_hires("04_sneak_past_the_guards", SIZE)
	var tc: Dictionary = _book().heist("twin_cameras")["solution"]
	await _stage("twin_cameras", str(tc["route"]))
	await _play_until(func(f: Dictionary) -> bool: return int(f["t"]) > 0 and not bool(f["moved"]))
	await shot_hires("05_freeze_in_a_box", SIZE)
	var sm: Dictionary = _book().heist("smoke_screen")["solution"]
	await _stage("smoke_screen", str(sm["route"]), int(sm["smoke_at"]))
	await _play_until(func(f: Dictionary) -> bool: return int(f["t"]) >= int(sm["smoke_at"]) + 2)
	await shot_hires("06_smoke_bombs", SIZE)
	expect(await wait_for("EscapeModal", 15.0) != null, "the getaway")
	await wait(1.0)
	await shot_hires("07_grab_it_and_go", SIZE)
	_open_up_to("long_hall")
	App.go("map", {})
	await wait_screen("map")
	await wait(1.0)
	await shot_hires("08_twelve_heists", SIZE)
	App.go("hideout", {})
	await wait_screen("hideout")
	await wait(1.0)
	await shot_hires("09_your_trophy_wall", SIZE)
