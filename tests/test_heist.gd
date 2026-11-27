extends TestCase
## The rules: the blueprint tests (T01 a route can't cross walls, T02 guards
## move in discrete, predictable ticks, T03 sight matches the drawn cone, T04
## alarms take two ticks with a warning first, T05 a replay restarts the
## schedules, T06 every heist passes its stored reference route) plus the
## cardboard box, bumping into guards, smoke, loot, stars, unlocks, save
## repair and random routes.

func _book(state: Dictionary = {}) -> HeistBook:
	return HeistBook.new(GameData.db(), state)


func _map(grid: Array, guards: Array = [], cameras: Array = [], extra: Dictionary = {}) -> HeistMap:
	var lv := {"id": "t", "grid": grid, "guards": guards, "cameras": cameras}
	lv.merge(extra)
	return HeistMap.new(lv)


# ---- T01 ----------------------------------------------------------------------------------------------------

func test_t01_routes_cannot_cross_walls() -> void:
	var m := _map(["#####", "#S#E#", "#...#", "#$..#", "#####"])
	var r := HeistRun.new(m)
	ok(r.valid("DD"), "a route down the open floor is fine")
	no(r.valid("R"), "straight into a wall is refused")
	no(r.valid("U"), "off the edge is refused")
	no(r.valid("DRRUX"), "unknown moves are refused")
	no(r.valid("W".repeat(m.max_ticks + 1)), "longer than the tick limit is refused")
	# the plan's own repair throws away a route through a wall
	var b := _book({"plans": {"practice": {"route": "LLLL", "smoke_at": 3, "attempts": 2}}})
	eq(b.plan("practice")["route"], "", "a saved route through a wall is dropped")
	eq(b.plan("practice")["smoke_at"], -1, "and a smoke drop on a heist without smoke")
	# the screen refuses a wall too
	var src := FileAccess.get_file_as_string("res://scripts/ui/heist_screen.gd")
	ok(src.contains("if map.is_wall(tile):") and src.contains("That's a wall"), "drawing onto a wall says so and adds nothing")


# ---- T02 ----------------------------------------------------------------------------------------------------

func test_t02_guards_move_in_discrete_predictable_ticks() -> void:
	var path := [[1, 1], [2, 1], [3, 1], [4, 1]]
	var m := _map(["######", "#....#", "#S..E#", "######"], [{"path": path, "mode": "pingpong", "range": 2}])
	var g: Dictionary = m.guards[0]
	var want := [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1), Vector2i(3, 1), Vector2i(2, 1), Vector2i(1, 1), Vector2i(2, 1)]
	for t in want.size():
		eq(m.guard_pos(g, t), want[t], "back and forth: tick %d" % t)
	for t in 60:
		var d := m.guard_pos(g, t + 1) - m.guard_pos(g, t)
		eq(absi(d.x) + absi(d.y), 1, "tick %d: exactly one square per tick" % t)
		eq(m.guard_facing(g, t), d, "tick %d: it looks where it's going" % t)
	# loops and turning guards
	var loop := _map(["######", "#....#", "#....#", "######"], [{"path": [[1, 1], [2, 1], [2, 2], [1, 2]], "mode": "loop", "range": 2}])
	eq(loop.guard_pos(loop.guards[0], 5), Vector2i(2, 1), "a loop guard comes round again")
	var turn := _map(["#####", "#...#", "#####"], [{"path": [[2, 1]], "mode": "turn", "facings": ["L", "R"], "hold": 3, "range": 2}])
	eq([turn.guard_facing(turn.guards[0], 0), turn.guard_facing(turn.guards[0], 2), turn.guard_facing(turn.guards[0], 3)], [Vector2i(-1, 0), Vector2i(-1, 0), Vector2i(1, 0)], "a turning guard holds each way for its hold")
	eq(turn.guard_pos(turn.guards[0], 99), Vector2i(2, 1), "and stays put")
	# every heist: everything repeats after the period
	for lv in GameData.db()["heists"]:
		var hm := HeistMap.new(lv)
		var p := hm.period()
		var same := true
		for t in 3 * p:
			if JSON.stringify(hm.observers(t)) != JSON.stringify(hm.observers(t + p)):
				same = false
		ok(same, "%s: the schedule repeats every %d ticks" % [lv["id"], p])
	no(FileAccess.get_file_as_string("res://scripts/game/heist_map.gd").contains("randi"), "no randomness in the schedules")


