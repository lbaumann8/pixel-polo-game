extends RefCounted
## HOT STAR PROGRESS from coaching, end to end: the player's data, the save, the progression
## card's animation, the roster and his profile all saying the same number. Your coaching answers
## no longer pay it (they pay Polo Points: coach_simple); what pays it now is the CPU coaches'
## help (CoachEvents.cpu_coach: _hot, the same +10%) and a challenge an older save left riding on
## a game (+20% made, -10% missed). Those are what's driven here.
##   REWARDS     PRAISE HIM exactly +10% (and its XP); CHALLENGE HIM +20% only when made, -10% when
##               missed (never the +20%); repeated decisions accumulate, with no coaching cap (the overhaul)
##   THE SLUMP   progress given to a man whose run of grades is negative shows on his bar at once
##               (the old bug: run + bonus below 0 drew an empty NEUTRAL bar after a +10%)
##   THE CARD    starts at his real percentage, ends at his real new one (30% -> 40%), skipping
##               keeps the reward, the card never writes to him; 100% -> the unlock follows
##   EVERYWHERE  the roster card (his red star when one is earned, none for progress alone), his
##               profile's momentum bar, a save and load
##   THE ICON    YOUR DECISION: PRAISE HIM [the burning Hot Star], only when progress was paid
##   POLO POINTS no "+N" plate anywhere: the coins fly and the balance counts, nothing else
##   godot --headless --path game -- --test hot_progress
##   godot --path game -- --test hot_progress_png <outdir>

var r
var ce

func _frames(n: int = 2) -> void:
	for _i in n:
		await r.get_tree().process_frame

func run(runner) -> void:
	r = runner
	print("hot star progress")
	ce = load("res://tests/coaching_events_test.gd").new()
	ce.r = runner
	ce.pg = load("res://tests/postgame_test.gd").new()
	Store.reset_for_tests()
	Game.progress = Progression.fresh()
	_values()
	_slump()
	_accumulate()
	_challenge()
	await _decision_screen()
	await _card()
	await _everywhere()
	await _points_plate()
	Game.career = null
	Store.reset_for_tests()

func _form(p: PoloPlayer, grades: Array, heat: int = 0, hb: float = 0.0) -> void:
	p.form = grades.duplicate()
	p.heat = heat
	p.heat_bonus = hb
	p.last_game = {}

func _pct(p: PoloPlayer) -> int:
	return roundi(float(PlayerForm.momentum(p).bar) * 100.0)

## The coaching HOT STAR help (CoachEvents._hot: the CPU coaches' A STAR IN THE MAKING), +10%.
func _praise(c: Career, p: PoloPlayer) -> Array:
	return CoachEvents._hot(p, CoachEvents.HOT.star_praise, c.team())

## A challenge an older save left riding on the next game: CHALLENGE HIM under the old rules.
func _old_chal(c: Career, p: PoloPlayer) -> void:
	c.coach_seq += 1
	c.coach_pending.append({"k": "chal", "stat": "ga", "n": 3, "mult": 2.0, "fail_mult": 0.75, "hot_loss": CoachEvents.HOT.loss, "hot_gain": CoachEvents.HOT.chal_win,
		"label": "OLD", "reward": "2X GAME XP", "eid": c.coach_seq, "event": "star_in_making", "title": "A STAR IN THE MAKING", "pid": p.id,
		"team": c.school, "made": [c.year, c.week], "games": 0})

func _clear_team(c: Career) -> void:
	for q in c.team().roster:
		_form(q, [])

