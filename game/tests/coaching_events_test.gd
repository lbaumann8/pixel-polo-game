extends RefCounted
## COACHING EVENTS (CoachEvents): how often each kind comes (42), and the screen (37). The rewards
## themselves (a guaranteed answer or a clear next-game risk, Polo Points only) are coach_simple's.
## This file's helpers (careers, players, events, played games) are shared with coach_simple and
## coach_stakes. Played games go through finish_my_game (a match's box), simulated ones through
## sim_my_game: both settle through Career._award_game_xp.
##   godot --headless --path game -- --test coaching_events

var r
var pg   # (the postgame test's match-box helper)

func run(runner) -> void:
	r = runner
	pg = load("res://tests/postgame_test.gd").new()
	print("coaching events: decisions & consequences")
	Store.reset_for_tests()
	Game.progress = Progression.fresh()
	_distribution()
	await _screen()
	Game.career = null
	Game.goto("title")
	await r.get_tree().process_frame

func _frames(n: int = 2) -> void:
	for _i in n:
		await r.get_tree().process_frame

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
	var t := p.xp
	for n in Development.level_index(p):
		t += Development.xp_required(n)
	return t

## A developing starter (room to grow), field player unless `gk`.
func _dev(c: Career, gk := false) -> PoloPlayer:
	for p in c.team().starters():
		if p.is_keeper() == gk and Development.boxes_left(p) >= 4 and p.tokens == 0:
			return p
	for p in c.team().starters():
		if p.is_keeper() == gk:
			for k in p.key_ratings():
				p.attr_pot[k] = minf(10.0, p.attrs[k] + 3.0)
			p.tokens = 0
			return p
	return null

func _ev(c: Career, id: String, p: PoloPlayer, extra: Dictionary = {}) -> Dictionary:
	var ev := {"id": id, "pid": p.id if p != null else -1, "story": 0, "vars": {"name": p.short_name().to_upper() if p != null else ""},
		"pids": c.team().starters().map(func(q): return q.id), "field": [], "year": c.year, "week": c.week}
	ev.merge(extra, true)
	return ev

## A played game: `win` 8-2 (a goal each to the seven's field players, more to `who`), else 1-9.
func _play(c: Career, win: bool, goals_for: Array = []) -> Dictionary:
	var seven := c.team().starters()
	var us: Array = goals_for if not goals_for.is_empty() else ([1, 1, 2, 3, 4, 5, 6, 6] if win else [1])
	var box: Dictionary = pg._box(c, us, 2 if win else 9, {"saves": 8})
	return c.finish_my_game(box)

# ------------------------------------------------------------------ 38
# ------------------------------------------------------------------ 39
# ------------------------------------------------------------------ 41
## A bench player who can legally start, and the event for him.
## Polo Points the coaching events have paid this season (the season's credit log).
func coach_pp(c: Career) -> int:
	var n := 0
	for row in c.season.get("credit_log", []):
		if String(row[0]) == "COACHING EVENT":
			n += int(row[1])
	return n

func _backup(c: Career) -> Dictionary:
	var rv := {"team": {"g": [5, 6]}, "players": []}
	return CoachEvents._when_pmw(c, rv)

# ------------------------------------------------------------------ 40
# ------------------------------------------------------------------ 42 + rarity
## Many rolls on a game where most events fit: the categories near their targets, discipline and
## PROVE ME WRONG rare.
func _distribution() -> void:
	var c := _career(314)
	var seven := c.team().starters()
	var players: Array = []
	for p: PoloPlayer in seven:
		var gk := p.is_keeper()
		players.append({"pid": p.id, "name": p.short_name(), "last": p.last, "pos": p.pos, "year": p.year, "gk": gk,
			"g": 3 if p == seven[1] else 0, "a": 2 if p == seven[1] else 0, "sh": 5, "st": 3 if p == seven[2] else 0, "bl": 1,
			"ed": 0, "sv": 14 if gk else 0, "ga": 6 if gk else 0})
	var rv := {"team": {"g": [7, 6]}, "players": players, "won": true, "streak": 3}
	var counts := {}
	var n := 0
	var team_n := 0
	for i in 3000:
		c.event_log = []
		var ev := CoachEvents.roll(c, rv)
		if ev.is_empty():
			continue
		n += 1
		if CoachEvents.is_team(ev):
			team_n += 1
		var cat := String(CoachEvents.scenario(String(ev.id)).cat)
		counts[cat] = int(counts.get(cat, 0)) + 1
		counts[String(ev.id)] = int(counts.get(String(ev.id), 0)) + 1
	var share := func(k: String) -> float: return float(counts.get(k, 0)) / maxf(1.0, n)
	print("    kinds: dev %.2f dilemma %.2f program %.2f  pmw %.3f" % [share.call("dev"), share.call("dilemma"), share.call("program"), share.call("prove_me_wrong")])
	r.check(share.call("dev") > share.call("dilemma") and share.call("dilemma") > share.call("program") and share.call("program") > 0.0,
		"24: development most common, then dilemmas, program opportunities least")
	r.check(share.call("prove_me_wrong") < share.call("star_in_making"), "23: PROVE ME WRONG less common than the ordinary challenges (%.3f)" % share.call("prove_me_wrong"))
	var team_share := float(team_n) / maxf(1.0, n)
	r.check(team_share > 0.0 and team_share < 0.25, "team results (program opportunities) a minority (%.2f team)" % team_share)
	var rate := float(n) / 3000.0
	r.check(rate > 0.55 and rate < 0.65, "42: ~60%% of games still bring an event (%.2f)" % rate)

