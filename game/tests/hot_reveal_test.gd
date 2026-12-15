extends RefCounted
## The postgame HOT star reveal (HotReveal): who shows (only a
## player whose form went up in that game), the timings (in, heat, pulse, hold, out; a second
## red star longer; several players one after another), the summary's flow (FINAL, the reveal
## only if someone heated up, then the round; no PLAYER FORM table), that playing it changes no
## player, form or save.
##   godot --headless --path game -- --test hot_reveal

const N := PlayerForm.NORMAL
const H := PlayerForm.HOT
const V := PlayerForm.VERY_HOT

var r   # the test runner

func run(runner) -> void:
	r = runner
	print("hot star reveal")
	Store.reset_for_tests()
	var test_was := Game.test_mode
	Game.test_mode = true
	_who()
	_timing()
	_frames_of()
	_pose()
	await _drawing()
	await _summary_heats()
	await _summary_quiet()
	Game.test_mode = test_was

func _row(p, before: String, after: String) -> Dictionary:
	return {"p": p, "before": before, "after": after}

func _who() -> void:
	var cases := [[N, N, false], [N, H, true], [H, H, false], [H, V, true], [V, V, false], [V, H, false], [H, N, false],
		[V, N, false], [N, V, true]]
	for cs in cases:
		var got := HotReveal.heaters([_row(PoloPlayer.new(), cs[0], cs[1])])
		r.check((got.size() == 1) == bool(cs[2]), "%s -> %s: %s" % [cs[0], cs[1], "shown" if cs[2] else "no animation"])
	var a := PoloPlayer.new()
	var b := PoloPlayer.new()
	var rows := [_row(PoloPlayer.new(), N, N), _row(a, N, H), _row(PoloPlayer.new(), V, H), _row(b, H, V), _row(PoloPlayer.new(), H, H)]
	var hs := HotReveal.heaters(rows)
	r.check(hs.size() == 2 and hs[0].p == a and hs[1].p == b and hs[0].to == H and hs[1].from == H and hs[1].to == V,
		"only the two who heated up, in the rows' order, with their own levels")
	r.check(HotReveal.heaters([]).is_empty() and HotReveal.heaters([_row(PoloPlayer.new(), H, N)]).is_empty(), "nobody heated up: nothing to show")
	r.check(HotReveal.steps_of(N, H) == [[N, H]] and HotReveal.steps_of(H, V) == [[H, V]] and HotReveal.steps_of(N, V) == [[N, H], [H, V]]
		and HotReveal.steps_of(H, H).is_empty(), "the stars to heat: one a level, NORMAL to VERY HOT is both, in order")
	r.check(HotReveal.word_for(H) == "HEATING UP!" and HotReveal.word_for(V) == "ON FIRE!", "HEATING UP! for a first red star, ON FIRE! for a second")

func _item(from: String, to: String) -> Dictionary:
	return {"p": PoloPlayer.new(), "from": from, "to": to, "bar": 0.67}

