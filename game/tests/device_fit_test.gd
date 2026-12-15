extends RefCounted
## EVERY iPHONE AND iPAD: each player screen, a popup and the match HUD at every supported device's
## shape and safe area (a notch / the Dynamic Island at the sides, the home indicator below), held
## to the 480 x 270 page every screen was made on:
##   - a page that fits there without a scroll fits on every device without one;
##   - no button or text leaves the safe area (or the screen);
##   - no two buttons overlap that don't on the reference screen;
##   - the match's controls sit inside the safe area, and a real touch on PAUSE pauses
##     (touch positions land where they're drawn after the device's scaling).
## Needs a window (the shapes are real window sizes):
##   godot --path game -- --test device_fit [png dir]

## name, the window in points (landscape), its safe-area insets in points (left, top, right, bottom)
const DEVICES := [
	["iPhone SE", Vector2i(667, 375), Vector4(0, 0, 0, 0)],
	["iPhone 8 Plus", Vector2i(736, 414), Vector4(0, 0, 0, 0)],
	["iPhone 13 mini", Vector2i(812, 375), Vector4(50, 0, 50, 21)],
	["iPhone 11", Vector2i(896, 414), Vector4(48, 0, 48, 21)],
	["iPhone 15 Pro", Vector2i(852, 393), Vector4(59, 0, 59, 21)],
	["iPhone 16 Pro Max", Vector2i(956, 440), Vector4(62, 0, 62, 21)],
	["iPad mini", Vector2i(1133, 744), Vector4(0, 0, 0, 20)],
	["iPad 9th gen", Vector2i(1080, 810), Vector4(0, 0, 0, 0)],
	["iPad Air 11", Vector2i(1180, 820), Vector4(0, 0, 0, 20)],
	["iPad Pro 11", Vector2i(1194, 834), Vector4(0, 0, 0, 20)],
	["iPad Pro 13", Vector2i(1376, 1032), Vector4(0, 0, 0, 20)],
	["iPad window square", Vector2i(900, 900), Vector4(0, 0, 0, 20)],
	["iPad window tall", Vector2i(700, 1000), Vector4(0, 24, 0, 20)],
]

const SCREENS := ["title", "settings", "language", "careers", "new_career", "howto", "quick_match",
	"hub", "more", "roster", "recruiting", "schedule", "training", "conference", "top20",
	"news", "program", "coaching", "records", "awards", "trophy_room", "store", "visual_shop",
	"matchup", "scout", "roster_set", "player"]

const MAX_WIN := Vector2(1200, 720)   # (the shapes, scaled to fit this machine's screen)

static func run(runner, out: String = "") -> void:
	var tree: SceneTree = runner.get_tree()
	var kept: Dictionary = Game.settings.duplicate(true)
	Store.reset_for_tests()
	var c := Career.new_game("SJCU", "A", "B", 701)
	c.queue.clear()
	Game.career = c
	Loc.apply("en-US", false)
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	var problems: Array = []
	var notes: Array = []
	# the reference: 16:9, no safe area (the page every screen was made on)
	UI.sim_insets = Vector4.ZERO
	await _shape(tree, Vector2i(960, 540))
	var base := {}
	for scr in SCREENS:
		await _open(tree, scr, c)
		base[scr] = _measure(Game.current_screen)
	var only_dev := OS.get_environment("DEVICE_FIT_DEVICES")   # (comma-separated names: a subset)
	for dev in DEVICES:
		if only_dev != "" and not (String(dev[0]) in only_dev.split(",")):
			continue
		var pts: Vector2i = dev[1]
		var mw := MAX_WIN
		var mws := OS.get_environment("DEVICE_FIT_MAXWIN")   # ("W,H": a bigger window, closer to the device's own pixels)
		if mws.count(",") == 1:
			mw = Vector2(mws.split_floats(",")[0], mws.split_floats(",")[1])
		var k := minf(mw.x / pts.x, mw.y / pts.y)
		var win := Vector2i(roundi(pts.x * k), roundi(pts.y * k))
		var got := await _shape(tree, win)
		var kk := float(got.x) / pts.x
		var ins: Vector4 = dev[2]
		UI.sim_insets = ins * kk
		var tag := String(dev[0]).to_lower().replace(" ", "_")
		var page: Vector2 = runner.get_viewport().get_visible_rect().size
		var safe := UI.safe_rect(page)
		print("  %-20s window %dx%d -> page %.0fx%.0f, safe %s" % [dev[0], got.x, got.y, page.x, page.y, str(safe)])
		for scr in SCREENS:
			await _open(tree, scr, c)
			var sc = Game.current_screen
			var m := _measure(sc)
			var b: Dictionary = base[scr]
			var who := "%s/%s" % [dev[0], scr]
			if b.fits and not m.fits:
				problems.append("%s: SCROLLS (needs %.0f, has %.0f, at %.2f)" % [who, m.need, m.room, m.scale])
			if m.scale < 0.999:
				notes.append("%s: drawn at %.2f to fit" % [who, m.scale])
			if sc is BaseScreen and sc.zoom > 1.0:
				notes.append("%s: zoomed in %.2f (needs %.0f, has %.0f; base %s)" % [who, sc.zoom, m.need, m.room, "fits" if b.fits else "SCROLLS"])
			for o in m.outside:
				if not (o in b.outside):
					problems.append("%s: %s" % [who, o])
			for o in m.overlaps:
				if not (o in b.overlaps):
					problems.append("%s: overlap %s" % [who, o])
			if out != "":
				await RenderingServer.frame_post_draw
				runner.get_viewport().get_texture().get_image().save_png(out.path_join("%s_%s.png" % [tag, scr]))
		# a popup, tall: its buttons clear of the home indicator
		Game.goto("title")
		await _frames(tree, 6)
		var layer: Control = Game.dialog("A LONG POPUP", "Line one of a long message.\n".repeat(14), [["CANCEL", func(): pass], ["OK", func(): pass, "primary"]])
		await _frames(tree, 6)
		for n in layer.find_children("*", "Button", true, false):
			var bt := n as Button
			if not safe.encloses(bt.get_global_rect().grow(-0.5)):
				problems.append("%s/popup: %s outside the safe area %s" % [dev[0], bt.text, str(bt.get_global_rect())])
		if out != "":
			await RenderingServer.frame_post_draw
			runner.get_viewport().get_texture().get_image().save_png(out.path_join("%s__popup.png" % tag))
		layer.queue_free()
		await _frames(tree, 2)
		if OS.get_environment("DEVICE_FIT_NOMATCH") == "":   # (menus only)
			await _match(runner, tree, dev[0], tag, safe, out, problems, notes)
	UI.sim_insets = Vector4(-1, -1, -1, -1)
	await _shape(tree, Vector2i(1440, 810))
	for n in notes:
		print("  note: " + n)
	for p in problems:
		print("  DEVICE: " + p)
	runner.check(problems.is_empty(), "device fit: %d problem(s) over %d devices x %d screens" % [problems.size(), DEVICES.size(), SCREENS.size()])
	Game.settings = kept
	Loc.apply(Loc.startup_language(), false)
	Game.career = null
	Game.goto("title")

