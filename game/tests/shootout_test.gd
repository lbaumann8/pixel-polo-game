extends RefCounted
## The penalty shootout (Shootout, MatchFlow, ShootoutBoard, SimFinish):
##   godot --headless --path game -- --test shootout
## A: the kicking orders (five different field players, never the keeper or a ROLLED man, the best
##    first, an ICE man closing). B: the coin toss goes both ways. C: whole shootouts played live
##    (your kicks shot, theirs at your bot keeper): the sides alternate from the toss, each taker in
##    his turn, over exactly when it's decided, the score and the box score untouched. D: sudden
##    death goes round the same five again. E: the line-up starts the kicks in the coaches' orders.
##    F: SIM TO END finishes one from the line-up or from halfway through, the kicks so far kept.
##    G: the match screen: the line-up show comes up after a level fourth, a tap skips it, START, every
##    kick has its intro, the tracker draws, a bot's match plays a shootout to full time.

const DT := 1.0 / 30.0

var r   # the test runner

func run(runner) -> void:
	r = runner
	print("shootout")
	_orders()
	_coin_toss()
	_live_shootouts()
	_sudden_death()
	_swaps()
	_round_breaks()
	_sim_finish()
	await _screen()

func _flow(seed_v: int) -> MatchFlow:
	return MatchFlow.new(League.make_team(2, 1), League.make_team(3, 1), seed_v, 2.0)

# ------------------------------------------------------------------ A: orders
func _orders() -> void:
	var t := League.make_team(2, 1)
	var o := Shootout.order(t)
	var field: Array = t.starters().slice(1)
	r.check(o.size() == field.size() and Shootout.kickers(o).size() == Shootout.ROUNDS, "A: every field player in the order, the first five kick (%d)" % o.size())
	var distinct := {}
	for p in Shootout.kickers(o):
		distinct[p] = true
	r.check(distinct.size() == Shootout.ROUNDS and not o.has(t.keeper()), "A: five different takers, never the keeper")
	var best: PoloPlayer = field[0]
	for p: PoloPlayer in field:
		if Shootout.rating(p) > Shootout.rating(best):
			best = p
	r.check(o[0] == best, "A: the best shooter kicks first")
	# a ROLLED man never kicks
	var t3 := League.make_team(2, 1)
	var top: PoloPlayer = Shootout.order(t3)[0]
	top.rolled = true
	var o4 := Shootout.order(t3)
	r.check(not o4.has(top) and Shootout.kickers(o4).size() == Shootout.ROUNDS, "A: a ROLLED man is out of it, the rest still make five")

# ------------------------------------------------------------------ B: the toss
func _coin_toss() -> void:
	var firsts := [0, 0]
	for i in 40:
		var f := _flow(100 + i)
		f._setup_shootout()
		firsts[f.state.so_first] += 1
	r.check(firsts[0] > 5 and firsts[1] > 5, "B: the coin toss sends either side first (%s)" % str(firsts))

# ------------------------------------------------------------------ C: whole shootouts
## One kick played out live: yours shot at a corner, theirs at your bot keeper. Returns its side.
func _kick(f: MatchFlow, rng: RandomNumberGenerator) -> int:
	var side := f.phase == MatchFlow.Phase.DEFENSE
	if not side:
		f.play.shoot_at(Vector2(Geo.GOAL_X, Geo.GOAL_Y + rng.randf_range(-1.3, 1.3)), rng.randf_range(0.6, 1.0))
		var t := 0.0
		while not f.play.over and t < 20.0:
			f.tick_attack(DT)
			t += DT
		f.attack_done()
		return 0
	f.auto_defense(0.5)
	f.defense_done()
	return 1