# ------------------------------------------------------------------ the numbers
func _values() -> void:
	r.check(CoachEvents._pp(CoachEvents.HOT.star_praise) == 10 and CoachEvents._pp(CoachEvents.HOT.chal_win) == 20
		and CoachEvents._pp(CoachEvents.HOT.loss) == 10, "+10% the coaching help, an old challenge +20% made, -10% missed")
	var c: Career = ce._career(1201)
	_clear_team(c)
	var p: PoloPlayer = ce._dev(c)
	_form(p, [], 0, 0.6)   # 20% (coaching progress; a man's coaching share tops out at HOT_BONUS_MAX, 33%)
	r.check(_pct(p) == 20, "at 20%% (%d)" % _pct(p))
	# PRAISE HIM: its +10% HEATING UP, as the card says
	var o := CoachEvents.offer(c, ce._ev(c, "star_in_making", p), 0)
	r.check(int(o.hot) == 10 and o.rows.any(func(x): return x[0] == "+10% HEATING UP" and x[1] == "hot"), "the PRAISE HIM card says +10%% HEATING UP (%s)" % str(o.rows))
	var out: Array = CoachEvents.apply(c, ce._ev(c, "star_in_making", p), 0)
	r.check(_pct(p) == 30 and is_equal_approx(PlayerForm.progress_of(p), 0.9), "PRAISE HIM: 20%% -> exactly 30%% (%d)" % _pct(p))
	var y: PoloPlayer = c.team().starters().filter(func(q): return q != p and not q.is_keeper())[0]
	_form(y, [1], 0, 0.0)   # 33%: a GOOD game
	_praise(c, y)
	r.check(_pct(y) == 43, "a GOOD game's 33%% + 10%%: 43%% (%d)" % _pct(y))
	r.check(out.any(func(l): return String(l[0]) == "+10%% HEATING UP FOR %s" % p.short_name().to_upper()), "...the answer says +10%% (%s)" % str(out))

# ------------------------------------------------------------------ the bug: a run below zero
func _slump() -> void:
	var c: Career = ce._career(1202)
	_clear_team(c)
	var p: PoloPlayer = ce._dev(c)
	_form(p, [-1, -1, 0], 0, 0.0)
	r.check(_pct(p) == 0 and String(PlayerForm.momentum(p).status) == "NEUTRAL", "a slump (run -2): 0%, NEUTRAL")
	var snap := CoachEvents.card_snap(p)
	_praise(c, p)
	var m := PlayerForm.momentum(p)
	r.check(_pct(p) == 10 and String(m.status) == "HEATING UP", "PRAISE HIM in a slump: 10%%, HEATING UP, not an empty NEUTRAL bar (%d%%, %s)" % [_pct(p), m.status])
	var cd := CoachEvents.card_pair(p, snap)
	r.check(is_equal_approx(float(cd.before.bar), 0.0) and is_equal_approx(float(cd.after.bar), 0.1) and String(cd.after.st) == "HEATING UP",
		"...his card: 0%% -> 10%%, HEATING UP (%s -> %s)" % [str(cd.before.get("bar")), str(cd.after.get("bar"))])
	# a slump never changes who is HOT: the thresholds are a run of 2+ (the floor only shows progress)
	for g in [[-1, -1, -1, 1, 1], [1, 1, 1, -1, -1], [1, 1, 1, 1, -1], [-1, 1, 1, 1, 1]]:
		for h in [0, 1, 2]:
			var raw := PlayerForm.run_score(g)
			var old := 2 if (raw >= 4 or (h >= 2 and raw >= 4)) else (1 if (raw >= 3 or (h >= 1 and raw >= 2)) else 0)
			if PlayerForm.target_heat(g, h, 0.0) != old:
				r.check(false, "the heat rules unchanged for %s at %d" % [str(g), h])
	r.check(true, "the heat a run of grades reaches: unchanged by the floor")
	# a missed challenge's loss taken from progress his grades built, those grades since gone
	_form(p, [1, 1], 0, -0.3)        # (he lost 10% of a 67% bar)
	p.form = [0, -1]                 # (his run since fell away: no progress)
	r.check(_pct(p) == 0, "his run gone: 0%")
	_praise(c, p)
	r.check(_pct(p) == 10, "...PRAISE HIM still shows its full +10%% (%d%%): an old loss never swallows it" % _pct(p))

