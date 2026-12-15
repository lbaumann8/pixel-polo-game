extends RefCounted
## MAX XP -> POLO POINTS, and the cleaned-up coaching progression card:
##   ROOM        Development.xp_room is exactly what award_xp can still use (its potential's limit,
##               not one upgrade's requirement)
##   CONVERSION  a fully developed man's coaching XP paid as Polo Points by its size and kind
##               (CoachEvents.MAX_XP_TIERS: GUARANTEED 1-3, a CHALLENGE made 3-5; a team reward
##               capped at MAX_XP_CAP in all); a man who can still use XP gets XP, never points;
##               never a penalty, never without the career; into the wallet once, counted as
##               earned by playing, saved and loaded
##   COACHING    since the overhaul coaching XP is never converted: a fully developed man is told
##               NO XP: FULLY DEVELOPED (coach_overhaul). What still converts is a challenge an older
##               save left riding on a game (fixed XP): made, the challenge tier at settlement
##   NO CARD     MAX XP's small notice (MaxXpNotice) and its coins, once; it ends by itself in
##               about a second, or on a tap
##   THE CARD    one XP bar (no OVR, no XP numbers), the back's 100% and no percentage changes
##   godot --headless --path game -- --test max_xp

var r
var ce   # (the coaching events test: its career, player and game helpers)

func _frames(n: int = 2) -> void:
	for _i in n:
		await r.get_tree().process_frame

func run(runner) -> void:
	r = runner
	print("max XP -> Polo Points")
	ce = load("res://tests/coaching_events_test.gd").new()
	ce.r = runner
	ce.pg = load("res://tests/postgame_test.gd").new()
	Store.reset_for_tests()
	Game.progress = Progression.fresh()
	Wallet.unshown.clear()
	_rate()
	_room()
	_convert()
	_settled()
	await _answer_maxed()
	await _notice_motion()
	await _card_text()
	PointsReward.force_motion = false
	Wallet.unshown.clear()
	Game.career = null
	Store.reset_for_tests()

## A fully developed man: every attribute at its ceiling.
func _maxed(p: PoloPlayer) -> void:
	for k in p.key_ratings():
		p.attr_pot[k] = p.attrs[k]
	Development.reconcile(p)

## A man `room` XP from fully developed: one upgrade left to earn, `room` XP short of it.
func _nearly(p: PoloPlayer, room: int) -> void:
	for k in p.key_ratings():
		p.attr_pot[k] = minf(10.0, p.attrs[k] + 2.0)
	Development.ensure(p)
	p.tokens = Development.boxes_left(p) - 1
	p.xp = Development.xp_needed(p) - room

func _rate() -> void:
	var ok := true
	for row in [[1, 1], [25, 1], [39, 1], [40, 2], [60, 2], [79, 2], [80, 3], [90, 3], [400, 3], [0, 0], [-40, 0]]:
		ok = ok and CoachEvents.max_xp_points(int(row[0]), "now") == int(row[1]) and CoachEvents.max_xp_points(int(row[0])) == int(row[1])
	r.check(ok, "rate: guaranteed 1-39 XP -> 1, 40-79 -> 2, 80+ -> 3; nothing for none or a penalty")
	ok = true
	for row in [[1, 3], [30, 3], [39, 3], [40, 4], [79, 4], [80, 5], [160, 5], [0, 0], [-10, 0]]:
		ok = ok and CoachEvents.max_xp_points(int(row[0]), "chal") == int(row[1])
	r.check(ok, "rate: challenge 1-39 XP -> 3, 40-79 -> 4, 80+ -> 5")
	r.check(CoachEvents.max_xp_points(CoachEvents.XP.leader) == 3, "rate: RECOGNIZE THE LEADER's +90 XP -> +3")

