extends RefCounted
## PLAYING SHORT's hazard screen (ShortNotice) on the real match screen: a team's fourth man
## ROLLED (three exclusions through MatchFlow._personal_foul) stops the match until the yellow
## RESUME: red MAN DOWN! for yours, green MAN UP! for theirs; every game it happens (two games
## each way here); not for a roll that leaves seven, not again for a fifth. Needs a window
## for the PNGs:
##   godot --path game --resolution 960x540 -- --test short_notice [png dir]

static func run(runner: Node, out: String) -> void:
	var tree := runner.get_tree()
	var fails := 0
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	for run_i in 4:
		var side := 1 if run_i % 2 == 0 else 0
		var game := run_i / 2 + 1
		var cfg := {"us": League.make_team(2, 1), "them": League.make_team(3, 1), "seed": 7, "career": false,
			"home": true, "intro": false, "minutes": 2.0, "exit": "dev_settings", "short_notice": true}
		Game.match_cfg = cfg
		Game.goto("match", cfg)
		await tree.create_timer(0.4).timeout
		var screen = Game.current_screen
		var flow: MatchFlow = screen.flow
		var team: PoloTeam = flow.us if side == 0 else flow.them
		flow._start_attack(Play.Kind.HALF_COURT)   # (in play: the sprint doesn't read the events)
		# three rolled the DEV way (still seven), then a fourth for real
		flow.play_short(side)
		var back: PoloPlayer = null
		for q: PoloPlayer in team.roster:
			if q.rolled and not q.is_keeper() and back == null:
				back = q
		back.rolled = false
		flow.state.pf[back.id] = 0
		var avail := func(): return team.roster.filter(func(q: PoloPlayer): return q.is_available()).size()
		var victim: PoloPlayer = null
		for q: PoloPlayer in team.starters():
			if not q.is_keeper() and q != back:
				victim = q
		# a roll that leaves seven: no screen
		fails += _check(avail.call() == PoloTeam.STARTERS, "game %d side %d: seven left before the roll" % [game, side])
		for i in 3:
			flow._personal_foul(victim, side)
		await tree.create_timer(0.3).timeout
		var card = screen.short_card
		fails += _check(card != null and is_instance_valid(card), "game %d side %d: the screen is up" % [game, side])
		fails += _check(card != null and card.mine == (side == 0), "game %d side %d: %s" % [game, side, "red MAN DOWN!" if side == 0 else "green MAN UP!"])
		fails += _check(screen.paused, "game %d side %d: the match is paused under it" % [game, side])
		await tree.create_timer(1.2).timeout
		if out != "" and game == 1:
			await RenderingServer.frame_post_draw
			runner.get_viewport().get_texture().get_image().save_png(out.path_join("short_notice_%s.png" % ("us" if side == 0 else "them")))
		if card != null:
			var b: Button = card.get_node("Resume")
			fails += _check(b.visible, "game %d side %d: RESUME showing" % [game, side])
			b.pressed.emit()
		await tree.process_frame
		await tree.process_frame
		fails += _check(not screen.paused and screen.short_card == null, "game %d side %d: RESUME carries on" % [game, side])
		# once a side
		var other: PoloPlayer = null
		for q: PoloPlayer in team.roster:
			if q.is_available() and not q.is_keeper():
				other = q
		if other != null:
			for i in 3:
				flow._personal_foul(other, side)
			await tree.create_timer(0.2).timeout
			fails += _check(screen.short_card == null and not screen.paused, "game %d side %d: a fifth roll, no second screen" % [game, side])
	print("short_notice: %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])

static func _check(ok: bool, what: String) -> int:
	print("  %s  %s" % ["ok  " if ok else "FAIL", what])
	return 0 if ok else 1