# ------------------------------------------------------------------ repeated decisions
func _accumulate() -> void:
	var c: Career = ce._career(1203)
	_clear_team(c)
	var p: PoloPlayer = ce._dev(c)
	_form(p, [], 0, 0.0)
	var seen: Array = []
	for i in 3:
		_praise(c, p)
		seen.append(_pct(p))
	r.check(seen == [10, 20, 30], "three in a row: 10%%, 20%%, 30%% (%s)" % str(seen))
	var d := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	var p2 := d.team().find_id(p.id)
	r.check(is_equal_approx(p2.heat_bonus, 0.9) and _pct(p2) == 30, "saved and loaded: 30%% (%.2f)" % p2.heat_bonus)
	# no coaching limit since the overhaul: a fourth and fifth +10% are paid in full (40%, 50%)
	r.check(CoachEvents._pp(CoachEvents.hot_room(p, CoachEvents.HOT.star_praise)) == 10, "past one GOOD grade's worth: still +10%% (no coaching cap)")
	_praise(c, p)
	_praise(c, p)
	r.check(_pct(p) == 50, "...and that's what's paid: 50%% (%d%%)" % _pct(p))
	# the CPU coaches keep their old limit (the league's Hot Stars come as they always have)
	r.check(CoachEvents._pp(CoachEvents.hot_room(p, CoachEvents.HOT.star_praise, CoachEvents.HOT_BONUS_MAX)) == 0, "the CPU coaches' help still stops at its limit")

# ------------------------------------------------------------------ CHALLENGE HIM
func _challenge() -> void:
	# a challenge's HEATING UP: paid only once the game settles it as made; a miss takes nothing
	for made in [true, false]:
		var c: Career = ce._career(1204 if made else 1205)
		_clear_team(c)
		var p: PoloPlayer = ce._dev(c)
		_form(p, [], 0, 0.0)
		var tg := CoachEvents._target("g", 2, "hard", false)
		var ev: Dictionary = ce._ev(c, "star_in_making", p, {"target": tg})
		var o := CoachEvents.offer(c, ev, 1)
		CoachEvents.apply(c, ev, 1)
		r.check(is_zero_approx(p.heat_bonus), "CHALLENGE HIM: nothing paid on the answer")
		var i := c.team().starters().find(p)
		if made:
			c.finish_my_game(ce.pg._box(c, [i, i, 1], 2, {"saves": 14}))
		else:
			c.finish_my_game(ce.pg._box(c, [1], 9, {"saves": 3}))
		var res: Dictionary = c.coach_results.back()
		var paid: Dictionary = res.get("paid", {})
		if made:
			r.check(String(res.outcome) == "ok" and int(o.hot) == 20 and int(paid.hot) == 20, "made: +20%% HEATING UP, as offered (%s)" % str(paid))
			r.check(ChallengeShow.rewards_of(res).any(func(x): return x[1] == "hot" and x[0] == "+20% HEATING UP"), "...the popup lists it, with its Hot Star")
		else:
			r.check(String(res.outcome) == "fail" and int(paid.hot) == 0 and not res.lines.any(func(l): return String(l[0]).contains("HEATING UP")), "missed: no HEATING UP, nothing taken")

# ------------------------------------------------------------------ YOUR DECISION
func _decision_screen() -> void:
	# PRAISE HIM: its +10% with the burning Hot Star by the line, and his card for it
	var c: Career = ce._career(1206)
	_clear_team(c)
	var p: PoloPlayer = ce._dev(c)
	_form(p, [], 0, 0.6)
	c.pending_event = ce._ev(c, "star_in_making", p, {"vars": {"name": p.short_name().to_upper(), "line": "3 goals", "cls": "junior"}})
	Game.goto("coach_event")
	await _frames(3)
	var scr = Game.current_screen
	scr.pick = 0
	scr._confirm()
	await _frames(2)
	var cards: Array = Game.overlay.get_children().filter(func(ch): return ch is ProgressCard)
	var cd: ProgressCard = cards[0] if not cards.is_empty() else null
	r.check(scr.hot_won and cd != null and is_equal_approx(float(cd.after.bar) - float(cd.before.bar), 0.1), "PRAISE HIM: his card, +10%% on the bar (%s)" % (str(cd.after.get("bar")) if cd else "-"))
	for ch in cards:
		(ch as ProgressCard).dismiss()
	await _frames(2)
	r.check(scr.find_child("HotLine", true, false) != null and scr.find_child("HotIcon", true, false) != null, "...the burning Hot Star on the HEATING UP line")
	r.check(_pct(p) == 30, "...his bar says 30%% (%d)" % _pct(p))
	scr._leave()
	await _frames(2)

