extends RefCounted
## THE COACHING CHALLENGE OVERHAUL: three kinds of event, each with one purpose.
##   PLAYER DEVELOPMENT   XP and HEATING UP, never Polo Points; easy / medium / hard / special
##                        targets, combined totals (one bar, any mix), keepers' total saves
##   COACHING DILEMMAS    spend Polo Points to protect a player, or accept the consequence; the
##                        BAD grade forgiven, never a penalty taken twice; never a negative balance
##   PROGRAM OPPORTUNITIES Polo Points from team results only
## Plus: HEATING UP uncapped (+20% is +20 points of his bar), XP honest at his potential, the box
## score and the challenges reading the same numbers, saves and reloads, the audit's fixes, and
## (measure_events) the kinds' shares and every challenge kind's success rate over whole seasons.
##   godot --headless --path game -- --test coach_overhaul
##   godot --headless --path game -- --test coach_overhaul_measure [seasons] events

var r

func run(runner) -> void:
	r = runner
	print("coaching overhaul")
	Store.reset_for_tests()
	Game.progress = Progression.fresh()
	_kinds()
	_dev_tiers()
	_dev_fail()
	_combos()
	_keepers()
	_protect()
	_protect_star()
	_protect_poor()
	_rough_night_needs_risk()
	_discipline()
	_cost_of_victory()
	_program()
	_hot_uncapped()
	_xp_cap()
	_save_reload()
	_audit_fixes()
	_sim_box()
	await measure_events(runner, 2, false)
	Game.career = null

# ------------------------------------------------------------------ helpers
func _career(seed_value: int) -> Career:
	var c := Career.new_game("SJCU", "A", "B", seed_value)
	c.queue.clear()
	var guard := 0
	while not c.has_game() and guard < 5:
		guard += 1
		c.end_week()
	Game.career = c
	return c

func _xp_total(p: PoloPlayer) -> int:
	return CoachEvents._xp_of(p)

## A developing field starter (lots of room to grow), or the keeper.
func _dev(c: Career, gk := false) -> PoloPlayer:
	for p in c.team().starters():
		if p.is_keeper() == gk:
			for k in p.key_ratings():
				p.attr_pot[k] = minf(10.0, p.attrs[k] + 3.0)
			p.tokens = 0
			p.form = []
			p.heat = 0
			p.heat_bonus = 0.0
			return p
	return null

func _ev(c: Career, id: String, p: PoloPlayer, extra: Dictionary = {}) -> Dictionary:
	var ev := {"id": id, "v": CoachEvents.VERSION, "pid": p.id if p != null else -1, "story": 0,
		"vars": {"name": p.short_name().to_upper() if p != null else "", "opp": "THEM", "why": "", "feat": "", "heavy": "", "rough": "", "excl": "3"},
		"pids": c.team().starters().map(func(q): return q.id), "field": [], "year": c.year, "week": c.week}
	ev.merge(extra, true)
	return ev

## Polo Points the coaching has paid (+) or taken (-) this season (the season's credit log).
func _coach_pp(c: Career) -> int:
	var n := 0
	for row in c.season.get("credit_log", []):
		if String(row[0]) == "COACHING EVENT":
			n += int(row[1])
	return n

## Your seven's lines for one game: everyone quiet, `who` with `mine`.
func _lines(c: Career, who: PoloPlayer, mine: Dictionary, ga: int = 6) -> Dictionary:
	var out := {}
	for p in c.team().starters():
		out[p.id] = {"gk": true, "sv": 5, "ga": ga} if p.is_keeper() else {"g": 0, "a": 0, "st": 0, "bl": 0, "sh": 1}
	if who != null:
		(out[who.id] as Dictionary).merge(mine, true)
	return out

## Settles everything riding on one game; returns the newest result.
func _settle(c: Career, lines: Dictionary, won: bool, score: Array = [9, 6]) -> Dictionary:
	CoachEvents.award_game(c, c.team(), lines, won, "", score)
	return c.coach_results.back() if not c.coach_results.is_empty() else {}

## A player challenge with a fixed target, chosen (B) for the next game.
func _chal(c: Career, p: PoloPlayer, stat: String, n: int, tier: String, id := "star_in_making", special := false) -> Dictionary:
	var t := CoachEvents._target(stat, n, tier, special)
	var ev := _ev(c, id, p, {"target": t, "special": special})
	return ev

# ------------------------------------------------------------------ the kinds
func _kinds() -> void:
	var c := _career(901)
	var p := _dev(c)
	var cats := {}
	for sc in CoachEvents.EVENTS:
		cats[String(sc.cat)] = int(cats.get(String(sc.cat), 0)) + 1
	r.check(cats.keys().size() == 3 and cats.has("dev") and cats.has("dilemma") and cats.has("program"), "K1: three kinds only (%s)" % str(cats))
	var want := {"star_in_making": "dev", "captains_speech": "dev", "keeper_confidence": "dev", "rough_night": "dilemma",
		"defensive_masterclass": "dev", "recruiting_ripple": "program", "practice_discipline": "dilemma", "big_rivalry": "program",
		"learning_experience": "dev", "cost_of_victory": "dilemma", "prove_me_wrong": "dev", "protect_your_star": "dilemma"}
	for id in want:
		r.check(String(CoachEvents.scenario(id).get("cat", "")) == want[id], "K2: %s is %s" % [id, want[id]])
	r.check(is_equal_approx(float(CoachEvents.CATEGORY_WEIGHT.dev), 65.0) and is_equal_approx(float(CoachEvents.CATEGORY_WEIGHT.dilemma), 25.0)
		and is_equal_approx(float(CoachEvents.CATEGORY_WEIGHT.program), 10.0), "K3: the weights are 65 / 25 / 10")
	# every answer carries one kind of thing only
	for sc in CoachEvents.EVENTS:
		var id := String(sc.id)
		var ev := _ev(c, id, p if String(sc.cat) != "program" else null)
		if id == "keeper_confidence":
			ev = _ev(c, id, _dev(c, true))
		for i in 2:
			var o := CoachEvents.offer(c, ev, i)
			var kinds: Array = o.rows.map(func(x): return String(x[1]))
			match String(sc.cat):
				"dev":
					r.check(int(o.pp) == 0 and int(o.cost) == 0 and not "pp" in kinds and not "cost" in kinds, "K4 %s %d: development pays no Polo Points (%s)" % [id, i, kinds])
				"program":
					r.check(int(o.xp) == 0 and int(o.hot) == 0 and int(o.pp) > 0 and kinds == ["pp"], "K5 %s %d: a program opportunity pays Polo Points only (%s)" % [id, i, kinds])
				"dilemma":
					r.check(int(o.xp) == 0 and int(o.hot) == 0 and int(o.pp) == 0, "K6 %s %d: a dilemma rewards nothing (%s)" % [id, i, kinds])
					r.check((int(o.cost) > 0) == (i == 0), "K7 %s %d: A costs Polo Points, B costs none (%d)" % [id, i, int(o.cost)])
	# the program's B pays more than its A
	for id in ["recruiting_ripple", "big_rivalry", "trap_game", "lockdown"]:
		var ev := _ev(c, id, null)
		r.check(int(CoachEvents.offer(c, ev, 1).pp) > int(CoachEvents.offer(c, ev, 0).pp), "K8 %s: the result pays more than the sure thing" % id)