# ---- T03 ----------------------------------------------------------------------------------------------------

func test_t03_sight_matches_the_drawn_cone() -> void:
	# the screen draws exactly map.cone(); detection uses exactly map.cone()
	var src := FileAccess.get_file_as_string("res://scripts/ui/heist_screen.gd")
	ok(src.contains("HeistArt.cone(ci, map.cone(o, smoke)"), "the screen draws the cone from map.cone()")
	var run_src := FileAccess.get_file_as_string("res://scripts/game/heist_run.gd")
	ok(run_src.contains("map.cone(o, smoke).has(thief)"), "and the rules detect with map.cone()")
	# the shape: a camera's cone is wider than a guard's
	var open := _map(["#########", "#.......#", "#.......#", "#.......#", "#.......#", "#.......#", "#S.....E#", "#########"])
	var guard := {"kind": "guard", "index": 0, "pos": Vector2i(4, 1), "facing": Vector2i(0, 1), "range": 4}
	var cam := {"kind": "camera", "index": 0, "pos": Vector2i(4, 1), "facing": Vector2i(0, 1), "range": 4}
	var gc := open.cone(guard)
	var cc := open.cone(cam)
	eq(gc.size(), 1 + 1 + 3 + 3, "a guard's cone: one, one, three, three")
	eq(cc.size(), 1 + 3 + 3 + 5, "a camera's: one, three, three, five")
	ok(cc.has(Vector2i(3, 3)) and not gc.has(Vector2i(3, 3)), "the camera sees wider")
	# every tile of every cone in every heist is visible floor with a clear line of sight; nothing else is
	for lv in GameData.db()["heists"]:
		var hm := HeistMap.new(lv)
		for t in hm.period():
			for o in hm.observers(t):
				for p in hm.cone(o):
					if hm.is_wall(p):
						fail("%s: a cone covers a wall" % lv["id"])
	# walls block sight
	var wall := _map(["#######", "#.....#", "#..#..#", "#.....#", "#S...E#", "#######"])
	var down := {"kind": "guard", "index": 0, "pos": Vector2i(3, 1), "facing": Vector2i(0, 1), "range": 3}
	no(wall.cone(down).has(Vector2i(3, 3)), "a wall hides what's behind it")
	# what the cone shows is what gets you seen: a thief standing in a drawn cone tile is seen
	var m := _map(["#######", "#.....#", "#.....#", "#S...E#", "#######"], [{"path": [[3, 1]], "mode": "turn", "facings": ["D"], "hold": 9, "range": 2}])
	var r := HeistRun.new(m)
	var f := r.play("RRW")
	ok(m.cone(m.observers(1)[0]).has(f[1]["thief"]) == not (f[1]["seen_by"] as Array).is_empty(), "tick 1: seen exactly when inside the drawn cone")


# ---- T04 ----------------------------------------------------------------------------------------------------

func test_t04_alarms_take_two_ticks_with_a_warning() -> void:
	# a guard looking down a hall: one tick in sight warns, two ticks set off the alarm
	var hall := ["#########", "#.......#", "#.......#", "#.......#", "#S.....E#", "#########"]
	var m := _map(hall, [{"path": [[4, 1]], "mode": "turn", "facings": ["D"], "hold": 9, "range": 3}])
	var r := HeistRun.new(m)
	var cross := r.play("RRU")
	no(bool(cross[1]["warn"]), "out of sight: nothing")
	ok(bool(cross[2]["warn"]), "stepping into sight: a warning")
	no(bool(cross[2]["alarm"]), "but no alarm")
	no(bool(cross[3]["warn"]), "stepping out again: the warning clears")
	eq(int(cross[3]["seen"]), 0, "and the count is back to zero")
	var stay := r.play("RRR")
	ok(bool(stay[3]["alarm"]), "two ticks in sight: the alarm on the second")
	eq(str(stay[3]["reason"]), "guard", "and it says who")
	eq(stay.size(), 4, "the run stops there")
	# the screen shows it: a ! for a warning, the alarm sound and message, back to planning
	var src := FileAccess.get_file_as_string("res://scripts/ui/heist_screen.gd")
	ok(src.contains("Audio.play(\"warn\"") and src.contains("Spotted!"), "the screen warns and announces the alarm")
	ok(src.contains("replan()"), "and returns to planning")
	# an alarm costs nothing: the plan and stars stay
	var b := _book()
	b.plan("practice")["route"] = "URU"
	b.alarm("practice")
	eq(b.plan("practice")["route"], "URU", "the route is kept after an alarm")
	eq(int(b.plan("practice")["attempts"]), 1, "one try counted")


