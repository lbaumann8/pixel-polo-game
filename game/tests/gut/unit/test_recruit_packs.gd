extends GutTest
## RECRUIT PACKS (src/core/recruit_packs.gd, src/data/pack_data.gd): the configuration, the star
## upgrades (four chances, never down, five at most, exact odds), the purchase as one all-or-nothing step, repeated taps, signing limits, saves, and the
## odds (statistically). Pure: careers live in memory, the shared coins in a sandbox vault, and
## nothing is written to disk here (test_recruit_packs_disk.gd does that, in the test sandbox).

var c: Career
var vault: CoinVault

func before_each() -> void:
	vault = CoinVault.new()
	Game.sandbox_vault = vault   # (Wallet's shared coins: never the player's real Store.bank)
	c = Career.new_game("CULA", "A", "B", 81)
	c.queue.clear()
	c.credits = 0

func after_each() -> void:
	Game.sandbox_vault = null
	Game.career = null

func _snapshot(k: Career) -> String:
	return JSON.stringify(k.to_dict())

# ------------------------------------------------------------------ configuration
func test_every_pack_is_configured_consistently() -> void:
	assert_eq(PackData.PACKS.size(), 3)
	var ids := {}
	for pk in PackData.PACKS:
		assert_false(ids.has(pk.id), "unique id %s" % pk.id)
		ids[pk.id] = true
		assert_gt(int(pk.price), 0)
		assert_between(int(pk.count), 1, Recruiting.SIGN_MAX, "%s fits in one season's signings" % pk.id)
		assert_eq((pk.up as Array).size(), PackData.MAX_STARS - PackData.START_STARS, "%s: a chance per climb" % pk.id)
		for x in pk.up:
			assert_between(float(x), 0.0, 100.0)
		var d := RecruitPacks.final_odds(String(pk.id))
		var sum := 0.0
		for x in d:
			sum += float(x)
		assert_almost_eq(sum, 1.0, 1e-9, "%s final odds add up to 100%%" % pk.id)
	assert_eq(PackData.up_chance("pro", 5), 0.0, "nothing past five stars")
	assert_eq(RecruitPacks.minimum("elite"), 2, "an elite pack's first tap always lands")
	assert_eq(RecruitPacks.minimum("rookie"), 1)

func test_better_packs_have_better_odds() -> void:
	for s in range(1, PackData.MAX_STARS):
		assert_gt(PackData.up_chance("pro", s), PackData.up_chance("rookie", s), "pro beats rookie at %d" % s)
		assert_gt(PackData.up_chance("elite", s), PackData.up_chance("pro", s), "elite beats pro at %d" % s)
	for s in [4, 5]:
		assert_gt(float(RecruitPacks.final_odds("elite")[s - 1]), float(RecruitPacks.final_odds("pro")[s - 1]))

# ------------------------------------------------------------------ star upgrades
func test_final_odds_are_the_four_tap_rule_exactly() -> void:
	# by hand: rookie 65/35/15/5. Five stars needs all four: .65 * .35 * .15 * .05
	var d := RecruitPacks.final_odds("rookie")
	assert_almost_eq(float(d[4]), 0.65 * 0.35 * 0.15 * 0.05, 1e-12)
	assert_almost_eq(float(d[0]), 0.35 * 0.35 * 0.35 * 0.35, 1e-12, "one star: four misses at 1")
	# a tap's chance is never the chance of a five-star recruit
	assert_lt(float(RecruitPacks.final_odds("pro")[4]), PackData.up_chance("pro", 4))
	# every path counted: enumerate all 16 results with their probabilities
	for pk in PackData.PACKS:
		var id := String(pk.id)
		var by := [0.0, 0.0, 0.0, 0.0, 0.0]
		for mask in 16:
			var st: Array = []
			var p := 1.0
			var s := 1
			var possible := true
			for k in 4:
				var hit := (mask >> k) & 1 == 1
				var q := PackData.up_chance(id, s)
				if s >= 5 and hit:
					possible = false
				p *= q if hit else (1.0 - q)
				if hit:
					s += 1
				st.append(hit)
			if possible:
				by[RecruitPacks.final_stars(st) - 1] += p
		var e := RecruitPacks.final_odds(id)
		for i in 5:
			assert_almost_eq(float(e[i]), by[i], 1e-12, "%s %d stars" % [id, i + 1])

