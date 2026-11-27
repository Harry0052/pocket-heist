class_name HeistSolver
extends RefCounted
## Finds the shortest safe route through a heist by breadth-first search over
## (thief tile, tick, treasure, coins, warning count, smoke). It steps the same
## schedules and sight as HeistRun; every route it returns is checked by
## HeistRun.play() before use. Used by the content report (to prove every
## heist has a solution and that a plain walk gets caught), by tests, and for
## the in-game hint.


## Returns {"route": String, "smoke_at": int} or {} if there's no way.
## `all_coins` also requires every coin; `use_smoke` allows the smoke bomb.
static func solve(map: HeistMap, all_coins: bool = false, use_smoke: bool = true) -> Dictionary:
	var full := (1 << map.coins.size()) - 1
	# state: [pos, have, mask, seen, smoke_used, smoke_center, smoke_end, route, smoke_at]
	var layer: Array = [[map.start, false, 0, 0, false, Vector2i(-99, -99), -1, "", -1]]
	var seen_keys := {}
	var can_smoke := use_smoke and map.smoke > 0
	for t in range(1, map.max_ticks + 1):
		var next: Array = []
		var obs := map.observers(t)
		var prev_guards: Array = []
		for g in map.guards:
			prev_guards.append(map.guard_pos(g, t - 1))
		for s in layer:
			for a in ["U", "D", "L", "R", "W"]:
				for drop in ([false, true] if can_smoke and not bool(s[4]) else [false]):
					var pos: Vector2i = s[0]
					var moved := false
					if a != "W":
						var to: Vector2i = pos + HeistMap.DIRS[a]
						if not map.walkable(to):
							continue
						pos = to
						moved = true
					var used: bool = s[4]
					var center: Vector2i = s[5]
					var end: int = s[6]
					var smoke_at: int = s[8]
					if drop:
						used = true
						center = pos
						end = t + HeistRun.SMOKE_TICKS - 1
						smoke_at = t
					var smoke := map.smoke_around(center) if t <= end else {}
					var have: bool = bool(s[1]) or pos == map.treasure
					var mask: int = s[2]
					var ci := map.coins.find(pos)
					if ci >= 0:
						mask |= 1 << ci
					var dead := false
					for gi in map.guards.size():
						var gp := map.guard_pos(map.guards[gi], t)
						if gp == pos or (prev_guards[gi] == pos and gp == s[0]):
							dead = true
					if dead:
						continue
					var spotted := false
					for o in obs:
						if str(o["kind"]) == "camera" and not moved:
							continue
						if map.cone(o, smoke).has(pos):
							spotted = true
							break
					var seen: int = int(s[3]) + 1 if spotted else 0
					if seen >= 2:
						continue
					var route: String = str(s[7]) + a
					if pos == map.exit and have and (not all_coins or mask == full):
						return {"route": route, "smoke_at": smoke_at}
					var live_smoke := t < end
					var key := "%d,%d|%d|%d|%d|%d|%s" % [pos.x, pos.y, int(have), mask, seen, int(used), ("%d,%d,%d" % [center.x, center.y, end]) if live_smoke else "-"]
					var k2 := "%d|%s" % [t % maxi(1, map.period()) if not live_smoke else t, key]
					if seen_keys.has(k2):
						continue
					seen_keys[k2] = true
					next.append([pos, have, mask, seen, used, center if live_smoke else Vector2i(-99, -99), end if live_smoke else -1, route, smoke_at])
		layer = next
		if layer.is_empty():
			break
	return {}


## The shortest walk to the treasure and out, ignoring guards and cameras (no waiting).
static func plain_walk(map: HeistMap) -> String:
	var a := _bfs(map, map.start, map.treasure)
	var b := _bfs(map, map.treasure, map.exit)
	return a + b if (a != "" or map.start == map.treasure) and (b != "" or map.treasure == map.exit) else ""


static func _bfs(map: HeistMap, from: Vector2i, to: Vector2i) -> String:
	var q: Array = [[from, ""]]
	var seen := {from: true}
	while not q.is_empty():
		var cur: Array = q.pop_front()
		if cur[0] == to:
			return str(cur[1])
		for a in ["U", "D", "L", "R"]:
			var p: Vector2i = cur[0] + HeistMap.DIRS[a]
			if map.walkable(p) and not seen.has(p):
				seen[p] = true
				q.append([p, str(cur[1]) + a])
	return ""