func _live_shootouts() -> void:
	var alternate := true
	var takers_ok := true
	var stops_ok := true
	var box_ok := true
	var counts_ok := true
	var played := 0
	var firsts := [0, 0]
	var lengths := {}
	var goals := 0
	var kicks := 0
	for i in 30:
		var f := _flow(300 + i)
		f.state.quarter = MatchState.QUARTERS
		f.state.score = [5, 5]
		f._setup_shootout()
		f.phase = MatchFlow.Phase.BREAK
		var before := [f.state.shots.duplicate(), f.state.saves.duplicate(), (f.state.shot_by[0] as Array).size()]
		var rng := RandomNumberGenerator.new()
		rng.seed = 900 + i
		f.break_done()
		firsts[f.state.so_first] += 1
		var expect := f.state.so_first
		var guard := 0
		while f.phase != MatchFlow.Phase.FINAL and guard < 60:
			guard += 1
			var side := 0 if f.phase == MatchFlow.Phase.ATTACK else 1
			if side != expect:
				alternate = false
			var n := int(f.state.kicks_taken()[side])
			if f.play.taker.player != Shootout.taker(f.so_order[side], n):
				takers_ok = false
			# never over early: before this kick it wasn't decided
			if Shootout.decided(f.state.shootout, f.state.kicks_taken()):
				stops_ok = false
			_kick(f, rng)
			expect = 1 - expect
		played += 1
		var tk := f.state.kicks_taken()
		lengths[maxi(int(tk[0]), int(tk[1]))] = int(lengths.get(maxi(int(tk[0]), int(tk[1])), 0)) + 1
		kicks += int(tk[0]) + int(tk[1])
		goals += int(f.state.shootout[0]) + int(f.state.shootout[1])
		if not Shootout.decided(f.state.shootout, tk) or f.state.winner() == -1 or f.state.score != [5, 5]:
			stops_ok = false
		for s in 2:
			if (f.state.kicks[s] as Array).count(true) != int(f.state.shootout[s]):
				counts_ok = false
		if f.state.shots != before[0] or f.state.saves != before[1] or (f.state.shot_by[0] as Array).size() != before[2]:
			box_ok = false
	r.check(played == 30, "C: 30 shootouts played to the end")
	r.check(alternate, "C: the sides take turns, from the coin toss's side (%s first)" % str(firsts))
	r.check(takers_ok, "C: every kick taken by the man whose turn it is in his side's order")
	r.check(stops_ok, "C: each over exactly when it's decided: a winner, the game score untouched")
	r.check(counts_ok, "C: the kick-by-kick record adds up to the shootout score")
	r.check(box_ok, "C: shootout kicks stay out of the box score (shots, saves)")
	print("  rounds to a result: %s; %.0f%% of kicks scored" % [str(lengths), 100.0 * goals / maxf(1.0, kicks)])
	r.check_between(goals / maxf(1.0, kicks), 0.4, 0.95, "C: kicks scored (live, both ways)")

# ------------------------------------------------------------------ D: sudden death
func _sudden_death() -> void:
	var f := _flow(41)
	f._setup_shootout()
	f.state.so_first = 0
	for k in 2 * Shootout.ROUNDS:
		f.state.kicks[k % 2].append(true)
		f.state.shootout[k % 2] += 1
	r.check(not Shootout.decided(f.state.shootout, f.state.kicks_taken()), "D: 5-5 after five each: on to sudden death")
	r.check(f.kick_side() == 0 and f.kick_taker(0) == f.so_order[0][0], "D: sudden death: round 6 is your first taker again")
	var info := f.kick_info()
	r.check(bool(info.sudden) and int(info.round) == 6 and not bool(info.win) and not bool(info.lose), "D: ...shown as SUDDEN DEATH, nothing settled by the first kick of a round")
	f.state.kicks[0].append(false)
	var their := f.kick_info()
	r.check(their.side == 1 and bool(their.win) and not bool(their.lose), "D: you missed: their 6th wins it if it goes in")
	f.state.kicks[1].append(false)
	f.state.kicks[0].append(true)
	f.state.shootout[0] += 1
	r.check(f.kick_taker(1) == f.so_order[1][1] and bool(f.kick_info().lose), "D: round 7: their 2nd taker again, and he must score")