func test_steps_never_drop_and_stop_at_five() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 3000:
		var st := RecruitPacks.roll_steps(rng, "elite")
		assert_eq(st.size(), PackData.TAPS, "exactly four chances")
		var prev := PackData.START_STARS
		for k in range(1, 5):
			var s := RecruitPacks.stars_after(st, k)
			assert_true(s == prev or s == prev + 1, "a tap climbs one star or none")
			assert_true(s <= PackData.MAX_STARS)
			prev = s
	assert_eq(RecruitPacks.final_stars([true, true, true, true]), 5)
	assert_eq(RecruitPacks.final_stars([false, false, false, false]), 1)
	assert_eq(RecruitPacks.final_stars([true, false, true, true]), 4, "the brief's example: 2, 2, 3, 4")
	assert_eq(RecruitPacks.taps_needed([true, true, true, true]), 4)
	assert_eq(RecruitPacks.taps_needed([true, false, false, false]), 4)

func test_rating_is_his_own_current_stars() -> void:
	assert_eq(PackData.rating_of(1.5), 1)
	assert_eq(PackData.rating_of(2.0), 2)
	assert_eq(PackData.rating_of(2.5), 2)
	assert_eq(PackData.rating_of(3.5), 3)
	assert_eq(PackData.rating_of(4.5), 4)
	assert_eq(PackData.rating_of(5.0), 5)

func test_made_recruits_are_exactly_their_rating_and_market_players() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for s in range(1, PackData.MAX_STARS + 1):
		for i in 40:
			var p := RecruitPacks.make_recruit(rng, s, {})
			assert_eq(PackData.rating_of(p.stars), s, "a %d-star card is a %d-star player (%.1f)" % [s, s, p.stars])
			assert_between(p.stars, float(PackData.STAR_BANDS[s][0]), float(PackData.STAR_BANDS[s][1]))
			assert_eq(p.dev_recruit, "", "never a DEV Recruit")
			assert_true(p.pot_stars >= p.stars)

# ------------------------------------------------------------------ the purchase
func test_a_purchase_charges_once_and_signs_the_recruits() -> void:
	c.credits = 500
	var before := Recruiting.signed_count(c)
	var out := RecruitPacks.buy(c, "pro", "req-1")
	assert_true(out.ok, String(out.why))
	assert_eq(c.credits, 500 - int(PackData.pack("pro").price))
	assert_eq(Recruiting.signed_count(c), before + 2, "two of the season's signings")
	var mine := c.incoming.filter(func(r): return r.get("pack", "") == "pro")
	assert_eq(mine.size(), 2)
	for r in mine:
		assert_eq(PackData.rating_of((r.p as PoloPlayer).stars), int(r.rating), "the recorded rating is his own stars")
		assert_true(int(r.price) > 0, "his market value is on him for reference")
	assert_eq((out.open.cards as Array).size(), 2)
	for cd in out.open.cards:
		assert_eq((cd.steps as Array).size(), 4, "four upgrade results recorded at the purchase")
		assert_eq(int(cd.stars), RecruitPacks.final_stars(cd.steps), "the recruit matches the taps' rating")
		assert_eq(PackData.rating_of(float(cd.p.stars)), int(cd.stars))
	assert_eq(out.open.taps, [0, 0], "no tap shown yet")
	assert_eq(c.pack_seq, 1)
	assert_false(RecruitPacks.pending(c).is_empty(), "shown? not yet: the opening is pending")

func test_repeated_taps_are_one_purchase() -> void:
	c.credits = 1000
	var a := RecruitPacks.buy(c, "rookie", "req-x")
	var credits := c.credits
	var n := c.incoming.size()
	for i in 5:
		var b := RecruitPacks.buy(c, "rookie", "req-x")
		assert_true(b.repeat)
		assert_eq(String(b.open.id), String(a.open.id), "the same opening back")
	assert_eq(c.credits, credits, "charged once")
	assert_eq(c.incoming.size(), n, "granted once")
	assert_eq(c.pack_opens.size(), 1)