func _room() -> void:
	var c: Career = ce._career(901)
	var p: PoloPlayer = ce._dev(c)
	_nearly(p, 20)
	r.check(Development.xp_room(p) == 20, "room: one upgrade left, 20 XP short: 20 XP of room (%d)" % Development.xp_room(p))
	var q: PoloPlayer = ce._dev(c)
	q.tokens = 0
	q.xp = 0
	var need := Development.xp_needed(q)
	r.check(Development.xp_room(q) > need, "room: a developing man's room is his whole potential, not his next upgrade (%d > %d)" % [Development.xp_room(q), need])
	# award_xp agrees: his room all goes in, one XP more is dropped
	var room := Development.xp_room(p)
	Development.award_xp(p, room)
	r.check(Development.xp_room(p) == 0 and p.tokens == Development.boxes_left(p), "room: award_xp takes exactly that much to his last upgrade")
	_maxed(q)
	r.check(Development.xp_room(q) == 0, "room: a fully developed man has none")

func _convert() -> void:
	var c: Career = ce._career(902)
	c.credits = 0
	var team := c.team().starters()
	# fully developed: 80 XP -> 3 points, nothing else changes
	var a: PoloPlayer = team[1]
	_maxed(a)
	var w0 := c.wallet()
	var e0 := c.pp_earned
	var x0 := a.xp
	var t0 := a.tokens
	var lines := CoachEvents.give_xp([a], 80, c)
	r.check(c.wallet() - w0 == 3 and c.pp_earned - e0 == 3 and a.xp == x0 and a.tokens == t0,
		"convert: fully developed, +80 XP -> +3 Polo Points, counted as earned (%d), no XP or upgrade" % (c.wallet() - w0))
	r.check(lines.any(func(l): return "MAX XP" in String(l)) and lines.any(func(l): return "+3{coin}" in String(l)), "convert: ...and it says so (%s)" % str(lines))
	r.check(Wallet.unshown_for(c) >= 3, "convert: listed for the earning animation")
	w0 = c.wallet()
	CoachEvents.give_xp([a], 400, c)
	r.check(c.wallet() - w0 == 3, "convert: a guaranteed reward never pays more than 3 (+400 XP: %d)" % (c.wallet() - w0))
	w0 = c.wallet()
	CoachEvents.give_xp([a], 400, c, "chal")
	r.check(c.wallet() - w0 == 5, "convert: a challenge's never more than 5 (+400 XP: %d)" % (c.wallet() - w0))
	# nearly developed: he can still use XP, so XP up to his limit and no points
	var b: PoloPlayer = team[2]
	_nearly(b, 20)
	var xb := ce._xp_total(b) as int
	w0 = c.wallet()
	lines = CoachEvents.give_xp([b], 80, c)
	r.check(ce._xp_total(b) - xb == 20 and c.wallet() == w0 and Development.xp_room(b) == 0,
		"convert: 20 XP from his limit: +20 XP, no points (he wasn't maxed) (%d XP, %d)" % [ce._xp_total(b) - xb, c.wallet() - w0])
	r.check(lines.any(func(l): return "+20 XP" in String(l)), "convert: ...+20 XP said (%s)" % str(lines))
	# developing: XP as before, no points
	var d: PoloPlayer = ce._dev(c)
	d.tokens = 0
	d.xp = 0
	w0 = c.wallet()
	var xd := ce._xp_total(d) as int
	CoachEvents.give_xp([d], 80, c)
	r.check(ce._xp_total(d) - xd == 80 and c.wallet() == w0, "convert: a developing man gets his 80 XP, no points")
	# never a penalty, never without the career
	w0 = c.wallet()
	CoachEvents.give_xp([a], -40, c)
	CoachEvents.give_xp([a], 0, c)
	CoachEvents.give_xp([a], 80)
	r.check(c.wallet() == w0, "convert: a penalty, nothing, or no career: no points")
	# a team award: each developed man's share, MAX_XP_CAP at most for the whole reward
	w0 = c.wallet()
	xd = ce._xp_total(d)
	CoachEvents.give_xp([a, d], 40, c)
	r.check(c.wallet() - w0 == 2 and ce._xp_total(d) - xd == 40, "convert: +40 XP each to a team: the developed man's 2 points, the other his XP (%d)" % (c.wallet() - w0))
	var many: Array = team.slice(3, 7)
	for q in many:
		_maxed(q)
	w0 = c.wallet()
	CoachEvents.give_xp(many, 30, c, "chal")
	r.check(c.wallet() - w0 == CoachEvents.MAX_XP_CAP, "convert: four developed men, a challenge's +30 XP each: %d for the reward, not 12 (%d)" % [CoachEvents.MAX_XP_CAP, c.wallet() - w0])
	# saved and loaded
	var back := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	r.check(back.credits == c.credits and back.pp_earned == c.pp_earned, "convert: saved and loaded, the same Polo Points and lifetime earned")
	Game.career = null

