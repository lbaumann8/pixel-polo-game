extends RefCounted
## Screenshots of the match arena for the camera / proportions pass: a real home match at each POOL
## ARENA level, paused mid-attack, through every camera state the world layer is drawn in (the
## close view, the sprint's wide look, halfway through the push in, a goal's zoom in, defending),
## on a 16:9 screen and a 19.5:9 phone.
##   godot --path game -- --test arena_polish_png <outdir>   (needs a window)

const SCREENS := [["169", Vector2i(1440, 810)], ["phone", Vector2i(1688, 780)]]

static func run(runner, dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	Store.reset_for_tests()
	var c := Career.new_game("CULA", "S", "H", 640)
	c.queue.clear()
	Game.career = c
	Store.bank.credit(2000, "T-SHOT")
	for scr in SCREENS:
		runner.get_window().size = scr[1]
		for lvl in 4:
			Store.looks.arenas = [maxi(lvl, 1)]
			Store.looks.arena = lvl
			var cfg := {"us": VisualUpgrades.preview_team(c, c.school), "them": VisualUpgrades.preview_team(c, VisualUpgrades.preview_rival_id(c)), "seed": 5, "career": true,
				"home": true, "neutral": false, "autoplay": true, "intro": false, "minutes": 2.0}
			Game.goto("match", cfg)
			for i in 4:
				await runner.get_tree().process_frame
			var ms = Game.current_screen
			var live := 0
			for i in 900:
				await runner.get_tree().process_frame
				live = live + 1 if ms.flow.phase == MatchFlow.Phase.ATTACK and ms.flow.play != null else 0
				if live > 150:
					break
			ms.paused = true
			var v: PoolView = ms.view
			var tag := "%s_L%d" % [scr[0], lvl]
			var close: Vector2 = v.attack_frame(ms.flow.play) if ms.flow.play != null else Vector2(24.0, 10.0)
			v.zoom_to = PoolView.PLAY_ZOOM
			v.snap_to(close)
			var end_cam := v.cam
			await _snap(runner, ms, dir, tag + "_PLAY")
			for k in [0.0, 0.5]:
				ArenaArt.reveal_view(v, k, end_cam, PoolView.PLAY_ZOOM)
				await _snap(runner, ms, dir, "%s_REVEAL%d" % [tag, int(k * 10)])
			v.wide(true)
			v.snap_to(Vector2(Geo.HALF, Geo.GOAL_Y))
			await _snap(runner, ms, dir, tag + "_WIDE")
			v.zoom_to = 1.3
			v.snap_to(Vector2(Geo.GOAL_X - 2.0, Geo.GOAL_Y))
			await _snap(runner, ms, dir, tag + "_GOALZOOM")
			v.mirror = true
			v.zoom_to = PoolView.PLAY_ZOOM
			v.snap_to(Vector2(26.0, 12.0))
			await _snap(runner, ms, dir, tag + "_DEF")
			v.mirror = false
	Store.reset_for_tests()
	Game.career = null
	Game.goto("title")

static func _snap(runner, ms, dir: String, name: String) -> void:
	ms.canvas.queue_redraw()
	for i in 3:
		await runner.get_tree().process_frame
	await RenderingServer.frame_post_draw
	runner.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])