# ------------------------------------------------------------------ the card
func _card() -> void:
	var c: Career = ce._career(1209)
	_clear_team(c)
	Game.goto("hub", {}, false)
	await _frames(2)
	var p: PoloPlayer = ce._dev(c)
	_form(p, [1], 0, 0.0)   # 33%
	var snap := CoachEvents.card_snap(p)
	_praise(c, p)
	var cd := CoachEvents.card_pair(p, snap)
	r.check(_pct(p) == 43 and is_equal_approx(float(cd.after.bar) - float(cd.before.bar), 0.1), "the card's data: 33%% -> 43%% (%s -> %s)" % [str(cd.before.bar), str(cd.after.bar)])
	var hb := p.heat_bonus
	var card := ProgressCard.play(p, c.team(), cd, "praise", "", Callable(), true)
	await _frames(1)
	var read := func(at: float) -> Array:
		card.t = at
		UI.drawn_log = []
		card.queue_redraw()
		await _frames(2)
		var log: Array = UI.drawn_log
		UI.drawn_log = null
		return log
	var start: Array = await read.call(card._start("hot") + 0.001)
	var mid: Array = await read.call(card._start("hot") + ProgressCard.HOT_TIME * 0.15)
	var end_: Array = await read.call(card._end("hot") + 0.01)
	r.check(start.has("33%") and not start.has("0%"), "the bar starts at his real 33%%, not empty (%s)" % str(start.filter(func(s): return String(s).ends_with("%"))))
	var mids: Array = mid.filter(func(s): return String(s).ends_with("%") and String(s).length() <= 4)
	var mv := int(String(mids[0]).trim_suffix("%")) if not mids.is_empty() else -1
	r.check(mv > 33 and mv < 43, "...fills on the way (%s)" % str(mids))
	r.check(end_.has("43%") and end_.has("HEATING UP"), "...ends at his real 43%%, HEATING UP (%s)" % str(end_.filter(func(s): return String(s).ends_with("%"))))
	r.check(is_equal_approx(p.heat_bonus, hb) and _pct(p) == 43, "the animation never wrote to him (%.2f)" % p.heat_bonus)
	card.dismiss()
	# skipped: every step to its end, the reward kept
	var sk := ProgressCard.play(p, c.team(), cd, "praise", "", Callable(), true)
	await _frames(1)
	while not sk.is_done():
		sk.skip()
	UI.drawn_log = []
	sk.queue_redraw()
	await _frames(2)
	var sk_log: Array = UI.drawn_log
	UI.drawn_log = null
	r.check(sk_log.has("43%") and is_equal_approx(p.heat_bonus, hb) and _pct(p) == 43, "skipped: the card ends at 43%%, the progress his")
	sk.dismiss()
	await _frames(1)
	# filling the bar: BAR FULL at 100%, the unlock follows, the star is his
	_form(p, [1, 1], 0, 0.7)   # 90%
	var s2 := CoachEvents.card_snap(p)
	_praise(c, p)
	var cd2 := CoachEvents.card_pair(p, s2)
	r.check(p.heat == 1 and cd2.get("unlock", []) == [0, 1] and is_equal_approx(float(cd2.before.bar), 0.9) and is_equal_approx(float(cd2.after.bar), 1.0),
		"90%% + 10%%: the bar fills to 100%% and the Hot Star is his (%s)" % str(cd2.get("unlock")))
	var full := ProgressCard.play(p, c.team(), cd2, "praise", "", Callable(), true)
	full.unlock_follows = true
	await _frames(1)
	var fl: Array = await (func() -> Array:
		full.t = full._end("hot") + 0.01
		UI.drawn_log = []
		full.queue_redraw()
		await _frames(2)
		var lg: Array = UI.drawn_log
		UI.drawn_log = null
		return lg).call()
	r.check(fl.has("100%"), "...the card's bar full: 100%")
	full.dismiss()
	await _frames(1)