## An older save's A ROUGH NIGHT challenge (+160 XP if made), for a fully developed man: converted
## like every coaching challenge: made, a medium challenge's rewards (his XP none: he's fully
## developed), and the CHALLENGE RESULT popup says so.
func _settled() -> void:
	var c: Career = ce._career(903)
	var team := c.team().starters()
	var p: PoloPlayer = team[3]
	_maxed(p)
	var i := team.find(p)
	c.coach_seq += 1
	c.coach_pending.append({"k": "chal", "stat": "ga", "n": 2, "xp": CoachEvents.XP.rough_ok, "fail_mult": 0.5, "pp_cap": CoachEvents.MAX_XP_CAP,
		"label": "OLD", "reward": "+160 XP", "eid": c.coach_seq, "event": "rough_night", "title": "A ROUGH NIGHT", "pid": p.id,
		"team": c.school, "made": [c.year, c.week], "games": 0})
	var w0 := c.wallet()
	ce._play(c, true, [i, i, i, i, i, 1, 2, 3])
	var res: Dictionary = c.coach_results.back()
	if String(res.outcome) != "ok":
		r.check(false, "settled: the staged game should make the challenge (%s)" % str(res.outcome))
		return
	var want: int = CoachEvents.LEGACY_TIER.medium.pp
	r.check(c.wallet() - w0 >= want and int(res.applied.get("pp", 0)) == want and ChallengeShow.rewards_of(res).any(func(x): return x[0] == CoachEvents.pp_words(want)),
		"settled: an older save's +160 XP challenge is converted: made, that build's medium rewards (its Polo Points as promised), as the popup says (%s)" % str(ChallengeShow.rewards_of(res)))
	r.check(int(res.paid.xp) == 0 and int(res.paid.get("max_pp", 0)) == 0 and int(res.paid.get("cap", 0)) == int(CoachEvents.LEGACY_TIER.medium.xp)
		and ChallengeShow.rewards_of(res).any(func(x): return String(x[0]).contains("FULLY DEVELOPED")),
		"settled: fully developed: his XP isn't turned into Polo Points (the overhaul), and the popup says why (%s)" % str(ChallengeShow.rewards_of(res)))
	Game.career = null

## A fully developed man's coaching answer: his XP reward is MAX XP (+3 POLO POINTS), said on
## the choice and paid once on CONFIRM (a second press pays nothing).
func _answer_maxed() -> void:
	var c: Career = ce._career(906)
	var p: PoloPlayer = c.team().starters()[2]
	_maxed(p)
	Wallet.unshown.clear()
	var w0 := c.wallet()
	c.pending_event = ce._ev(c, "defensive_masterclass", p, {"vars": {"name": p.short_name().to_upper(), "line": "4 steals"}})
	var oa := CoachEvents.offer(c, c.pending_event, 0)
	var want := CoachEvents.MAX_XP_PP
	Game.goto("coach_event")
	await _frames(3)
	var scr = Game.current_screen
	scr.pick = 0
	scr._confirm()
	scr._confirm()   # (a second press: nothing)
	await _frames(1)
	r.check(int(oa.xp) == 0 and oa.rows.any(func(x): return String(x[0]) == "MAX XP (+3 POLO POINTS)" and String(x[1]) == "max") and c.wallet() - w0 == want,
		"maxed: GIVE HIM THE GAME BALL for a fully developed man: MAX XP (+3 POLO POINTS) shown and paid once (%d)" % (c.wallet() - w0))
	var d := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	r.check(d.credits == c.credits and d.pending_event.is_empty(), "maxed: saved and loaded, the points kept, the event answered")
	scr._leave()
	await _frames(2)
	Game.career = null