# ------------------------------------------------------------------ E: the line-up
func _swaps() -> void:
	var f := _flow(52)
	f.state.quarter = MatchState.QUARTERS
	f.phase = MatchFlow.Phase.BREAK
	f.break_done()
	r.check(f.shootout_intro() and f.phase == MatchFlow.Phase.BREAK, "E: level after the fourth: the line-up, still a break")
	r.check(f.so_order[0] == Shootout.order(f.us) and f.so_order[1] == Shootout.order(f.them), "E: both sides kick in their coaches' orders")
	var first_side := f.state.so_first
	f.break_done()
	r.check(not f.shootout_intro() and f.play != null and f.play.shootout, "E: START: the first kick is in the water")
	if first_side == 0:
		r.check(f.play.taker.player == f.so_order[0][0], "E: ...your first taker takes it")

# ------------------------------------------------------------------ H: the round cards (so_breaks)
## The match screen's flow waits after every pair (a BREAK) and goes on with the right shooter;
## never mid-pair, never once it's settled; every kick counted once, nobody skipped or repeated.
func _round_breaks() -> void:
	var f := _flow(61)
	f.so_breaks = true
	f.state.quarter = MatchState.QUARTERS
	f.phase = MatchFlow.Phase.BREAK
	f.break_done()   # (the line-up)
	f.state.so_first = 1
	f.break_done()   # START: their first kick
	r.check(f.phase == MatchFlow.Phase.DEFENSE and f.play.taker.player == f.so_order[1][0], "H: START: the toss winner's first shooter")
	f._kick_done(1, true)
	r.check(f.phase == MatchFlow.Phase.ATTACK and f.play.taker.player == f.so_order[0][0], "H: no card mid-pair: your first shooter straight after")
	f._kick_done(0, false)
	r.check(f.shootout_break() and not f.shootout_intro() and f.rounds_done() == 1 and f.play == null, "H: the pair done: the round card (a break)")
	r.check(f.state.kicks == [[false], [true]] and f.state.shootout == [0, 1], "H: ...both kicks counted once")
	f.break_done()
	r.check(f.phase == MatchFlow.Phase.DEFENSE and f.play.taker.player == f.so_order[1][1], "H: CONTINUE: their second shooter, nobody skipped")
	# settled inside a pair: straight to full time, no card
	f.state.kicks = [[false, false, false], [true, true, true]]
	f.state.shootout = [0, 3]
	f._kick_done(0, false)   # (yours 4th... can't catch up: 0 + 1 < 3)
	f.state.kicks = [[false, false, false, false], [true, true, true]]
	r.check(f.phase == MatchFlow.Phase.FINAL, "H: settled: full time, no round card")
	# taker order through ten pairs with the cards in between: the five again and again
	var g := _flow(62)
	g.so_breaks = true
	g.state.quarter = MatchState.QUARTERS
	g.phase = MatchFlow.Phase.BREAK
	g.break_done()
	g.state.so_first = 0
	g.break_done()
	var ok := true
	for k in 10:
		for n in 2:
			var side := g.kick_side()
			if g.play == null or g.play.taker.player != Shootout.taker(g.so_order[side], k):
				ok = false
			g._kick_done(side, true)   # (always in: never settled)
		if not g.shootout_break() or g.rounds_done() != k + 1:
			ok = false
		g.break_done()
	r.check(ok, "H: ten pairs (sudden death too): each in order, a card after every pair")

