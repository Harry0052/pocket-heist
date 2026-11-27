class_name HeistArt
extends RefCounted
## Soft-edged toy caper art, drawn in code: floor tiles and walls, sight
## cones (guards red with a solid edge, cameras gold with a dashed edge), the
## guards with their caps and torches, wall cameras, the thief (and the
## cardboard box it hides under when standing still), the treasure, coins,
## the exit, smoke puffs, the planned route, and the hideout's trophies.


static func cell_rect(origin: Vector2, cell: float, p: Vector2i) -> Rect2:
	return Rect2(origin + Vector2(p) * cell, Vector2(cell, cell))


static func center(origin: Vector2, cell: float, p: Vector2) -> Vector2:
	return origin + (p + Vector2(0.5, 0.5)) * cell


static func board(ci: CanvasItem, map: HeistMap, origin: Vector2, cell: float) -> void:
	for y in map.h:
		for x in map.w:
			var p := Vector2i(x, y)
			var r := cell_rect(origin, cell, p)
			if map.is_wall(p):
				ci.draw_rect(r, Pal.WALL)
				if y + 1 < map.h and not map.is_wall(p + Vector2i(0, 1)):
					ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y - cell * 0.16), Vector2(r.size.x, cell * 0.16)), Pal.NAVY_DEEP)
				if y > 0 and not map.is_wall(p - Vector2i(0, 1)):
					ci.draw_rect(Rect2(r.position, Vector2(r.size.x, cell * 0.1)), Pal.WALL_TOP)
			else:
				ci.draw_rect(r, Pal.FLOOR if (x + y) % 2 == 0 else Pal.FLOOR.lightened(0.04))
	exit(ci, center(origin, cell, Vector2(map.exit)), cell)


static func exit(ci: CanvasItem, c: Vector2, k: float) -> void:
	Draw.rounded_rect(ci, Rect2(c - Vector2(k, k) * 0.38, Vector2(k, k) * 0.76), Pal.MINT_DEEP, k * 0.12)
	Draw.rounded_rect(ci, Rect2(c - Vector2(k * 0.28, k * 0.32), Vector2(k * 0.56, k * 0.64)), Pal.MINT, k * 0.08)
	var pts := PackedVector2Array([c + Vector2(-k * 0.14, k * 0.12), c + Vector2(0, -k * 0.06), c + Vector2(k * 0.14, k * 0.12)])
	ci.draw_polyline(pts, Pal.INK_DARK, maxf(2.0, k * 0.07), true)
	ci.draw_line(c + Vector2(0, -k * 0.06), c + Vector2(0, k * 0.2), Pal.INK_DARK, maxf(2.0, k * 0.07), true)


static func treasure(ci: CanvasItem, c: Vector2, k: float, t: float) -> void:
	Draw.glow(ci, c, k * 0.55, Draw.alpha(Pal.GOLD, 0.35), 18)
	var pts := PackedVector2Array([c + Vector2(0, -k * 0.32), c + Vector2(k * 0.3, -k * 0.05), c + Vector2(0, k * 0.32), c + Vector2(-k * 0.3, -k * 0.05)])
	ci.draw_colored_polygon(pts, Pal.GOLD)
	ci.draw_colored_polygon(PackedVector2Array([pts[0], pts[1], c + Vector2(0, -k * 0.05)]), Pal.GOLD.lightened(0.35))
	ci.draw_colored_polygon(PackedVector2Array([pts[3], c + Vector2(0, -k * 0.05), pts[2]]), Pal.GOLD_DEEP)


static func coin(ci: CanvasItem, c: Vector2, k: float) -> void:
	ci.draw_circle(c, k * 0.2, Pal.GOLD_DEEP)
	ci.draw_circle(c, k * 0.16, Pal.GOLD)
	ci.draw_line(c + Vector2(-k * 0.05, -k * 0.08), c + Vector2(-k * 0.05, k * 0.08), Pal.GOLD_DEEP, maxf(1.5, k * 0.04), true)


## A sight cone: tinted tiles with an outline (solid for guards, dashed for cameras).
static func cone(ci: CanvasItem, tiles: Array, origin: Vector2, cell: float, camera: bool, alert: bool) -> void:
	var col := Pal.GOLD if camera else Pal.DANGER
	var a := 0.42 if alert else 0.26
	var set := {}
	for p in tiles:
		set[p] = true
	for p in tiles:
		var r := cell_rect(origin, cell, p)
		ci.draw_rect(r, Draw.alpha(col, a))
		# outline only on the cone's outer edges
		for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			if set.has(p + d):
				continue
			var a0: Vector2
			var a1: Vector2
			match d:
				Vector2i(0, -1):
					a0 = r.position
					a1 = Vector2(r.end.x, r.position.y)
				Vector2i(0, 1):
					a0 = Vector2(r.position.x, r.end.y)
					a1 = r.end
				Vector2i(-1, 0):
					a0 = r.position
					a1 = Vector2(r.position.x, r.end.y)
				_:
					a0 = Vector2(r.end.x, r.position.y)
					a1 = r.end
			if camera:
				Draw.dashed_line(ci, a0, a1, Draw.alpha(col, 0.95), 2.5, cell * 0.16, cell * 0.12)
			else:
				ci.draw_line(a0, a1, Draw.alpha(col, 0.95), 2.5)