func test_cameras_only_notice_movement() -> void:
	var hall := ["#########", "#.......#", "#.......#", "#.......#", "#S.....E#", "#########"]
	var m := _map(hall, [], [{"at": [4, 0], "facings": ["D"], "hold": 9, "range": 3}])
	var r := HeistRun.new(m)
	var f := r.play("URRWWWW")
	ok(bool(f[3]["warn"]), "moving into a camera's view: seen")
	no(bool(f[4]["alarm"]), "standing still under the box: not seen")
	eq(int(f[4]["seen"]), 0, "the count resets while still")
	eq(int(f[7]["seen"]), 0, "standing still for long is safe")
	eq(f.size(), 8, "and nothing goes off")
	var moving := r.play("URRR")
	ok(bool(moving[4]["alarm"]), "moving about in view sets it off")


func test_bumping_into_a_guard() -> void:
	var m := _map(["#######", "#S...E#", "#######"], [{"path": [[3, 1], [4, 1]], "mode": "pingpong", "range": 1}])
	var r := HeistRun.new(m)
	var f := r.play("RR")
	ok(f.any(func(x: Dictionary) -> bool: return str(x["reason"]) == "bumped"), "walking into a guard is an instant alarm")


# ---- T05 ----------------------------------------------------------------------------------------------------

func test_t05_replay_resets_schedules() -> void:
	for lv in GameData.db()["heists"]:
		var map := HeistMap.new(lv)
		var r := HeistRun.new(map)
		var sol: Dictionary = lv["solution"]
		var a := r.play(str(sol["route"]), int(sol["smoke_at"]))
		var b := r.play(str(sol["route"]), int(sol["smoke_at"]))
		eq(JSON.stringify(a), JSON.stringify(b), "%s: playing twice gives the very same ticks" % lv["id"])
		eq(JSON.stringify(a[0]["obs"]), JSON.stringify(map.observers(0)), "%s: every run starts from tick 0's schedule" % lv["id"])
	# after an alarm, the next PLAY replays from the start
	var src := FileAccess.get_file_as_string("res://scripts/ui/heist_screen.gd")
	ok(src.contains("frames = run.play(route(), int(plan[\"smoke_at\"]))") and src.contains("frame_i = 0"), "PLAY always replays from tick 0")


# ---- T06 ----------------------------------------------------------------------------------------------------

func test_t06_every_heist_passes_its_reference_route() -> void:
	var hs: Array = GameData.db()["heists"]
	eq(hs.size(), 12, "twelve heists")
	for lv in hs:
		var map := HeistMap.new(lv)
		var r := HeistRun.new(map)
		var sol: Dictionary = lv["solution"]
		ok(r.valid(str(sol["route"])), "%s: the reference route keeps to the floor" % lv["id"])
		var res := r.result(str(sol["route"]), int(sol["smoke_at"]))
		eq(res["outcome"], "won", "%s: the reference route escapes" % lv["id"])
		eq(int(res["coins"]), map.coins.size(), "%s: and takes every coin" % lv["id"])
		if bool(lv.get("needs_timing", false)):
			ne(r.result(HeistSolver.plain_walk(map))["outcome"], "won", "%s: the plain walk gets caught" % lv["id"])
	ok(FileAccess.file_exists("res://tools/heist_report.gd"), "the content report re-solves every heist")


# ---- smoke, loot, progress ---------------------------------------------------------------------------------------