## The unlock card itself (ProgressCard.unlock): the full sequence for a 1st Hot Star, a shorter one
## for a 2nd, the phases in order, the star landing in his red star's place, skip to the end.
func _timing() -> void:
	var c := Career.new_game("CULA", "A", "B", 12)
	var p: PoloPlayer = c.team().starters()[2]
	var one := ProgressCard.unlock(p, c.team(), N, H, 0.67, Callable(), true)
	var names: Array = one.phases.map(func(ph): return ph[0])
	r.check(names == ["enter", "flip", "heat", "erupt", "flipback", "pause", "slam", "celebrate"], "1st Hot Star: card, flip, heat, erupt, flip back, slam, celebrate (%s)" % str(names))
	r.check_between(one.total, 4.0, 5.0, "1st Hot Star: 4-5 s all told")
	r.check(is_equal_approx(one._end("heat") - one._start("heat"), 1.5) and is_equal_approx(one._end("erupt") - one._start("erupt"), 0.4),
		"...the heat 1.5 s, the eruption 0.4 s")
	r.check(one._end("flipback") - one._start("flipback") < one._end("flip") - one._start("flip"), "...the flip back faster than the first")
	r.check(one.face_state() == N and not one.is_second(), "before the slam his card shows his old form")
	one.t = one.land_t() + 0.01
	r.check(one.face_state() == H, "...once the star lands, his new one")
	r.check(one.slot_local() != Vector2.INF, "...and it lands in his star bar's red place")
	one.t = one._start("heat") + 0.1
	one.skip()
	r.check(one.is_done() and one.cont.visible and one.face_state() == H, "a tap: straight to the finished card, the star on it, CONTINUE")
	one.dismiss()
	var two := ProgressCard.unlock(p, c.team(), H, V, 0.75, Callable(), true)
	r.check(two.is_second() and two.total < one.total - 1.0 and two.has_phase("slam") and two.has_phase("erupt"), "2nd Hot Star: the same steps, shorter (%.1f s)" % two.total)
	two.dismiss()
	var still := ProgressCard.unlock(p, c.team(), N, H, 0.67, Callable(), false)
	r.check(still.is_done() and still.face_state() == H, "no motion: the finished card at once")
	still.dismiss()
	r.check(is_equal_approx(ProgressCard.FACE_W, preload("res://src/ui/screens/roster.gd").CARD.x * ProgressCard.SCALE)
		and is_equal_approx(ProgressCard.FACE_H, preload("res://src/ui/screens/roster.gd").CARD.y * ProgressCard.SCALE), "the card's face is the roster card at twice its size")

func _frames_of() -> void:
	var rows := [{"p": PoloPlayer.new(), "before": N, "after": H, "bar_before": 0.4}, {"p": PoloPlayer.new(), "before": H, "after": V}]
	var hs := HotReveal.heaters(rows)
	r.check(is_equal_approx(float(hs[0].bar), 0.4), "the bar starts where his progress stood before the game")
	r.check(is_equal_approx(float(hs[1].bar), float(PlayerForm.VERY_HOT_AT - 1) / PlayerForm.VERY_HOT_AT), "...a row without it: one GOOD game short")

func _pose() -> void:
	var fx := StarFx.new()
	r.check(fx.pose(N, H, -1.0) == N and fx.kind == "", "posed before it starts: as he was")
	r.check(fx.pose(N, H, 0.4) == H and fx.kind == "heat" and is_equal_approx(fx.t, 0.4), "posed mid-way: the heat animation at that time")
	r.check(fx.pose(N, H, 5.0) == H and fx.kind == "", "posed after: settled, the new red star")
	fx.free()

