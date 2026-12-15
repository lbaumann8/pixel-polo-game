extends RefCounted
## Measurement only: what your seven really record in simulated games (the numbers the coaching
## challenges' targets are balanced on), and, once the overhaul is in, how the coaching events
## fall over whole seasons: each category's share, each challenge kind's success rate.
##   godot --headless --path game -- --test coach_overhaul_measure [seasons] [stats|events]

func run(runner, seasons: int, mode: String = "stats") -> void:
	if mode == "events":
		await load("res://tests/coach_overhaul_test.gd").new().measure_events(runner, seasons, true)
		return
	var rows := {}   # pos name -> {stat -> [counts by value]}
	var games := 0
	var ex2 := 0
	var ex3 := 0
	var field_games := 0
	var bad_with_prog := 0
	var bad_star := 0
	var starter_games := 0
	for sd in [601, 602, 603, 604]:
		var c := Career.new_game(["GWU", "CULA", "WAGN", "MSMU"][sd % 4], "M", "M", sd)
		Game.career = c
		for s in seasons:
			var label := c.season_label()
			var guard := 0
			while c.season_label() == label and guard < 40:
				guard += 1
				c.queue.clear()
				while c.has_game():
					var before := {}
					for p in c.team().starters():
						before[p.id] = [PlayerForm.progress_of(p), p.heat]
					var out := c.sim_my_game()
					var rv: Dictionary = out.get("review", {})
					if rv.is_empty():
						continue
					games += 1
					for pl in rv.players:
						var key: String = "GK" if pl.gk else "FIELD"
						if not rows.has(key):
							rows[key] = {}
						for st in ["g", "a", "st", "bl", "sv", "ex"]:
							var v := int(pl.get(st, 0))
							if not rows[key].has(st):
								rows[key][st] = []
							var arr: Array = rows[key][st]
							while arr.size() <= v:
								arr.append(0)
							arr[v] += 1
						if not pl.gk:
							field_games += 1
							if int(pl.get("ex", 0)) >= 2:
								ex2 += 1
							if int(pl.get("ex", 0)) >= 3:
								ex3 += 1
						var p := c.team().find_id(int(pl.pid))
						if p != null and before.has(p.id):
							starter_games += 1
							if not p.form.is_empty() and int(p.form.back()) == PlayerForm.BAD:
								if float(before[p.id][0]) >= 1.0:
									bad_with_prog += 1
								if int(before[p.id][1]) > 0 or float(before[p.id][0]) >= 1.5:
									bad_star += 1
				c.end_week()
				if c.phase == "cuts":
					c.phase = "done"
	print("games %d" % games)
	for key in rows:
		for st in rows[key]:
			var arr: Array = rows[key][st]
			var n := 0
			var sum := 0
			for v in arr.size():
				n += int(arr[v])
				sum += v * int(arr[v])
			var at_least := PackedStringArray()
			var acc := n
			for v in arr.size():
				at_least.append("%d+:%.2f" % [v, float(acc) / maxf(1, n)])
				acc -= int(arr[v])
			print("  %-5s %-3s mean %.2f  %s" % [key, st, float(sum) / maxf(1, n), " ".join(at_least.slice(1, 14))])
	print("  field player-games %d: 2+ exclusions %.3f, 3+ %.3f" % [field_games, float(ex2) / maxf(1, field_games), float(ex3) / maxf(1, field_games)])
	print("  starter-games %d: BAD with 33%%+ progress %.3f; BAD while hot or 50%%+ %.3f" % [starter_games, float(bad_with_prog) / maxf(1, starter_games), float(bad_star) / maxf(1, starter_games)])
	Game.career = null
