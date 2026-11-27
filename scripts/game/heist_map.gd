class_name HeistMap
extends RefCounted
## One heist (PatrolGrid + GuardSchedule + ConeVisibility). Pure: where every
## guard stands and which way every guard and camera looks is a function of
## the tick alone (T02), so replaying always starts the schedules from tick 0
## (T05). The tiles a guard or camera can see are computed by one function,
## cone(), which the screen also uses to draw the cones - what you see is
## exactly what they see (T03).
##
## Grid characters:  # wall   . floor   S start   E exit   $ treasure   c coin (optional loot)
## Guards: {"path": [[x,y]...] (each step one tile), "mode": "pingpong"|"loop"|"turn",
##          "facings": ["U","R"...] and "hold" (ticks per facing) for "turn", "range"}
## Cameras: {"at": [x,y], "facings": [...], "hold", "range"} - cameras only notice movement.

const DIRS := {"U": Vector2i(0, -1), "D": Vector2i(0, 1), "L": Vector2i(-1, 0), "R": Vector2i(1, 0)}

var id: String
var w: int
var h: int
var walls: Dictionary = {}
var start: Vector2i
var exit: Vector2i
var treasure: Vector2i
var coins: Array[Vector2i] = []
var guards: Array = []      # {"path": Array[Vector2i], "mode", "facings": Array[Vector2i], "hold", "range"}
var cameras: Array = []     # {"at": Vector2i, "facings": Array[Vector2i], "hold", "range"}
var smoke: int = 0          # smoke bombs available
var max_ticks: int = 40


func _init(level: Dictionary) -> void:
	id = str(level.get("id", ""))
	var rows: Array = level["grid"]
	h = rows.size()
	w = 0
	for r in rows:
		w = maxi(w, str(r).length())
	for y in h:
		var row := str(rows[y])
		for x in w:
			var ch := row[x] if x < row.length() else "#"
			var p := Vector2i(x, y)
			match ch:
				"#":
					walls[p] = true
				"S":
					start = p
				"E":
					exit = p
				"$":
					treasure = p
				"c":
					coins.append(p)
	for g in level.get("guards", []):
		var path: Array[Vector2i] = []
		for q in g["path"]:
			path.append(Vector2i(int(q[0]), int(q[1])))
		var fs: Array[Vector2i] = []
		for f in g.get("facings", []):
			fs.append(DIRS[str(f)])
		guards.append({"path": path, "mode": str(g.get("mode", "pingpong")), "facings": fs, "hold": int(g.get("hold", 2)), "range": int(g.get("range", 3))})
	for c in level.get("cameras", []):
		var fs: Array[Vector2i] = []
		for f in c["facings"]:
			fs.append(DIRS[str(f)])
		cameras.append({"at": Vector2i(int(c["at"][0]), int(c["at"][1])), "facings": fs, "hold": int(c.get("hold", 2)), "range": int(c.get("range", 4))})
	smoke = int(level.get("smoke", 0))
	max_ticks = int(level.get("max_ticks", 40))


func inside(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < w and p.y < h


func is_wall(p: Vector2i) -> bool:
	return not inside(p) or walls.has(p)


func walkable(p: Vector2i) -> bool:
	return not is_wall(p)


# ---- schedules (T02) --------------------------------------------------------------------------------------

## A guard's tile at tick t.
func guard_pos(g: Dictionary, t: int) -> Vector2i:
	var path: Array = g["path"]
	var n := path.size()
	if n <= 1 or str(g["mode"]) == "turn":
		return path[0]
	if str(g["mode"]) == "loop":
		return path[t % n]
	var period := 2 * (n - 1)
	var i := t % period
	return path[i] if i < n else path[period - i]


## Which way a guard looks at tick t: toward its next step (or its turn schedule).
func guard_facing(g: Dictionary, t: int) -> Vector2i:
	var path: Array = g["path"]
	if path.size() <= 1 or str(g["mode"]) == "turn":
		var fs: Array = g["facings"]
		return fs[(t / int(g["hold"])) % fs.size()] if not fs.is_empty() else Vector2i(0, 1)
	var d := guard_pos(g, t + 1) - guard_pos(g, t)
	return d if d != Vector2i.ZERO else Vector2i(0, 1)


func camera_facing(c: Dictionary, t: int) -> Vector2i:
	var fs: Array = c["facings"]
	return fs[(t / int(c["hold"])) % fs.size()]


## How many ticks until every schedule repeats.
func period() -> int:
	var p := 1
	for g in guards:
		var n := (g["path"] as Array).size()
		var gp := 1
		if str(g["mode"]) == "turn" or n <= 1:
			gp = int(g["hold"]) * maxi(1, (g["facings"] as Array).size())
		elif str(g["mode"]) == "loop":
			gp = n
		else:
			gp = 2 * (n - 1)
		p = _lcm(p, gp)
	for c in cameras:
		p = _lcm(p, int(c["hold"]) * (c["facings"] as Array).size())
	return p


static func _lcm(a: int, b: int) -> int:
	var x := a
	var y := b
	while y != 0:
		var r := x % y
		x = y
		y = r
	return a / x * b


## Everyone watching at tick t: {"kind": "guard"|"camera", "index", "pos", "facing", "range"}.
func observers(t: int) -> Array:
	var out: Array = []
	for i in guards.size():
		var g: Dictionary = guards[i]
		out.append({"kind": "guard", "index": i, "pos": guard_pos(g, t), "facing": guard_facing(g, t), "range": int(g["range"])})
	for i in cameras.size():
		var c: Dictionary = cameras[i]
		out.append({"kind": "camera", "index": i, "pos": c["at"], "facing": camera_facing(c, t), "range": int(c["range"])})
	return out


# ---- sight (T03) -----------------------------------------------------------------------------------------

## The tiles an observer sees: a cone `range` tiles long in its facing - guards'
## cones are narrow (half-width (d-1)/2 at distance d), cameras' wider (d/2) -
## cut off by walls and smoke (line of sight from the observer's tile).
func cone(o: Dictionary, smoke_tiles: Dictionary = {}) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var pos: Vector2i = o["pos"]
	var f: Vector2i = o["facing"]
	var side := Vector2i(-f.y, f.x)
	var cam := str(o["kind"]) == "camera"
	for d in range(1, int(o["range"]) + 1):
		var half := d / 2 if cam else (d - 1) / 2
		for off in range(-half, half + 1):
			var p: Vector2i = pos + f * d + side * off
			if is_wall(p) or smoke_tiles.has(p):
				continue
			if _clear(pos, p, smoke_tiles):
				out.append(p)
	return out


## Line of sight between two tile centres: no wall or smoke strictly between them.
func _clear(a: Vector2i, b: Vector2i, smoke_tiles: Dictionary) -> bool:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 4
	for i in range(1, steps):
		var k := float(i) / float(steps)
		var p := Vector2(a).lerp(Vector2(b), k)
		var q := Vector2i(roundi(p.x), roundi(p.y))
		if q == a or q == b:
			continue
		if is_wall(q) or smoke_tiles.has(q):
			return false
	return true


## The smoke cloud around a tile: it and its eight neighbours (walls excluded).
func smoke_around(c: Vector2i) -> Dictionary:
	var out := {}
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var p := c + Vector2i(dx, dy)
			if not is_wall(p):
				out[p] = true
	return out