## Draws an unlock through: his roster card (name, position, year), the back's HOT STAR PROGRESS,
## HOT STAR UNLOCKED! and IS HEATING UP! once the star is on; two players one after the other.
func _drawing() -> void:
	var c := Career.new_game("CULA", "A", "B", 11)
	var p: PoloPlayer = c.team().starters()[2]
	var q: PoloPlayer = c.team().starters()[4]
	var host := Control.new()
	host.size = Vector2(480, 270)
	r.add_child(host)
	var rv := HotReveal.new()
	host.add_child(rv)
	await r.get_tree().process_frame
	r.check(rv.start([{"p": p, "from": N, "to": H, "bar": 0.67}, {"p": q, "from": H, "to": V, "bar": 0.75}], c.team(), true), "the reveal starts for two players")
	var card: ProgressCard = rv.card
	r.check(card != null and card.is_unlock() and card.p == p and card.count_text == "1 / 2", "the first player's unlock, 1 / 2")
	card.set_process(false)
	var logs := {}
	for k in [["front", 0.2], ["back", card._start("heat") + 0.5], ["done", card.total]]:
		card.t = k[1]
		UI.drawn_log = []
		card.queue_redraw()
		await _frames()
		logs[k[0]] = UI.drawn_log
	UI.drawn_log = null
	var lf: Array = logs.front
	r.check(lf.has(p.short_name()) and lf.has(Deck.pos_tag(p)) and lf.has(p.year_text()) and not lf.has("OVR"), "the front: his roster card (name, position, class year), its one XP bar (no OVR foot)")
	r.check(not lf.has(Scoreboard.abbr(c.team())), "...no team banner")
	r.check((logs.back as Array).has("HOT STAR PROGRESS") and (logs.back as Array).has(p.short_name()), "the back: HOT STAR PROGRESS, his name")
	var ld: Array = logs.done
	r.check(ld.has("HOT STAR UNLOCKED!") and ld.any(func(s): return String(s).ends_with("IS HEATING UP!")), "the end: HOT STAR UNLOCKED!, ... IS HEATING UP!")
	r.check(not (logs.back as Array).has("HOT STAR UNLOCKED!"), "...not before")
	card.cont.pressed.emit()
	await _frames()
	var card2: ProgressCard = rv.card
	r.check(card2 != null and card2.p == q and card2.is_second() and card2.count_text == "2 / 2", "CONTINUE: the second player's (a 2nd Hot Star)")
	card2.t = card2.total
	UI.drawn_log = []
	card2.queue_redraw()
	await _frames()
	var l2: Array = UI.drawn_log
	UI.drawn_log = null
	r.check(l2.has("2ND HOT STAR UNLOCKED!") and l2.any(func(s): return String(s).ends_with("IS ON FIRE!")), "...2ND HOT STAR UNLOCKED!, IS ON FIRE!")
	var done := [false]
	rv.finished.connect(func(): done[0] = true)
	card2.cont.pressed.emit()
	await _frames()
	r.check(done[0] and not rv.running and Game.overlay.find_child("ProgressCard", false, false) == null, "the last CONTINUE: finished, nothing left over")
	rv.start([_item(N, H), _item(N, H)], c.team(), true)
	rv.skip()
	await _frames()
	r.check(not rv.running and Game.overlay.find_child("ProgressCard", false, false) == null, "skip(): it all ends at once")
	host.queue_free()