# ------------------------------------------------------------------ 37
func _screen() -> void:
	var c := _career(315)
	var p := _dev(c)
	c.pending_event = _ev(c, "star_in_making", p, {"vars": {"name": p.short_name().to_upper(), "line": "2 goals and 4 assists", "cls": "freshman"}})
	Game.goto("coach_event")
	await _frames(3)
	var scr = Game.current_screen
	var face: Control = scr.find_child("Portrait", true, false)
	r.check(face != null and int(face.get_meta("pid", -1)) == p.id, "37: his own portrait on a player event")
	var desc: Label = scr.find_child("Description", true, false)
	r.check(desc != null and desc.text.ends_with("?") and desc.text.split(" ").size() <= 40, "37: a short story that ends in the question (%s)" % (desc.text if desc else "-"))
	var o0: Node = scr.find_child("Choice0", true, false)
	var o1: Node = scr.find_child("Choice1", true, false)
	var head0 := o0.find_child("OfferHead", true, false) as Label if o0 else null
	var head1 := o1.find_child("OfferHead", true, false) as Label if o1 else null
	r.check(head0 != null and head0.text == "GUARANTEED" and head1 != null and head1.text.ends_with("NEXT GAME"), "37: GUARANTEED / the condition (%s)" % (head1.text if head1 else "-"))
	r.check(o0.find_child("OfferRewards", true, false) != null and o1.find_child("OfferRewards", true, false) != null, "37: each card's rewards")
	var o1d := CoachEvents.offer(c, c.pending_event, 1)
	r.check(o1.find_child("RewardXP", true, false) != null and o1.find_child("RewardHot", true, false) != null and o1.find_child("RewardPP", true, false) == null,
		"37: CHALLENGE HIM shows XP and the Hot Star's HEATING UP, and no Polo Points (development) (%s)" % str(o1d.rows))
	r.check(head1.get_theme_color("font_color") == UI.GOLD, "37: the condition in yellow")
	var bar1: Control = o1.find_child("ProgressBar", true, false)
	r.check(bar1 != null and o0.find_child("ProgressBar", true, false) == null and bar1.get_meta("progress") == [0, int(o1d.n), String(ChallengeShow.UNITS[String(o1d.stat)][1])],
		"37: the challenge's progress bar under its objective: 0 / %d (none on the guaranteed card) (%s)" % [int(o1d.n), str(bar1.get_meta("progress") if bar1 else "-")])
	r.check(bar1 != null and bar1.get_global_rect().position.y >= head1.get_global_rect().end.y and bar1.get_global_rect().end.x <= o1.get_global_rect().end.x + 1,
		"37: ...beneath the objective, inside its card")
	var lines1: Array = o1.find_children("*", "Label", true, false).map(func(l): return (l as Label).text)
	r.check(lines1.has("IF FAILED:") and lines1.has("NO BONUS"), "37: IF FAILED: NO BONUS (%s)" % str(lines1))
	# a win challenge: 0 / 1 WIN
	var bp: Dictionary = CoachEvents.offer(c, _ev(c, "recruiting_ripple", null), 1)
	var wb: Control = scr.progress_bar(String(bp.stat), int(bp.n), 0)
	r.check(wb.get_meta("progress") == [0, 1, "WIN"], "37: a win challenge's bar: 0 / 1 WIN")
	wb.free()
	r.check(scr.find_child("Choice0", true, false) != null and scr.find_child("Choice1", true, false) != null and scr.find_child("Confirm", true, false) != null, "37: two decision panels and CONFIRM")
	r.check(scr.find_child("Recorded", true, false) != null, "37: his recorded line")
	c.credits = 0
	Store.vault = 0
	c.pending_event = _ev(c, "recruiting_ripple", null, {"vars": {"feat": "3 straight wins."}})
	Game.goto("coach_event")
	await _frames(3)
	scr = Game.current_screen
	r.check(scr.find_child("Logo", true, false) != null and scr.find_child("Portrait", true, false) == null, "37: a team event shows the logo")
	var b1: Control = scr.find_child("Choice1", true, false)
	r.check(b1 != null and String(b1.get_meta("blocked", "")) == "", "37: no answer costs anything: with no Polo Points, both can be picked")
	var cf: Button = scr.find_child("Confirm", true, false)
	r.check(cf != null and cf.disabled, "37: CONFIRM disabled until an answer is picked")
	scr.pick = 0
	scr._confirm()
	await _frames(1)
	r.check(scr.find_child("Result", true, false) != null and c.pending_event.is_empty(), "37: confirmed: applied once, the result shown")
	scr._leave()
	await _frames(2)
	# a settled consequence comes first in the next postgame, shown once
	c.coach_results.append({"eid": 99, "event": "prove_me_wrong", "title": "PROVE ME WRONG", "k": "pmw", "pid": p.id, "outcome": "fail", "note": "LOST",
		"label": "X STARTS", "lines": [["TEAM PENALTY: 0.75X GAME XP (100 -> 75)", "bad"]], "shown": false, "year": c.year, "week": c.week})
	Game.goto("coach_event")
	await _frames(3)
	scr = Game.current_screen
	var verdict: Label = scr.find_child("Verdict", true, false)
	r.check(verdict != null and verdict.text == "THE GAMBLE BACKFIRED", "41: an older save's wager keeps its own result: THE GAMBLE BACKFIRED")
	scr._leave()
	await _frames(2)
	# a decision made now: BONUS EARNED or NO BONUS, never red
	c.coach_results.append({"eid": 100, "event": "captains_speech", "title": "THE CAPTAIN'S SPEECH", "k": "result", "pid": p.id, "outcome": "fail", "note": "LOST",
		"label": "WIN NEXT GAME", "pp": 5, "lines": [["NO BONUS", "info"]], "shown": false, "year": c.year, "week": c.week})
	Game.goto("coach_event")
	await _frames(3)
	scr = Game.current_screen
	verdict = scr.find_child("Verdict", true, false)
	r.check(verdict != null and verdict.text == "THE CAPTAIN'S SPEECH: NO BONUS" and verdict.get_theme_color("font_color") != Color("ff5a5a"), "37: lost: NO BONUS, not shown as a penalty")
	scr._leave()
	await _frames(2)
	r.check(CoachEvents.unshown(c).is_empty(), "42: shown once")
	Game.goto("title")
	await _frames(1)