# ------------------------------------------------------------------ development: tiers
func _dev_tiers() -> void:
	for row in [["easy", "g", 1], ["medium", "a", 2], ["hard", "g", 3], ["special", "g", 5]]:
		var c := _career(910 + row[1].length() + int(row[2]))
		var p := _dev(c)
		var special: bool = row[0] == "special"
		var ev := _chal(c, p, row[1], int(row[2]), row[0], "star_in_making", special)
		var o := CoachEvents.offer(c, ev, 1)
		var want: Dictionary = CoachEvents.SPECIAL_REWARD if special else CoachEvents.TIER_REWARD[row[0]]
		r.check(int(o.xp) == int(want.xp) and int(o.hot) == int(want.hot) and int(o.pp) == 0, "T1 %s: the card says +%d XP, +%d%% (%d, %d%%, %d pp)" % [row[0], want.xp, want.hot, o.xp, o.hot, o.pp])
		var pp0 := _coach_pp(c)
		var w0 := c.wallet()
		CoachEvents.apply(c, ev, 1)
		r.check(c.coach_pending.size() == 1 and _xp_total(p) >= 0, "T2 %s: riding on the next game" % row[0])
		var x0 := _xp_total(p)
		var b0 := CoachEvents.bar_pct(p)
		var lines := _lines(c, p, {row[1]: int(row[2])})
		var got := CoachEvents.award_game(c, c.team(), lines, true, "", [9, 6])
		var res: Dictionary = c.coach_results.back()
		var game_xp := int((got.get(p.id, {}) as Dictionary).get("xp", 0))
		var chal_xp := _xp_total(p) - x0 - game_xp
		r.check(String(res.outcome) == "ok", "T3 %s: made (%s)" % [row[0], res.note])
		r.check(chal_xp == int(want.xp) and int(res.paid.xp) == int(want.xp), "T4 %s: +%d XP paid, once (%d)" % [row[0], want.xp, chal_xp])
		r.check(CoachEvents.bar_pct(p) - b0 == int(want.hot) and int(res.paid.hot) == int(want.hot), "T5 %s: +%d%% HEATING UP paid (%d%% -> %d%%)" % [row[0], want.hot, b0, CoachEvents.bar_pct(p)])
		r.check(_coach_pp(c) == pp0 and c.wallet() == w0, "T6 %s: no Polo Points (%d)" % [row[0], c.wallet() - w0])
		r.check(res.has("card") and ChallengeShow.rewards_of(res).size() == 2, "T7 %s: the Challenge Complete screen shows the XP and HEATING UP (%s)" % [row[0], ChallengeShow.rewards_of(res)])
		# settled once: the next game pays nothing more
		var x1 := _xp_total(p)
		var got2 := CoachEvents.award_game(c, c.team(), lines, true, "", [9, 6])
		r.check(_xp_total(p) - x1 == int((got2.get(p.id, {}) as Dictionary).get("xp", 0)), "T8 %s: never paid twice" % row[0])

func _dev_fail() -> void:
	var c := _career(920)
	var p := _dev(c)
	var ev := _chal(c, p, "g", 2, "medium")
	var safe := CoachEvents.offer(c, ev, 0)
	r.check(String(safe.head) == "GUARANTEED" and int(safe.xp) > 0 and int(safe.pp) == 0, "F1: the safe answer is guaranteed XP, no Polo Points")
	CoachEvents.apply(c, ev, 1)
	var x0 := _xp_total(p)
	var b0 := CoachEvents.bar_pct(p)
	var got := CoachEvents.award_game(c, c.team(), _lines(c, p, {"g": 1}), true, "", [9, 6])
	var res: Dictionary = c.coach_results.back()
	r.check(String(res.outcome) == "fail" and _xp_total(p) - x0 == int((got.get(p.id, {}) as Dictionary).get("xp", 0)) and CoachEvents.bar_pct(p) == b0,
		"F2: a miss pays nothing (%s)" % res.note)
	r.check(ChallengeShow.consequence(res)[1] == "NO BONUS", "F3: CHALLENGE MISSED: NO BONUS")

