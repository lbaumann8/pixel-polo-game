extends GutTest
## Not part of the suite (no test_ prefix): the numbers the recruit packs are balanced on.
##   $GODOT_BIN --headless --path game -s addons/gut/gut_cmdln.gd -gtest=res://tests/gut/measure/measure_pack_economy.gd -glog=1
## Prints coins earned per season (real simmed seasons, weak and strong schools) and the market's
## prospects by star band with their prices.

func _band(p: PoloPlayer) -> String:
	return "%.1f/%.1f" % [p.stars, p.pot_stars]

func test_measure_market() -> void:
	var c := Career.new_game("CULA", "A", "B", 5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	c.rng = rng
	var n := 20000
	var by_stars := {}
	var by_pot := {}
	var total := 0
	for i in n:
		var r := Recruiting.new_recruit(c)
		var p: PoloPlayer = r.p
		total += int(r.price)
		var k := "%.1f" % p.stars
		if not by_stars.has(k):
			by_stars[k] = [0, 0]
		by_stars[k][0] += 1
		by_stars[k][1] += int(r.price)
		var kp := "%.1f" % p.pot_stars
		if not by_pot.has(kp):
			by_pot[kp] = [0, 0]
		by_pot[kp][0] += 1
		by_pot[kp][1] += int(r.price)
	print("MARKET: %d prospects, mean price %.1f" % [n, float(total) / n])
	var ks := by_stars.keys()
	ks.sort()
	for k in ks:
		print("  current %s: %5.2f%%  mean price %.1f" % [k, 100.0 * by_stars[k][0] / n, float(by_stars[k][1]) / by_stars[k][0]])
	ks = by_pot.keys()
	ks.sort()
	for k in ks:
		print("  potential %s: %5.2f%%  mean price %.1f" % [k, 100.0 * by_pot[k][0] / n, float(by_pot[k][1]) / by_pot[k][0]])
	assert_true(true)

func test_measure_seasons() -> void:
	for school in ["CULA", "HURST", "IONA", "UPAC", "SMCC"]:
		if Colleges.school(school).is_empty():
			continue
		for seed_value in [11, 12]:
			var c := Career.new_game(school, "A", "B", seed_value)
			Game.career = c
			c.queue.clear()
			var games := 0
			var wins := 0
			var guard := 0
			while c.phase == "season" and guard < 60:
				guard += 1
				c.queue.clear()
				while c.has_game():
					var g := c.my_game()
					c.sim_my_game()
					games += 1
					if Schedule.winner(g) == c.school:
						wins += 1
				for q in c.upgrades_due():
					Development.ai_spend(q)
				c.end_week()
			print("SEASON %s seed %d: %d games, %d wins, %d coins earned" % [school, seed_value, games, wins, c.credits])
	Game.career = null
	assert_true(true)

func test_measure_ratings_and_pack_value() -> void:
	# each rating's recruits as the packs make them: their market price (what the market would
	# charge for him), stars and potential; then each pack's expected value from its exact odds
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var n := 1500
	var mean := {}
	print("PACK RECRUITS BY RATING (%d made per rating):" % n)
	for s in range(1, PackData.MAX_STARS + 1):
		var price := 0
		var pot := 0.0
		var cur := 0.0
		for i in n:
			var p := RecruitPacks.make_recruit(rng, s, {})
			price += Recruiting.price_of(p)
			pot += p.pot_stars
			cur += p.stars
		mean[s] = float(price) / n
		print("  %d STARS: current %.2f  potential %.2f  mean market price %.1f" % [s, cur / n, pot / n, mean[s]])
	for pk in PackData.PACKS:
		var d := RecruitPacks.final_odds(String(pk.id))
		var ev := 0.0
		var line := ""
		for s in range(1, PackData.MAX_STARS + 1):
			ev += float(d[s - 1]) * float(mean[s])
			line += "  %d*: %s" % [s, RecruitPacks.pct(float(d[s - 1]) * 100.0)]
		var total := ev * int(pk.count)
		var any5 := 1.0 - pow(1.0 - float(d[4]), int(pk.count))
		print("PACK %s: price %d, %d recruits, per recruit%s" % [pk.id, pk.price, pk.count, line])
		print("     expected market value %.1f (%.0f%% of price); a five-star in %.2f%% of packs (1 in %d)" % [total, 100.0 * total / pk.price, 100.0 * any5, roundi(1.0 / maxf(any5, 1e-9))])
	assert_true(true)
