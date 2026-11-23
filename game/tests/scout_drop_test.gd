extends RefCounted
## The SECRET scouted drop (DropCall.scouted_drop / SCOUT_BOOST).
##   godot --headless --path game -- --test scout_drop
## Your right drop against an opponent is the one that leaves their worst shooter open and keeps
## their best covered; while it's on the water your defenders play Defense x1.15, nowhere else.

const F := DefenseFormation.F

var r

func run(runner) -> void:
	r = runner
	print("scout drop: the secret right drop")
	var teams: Array = r._teams()
	var us: PoloTeam = teams[0]
	var them: PoloTeam = teams[1]
	var m := DropCall.matchup(us, them)
	var sc := DropCall.shooter_scores(m, false)
	var pick := DropCall.scouted_drop(us, them)
	print("  scores ", sc, " pick ", DefenseFormation.NAMES[pick])
	r.check(pick in DefenseFormation.DROPS, "a drop is picked")
	for f in DefenseFormation.DROPS:
		r.check(float(sc[pick]) >= float(sc[f]), "the pick scores highest (%s)" % DefenseFormation.NAMES[f])

	# their best shooter stood at spot 5, worst at 3: anything leaving 5 open loses, M-DROP (3 open) wins
	var att: Dictionary = m.att
	var saved := {}
	for t in ["1", "2", "3", "4", "5"]:
		saved[t] = att[t].attrs.get("sho")
		att[t].attrs["sho"] = 6.0
	att["5"].attrs["sho"] = 10.0
	att["3"].attrs["sho"] = 1.0
	sc = DropCall.shooter_scores(m, false)
	print("  rigged ", sc)
	r.check(DropCall.best(sc) == F.M_DROP, "best shooter at 5, worst at 3: M-DROP (leaves 3 open)")
	r.check(float(sc[F.FIVE_DROP]) < float(sc[F.THREE_FOUR]) and float(sc[F.FOUR_FIVE]) < float(sc[F.THREE_FOUR]),
		"the drops leaving the best shooter open score lowest")
	att["5"].attrs["sho"] = 1.0
	att["3"].attrs["sho"] = 10.0
	r.check(DropCall.best(DropCall.shooter_scores(m, false)) == F.FIVE_DROP, "worst at 5, best at 3: 5 DROP")
	for t in saved:
		att[t].attrs["sho"] = saved[t]

	# the boost: only in that drop, only your defence
	var d: PoloPlayer = m.def["2"]
	var base := DefenseFormation.defense(d)
	var base_eff := Attributes.eff_defense(d, 0.0)
	Attributes.scouted[d] = true
	r.check(absf(DefenseFormation.defense(d) - base * 1.15) < 0.001, "boosted: Defense x1.15")
	r.check(absf(Attributes.eff_defense(d, 0.0) - base_eff * 1.15) < 0.001, "boosted: effective Defense x1.15")
	Attributes.scouted.clear()
	r.check(absf(DefenseFormation.defense(d) - base) < 0.001, "cleared: back to normal")

	var flow := MatchFlow.new(us, them, 7, 2.0)
	r.check(flow.scout_drop == DropCall.scouted_drop(us, them), "the match knows your right drop")
	flow._start_defense(Play.Kind.HALF_COURT)
	var p := flow.play
	r.check(p.scout_drop == flow.scout_drop, "your defence's possession carries it")
	p.formation = F.PRESS
	p._scout_boost()
	r.check(Attributes.scouted.is_empty(), "PRESS: no boost")
	var other := F.M_DROP if flow.scout_drop != F.M_DROP else F.FIVE_DROP
	p.formation = other
	p._scout_boost()
	r.check(Attributes.scouted.is_empty(), "the wrong drop: no boost")
	p.formation = flow.scout_drop
	p._scout_boost()
	r.check(Attributes.scouted.size() >= 6, "the right drop: every defender boosted")
	flow._start_attack(Play.Kind.HALF_COURT)
	flow.play.formation = flow.scout_drop
	flow.play._scout_boost()
	r.check(Attributes.scouted.is_empty(), "their defence in the same drop: no boost")
