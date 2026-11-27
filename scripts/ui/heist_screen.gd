extends Screen
## A heist. PLAN: drag from the end of the route (the thief at first) square
## by square to draw it - walls refuse (T01); drag back over it to take steps
## off; WAIT adds a pause; the timeline slider shows where every guard and
## camera will be on any tick, with the thief's planned spot (a red ring if
## they'd see it there). PLAY: the thief follows the route one tick at a time;
## a "!" when seen for one tick; seen twice in a row, the alarm - back to
## planning, route kept (T04). Escaping with the treasure gives the stars.

var book: HeistBook
var hid: String = ""
var lv: Dictionary
var map: HeistMap
var run: HeistRun
var plan: Dictionary
var mode: String = "plan"
var tutorial: bool = false
var _run_no: int = 0          # each PLAY gets a number, so a late wait never acts on a newer run
var frames: Array[Dictionary] = []
var frame_i: int = 0
var _tick_t: float = 0.0
var preview_t: int = 0
var smoke_mode: bool = false
var caught_tile: Vector2i = Vector2i(-1, -1)
var hint_until: float = 0.0
var _t: float = 0.0
var _flash: float = 0.0
var _leaving: bool = false
var _done: bool = false
var _board: Board
var _status: Label
var _info: Label
var _slider: HSlider
var _tick_l: Label
var _undo: KitButton
var _wait: KitButton
var _smoke: KitButton
var _play: KitButton
var _hint: KitButton
var _clear: KitButton
var _coach: Coach
var _coach_wait: float = 0.0


class Board extends Control:
	var screen: Variant
	var _drawing: bool = false
	var _press_tile: Vector2i

	func _init(p: Variant) -> void:
		screen = p
		mouse_filter = Control.MOUSE_FILTER_STOP
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(0, 260)
		clip_contents = true  # the outer wall ring shows only as a rim, so the squares can be bigger

	func geometry() -> Array:
		var m: HeistMap = screen.map
		var cell := floorf(minf(size.x / (m.w - 2 + 0.6), size.y / (m.h - 2 + 0.6)))
		var origin := ((size - Vector2(m.w, m.h) * cell) * 0.5).floor()
		return [origin, cell]

	func tile_at(local: Vector2) -> Vector2i:
		var g := geometry()
		var p: Vector2 = (local - g[0]) / float(g[1])
		return Vector2i(floori(p.x), floori(p.y))

	func tile_center(p: Vector2i) -> Vector2:
		var g := geometry()
		return get_global_rect().position + HeistArt.center(g[0], g[1], Vector2(p))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var tile := tile_at((event as InputEventMouseButton).position)
			if (event as InputEventMouseButton).pressed:
				_press_tile = tile
				_drawing = screen.press_tile(tile)
			else:
				if not _drawing and tile == _press_tile:
					screen.tap_tile(tile)
				_drawing = false
			accept_event()
		elif event is InputEventMouseMotion and _drawing:
			screen.drag_tile(tile_at((event as InputEventMouseMotion).position))
			accept_event()

	func _draw() -> void:
		screen.draw_board(self)