# ------------------------------------------------------------------ combined targets (one bar each)
func _combos() -> void:
	# a combined total: ANY mix of his two numbers counts toward the same one target
	var cases := [
		["ga", 2, {"g": 2, "a": 0}, true], ["ga", 2, {"g": 0, "a": 2}, true], ["ga", 2, {"g": 1, "a": 1}, true],
		["ga", 2, {"g": 1, "a": 0}, false], ["ga", 2, {"g": 0, "a": 1}, false],
		["ga", 3, {"g": 1, "a": 2}, true], ["ga", 3, {"g": 0, "a": 3}, true], ["ga", 4, {"g": 2, "a": 1}, false],
		["stbl", 2, {"st": 1, "bl": 1}, true], ["stbl", 3, {"st": 2}, false],
		["stbl", 4, {"st": 0, "bl": 4}, true], ["stbl", 4, {"st": 3, "bl": 1}, true], ["stbl", 4, {"st": 2, "bl": 1}, false],
	]
	for cs in cases:
		var c := _career(930)
		var p := _dev(c)
		var o := CoachEvents.offer(c, _chal(c, p, cs[0], cs[1], "medium", "captains_speech"), 1)
		CoachEvents.apply(c, _chal(c, p, cs[0], cs[1], "medium", "captains_speech"), 1)
		CoachEvents.award_game(c, c.team(), _lines(c, p, cs[2]), true, "", [9, 6])
		var res: Dictionary = c.coach_results.back()
		r.check((String(res.outcome) == "ok") == bool(cs[3]), "C1 %s %d with %s: %s (%s)" % [cs[0], cs[1], cs[2], "made" if cs[3] else "missed", res.note])
		if bool(cs[3]):
			# the reward is the one offered, paid once (the pending entry is gone: nothing settles twice)
			r.check(int((res.get("paid", {}) as Dictionary).get("xp", -1)) == int(o.xp), "C1r %s %d with %s: pays the offered %d XP" % [cs[0], cs[1], cs[2], int(o.xp)])
			var n1 := c.coach_results.size()
			CoachEvents.award_game(c, c.team(), _lines(c, p, cs[2]), true, "", [9, 6])
			r.check(c.coach_results.size() == n1
				and c.coach_pending.filter(func(e): return int(e.get("pid", -1)) == p.id and e.has("stat")).is_empty(),
				"C1d %s %d: no duplicate reward from a second settlement" % [cs[0], cs[1]])
	# every number has to be HIS: a teammate's don't count
	var c := _career(931)
	var p := _dev(c)
	var mate: PoloPlayer = c.team().starters().filter(func(q): return q != p and not q.is_keeper())[0]
	CoachEvents.apply(c, _chal(c, p, "ga", 2, "medium", "captains_speech"), 1)
	var lines := _lines(c, p, {"g": 1, "a": 0})
	(lines[mate.id] as Dictionary).merge({"a": 3}, true)
	var res := _settle(c, lines, true)
	r.check(String(res.outcome) == "fail", "C2: a teammate's assists don't count toward his total")
	r.check(CoachEvents.target_label("ga", 2) == "RECORD 2 GOALS + ASSISTS" and CoachEvents.target_label("ga", 4) == "RECORD 4 GOALS + ASSISTS"
		and CoachEvents.target_label("stbl", 4) == "RECORD 4 STEALS + BLOCKS", "C3: combined totals read RECORD 2 GOALS + ASSISTS")
	r.check(ChallengeShow.progress_text({"stat": "ga", "n": 2, "have": 1}) == "1 / 2 GOALS + ASSISTS"
		and ChallengeShow.progress_text({"stat": "stbl", "n": 3, "have": 2}) == "2 / 3 STEALS + BLOCKS", "C5: combined progress is one count: 1 / 2 GOALS + ASSISTS")
	# no objective is a two-stat AND target any more
	for k in CoachEvents.OBJECTIVES:
		r.check(not String(CoachEvents.OBJECTIVES[k][0]).begins_with("and_"), "C6: %s is one number against one target" % k)
	# a save's retired AND target becomes its combined total (N goals AND N assists -> 2N goals + assists)
	var c2 := _career(932)
	var p2 := _dev(c2)
	CoachEvents.apply(c2, _chal(c2, p2, "ga", 2, "medium", "captains_speech"), 1)
	var e2: Dictionary = c2.coach_pending.back()
	e2["stat"] = "and_ga"
	e2["n"] = 1
	e2["label"] = "SCORE 1 GOAL AND RECORD 1 ASSIST"
	var c3 := Career.from_dict(c2.to_dict())
	var e3: Dictionary = c3.coach_pending.back()
	r.check(String(e3.stat) == "ga" and int(e3.n) == 2 and String(e3.label) == "RECORD 2 GOALS + ASSISTS", "C7: a saved AND target loads as RECORD 2 GOALS + ASSISTS (%s %d)" % [e3.stat, e3.n])
	Game.career = c3
	var res3 := _settle(c3, _lines(c3, c3.team().find_id(p2.id), {"g": 2, "a": 0}), true)
	r.check(String(res3.outcome) == "ok", "C8: ...and 2 goals, no assist, now complete it")
	var ev4 := _ev(c2, "captains_speech", p2, {"target": {"stat": "and_stbl", "n": 1, "label": "x", "name": "COMPLETE DEFENDER", "tier": "medium", "obj": "and_stbl"}})
	var t4 := CoachEvents.challenge(c2, ev4)
	r.check(String(t4.stat) == "stbl" and int(t4.n) == 2 and String(CoachEvents.offer(c2, ev4, 1).head) == "RECORD 2 STEALS + BLOCKS NEXT GAME",
		"C9: an unanswered event's AND target is offered as RECORD 2 STEALS + BLOCKS NEXT GAME")

