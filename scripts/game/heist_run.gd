class_name HeistRun
extends RefCounted
## Plays a planned route through a heist (RoutePlanner + AlarmCounter +
## HeistJudge). A route is a string of moves - U D L R, W to wait - and,
## optionally, the tick a smoke bomb goes off. play() replays everything from
## tick 0, so every run starts the guards' schedules afresh (T05).
##
## Each tick: the thief takes the next step; guards and cameras move to that
## tick's place and facing; a smoke cloud (if dropped) hides the 3 x 3 tiles
## around where it went off for SMOKE_TICKS ticks. Then:
##  - walking into a guard (or a guard into you) sets off the alarm at once;
##  - a guard sees you in its cone; a camera only if you moved this tick
##    (standing still, the thief hides under a cardboard box);
##  - seen this tick and the last: alarm (T04). Seen for one tick: a warning "!".
## The heist is won the tick the thief stands on the exit holding the treasure.

const SMOKE_TICKS := 5

var map: HeistMap


func _init(p_map: HeistMap) -> void:
	map = p_map


## Checks a route only uses floor and stays within the tick limit (T01).
func valid(route: String) -> bool:
	if route.length() > map.max_ticks:
		return false
	var p := map.start
	for ch in route:
		if ch == "W":
			continue
		if not HeistMap.DIRS.has(ch):
			return false
		p += HeistMap.DIRS[ch]
		if not map.walkable(p):
			return false
	return true


## The tiles a route visits, one per tick (index 0 = the start).
func tiles(route: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = [map.start]
	var p := map.start
	for ch in route:
		if HeistMap.DIRS.has(ch):
			p += HeistMap.DIRS[ch]
		out.append(p)
	return out


## The state at every tick. Each frame:
##  {"t", "thief", "moved", "obs" (observers), "smoke" (tiles), "seen_by" ([observer]), "seen",
##   "warn", "alarm", "reason", "have", "coins" ([tiles]), "won", "ended"}
func play(route: String, smoke_at: int = -1, length: int = -1) -> Array[Dictionary]:
	var n := route.length() if length < 0 else mini(length, route.length())
	var frames: Array[Dictionary] = []
	var thief := map.start
	var have := false
	var coins: Array = []
	var seen := 0
	var smoke_center := Vector2i(-99, -99)
	var smoke_end := -1
	frames.append(_frame(0, thief, false, {}, [], 0, have, coins))
	for t in range(1, n + 1):
		var ch := route[t - 1]
		var prev := thief
		var moved := false
		if HeistMap.DIRS.has(ch):
			var to: Vector2i = thief + HeistMap.DIRS[ch]
			if map.walkable(to):
				thief = to
				moved = true
		if smoke_at == t and map.smoke > 0:
			smoke_center = thief
			smoke_end = t + SMOKE_TICKS - 1
		var smoke := map.smoke_around(smoke_center) if t <= smoke_end else {}
		if thief == map.treasure:
			have = true
		if map.coins.has(thief) and not coins.has(thief):
			coins.append(thief)
		var obs := map.observers(t)
		var reason := ""
		# bumping into a guard: straight to the alarm
		for o in obs:
			if str(o["kind"]) != "guard":
				continue
			var was: Vector2i = map.guard_pos(map.guards[int(o["index"])], t - 1)
			if o["pos"] == thief or (was == thief and o["pos"] == prev):
				reason = "bumped"
		var seen_by: Array = []
		for o in obs:
			if str(o["kind"]) == "camera" and not moved:
				continue  # standing still: just a cardboard box
			if map.cone(o, smoke).has(thief):
				seen_by.append(o)
		seen = seen + 1 if not seen_by.is_empty() else 0
		if reason == "" and seen >= 2:
			reason = "guard" if seen_by.any(func(o: Dictionary) -> bool: return str(o["kind"]) == "guard") else "camera"
		var f := _frame(t, thief, moved, smoke, seen_by, seen, have, coins)
		f["obs"] = obs
		if reason != "":
			f["alarm"] = true
			f["reason"] = reason
			frames.append(f)
			break
		if thief == map.exit and have:
			f["won"] = true
			frames.append(f)
			break
		frames.append(f)
	var last: Dictionary = frames[frames.size() - 1]
	if not bool(last["alarm"]) and not bool(last["won"]):
		last["ended"] = true
	return frames


func _frame(t: int, thief: Vector2i, moved: bool, smoke: Dictionary, seen_by: Array, seen: int, have: bool, coins: Array) -> Dictionary:
	return {"t": t, "thief": thief, "moved": moved, "obs": map.observers(t), "smoke": smoke, "seen_by": seen_by, "seen": seen,
		"warn": seen == 1, "alarm": false, "reason": "", "have": have, "coins": coins.duplicate(), "won": false, "ended": false}


## The result of a route: "won", "alarm", or "short" (it stops before the exit).
func result(route: String, smoke_at: int = -1) -> Dictionary:
	var f := play(route, smoke_at)
	var last: Dictionary = f[f.size() - 1]
	return {"outcome": "won" if bool(last["won"]) else ("alarm" if bool(last["alarm"]) else "short"), "tick": int(last["t"]), "coins": (last["coins"] as Array).size(), "reason": str(last["reason"]), "have": bool(last["have"])}
