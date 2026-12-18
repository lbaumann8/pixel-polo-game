extends RefCounted
## Screenshot tour of the postgame HOT star reveal: a real career game's summary on its reveal. Needs a window:
##   godot --path game -- --test hot_reveal_png <dir>

static func run(runner: Node, out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var tree := runner.get_tree()
	Store.reset_for_tests()
	var c := Career.new_game("CULA", "Shot", "Coach", 4)
	Game.career = c
	# a real game: one man heats up
	var st := MatchState.new()
	st.score = [6, 3]
	var scorer: PoloPlayer = c.team().starters()[3]
	scorer.form = [1, 1]
	scorer.heat = 0
	for _i in 4:
		st.goal_by[0].append(scorer)
		st.shot_by[0].append(scorer)
	c.last_summary = c.finish_my_game(st.box(c.team(), c.opponent()))
	Store.starter_offered = true
	Game.goto("game_summary")
	await tree.create_timer(0.5).timeout
	var scr = Game.current_screen
	await _shot(runner, out, "hr_summary_final")
	scr.tap(Vector2(10, 10))
	await tree.process_frame
	var card: ProgressCard = scr.reveal.card
	card.motion = true
	card.instant = false
	card.cont.visible = false
	card.set_process(false)
	for step in [["hr_unlock_front", 0.3], ["hr_unlock_heat", card._start("heat") + 1.2], ["hr_unlock_erupt", card._start("erupt") + 0.1],
			["hr_unlock_slam", card._start("slam") + 0.15], ["hr_unlock_landed", card.land_t() + 0.05], ["hr_unlock_done", card.total]]:
		card.t = float(step[1])
		if card.t >= card.total:
			card._show_continue()
		card.queue_redraw()
		await _shot(runner, out, String(step[0]))
	card.cont.pressed.emit()
	await tree.create_timer(1.0).timeout
	await _shot(runner, out, "hr_summary_points")
	Game.career = null
	Game.goto("title")

static func _shot(runner: Node, out: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	runner.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("  shot ", name)
