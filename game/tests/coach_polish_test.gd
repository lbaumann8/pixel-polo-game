extends RefCounted
## The pregame / postgame headers and the coaching polish:
##   H  the matchup and the game summary show no Polo Points chip (the season and game still up);
##      every other screen's chip is untouched
##   R  team records in parentheses: the matchup's two teams, the summary's RECORD (0-1) CONF (0-0)
##   M  MAX XP (+3 POLO POINTS): a fully developed man's XP reward shown as such, paid once when
##      it's earned (GUARANTEED: on CONFIRM; a challenge: only if the game makes it), never twice
##   C  the confirmation after a challenge: YOUR DECISION, ACTIVE CHALLENGE, its objective, its bar
##      at 0 / N, the rewards, the lineup change, CONTINUE
##   S  MOMENTUM SLIPPED only ever drains: the card's start is on the bar he's really on, never
##      below where he ends, and the percentage it shows only goes down
##   F  every challenge card fits its panel and the page (CONFIRM on screen)
##   godot --headless --path game -- --test coach_polish

var r   # the test runner
var ce  # coaching_events_test's helpers

func run(runner) -> void:
	r = runner
	print("coaching polish")
	ce = load("res://tests/coaching_events_test.gd").new()
	ce.r = runner
	ce.pg = load("res://tests/postgame_test.gd").new()
	Store.reset_for_tests()
	await _headers()
	_max_xp_challenge()
	await _confirmation()
	await _setback()
	await _fits()
	Game.career = null

func _frames(n: int = 2) -> void:
	for _i in n:
		await r.get_tree().process_frame

func _maxed(p: PoloPlayer) -> void:
	for k in p.key_ratings():
		p.attr_pot[k] = p.attrs[k]
	Development.reconcile(p)

func _labels(n: Node) -> Array:
	return n.find_children("*", "Label", true, false).map(func(l): return (l as Label).text)

# ------------------------------------------------------------------ H, R
func _headers() -> void:
	var c: Career = ce._career(1201)
	Game.goto("matchup")
	await _frames(3)
	var scr = Game.current_screen
	r.check(scr.find_children("YellowChip", "Button", true, false).is_empty(), "H1: the matchup has no Polo Points chip")
	var hr: Array = _labels(scr.header_right)
	r.check(hr.any(func(t): return String(t).contains(c.season_label())), "H2: the matchup keeps its season and game (%s)" % str(hr))
	var recs: Array = scr.find_children("Record", "Label", true, false)
	r.check(recs.size() == 2 and recs.all(func(l): return (l as Label).text.ends_with(")") and (l as Label).text.contains("(")),
		"R1: both teams' records in parentheses (%s)" % str(recs.map(func(l): return (l as Label).text)))
	# the summary
	c.last_summary = c.sim_my_game()
	UI.drawn_log = []
	Game.goto("game_summary")
	await _frames(4)
	scr = Game.current_screen
	var log: Array = UI.drawn_log
	UI.drawn_log = null
	r.check(scr.find_children("YellowChip", "Button", true, false).is_empty(), "H3: the game summary has no Polo Points chip")
	r.check(_labels(scr.header_right).any(func(t): return String(t).contains(c.season_label())), "H4: the summary keeps its season and game")
	var want := "RECORD (%s)    CONF (%s)" % [c.record_text(), c.conf_record_text()]
	r.check(log.has(want), "R2: the summary says %s" % want)
	# another screen's chip is still up
	Game.goto("hub", {}, false)
	await _frames(3)
	r.check(not Game.current_screen.find_children("YellowChip", "Button", true, false).is_empty(), "H5: the home screen keeps its Polo Points chip")
	Game.career = null

# ------------------------------------------------------------------ M
func _max_xp_log(c: Career) -> int:
	var n := 0
	for row in c.season.get("credit_log", []):
		if String(row[0]) == "MAX XP":
			n += int(row[1])
	return n

