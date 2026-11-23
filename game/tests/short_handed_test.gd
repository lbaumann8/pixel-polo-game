extends RefCounted
## PLAYING SHORT: a team with four ROLLED (from ten) can't make seven, so it's a man down for the
## rest of the game. Defending: a permanent 6 on 5 (Play.perm_man_up: the attack in its 4-2, the
## zone, man_up never counting down, no clock or push-in on the screen). Attacking: 5 on 6 (the spare
## defender doubles the centre: DefenseFormation.short_spare; no drop, no CALL DROP button).
##   godot --headless --path game -- --test short_handed

var r   # the test runner

func run(runner) -> void:
	r = runner
	print("playing short (permanent 6 on 5)")
	Store.reset_for_tests()
	Game.progress = Progression.fresh()
	_roll_four()
	_perm_6v5()
	_their_5v6()
	_your_5v6()
	_counter()
	_mid_roll()
	_full_game()

func _flow(seed_value: int = 77) -> MatchFlow:
	return MatchFlow.new(League.make_team(2, 1), League.make_team(3, 1), seed_value, 2.0)

func _avail(t: PoloTeam) -> Array:
	return t.roster.filter(func(q: PoloPlayer): return q.is_available())

func _run(f: MatchFlow, secs: float, attack: bool) -> void:
	var t := 0.0
	while t < secs and f.play != null and not f.play.over:
		if attack:
			f.tick_attack(1.0 / 60.0)
		else:
			f.tick_defense(1.0 / 60.0)
		t += 1.0 / 60.0

func _near_centre(p: Play, rad: float) -> int:
	var c := DefenseFormation.by_tag(p.attackers, "C")
	var n := 0
	for d in p.defenders:
		if not d.out and d.pos.distance_to(c.pos) <= rad:
			n += 1
	return n

# ------------------------------------------------------------------ the dev roll
func _roll_four() -> void:
	var f := _flow()
	f.play_short(1)
	var left := _avail(f.them)
	r.check(left.size() == 6, "four rolled: six left to play (%d)" % left.size())
	r.check(left.any(func(q: PoloPlayer): return q.is_keeper()), "a keeper is never the one rolled")
	r.check(f.them.roster.filter(func(q: PoloPlayer): return q.rolled).all(func(q: PoloPlayer): return f.state.pf_of(q) == MatchState.ROLL_AT),
		"each rolled man has his three exclusions on the record")
	r.check(_avail(f.us).size() == f.us.roster.size(), "the other team untouched")

# ------------------------------------------------------------------ your attack on the short team
func _perm_6v5() -> void:
	var f := _flow()
	f.play_short(1)
	f._start_attack(Play.Kind.HALF_COURT)
	var p := f.play
	r.check(p.perm_man_up and p.perm_on() and p.man_up >= Play.PERM_MAN_UP, "short defence: permanent 6 on 5 from the start")
	r.check(p.defense_short() and not p.attack_short(), "...their defence is the short one")
	r.check(p.defenders.filter(func(d: Swimmer): return d.out).size() == 1, "...one of their places empty")
	var homes := true
	for a in p.attackers:
		homes = homes and a.home == PlaySetup.HOME_4_2[a.tag]
	r.check(homes, "...your attack set up in the 4-2 (the regular 6 on 5)")
	r.check(p.bodies().size() == 12 and not p.bodies().any(func(s: Swimmer): return s.out),
		"the empty place isn't in the water (6 attackers, 5 defenders, a keeper)")
	_run(f, 6.0, true)
	if not p.over:
		var off := 0.0
		for a in p.attackers:
			off += a.pos.distance_to(a.home) / 6.0
		print("  6 s in: your attack %.2f m off its 4-2 spots on average" % off)
		r.check(off < 2.0, "your attack is in its 4-2 by 6 s in")
	_run(f, 19.0, true)
	if not p.over:
		r.check(p.man_up >= Play.PERM_MAN_UP, "no man-up clock: 25 s in it hasn't counted down")
		r.check(p.zone_set and p.defenders.filter(func(d: Swimmer): return not d.out and d.zlane >= 0).size() == 5,
			"their five play the man-down zone")
	r.check(not FormationBar.shown(f), "no CALL DROP on your attack")
	var e := f.events.filter(func(x): return String(x.k) in ["even", "man_up_carry"])
	r.check(e.is_empty(), "never back to 6 on 6 by a clock")
	# the possession's over: nothing carried into the next period's sprint
	f._note_carry(0, "buzzer")
	r.check(f.carry_man_up.is_empty(), "the permanent 6 on 5 isn't carried over (every possession sets it up)")
	# an exclusion on top of it: a real 20 s, and back to the permanent 6 on 5 after
	f._start_attack(Play.Kind.HALF_COURT)
	p = f.play
	var d0: Swimmer = p.defenders.filter(func(d: Swimmer): return not d.out)[1]
	p._exclusion(d0)
	r.check(not p.perm_on() and p.man_up <= Play.MAN_UP_TIME, "an exclusion on top: its own 20 s (4 on 6)")
	p.man_up = 0.01
	p.man_up_live = true
	p.restart = false
	p.freeze = 0.0
	p.step(0.05)
	r.check(p.perm_on() and p.man_up >= Play.PERM_MAN_UP and not d0.out, "...then back to the permanent 6 on 5, no 6 ON 6")