# ------------------------------------------------------------------ keepers
func _keepers() -> void:
	for n in [4, 6, 8]:
		var c := _career(940 + n)
		var k := _dev(c, true)
		CoachEvents.apply(c, _chal(c, k, "sv", n, "medium", "keeper_confidence"), 1)
		var lines := _lines(c, k, {"sv": n, "ga": 12})   # (a poor save percentage: never what counts)
		var res := _settle(c, lines, false, [5, 12])
		r.check(String(res.outcome) == "ok", "G1: %d saves made, whatever the percentage (%s)" % [n, res.note])
	for oid in CoachEvents.OBJECTIVES:
		var lab := CoachEvents.target_label(String(CoachEvents.OBJECTIVES[oid][0]), int(CoachEvents.OBJECTIVES[oid][1]))
		r.check(not lab.contains("%") and not lab.contains("PERCENT"), "G2 %s: no save percentage (%s)" % [oid, lab])
	r.check(CoachEvents.FAMILIES.keeper == ["sv4", "sv6", "sv8", "sv10"], "G3: keeper targets 4 / 6 / 8 (10 for a busy one)")
	# a keeper's target is set from his own expected saves: never one he can hardly make
	var c := _career(948)
	var k := _dev(c, true)
	for o in CoachEvents.objectives_for(c, k, "keeper_confidence"):
		r.check(float(o[1]) >= float(CoachEvents.TIER_P.hard), "G4 %s: a fair chance (%.2f)" % [o[0], float(o[1])])
	var back: PoloPlayer = null
	for q in c.team().roster:
		if q.is_keeper() and not q in c.team().starters():
			back = q
	if back != null:
		r.check(CoachEvents.objectives_for(c, back, "keeper_confidence").is_empty(), "G5: a backup keeper who won't play gets no saves challenge")

# ------------------------------------------------------------------ dilemmas: PROTECT YOUR STAR
## A starter at 80% HEATING UP who is graded BAD: as grade_team would leave him, and the grade's record.
func _graded_bad(c: Career, p: PoloPlayer, form: Array, bonus: float, heat: int) -> Dictionary:
	p.form = form.duplicate()
	p.heat = heat
	p.heat_bonus = bonus
	var heat0 := p.heat
	PlayerForm.push_grade(p, PlayerForm.BAD)
	return {"pid": p.id, "gr": PlayerForm.BAD, "heat0": heat0, "heat1": p.heat, "form": p.form.duplicate()}

func _protect() -> void:
	var c := _career(950)
	var p := _dev(c)
	c.add_credits(20, "TEST")
	var g := _graded_bad(c, p, [1, 1], 0.4, 0)   # (80% before: 2.4 of 3)
	var rv := {"team": {"g": [6, 9]}, "players": [], "won": false, "grades": [g]}
	var ctx := CoachEvents.when("protect_your_star", c, rv)
	r.check(not ctx.is_empty() and int(ctx.pid) == p.id, "P1: a BAD grade costing 50%+ brings PROTECT YOUR STAR")
	var ev := _ev(c, "protect_your_star", p, ctx)
	var rk := CoachEvents.risk(c, p, g)
	r.check(int(rk.keep_pct) == 80 and int(rk.now_pct) == 47 and int(rk.loss) == 33, "P2: CURRENT 80%%, AT RISK -33%% (the grade's real cost: %d -> %d)" % [rk.keep_pct, rk.now_pct])
	var lines := CoachEvents.risk_lines(c, ev)
	r.check(String(lines[0][0]) == "CURRENT HEATING UP: 80%" and String(lines[1][0]) == "AT RISK: -33%", "P3: the story panel says it (%s)" % str(lines))
	var a := CoachEvents.offer(c, ev, 0)
	var b := CoachEvents.offer(c, ev, 1)
	r.check(int(a.cost) == 5 and a.rows.any(func(x): return String(x[0]) == "PRESERVE 80% HEATING UP"), "P4: DEFEND HIM: -5 POLO POINTS, PRESERVE 80%%")
	r.check(int(b.cost) == 0 and b.rows.any(func(x): return String(x[0]) == "-33% HEATING UP"), "P5: HOLD HIM ACCOUNTABLE: 0, -33%%")
	# B: the grade stands as it is: nothing more taken
	var c2 := Career.from_dict(c.to_dict())
	Game.career = c2
	var p2 := c2.team().find_id(p.id)
	var w2 := c2.wallet()
	CoachEvents.apply(c2, _ev(c2, "protect_your_star", p2, ctx), 1)
	r.check(CoachEvents.bar_pct(p2) == 47 and c2.wallet() == w2, "P6: accepted: 47%%, no cost, no second penalty (%d%%)" % CoachEvents.bar_pct(p2))
	# A: the Polo Points spent, the bar exactly as it was
	Game.career = c
	var w := c.wallet()
	var snap := CoachEvents.kept_snap(c, ev)
	CoachEvents.apply(c, ev, 0)
	r.check(c.wallet() == w - 5 and CoachEvents.bar_pct(p) == 80, "P7: protected: -5, 80%% kept (%d%%, %d)" % [CoachEvents.bar_pct(p), c.wallet() - w])
	r.check(int(p.form.back()) == 0, "P8: the BAD grade itself forgiven (no penalty applied and handed back)")
	r.check(not snap.is_empty() and roundi(float(snap.bar) * 100.0) == 80, "P9: the card's bar is the real one (80%%)")
	# once: applying it again changes nothing and takes nothing
	var w1 := c.wallet()
	r.check(CoachEvents.apply(c, ev, 0).is_empty() and c.wallet() == w1 and CoachEvents.bar_pct(p) == 80, "P10: it can't be bought twice")
	# the next game grades him from 80%, the BAD grade gone for good
	PlayerForm.push_grade(p, 0)
	r.check(CoachEvents.bar_pct(p) == 80, "P11: a NORMAL game next keeps him at 80%% (%d%%)" % CoachEvents.bar_pct(p))