func _max_xp_challenge() -> void:
	for made in [true, false]:
		var c: Career = ce._career(1210 if made else 1211)
		var seven := c.team().starters()
		var p: PoloPlayer = seven[3]
		_maxed(p)
		var ev: Dictionary = ce._ev(c, "star_in_making", p, {"target": CoachEvents._target("g", 2, "medium", false)})
		var o := CoachEvents.offer(c, ev, 1)
		r.check(int(o.max_pp) == CoachEvents.MAX_XP_PP and o.rows.any(func(x): return String(x[0]) == "MAX XP (+3 POLO POINTS)" and String(x[1]) == "max"),
			"M1: a fully developed man's challenge says MAX XP (+3 POLO POINTS) (%s)" % str(o.rows))
		var a := CoachEvents.offer(c, ev, 0)
		r.check(int(a.max_pp) == CoachEvents.MAX_XP_PP, "M2: and so does his GUARANTEED answer")
		var log0 := _max_xp_log(c)
		CoachEvents.apply(c, ev, 1)
		r.check(_max_xp_log(c) == log0, "M3: nothing paid when the challenge is set")
		var e: Dictionary = c.coach_pending.back()
		r.check(int(e.get("max_pp", 0)) == CoachEvents.MAX_XP_PP and String(e.reward).begins_with("MAX XP"), "M4: it rides on the game (%s)" % String(e.reward))
		var i := seven.find(p)
		ce._play(c, made, [i, i, i, 1, 2] if made else [1])
		var res: Dictionary = c.coach_results.back()
		var paid := _max_xp_log(c) - log0
		if made:
			r.check(String(res.outcome) == "ok" and paid == CoachEvents.MAX_XP_PP and int(res.paid.get("max_pp", 0)) == CoachEvents.MAX_XP_PP,
				"M5: made: +3 Polo Points paid, once (%s, %d)" % [res.outcome, paid])
			var rows := ChallengeShow.rewards_of(res)
			r.check(rows.any(func(x): return String(x[1]) == "max") and not rows.any(func(x): return String(x[0]).contains("FULLY DEVELOPED")),
				"M6: the CHALLENGE RESULT popup says MAX XP (+3 POLO POINTS) (%s)" % str(rows))
			# reopened, reloaded: never again
			var back := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
			r.check(back.coach_pending.is_empty() and _max_xp_log(back) == _max_xp_log(c), "M7: settled once: nothing left to pay after a reload")
		else:
			r.check(String(res.outcome) == "fail" and paid == 0, "M8: missed: no Polo Points (%s, %d)" % [res.outcome, paid])
	Game.career = null

# ------------------------------------------------------------------ C
func _confirmation() -> void:
	var c: Career = ce._career(1220)
	var p: PoloPlayer = c.team().starters()[0]   # (the keeper: a saves challenge)
	for k in p.key_ratings():
		p.attr_pot[k] = minf(10.0, p.attrs[k] + 3.0)
	c.pending_event = ce._ev(c, "learning_experience", p, {"target": CoachEvents._target("sv", 4, "medium", false), "score": "4-9", "form": "COLD"})
	Game.goto("coach_event")
	await _frames(3)
	var scr = Game.current_screen
	scr.pick = 1
	scr._confirm()
	await _frames(3)
	var box: Node = scr.find_child("ActiveChallenge", true, false)
	r.check(box != null, "C1: the confirmation shows the ACTIVE CHALLENGE")
	if box != null:
		var texts: Array = _labels(box)
		r.check(texts.has("ACTIVE CHALLENGE") and texts.any(func(t): return String(t).contains("MAKE 4 SAVES")), "C2: its objective (%s)" % str(texts))
		var bar: Node = box.find_child("ProgressBar", true, false)
		r.check(bar != null and bar.get_meta("progress") == [0, 4, "SAVES"], "C3: its bar at 0 / 4 SAVES (%s)" % str(bar.get_meta("progress") if bar else null))
		r.check(texts.has("IF SUCCESSFUL:") and texts.any(func(t): return String(t).begins_with("+") and String(t).ends_with("XP")), "C4: the rewards it pays")
	var res_texts: Array = _labels(scr.find_child("Result", true, false))
	r.check(not res_texts.any(func(t): return String(t).begins_with("NEXT GAME:")), "C5: the old NEXT GAME line isn't said twice")
	r.check(scr.find_child("Continue", true, false) != null, "C6: CONTINUE")
	# the pause menu's tracker reads the same challenge from the game's real numbers
	var e: Dictionary = c.coach_pending.back()
	r.check(String(e.stat) == "sv" and int(e.n) == 4, "C7: it counts his saves (never a save percentage)")
	scr._leave()
	await _frames(2)
	Game.career = null

