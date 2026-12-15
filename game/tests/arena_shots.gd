extends RefCounted
## Screenshots of POOL ARENA: the gallery, its page at every level (the fixed spot), the PREVIEW
## tour, and real matches (home at each level, away, a neutral site) with the arena equipped.
##   godot --path game --resolution 960x540 -- --test arena_png <outdir>   (needs a window)

static func run(runner, dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	runner.get_window().size = Vector2i(1440, 810)
	Store.reset_for_tests()
	var c := Career.new_game("CULA", "S", "H", 640)
	c.queue.clear()
	# (a screenshot's own made-up titles, so Level 3's banners have something to hang: never a save)
	var conf := String(c.team().conf)
	c.champions_log.append({"season": "2026-27", "conf": {conf: c.school}, "nat": ""})
	c.champions_log.append({"season": "2027-28", "conf": {conf: c.school}, "nat": c.school})
	Game.career = c
	Store.bank.credit(2000, "T-SHOT")
	Store.looks.buy_arena(VisualUpgrades.ARENA_TEAM, c)
	Game.goto("visual_shop")
	await _snap(runner, dir, "GALLERY")
	Game.goto("upgrade_detail", {"cat": "arena"})
	for i in 4:
		await runner.get_tree().process_frame
	var d = Game.current_screen
	for n in range(1, 5):
		d.select(n)
		for i in 10:
			await runner.get_tree().process_frame
		await _snap(runner, dir, "PAGE_L%d_FULL" % (n - 1))
	d.toggle_arena_view()
	for n in range(1, 5):
		d.select(n)
		for i in 10:
			await runner.get_tree().process_frame
		await _snap(runner, dir, "PAGE_L%d_GAME" % (n - 1))
	d.toggle_arena_view()
	# the real pregame reveal, in a home match at each level (the entrance's own clock held)
	for lvl in [0, 1, 2, 3]:
		Store.looks.arenas = [maxi(lvl, 1)]
		Store.looks.arena = lvl
		var cfg := {"us": VisualUpgrades.preview_team(c, c.school), "them": VisualUpgrades.preview_team(c, VisualUpgrades.preview_rival_id(c)), "seed": 5, "career": true,
			"home": true, "neutral": false, "intro": true, "minutes": 2.0}
		Game.goto("match", cfg)
		for i in 4:
			await runner.get_tree().process_frame
		var ms = Game.current_screen
		for at in [3.2, 4.5, 5.4]:
			ms.intro.hold = at + ms.intro.lead()
			for i in 3:
				await runner.get_tree().process_frame
			await _snap(runner, dir, "REVEAL_L%d_%d" % [lvl, int(at * 10)])
	Game.goto("settings")
	await _snap(runner, dir, "SETTINGS")
	# real matches: your home pool at each level, then away and at a neutral site (Level 3 equipped)
	for lvl in 4:
		if lvl > 0:
			Store.looks.arenas = [lvl]
		Store.looks.arena = lvl
		await _match(runner, dir, c, true, false, "MATCH_HOME_L%d" % lvl)
	await _match(runner, dir, c, false, false, "MATCH_AWAY_L3")
	# frame time, vsync off: the same match at CLASSIC and at CHAMPIONSHIP (the stands, the boards,
	# the rafters and the deck all in the picture)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for lvl in [0, 3]:
		Store.looks.arena = lvl
		await _match(runner, "", c, true, false, "")
		var ms = Game.current_screen
		ms.paused = true   # (only the drawing: what the arena adds)
		ms.view.zoom = PoolView.PLAY_ZOOM
		ms.view.zoom_to = PoolView.PLAY_ZOOM
		ms.view.snap_to(Vector2(26.0, 4.0))
		for i in 30:
			await runner.get_tree().process_frame
		var t0 := Time.get_ticks_usec()
		for i in 300:
			ms.canvas.queue_redraw()
			await runner.get_tree().process_frame
		print("ARENA FRAME level %d: %.3f ms" % [lvl, (Time.get_ticks_usec() - t0) / 1000.0 / 300.0])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	await _match(runner, dir, c, true, true, "MATCH_NEUTRAL_L3")
	Store.reset_for_tests()
	Game.career = null
	Game.goto("title")

static func _match(runner, dir: String, c: Career, home: bool, neutral: bool, name: String) -> void:
	var cfg := {"us": VisualUpgrades.preview_team(c, c.school), "them": VisualUpgrades.preview_team(c, VisualUpgrades.preview_rival_id(c)), "seed": 5, "career": true,
		"home": home, "neutral": neutral, "autoplay": true, "intro": false, "minutes": 2.0}
	Game.goto("match", cfg)
	for i in 4:
		await runner.get_tree().process_frame
	var ms = Game.current_screen
	for i in 20:
		await runner.get_tree().process_frame
	ms.paused = true
	# the game's own close view (PLAY_ZOOM), framed as an attack on the right-hand goal: up by the
	# stands, then down by the near deck
	for spot in [["TOP", Vector2(26.0, 4.0)], ["LOW", Vector2(26.0, 17.0)]]:
		ms.view.zoom = PoolView.PLAY_ZOOM
		ms.view.zoom_to = PoolView.PLAY_ZOOM
		ms.view.snap_to(spot[1])
		ms.canvas.queue_redraw()
		await _snap(runner, dir, "%s_%s" % [name, spot[0]])
	# the sprint's wide look, the rafters in it
	ms.view.zoom = ms.view.width / ((Geo.LENGTH + PoolView.WIDE_MARGIN * 2.0) * PoolView.SX)
	ms.view.zoom_to = ms.view.zoom
	ms.view.snap_to(Vector2(Geo.HALF, Geo.GOAL_Y))
	ms.paused = true
	ms.canvas.queue_redraw()
	await _snap(runner, dir, name + "_WIDE")
	ms.paused = false

static func _snap(runner, dir: String, name: String) -> void:
	if name == "" or dir == "":
		return
	for i in 3:
		await runner.get_tree().process_frame
	await RenderingServer.frame_post_draw
	runner.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])