func _enter() -> void:
	book = Progress.book(Save.data)
	hid = str(screen_args.get("heist", ""))
	if book.heist(hid).is_empty() or not book.unlocked(hid):
		hid = str(book.heists()[0]["id"])
	lv = book.heist(hid)
	map = book.map(hid)
	run = HeistRun.new(map)
	plan = book.plan(hid)
	Save.flush()
	tutorial = not bool(Save.data["tutorial_complete"]) and book.index_of(hid) == 0
	App.set_state("TUTORIAL" if tutorial else "PLAYING")
	Audio.play_music("theme")
	var safe := UI.safe_area(10.0, 640.0)
	add_child(safe)
	var col := UI.vbox(6)
	safe.add_child(col)
	var top := UI.hbox(8)
	col.add_child(top)
	var pause := UI.icon_button("pause", 56.0, "secondary")
	pause.name = "PauseButton"
	pause.pressed.connect(func() -> void: App.pause())
	top.add_child(pause)
	var title := UI.fit(UI.title("%d. %s" % [book.index_of(hid) + 1, str(lv["name"])], 24, Pal.INK))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_hint = UI.icon_button("eye", 56.0, "secondary")
	_hint.name = "HintButton"
	_hint.tooltip_text = "Hint"
	_hint.pressed.connect(show_hint)
	top.add_child(_hint)
	_clear = UI.icon_button("trash", 56.0, "secondary")
	_clear.name = "ClearButton"
	_clear.pressed.connect(clear_route)
	top.add_child(_clear)
	_info = UI.label("", 16, Pal.INK_SOFT, true)
	_info.name = "InfoLine"
	col.add_child(_info)
	_status = UI.body("", 16, Pal.MINT)
	_status.name = "StatusLine"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.custom_minimum_size.y = 52
	col.add_child(_status)
	_board = Board.new(self)
	_board.name = "Board"
	col.add_child(_board)
	var srow := UI.hbox(8)
	col.add_child(srow)
	_tick_l = UI.label("Tick 0", 16, Pal.INK, true)
	_tick_l.custom_minimum_size.x = 76
	srow.add_child(_tick_l)
	_slider = HSlider.new()
	_slider.name = "TimelineSlider"
	_slider.min_value = 0
	_slider.step = 1
	_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider.custom_minimum_size.y = 48
	_slider.value_changed.connect(func(v: float) -> void:
		preview_t = int(v)
		_board.queue_redraw())
	srow.add_child(_slider)
	var bar := UI.hbox(8)
	col.add_child(bar)
	_undo = UI.icon_button("undo", 64.0, "secondary")
	_undo.name = "UndoButton"
	_undo.tooltip_text = "Undo"
	_undo.pressed.connect(undo)
	bar.add_child(_undo)
	_wait = UI.button("Wait", "secondary")
	_wait.name = "WaitButton"
	_wait.custom_minimum_size = Vector2(96, 64)
	_wait.pressed.connect(func() -> void: add_step("W"))
	bar.add_child(_wait)
	_smoke = UI.icon_button("star", 64.0, "secondary")
	_smoke.name = "SmokeButton"
	_smoke.tooltip_text = "Smoke bomb"
	_smoke.visible = map.smoke > 0
	_smoke.pressed.connect(toggle_smoke)
	bar.add_child(_smoke)
	_play = UI.button("PLAY", "primary")
	_play.name = "PlayButton"
	_play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play.custom_minimum_size.y = 64
	_play.pressed.connect(play)
	bar.add_child(_play)
	_coach = Coach.new()
	_coach.max_width = 250.0
	_coach.font_size = 18.0
	_coach.bubble_color = Pal.MINT
	_coach.text_color = Pal.INK_DARK
	add_child(_coach)
	_say_default()
	_refresh()


# ---- planning -----------------------------------------------------------------------------------------------

func route() -> String:
	return str(plan["route"])


func tiles() -> Array[Vector2i]:
	return run.tiles(route())


func end_tile() -> Vector2i:
	var ts := tiles()
	return ts[ts.size() - 1]


func _busy() -> bool:
	return mode != "plan" or _done or _leaving or App.modal_count() > 0 or App.is_paused()


## A press on the board: start drawing from the end of the route, or (smoke mode) place the smoke.
func press_tile(tile: Vector2i) -> bool:
	if _busy():
		return false
	if smoke_mode:
		return false
	return tile == end_tile()


func tap_tile(tile: Vector2i) -> void:
	if _busy():
		return
	if smoke_mode:
		place_smoke(tile)
		return
	drag_tile(tile)


## Extends the route onto a neighbouring square, or takes the last step back.
func drag_tile(tile: Vector2i) -> void:
	if _busy():
		return
	var ts := tiles()
	var last := ts[ts.size() - 1]
	if tile == last:
		return
	# back over the route: take the last step off
	if ts.size() >= 2 and tile == ts[ts.size() - 2] and route().length() > 0 and route()[route().length() - 1] != "W":
		undo()
		return
	var d := tile - last
	if absi(d.x) + absi(d.y) != 1:
		return
	var dir := "R" if d.x > 0 else ("L" if d.x < 0 else ("D" if d.y > 0 else "U"))
	if map.is_wall(tile):
		_say("That's a wall - routes go round them.")
		Audio.play("boop", -8.0)
		return
	add_step(dir)


