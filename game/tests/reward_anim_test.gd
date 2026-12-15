extends RefCounted
## UI improvements and reward animations:
##   SIM PAUSED      its board: crests, abbreviations and the score only (no quarter, no clock; a
##                   normal PAUSED keeps them), the three buttons as they were
##   POLO POINTS     every dynasty grant listed once (Wallet.unshown), never a purchase or a spend;
##                   PointsReward flies it into the balance once (the chip held back, then the real
##                   balance), rewards close together, a screen without the balance, a reopened
##                   screen never replaying it, the shared vault's spin never touching the list
##   COACHING CARD   PRAISE HIM now pays Polo Points once (CONFIRM twice pays nothing more), no card.
##                   The progression card itself (an older save's challenge settles with one): from
##                   his real before / after (XP, upgrades, HOT STAR PROGRESS), skipping step by
##                   step to the real final numbers, CONTINUE / confirm closing it; an older save's
##                   CHALLENGE HIM (made and missed) recording its card, saved and loaded
##   godot --headless --path game -- --test reward_anim

var r
var ce   # (the coaching events test: its career, player and game helpers)

func _frames(n: int = 2) -> void:
	for _i in n:
		await r.get_tree().process_frame

func run(runner) -> void:
	r = runner
	print("reward animations")
	ce = load("res://tests/coaching_events_test.gd").new()
	ce.r = runner
	ce.pg = load("res://tests/postgame_test.gd").new()
	Store.reset_for_tests()
	Game.progress = Progression.fresh()
	await _pause_board()
	_ledger()
	await _flight()
	await _praise()
	_challenge()
	await _hot_unlock()
	PointsReward.force_motion = false
	Wallet.unshown.clear()
	Game.career = null
	Store.reset_for_tests()

# ------------------------------------------------------------------ 1: SIM PAUSED
## The strings a pause board draws (UI.drawn_log), for `info`.
func _board_text(info: Dictionary) -> Array:
	var cv := UI.canvas(PauseMenu.W, 42, func(ci): PauseMenu._board(ci, info))
	Game.overlay.add_child(cv)
	UI.drawn_log = []
	await _frames(2)
	var log: Array = UI.drawn_log
	UI.drawn_log = null
	cv.queue_free()
	return log

func _pause_board() -> void:
	var us := League.make_team(2, 1)
	var them := League.make_team(3, 1)
	var info := {"us": us, "them": them, "score": [7, 5], "q": 3, "clock": "1:50", "shoot": false, "so": [0, 0]}
	var normal: Array = await _board_text(info)
	r.check(normal.has("Q3  1:50"), "1: PAUSED keeps the quarter and the clock (%s)" % str(normal))
	var sim := info.duplicate()
	sim["no_clock"] = true
	var lean: Array = await _board_text(sim)
	r.check(not lean.any(func(s): return String(s).begins_with("Q") or String(s).contains("1:50")), "1: SIM PAUSED: no quarter, no clock (%s)" % str(lean))
	r.check(lean.has(Scoreboard.abbr(us)) and lean.has(Scoreboard.abbr(them)), "1: ...both teams' abbreviations still there")
	var so := sim.duplicate()
	so["shoot"] = true
	so["so"] = [3, 2]
	r.check((await _board_text(so)).has("PENS 3-2"), "1: a shootout's tally stays (it's the score that decides it)")
	# the real SIM pause: the board flag, the three buttons, CONTINUE SIM as before
	Game.career = Career.new_game("WAGN", "A", "B", 77)
	var c := Game.career
	Game.match_cfg = {"us": c.team(), "them": c.opponent(), "career": true, "home": c.is_home(), "seed": 12, "minutes": 2.0}
	Game.goto("match", Game.match_cfg)
	await _frames(1)
	var ms = Game.current_screen
	var guard := 0
	while not (ms.flow.phase == MatchFlow.Phase.ATTACK or ms.flow.phase == MatchFlow.Phase.DEFENSE) and guard < 4000:
		ms._process(1.0 / 60.0)
		guard += 1
	ms.sim = true
	ms._sim_pause()
	await _frames(1)
	var layer: Node = Game.overlay.find_child("PauseMenu", false, false)
	var labels: Array = layer.find_children("*", "Button", true, false).map(func(b): return (b as Button).text) if layer != null else []
	r.check(labels == ["CONTINUE SIM", "RETURN TO GAME", "SIM TO END"], "1: SIM PAUSED's three buttons (%s)" % str(labels))
	r.check(layer != null and layer.find_child("MiniBoard", true, false) != null, "1: ...and its score board")
	UI.drawn_log = []
	(layer.find_child("MiniBoard", true, false) as CanvasItem).queue_redraw()
	await _frames(2)
	var drawn: Array = UI.drawn_log
	UI.drawn_log = null
	r.check(not drawn.any(func(s): return String(s).begins_with("Q%d" % int(ms.flow.state.quarter))), "1: the real SIM PAUSED board draws no quarter or clock (%s)" % str(drawn))
	for b in layer.find_children("*", "Button", true, false):
		if (b as Button).text == "CONTINUE SIM":
			(b as Button).pressed.emit()
	await _frames(1)
	r.check(ms.sim and not ms.paused, "1: CONTINUE SIM carries on, as before")
	Game.career = null
	for ch in Game.overlay.get_children():
		ch.queue_free()
	await _frames(1)