func test_not_enough_coins_changes_nothing() -> void:
	c.credits = int(PackData.pack("elite").price) - 1
	var before := _snapshot(c)
	var out := RecruitPacks.buy(c, "elite", "req-2")
	assert_false(out.ok)
	assert_string_contains(String(out.why), "Needs")
	assert_eq(_snapshot(c), before, "no coin, recruit, dice or record touched")
	assert_eq(vault.balance, 0)

func test_shared_coins_pay_after_the_dynastys_own_and_never_go_negative() -> void:
	c.credits = 10
	vault.credit(100, "store-1")
	var out := RecruitPacks.buy(c, "rookie", "req-3")   # 40: 10 own + 30 shared
	assert_true(out.ok)
	assert_eq(c.credits, 0)
	assert_eq(vault.balance, 70)
	assert_eq(vault.open.size(), 1, "the shared debit stays open until the career's save")
	out = RecruitPacks.buy(c, "elite", "req-4")
	assert_false(out.ok, "70 isn't enough for an elite pack")
	assert_eq(vault.balance, 70)
	assert_true(c.credits >= 0 and vault.balance >= 0)

func test_a_purchase_the_save_never_caught_refunds_the_shared_coins() -> void:
	# the game stops between the purchase and the save: the old save loads, the debit reconciles
	c.credits = 0
	vault.credit(100, "store-2")
	var saved_before := _snapshot(c)
	assert_true(RecruitPacks.buy(c, "rookie", "req-5").ok)
	var reloaded := Career.from_dict(JSON.parse_string(saved_before))
	assert_eq(vault.reconcile(reloaded.uid), int(PackData.pack("rookie").price))
	assert_eq(vault.balance, 100, "every coin back")
	assert_true(reloaded.pack_opens.is_empty() and reloaded.incoming.filter(func(r): return r.has("pack")).is_empty(),
		"and no recruits: never one without the other")

func test_reloading_an_older_save_rolls_the_same_pack() -> void:
	c.credits = 200
	var save := _snapshot(c)
	var a := RecruitPacks.buy(c, "pro", "req-6")
	var again := Career.from_dict(JSON.parse_string(save))
	var b := RecruitPacks.buy(again, "pro", "req-7")
	var names_a := (a.open.cards as Array).map(func(cd): return [cd.steps, cd.stars, cd.p.last, cd.p.pos])
	var names_b := (b.open.cards as Array).map(func(cd): return [cd.steps, cd.stars, cd.p.last, cd.p.pos])
	assert_eq(names_a, names_b, "no re-rolling a pack (its taps or recruits) by reloading")

func test_the_next_pack_rolls_new_dice() -> void:
	c.credits = 400
	var a := RecruitPacks.buy(c, "rookie", "r-a")
	var b := RecruitPacks.buy(c, "rookie", "r-b")
	assert_ne(String(a.open.cards[0].p.last) + str(a.open.cards[0].p.pos), String(b.open.cards[0].p.last) + str(b.open.cards[0].p.pos))

func test_signing_limit_and_closed_market_block_packs() -> void:
	c.credits = 2000
	assert_eq(RecruitPacks.buy_block(c, "elite"), "")
	# three signings used on the market: one left, so only a rookie pack fits
	for i in 3:
		assert_eq(Recruiting.sign(c, c.market[0]), "")
	assert_string_contains(RecruitPacks.buy_block(c, "elite"), "free signing")
	assert_string_contains(RecruitPacks.buy_block(c, "pro"), "free signing")
	assert_eq(RecruitPacks.buy_block(c, "rookie"), "")
	assert_true(RecruitPacks.buy(c, "rookie").ok)
	assert_ne(RecruitPacks.buy_block(c, "rookie"), "", "the season's four are used")
	c.phase = "cuts"
	assert_string_contains(RecruitPacks.buy_block(c, "rookie", false), "reopen")