## A real career game where one man heats up: the summary shows him (and only him), playing it
## changes nothing, and the career moves on once.
func _summary_heats() -> void:
	var tree: SceneTree = r.get_tree()
	Game.career = Career.new_game("WAGN", "A", "B", 57)
	var c := Game.career
	var st := MatchState.new()
	st.score = [6, 3]
	st.saves = [9, 5]
	var seven := c.team().starters()
	var scorer: PoloPlayer = seven[3]
	scorer.form = [1, 1]   # a third GOOD game heats him up
	scorer.heat = 0
	var hot_one: PoloPlayer = seven[5]
	hot_one.form = [1, 1, 1]
	hot_one.heat = 1       # HOT already: staying HOT isn't shown
	for _i in 4:
		st.goal_by[0].append(scorer)
		st.shot_by[0].append(scorer)
	var before := {}
	var looks := {}
	for p: PoloPlayer in c.team().roster:
		before[p.id] = p.heat
		looks[p.id] = JSON.stringify([p.attrs, p.attr_pot, p.stars, p.pot_stars])
	c.last_summary = c.finish_my_game(st.box(c.team(), c.opponent()))
	var rose: Array = c.team().roster.filter(func(p: PoloPlayer): return p.heat > int(before[p.id]))
	var forms := {}
	for p: PoloPlayer in c.team().roster:
		forms[p.id] = [p.form.duplicate(), p.heat]
	r.check(scorer.heat == 1 and rose.has(scorer), "four goals, his third GOOD game: HOT")
	Store.starter_offered = true
	var week := c.week
	Game.goto("game_summary")
	await tree.process_frame
	await tree.process_frame
	var scr = Game.current_screen
	r.check(scr.form.size() == 7 and scr.form.all(func(row): return row.has("raw") and row.has("exp") and row.has("pm") and row.has("grade")),
		"the grades are still made: RAW, EXPECTED, +/-, the grade, all seven")
	var shown: Array = scr.heaters.map(func(h): return h.p)
	r.check(shown.size() == rose.size() and rose.all(func(p): return shown.has(p)), "the reveal shows exactly the players whose form went up (%d)" % shown.size())
	r.check(not shown.has(hot_one) or int(before[hot_one.id]) < hot_one.heat, "a player who stayed HOT isn't shown")
	r.check(scr.heaters.all(func(h): return h.to == (h.p as PoloPlayer).form_state()), "...each ending on his saved form")
	scr.t = 1.0
	UI.drawn_log = []
	scr.tap(Vector2(10, 10))
	r.check(scr.stage == 1 and scr.reveal.running, "a tap on FINAL: the HOT STAR unlock")
	scr.t = 0.05
	scr.tap(Vector2(10, 10))
	r.check(scr.stage == 1 and scr.reveal.running, "a tap right away can't skip it (no double tap)")
	await _frames()
	var log: Array = UI.drawn_log
	UI.drawn_log = null
	r.check(not (log.has("RAW") or log.has("EXP") or log.has("GRADE") or log.has("EFF")), "the old PLAYER FORM table is gone")
	var uc: ProgressCard = scr.reveal.card
	r.check(uc != null and uc.is_unlock() and uc.p == scorer and uc.to_state == H and not uc.is_second(), "his 1st Hot Star: the full unlock")
	r.check(uc != null and uc.face_state() == scorer.form_state(), "...ending on his real, saved form")
	# CONTINUE through every card
	var guard := 0
	while is_instance_valid(scr) and scr.stage == 1 and guard < 10:
		var cd: ProgressCard = scr.reveal.card
		if cd != null:
			cd.cont.pressed.emit()
		await _frames()
		guard += 1
	await _frames()
	r.check(guard < 10 and Game.current_name == "player_development", "after the last CONTINUE it goes on to PLAYER DEVELOPMENT (%d)" % guard)
	var same := true
	var same_looks := true
	for p: PoloPlayer in c.team().roster:
		same = same and JSON.stringify(forms[p.id]) == JSON.stringify([p.form, p.heat])
		same_looks = same_looks and looks[p.id] == JSON.stringify([p.attrs, p.attr_pot, p.stars, p.pot_stars])
	r.check(same, "playing it graded nobody again: every form and heat as the game left them")
	r.check(same_looks, "...and no attribute or star changed")
	r.check(c.week == week, "the career hasn't moved on yet")
	var back := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	var bp: PoloPlayer = back.team().find_id(scorer.id)
	r.check(bp != null and bp.heat == scorer.heat and bp.form == scorer.form, "saved and loaded: his HOT star is still there")
	Game.career = null
	Game.goto("title")
	await tree.process_frame

## Nobody heats up: FINAL goes straight on to PLAYER DEVELOPMENT.
func _summary_quiet() -> void:
	var tree: SceneTree = r.get_tree()
	Game.career = Career.new_game("WAGN", "A", "B", 58)
	var c := Game.career
	for p: PoloPlayer in c.team().roster:
		p.form = []     # one game can't make a run of three
		p.heat = 0
	var st := MatchState.new()
	st.score = [2, 4]
	c.last_summary = c.finish_my_game(st.box(c.team(), c.opponent()))
	Store.starter_offered = true
	Game.goto("game_summary")
	await tree.process_frame
	var scr = Game.current_screen
	r.check(scr.heaters.is_empty() and scr.form.size() == 7, "nobody heated up (the seven were still graded)")
	scr.t = 1.0
	scr.tap(Vector2(10, 10))
	r.check(scr.done and not scr.reveal.running, "FINAL, tap: no reveal")
	await tree.process_frame
	await tree.process_frame
	r.check(Game.current_name == "player_development", "...straight on to PLAYER DEVELOPMENT")
	Game.career = null
	Game.goto("title")
	await tree.process_frame

## Two frames: the redraw queued in one is drawn by the next (headless has no frame_post_draw).
func _frames() -> void:
	await r.get_tree().process_frame
	await r.get_tree().process_frame

func _has_button(n: Node, text: String) -> bool:
	if n is Button and (n as Button).text == text and not n.is_queued_for_deletion():
		return true
	for ch in n.get_children():
		if not ch.is_queued_for_deletion() and _has_button(ch, text):
			return true
	return false