# ------------------------------------------------------------------ the roster, his page, the save
func _everywhere() -> void:
	var c: Career = ce._career(1210)
	_clear_team(c)
	var p: PoloPlayer = ce._dev(c)
	_form(p, [], 0, 0.6)
	_praise(c, p)
	Game.goto("roster", {}, false)
	await _frames(3)
	var ros = Game.current_screen
	r.check(Game.current_name == "roster" and ros.shown_form(p) == PlayerForm.NORMAL, "30% progress: his roster card has no red star (progress isn't a star)")
	Game.goto("player", {"id": p.id}, false)
	await _frames(3)
	var pg = Game.current_screen
	var m: Dictionary = {}
	for n in pg.find_children("*", "", true, false):
		if n.has_meta("momentum"):
			m = n.get_meta("momentum")
	r.check(not m.is_empty() and roundi(float(m.bar) * 100.0) == 30 and String(m.status) == "HEATING UP", "his profile: 30%%, HEATING UP (%s)" % str(m.get("bar")))
	# left and reopened, saved and loaded: the same
	Game.goto("hub", {}, false)
	await _frames(2)
	var d := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	Game.career = d
	var p2 := d.team().find_id(p.id)
	r.check(_pct(p2) == 30, "saved and reloaded: 30%% (%d)" % _pct(p2))
	# a Hot Star earned by coaching: on the roster card at once
	_form(p2, [1, 1], 0, 0.7)
	_praise(d, p2)
	Game.goto("roster", {}, false)
	await _frames(3)
	ros = Game.current_screen
	r.check(p2.heat == 1 and ros.shown_form(p2) == PlayerForm.HOT and ros.star_line(p2).state == PlayerForm.HOT, "the Hot Star PRAISE HIM unlocked: his roster card's red star")
	var d2 := Career.from_dict(JSON.parse_string(JSON.stringify(d.to_dict())))
	r.check(d2.team().find_id(p.id).heat == 1, "...saved and loaded with it")
	Game.goto("hub", {}, false)
	await _frames(2)

# ------------------------------------------------------------------ no "+N" plate
func _points_plate() -> void:
	var src := FileAccess.get_file_as_string("res://src/ui/points_reward.gd")
	r.check(not src.contains("_draw_source") and not src.contains("\"label\""), "PointsReward: no \"+N\" plate left to draw")
	for path in ["res://src/ui/progress_card.gd", "res://src/ui/max_xp_notice.gd", "res://src/ui/lucky_spin_panel.gd", "res://src/ui/screens/game_summary.gd"]:
		r.check(not FileAccess.get_file_as_string(path).contains("reward_label"), "%s: no reward_label" % path.get_file())
	Wallet.unshown.clear()
	PointsReward.force_motion = true
	var c := Career.new_game("WAGN", "Sam", "Rivera", 33)
	c.queue.clear()
	Game.career = c
	Game.goto("hub")
	await _frames(4)
	for ch in Game.overlay.get_children():
		if not ch is PointsReward:
			ch.queue_free()
	var before := Wallet.yellow(c)
	c.add_credits(15, "WIN")
	var pr := PointsReward.instance()
	pr._process(PointsReward.SETTLE + 0.05)
	r.check(pr.is_busy(), "+15 earned: its coins in the air")
	UI.drawn_log = []
	pr._process(PointsReward.LEAD + 0.1)
	pr.queue_redraw()
	await _frames(2)
	var log: Array = UI.drawn_log
	UI.drawn_log = null
	r.check(not log.has("+15") and not log.any(func(s): return String(s).begins_with("+")), "...no \"+15\" drawn anywhere (%s)" % str(log))
	pr._process(4.0)
	await _frames(1)
	var chips: Array = Game.current_screen.find_children("YellowChip", "Button", true, false).filter(func(n): return (n as Control).is_visible_in_tree())
	var chip: Button = chips[0] if not chips.is_empty() else null
	r.check(not pr.is_busy() and Wallet.yellow(c) == before + 15 and Wallet.unshown_for(c) == 0, "...landed: the balance +15 once, nothing left to show")
	r.check(chip != null and chip.text == str(before + 15), "...the chip says the real balance (%s)" % (chip.text if chip else "-"))
	PointsReward.force_motion = false
	Wallet.unshown.clear()