# ------------------------------------------------------------------ F: SIM TO END
func _sim_finish() -> void:
	var ok_intro := 0
	var ok_mid := 0
	for i in 20:
		var f := _flow(600 + i)
		f.state.quarter = MatchState.QUARTERS
		f.state.clock = 0.0
		f.phase = MatchFlow.Phase.BREAK
		f.break_done()   # (the line-up)
		var res := SimFinish.run(f, false, 77 + i)
		if res.shootout and f.phase == MatchFlow.Phase.FINAL and f.state.winner() != -1 and Shootout.decided(f.state.shootout, f.state.kicks_taken()):
			ok_intro += 1
		# halfway through: three kicks taken, kept as they were
		var g := _flow(700 + i)
		g.state.quarter = MatchState.QUARTERS
		g._setup_shootout()
		g.state.so_first = 1
		g.phase = MatchFlow.Phase.BREAK
		g.break_done()
		g._kick_done(1, true)
		g._kick_done(0, false)
		g._kick_done(1, true)
		SimFinish.run(g, false, 91 + i)
		var k: Array = g.state.kicks
		if (k[1] as Array).slice(0, 2) == [true, true] and (k[0] as Array).slice(0, 1) == [false] and g.phase == MatchFlow.Phase.FINAL \
				and Shootout.decided(g.state.shootout, g.state.kicks_taken()) and absi(int(g.state.kicks_taken()[0]) - int(g.state.kicks_taken()[1])) <= 1:
			ok_mid += 1
	r.check(ok_intro == 20, "F: SIM TO END from the line-up: settled, a winner (%d / 20)" % ok_intro)
	r.check(ok_mid == 20, "F: ...from halfway through: the kicks so far kept, the turns kept (%d / 20)" % ok_mid)
	# from regulation: level at full time on the sim means a shootout, as in play
	var level := 0
	for i in 40:
		var f := _flow(800 + i)
		var res := SimFinish.run(f, false, 300 + i)
		if res.shootout:
			level += 1
			if not Shootout.decided(f.state.shootout, f.state.kicks_taken()) or f.state.score[0] != f.state.score[1]:
				level = -999
	r.check(level >= 0, "F: a game simmed to a draw is settled by a full shootout (%d of 40)" % maxi(0, level))

