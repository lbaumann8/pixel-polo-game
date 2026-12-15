extends RefCounted
## Screenshots of the final seconds' big countdown (ClockCountdown.draw_big) in a real match:
## the shot clock's 3, 2, 1, BUZZER!, the quarter's, a STEAL! landing on a number, and a pause at 2.
## The match is stepped by hand, a 60 fps frame at a time, so each shot lands on a known moment.
##   godot --path game -- --test countdown_png <dir> [WxH]

const DT := 1.0 / 60.0

static func run(runner: Node, out: String, win := "") -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var tree := runner.get_tree()
	if win != "":
		var wh := win.split("x")
		runner.get_window().size = Vector2i(int(wh[0]), int(wh[1]))
		await tree.process_frame
	Game.match_cfg = {"us": League.make_team(2, 1), "them": League.make_team(3, 1), "seed": 11, "minutes": 2.0, "autoplay": true}
	Game.goto("match", Game.match_cfg)
	await tree.process_frame
	var ms = Game.current_screen
	var real := [0]
	ms.countdown_ms = func() -> int: return real[0]
	ms.paused = true   # (only _tick moves it from here on)
	# to our own possession, ball in hand; then hands off (nothing ends it but the clock)
	for _i in 60 * 60:
		_tick(ms, real)
		if ms.flow.phase == MatchFlow.Phase.ATTACK and ms.flow.play != null and ms.flow.play.holder != null and ms.flow.play.elapsed > 1.5:
			break
	ms.autoplay = false
	var p: Play = ms.flow.play
	print("  at Q%d %.1f, phase %d" % [ms.flow.state.quarter, ms.flow.state.clock, ms.flow.phase])
	# 1. the shot clock: 3, 2, 1, BUZZER! (again on a later possession if something resets it)
	var marks := {}
	for attempt in 6:
		p = ms.flow.play
		p.shot_clock = 3.04
		var f := 0
		var last := p.shot_clock
		while f < 60 * 15:
			_tick(ms, real)
			f += 1
			var cd: ClockCountdown = ms.countdown
			if ms.flow.play != p or p.shot_clock > last + 1.0:
				print("    reset mid-countdown (attempt %d): shot %.2f, big %d, banner %s" % [attempt, p.shot_clock, cd.big_s, ms.banner.text()])
				if not marks.has("reset"):
					marks["reset"] = true
					await _shot(runner, ms, out, "sc_reset", "after the reset: big %d" % cd.big_s)
				break
			last = p.shot_clock
			var key := ""
			if cd.buzzer_up():
				var a: float = cd.buzz_age
				for k in [[0.02, "b0_start"], [0.08, "b1_impact"], [0.13, "b2_bounce"], [0.4, "b3_hold"], [0.95, "b4_fade"]]:
					if a >= float(k[0]) and not marks.has(k[1]):
						key = k[1]
						break
			elif cd.big_s > 0:
				var a: float = cd.big_age
				for k in [[0.0, "start"], [0.04, "mid"], [0.07, "impact"], [0.11, "bounce"], [0.4, "hold"]]:
					var nm := "n%d_%s" % [cd.big_s, k[1]]
					if a >= float(k[0]) and not marks.has(nm):
						key = nm
						break
				if key == "" and cd.big_left < ClockCountdown.FADE and cd.big_left > 0.05 and not marks.has("n%d_fade" % cd.big_s):
					key = "n%d_fade" % cd.big_s
			if key != "":
				marks[key] = true
				await _shot(runner, ms, out, "sc_" + key, "shot %.2f big %d age %.2f left %.2f buzz %.2f" % [p.shot_clock, cd.big_s, cd.big_age, cd.big_left, cd.buzz_age])
			if marks.has("b4_fade"):
				break
		if marks.has("b4_fade"):
			break
		ms.autoplay = true
		for _i in 60 * 30:
			_tick(ms, real)
			if ms.flow.phase == MatchFlow.Phase.ATTACK and ms.flow.play != null and not ms.flow.play.over and ms.flow.play.holder != null and ms.flow.play.elapsed > 1.5 and ms.flow.play.man_up <= 0.0:
				break
		ms.autoplay = false
	# 2. the quarter: on the next possession, the game clock to 3
	for _i in 60 * 30:
		_tick(ms, real)
		if ms.flow.phase in [MatchFlow.Phase.ATTACK, MatchFlow.Phase.DEFENSE] and ms.flow.play != null and not ms.flow.play.over and ms.flow.play.elapsed > 1.0:
			break
	p = ms.flow.play
	ms.autoplay = false
	p.shot_clock = 25.0
	ms.flow.state.clock = 3.04
	marks = {}
	for _i in 60 * 5:
		_tick(ms, real)
		var cd: ClockCountdown = ms.countdown
		var key := ""
		if cd.buzzer_up():
			for k in [[0.09, "qb_impact"], [0.4, "qb_hold"]]:
				if cd.buzz_age >= float(k[0]) and not marks.has(k[1]):
					key = k[1]
					break
		elif cd.big_s > 0 and cd.big_age >= 0.4 and not marks.has("q%d" % cd.big_s):
			key = "q%d" % cd.big_s
		if key != "":
			marks[key] = true
			await _shot(runner, ms, out, "q_" + key, "clock %.2f big %d" % [ms.flow.state.clock, cd.big_s])
		if marks.has("qb_hold"):
			break
	print("  done")

## One 60 fps frame of the match, as the screen's own _process runs it.
static func _tick(ms, real: Array) -> void:
	real[0] += 17
	ms.paused = false
	ms._process(DT)
	ms.paused = true

static func _shot(runner: Node, ms, out: String, name: String, note: String) -> void:
	ms.canvas.queue_redraw()
	await RenderingServer.frame_post_draw
	runner.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("  shot %s  (%s)" % [name, note])