## The notice with motion: MAX XP! / +4 POLO POINTS, the coins at its pop, gone in about a second;
## a tap ends it early with its coins flown once.
func _notice_motion() -> void:
	var c: Career = ce._career(907)
	Game.goto("hub", {}, false)
	await _frames(2)
	Wallet.unshown.clear()
	c.add_credits(4, "MAX XP")
	var done := [0]
	UI.drawn_log = null
	var n := MaxXpNotice.play(4, func(): done[0] += 1, true)
	await _frames(1)
	var texts: Array = n.find_children("*", "Label", true, false).map(func(l): return (l as Label).text)
	r.check(texts == ["MAX XP!", "+4 POLO POINTS"], "notice: MAX XP! / +4 POLO POINTS (%s)" % str(texts))
	n._process(MaxXpNotice.COINS_AT + 0.01)
	r.check(Wallet.unshown_for(c) == 0 and done[0] == 0, "notice: the coins fly as it pops in")
	n._process(MaxXpNotice.TIME)
	await _frames(1)
	r.check(done[0] == 1 and not is_instance_valid(n), "notice: gone after about %.1f s, then on" % MaxXpNotice.TIME)
	# a tap first: over at once, its coins once
	c.add_credits(3, "MAX XP")
	var m := MaxXpNotice.play(3, func(): done[0] += 1, true)
	await _frames(1)
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	m._input(tap)
	m._input(tap)
	await _frames(1)
	r.check(done[0] == 2 and Wallet.unshown_for(c) == 0, "notice: a tap ends it, its coins flown once, done once")
	Game.career = null

func _card_text() -> void:
	var c: Career = ce._career(905)
	Game.goto("hub", {}, false)
	await _frames(2)
	var p: PoloPlayer = ce._dev(c)
	var l := Development.level_index(p)
	var need := Development.xp_needed(p)
	var data := {"before": {"l": l, "x": maxi(0, need - 300), "hb": 0.0, "bar": 0.0, "bl": "HOT STAR PROGRESS", "next": "1ST HOT STAR", "st": "HEATING UP"},
		"after": {"l": l, "x": maxi(0, need - 230), "hb": 0.2, "bar": 0.2, "bl": "HOT STAR PROGRESS", "next": "1ST HOT STAR", "st": "HEATING UP"}}
	var card := ProgressCard.play(p, c.team(), data, "praise", "", Callable(), true)
	card.t = card._start("xp") + 0.5
	UI.drawn_log = []
	await _frames(2)
	var front: Array = UI.drawn_log
	card.t = card.total
	UI.drawn_log = []
	await _frames(2)
	var back: Array = UI.drawn_log
	UI.drawn_log = null
	card.dismiss()
	r.check(front.has("+70 XP") and not front.has("OVR") and not front.any(func(s): return String(s).contains(" / ")), "card: the front: +70 XP, no OVR or XP numbers (%s)" % str(front))
	r.check(back.has("20%") and back.has("NEXT: 1ST HOT STAR") and back.has("HEATING UP"), "card: the back: his 20%%, HEATING UP, NEXT (%s)" % str(back))
	r.check(not back.has("+20%") and not back.any(func(s): return String(s).contains("->") or String(s).ends_with("% >")), "card: the back: no 0%% -> 20%%, no +20%%")
	r.check(card.foot_h < 52.0 and card._back_bar().end.y + 14.0 <= card._local().end.y, "card: the foot as tall as what it says (%d), the back's NEXT inside the card" % card.foot_h)
	Game.career = null