# ------------------------------------------------------------------ S
## A VERY HOT man (2 Hot Stars) whose BAD game cools him to HOT: kept_snap reads the protection
## at VERY HOT (its MOMENTUM hold bar, 50%) while he's now HOT (2ND HOT STAR PROGRESS, 75%): a
## loss that read as a gain. setback_snap: the same bar, 100% -> 75%.
func _setback() -> void:
	var c: Career = ce._career(1230)
	var p: PoloPlayer = c.team().starters()[4]
	p.form = [1, 1, 1, 1]
	p.heat = 2
	p.heat_bonus = 0.0
	var heat0 := p.heat
	PlayerForm.push_grade(p, PlayerForm.BAD)
	var g := {"pid": p.id, "gr": PlayerForm.BAD, "heat0": heat0, "heat1": p.heat, "form": p.form.duplicate()}
	var ev: Dictionary = ce._ev(c, "protect_your_star", p, {"grade": g})
	var kept := CoachEvents.kept_snap(c, ev)
	var start := CoachEvents.setback_snap(c, ev)
	var now := CoachEvents.card_snap(p)
	r.check(not start.is_empty(), "S1: a setback to show (heat %d -> %d)" % [heat0, p.heat])
	if start.is_empty():
		return
	r.check(float(start.bar) >= float(now.bar) and String(start.bl) == String(now.bl),
		"S2: the start is on his bar now (%s %.2f -> %s %.2f; kept_snap read %s %.2f)" % [start.bl, start.bar, now.bl, now.bar, kept.bl, kept.bar])
	# every setback the dilemma can make: never forward
	var bad := []
	for form in [[1, 1], [1, 1, 1], [1, 1, 1, 1], [1, 1, 1, 1, 1], [0, 1, 1], [1, 0, 1, 1]]:
		for heat in [0, 1, 2]:
			p.form = form.duplicate()
			p.heat = heat
			p.heat_bonus = 0.0
			var h0 := p.heat
			PlayerForm.push_grade(p, PlayerForm.BAD)
			var gg := {"pid": p.id, "gr": PlayerForm.BAD, "heat0": h0, "heat1": p.heat, "form": p.form.duplicate()}
			var s := CoachEvents.setback_snap(c, ce._ev(c, "protect_your_star", p, {"grade": gg}))
			if not s.is_empty() and float(s.bar) < float(CoachEvents.card_snap(p).bar) - 0.0001:
				bad.append([form, heat])
	r.check(bad.is_empty(), "S3: no setback starts below where it ends (%s)" % str(bad))
	# the card itself: the percentage it draws only goes down, ending on his real one
	p.form = [1, 1, 1, 1]
	p.heat = 2
	PlayerForm.push_grade(p, PlayerForm.BAD)
	start = CoachEvents.setback_snap(c, ev)
	now = CoachEvents.card_snap(p)
	var card := ProgressCard.play(p, c.team(), {"before": start, "after": now, "force_hot": true}, "setback", "", Callable(), true)
	await _frames(1)
	card.set_process(false)
	var seen: Array = []
	var t0 := card._start("hot")
	var t1 := card._end("hot")
	for j in 9:
		card.t = lerpf(t0, t1, j / 8.0)
		UI.drawn_log = []
		card.queue_redraw()
		await _frames(2)
		for s in UI.drawn_log:
			if String(s).ends_with("%") and String(s).length() <= 4 and String(s).trim_suffix("%").is_valid_int():
				seen.append(int(String(s).trim_suffix("%")))
				break
	UI.drawn_log = null
	var down := true
	for j in range(1, seen.size()):
		if seen[j] > seen[j - 1]:
			down = false
	r.check(seen.size() >= 5 and down and seen[0] == roundi(float(start.bar) * 100.0) and seen.back() == roundi(float(now.bar) * 100.0),
		"S4: MOMENTUM SLIPPED drains %d%% -> %d%%, never forward (%s)" % [roundi(float(start.bar) * 100.0), roundi(float(now.bar) * 100.0), str(seen)])
	card.dismiss()
	await _frames(1)
	Game.career = null

