extends RefCounted
## Screenshots: each Crowd Atmosphere level.
##   godot --path game -- --test goal_crowd_png <dir>   (needs a window)

static func run(runner, dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	runner.get_window().size = Vector2i(1440, 810)
	Game.settings.dev_mode = true
	Game.goto("visual_lab")
	for i in 3:
		await runner.get_tree().process_frame
	var lab = Game.current_screen
	lab.cat_i = VisualUpgrades.CATS.map(func(c): return c.id).find("crowd")
	lab._labels()
	for lv in [1, 2, 3]:
		lab.lv = lv
		lab.preview()
		lab.cheer = 0.0
		for i in 12:
			await runner.get_tree().process_frame
		await RenderingServer.frame_post_draw
		runner.get_viewport().get_texture().get_image().save_png("%s/crowd_%d.png" % [dir, lv])
	# GOALPOST FIRE BLAST (level 3), frames from the goal on
	lab.cat_i = 0
	lab._labels()
	lab.lv = 4
	lab.preview()
	var guard := 0
	while lab.goal_fx.show == null and guard < 600:
		guard += 1
		await runner.get_tree().process_frame
	for t in [0.05, 0.2, 0.45, 0.7, 0.85, 1.0, 1.3, 1.6, 1.85]:
		while lab.goal_fx.age() < t and lab.goal_fx.show != null:
			await runner.get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = runner.get_viewport().get_texture().get_image()
		img.save_png("%s/fire_%03d.png" % [dir, int(t * 100)])
		# the goal end, blown up (whole pixels) to judge the art
		var sz: Vector2i = img.get_size()
		var crop: Image = img.get_region(Rect2i(int(sz.x * 0.62), int(sz.y * 0.1), int(sz.x * 0.36), int(sz.y * 0.66)))
		crop.resize(crop.get_width() * 4, crop.get_height() * 4, Image.INTERPOLATE_NEAREST)
		crop.save_png("%s/fire_%03d_zoom.png" % [dir, int(t * 100)])
	Game.settings.dev_mode = false