# ------------------------------------------------------------------ screenshots
## The card's steps (front mid-XP, the flip, the back, done), a fully developed man's MAX XP! and
## its Polo Points with HOT STAR PROGRESS too, a nearly developed man's XP and points, and MAX XP's
## small notice (no card).
##   godot --path game -- --test max_xp_png /tmp/mx
static func shots(runner, out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var tree: SceneTree = runner.get_tree()
	var snap := func(name: String) -> void:
		await RenderingServer.frame_post_draw
		runner.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	Store.reset_for_tests()
	Game.settings.tour_seen = true
	var c := Career.new_game("WAGN", "Sam", "Rivera", 31)
	c.queue.clear()
	Game.career = c
	Game.goto("hub", {}, false)
	await tree.create_timer(0.5).timeout
	for ch in Game.overlay.get_children():
		ch.queue_free()
	var p: PoloPlayer = c.team().starters()[2]
	var l := Development.level_index(p)
	var need := Development.xp_needed(p)
	var hs := {"bl": "HOT STAR PROGRESS", "next": "1ST HOT STAR", "st": "HEATING UP"}
	var b0 := {"l": l, "x": maxi(0, need - 300), "hb": 0.0, "bar": 0.0}
	b0.merge(hs)
	var a0 := {"l": l, "x": maxi(0, need - 230), "hb": 0.2, "bar": 0.2}
	a0.merge(hs)
	var card := ProgressCard.play(p, c.team(), {"before": b0, "after": a0}, "praise", "", Callable(), true)
	for step in [["card_xp", card._start("xp") + 0.5], ["card_xp_done", card._end("xp") + 0.1], ["card_flip", card._start("flip") + 0.18],
			["card_hot", card._start("hot") + 0.45], ["card_done", card.total + 0.2]]:
		card.t = float(step[1])
		if card.t >= card.total:
			card._show_continue()
		await snap.call(String(step[0]))
	card.dismiss()
	# fully developed: MAX XP! and +40 POLO POINTS
	var mx := {"l": l, "x": 0, "max": true, "hb": 0.0, "bar": 0.4}
	mx.merge(hs)
	var mx2 := mx.duplicate()
	mx2.hb = 0.2
	mx2.bar = 0.6
	var maxed := ProgressCard.play(p, c.team(), {"before": mx, "after": mx2, "pp": 4}, "praise", "", Callable(), true)
	for step in [["max_xp", maxed._start("xp") + 0.2], ["max_pp", maxed._start("pp") + 0.5], ["max_hot", maxed._start("hot") + 0.6]]:
		maxed.t = float(step[1])
		await snap.call(String(step[0]))
	maxed.dismiss()
	# nearly developed: +20 XP to a full bar, and +30 POLO POINTS
	var nb := {"l": l, "x": need - 20, "hb": 0.0, "bar": 0.0}
	nb.merge(hs)
	var na := {"l": l + 1, "x": 0, "max": true, "hb": 0.0, "bar": 0.0}
	na.merge(hs)
	var part := ProgressCard.play(p, c.team(), {"before": nb, "after": na, "pp": 3}, "praise", "", Callable(), true)
	part.t = part._end("pp") + 0.3
	await snap.call("partial_done")
	part.dismiss()
	# MAX XP alone: the small notice
	var nt := MaxXpNotice.play(4, Callable(), true)
	nt._process(0.5)
	await snap.call("max_notice")
	nt.dismiss()
	# the Hot Star unlock (the same card): its eruption's BAR FULL!, and the finished card
	var un := ProgressCard.unlock(p, c.team(), PlayerForm.NORMAL, PlayerForm.HOT, 0.6, Callable(), true)
	for step in [["unlock_erupt", un._start("erupt") + 0.3], ["unlock_done", un.total + 0.2]]:
		un.t = float(step[1])
		if un.t >= un.total:
			un._show_continue()
		await snap.call(String(step[0]))
	un.dismiss()
	# the decision: a fully developed leader (RECOGNIZE THE LEADER: +3 POLO POINTS) and three maxed
	# starters (CHALLENGE THE TEAM: +30 XP EACH, MAXED: +3 EACH, the cap)
	var lead := CoachEvents.leader(c)
	if lead != null:
		for q in [lead] + c.team().starters().slice(1, 4):
			for k in (q as PoloPlayer).key_ratings():
				q.attr_pot[k] = q.attrs[k]
			Development.reconcile(q)
		c.pending_event = {"id": "captains_speech", "pid": lead.id, "story": 0, "vars": {"name": lead.short_name().to_upper(), "opp": "STANFORD", "why": ""},
			"pids": c.team().starters().map(func(q): return q.id), "field": [], "year": c.year, "week": c.week}
		Game.goto("coach_event")
		await tree.create_timer(0.5).timeout
		await snap.call("decision_maxed")
		c.pending_event = {}
	Game.career = null
	Store.reset_for_tests()