func _protect_star() -> void:
	var c := _career(951)
	var p := _dev(c)
	c.add_credits(20, "TEST")
	var g := _graded_bad(c, p, [1, 1, 1, 0, 0], 0.0, 1)   # (HOT; the grade cools him out of it)
	r.check(p.heat == 0, "S1: the BAD grade cost him his Hot Star (heat %d)" % p.heat)
	var rv := {"team": {"g": [6, 9]}, "players": [], "won": false, "grades": [g]}
	var ctx := CoachEvents.when("protect_your_star", c, rv)
	r.check(not ctx.is_empty(), "S2: an active Hot Star at risk brings PROTECT YOUR STAR")
	var ev := _ev(c, "protect_your_star", p, ctx)
	var rk := CoachEvents.risk(c, p, g)
	r.check(bool(rk.star) and int(rk.keep_heat) == 1, "S3: what's at risk is his Hot Star")
	CoachEvents.apply(c, ev, 0)
	r.check(p.heat == 1, "S4: protected: he keeps his Hot Star (heat %d)" % p.heat)
	# not permanent: the rules go on as ever (two BAD games and it's gone)
	PlayerForm.push_grade(p, PlayerForm.BAD)
	PlayerForm.push_grade(p, PlayerForm.BAD)
	r.check(p.heat == 0, "S5: no permanent protection: bad games still cool him off")

func _protect_poor() -> void:
	var c := _career(952)
	var p := _dev(c)
	var g := _graded_bad(c, p, [1, 1], 0.4, 0)
	while c.wallet() > 0:
		c.spend_credits(mini(c.wallet(), 100), "TEST")
	c.add_credits(2, "TEST")
	var ev := _ev(c, "protect_your_star", p, {"grade": g})
	var why := CoachEvents.blocked(c, ev, 0)
	r.check(why.contains("NEEDS 5 POLO POINTS"), "N1: can't afford it: the protection disabled, the price said (%s)" % why)
	r.check(CoachEvents.apply(c, ev, 0).is_empty() and c.wallet() == 2 and CoachEvents.bar_pct(p) == 47, "N2: nothing spent, nothing protected, never below zero")
	r.check(CoachEvents.blocked(c, ev, 1) == "" and not CoachEvents.apply(c, ev, 1).is_empty(), "N3: the other answer is still there")

func _rough_night_needs_risk() -> void:
	var c := _career(953)
	var p := _dev(c)
	var g := _graded_bad(c, p, [0, -1], 0.0, 0)   # (nothing to lose: no run, no progress)
	var rv := {"team": {"g": [6, 9]}, "players": [], "won": false, "grades": [g]}
	r.check(CoachEvents.when("rough_night", c, rv).is_empty() and CoachEvents.when("protect_your_star", c, rv).is_empty(),
		"R1: a BAD grade with nothing at risk brings no dilemma")
	var g2 := _graded_bad(c, p, [1], 0.0, 0)   # (33% before: a small setback)
	var rv2 := {"team": {"g": [6, 9]}, "players": [], "won": false, "grades": [g2]}
	r.check(not CoachEvents.when("rough_night", c, rv2).is_empty() and CoachEvents.when("protect_your_star", c, rv2).is_empty(),
		"R2: a smaller setback is A ROUGH NIGHT, not PROTECT YOUR STAR")
	r.check(int(CoachEvents.DILEMMA_COST.rough_night) < int(CoachEvents.DILEMMA_COST.protect_your_star), "R3: it costs less to protect")

func _discipline() -> void:
	var c := _career(960)
	var p: PoloPlayer = c.team().starters().filter(func(q): return not q.is_keeper())[1]
	var pl := func(ex: int) -> Dictionary:
		return {"pid": p.id, "name": p.short_name(), "last": p.last, "pos": p.pos, "year": p.year, "gk": false, "g": 0, "a": 0, "sh": 1, "st": 0, "bl": 0, "ed": 0, "ex": ex, "sv": 0, "ga": 0}
	var rv := {"team": {"g": [6, 9]}, "players": [pl.call(2)], "won": false}
	r.check(CoachEvents.when("practice_discipline", c, rv).is_empty(), "D1: no disciplinary record, no accusation")
	rv.players = [pl.call(3)]
	var ctx := CoachEvents.when("practice_discipline", c, rv)
	r.check(not ctx.is_empty() and int(ctx.pid) == p.id, "D2: three exclusions (fouled out) committed bring it, about him")
	var ev := _ev(c, "practice_discipline", p, ctx)
	c.add_credits(10, "TEST")
	var w := c.wallet()
	CoachEvents.apply(c, ev, 0)
	r.check(c.wallet() == w - 3 and not p.is_suspended(), "D3: PRIVATE INTERVENTION: -3, he keeps his spot")
	var c2 := _career(961)
	var p2 := c2.team().find_id(p.id)
	var ev2 := _ev(c2, "practice_discipline", p2, ctx)
	var w2 := c2.wallet()
	CoachEvents.apply(c2, ev2, 1)
	r.check(p2.is_suspended() and c2.wallet() == w2 and PoloTeam.legal(c2.team().starters()), "D4: SET AN EXAMPLE: benched, free, the lineup still legal")

func _cost_of_victory() -> void:
	var c := _career(965)
	c.training = {"focus": "balanced", "intensity": 3}
	var heavy: Array = c.team().starters().slice(1, 4).map(func(q): return q.id)
	var ev := _ev(c, "cost_of_victory", c.team().find_id(heavy[0]), {"heavy": heavy})
	c.add_credits(10, "TEST")
	CoachEvents.apply(c, ev, 0)
	r.check(String(c.coach_recovery.get("mode", "")) == "rest", "V1: EXTRA RECOVERY recorded for the week")
	var rep := {"hurt": [heavy[0]]}
	Development.injure(c.team().find_id(heavy[0]), c.rng)
	CoachEvents.recovery_week(c, rep, c.rng)
	r.check(not c.team().find_id(heavy[0]).is_injured() and c.coach_recovery.is_empty(), "V2: the week's knock caught; settled once")
	# PUSH THROUGH IT: their week really is riskier (measured over many weeks)
	var hurt := 0
	var n := 400
	for i in n:
		var c2 := c
		c2.coach_recovery = {"pids": heavy, "mode": "push", "made": [0, 0]}
		for id in heavy:
			Development.heal(c2.team().find_id(int(id)))
		var rp := {"hurt": []}
		CoachEvents.recovery_week(c2, rp, c2.rng)
		hurt += (rp.hurt as Array).size()
	var extra := float(hurt) / (n * heavy.size())
	var want := Training.injury_chance(c) * (CoachEvents.PUSH_RISK_MULT - 1.0)
	r.check(absf(extra - want) < 0.05, "V3: PUSH THROUGH IT adds the extra injury risk it says (%.3f, want %.3f)" % [extra, want])
	for id in heavy:
		Development.heal(c.team().find_id(int(id)))

