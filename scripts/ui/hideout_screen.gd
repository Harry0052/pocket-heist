extends Screen
## The cardboard hideout: a trophy wall with a shelf spot for every heist's
## treasure. Taken ones shine with their names and stars; the rest wait as
## outlines.


class Wall extends Control:
	var book: HeistBook

	func _init(b: HeistBook) -> void:
		book = b
		custom_minimum_size = Vector2(0, 560)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		# cardboard wall with tape and corrugation lines
		Draw.rounded_rect(self, r, Pal.BOX, 18.0)
		for i in int(size.x / 14.0):
			draw_line(Vector2(i * 14.0 + 7.0, 10), Vector2(i * 14.0 + 7.0, size.y - 10), Draw.alpha(Pal.BOX_DEEP, 0.18), 2.0)
		draw_rect(Rect2(size.x * 0.5 - 30, 0, 60, 18), Color(0.95, 0.92, 0.82, 0.7))
		var hs := book.heists()
		var cols := 3
		var rows := int(ceil(hs.size() / float(cols)))
		var cw := (size.x - 24.0) / cols
		var rh := (size.y - 40.0) / rows
		for i in hs.size():
			var hid := str(hs[i]["id"])
			var c := Vector2(12.0 + cw * (i % cols + 0.5), 30.0 + rh * (i / cols) + rh * 0.38)
			var k := minf(cw, rh) * 0.8
			# the shelf
			draw_rect(Rect2(c + Vector2(-cw * 0.42, k * 0.42), Vector2(cw * 0.84, 8)), Pal.BOX_DEEP)
			HeistArt.trophy(self, c, k, i, book.done(hid))
			if UI.font != null:
				var label := str(hs[i]["trophy"]) if book.done(hid) else "?"
				Draw.text(self, UI.font_bold, c + Vector2(0, k * 0.62), label, 15, Pal.INK_DARK)
			if book.done(hid):
				for s in 3:
					Draw.star(self, c + Vector2((s - 1) * 14.0, k * 0.85), 6.0, Pal.GOLD_DEEP if s < book.stars(hid) else Draw.alpha(Pal.INK_DARK, 0.25))


func _enter() -> void:
	App.set_state("HOME")
	var book := Progress.book(Save.data)
	var safe := UI.safe_area(12.0, 640.0)
	add_child(safe)
	var col := UI.vbox(10)
	safe.add_child(col)
	var head := UI.hbox(10)
	col.add_child(head)
	var back := UI.icon_button("home", 56.0, "secondary")
	back.name = "HomeButton"
	back.sound = "back"
	back.pressed.connect(func() -> void: App.go("home", {}))
	head.add_child(back)
	var title := UI.fit(UI.title("The hideout", 28, Pal.INK))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var go := UI.icon_button("grid", 56.0, "primary")
	go.name = "MapButton"
	go.pressed.connect(func() -> void: App.go("map", {}))
	head.add_child(go)
	var count := UI.label("%d of %d treasures   ·   %d stars" % [book.done_count(), book.heists().size(), book.total_stars()], 18, Pal.INK_SOFT, true)
	count.name = "TrophyCount"
	col.add_child(count)
	var body := UI.vbox(10)
	col.add_child(UI.scroll(body))
	var wall := Wall.new(book)
	wall.name = "TrophyWall"
	body.add_child(wall)


func on_back() -> bool:
	App.go("home", {})
	return true