# ------------------------------------------------------------------ screenshots
static func shots(runner, out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var tree: SceneTree = runner.get_tree()
	var snap := func(name: String) -> void:
		await RenderingServer.frame_post_draw
		runner.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	Store.reset_for_tests()
	Game.settings.tour_seen = true
	var ce = load("res://tests/coaching_events_test.gd").new()
	ce.r = runner
	var c: Career = ce._career(1301)
	for q in c.team().roster:
		q.form = []
		q.heat = 0
		q.heat_bonus = 0.0
	var p: PoloPlayer = ce._dev(c)
	p.form = [1]   # 33%: a GOOD game
	# the decision: both answers' stakes
	c.pending_event = ce._ev(c, "star_in_making", p, {"vars": {"name": p.short_name().to_upper(), "line": "3 goals and 1 assist", "cls": "junior"}})
	Game.goto("coach_event")
	await tree.create_timer(0.6).timeout
	var scr = Game.current_screen
	scr.pick = 0
	scr._render()
	await tree.create_timer(0.3).timeout
	await snap.call("1_choices")
	# confirmed: his card (motion on), 30% -> 40%
	var snap0 := CoachEvents.card_snap(p)
	scr._confirm()
	await tree.create_timer(0.5).timeout
	for ch in Game.overlay.get_children():
		if ch is ProgressCard:
			ch.dismiss()
	await tree.create_timer(0.1).timeout
	var cd := {"before": snap0, "after": CoachEvents.card_snap(p)}
	var card := ProgressCard.play(p, c.team(), cd, "praise", "", Callable(), true)
	for step in [["2_card_hot_start", card._start("hot") + 0.01], ["3_card_hot_mid", card._start("hot") + 0.3], ["4_card_hot_end", card._end("hot") + 0.05]]:
		card.t = float(step[1])
		await snap.call(String(step[0]))
	card.dismiss()
	await tree.create_timer(0.2).timeout
	await snap.call("5_your_decision")
	scr._leave()
	await tree.create_timer(0.4).timeout
	# his profile's back
	Game.goto("player", {"id": p.id}, false)
	await tree.create_timer(0.6).timeout
	var pg = Game.current_screen
	if pg.has_method("flip"):
		pg.flip()
	elif pg.has_method("_flip"):
		pg._flip()
	await tree.create_timer(0.8).timeout
	await snap.call("6_profile_back")
	# the slump: from 0% (a run of -2), +10% shows
	var q: PoloPlayer = c.team().starters()[3] if c.team().starters()[3] != p else c.team().starters()[4]
	q.form = [-1, -1, 0]
	var s1 := CoachEvents.card_snap(q)
	CoachEvents._hot(q, CoachEvents.HOT.star_praise, c.team())
	Game.goto("hub", {}, false)
	await tree.create_timer(0.5).timeout
	for ch in Game.overlay.get_children():
		if not ch is PointsReward:
			ch.queue_free()
	var sc := ProgressCard.play(q, c.team(), CoachEvents.card_pair(q, s1), "praise", "", Callable(), true)
	sc.t = sc._end("hot") + 0.05
	await snap.call("7_slump_card_end")
	sc.dismiss()
	# coins in flight: no "+N" plate at their source
	Wallet.unshown.clear()
	PointsReward.force_motion = true
	c.add_credits(15, "WIN")
	var pr := PointsReward.instance()
	pr._process(PointsReward.SETTLE + 0.05)
	pr._process(PointsReward.LEAD + 0.35)
	await snap.call("8_coins_no_plate")
	pr._process(4.0)
	PointsReward.force_motion = false
	Game.career = null
	Store.reset_for_tests()
