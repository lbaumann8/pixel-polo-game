extends RefCounted
## Screenshots of DEV's PERM 6 ON 5 tests on the real match screen (match_cfg "short_test", as the
## Developer Tools buttons start them): THEY'RE SHORT (your permanent 6 on 5, then their 5 on 6) and
## YOU'RE SHORT (their permanent 6 on 5 on you, then your 5 on 6). Needs a window:
##   godot --path game --resolution 960x540 -- --test short_handed_png <dir>

static func run(runner: Node, out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var tree := runner.get_tree()
	for who in ["them", "us"]:
		var cfg := {"us": League.make_team(2, 1), "them": League.make_team(3, 1), "seed": 7, "career": false,
			"home": true, "intro": false, "minutes": 2.0, "exit": "dev_settings", "short_test": who, "autoplay": true}
		Game.match_cfg = cfg
		Game.goto("match", cfg)
		await tree.create_timer(0.3).timeout
		var screen = Game.current_screen
		var flow: MatchFlow = screen.flow
		for k in 2:
			var p := flow.play
			for at in [2.0, 6.0]:
				await tree.create_timer(at - (2.0 if at > 2.0 else 0.0)).timeout
				var name := "%s_%s_%d" % [who, "attack" if flow.phase == MatchFlow.Phase.ATTACK else "defense", int(at)]
				if flow.play != null:
					var q := flow.play
					print("    %s: perm %s, man_up %.0f, attack_short %s, CALL DROP %s, push-in %s, formation %s" % [name,
						q.perm_on(), q.man_up, q.attack_short(), FormationBar.shown(flow), screen._man_up_on(),
						DefenseFormation.NAMES[q.formation]])
				await RenderingServer.frame_post_draw
				runner.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
			# the other end
			if k == 0:
				if flow.phase == MatchFlow.Phase.ATTACK or (p != null and not p.defending):
					flow._start_defense(Play.Kind.HALF_COURT)
				else:
					flow._start_attack(Play.Kind.HALF_COURT)
	print("  short-handed shots done")
