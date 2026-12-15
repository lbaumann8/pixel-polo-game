extends RefCounted
## Screenshots of the VISUAL UPGRADES hub: the gallery locked, available and with some maxed, a
## card being picked, and a category's page before and just after a purchase.
##   godot --path game -- --test visual_hub_png <outdir> [WxH]   (needs a window)

static func run(runner, dir: String, shape: String = "1440x810") -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var wh := shape.split("x")
	runner.get_window().size = Vector2i(int(wh[0]), int(wh[1]))
	Store.reset_for_tests()
	var c := Career.new_game("GWU", "S", "H", 640)
	c.queue.clear()
	c.credits = 0
	Game.career = c
	Game.goto("visual_shop")
	await _snap(runner, dir, "HUB_LOCKED")
	Wallet.grant_yellow(c, 300, "T-SHOT")
	Game.goto("visual_shop")
	await _snap(runner, dir, "HUB_AVAILABLE")
	Wallet.grant_yellow(c, 3000, "T-SHOT")
	for id in ["crowd", "scoreboard", "pregame"]:
		while Store.looks.next_buy(id) > 0:
			Store.buy_tier(id)
	Store.buy_celeb(VisualUpgrades.WATER)
	Store.buy_arena(VisualUpgrades.ARENA_CHAMPIONSHIP)
	Store.buy_tier("broadcast")
	Game.goto("visual_shop")
	await _snap(runner, dir, "HUB_MIXED")
	Game.current_screen.picked = "arena"
	await _snap(runner, dir, "HUB_PICKED")
	Store.reset_for_tests()
	Wallet.grant_yellow(c, 600, "T-SHOT")
	Game.goto("upgrade_detail", {"cat": "scoreboard"})
	await _snap(runner, dir, "DETAIL_BEFORE")
	var d = Game.current_screen
	d.select(3)
	await _snap(runner, dir, "DETAIL_LOCKED_PREVIEW")
	d.select(2)
	d.do_buy("scoreboard")
	d.flash_at = Time.get_ticks_msec() - 200
	await _snap(runner, dir, "DETAIL_JUST_BOUGHT")
	while Store.looks.next_buy("scoreboard") > 0:
		Store.buy_tier("scoreboard")
	Game.goto("upgrade_detail", {"cat": "scoreboard"})
	await _snap(runner, dir, "DETAIL_MAXED")
	Game.goto("upgrade_detail", {"cat": "arena"})
	await _snap(runner, dir, "DETAIL_ARENA")
	Store.reset_for_tests()
	Game.career = null

static func _snap(runner, dir: String, name: String) -> void:
	for i in 6:
		await runner.get_tree().process_frame
	await RenderingServer.frame_post_draw
	runner.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])