# ------------------------------------------------------------------ 2: the list
func _ledger() -> void:
	Wallet.unshown.clear()
	var c := Career.new_game("WAGN", "A", "B", 31)
	r.check(Wallet.unshown_for(c) == CreditRewards.SEASON_START, "2: a new dynasty's first season +15 is listed to fly (%d)" % Wallet.unshown_for(c))
	var e0 := c.pp_earned
	c.add_credits(8, "WIN")
	CreditRewards.season_start(c)   # (claimed already: pays and lists nothing)
	r.check(Wallet.unshown_for(c) == CreditRewards.SEASON_START + 8 and c.pp_earned == e0 + 8, "2: a win's +8 listed once, a claimed reward never")
	var v0 := Wallet.unshown_for(c)
	Store.bank.credit(500, "test-buy", "TEST PACK", "purchased")
	Wallet.spend_yellow(c, 3, "TEST SPEND")
	r.check(Wallet.unshown_for(c) == v0, "2: bought points and spends are never listed")
	var other := Career.new_game("SJCU", "C", "D", 32)
	r.check(Wallet.unshown_for(other) == CreditRewards.SEASON_START, "2: each dynasty's own list")
	r.check(Wallet.take_unshown(c, 5) == 5 and Wallet.unshown_for(c) == v0 - 5 and Wallet.take_unshown(c, 999) == v0 - 5 and Wallet.unshown_for(c) == 0, "2: taken off once, never more than there is")
	Game.sandbox = true
	c.add_credits(4, "PRACTICE")
	Game.sandbox = false
	r.check(Wallet.unshown_for(c) == 0, "2: a practice career's coins never fly")
	Wallet.unshown.clear()

# ------------------------------------------------------------------ 2: the flight
func _step(pr: PointsReward, secs: float, dt: float = 0.05) -> void:
	for _i in int(ceilf(secs / dt)):
		pr._process(dt)

## The balance on screen (the first one showing: the home screen keeps a hidden header's too).
func _chip() -> Button:
	if Game.current_screen == null:
		return null
	for b in Game.current_screen.find_children("YellowChip", "Button", true, false):
		if (b as Control).is_visible_in_tree():
			return b
	return null