func test_a_full_roster_is_warned_about_never_blocked_or_emptied() -> void:
	c.credits = 2000
	var after := RecruitPacks.roster_after(c, "elite")
	assert_eq(int(after.projected), Recruiting.projected(c) + 3)
	var roster := c.team().roster.size()
	assert_true(RecruitPacks.buy(c, "elite").ok)
	assert_eq(c.team().roster.size(), roster, "nobody on the roster is replaced")

func test_unknown_pack_and_no_career() -> void:
	assert_ne(RecruitPacks.buy_block(c, "nope"), "")
	assert_ne(RecruitPacks.buy_block(null, "rookie"), "")
	assert_false(RecruitPacks.buy(null, "rookie").ok)

# ------------------------------------------------------------------ saves and openings
func test_openings_and_pack_recruits_survive_a_save() -> void:
	c.credits = 500
	var o: Dictionary = RecruitPacks.buy(c, "elite", "req-8").open
	RecruitPacks.mark_shown(c, String(o.id), 0)
	RecruitPacks.mark_tap(c, String(o.id), 1)
	RecruitPacks.mark_tap(c, String(o.id), 1)
	var back := Career.from_dict(JSON.parse_string(_snapshot(c)))
	var p := RecruitPacks.pending(back)
	assert_eq(String(p.id), String(o.id), "the unfinished opening comes back")
	assert_eq(p.shown, [true, false, false])
	assert_eq(p.taps, [RecruitPacks.taps_needed(o.cards[0].steps), 2, 0], "and where each card's taps were")
	assert_eq((p.cards as Array).map(func(cd): return cd.steps), (o.cards as Array).map(func(cd): return cd.steps), "the same results to come")
	assert_eq(back.incoming.filter(func(r): return r.get("pack", "") == "elite").size(), 3, "the recruits are signed in the save")
	assert_eq(back.pack_seq, 1)
	assert_true("req-8" in back.pack_reqs)
	# shown again from the save: the same players
	var names := RecruitPacks.open_players(p).map(func(pl): return pl.last)
	assert_eq(names, (o.cards as Array).map(func(cd): return String(cd.p.last)))
	# a repeated purchase after the reload is still one
	back.credits = 999
	assert_true(RecruitPacks.buy(back, "elite", "req-8").repeat)
	assert_eq(back.credits, 999)

func test_finishing_an_opening_and_history_limit() -> void:
	c.credits = 99999
	var ids: Array = []
	for i in PackData.HISTORY_KEEP + 3:
		c.incoming.clear()   # (free the signings: this checks the history only)
		var o: Dictionary = RecruitPacks.buy(c, "rookie", "h%d" % i).open
		RecruitPacks.finish(c, String(o.id))
		ids.append(o.id)
	assert_true(RecruitPacks.pending(c).is_empty())
	assert_eq(c.pack_opens.size(), PackData.HISTORY_KEEP)
	assert_eq(String(c.pack_opens[-1].id), String(ids[-1]), "the newest are kept")

func test_a_save_from_before_packs_loads_with_none() -> void:
	var d: Dictionary = JSON.parse_string(_snapshot(c))
	d.erase("pack_opens")
	d.erase("pack_seq")
	d.erase("pack_reqs")
	var old := Career.from_dict(d)
	assert_eq(old.pack_opens, [])
	assert_eq(old.pack_seq, 0)
	assert_true(RecruitPacks.pending(old).is_empty())

func test_market_recruits_save_without_pack_fields() -> void:
	var saved := Recruiting.to_save(c.market)
	for d in saved:
		assert_false((d as Dictionary).has("pack"))

# ------------------------------------------------------------------ odds (statistical)
## Each rating's share over n packs' cards is within 4.5 standard deviations of final_odds.
func _check(id: String, got: Array, n: int) -> void:
	var e := RecruitPacks.final_odds(id)
	for s in 5:
		var p := float(e[s])
		var sd := sqrt(maxf(p * (1.0 - p), 1e-12) / n)
		assert_true(absf(float(got[s]) / n - p) <= 4.5 * sd + 1e-9, "%s %d stars: %.4f vs %.4f" % [id, s + 1, float(got[s]) / n, p])