func add_step(a: String) -> void:
	if _busy():
		return
	if route().length() >= map.max_ticks:
		_say("That's as long as a plan can be (%d ticks)." % map.max_ticks)
		Audio.play("boop", -8.0)
		return
	if not run.valid(route() + a):
		return
	plan["route"] = route() + a
	caught_tile = Vector2i(-1, -1)
	Audio.play("draw" if a != "W" else "tick", -10.0)
	_save_plan()
	preview_t = route().length()
	_refresh()


func undo() -> void:
	if _busy() or route() == "":
		return
	plan["route"] = route().substr(0, route().length() - 1)
	if int(plan["smoke_at"]) > route().length():
		plan["smoke_at"] = -1
	Audio.play("back", -10.0)
	_save_plan()
	preview_t = route().length()
	_refresh()


func clear_route() -> void:
	if _busy() or route() == "":
		return
	plan["route"] = ""
	plan["smoke_at"] = -1
	caught_tile = Vector2i(-1, -1)
	Audio.play("swish", -6.0)
	_save_plan()
	preview_t = 0
	_say_default()
	_refresh()


func toggle_smoke() -> void:
	if _busy() or map.smoke <= 0:
		return
	if int(plan["smoke_at"]) >= 1:
		plan["smoke_at"] = -1
		smoke_mode = false
		_say("Smoke bomb taken back.")
		_save_plan()
	else:
		smoke_mode = not smoke_mode
		_say("Tap a square on your route: the smoke goes off when the thief gets there." if smoke_mode else "")
	_refresh()


func place_smoke(tile: Vector2i) -> void:
	var ts := tiles()
	for i in range(1, ts.size()):
		if ts[i] == tile:
			plan["smoke_at"] = i
			smoke_mode = false
			Audio.play("puff", -6.0)
			_say("Smoke goes off on tick %d, for five ticks." % i)
			_save_plan()
			_refresh()
			return
	_say("Put the smoke on a square of your route.")


func show_hint() -> void:
	if _busy():
		return
	plan["hint"] = true
	hint_until = _t + 6.0
	_save_plan()
	_say("The dotted line is a safe route. (Using the hint means no third star.)")
	_refresh()


func _save_plan() -> void:
	Save.flush()


# ---- playing -----------------------------------------------------------------------------------------------

func play() -> void:
	if _busy():
		return
	if route() == "":
		_say("Draw a route first: drag from the thief.")
		Audio.play("boop", -8.0)
		return
	frames = run.play(route(), int(plan["smoke_at"]))
	_run_no += 1
	frame_i = 0
	_tick_t = 0.0
	mode = "play"
	smoke_mode = false
	App.set_state("TUTORIAL" if tutorial else "PLAYING")
	Audio.play("go", -4.0)
	_say("Sneaking...")
	_refresh()


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta * 2.0)
	if mode == "play":
		_tick_t += delta
		var secs := float(GameData.db()["tuning"]["tick_secs"])
		if _tick_t >= secs:
			_tick_t -= secs
			_advance()
	if hint_until > 0.0 and _t > hint_until:
		hint_until = 0.0
	_coach_wait -= delta
	if _coach_wait <= 0.0:
		_coach_wait = 0.3
		_update_coach()
	_board.queue_redraw()


func _advance() -> void:
	if frame_i >= frames.size() - 1:
		return
	frame_i += 1
	var f: Dictionary = frames[frame_i]
	_tick_l.text = "Tick %d" % int(f["t"])
	if bool(f["moved"]):
		Audio.play("step", -12.0)
	if bool(f["warn"]):
		Audio.play("warn", -4.0)
		App.haptic(20)
	if bool(f["alarm"]):
		_alarm(f)
	elif bool(f["won"]):
		_escaped(f)
	elif bool(f["ended"]):
		_stopped()


