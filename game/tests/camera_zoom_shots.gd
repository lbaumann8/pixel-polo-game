extends RefCounted
## Screenshots comparing the match camera's play zoom: a real home match at each POOL ARENA level,
## paused mid-attack, shot at several zooms, on a 16:9 screen and a modern phone's 19.5:9.
##   godot --path game -- --test camera_zoom_png <outdir>   (needs a window)

## [name, zoom, far reach, near reach]: the original camera, then the new one
const CAMS := [["old", 1.0, 2.6, 1.6], ["new", PoolView.PLAY_ZOOM, PoolView.FAR_REACH, PoolView.NEAR_REACH]]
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
			var focus: Vector2 = ms.view.attack_frame(ms.flow.play) if ms.flow.play != null else Vector2(24.0, 10.0)
			for spot in [["PLAY", focus], ["TOP", Vector2(26.0, 4.0)], ["LOW", Vector2(26.0, 17.0)]]:
				for cm in CAMS:
					var v: PoolView = ms.view
					v.zoom = cm[1]
					v.zoom_to = cm[1]
					var vis := v.visible_size()
					var f: Vector2 = spot[1] if spot[0] != "PLAY" else v.attack_frame(ms.flow.play) if ms.flow.play != null else spot[1]
					v.cam = Vector2(
						PoolView._clamp_or_centre(f.x - vis.x * 0.5, -2.3, Geo.LENGTH + 2.3 - vis.x),
						PoolView._clamp_or_centre(f.y - vis.y * 0.5, -float(cm[2]), Geo.WIDTH + float(cm[3]) - vis.y))
					ms.canvas.queue_redraw()
					await _snap(runner, dir, "%s_L%d_%s_%s" % [scr[0], lvl, spot[0], cm[0]])
	Store.reset_for_tests()
	Game.career = null
	Game.goto("title")

static func _snap(runner, dir: String, name: String) -> void:
	for i in 3:
		await runner.get_tree().process_frame
	await RenderingServer.frame_post_draw
	runner.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])
