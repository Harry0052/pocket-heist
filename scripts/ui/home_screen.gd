extends Screen
## Home: the title, the thief tiptoeing past a turning camera (and freezing in
## its cardboard box as the camera looks its way), one big PLAY/CONTINUE
## button, the hideout, and the settings.


class Sneak extends Control:
	var _t: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(0, 190)

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		var cell := minf(size.x / 7.0, 56.0)
		var x0 := (size.x - cell * 7.0) * 0.5
		var y := size.y * 0.6
		for i in 7:
			draw_rect(Rect2(x0 + i * cell, y - cell * 0.5, cell, cell), Pal.FLOOR if i % 2 == 0 else Pal.FLOOR.lightened(0.04))
		var calm := App.reduced_motion()
		# a camera on the wall above, sweeping down every few seconds
		var cam := Vector2(x0 + cell * 3.5, y - cell * 1.5)
		var looking := not calm and fmod(_t, 4.0) > 2.0
		if looking:
			for d in range(1, 2):
				for off in range(-1, 2):
					draw_rect(Rect2(x0 + (3 + off) * cell, y - cell * 0.5, cell, cell), Draw.alpha(Pal.GOLD, 0.3))
		HeistArt.camera(self, cam, cell, Vector2i(0, 1) if looking else Vector2i(1, 0), false)
		# the thief walks, but freezes in its box while the camera looks
		var k := 0.0 if calm else fmod(_t * 0.5, 7.0)
		var px := x0 + (0.5 + k) * cell
		var near := absf(px - cam.x) < cell * 1.6
		HeistArt.thief(self, Vector2(px, y), cell * 1.1, looking and near, false, _t)


func _enter() -> void:
	App.set_state("HOME")
	Audio.play_music("theme")
	var book := Progress.book(Save.data)
	var safe := UI.safe_area(16.0, 560.0)
	add_child(safe)
	var col := UI.vbox(12)
	safe.add_child(col)
	var top := UI.hbox(8)
	col.add_child(top)
	var badge := UI.badge("%d of %d heists" % [book.done_count(), book.heists().size()], Pal.NAVY_SOFT, Pal.INK, 17)
	badge.name = "ProgressBadge"
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(badge)
	top.add_child(UI.spacer(true))
	var settings := UI.icon_button("gear", 56.0, "secondary")
	settings.name = "SettingsButton"
	settings.pressed.connect(func() -> void: Panels.open_settings())
	top.add_child(settings)
	var logo := UI.vbox(0)
	logo.name = "Logo"
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(logo)
	logo.add_child(UI.snug(UI.fit(UI.title("POCKET", 62.0 / UI.text_scale, Pal.GOLD)), 0.8))
	logo.add_child(UI.snug(UI.fit(UI.title("HEIST", 62.0 / UI.text_scale, Pal.DANGER)), 0.8))
	var tag := UI.label("Plan it. Sneak it. Grab it.", 18, Pal.INK_SOFT, true)
	col.add_child(tag)
	col.add_child(Sneak.new())
	var started := book.done_count() > 0 or not (book.s["plans"] as Dictionary).is_empty()
	var play := UI.button("CONTINUE" if started else "PLAY", "primary", "play")
	play.name = "PlayButton"
	play.custom_minimum_size.y = 80
	play.pressed.connect(func() -> void:
		if book.done_count() == 0:
			App.go("heist", {"heist": str(book.heists()[0]["id"])})
		else:
			App.go("map", {}))
	col.add_child(play)
	Fx.rise_in(play, 0.05)
	var hide := UI.button("Hideout", "secondary", "star")
	hide.name = "HideoutButton"
	hide.custom_minimum_size.y = 64
	hide.pressed.connect(func() -> void: App.go("hideout", {}))
	col.add_child(hide)


func on_back() -> bool:
	return false