# ------------------------------------------------------------------ shots
##   godot --path game -- --test coaching_events_png <dir>
static func shots(runner, out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var tree: SceneTree = runner.get_tree()
	Store.reset_for_tests()
	Game.progress = Progression.fresh()
	var t := new()
	t.r = runner
	var c := t._career(320)
	c.credits = 60
	var p: PoloPlayer = c.team().starters()[3]
	var snap := func(name: String) -> void:
		await tree.create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		runner.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
		print("  shot ", name)
	c.pending_event = t._ev(c, "star_in_making", p, {"vars": {"name": p.short_name().to_upper(), "line": "2 goals and 4 assists", "cls": "freshman"}})
	Game.goto("coach_event")
	await snap.call("e1_star")
	Game.current_screen.pick = 1
	Game.current_screen._render()
	await snap.call("e2_star_picked")
	var ctx := CoachEvents._when_pmw(c, {"team": {"g": [5, 6]}, "players": []})
	var b := c.team().find_id(int(ctx.pid))
	c.pending_event = t._ev(c, "prove_me_wrong", b, {"place": ctx.place, "displaced": ctx.displaced, "vars": ctx.vars})
	Game.goto("coach_event")
	await snap.call("e3_pmw")
	c.pending_event = t._ev(c, "recruiting_ripple", null, {"vars": {"feat": "3 straight wins, the latest 9-7."}})
	Game.goto("coach_event")
	await snap.call("e4_ripple")
	# the overhaul's new screens: a dilemma with real stakes, an AND target, the protected card
	var q: PoloPlayer = c.team().starters()[2]
	q.form = [1, 1]
	q.heat = 0
	q.heat_bonus = 0.4
	PlayerForm.push_grade(q, PlayerForm.BAD)
	var gq := {"pid": q.id, "gr": PlayerForm.BAD, "heat0": 0, "heat1": q.heat, "form": q.form.duplicate()}
	c.pending_event = t._ev(c, "protect_your_star", q, {"v": CoachEvents.VERSION, "grade": gq, "vars": {"name": q.short_name().to_upper(), "score": "6-9"}})
	Game.goto("coach_event")
	await snap.call("e4b_protect")
	c.pending_event = t._ev(c, "captains_speech", p, {"v": CoachEvents.VERSION, "target": CoachEvents._target("ga", 2, "medium", false),
		"vars": {"name": p.short_name().to_upper(), "score": "11-6"}})
	Game.goto("coach_event")
	await snap.call("e4c_and_target")
	c.pending_event = t._ev(c, "protect_your_star", q, {"v": CoachEvents.VERSION, "grade": gq, "vars": {"name": q.short_name().to_upper(), "score": "6-9"}})
	Game.goto("coach_event")
	await tree.create_timer(0.3).timeout
	Game.current_screen.pick = 0
	Game.current_screen._confirm()
	await snap.call("e4d_protected_card")
	var pc: Node = Game.overlay.find_child("ProgressCard", false, false)
	if pc != null:
		pc.skip()
		await snap.call("e4e_protected_card_end")
		pc.close()
	c.pending_event = {}
	CoachEvents.apply(c, t._ev(c, "prove_me_wrong", b, {"place": ctx.place, "displaced": ctx.displaced}), 1)
	var dctx := CoachEvents._when_discipline(c, {"team": {"g": [5, 6]}, "players": []})
	if not dctx.is_empty():
		CoachEvents.apply(c, t._ev(c, "practice_discipline", c.team().find_id(int(dctx.pid))), 1)
	c.pending_event = {}
	Game.goto("matchup")
	await snap.call("e5_pregame")
	Game.goto("roster")
	await snap.call("e6_roster")
	c.coach_results.append({"eid": 98, "event": "prove_me_wrong", "title": "PROVE ME WRONG", "k": "pmw", "pid": b.id, "outcome": "fail", "note": "LOST",
		"label": "%s STARTS" % b.short_name().to_upper(), "lines": [["TEAM PENALTY: 0.75X GAME XP (212 -> 159)", "bad"], ["%s: 0.75X GAME XP (40 -> 30)" % b.short_name().to_upper(), "bad"],
		["%s'S XP BAR RESET: 245 XP LOST (0 / 467)" % b.short_name().to_upper(), "bad"]], "shown": false, "year": c.year, "week": c.week})
	c.coach_results.append({"eid": 97, "event": "star_in_making", "title": "A STAR IN THE MAKING", "k": "chal", "pid": p.id, "outcome": "ok", "note": "%s: 4 OF 3" % p.short_name().to_upper(),
		"label": "%s 3 GOALS + ASSISTS" % p.short_name().to_upper(), "lines": [["2X GAME XP ACTIVATED: %s 62 -> 124 XP" % p.short_name().to_upper(), "good"]], "shown": false, "year": c.year, "week": c.week})
	Game.goto("coach_event", {"review": false})
	await snap.call("e7_results")
	# Developer Mode's PREVIEW ALL: every event's screen, stepped through with NEXT
	c.coach_results.clear()
	var was_dev = Game.settings.get("dev_mode", false)
	Game.settings["dev_mode"] = true
	var lab = load("res://src/ui/screens/coach_lab.gd")
	var n: int = lab.screen_tour().size()
	Game.goto("coach_event", lab.tour_params(0))
	for i in n:
		var stop: Array = lab.screen_tour()[i]
		await snap.call("t%02d_%s%s" % [i + 1, stop[0], "_special" if stop[1] else ""])
		Game.current_screen._tour_step(1)
	Game.settings["dev_mode"] = was_dev
	Game.career = null