# ------------------------------------------------------------------ G: the screen
func _screen() -> void:
	Game.match_cfg = {"us": League.make_team(2, 1), "them": League.make_team(3, 1), "seed": 17, "minutes": 1.0, "autoplay": false}
	Game.goto("match", Game.match_cfg)
	await r.get_tree().process_frame
	var ms = Game.current_screen
	var f: MatchFlow = ms.flow
	f.state.quarter = MatchState.QUARTERS
	f.state.clock = 0.0
	f.state.score = [6, 6]
	f.play = null
	f.phase = MatchFlow.Phase.BREAK
	ms._process(DT)
	r.check(f.shootout_intro() and ms.so_card != null, "G: a level fourth: the shootout's line-up show comes up")
	ms.canvas.queue_redraw()
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	var card: ShootoutBoard.Lineup = ms.so_card
	r.check(not card.done() and card.start_rect.size.x == 0.0, "G: the show is running: no START yet")
	ms._press(Vector2(240, 135), 0)
	r.check(f.shootout_intro() and not card.done(), "G: a tap in the first moment does nothing (a tap left over from the 4th)")
	for i in 20:
		ms._process(DT)
	ms._press(Vector2(240, 135), 0)
	r.check(f.shootout_intro() and card.done(), "G: a tap skips the show, the kicks not started")
	ms.canvas.queue_redraw()
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	r.check(card.start_rect.size.x > 0.0, "G: START is drawn")
	ms._press(card.start_rect.get_center(), 0)
	r.check(not f.shootout_intro() and f.play != null and f.play.shootout, "G: START SHOOTOUT: the first kick")
	ms._process(DT)
	r.check(ms.kick_hold > 0.0 and not ms.kick_now.is_empty() and int(ms.kick_now.round) == 1, "G: each kick opens on its intro (ROUND 1), the ball dead")
	var held_at: Vector2 = f.play.ball.pos
	for i in 10:
		ms._process(DT)
	r.check(f.play.ball.pos == held_at and not f.play.over, "G: ...nothing moves under it")
	ms._press(Vector2(10, 200), 0)
	r.check(ms.kick_hold == 0.0, "G: a tap gets on with it")
	# the pair played out by hand: then the round card, its results, CONTINUE
	f._kick_done(f.kick_side(), true)
	ms._process(DT)
	f._kick_done(f.kick_side(), false)
	ms._process(DT)
	r.check(f.shootout_break() and ms.so_card != null and ms.so_card.rnd == 1 and ms.so_card.results.size() == 2,
		"G: after the first pair: the round card with both results (%s)" % [ms.so_card.results if ms.so_card != null else "none"])
	var kicks_then := str(f.state.kicks)
	for i in 30:
		ms._process(DT)
	r.check(str(f.state.kicks) == kicks_then and f.shootout_break(), "G: nothing shot while the card's up")
	ms._press(Vector2(240, 135), 0)
	r.check(ms.so_card.done(), "G: a tap skips its animation")
	ms.canvas.queue_redraw()
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	ms._press(ms.so_card.start_rect.get_center(), 0)
	ms._process(DT)
	r.check(not f.shootout_break() and f.play != null and f.play.shootout and int(ms.kick_now.get("round", 0)) == 2, "G: CONTINUE: round 2's first kick")
	ms.canvas.queue_redraw()
	await r.get_tree().process_frame
	# the rest by the bot, to full time
	ms.autoplay = true
	f.auto_keeper = 0.5
	var guard := 0
	while f.phase != MatchFlow.Phase.FINAL and guard < 6000:
		guard += 1
		ms._process(DT)
		if guard % 60 == 0:
			ms.canvas.queue_redraw()
			await r.get_tree().process_frame
	r.check(f.phase == MatchFlow.Phase.FINAL and f.state.winner() != -1 and f.state.score == [6, 6],
		"G: the shootout plays out on the screen to full time: %d-%d on penalties" % [int(f.state.shootout[0]), int(f.state.shootout[1])])
	ms._process(DT)
	r.check(ms.results != null, "G: the full-time panel comes up")
	# a bot's whole match: the line-up starts itself
	Game.match_cfg = {"us": League.make_team(2, 1), "them": League.make_team(3, 1), "seed": 18, "minutes": 1.0, "autoplay": true}
	Game.goto("match", Game.match_cfg)
	await r.get_tree().process_frame
	ms = Game.current_screen
	f = ms.flow
	f.state.quarter = MatchState.QUARTERS
	f.state.clock = 0.0
	f.state.score = [3, 3]
	f.play = null
	f.phase = MatchFlow.Phase.BREAK
	guard = 0
	while f.phase != MatchFlow.Phase.FINAL and guard < 6000:
		guard += 1
		ms._process(DT)
	r.check(f.phase == MatchFlow.Phase.FINAL and f.state.winner() != -1, "G: autoplay starts the line-up itself and plays it out")
	# DEV's SHOOTOUT TESTING: a match that opens at a level full time, straight into the shootout
	Game.match_cfg = {"us": League.make_team(2, 1), "them": League.make_team(3, 1), "seed": 19, "minutes": 1.0, "autoplay": true,
		"intro": false, "shootout": true, "exit": "dev_settings"}
	Game.goto("match", Game.match_cfg)
	await r.get_tree().process_frame
	ms = Game.current_screen
	f = ms.flow
	r.check(f.state.score[0] == f.state.score[1] and f.state.is_last_quarter() and f.phase == MatchFlow.Phase.BREAK, "G: SHOOTOUT TESTING opens level at full time")
	ms._process(DT)
	r.check(f.shootout_intro() and ms.so_card != null, "G: ...straight into the shootout's line-up show")
	guard = 0
	while f.phase != MatchFlow.Phase.FINAL and guard < 6000:
		guard += 1
		ms._process(DT)
	r.check(f.phase == MatchFlow.Phase.FINAL and f.state.winner() != -1 and ms.exit_to == "dev_settings", "G: ...played out, CONTINUE back to DEV")
	# ...and its button on Developer Tools
	var was_dev: bool = Game.settings.get("dev_mode", false)
	Game.settings.dev_mode = true
	DevGate.try_unlock("8008")
	Game.goto("dev_settings")
	for i in 3:
		await r.get_tree().process_frame
	var btn: Button = Game.current_screen.find_child("ShootoutTesting", true, false)
	r.check(btn != null, "G: Developer Tools has SHOOTOUT TESTING")
	if btn != null:
		btn.pressed.emit()
		await r.get_tree().process_frame
		ms = Game.current_screen
		r.check(Game.current_name == "match" and bool(Game.match_cfg.get("shootout", false)) and ms.flow.state.is_last_quarter(),
			"G: ...it opens a match at a level full time (%s)" % Game.current_name)
	Game.settings.dev_mode = was_dev
	DevGate.lock()
	Game.goto("title")
	await r.get_tree().process_frame