func _flight() -> void:
	Wallet.unshown.clear()
	PointsReward.force_motion = true
	var c := Career.new_game("WAGN", "A", "B", 41)
	c.queue.clear()
	c.add_credits(30, "TEST WIN")
	Game.career = c
	var listed := Wallet.unshown_for(c)
	var real := Wallet.yellow(c)
	Game.goto("hub")
	await _frames(3)
	for ch in Game.overlay.get_children():
		if not ch is PointsReward:
			ch.queue_free()   # (a first career's tour)
	await _frames(1)
	var pr := PointsReward.instance()
	var chip := _chip()
	r.check(chip != null and chip.text == str(real - listed), "2: the balance is built without what's still to fly in (%s, real %d)" % [chip.text if chip else "-", real])
	_step(pr, PointsReward.SETTLE + 0.1)
	r.check(pr.is_busy() and Wallet.unshown_for(c) == 0 and pr.pending() == listed, "2: settled, nothing over it: the reward flies, taken off the list (%d in the air)" % pr.pending())
	r.check(_chip().text == str(real - listed), "2: ...the balance held back while it's in the air")
	var seen := [int(_chip().text)]
	var floated := false
	for _i in 80:
		pr._process(0.05)
		floated = floated or pr.afters.any(func(f): return int(f.n) == listed)
		if int(_chip().text) != seen[-1]:
			seen.append(int(_chip().text))
	var rising := true
	for i in range(1, seen.size()):
		rising = rising and seen[i] > seen[i - 1]
	r.check(seen.size() > 2 and rising, "2: each coin landing ticks it up (%s)" % str(seen))
	r.check(not pr.is_busy() and _chip().text == str(real) and Wallet.yellow(c) == real, "2: all in: the real balance, nothing paid by the picture (%s)" % _chip().text)
	r.check(floated and not pr.has_method("draw_float"), "2: ...its after-beat, with no green +%d drawn off it" % listed)
	# a reopened screen never replays it
	Game.goto("hub", {}, false)
	await _frames(2)
	_step(pr, PointsReward.SETTLE + 0.3)
	r.check(not pr.is_busy() and _chip().text == str(real), "2: back on the screen: shown once, never again")
	# a popup over the screen: pending rewards wait for it
	c.add_credits(9, "ACHIEVEMENT")
	var dlg := Game.dialog("POLO POINTS EARNED", "+9", [["OK", Callable(), "primary"]], "reward")
	_step(pr, PointsReward.SETTLE + 0.3)
	r.check(not pr.is_busy() and Wallet.unshown_for(c) == 9, "2: a popup up: the reward waits for it")
	dlg.queue_free()
	await _frames(1)
	_step(pr, 0.2)
	r.check(pr.is_busy() and Wallet.unshown_for(c) == 0, "2: ...and flies once it's closed")
	_step(pr, 4.0)
	# rewards close together
	c.add_credits(5, "A")
	c.add_credits(7, "B")
	PointsReward.play(5, Vector2(100, 150))
	PointsReward.play(7, Vector2(300, 150))
	r.check(pr.batches.size() == 2 and pr.pending() == 12 and Wallet.unshown_for(c) == 0, "2: two rewards close together fly together")
	r.check(float(pr.batches[1].coins[0].at) >= float(pr.batches[0].coins[0].at) + PointsReward.STAGGER - 0.001, "2: ...the second a beat behind")
	_step(pr, 4.0)
	r.check(not pr.is_busy() and _chip().text == str(Wallet.yellow(c)), "2: ...and the balance ends real (%s)" % _chip().text)
	# the shared vault's spin: shown, never touching the dynasty's list
	c.add_credits(3, "C")
	PointsReward.play(10, Vector2(240, 135), false)
	r.check(Wallet.unshown_for(c) == 3, "2: a spin's coins never take a dynasty's reward off its list")
	_step(pr, 4.0)
	# a screen with no balance: our own wallet in the corner
	Game.goto("title", {}, false)
	await _frames(2)
	PointsReward.play(4, Vector2(240, 135))
	_step(pr, 0.6)
	r.check(_chip() == null and pr.wallet_t0 >= 0.0, "2: no balance on the screen: a wallet of its own comes in")
	_step(pr, 4.0)
	r.check(not pr.is_busy() and pr.wallet_t0 < 0.0, "2: ...and goes once it's done")
	# motion off: nothing flies, the list just empties, the balance is real
	PointsReward.force_motion = false
	c.add_credits(6, "D")
	Game.goto("hub", {}, false)
	await _frames(2)
	r.check(_chip().text == str(Wallet.yellow(c)), "2: motion off: the balance is the real one at once")
	pr._process(0.05)
	r.check(Wallet.unshown_for(c) == 0 and not pr.is_busy(), "2: ...nothing flies")
	Wallet.unshown.clear()
	Game.career = null