static func guard(ci: CanvasItem, c: Vector2, k: float, facing: Vector2i, warn: bool) -> void:
	Draw.ellipse(ci, c + Vector2(0, k * 0.3), Vector2(k * 0.28, k * 0.08), Pal.SHADOW, 16)
	var f := Vector2(facing)
	# torch beam stub
	ci.draw_line(c + f * k * 0.2, c + f * k * 0.45, Pal.GOLD, maxf(3.0, k * 0.1), true)
	ci.draw_circle(c, k * 0.3, Color("2F4A6E"))
	ci.draw_circle(c + Vector2(0, -k * 0.02), k * 0.25, Color("F2C9A0"))
	# cap, pulled toward where it looks
	Draw.ellipse(ci, c + f * k * 0.06 + Vector2(0, -k * 0.14), Vector2(k * 0.27, k * 0.13), Color("2F4A6E"), 18)
	ci.draw_circle(c + f * k * 0.12 + Vector2(0, -k * 0.18), k * 0.05, Pal.GOLD)
	for sx in [-1.0, 1.0]:
		ci.draw_circle(c + f * k * 0.1 + Vector2(sx * k * 0.08, k * 0.02), k * 0.035, Pal.INK_DARK)
	if warn:
		bubble(ci, c + Vector2(k * 0.3, -k * 0.5), k)


static func camera(ci: CanvasItem, c: Vector2, k: float, facing: Vector2i, warn: bool) -> void:
	var f := Vector2(facing)
	Draw.rounded_rect(ci, Rect2(c - Vector2(k, k) * 0.22, Vector2(k, k) * 0.44), Color("C9D3DC"), k * 0.08)
	ci.draw_line(c, c + f * k * 0.38, Color("C9D3DC"), k * 0.22, true)
	ci.draw_circle(c + f * k * 0.4, k * 0.12, Pal.INK_DARK)
	ci.draw_circle(c + f * k * 0.4, k * 0.06, Pal.DANGER)
	if warn:
		bubble(ci, c + Vector2(k * 0.3, -k * 0.45), k)


## A "!" warning bubble.
static func bubble(ci: CanvasItem, c: Vector2, k: float) -> void:
	ci.draw_circle(c, k * 0.2, Pal.WHITE)
	ci.draw_rect(Rect2(c + Vector2(-k * 0.03, -k * 0.13), Vector2(k * 0.06, k * 0.15)), Pal.DANGER_DEEP)
	ci.draw_circle(c + Vector2(0, k * 0.1), k * 0.035, Pal.DANGER_DEEP)


## The thief; `boxed` = standing still under a cardboard box.
static func thief(ci: CanvasItem, c: Vector2, k: float, boxed: bool, have: bool, t: float) -> void:
	Draw.ellipse(ci, c + Vector2(0, k * 0.3), Vector2(k * 0.27, k * 0.08), Pal.SHADOW, 16)
	if boxed:
		var r := Rect2(c - Vector2(k * 0.34, k * 0.3), Vector2(k * 0.68, k * 0.6))
		Draw.rounded_rect(ci, r, Pal.BOX_DEEP, k * 0.06)
		Draw.rounded_rect(ci, r.grow(-k * 0.04), Pal.BOX, k * 0.05)
		ci.draw_line(Vector2(r.position.x, c.y - k * 0.05), Vector2(r.end.x, c.y - k * 0.05), Pal.BOX_DEEP, maxf(1.5, k * 0.04), true)
		# eyes peeking out of a hand hole
		Draw.rounded_rect(ci, Rect2(c + Vector2(-k * 0.14, k * 0.04), Vector2(k * 0.28, k * 0.1)), Pal.INK_DARK, k * 0.05)
		ci.draw_circle(c + Vector2(-k * 0.06, k * 0.09), k * 0.025, Pal.WHITE)
		ci.draw_circle(c + Vector2(k * 0.06, k * 0.09), k * 0.025, Pal.WHITE)
		return
	if have:
		ci.draw_circle(c + Vector2(k * 0.2, k * 0.08), k * 0.16, Color("E8D9B5"))
		ci.draw_circle(c + Vector2(k * 0.2, -k * 0.06), k * 0.05, Pal.GOLD)
	ci.draw_circle(c, k * 0.27, Pal.INK_DARK)
	ci.draw_circle(c + Vector2(0, -k * 0.02), k * 0.22, Color("F2C9A0"))
	# the mask
	Draw.rounded_rect(ci, Rect2(c + Vector2(-k * 0.2, -k * 0.1), Vector2(k * 0.4, k * 0.12)), Pal.INK_DARK, k * 0.06)
	ci.draw_circle(c + Vector2(-k * 0.08, -k * 0.04), k * 0.035, Pal.WHITE)
	ci.draw_circle(c + Vector2(k * 0.08, -k * 0.04), k * 0.035, Pal.WHITE)
	# beanie
	Draw.ellipse(ci, c + Vector2(0, -k * 0.19), Vector2(k * 0.23, k * 0.1), Pal.DANGER_DEEP, 16)