func _alarm(f: Dictionary) -> void:
	mode = "caught"
	App.set_state("RESULTS")  # the alarm / redo step, then back to planning
	_flash = 1.0
	Audio.play("alarm")
	App.haptic(60)
	caught_tile = f["thief"]
	book.alarm(hid)
	Save.flush()
	_say("Spotted! The guard walked right into you." if str(f["reason"]) == "bumped" else ("Spotted by a guard for two ticks!" if str(f["reason"]) == "guard" else "Spotted by a camera for two ticks! Stand still and cameras won't notice you."))
	var mine := _run_no
	await get_tree().create_timer(0.4 if App.reduced_motion() else 1.3).timeout
	if is_inside_tree() and mode == "caught" and mine == _run_no:
		replan()
		_say("Try another route - the ! marks where you were caught.")


func _stopped() -> void:
	mode = "caught"
	App.set_state("RESULTS")
	# read the result now: "Back to planning" (from pause) may clear the frames while we wait
	var have := bool(frames[frames.size() - 1]["have"]) if not frames.is_empty() else false
	var mine := _run_no
	await get_tree().create_timer(0.6).timeout
	if is_inside_tree() and mode == "caught" and mine == _run_no:
		replan()
		_say("Your route stops before the exit - keep drawing." if have else "Your route stops before the treasure - keep drawing.")


## Back to planning (the route is kept).
func replan() -> void:
	if _done or _leaving:
		return
	mode = "plan"
	frames.clear()
	frame_i = 0
	preview_t = route().length()
	App.set_state("TUTORIAL" if tutorial else "PLAYING")
	_refresh()


func _escaped(f: Dictionary) -> void:
	_done = true
	var res := book.record(hid, (f["coins"] as Array).size())
	if tutorial:
		Save.data["tutorial_complete"] = true
	Save.flush()
	App.set_state("RESULTS")
	Audio.play("escape")
	await get_tree().create_timer(0.2 if App.reduced_motion() else 0.7).timeout
	if not is_inside_tree():
		return
	var m := KitModal.new("Got away!", false, 370.0)
	m.name = "EscapeModal"
	var row := Stars.new(int(res["stars"]))
	row.name = "Stars"
	m.add(row)
	var lines: PackedStringArray = ["You took the %s!" % str(lv["trophy"])]
	lines.append("Every coin, too." if bool(res["loot"]) else "Coins left behind: %d." % (map.coins.size() - (f["coins"] as Array).size()))
	lines.append("Clean job: within %d tries." % book.clean_attempts() if bool(res["clean"]) else ("The hint was used." if bool(plan.get("hint", false)) else "Took more than %d tries." % book.clean_attempts()))
	var l := UI.body("\n".join(lines), 18, Pal.INK)
	l.name = "EscapeLine"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.add(l)
	if not bool(res["first"]) and int(res["best"]) > int(res["stars"]):
		m.add(UI.label("Your best is still %d stars." % int(res["best"]), 17, Pal.INK_SOFT, true))
	var next := book.next_id(hid)
	if next != "":
		m.add_button("Next heist", "primary", "next", Callable(), "play")
	m.add_button("Plan it again", "secondary", "again", Callable(), "undo")
	m.add_button("Heist map", "ghost", "map", Callable(), "grid")
	App.push_modal(m)
	var choice: String = await m.closed
	if not is_inside_tree():
		return
	_leaving = true
	match choice:
		"next":
			App.go("heist", {"heist": next}, true)
		"again":
			App.go("heist", {"heist": hid}, true)
		_:
			App.go("map", {})


class Stars extends Control:
	var n: int

	func _init(p: int) -> void:
		n = p
		custom_minimum_size = Vector2(200, 62)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in 3:
			var c := Vector2(size.x * 0.5 + (i - 1) * 56.0, size.y * 0.5)
			if i < n:
				Draw.star(self, c, 24.0, Pal.GOLD_DEEP)
				Draw.star(self, c, 19.0, Pal.GOLD)
			else:
				Draw.star(self, c, 24.0, Color(1, 1, 1, 0.16))


func leave_to_map() -> void:
	if _leaving:
		return
	_leaving = true
	Save.flush()
	App.go("map", {})


func on_back() -> bool:
	App.pause()
	return true


# ---- view --------------------------------------------------------------------------------------------------

func _say(text: String) -> void:
	if _status != null:
		_status.text = text


func _say_default() -> void:
	_say("Drag from the thief to draw a route: grab the treasure, then out the exit." if route() == "" else "Drag the timeline to check every tick, then PLAY.")