# ------------------------------------------------------------------ 3: PRAISE HIM
func _praise() -> void:
	var c: Career = ce._career(501)
	var p: PoloPlayer = ce._dev(c)
	p.heat_bonus = 0.0
	p.form = []
	var xp0: int = ce._xp_total(p)
	var w0 := c.wallet()
	c.pending_event = ce._ev(c, "star_in_making", p, {"vars": {"name": p.short_name().to_upper(), "line": "2 goals and 4 assists", "cls": "freshman"}})
	var o := CoachEvents.offer(c, c.pending_event, 0)
	Game.goto("coach_event")
	await _frames(3)
	var scr = Game.current_screen
	scr.pick = 0
	scr._confirm()
	scr._confirm()   # (a second press: nothing)
	await _frames(1)
	r.check(c.wallet() - w0 == int(o.pp) and int(o.xp) > 0, "3: PRAISE HIM: applied once (%s)" % String(o.reward))
	var pc: ProgressCard = Game.overlay.find_child("ProgressCard", false, false)
	r.check(pc != null and scr.find_child("Result", true, false) != null, "3: his progression card over the answer")
	if pc != null:
		var dist := (int(pc.after.x) - int(pc.before.x)) if int(pc.after.l) == int(pc.before.l) else -1
		r.check(dist == -1 or dist == int(o.xp), "3: the card's XP is exactly the answer's +%d (%d), nothing else" % [int(o.xp), dist])
		pc.dismiss()
		await _frames(1)
	scr._leave()
	await _frames(2)
	# the card itself, from a real change to him (XP and HOT STAR PROGRESS, as an old save's challenge pays)
	var snap := CoachEvents.card_snap(p)
	xp0 = p.xp
	CoachEvents.give_xp([p], 80, c)
	CoachEvents._hot(p, CoachEvents.HOT.star_praise, c.team())
	var cd0 := CoachEvents.card_pair(p, snap)
	var card := ProgressCard.play(p, c.team(), cd0, "praise", "", Callable())
	await _frames(1)
	r.check(int(card.before.x) == xp0 and int(card.after.x) == p.xp and int(card.after.l) == Development.level_index(p), "3: the card's XP: his real before and after (%d -> %d)" % [int(card.before.x), int(card.after.x)])
	var hot_pts := roundi((float(card.after.hb) - float(card.before.hb)) / PlayerForm.HOT_AT * 100.0)
	r.check(hot_pts == roundi(CoachEvents.HOT.star_praise / PlayerForm.HOT_AT * 100.0), "3: ...+%d%% HOT STAR PROGRESS, CoachEvents' own number" % hot_pts)
	r.check(card.has_phase("xp") and card.has_phase("flip") and card.has_phase("hot") and not card.has_phase("banner"), "3: XP, then the flip, then HOT STAR (no verdict)")
	r.check(card.is_done() and card.cont.visible, "3: tests: over at once, CONTINUE up")
	# step by step: each skip ends the step under way at its real numbers
	var anim := ProgressCard.play(p, c.team(), {"before": card.before, "after": card.after}, "praise", "", Callable(), true)
	await _frames(1)
	r.check(not anim.is_done() and not anim.cont.visible and anim.total >= 3.0 and anim.total <= 5.0, "3: with motion: %.1f s before CONTINUE (3-5)" % anim.total)
	var at: Array = []
	while not anim.is_done():
		anim.skip()
		at.append(anim.t)
	var end_xp: Array = anim._xp_at(1.0)
	r.check(at.size() == anim.phases.size() and int(end_xp[1]) == int(card.after.x), "3: a skip a step, the real final XP (%d)" % int(end_xp[1]))
	r.check(anim.cont.visible and c.pending_event.is_empty(), "3: skipped through: CONTINUE, and nothing paid again")
	anim.skip()   # (once it's done: closes, like CONTINUE)
	await _frames(1)
	r.check(not is_instance_valid(anim) or anim.is_queued_for_deletion(), "3: confirm closes it")
	card.cont.pressed.emit()
	await _frames(1)
	r.check(Game.overlay.find_child("ProgressCard", false, false) == null, "3: CONTINUE closes the card")
	# an upgrade crossed: the bar's way goes through it
	var q := PoloPlayer.new()
	var need := Development.xp_required(2)
	var up := ProgressCard.play(q, c.team(), {"before": {"l": 2, "x": need - 30, "hb": 0.0, "bar": 0.0}, "after": {"l": 3, "x": 50, "hb": 0.0, "bar": 0.0}}, "praise", "", Callable(), true)
	await _frames(1)
	r.check(up._ups.size() == 1 and up._xp_dist == 80 and not up.has_phase("flip"), "3: +80 XP over a requirement: one NEW UPGRADE, no HOT STAR step (%s)" % str(up._ups))
	var mid: Array = up._xp_at(30.0 / 80.0)
	r.check(int(mid[1]) == 0 and int(mid[0]) == Development.xp_required(3), "3: ...the bar fills, then carries on from 0 against the next requirement")
	up.dismiss()
	await _frames(1)
	r.check(Game.overlay.find_child("ProgressCard", false, false) == null, "3: nothing left over the hub")
	# saved: the praise is in the reloaded career
	var d := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	var p2 := d.team().find_id(p.id)
	r.check(p2 != null and p2.xp == p.xp and is_equal_approx(p2.heat_bonus, p.heat_bonus), "3: saved and loaded: the same XP and HOT STAR PROGRESS")
	Game.career = null