static func smoke(ci: CanvasItem, tiles: Dictionary, origin: Vector2, cell: float, t: float, calm: bool) -> void:
	for p in tiles:
		var c := center(origin, cell, Vector2(p))
		for i in 3:
			var a := float(i) * 2.1 + (0.0 if calm else t * 0.8)
			ci.draw_circle(c + Vector2(cos(a), sin(a)) * cell * 0.18, cell * 0.3, Color(0.85, 0.88, 0.92, 0.55))


## The planned route as a thick glowing line through tile centres, with wait counts.
static func route(ci: CanvasItem, tiles: Array, moves: String, origin: Vector2, cell: float, col: Color, faint: bool = false) -> void:
	var pts := PackedVector2Array()
	for p in tiles:
		pts.append(center(origin, cell, Vector2(p)))
	if pts.size() >= 2:
		if not faint:
			ci.draw_polyline(pts, Draw.alpha(col, 0.25), cell * 0.36, true)
		ci.draw_polyline(pts, Draw.alpha(col, 0.55 if faint else 0.95), cell * (0.08 if faint else 0.12), true)
	# waits: a little number on the tile
	var waits := {}
	for i in moves.length():
		if moves[i] == "W":
			var p: Vector2i = tiles[i + 1]
			waits[p] = int(waits.get(p, 0)) + 1
	for p in waits:
		var c := center(origin, cell, Vector2(p)) + Vector2(cell * 0.28, -cell * 0.28)
		ci.draw_circle(c, cell * 0.17, Pal.WHITE)
		if UI.font_display != null:
			Draw.text(ci, UI.font_display, c, "%d" % int(waits[p]), int(cell * 0.24), Pal.INK_DARK)