# ------------------------------------------------------------------ program opportunities
func _program() -> void:
	var cases := [["recruiting_ripple", true, [9, 6], true], ["recruiting_ripple", false, [6, 9], false],
		["trap_game", true, [9, 7], false], ["trap_game", true, [12, 6], true], ["lockdown", true, [9, 5], true], ["lockdown", true, [14, 12], false]]
	for cs in cases:
		var c := _career(970)
		var p := _dev(c)
		var ev := _ev(c, cs[0], null)
		var o := CoachEvents.offer(c, ev, 1)
		var pp0 := _coach_pp(c)
		var xp0 := CoachEvents.xp_sum(c.team())
		var b0 := CoachEvents.bar_pct(p)
		CoachEvents.apply(c, ev, 1)
		var tg := CoachEvents.team_goal(c, ev)
		var got := CoachEvents.award_game(c, c.team(), _lines(c, null, {}, int(cs[2][1])), bool(cs[1]), "", cs[2])
		var res: Dictionary = c.coach_results.back()
		var game := 0
		for id in got:
			game += int(got[id].get("xp", 0))
		r.check((String(res.outcome) == "ok") == bool(cs[3]), "O1 %s %s: %s (%s)" % [cs[0], cs[2], "earned" if cs[3] else "missed", tg.label])
		r.check(_coach_pp(c) - pp0 == (int(o.pp) if cs[3] else 0), "O2 %s: +%d POLO POINTS only on success" % [cs[0], o.pp])
		r.check(CoachEvents.xp_sum(c.team()) - xp0 == game and CoachEvents.bar_pct(p) == b0, "O3 %s: no XP, no HEATING UP" % cs[0])
		r.check(ChallengeShow.is_team(res) and CoachEvents.is_stat_result(res), "O4 %s: its result shows with the team logo" % cs[0])

# ------------------------------------------------------------------ HEATING UP
func _hot_uncapped() -> void:
	var c := _career(980)
	var p := _dev(c)
	p.heat_bonus = 1.2   # (40%)
	r.check(CoachEvents.bar_pct(p) == 40, "H1: 40%% to start")
	CoachEvents.pay(c, c.team(), p, 0, CoachEvents.hot_parts_for(p, 20), 0)
	r.check(CoachEvents.bar_pct(p) == 60, "H2: +20%% is 40%% -> 60%% (%d%%)" % CoachEvents.bar_pct(p))
	CoachEvents.pay(c, c.team(), p, 0, CoachEvents.hot_parts_for(p, 20), 0)
	r.check(CoachEvents.bar_pct(p) == 80, "H3: no coaching cap: 60%% -> 80%% (%d%%)" % CoachEvents.bar_pct(p))
	var paid := CoachEvents.pay(c, c.team(), p, 0, CoachEvents.hot_parts_for(p, 20), 0)
	r.check(p.heat == 1 and bool(paid.unlock), "H4: 80%% -> 100%%: the Hot Star unlocked")
	# the card shows the partial gain (10% -> 20%)
	var q: PoloPlayer = c.team().starters().filter(func(x): return x != p and not x.is_keeper())[0]
	q.form = []
	q.heat = 0
	q.heat_bonus = 0.3
	var snap := CoachEvents.card_snap(q)
	CoachEvents.pay(c, c.team(), q, 0, CoachEvents.hot_parts_for(q, 10), 0)
	var cd := CoachEvents.card_pair(q, snap)
	r.check(not cd.is_empty() and roundi(float(cd.before.bar) * 100.0) == 10 and roundi(float(cd.after.bar) * 100.0) == 20, "H5: the card animates 10%% -> 20%%")
	# a loss animates down too (the dilemma's setback card)
	var c2 := _career(981)
	var p2 := _dev(c2)
	var g := _graded_bad(c2, p2, [1, 1], 0.4, 0)
	var ev := _ev(c2, "protect_your_star", p2, {"grade": g})
	var keep := CoachEvents.kept_snap(c2, ev)
	var now := CoachEvents.card_snap(p2)
	r.check(float(keep.bar) > float(now.bar), "H6: HOLD HIM ACCOUNTABLE's card goes down (%.2f -> %.2f)" % [keep.bar, now.bar])

# ------------------------------------------------------------------ XP and his potential
func _xp_cap() -> void:
	var c := _career(985)
	var p := _dev(c)
	# room for exactly 30 more XP: every box but one bought, and that one nearly paid for
	var keys: Array = p.key_ratings()
	for k in keys:
		p.attrs[k] = float(p.attr_pot[k])
	p.attrs[keys[0]] = float(p.attr_pot[keys[0]]) - 0.5   # (one box left)
	Attributes.sync(p)
	p.tokens = 0
	p.xp = maxi(0, Development.xp_needed(p) - 30)
	var room := Development.xp_room(p)
	var ev := _chal(c, p, "g", 1, "hard")
	var o := CoachEvents.offer(c, ev, 0)
	if room < int(o.xp_offer):
		r.check(int(o.xp) == room and o.rows.any(func(x): return String(x[0]).contains("ONLY %d FITS" % room)), "X1: the card says only %d of %d fits (%s)" % [room, o.xp_offer, o.rows])
	var w := c.wallet()
	var paid := CoachEvents.pay(c, c.team(), p, int(o.xp_offer), 0.0, 0)
	r.check(int(paid.xp) == mini(room, int(o.xp_offer)) and c.wallet() == w, "X2: paid what fits (%d), never turned into Polo Points" % paid.xp)
	r.check(not CoachEvents.xp_text(c, p.id, 100).contains("POLO"), "X3: no MAX XP Polo Points promised")