# ------------------------------------------------------------------ F
## Every coaching event's decision screen at the 480 x 270 it was made for: each card's contents
## inside the card, the cards inside the page, CONFIRM on screen.
func _fits() -> void:
	var dev_was = Game.settings.get("dev_mode", false)
	Game.settings.dev_mode = true   # (the PREVIEW ALL tour: Developer Mode's)
	var lab = load("res://src/ui/screens/coach_lab.gd")
	var n: int = lab.screen_tour().size()
	var bad: Array = []
	for i in n:
		var prm: Dictionary = lab.tour_params(i)
		Game.goto("coach_event", prm)
		await _frames(3)
		var scr = Game.current_screen
		var id := String(prm.preview.get("id", "?"))
		for b in scr.find_children("Choice*", "", true, false):
			var cr := (b as Control).get_global_rect()
			for l in b.find_children("*", "Control", true, false):
				var lc := l as Control
				if not lc.is_visible_in_tree() or lc.size.x <= 0.0:
					continue
				var lr := lc.get_global_rect()
				if lr.end.y > cr.end.y + 0.5 or lr.end.x > cr.end.x + 0.5:
					bad.append("%s %s/%s runs past its card" % [id, b.name, lc.name])
					break
		# the page itself: everything (the buttons too) within the room it has, no scrolling
		var page := scr.find_child("Page", true, false) as ScrollContainer
		if page != null:
			var need := (page.get_child(0) as Control).get_combined_minimum_size().y
			if need > page.size.y + 0.5:
				bad.append("%s needs %.0f px of %.0f" % [id, need, page.size.y])
	r.check(bad.is_empty(), "F1: all %d coaching screens fit (%s)" % [n, str(bad)])
	Game.settings.dev_mode = dev_was
	Game.goto("hub", {}, false)
	await _frames(2)

# ------------------------------------------------------------------ screenshots
## The screens at 480 x 270:  godot --path game --resolution 960x540 -- --test coach_polish_png <dir>
static func shots(runner, out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var tree: SceneTree = runner.get_tree()
	var me = load("res://tests/coach_polish_test.gd").new()
	me.r = runner
	me.ce = load("res://tests/coaching_events_test.gd").new()
	me.ce.r = runner
	me.ce.pg = load("res://tests/postgame_test.gd").new()
	Store.reset_for_tests()
	var snap := func(name: String) -> void:
		await tree.create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		runner.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
		print("  shot ", name)
	var c: Career = me.ce._career(1201)
	Game.goto("matchup")
	await snap.call("p1_matchup")
	c.last_summary = c.sim_my_game()
	Game.goto("game_summary")
	await tree.create_timer(1.5).timeout
	await snap.call("p2_summary")
	# THE LEARNING EXPERIENCE for a fully developed keeper: MAX XP (+3 POLO POINTS)
	c = me.ce._career(1220)
	var k: PoloPlayer = c.team().starters()[0]
	me._maxed(k)
	c.pending_event = me.ce._ev(c, "learning_experience", k, {"target": CoachEvents._target("sv", 4, "medium", false), "score": "4-9", "form": "COLD"})
	Game.goto("coach_event")
	await snap.call("p3_learning_max_xp")
	# DEMAND A RESPONSE, confirmed: the active challenge
	c = me.ce._career(1221)
	k = c.team().starters()[0]
	for key in k.key_ratings():
		k.attr_pot[key] = minf(10.0, k.attrs[key] + 3.0)
	c.pending_event = me.ce._ev(c, "learning_experience", k, {"target": CoachEvents._target("sv", 4, "medium", false), "score": "4-9", "form": "COLD"})
	Game.goto("coach_event")
	await tree.create_timer(0.3).timeout
	var scr = Game.current_screen
	scr.pick = 1
	scr._render()
	await snap.call("p4a_learning_picked")
	scr._confirm()
	await snap.call("p4b_confirmed")
	# the setback card, part way and at its end
	c = me.ce._career(1230)
	var p: PoloPlayer = c.team().starters()[4]
	p.form = [1, 1, 1, 1]
	p.heat = 2
	var h0 := p.heat
	PlayerForm.push_grade(p, PlayerForm.BAD)
	var ev: Dictionary = me.ce._ev(c, "protect_your_star", p, {"grade": {"pid": p.id, "gr": PlayerForm.BAD, "heat0": h0, "heat1": p.heat, "form": p.form.duplicate()}})
	Game.goto("hub", {}, false)
	await tree.create_timer(0.3).timeout
	var card := ProgressCard.play(p, c.team(), {"before": CoachEvents.setback_snap(c, ev), "after": CoachEvents.card_snap(p), "force_hot": true}, "setback", "", Callable(), true)
	card.set_process(false)
	for f in [0.0, 0.5, 1.0]:
		card.t = lerpf(card._start("hot"), card._end("hot"), f)
		card.queue_redraw()
		await snap.call("p5_setback_%d" % roundi(f * 100.0))
	card.dismiss()
	# every coaching screen of the tour
	Game.settings.dev_mode = true
	var lab = load("res://src/ui/screens/coach_lab.gd")
	for i in lab.screen_tour().size():
		var prm: Dictionary = lab.tour_params(i)
		Game.goto("coach_event", prm)
		await snap.call("t%02d_%s" % [i, String(prm.preview.get("id", ""))])
	Game.career = null