func _refresh() -> void:
	if _info == null:
		return
	var n := route().length()
	var hint_after := int(GameData.db()["tuning"]["hint_after"])
	_info.text = "Route %d tick%s   ·   tries %d   ·   %s" % [n, "" if n == 1 else "s", int(plan["attempts"]), ("best %d star%s" % [book.stars(hid), "" if book.stars(hid) == 1 else "s"]) if book.done(hid) else "%d coin%s to find" % [map.coins.size(), "" if map.coins.size() == 1 else "s"]]
	var planning := mode == "plan" and not _done
	_undo.disabled = not planning or n == 0
	_wait.disabled = not planning or n >= map.max_ticks
	_play.disabled = not planning or n == 0
	_clear.disabled = not planning or n == 0
	_smoke.disabled = not planning
	_smoke.set_kind("primary" if smoke_mode or int(plan["smoke_at"]) >= 1 else "secondary")
	_hint.visible = int(plan["attempts"]) >= hint_after and not lv.get("solution", {}).is_empty()
	_slider.max_value = maxi(n, map.period())
	_slider.editable = planning
	if planning:
		_slider.set_value_no_signal(clampi(preview_t, 0, int(_slider.max_value)))
	_tick_l.text = "Tick %d" % (preview_t if planning else int(frames[frame_i]["t"]) if not frames.is_empty() else 0)
	_board.queue_redraw()


func _update_coach() -> void:
	if _coach == null or not is_inside_tree():
		return
	if not tutorial or mode != "plan" or _done or App.modal_count() > 0 or _board.size.y < 10.0:
		_coach.hide_hint()
		return
	_coach.gap = 70.0
	var r := run.result(route())
	if not bool(r["have"]):
		_coach.path_to = _board.tile_center(map.treasure)
		_coach.show_hint("Drag from the thief to the treasure", _board.tile_center(end_tile()), "path", "below")
	elif end_tile() != map.exit:
		_coach.path_to = _board.tile_center(map.exit)
		_coach.show_hint("Now on to the exit", _board.tile_center(end_tile()), "path", "below")
	else:
		_coach.gap = 50.0
		_coach.show_hint("Press PLAY to sneak", _play.get_global_rect().get_center(), "tap", "above")