# ------------------------------------------------------------------ saves
func _save_reload() -> void:
	var c := _career(990)
	var p := _dev(c)
	CoachEvents.apply(c, _chal(c, p, "a", 1, "easy"), 1)
	var c2 := Career.from_dict(c.to_dict())
	Game.career = c2
	var p2 := c2.team().find_id(p.id)
	r.check(c2.coach_pending.size() == 1 and int(c2.coach_pending[0].v) == CoachEvents.VERSION, "L1: the challenge survives a reload as made")
	var x0 := _xp_total(p2)
	var got := CoachEvents.award_game(c2, c2.team(), _lines(c2, p2, {"a": 1}), true, "", [9, 6])
	var paid := _xp_total(p2) - x0 - int((got.get(p2.id, {}) as Dictionary).get("xp", 0))
	r.check(paid == 60, "L2: and pays once, as offered (%d)" % paid)
	var c3 := Career.from_dict(c2.to_dict())
	var p3 := c3.team().find_id(p.id)
	r.check(_xp_total(p3) == _xp_total(p2) and is_equal_approx(p3.heat_bonus, p2.heat_bonus) and p3.heat == p2.heat and c3.wallet() == c2.wallet(),
		"L3: XP, HEATING UP, Hot Stars and Polo Points saved as they are")
	# an unanswered event an older build saved: retired, nothing paid or taken
	var d := c2.to_dict()
	d["pending_event"] = {"id": "rough_night", "pid": p.id, "story": 0, "vars": {}}
	var c4 := Career.from_dict(d)
	r.check(c4.pending_event.is_empty(), "L4: an older build's unanswered event is retired on load")
	# an older build's pending challenge (Polo Points beside XP): settles exactly as offered, once
	var d2 := c2.to_dict()
	d2["coach_pending"] = [{"eid": 99, "event": "star_in_making", "title": "A STAR IN THE MAKING", "k": "chal", "pid": p.id, "stat": "g", "n": 1,
		"pp": 3, "rxp": 80, "rhot": 0.3, "reward": "+80 XP", "label": "X", "team": c2.school, "made": [c2.year, c2.week], "games": 0}]
	var c5 := Career.from_dict(d2)
	Game.career = c5
	var p5 := c5.team().find_id(p.id)
	var pp0 := _coach_pp(c5)
	CoachEvents.award_game(c5, c5.team(), _lines(c5, p5, {"g": 1}), true, "", [9, 6])
	r.check(_coach_pp(c5) - pp0 == 3 and c5.coach_pending.is_empty(), "L5: an older challenge pays what it promised, once")
	# a dilemma answered then reloaded can't be answered again: its grade is gone
	var c6 := _career(991)
	var p6 := _dev(c6)
	c6.add_credits(20, "TEST")
	var g := _graded_bad(c6, p6, [1, 1], 0.4, 0)
	var ev := _ev(c6, "protect_your_star", p6, {"grade": g})
	CoachEvents.apply(c6, ev, 0)
	var c7 := Career.from_dict(c6.to_dict())
	Game.career = c7
	var w7 := c7.wallet()
	r.check(CoachEvents.apply(c7, ev, 0).is_empty() and c7.wallet() == w7, "L6: reloading can't buy the same protection twice")

# ------------------------------------------------------------------ the audit's fixes
func _audit_fixes() -> void:
	var c := _career(995)
	# THE CAPTAIN'S SPEECH: never without a next game
	var lead := CoachEvents.leader(c)
	var rv := {"team": {"g": [10, 5]}, "won": true, "players": [{"pid": lead.id, "name": lead.short_name(), "gk": lead.is_keeper(), "year": lead.year, "pos": lead.pos,
		"g": 2, "a": 1, "sh": 3, "st": 1, "bl": 0, "ed": 0, "ex": 0, "sv": 0, "ga": 0}], "grades": []}
	var saved := c.schedule.duplicate(true)
	for w in c.schedule.size():
		for g in c.my_games(c.schedule[w]):
			if g.r == null:
				g.r = {"s": [1, 0], "w": 0}
	r.check(not CoachEvents._next_game(c) and CoachEvents.when("captains_speech", c, rv).is_empty(), "A1: no next game, no CAPTAIN'S SPEECH")
	c.schedule = saved
	# THE LEARNING EXPERIENCE: its words are his own objective
	var chs := CoachEvents.choices_for({"id": "learning_experience"})
	r.check(not String(chs[1].text).to_upper().contains("WIN") and String(chs[1].text).to_upper().contains("HIS OWN"), "A2: THE LEARNING EXPERIENCE's challenge says it's his own (%s)" % chs[1].text)
	# PROVE ME WRONG: judged as the starter he'll be
	var t := c.team()
	var back: PoloPlayer = null
	for q in t.roster:
		if not q in t.starters() and not q.is_keeper() and not CoachEvents.promotion(t, q).is_empty():
			back = q
			break
	if back != null:
		var bench := CoachEvents.expected_line(c, back, false)
		var start := CoachEvents.expected_line(c, back, true)
		r.check(float(start.g) > float(bench.g) * 3.0, "A3: PROVE ME WRONG reads him as a starter (%.2f vs %.2f goals)" % [start.g, bench.g])
		var ev := _ev(c, "prove_me_wrong", back, {"starting": true})
		var ch := CoachEvents.challenge(c, ev)
		var o := CoachEvents.offer(c, ev, 1)
		if not ch.is_empty():
			var tier: Dictionary = CoachEvents.TIER_REWARD[String(ch.tier)]
			r.check(int(o.xp_offer) == int(tier.xp) + int(CoachEvents.PMW_BONUS.xp), "A4: and starting a backup pays a risk bonus (+%d XP)" % CoachEvents.PMW_BONUS.xp)
	# a star and a backup aren't set the same scoring target
	var star: PoloPlayer = null
	for q in t.starters():
		if not q.is_keeper() and (star == null or q.shoot > star.shoot):
			star = q
	star.stats = {"gp": 10, "g": 30, "a": 10}
	if back != null:
		back.stats = {"gp": 10, "g": 5, "a": 2}
		var top := func(p: PoloPlayer) -> int:
			var best := 0
			for o in CoachEvents.objectives_for(c, p, "star_in_making", p == back):
				if String(CoachEvents.OBJECTIVES[o[0]][0]) == "g":
					best = maxi(best, int(CoachEvents.OBJECTIVES[o[0]][1]))
			return best
		r.check(int(top.call(star)) > int(top.call(back)), "A5: a 3-goal star's scoring target is bigger than a 0.5-goal backup's (%d vs %d)" % [top.call(star), top.call(back)])

