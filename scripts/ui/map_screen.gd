extends Screen
## The heist map: every heist, set by set, with the stars earned; the next
## one opens when the one before is escaped. The hideout shows the trophies.


class HeistCard extends Button:
	var book: HeistBook
	var hid: String

	func _init(b: HeistBook, p: String) -> void:
		book = b
		hid = p
		flat = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(100, 108)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _draw() -> void:
		var open := book.unlocked(hid)
		var r := Rect2(Vector2.ZERO, size)
		Draw.rounded_rect(self, r, Pal.NAVY_SOFT if open else Pal.NAVY_DEEP, 16.0)
		if open and not book.done(hid):
			Draw.rounded_outline(self, r.grow(-1), Pal.GOLD, 16.0, 2.5)
		var f := UI.font_display
		if f == null:
			return
		Draw.text(self, f, Vector2(size.x * 0.5, 30), str(book.index_of(hid) + 1), 28, Pal.INK if open else Pal.INK_SOFT)
		if book.done(hid):
			for i in 3:
				Draw.star(self, Vector2(size.x * 0.5 + (i - 1) * 22.0, size.y - 26), 9.0, Pal.GOLD if i < book.stars(hid) else Color(1, 1, 1, 0.18))
		elif not open:
			draw_set_transform(Vector2(size.x * 0.5 - 12, size.y - 40), 0.0, Vector2.ONE)
			KitIcon.paint(self, "lock", Pal.INK_SOFT)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _enter() -> void:
	App.set_state("HOME")
	Audio.play_music("theme")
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
	var title := UI.fit(UI.title("Heists", 28, Pal.INK))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var hide := UI.icon_button("star", 56.0, "secondary")
	hide.name = "HideoutButton"
	hide.tooltip_text = "Hideout"
	hide.pressed.connect(func() -> void: App.go("hideout", {}))
	head.add_child(hide)
	var count := UI.label("%d of %d heists   ·   %d stars" % [book.done_count(), book.heists().size(), book.total_stars()], 18, Pal.INK_SOFT, true)
	count.name = "HeistCount"
	col.add_child(count)
	var body := UI.vbox(12)
	col.add_child(UI.scroll(body))
	var first := ""
	for st in GameData.db()["sets"]:
		body.add_child(UI.label(str(st["name"]), 22, Pal.GOLD, true))
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		body.add_child(grid)
		for h in book.heists():
			if str(h["set"]) != str(st["id"]):
				continue
			var hid := str(h["id"])
			var box := UI.vbox(4)
			box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var card := HeistCard.new(book, hid)
			card.name = "Heist%dButton" % (book.index_of(hid) + 1)
			card.disabled = not book.unlocked(hid)
			card.pressed.connect(func() -> void: App.go("heist", {"heist": hid}))
			box.add_child(card)
			var l := UI.label(str(h["name"]) if book.unlocked(hid) else "Locked", 16, Pal.INK if book.unlocked(hid) else Pal.INK_SOFT, true)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = 60
			box.add_child(l)
			grid.add_child(box)
			if first == "" and book.unlocked(hid) and not book.done(hid):
				first = hid
	var target := first if first != "" else str(book.heists()[0]["id"])
	var go := UI.button("Plan heist %d" % (book.index_of(target) + 1), "primary", "play")
	go.name = "PlayNextButton"
	go.custom_minimum_size.y = 64
	go.pressed.connect(func() -> void: App.go("heist", {"heist": target}))
	col.add_child(go)


func on_back() -> bool:
	App.go("home", {})
	return true