func draw_board(ci: Control) -> void:
	if map == null:
		return
	var g: Array = ci.call("geometry")
	var origin: Vector2 = g[0]
	var cell: float = g[1]
	HeistArt.board(ci, map, origin, cell)
	var calm := App.reduced_motion()
	var playing := mode != "plan" and not frames.is_empty()
	var f: Dictionary = frames[frame_i] if playing else {}
	var pf: Dictionary = frames[maxi(0, frame_i - 1)] if playing else {}
	var t := int(f["t"]) if playing else preview_t
	var secs := float(GameData.db()["tuning"]["tick_secs"])
	var k := 1.0 if calm or not playing else clampf(_tick_t / (secs * 0.6), 0.0, 1.0)
	# loot still on the floor
	var have := bool(f.get("have", false))
	var got: Array = f.get("coins", [])
	var ts := tiles()
	if not playing:
		# in planning, show what the plan will have picked up by the preview tick
		var upto := ts.slice(0, mini(preview_t, ts.size() - 1) + 1)
		have = upto.has(map.treasure)
		got = map.coins.filter(func(c: Vector2i) -> bool: return upto.has(c))
	if not have:
		HeistArt.treasure(ci, HeistArt.center(origin, cell, Vector2(map.treasure)), cell, _t)
	for c in map.coins:
		if not got.has(c):
			HeistArt.coin(ci, HeistArt.center(origin, cell, Vector2(c)), cell)
	# smoke
	var smoke: Dictionary = f.get("smoke", {}) if playing else _preview_smoke(t)
	# cones and patrol paths
	var obs: Array = f["obs"] if playing else map.observers(t)
	var seen_ids := {}
	for o in f.get("seen_by", []):
		seen_ids["%s%d" % [o["kind"], o["index"]]] = true
	if not playing:
		for gd in map.guards:
			var pts := PackedVector2Array()
			for p in gd["path"]:
				pts.append(HeistArt.center(origin, cell, Vector2(p)))
			if str(gd["mode"]) == "loop" and pts.size() > 2:
				pts.append(pts[0])
			for i in pts.size() - 1:
				Draw.dashed_line(ci, pts[i], pts[i + 1], Draw.alpha(Pal.DANGER, 0.5), 2.0, cell * 0.14, cell * 0.12)
	for o in obs:
		HeistArt.cone(ci, map.cone(o, smoke), origin, cell, str(o["kind"]) == "camera", seen_ids.has("%s%d" % [o["kind"], o["index"]]))
	if not smoke.is_empty():
		HeistArt.smoke(ci, smoke, origin, cell, _t, calm)
	# the plan
	if hint_until > _t and not lv.get("solution", {}).is_empty():
		var sol: Dictionary = lv["solution"]
		HeistArt.route(ci, run.tiles(str(sol["route"])), str(sol["route"]), origin, cell, Pal.GOLD, true)
	HeistArt.route(ci, ts, route(), origin, cell, Pal.ROUTE, playing)
	var sa := int(plan["smoke_at"])
	if sa >= 1 and sa < ts.size():
		var sc := HeistArt.center(origin, cell, Vector2(ts[sa]))
		ci.draw_circle(sc, cell * 0.2, Color(0.85, 0.88, 0.92))
		ci.draw_circle(sc + Vector2(-cell * 0.1, -cell * 0.05), cell * 0.12, Color(0.95, 0.96, 0.98))
	if caught_tile.x >= 0 and not playing:
		HeistArt.bubble(ci, HeistArt.center(origin, cell, Vector2(caught_tile)) + Vector2(0, -cell * 0.3), cell)
	# guards and cameras
	var pobs: Array = pf.get("obs", obs) if playing else obs
	for i in obs.size():
		var o: Dictionary = obs[i]
		var warn := seen_ids.has("%s%d" % [o["kind"], o["index"]])
		if str(o["kind"]) == "guard":
			var a: Vector2 = Vector2(pobs[i]["pos"]) if i < pobs.size() else Vector2(o["pos"])
			HeistArt.guard(ci, HeistArt.center(origin, cell, a.lerp(Vector2(o["pos"]), k)), cell, o["facing"], warn)
		else:
			HeistArt.camera(ci, HeistArt.center(origin, cell, Vector2(o["pos"])), cell, o["facing"], warn)
	# the thief
	if playing:
		var a: Vector2 = Vector2(pf["thief"])
		var boxed := int(f["t"]) > 0 and not bool(f["moved"]) and not bool(f["won"])
		HeistArt.thief(ci, HeistArt.center(origin, cell, a.lerp(Vector2(f["thief"]), k)), cell, boxed and k >= 1.0, have, _t)
		if bool(f["warn"]) or bool(f["alarm"]):
			HeistArt.bubble(ci, HeistArt.center(origin, cell, Vector2(f["thief"])) + Vector2(-cell * 0.3, -cell * 0.45), cell)
	else:
		var i := mini(preview_t, ts.size() - 1)
		var pos: Vector2i = ts[i]
		var moved := i > 0 and ts[i] != ts[i - 1]
		var still := i > 0 and not moved
		HeistArt.thief(ci, HeistArt.center(origin, cell, Vector2(pos)), cell, still, have, _t)
		# would they see the thief here, on this tick?
		var danger := false
		for o in obs:
			if str(o["kind"]) == "camera" and not moved:
				continue
			if map.cone(o, smoke).has(pos):
				danger = true
		if danger and i > 0:
			Draw.ring(ci, HeistArt.center(origin, cell, Vector2(pos)), cell * 0.42, Pal.DANGER, 3.0)
	if _flash > 0.0 and not calm:
		ci.draw_rect(Rect2(Vector2.ZERO, ci.size), Draw.alpha(Pal.DANGER, 0.25 * _flash))


func _preview_smoke(t: int) -> Dictionary:
	var sa := int(plan["smoke_at"])
	var ts := tiles()
	if map.smoke <= 0 or sa < 1 or sa >= ts.size() or t < sa or t > sa + HeistRun.SMOKE_TICKS - 1:
		return {}
	return map.smoke_around(ts[sa])