# ------------------------------------------------------------------ 4: CHALLENGE HIM, settled
func _challenge() -> void:
	for made in [true, false]:
		var c: Career = ce._career(610 if made else 611)
		var p: PoloPlayer = ce._dev(c)
		p.heat_bonus = 0.25
		var i := c.team().starters().find(p)
		# an older save's CHALLENGE HIM (2X, HOT STAR PROGRESS won or lost)
		c.coach_seq += 1
		c.coach_pending.append({"k": "chal", "stat": "ga", "n": 3, "mult": 2.0, "fail_mult": 0.75, "hot_loss": CoachEvents.HOT.loss, "hot_gain": CoachEvents.HOT.chal_win,
			"label": "OLD", "reward": "2X GAME XP", "eid": c.coach_seq, "event": "star_in_making", "title": "A STAR IN THE MAKING", "pid": p.id,
			"team": c.school, "made": [c.year, c.week], "games": 0})
		r.check(c.coach_pending.size() == 1, "4: an older save's CHALLENGE HIM: riding on the next game (no card until it's settled)")
		var sm: Dictionary = ce._play(c, true, [i, i, i, 1, 2, 3, 4, 5] if made else [1, 2, 3, 4, 5, 6, 1, 2])
		var res: Dictionary = c.coach_results.back()
		var tag := "made" if made else "missed"
		var words := " ".join(res.lines.map(func(l): return String(l[0])))
		r.check(String(res.outcome) == ("ok" if made else "fail") and res.has("card") == made, "4: %s: settled, %s (%s)" % [tag, "his progression card for what it paid" if made else "no card", str(res.outcome)])
		r.check(not (sm.xp.get(p.id, {}) as Dictionary).has("mult") and (words.contains("XP FOR") == made) and (words == "NO BONUS") == (not made),
			"4: %s: converted: no XP multiplier; made, its rewards; missed, no bonus (%s)" % [tag, words])
	Game.career = null

# ------------------------------------------------------------------ 5: Hot Stars at 100%
## A player with `grades` (oldest first), heat `heat`, coaching progress `hb`.
func _form(p: PoloPlayer, grades: Array, heat: int = 0, hb: float = 0.0) -> void:
	p.form = grades.duplicate()
	p.heat = heat
	p.heat_bonus = hb
	p.last_game = {}