# ------------------------------------------------------------------ screenshots
## godot --path game --resolution 960x540 -- --test shootout_png <outdir>   (needs a window)
## The line-up (a swap picked), your kick's intro, their kick's intro with the stakes, the tracker
## mid-kick, sudden death, and the winning kick's show.
static func shots(runner, dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var tree: SceneTree = runner.get_tree()
	var save := func(name: String) -> void:
		await RenderingServer.frame_post_draw
		runner.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])
		print("  shot ", name)
	var wait := func(secs: float) -> void:
		var n := 0.0
		while n < secs:
			await tree.process_frame
			n += 1.0 / 60.0
	Game.match_cfg = {"us": League.make_team(2, 1), "them": League.make_team(3, 1), "seed": 23, "minutes": 1.0, "autoplay": false, "intro": false}
	Game.goto("match", Game.match_cfg)
	await tree.process_frame
	var ms = Game.current_screen
	var f: MatchFlow = ms.flow
	f.state.quarter = MatchState.QUARTERS
	f.state.clock = 0.0
	f.state.score = [7, 7]
	f.play = null
	f.phase = MatchFlow.Phase.BREAK
	await wait.call(0.1)
	f.state.so_first = 1
	# the show's beats: the sweep, the slam, the flash's tail, the coin up, its call, the card coming, done
	for at in [0.2, 0.36, 0.5, 1.5, 2.1, 2.62, 3.4]:
		ms.so_card.age = at
		await tree.process_frame
		await save.call("1_show_%04d" % int(at * 1000))
	# their first kick (they won the toss): its intro
	ms._start_shootout()
	await wait.call(0.35)
	await save.call("3_their_kick_intro")
	ms.kick_hold = 0.0
	# yours: 0-1 down after their goal, your kick intro and the tracker
	f._kick_done(1, true)
	await wait.call(0.35)
	await save.call("4_your_kick_intro")
	ms.kick_hold = 0.0
	await wait.call(0.2)
	await save.call("5_your_kick_tracker")
	# 4-4 after five each: sudden death, their 6th (they kick first)
	f.state.kicks = [[true, true, false, true, true], [true, false, true, true, true]]
	f.state.shootout = [4, 4]
	f._next_kick()
	await wait.call(0.35)
	await save.call("6_sudden_death_intro")
	ms.kick_hold = 0.0
	f.state.kicks = [[true, true, false, true], [true, false, true, true, false]]
	f.state.shootout = [3, 3]
	f._next_kick()
	await wait.call(0.35)
	await save.call("7_score_to_win_intro")
	# your winning kick: the show
	ms.kick_hold = 0.0
	await wait.call(0.1)
	var p: Play = f.play
	p._finish("goal", "GOAL!", {"scorer": p.taker.player})
	f.events.append_array(p.events)
	p.events.clear()
	for e in f.events:
		if String(e.k) == "end":
			ms._on_play_end(e)
	f.events.clear()
	await wait.call(1.0)
	await save.call("8_winning_kick")
	# the penalty camera (PenaltyFx): your first kick aimed a while, then shot
	Game.match_cfg = {"us": League.make_team(2, 1), "them": League.make_team(3, 1), "seed": 29, "minutes": 1.0, "autoplay": false,
		"intro": false, "shootout": true}
	Game.goto("match", Game.match_cfg)
	await tree.process_frame
	ms = Game.current_screen
	f = ms.flow
	await wait.call(0.1)
	f.state.so_first = 0
	ms._start_shootout()
	await wait.call(0.1)
	ms.kick_hold = 0.0
	await wait.call(1.3)
	await save.call("9a_penalty_aim")
	var d := PlayBot.think(f.play, f.rng)
	if d.is_empty():
		d = {"target": Vector2(Geo.LENGTH, Geo.GOAL_Y + 0.6), "power": 1.0}
	f.play.throw(d.target, d.power)
	await tree.process_frame
	await save.call("9b_penalty_shot")
	await wait.call(0.12)
	await save.call("9c_penalty_lines")
	# a round card: yours in, theirs saved; the stamps, the rotation, the next pair up
	f.state.kicks = [[true], [false]]
	f.state.shootout = [1, 0]
	f.play = null
	f.phase = MatchFlow.Phase.BREAK
	ms.kick_hold = 0.0
	await tree.process_frame
	await tree.process_frame
	for at in [0.12, 0.45, 1.2, 1.85, 2.1, 2.6]:
		ms.so_card.age = at
		await tree.process_frame
		await save.call("10_round_%04d" % int(at * 1000))
	Game.goto("title")
	await tree.process_frame