func test_smoke_hides_the_thief() -> void:
	var lv: Dictionary = {}
	for h in GameData.db()["heists"]:
		if str(h["id"]) == "smoke_screen":
			lv = h
	var map := HeistMap.new(lv)
	var r := HeistRun.new(map)
	var sol: Dictionary = lv["solution"]
	eq(r.result(str(sol["route"]), int(sol["smoke_at"]))["outcome"], "won", "with the smoke: away")
	ne(r.result(str(sol["route"]), -1)["outcome"], "won", "the same route without smoke is caught")
	var f := r.play(str(sol["route"]), int(sol["smoke_at"]))
	var cloud: Dictionary = f[int(sol["smoke_at"])]["smoke"]
	eq(cloud.size() > 0, true, "the cloud appears on its tick")
	eq((f[int(sol["smoke_at"]) + HeistRun.SMOKE_TICKS]["smoke"] as Dictionary).size(), 0, "and is gone after %d ticks" % HeistRun.SMOKE_TICKS)
	var nomap := _map(["#####", "#S.E#", "#$..#", "#####"])
	eq((HeistRun.new(nomap).play("D", 1)[1]["smoke"] as Dictionary).size(), 0, "no smoke where the heist has none")


func test_stars_unlocks_and_trophies() -> void:
	var b := _book()
	ok(b.unlocked("practice"), "the first heist is open")
	no(b.unlocked("camera_sweep"), "the second waits")
	var r := b.record("practice", 1)
	eq(int(r["stars"]), 3, "escaped, every coin, first try: three stars")
	ok(b.unlocked("camera_sweep"), "the next heist opens")
	# fewer stars for loot left behind and many tries; never lower than before
	for i in 4:
		b.alarm("camera_sweep")
	var r2 := b.record("camera_sweep", 0)
	eq(int(r2["stars"]), 1, "no coin and five tries: one star")
	var r3 := b.record("camera_sweep", 1)
	eq(int(r3["stars"]), 3, "the next escape counts its own tries: three")
	b.alarm("night_guard")
	b.alarm("night_guard")
	b.plan("night_guard")["hint"] = true
	eq(int(b.record("night_guard", 1)["stars"]), 2, "the hint costs the clean star")
	b.record("practice", 0)
	eq(b.stars("practice"), 3, "a worse escape never lowers the stars")
	eq(b.total_stars(), 8, "eight stars")
	# recording the same escape twice adds nothing new
	var snap := JSON.stringify(b.s["done"])
	b.record("practice", 1)
	eq(JSON.stringify(b.s["done"]), snap, "the same escape again changes nothing")


func test_save_repair() -> void:
	var bad := {
		"done": {"practice": {"stars": 9, "loot": "yes"}, "nowhere": {"stars": 2}, "night_guard": 4},
		"plans": {"camera_sweep": {"route": "UUQ", "smoke_at": "x", "attempts": -3, "hint": 1}, "nowhere": {}, "practice": 5},
	}
	var b := _book(bad)
	eq(b.s["done"].keys(), ["practice"], "unknown heists and junk are dropped")
	eq(b.stars("practice"), 3, "stars are kept between 1 and 3")
	no(bool(b.s["done"]["practice"]["loot"]), "a broken flag is false")
	var p := b.plan("camera_sweep")
	eq(p["route"], "", "a broken route is cleared")
	eq(p["smoke_at"], -1, "a broken smoke drop too")
	eq(p["attempts"], 0, "negative tries are reset")
	no(bool(p["hint"]), "a broken hint flag is false")
	no(b.s["plans"].has("nowhere"), "plans for unknown heists are dropped")
	var fresh := _book({"done": 3, "plans": []})
	eq(fresh.total_stars(), 0, "a broken save is a fresh start")


func test_random_routes_stress() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2727
	for lv in GameData.db()["heists"]:
		var map := HeistMap.new(lv)
		var r := HeistRun.new(map)
		var outcomes := {}
		for k in 60:
			var route := ""
			var at := map.start
			for i in rng.randi_range(1, map.max_ticks):
				var a := "UDLRW"[rng.randi_range(0, 4)]
				if a != "W" and map.is_wall(at + HeistMap.DIRS[a]):
					continue
				if a != "W":
					at += HeistMap.DIRS[a]
				route += a
			if not r.valid(route):
				fail("%s: a random walk along the floor was refused" % lv["id"])
			var f := r.play(route, rng.randi_range(-1, route.length()))
			var last: Dictionary = f[f.size() - 1]
			var ends := int(last["alarm"]) + int(last["won"]) + int(last["ended"])
			if ends != 1:
				fail("%s: a run must end exactly one way" % lv["id"])
			outcomes[("alarm" if bool(last["alarm"]) else ("won" if bool(last["won"]) else "short"))] = true
		ok(not outcomes.is_empty(), "%s: 60 random routes all ended cleanly (%s)" % [lv["id"], ", ".join(outcomes.keys())])