func _hot_unlock() -> void:
	var c: Career = ce._career(701)
	var t := c.team()
	for q in t.roster:
		_form(q, [])
	var p: PoloPlayer = t.starters()[2]
	# the one rule: 100% is the star, at once; never twice
	_form(p, [1, 1], 0, 0.6)
	r.check(PlayerForm.settle_heat(p, t) == 0 and p.heat == 0, "5: 87%: no star yet")
	p.heat_bonus = 1.0
	r.check(PlayerForm.settle_heat(p, t) == 1 and p.heat == 1 and p.heat_bonus == 0.0, "5: 100%: the 1st Hot Star at once (the boost spent, as ever)")
	r.check(PlayerForm.settle_heat(p, t) == 0 and p.heat == 1, "5: settled again: nothing more (never twice)")
	r.check(String(PlayerForm.momentum(p).status) != "NEUTRAL" and int(PlayerForm.momentum(p).stars) == 1, "5: his card shows the red star now")
	# several thresholds at once, the maximum
	_form(p, [1, 1, 1, 1])
	r.check(PlayerForm.settle_heat(p) == 2 and p.form_state() == PlayerForm.VERY_HOT, "5: progress past both marks: both stars")
	r.check(PlayerForm.settle_heat(p) == 0 and p.heat == PlayerForm.LEVELS.size() - 1, "5: VERY HOT is the maximum: nothing past it")
	# the HOT SLOTS: a full team keeps his progress for the next game
	for i in 3:
		_form(t.starters()[3 + i], [1, 1, 1], 1)
	_form(p, [1, 1], 0, 1.0)
	r.check(PlayerForm.settle_heat(p, t) == 0 and p.heat == 0 and p.heat_bonus == 1.0, "5: three hot already: no spot, his progress kept")
	for i in 3:
		_form(t.starters()[3 + i], [])
	# a game's grade: the star the moment the run reaches it, and a grade never re-awards one
	_form(p, [1, 1])
	PlayerForm.push_grade(p, PlayerForm.GOOD)
	r.check(p.heat == 1, "5: postgame: the grade that fills the bar gives the star")
	PlayerForm.push_grade(p, 0)
	r.check(p.heat == 1, "5: ...the next game doesn't give it again (nor take it while he holds)")
	# coaching HOT STAR help (+10%) fills the bar from 90% -> the star now, its card's bar to 100%
	_form(p, [1, 1], 0, 0.7)
	var snap0 := CoachEvents.card_snap(p)
	var line0: Array = CoachEvents._hot(p, CoachEvents.HOT.star_praise, t)
	r.check(p.heat == 1 and p.heat_bonus == 0.0, "5: +10% to 100%: the Hot Star is his at once")
	r.check(String(line0[0]).contains("HOT STAR UNLOCKED"), "5: ...the line says HOT STAR UNLOCKED")
	var cd0 := CoachEvents.card_pair(p, snap0)
	r.check(cd0.get("unlock", []) == [0, 1] and float(cd0.after.bar) == 1.0, "5: the card: the bar to 100%, the unlock follows")
	var un := ProgressCard.unlock(p, t, PlayerForm.NORMAL, PlayerForm.HOT, float(cd0.before.bar), Callable(), true)
	await _frames(1)
	r.check(un.is_unlock() and not un.is_second() and un.to_state == PlayerForm.HOT, "5: then the 1st Hot Star's full unlock")
	un.dismiss()
	await _frames(1)
	var d := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	var p2 := d.team().find_id(p.id)
	r.check(p2.heat == 1 and p2.heat_bonus == 0.0 and p2.form == p.form, "5: saved and loaded: the star, the progress")
	# a 2nd Hot Star by coaching: the shorter unlock
	_form(p, [1, 1, 1], 1, 0.7)
	var snap := CoachEvents.card_snap(p)
	var line: Array = CoachEvents._hot(p, CoachEvents.HOT.star_praise, t)
	var cd := CoachEvents.card_pair(p, snap)
	r.check(p.heat == 2 and cd.has("unlock") and cd.unlock == [1, 2] and String(line[0]).contains("VERY HOT"), "5: a 2nd Hot Star the same way (%s)" % String(line[0]))
	var u2 := ProgressCard.unlock(p, t, PlayerForm.HOT, PlayerForm.VERY_HOT, float(cd.before.bar), Callable(), true)
	await _frames(1)
	var u1 := ProgressCard.unlock(p, t, PlayerForm.NORMAL, PlayerForm.HOT, 0.6, Callable(), true)
	await _frames(1)
	r.check(u2.is_second() and u2.total < u1.total, "5: a 2nd unlock is the shorter one (%.1f s vs %.1f s)" % [u2.total, u1.total])
	u1.dismiss()
	u2.dismiss()
	# a settled challenge's HOT STAR reward filling the bar: unlocked there, its card says so
	_form(p, [1, 1], 0, 0.4)
	var snap2 := CoachEvents.card_snap(p)
	CoachEvents._hot(p, CoachEvents.HOT.chal_win, t)
	var cd2 := CoachEvents.card_pair(p, snap2, true)
	r.check(p.heat == 1 and cd2.get("unlock", []) == [0, 1] and float(cd2.before.bar) < 1.0 and float(cd2.after.bar) == 1.0, "5: a made challenge to 100%: the star, and its card's bar %.2f -> 1.00" % float(cd2.before.get("bar", -1)))
	# a failed challenge: its penalty as before, never a star taken by it
	_form(p, [1, 1, 1], 1, 0.3)
	CoachEvents.hot_loss(p, CoachEvents.HOT.loss)
	r.check(p.heat == 1 and is_zero_approx(p.heat_bonus), "5: a missed challenge: -10%%, his star stays (only a game cools him)")
	Game.career = null