static func _shape(tree: SceneTree, win: Vector2i) -> Vector2i:
	DisplayServer.window_set_size(win)
	for _i in 6:
		await tree.process_frame
	return DisplayServer.window_get_size()

static func _frames(tree: SceneTree, n: int) -> void:
	for _i in n:
		await tree.process_frame

static func _open(tree: SceneTree, scr: String, c: Career) -> void:
	if OS.get_environment("DEVICE_FIT_TRACE") != "":
		print("    open " + scr)
	if scr == "player":
		Game.goto("player", {"id": (c.team().starters()[0] as PoloPlayer).id})
	else:
		Game.goto(scr)
	await _frames(tree, 10)

## The page as laid out: does it fit (no scroll), and what's outside the safe area / overlapping.
static func _measure(sc) -> Dictionary:
	var r := {"fits": true, "need": 0.0, "room": 0.0, "scale": 1.0, "outside": [], "overlaps": []}
	if sc is BaseScreen and sc.body != null and sc._holder != null:
		r.need = sc._content_size().y * sc.fit_scale
		r.room = sc._holder.size.y
		r.scale = sc.fit_scale
		var wneed: float = sc._content_size().x * sc.fit_scale
		r.fits = r.need <= r.room + 1.0 and wneed <= sc._holder.size.x + 1.0
	var vr: Rect2 = sc.get_viewport_rect()
	var safe := UI.safe_rect(vr.size)
	var buttons: Array = []
	for n in sc.find_children("*", "Control", true, false):
		var ct := n as Control
		if not ct.is_visible_in_tree():
			continue
		var interactive := ct is BaseButton or ct is LineEdit or ct is Range
		var text := ct is Label and String((ct as Label).text).strip_edges() != ""
		if not (interactive or text):
			continue
		var g := _visible_rect(ct)
		if not g.has_area():
			continue
		if g.size.x * g.size.y > vr.size.x * vr.size.y * 0.8:
			continue   # (a backdrop)
		if not safe.grow(1.0).encloses(g):
			r.outside.append("%s '%s' outside the safe area" % [ct.name, _txt(ct)])
		if ct is BaseButton:
			buttons.append([ct, g])
	for i in buttons.size():
		for j in range(i + 1, buttons.size()):
			var a: Control = buttons[i][0]
			var bb: Control = buttons[j][0]
			if a.is_ancestor_of(bb) or bb.is_ancestor_of(a):
				continue
			var x: Rect2 = (buttons[i][1] as Rect2).intersection(buttons[j][1])
			if x.size.x > 1.5 and x.size.y > 1.5:
				r.overlaps.append("'%s' x '%s'" % [_txt(a), _txt(bb)])
				if OS.get_environment("DEVICE_FIT_TRACE") != "":
					print("    overlap %s %s x %s %s" % [sc.get_path_to(a), str(buttons[i][1]), sc.get_path_to(bb), str(buttons[j][1])])
	return r