## A trophy on the hideout wall (index picks the shape).
static func trophy(ci: CanvasItem, c: Vector2, k: float, index: int, got: bool) -> void:
	var col := Pal.GOLD if got else Color(1, 1, 1, 0.12)
	var deep := Pal.GOLD_DEEP if got else Color(1, 1, 1, 0.08)
	Draw.rounded_rect(ci, Rect2(c + Vector2(-k * 0.4, k * 0.3), Vector2(k * 0.8, k * 0.12)), Pal.BOX_DEEP if got else Color(1, 1, 1, 0.1), k * 0.04)
	match index % 12:
		0:  # duck
			ci.draw_circle(c + Vector2(0, k * 0.08), k * 0.22, col)
			ci.draw_circle(c + Vector2(k * 0.12, -k * 0.16), k * 0.13, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(k * 0.24, -k * 0.18), c + Vector2(k * 0.38, -k * 0.13), c + Vector2(k * 0.24, -k * 0.1)]), Pal.DANGER if got else deep)
		1:  # teapot
			Draw.ellipse(ci, c + Vector2(0, k * 0.08), Vector2(k * 0.26, k * 0.2), Pal.DANGER if got else col, 18)
			ci.draw_line(c + Vector2(k * 0.24, 0), c + Vector2(k * 0.4, -k * 0.12), Pal.DANGER if got else col, k * 0.07, true)
			Draw.arc(ci, c + Vector2(-k * 0.26, k * 0.06), k * 0.1, PI * 0.5, PI * 1.5, Pal.DANGER if got else col, k * 0.05)
			ci.draw_circle(c + Vector2(0, -k * 0.14), k * 0.05, deep)
		2:  # robot
			Draw.rounded_rect(ci, Rect2(c + Vector2(-k * 0.16, -k * 0.24), Vector2(k * 0.32, k * 0.22)), col, k * 0.05)
			Draw.rounded_rect(ci, Rect2(c + Vector2(-k * 0.2, 0), Vector2(k * 0.4, k * 0.28)), col, k * 0.05)
			ci.draw_circle(c + Vector2(-k * 0.06, -k * 0.13), k * 0.03, deep)
			ci.draw_circle(c + Vector2(k * 0.06, -k * 0.13), k * 0.03, deep)
		3:  # yo-yo
			ci.draw_circle(c + Vector2(0, k * 0.06), k * 0.22, col)
			ci.draw_circle(c + Vector2(0, k * 0.06), k * 0.08, deep)
			ci.draw_line(c + Vector2(0, -k * 0.16), c + Vector2(0, -k * 0.36), deep, 2.0, true)
		4:  # snail
			ci.draw_circle(c + Vector2(0, 0), k * 0.2, col)
			Draw.arc(ci, c, k * 0.1, 0.0, PI * 1.6, deep, k * 0.04)
			Draw.capsule(ci, c + Vector2(-k * 0.3, k * 0.2), c + Vector2(k * 0.2, k * 0.2), k * 0.1, col)
		5:  # rocket
			Draw.capsule(ci, c + Vector2(0, -k * 0.26), c + Vector2(0, k * 0.16), k * 0.2, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-k * 0.1, k * 0.1), c + Vector2(-k * 0.22, k * 0.28), c + Vector2(-k * 0.06, k * 0.22)]), deep)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(k * 0.1, k * 0.1), c + Vector2(k * 0.22, k * 0.28), c + Vector2(k * 0.06, k * 0.22)]), deep)
			ci.draw_circle(c + Vector2(0, -k * 0.08), k * 0.05, Pal.MINT if got else deep)
		6:  # frog
			Draw.ellipse(ci, c + Vector2(0, k * 0.1), Vector2(k * 0.26, k * 0.17), Pal.MINT_DEEP if got else col, 18)
			for sx in [-1.0, 1.0]:
				ci.draw_circle(c + Vector2(sx * k * 0.13, -k * 0.08), k * 0.08, Pal.MINT_DEEP if got else col)
				ci.draw_circle(c + Vector2(sx * k * 0.13, -k * 0.08), k * 0.03, deep)
		7:  # pineapple
			Draw.ellipse(ci, c + Vector2(0, k * 0.08), Vector2(k * 0.17, k * 0.22), col, 18)
			for i in 3:
				ci.draw_line(c + Vector2(0, -k * 0.12), c + Vector2((i - 1) * k * 0.12, -k * 0.34), Pal.MINT_DEEP if got else deep, k * 0.05, true)
		8:  # dice
			Draw.rounded_rect(ci, Rect2(c - Vector2(k * 0.2, k * 0.14), Vector2(k * 0.4, k * 0.4)), Pal.WHITE if got else col, k * 0.06)
			for q in [Vector2(-0.09, -0.03), Vector2(0, 0.06), Vector2(0.09, 0.15)]:
				ci.draw_circle(c + q * k, k * 0.035, Pal.INK_DARK if got else deep)
		9:  # crown
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-k * 0.26, k * 0.2), c + Vector2(-k * 0.26, -k * 0.12), c + Vector2(-k * 0.12, k * 0.02), c + Vector2(0, -k * 0.2), c + Vector2(k * 0.12, k * 0.02), c + Vector2(k * 0.26, -k * 0.12), c + Vector2(k * 0.26, k * 0.2)]), col)
			ci.draw_circle(c + Vector2(0, k * 0.08), k * 0.05, Pal.DANGER if got else deep)
		10:  # owl
			Draw.ellipse(ci, c + Vector2(0, k * 0.04), Vector2(k * 0.2, k * 0.26), col, 18)
			for sx in [-1.0, 1.0]:
				ci.draw_circle(c + Vector2(sx * k * 0.08, -k * 0.06), k * 0.07, Pal.WHITE if got else deep)
				ci.draw_circle(c + Vector2(sx * k * 0.08, -k * 0.06), k * 0.03, Pal.INK_DARK if got else deep)
		_:  # the moon diamond
			Draw.glow(ci, c, k * 0.4, Draw.alpha(Pal.MINT, 0.4 if got else 0.0), 16)
			var pts := PackedVector2Array([c + Vector2(0, -k * 0.3), c + Vector2(k * 0.26, -k * 0.06), c + Vector2(0, k * 0.28), c + Vector2(-k * 0.26, -k * 0.06)])
			ci.draw_colored_polygon(pts, Pal.MINT if got else col)
			ci.draw_colored_polygon(PackedVector2Array([pts[0], pts[1], c + Vector2(0, -k * 0.06)]), Color(1, 1, 1, 0.5 if got else 0.05))