# ------------------------------------------------------------------ screenshots
## SIM PAUSED, the coins in the air on the home screen and in a screen's corner wallet, and the
## progression card's steps (front mid-XP, the flip, back mid-HOT STAR, done; a failed challenge).
##   godot --path game -- --test reward_anim_png /tmp/ra
static func shots(runner, out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var tree: SceneTree = runner.get_tree()
	var snap := func(name: String) -> void:
		await RenderingServer.frame_post_draw
		runner.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	Store.reset_for_tests()
	Game.settings.tour_seen = true
	# SIM PAUSED
	Game.career = Career.new_game("WAGN", "Sam", "Rivera", 77)
	var c := Game.career
	Game.match_cfg = {"us": c.team(), "them": c.opponent(), "career": true, "home": c.is_home(), "seed": 12, "minutes": 2.0}
	Game.goto("match", Game.match_cfg)
	await tree.create_timer(0.5).timeout
	var ms = Game.current_screen
	for _i in 2400:
		ms._process(1.0 / 60.0)
	ms.flow.state.score = [7, 5]
	ms.sim = true
	ms._sim_pause()
	await tree.create_timer(0.5).timeout
	await snap.call("sim_paused")
	for ch in Game.overlay.get_children():
		ch.queue_free()
	# the home screen: a game's +45 in the air
	Wallet.unshown.clear()
	PointsReward.force_motion = true
	c = Career.new_game("WAGN", "Sam", "Rivera", 31)
	c.queue.clear()
	c.add_credits(30, "WIN")
	Game.career = c
	Game.goto("hub")
	await tree.create_timer(0.6).timeout
	for ch in Game.overlay.get_children():
		if not ch is PointsReward:
			ch.queue_free()
	var pr := PointsReward.instance()
	pr._process(PointsReward.SETTLE + 0.05)
	pr._process(PointsReward.LEAD + 0.5)
	await snap.call("pp_hub_flight")
	pr._process(2.0)
	await snap.call("pp_hub_landed")
	# a screen without the balance: the corner wallet
	Game.goto("title", {}, false)
	await tree.create_timer(0.4).timeout
	PointsReward.play(12, Vector2(240, 150))
	pr._process(PointsReward.LEAD + 0.6)
	await snap.call("pp_corner_wallet")
	pr._process(4.0)
	PointsReward.force_motion = false
	# the progression card
	var p: PoloPlayer = c.team().starters()[2]
	var need := Development.xp_needed(p)
	var l := Development.level_index(p)
	var data := {"before": {"l": l, "x": maxi(0, need - 300), "hb": 0.0, "bar": 0.4, "bl": "HOT STAR PROGRESS", "next": "1ST HOT STAR", "st": "HEATING UP"},
		"after": {"l": l, "x": maxi(0, need - 220), "hb": 0.6, "bar": 0.6, "bl": "HOT STAR PROGRESS", "next": "1ST HOT STAR", "st": "HEATING UP"}}
	Game.goto("hub", {}, false)
	await tree.create_timer(0.5).timeout
	for ch in Game.overlay.get_children():
		if not ch is PointsReward:
			ch.queue_free()
	var card := ProgressCard.play(p, c.team(), data, "praise", "", Callable(), true)
	for step in [["card_enter", 0.25], ["card_xp", card._start("xp") + 0.5], ["card_flip", card._start("flip") + 0.18],
			["card_hot", card._start("hot") + 0.45], ["card_done", card.total + 0.2]]:
		card.t = float(step[1])
		if card.t >= card.total:
			card._show_continue()
		await snap.call(String(step[0]))
	card.dismiss()
	var fail := ProgressCard.play(p, c.team(), {"before": data.after, "after": {"l": l, "x": maxi(0, need - 190), "hb": 0.3, "bar": 0.5,
		"bl": "HOT STAR PROGRESS", "next": "1ST HOT STAR", "st": "HEATING UP"}}, "fail", "0.75X GAME XP (40 -> 30)", Callable(), true)
	fail.t = fail._start("xp") + 0.9
	await snap.call("card_fail_xp")
	fail.t = fail._start("hot") + 0.6
	await snap.call("card_fail_hot")
	fail.dismiss()
	Game.career = null
	Store.reset_for_tests()