# ------------------------------------------------------------------ the short team's attack on you
func _their_5v6() -> void:
	var f := _flow()
	f.play_short(1)
	f._start_defense(Play.Kind.HALF_COURT)
	var p := f.play
	r.check(p.attack_short() and not p.perm_man_up and p.man_up <= 0.0, "short attack: 5 on 6, no man-up")
	r.check(DefenseFormation.short_spare(p) != null, "your spare defender (his man isn't there) is found")
	r.check(not FormationBar.shown(f), "no CALL DROP button against their 5 on 6")
	r.check(not f.select_formation(f.drop), "...and no drop can be called")
	var two := 0
	var frames := 0
	var t := 0.0
	while t < 12.0 and not p.over:
		f.tick_defense(1.0 / 60.0)
		t += 1.0 / 60.0
		if t > 4.0 and DefenseFormation.active(p) and p.holder != null and p.holder.tag != "C":
			frames += 1
			if _near_centre(p, 2.6) >= 2:
				two += 1
	print("  centre doubled %d of %d frames" % [two, frames])
	r.check(frames > 30 and two >= frames * 0.8, "two of yours on the centre (%d of %d frames)" % [two, frames])
	var marked := true
	for d in p.defenders:
		if d != DefenseFormation.short_spare(p) and not d.out and d.dtag != "C":
			var m := DefenseFormation.by_tag(p.attackers, d.dtag)
			marked = marked and m != null and not m.out
	r.check(marked, "everybody else is on a man who's there")
	r.check(p.formation == DefenseFormation.F.PRESS, "it stays your normal defence")

## The computer defending your short attack: it never drops.
func _your_5v6() -> void:
	var f := _flow(81)
	f.play_short(0)
	f._start_attack(Play.Kind.HALF_COURT)
	var p := f.play
	r.check(p.attack_short() and p.ai_drop >= 0, "your short attack against their defence")
	var dropped := false
	var t := 0.0
	while t < 25.0 and not p.over:
		f.tick_attack(1.0 / 60.0)
		t += 1.0 / 60.0
		dropped = dropped or p.formation != DefenseFormation.F.PRESS or p.drop_pending >= 0
	r.check(not dropped, "the computer never drops against a 5 on 6")

func _counter() -> void:
	var f := _flow(90)
	f.play_short(1)
	f._start_attack(Play.Kind.COUNTER)
	r.check(f.play.kind == Play.Kind.HALF_COURT and f.play.perm_on(), "no counter against the short team: the 6 on 5 is set up")

# ------------------------------------------------------------------ the fourth roll, live
func _mid_roll() -> void:
	var f := _flow(93)
	f.play_short(1)
	# one of the six back: three rolled, so a sub is still there for the next one
	var back: PoloPlayer = f.them.roster.filter(func(q: PoloPlayer): return q.rolled)[0]
	back.rolled = false
	f._start_attack(Play.Kind.HALF_COURT)
	var p := f.play
	r.check(not p.perm_man_up and not p.defense_short(), "three rolled: still seven, 6 on 6")
	var d0: Swimmer = p.defenders.filter(func(d: Swimmer): return not d.out and d.dtag != "C")[0]
	var sub_left := false
	p._exclusion(d0)
	d0.player.rolled = true   # (his third: rolled on it)
	for q in f.them.starters():
		sub_left = sub_left or not (p.defenders + [p.keeper]).any(func(s: Swimmer): return s.player == q)
	r.check(not sub_left, "the fourth roll: nobody left to come in")
	p.man_up = 0.01
	p.man_up_live = true
	p.restart = false
	p.freeze = 0.0
	p.step(0.05)
	r.check(p.perm_on() and d0.out, "his 20 s up: the place stays empty and it's 6 on 5 for good")
	r.check(p.events.any(func(x): return String(x.k) == "perm_short"), "...called (6 ON 5)")
	r.check(not p.events.any(func(x): return String(x.k) == "even"), "...never 6 ON 6")

# ------------------------------------------------------------------ a whole game
## Both sides simulated through a whole game with the short team: no script errors, the short
## side's defence is always the permanent 6 on 5 and its attack always 5 on 6.
func _full_game() -> void:
	var f := _flow(105)
	f.play_short(1)
	f.set_sim(true)
	f.auto_keeper = 0.5
	var ok_def := true
	var ok_att := true
	var poss := 0
	var guard := 0
	var seen: Play = null
	f._start_attack(Play.Kind.HALF_COURT)
	while guard < 4000 and f.phase != MatchFlow.Phase.FINAL:
		guard += 1
		if f.play != null and f.play != seen and f.play.kind != Play.Kind.PENALTY:
			seen = f.play
			poss += 1
			if f.phase == MatchFlow.Phase.ATTACK:
				ok_def = ok_def and f.play.defense_short() and f.play.perm_man_up
			elif f.phase == MatchFlow.Phase.DEFENSE:
				ok_att = ok_att and f.play.attack_short() and not f.play.perm_man_up
		match f.phase:
			MatchFlow.Phase.ATTACK:
				var t := 0.0
				while not f.play.over and t < 90.0:
					f.tick_attack(1.0 / 30.0)
					t += 1.0 / 30.0
				f.attack_done()
			MatchFlow.Phase.DEFENSE:
				f.auto_defense(0.5)
				f.defense_done()
			MatchFlow.Phase.SPRINT:
				f.sprint_done(guard % 2 == 0)
			MatchFlow.Phase.BREAK:
				f.break_done()
	print("  full game: %d possessions, %d-%d" % [poss, f.state.score[0], f.state.score[1]])
	r.check(f.phase == MatchFlow.Phase.FINAL, "a whole game played short gets to full time (%d possessions, %d-%d)" % [poss, f.state.score[0], f.state.score[1]])
	r.check(ok_def, "every possession against them: their defence short (permanent 6 on 5)")
	r.check(ok_att, "every possession of theirs: 5 on 6")
