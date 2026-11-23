extends RefCounted
## LEARN WP's +2 wallet animation on the TUTORIAL COMPLETE! card (learn_done) and its DEV preview.
##   godot --headless --path game -- --test learn_reward
##   godot --path game --resolution 960x540 -- --test learn_reward_png <dir>   (frames: needs a window)

func run(r) -> void:
	var tree: SceneTree = r.get_tree()
	var paid0 := Store.learn_paid
	var done0: Array = Store.learn_done.duplicate()
	var bal0 := Wallet.yellow(Game.career)
	var s = await _open(tree, bal0)
	r.check(s != null and s.preview, "R1: the preview opens the completion card")
	if s == null:
		return
	r.check(s.landed == 2 and s.wallet_from == bal0, "R2: no motion: the wallet shows the full +2 at once (%d from %d)" % [s.landed, s.wallet_from])
	s.motion = true
	s._replay_anim()
	r.check(s.landed == 0, "R3: REPLAY starts the wallet over")
	var seen: Array = []
	while s.t < s._land_t(1) + 0.5:
		s._process(1.0 / 60.0)
		if seen.is_empty() or seen[-1] != s.landed:
			seen.append(s.landed)
	r.check(seen == [0, 1, 2], "R4: the coins land one at a time %s" % str(seen))
	r.check(Store.learn_paid == paid0 and Store.learn_done == done0 and Wallet.yellow(Game.career) == bal0,
		"R5: the preview pays and records nothing")
	r.check(s.get_node_or_null("DoneButtons/Replay") != null and s.get_node_or_null("DoneButtons/ToHub") != null,
		"R6: REPLAY and NEXT")

static func _open(tree: SceneTree, bal: int):
	var res := {"first": true, "paid": 2, "count": 1, "total": LearnProgress.total(), "earned": 2}
	Game.goto("learn_done", {"id": String(LearnWP.ids()[0]), "result": res, "preview": true, "wallet_from": bal})
	await tree.create_timer(0.3).timeout
	return Game.current_screen if Game.current_screen != null and Game.current_screen.has_method("_replay_anim") else null

static func shots(runner, out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var tree: SceneTree = runner.get_tree()
	var s = await _open(tree, 37)
	if s == null:
		print("  no learn_done screen")
		return
	s.motion = true
	s._replay_anim()
	s.set_process(false)
	var times := [["lr_1_open", 0.2], ["lr_2_reward", 0.8], ["lr_3_fly1", 1.1], ["lr_4_fly2", 1.35],
		["lr_5_land1", s._land_t(0) + 0.05], ["lr_6_land2", s._land_t(1) + 0.05], ["lr_7_float", s._land_t(1) + 0.6], ["lr_8_end", 3.5]]
	for shot in times:
		while s.t < float(shot[1]):
			s._process(1.0 / 60.0)
		await RenderingServer.frame_post_draw
		runner.get_viewport().get_texture().get_image().save_png(out.path_join(String(shot[0]) + ".png"))
		print("  shot ", shot[0])
