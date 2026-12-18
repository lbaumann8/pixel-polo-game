extends GutTest
## RECRUIT PACKS through a whole season: pack recruits bought in week one ride a save and a load,
## the season is played out (every game of yours simmed, as credit_economy_test does), and at the
## transition they join the roster as freshmen with the stars their cards showed, exactly once;
## the cuts, if any, are the game's own; the next season's packs work again. Nothing is written.

func before_each() -> void:
	Game.test_mode = true

func _career(seed: int) -> Career:
	var c := Career.new_game("CULA", "A", "B", seed)
	c.queue.clear()
	c.credits = 1000
	return c

func _to_done(c: Career) -> void:
	var guard := 0
	while c.phase == "season" and guard < 40:
		guard += 1
		c.queue.clear()
		while c.has_game():
			c.sim_my_game()
		for q in c.upgrades_due():
			Development.ai_spend(q)
		c.end_week()

func _reload(c: Career) -> Career:
	return Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))

func test_pack_recruits_join_next_season_as_freshmen() -> void:
	var c := _career(77)
	var a := RecruitPacks.buy(c, "elite", RecruitPacks.new_request())
	var b := RecruitPacks.buy(c, "rookie", RecruitPacks.new_request())
	assert_true(bool(a.ok) and bool(b.ok), "both packs bought")
	var want := {}   # pid -> stars the card showed (the player's own current stars)
	for o in [a.open, b.open]:
		for cd in o.cards:
			want[int(cd.pid)] = float((cd.p as Dictionary).stars)
		RecruitPacks.finish(c, String(o.id))
	assert_eq(want.size(), 4, "four pack recruits")
	assert_eq(Recruiting.signed_count(c), 4, "they used the season's four signings")
	c = _reload(c)   # (a save and a load mid-season)
	assert_eq(c.incoming.size(), 4, "still four incoming after a reload")
	assert_true(RecruitPacks.pending(c).is_empty(), "nothing left unopened")
	_to_done(c)
	assert_eq(c.phase, "done", "the season is played out")
	c.queue.clear()
	var over := Recruiting.over_by(c)
	c.end_week()
	for pid in want:
		var p: PoloPlayer = c.team().find_id(int(pid))
		assert_not_null(p, "pack recruit %d is on the roster" % pid)
		if p != null:
			assert_eq(p.year, 1, "as a freshman")
			assert_almost_eq(p.stars, float(want[pid]), 0.51, "with the stars his card showed (a season's growth at most half a star)")
	assert_true(c.incoming.is_empty(), "incoming emptied: nobody joins twice")
	var ids: Array = c.team().roster.map(func(p: PoloPlayer): return p.id)
	for pid in want:
		assert_eq(ids.count(int(pid)), 1, "exactly once on the roster: %d" % pid)
	if over > 0:
		assert_eq(c.phase, "cuts", "over the cap: the game's own cuts")
		while not Offseason.roster_legal(c):
			var can: Array = c.team().roster.filter(func(p: PoloPlayer): return Offseason.cut_block(c, p) == "")
			if can.is_empty():
				break
			Offseason.cut(c, can[0])
		assert_eq(Offseason.finish_cuts(c), "", "cuts done")
	assert_eq(c.phase, "season", "on to the next season")
	assert_eq(Recruiting.signed_count(c), 0, "a new season's signings")
	assert_eq(RecruitPacks.buy_block(c, "rookie"), "", "packs on sale again")
	var again := RecruitPacks.buy(c, "rookie", RecruitPacks.new_request())
	assert_true(bool(again.ok), "and buyable")