func test_upgrade_rolls_match_the_disclosed_distribution() -> void:
	for pk in PackData.PACKS:
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + PackData.PACKS.find(pk)
		var got := [0, 0, 0, 0, 0]
		var n := 200000
		for i in n:
			got[RecruitPacks.final_stars(RecruitPacks.roll_steps(rng, String(pk.id))) - 1] += 1
		_check(String(pk.id), got, n)

func test_each_taps_chance_matches_its_rating() -> void:
	# per tap: hits / attempts at each rating are the configured chance
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var tries := [0, 0, 0, 0]
	var hits := [0, 0, 0, 0]
	for i in 100000:
		var st := RecruitPacks.roll_steps(rng, "pro")
		for k in 4:
			var s := RecruitPacks.stars_after(st, k)
			if s < 5:
				tries[s - 1] += 1
				if st[k]:
					hits[s - 1] += 1
	for s in 4:
		var p := PackData.up_chance("pro", s + 1)
		var sd := sqrt(p * (1.0 - p) / tries[s])
		assert_true(absf(float(hits[s]) / tries[s] - p) <= 4.5 * sd, "pro %d > %d: %.4f vs %.2f" % [s + 1, s + 2, float(hits[s]) / tries[s], p])

func test_whole_packs_match_the_odds_end_to_end() -> void:
	# real purchases (dice, generator, the saved player): 600 elite packs, 1800 recruits
	var n := 600
	var got := [0, 0, 0, 0, 0]
	var cc := Career.new_game("CULA", "A", "B", 3)
	cc.credits = 10000000
	for i in n:
		cc.incoming.clear()
		cc.pack_opens.clear()
		var o: Dictionary = RecruitPacks.buy(cc, "elite").open
		for cd in o.cards:
			got[int(cd.stars) - 1] += 1
			assert_eq(PackData.rating_of(float(cd.p.stars)), int(cd.stars), "the saved player is his rating")
	_check("elite", got, n * 3)
	assert_eq(got[0], 0, "an elite card never ends on one star")

func test_odds_never_depend_on_history() -> void:
	# two careers with different spending and pack results, the same uid and pack count: the same dice
	var a := Career.new_game("CULA", "A", "B", 21)
	var b := Career.from_dict(JSON.parse_string(JSON.stringify(a.to_dict())))
	a.credits = 5
	b.credits = 99999
	b.pack_opens = [{"id": "x", "cards": [], "done": true}]
	var ra := RecruitPacks.pack_rng(a, "pro")
	var rb := RecruitPacks.pack_rng(b, "pro")
	assert_eq(ra.randi(), rb.randi(), "spending and past packs never touch the dice")

# ------------------------------------------------------------------ taps and older openings
func test_taps_are_counted_and_bounded() -> void:
	c.credits = 500
	var o: Dictionary = RecruitPacks.buy(c, "rookie", "t-1").open
	var need := RecruitPacks.taps_needed(o.cards[0].steps)
	for k in 10:
		RecruitPacks.mark_tap(c, String(o.id), 0)
	assert_eq(int(o.taps[0]), need, "never past the taps its results need")
	assert_eq(RecruitPacks.mark_tap(c, String(o.id), 5), 0, "an unknown card changes nothing")

func test_an_opening_saved_before_star_upgrades_loads_whole() -> void:
	var p := Recruiting.make(RandomNumberGenerator.new(), 3.5, 4.0, "normal", {})
	var old := {"id": "pk1", "pack": "pro", "cards": [{"pid": 1, "tier": "rare", "slot": "standard", "p": p.to_dict()}],
		"shown": [false], "done": false}
	RecruitPacks.normalize(old)
	assert_eq(int(old.cards[0].stars), 3, "his rating from his own stars")
	assert_eq(RecruitPacks.final_stars(old.cards[0].steps), 3)
	assert_eq(old.taps, [0])