static func _txt(ct: Control) -> String:
	if ct is Button:
		return String((ct as Button).text).left(24)
	if ct is Label:
		return String((ct as Label).text).left(24)
	return String(ct.name)

## The part of `ct` you can see: cut to every scrolling or clipping parent.
static func _visible_rect(ct: Control) -> Rect2:
	var g := ct.get_global_rect()
	var p := ct.get_parent()
	while p != null:
		if p is Control and ((p as Control).clip_contents or p is ScrollContainer):
			g = g.intersection((p as Control).get_global_rect())
			if not g.has_area():
				return Rect2()
		p = p.get_parent()
	return g

# ------------------------------------------------------------------ the match
static func _match(runner, tree: SceneTree, dev: String, tag: String, safe: Rect2, out: String, problems: Array, notes_out: Array = []) -> void:
	var teams: Array = runner._teams()
	Game.match_cfg = {"us": teams[0], "them": teams[1], "seed": 31, "minutes": 3.0}
	Game.goto("match", Game.match_cfg)
	await _frames(tree, 20)
	var ms = Game.current_screen
	if ms.intro != null:
		ms.intro.skip()
		ms._end_intro()
	var page: Vector2 = ms.get_viewport_rect().size
	# your attack: the stick, DRIVE, PAUSE
	ms.flow._start_attack(Play.Kind.HALF_COURT)
	for _i in 30:
		ms._process(1.0 / 60.0)
	await _frames(tree, 3)
	var want := {"PAUSE": ms.pause_rect, "shot stick": ms.stick.area(), "DRIVE": ms.calls.button}
	if out != "":
		ms.paused = true
		await RenderingServer.frame_post_draw
		runner.get_viewport().get_texture().get_image().save_png(out.path_join("%s__match_attack.png" % tag))
		ms.paused = false
	# their attack: CALL DROP
	ms.flow._start_defense(Play.Kind.HALF_COURT)
	ms.flow.auto_keeper = 0.5
	ms.flow.play.drive_timer = 99.0
	for _i in 40:
		ms._process(1.0 / 60.0)
	await _frames(tree, 3)
	if not ms.fbar.rects.is_empty():
		want["CALL DROP"] = ms.fbar.rects[0]
	if out != "":
		ms.paused = true
		await RenderingServer.frame_post_draw
		runner.get_viewport().get_texture().get_image().save_png(out.path_join("%s__match_defense.png" % tag))
		ms.paused = false
	for k in want:
		var rr: Rect2 = want[k]
		if not rr.has_area():
			problems.append("%s/match: %s not laid out" % [dev, k])
		elif not safe.grow(1.0).encloses(rr):
			problems.append("%s/match: %s %s outside the safe area %s" % [dev, k, str(rr), str(safe)])
	# the pool keeps its shape (one metre is SX px along, SY across, on every device)
	if not is_equal_approx(ms.view.sx() / ms.view.sy(), PoolView.SX / PoolView.SY):
		problems.append("%s/match: the pool is stretched" % dev)
	# the camera's screen, through the tall-screen zoom, is the page
	var shown := Vector2(ms.view.width * ms.view.base, PoolView.HUD_H + (ms.view.height - PoolView.HUD_H) * ms.view.base)
	if absf(shown.x - page.x) > 0.5 or absf(shown.y - page.y) > 0.5:
		problems.append("%s/match: the camera shows %.0fx%.0f, the page is %.0fx%.0f" % [dev, shown.x, shown.y, page.x, page.y])
	# the same area of pool on every screen (within 6%: the zoom's rounding)
	var area: float = ms.view.visible_size().x * ms.view.visible_size().y
	var ref_area := (480.0 / PoolView.SX) * ((270.0 - PoolView.HUD_H) / PoolView.SY) / (PoolView.PLAY_ZOOM * PoolView.PLAY_ZOOM)
	if page.x <= 481.0 and ms.view.base < PoolView.ZOOM_CAP and absf(area / ref_area - 1.0) > 0.06:
		problems.append("%s/match: %.0f m2 of pool on screen, a 16:9 phone %.0f" % [dev, area, ref_area])
	if ms.view.base > 1.0:
		notes_out.append("%s/match: pool zoomed in %.2f (%.1f x %.1f m on screen)" % [dev, ms.view.base, ms.view.visible_size().x, ms.view.visible_size().y])
	# a real touch (window pixels, as the device sends it) on PAUSE pauses
	var at: Vector2 = runner.get_viewport().get_screen_transform() * ms.pause_rect.get_center()
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = at
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(tree, 3)
	var ev2 := ev.duplicate() as InputEventScreenTouch
	ev2.pressed = false
	Input.parse_input_event(ev2)
	await _frames(tree, 3)
	if not ms.paused:
		problems.append("%s/match: a touch at PAUSE (window %s) didn't pause" % [dev, str(at)])
	Game.match_cfg = {}
	Game.goto("title")
	await _frames(tree, 4)
	# (the pause menu, if any, goes with the screen)
	for n in Game.overlay.get_children():
		n.queue_free()