## A simmed game: the board's steals and blocks are the very numbers the challenges settle on.
func _sim_box() -> void:
	var c := _career(997)
	var out := c.sim_my_game()
	var rv: Dictionary = out.get("review", {})
	var lines: Dictionary = (out.get("dev", {}) as Dictionary).get("lines", {})
	var same := not rv.is_empty() and not lines.is_empty()
	for pl in rv.get("players", []):
		var ln: Dictionary = lines.get(int(pl.pid), {})
		if int(pl.st) != int(ln.get("st", 0)) or int(pl.bl) != int(ln.get("bl", 0)) or int(pl.g) != int(ln.get("g", 0)) or int(pl.a) != int(ln.get("a", 0)):
			same = false
	r.check(same and not rv.has("estimated"), "B1: a simmed game's box score and the challenges read the same steals, blocks, goals, assists")
	r.check(not (rv.get("grades", []) as Array).is_empty(), "B2: the review carries the game's grades (the dilemmas read them)")

# ------------------------------------------------------------------ whole seasons
## Simmed seasons with every game's event answered (A or B, half each, a dilemma's A only when it
## can be afforded): each kind's share of the events, and how often each kind of challenge is
## made. `show`: print everything (the measurement); else just check the shares are near target.
func measure_events(runner, seasons: int, show: bool) -> void:
	r = runner
	var by_cat := {}
	var by_id := {}
	var tries := {}   # kind -> [made, tries]
	var events := 0
	var games := 0
	var pp_in := 0
	var pp_out := 0
	var xp_paid := 0
	var tiers := {}
	for sd in [701, 702, 703]:
		var c := Career.new_game(["GWU", "CULA", "WAGN"][sd % 3], "M", "M", sd)
		Game.career = c
		var die := RandomNumberGenerator.new()
		die.seed = sd
		for s in seasons:
			var label := c.season_label()
			var guard := 0
			while c.season_label() == label and guard < 40:
				guard += 1
				c.queue.clear()
				while c.has_game():
					var n0 := c.coach_results.size()
					var out := c.sim_my_game()
					for k in range(n0, c.coach_results.size()):
						var res: Dictionary = c.coach_results[k]
						if not res.has("v"):
							continue
						var kind := String(res.get("obj", res.get("need", "?")))
						if res.has("stat") and not res.has("obj"):
							kind = String(res.stat)
						if not tries.has(kind):
							tries[kind] = [0, 0]
						tries[kind][1] += 1
						if String(res.outcome) == "ok":
							tries[kind][0] += 1
							xp_paid += int(res.get("paid", {}).get("xp", 0))
							pp_in += int(res.get("paid", {}).get("pp", 0))
					var rv: Dictionary = out.get("review", {})
					if rv.is_empty():
						continue
					games += 1
					var ev := CoachEvents.roll(c, rv)
					if ev.is_empty():
						continue
					events += 1
					var cat := CoachEvents.category(ev)
					by_cat[cat] = int(by_cat.get(cat, 0)) + 1
					by_id[String(ev.id)] = int(by_id.get(String(ev.id), 0)) + 1
					if cat == "dev":
						var tr := String(CoachEvents.challenge(c, ev).get("tier", "?"))
						tiers[tr] = int(tiers.get(tr, 0)) + 1
					var pick := die.randi() % 2
					if CoachEvents.blocked(c, ev, pick) != "":
						pick = 1 - pick
					var w0 := c.wallet()
					CoachEvents.apply(c, ev, pick)
					var dw := c.wallet() - w0
					if dw > 0:
						pp_in += dw
					else:
						pp_out -= dw
				c.end_week()
				if c.phase == "cuts":
					c.phase = "done"
	Game.career = null
	var share := func(k: String) -> float: return float(by_cat.get(k, 0)) / maxf(1.0, events)
	if show:
		print("games %d, events %d (%.0f%%)" % [games, events, 100.0 * events / maxf(1, games)])
		print("  kinds: development %.1f%%  dilemmas %.1f%%  program %.1f%%" % [100.0 * share.call("dev"), 100.0 * share.call("dilemma"), 100.0 * share.call("program")])
		var ids := by_id.keys()
		ids.sort()
		for id in ids:
			print("    %-22s %4d  (%.1f%%)" % [id, by_id[id], 100.0 * by_id[id] / maxf(1, events)])
		print("  development difficulty: %s" % str(tiers))
		var ks := tries.keys()
		ks.sort()
		for k in ks:
			print("    challenge %-10s made %3d of %3d  (%.0f%%)" % [k, tries[k][0], tries[k][1], 100.0 * tries[k][0] / maxf(1, tries[k][1])])
		print("  Polo Points: +%d earned, -%d spent; challenge XP paid %d" % [pp_in, pp_out, xp_paid])
	r.check(share.call("dev") > 0.5 and share.call("dev") < 0.8, "M1: development about 65%% of events (%.2f)" % share.call("dev"))
	r.check(share.call("dilemma") > 0.12 and share.call("dilemma") < 0.38, "M2: dilemmas about 25%% (%.2f)" % share.call("dilemma"))
	r.check(share.call("program") > 0.03 and share.call("program") < 0.2, "M3: program opportunities about 10%% (%.2f)" % share.call("program"))