# ------------------------------------------------------------------ measuring
## godot --headless --path game -- --test shootout_measure [n]
## How often kicks go in, by difficulty: theirs live at your bot keeper (0.3 / 0.5 / 0.7) beside the
## old card-and-duel's odds for the same keeper (KeeperDuel.setup), and yours by the bot (PlayBot)
## at their keeper.
static func measure(runner, n: int = 300) -> void:
	var us := League.make_team(2, 1)
	var them := League.make_team(2, 1)
	for lvl in [0.0, Difficulty.MEDIUM, 1.0]:
		var line := "  level %.2f:" % lvl
		for skill in [0.3, 0.5, 0.7]:
			var live := 0
			var old := 0
			for i in n:
				var f := MatchFlow.new(us, them, 5000 + i, 2.0, lvl)
				f._setup_shootout()
				f.auto_keeper = skill
				f._start_defense(Play.Kind.PENALTY, {"shootout": true, "taker": Shootout.taker(f.so_order[1], i)})
				f.auto_defense(skill)
				live += 1 if String(f.play.result.get("outcome", "")) == "goal" else 0
				var rng := RandomNumberGenerator.new()
				rng.seed = 7000 + i
				var d := KeeperDuel.new().setup(Shootout.taker(f.so_order[1], i), us.keeper(), Vector2(Geo.LENGTH - Geo.FIVE_M, Geo.GOAL_Y), 0.0, rng, lvl, true)
				var brng := RandomNumberGenerator.new()
				brng.seed = 9000 + i
				old += 1 if d.auto(skill, brng) == "goal" else 0
			line += "  keeper %.1f: theirs live %.0f%% (old %.0f%%)" % [skill, 100.0 * live / n, 100.0 * old / n]
		var mine := 0
		for i in n:
			var f := MatchFlow.new(us, them, 8000 + i, 2.0, lvl)
			f._setup_shootout()
			f._start_attack(Play.Kind.PENALTY, {"shootout": true, "taker": Shootout.taker(f.so_order[0], i)})
			var t := 0.0
			var think := 0.0
			while not f.play.over and t < 20.0:
				think -= DT
				if think <= 0.0:
					think = PlayBot.THINK_EVERY
					var dd := PlayBot.think(f.play, f.rng)
					if not dd.is_empty():
						f.play.throw(dd.target, dd.power)
				f.tick_attack(DT)
				t += DT
			mine += 1 if String(f.play.result.get("outcome", "")) == "goal" else 0
		line += "  | yours (bot) %.0f%%" % (100.0 * mine / n)
		print(line)
