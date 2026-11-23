extends RefCounted
## Measurement only (changes nothing): what a training focus that MULTIPLIES game XP would be
## worth, against today's flat weekly training XP. Per appearance (live matches: PlayBot as you,
## the AI as them; and GameSim, as every other game is played): each stat's average count and
## XP, then the extra base XP each focus would add under two proposals. Then one simmed season
## of your program: games played, weeks trained, training XP against game XP.
##   godot --headless --path game -- --test focus_xp [live matches] [sim games]

const STATS := ["g", "a", "st", "bl", "ed", "pd", "to", "ex", "sv", "ga"]

## focus -> [[stat keys], extra fraction]; "*" = every positive stat. (Swimming in the user's
## proposal is counter-attack goals/assists: not recorded anywhere, so it can't be measured.)
const USER_FIELD := {"balanced": [["*"], 0.025], "shooting": [["g"], 0.10], "passing": [["a"], 0.15],
	"strength": [["ed"], 0.10], "defense": [["st", "bl"], 0.10]}
const REC_FIELD := {"balanced": [["*"], 0.10], "shooting": [["g"], 0.35], "passing": [["a"], 0.35],
	"swimming": [["st", "ed"], 0.30], "strength": [["ed", "pd"], 0.75], "defense": [["st", "bl"], 0.30]}
const REC_GK := {"balanced": [["*"], 0.10], "shooting": [["*"], 0.10], "passing": [["a", "st"], 0.35],
	"swimming": [["sv"], 0.30], "strength": [["bl"], 0.30], "defense": [["sv", "bl"], 0.30]}

static func report(runner, live_n: int = 12, sim_n: int = 200) -> void:
	var c := Career.new_game("STAM", "A", "B", 77)
	var ids: Array = c.teams.keys()
	var live := {}
	var sim := {}
	var os = load("res://tests/offense_stats.gd").new()
	print("focus XP probe: %d live matches, %d simmed games" % [live_n, sim_n])
	for i in live_n:
		var a: PoloTeam = c.teams[ids[(i * 2) % ids.size()]]
		var b: PoloTeam = c.teams[ids[(i * 2 + 5) % ids.size()]]
		var f := MatchFlow.new(a, b, 5000 + i, MatchState.QUARTER_MIN, Difficulty.BASELINE)
		os._match(f)
		var box := f.state.box(a, b)
		var won0: bool = box.won
		var mine := Development.lines_of(box.played, {"g": box.goals, "a": box.assists, "st": box.steals + box.keeper_steals,
			"bl": box.blocks, "ed": box.excl_drawn, "to": box.turnovers, "ex": box.excl, "pd": box.pen_drawn}, a.keeper(), int(box.saves), int(box.score[1]))
		var theirs := Development.lines_of(box.them.played, box.them.lists, b.keeper(), int(box.them.saves), int(box.score[0]))
		_add(live, a, mine, won0)
		_add(live, b, theirs, not won0 and box.score[0] != box.score[1])
		print("  live match %d/%d done" % [i + 1, live_n])
	for i in sim_n:
		var a: PoloTeam = c.teams[ids[i % ids.size()]]
		var b: PoloTeam = c.teams[ids[(i * 7 + 3) % ids.size()]]
		if a == b:
			b = c.teams[ids[(i + 1) % ids.size()]]
		var res := GameSim.play(a, b, 6000 + i, false)
		for side in 2:
			var t: PoloTeam = a if side == 0 else b
			var lines := Development.lines_of(_played(t, res.lines[side]), {"g": res.goals[side], "a": res.assists[side]}, t.keeper(),
				int(res.saves[side]), int(res.score[1 - side]), res.lines[side])
			_add(sim, t, lines, int(res.score[side]) > int(res.score[1 - side]))
		if (i + 1) % 25 == 0:
			print("  sim game %d/%d done" % [i + 1, sim_n])
	for src in [["LIVE (games you play)", live], ["SIM (simmed games)", sim]]:
		print("\n== %s ==" % src[0])
		for role in ["starter", "bench", "gk"]:
			_print_role(role, src[1].get(role, []))
	_season(c)

## role -> [{line, won, base}] per appearance
static func _add(into: Dictionary, t: PoloTeam, lines: Dictionary, won: bool) -> void:
	var seven := t.starters()
	for id in lines:
		var p := t.find_id(int(id))
		if p == null:
			continue
		var role := "gk" if p.is_keeper() else ("starter" if seven.has(p) else "bench")
		if p.is_keeper() and not seven.has(p):
			continue   # (a backup keeper rarely plays)
		if not into.has(role):
			into[role] = []
		into[role].append({"line": lines[id], "won": won, "base": Development.base_game_xp(p, lines[id], won), "gk": p.is_keeper()})

static func _value(k: String, gk: bool) -> int:
	var table: Dictionary = Development.KEEPER_XP if gk else Development.FIELD_XP
	return int(table.get(k, 0))

## Positive XP of one appearance (participation + win + every positive stat).
static func _positive(app: Dictionary) -> float:
	var x := Development.PARTICIPATION_XP + (Development.WIN_BONUS_XP if app.won else 0)
	for k in app.line:
		var v := _value(k, app.gk)
		if v > 0:
			x += v * int(app.line[k])
	return float(x)

static func _bonus(app: Dictionary, rule: Array) -> float:
	var keys: Array = rule[0]
	if keys.has("*"):
		return _positive(app) * float(rule[1])
	var x := 0.0
	for k in keys:
		x += _value(k, app.gk) * int(app.line.get(k, 0))
	return maxf(0.0, x) * float(rule[1])

static func _print_role(role: String, apps: Array) -> void:
	if apps.is_empty():
		print("  %s: no appearances" % role)
		return
	var n := float(apps.size())
	var gk := role == "gk"
	var parts := PackedStringArray()
	for k in STATS:
		var s := 0.0
		for app in apps:
			s += int(app.line.get(k, 0))
		if s > 0 or _value(k, gk) != 0:
			parts.append("%s %.2f" % [k, s / n])
	var base := 0.0
	var won := 0.0
	for app in apps:
		base += app.base
		won += 1.0 if app.won else 0.0
	print("  %s (n %d, won %d%%): base XP/game %.1f | per game: %s" % [role.to_upper(), apps.size(), roundi(100 * won / n), base / n, ", ".join(parts)])
	var sets := [["user's proposal", USER_FIELD]] if not gk else []
	sets.append(["recommended", REC_GK if gk else REC_FIELD])
	for st in sets:
		var row := PackedStringArray()
		for focus in st[1]:
			var b := 0.0
			for app in apps:
				b += _bonus(app, st[1][focus])
			row.append("%s +%.1f" % [focus, b / n])
		print("    extra XP/game, %-16s %s" % [st[0] + ":", "  ".join(row)])

## One simmed season of your program on BALANCED / NORMAL: games, weeks trained, XP split.
static func _season(c: Career) -> void:
	Game.career = c
	c.training = {"focus": "balanced", "intensity": 2}
	Development.xp_log = {}
	var games := 0
	var trained := 0
	var last_cycle := c.train_cycle
	var guard := 0
	while not c.in_offseason() and guard < 200:
		guard += 1
		while c.has_game():
			c.sim_my_game()
			games += 1
			for p in c.team().roster:
				Development.ai_spend(p)
		c.end_week()
		c.queue.clear()
		print("  season week done (games so far %d)" % games)
		if c.train_cycle != last_cycle:
			last_cycle = c.train_cycle
			if not c.is_eliminated():
				trained += 1
		for p in c.team().roster:
			Development.ai_spend(p)
	var seven := c.team().starters()
	var tot := {"starter": [0.0, 0], "bench": [0.0, 0], "gk": [0.0, 0]}
	for p in c.team().roster:
		var role := "gk" if p.is_keeper() else ("starter" if seven.has(p) else "bench")
		tot[role][0] += float(Development.xp_log.get(p.id, 0))
		tot[role][1] += 1
	Development.xp_log = null
	var train_xp := trained * Development.BALANCED_TRAINING_XP
	print("\n== ONE SEASON (%s, BALANCED / NORMAL) ==" % c.school)
	print("  games played %d, weeks trained %d -> training XP per player %d (all of them, bench too)" % [games, trained, train_xp])
	for role in tot:
		var r: Array = tot[role]
		if r[1] > 0:
			var avg_xp: float = r[0] / r[1]
			print("  %-8s n %d: total XP/season %.0f (training %d = %d%%, games ~%.0f)" % [role, r[1], avg_xp, train_xp, roundi(100.0 * train_xp / maxf(1.0, avg_xp)), avg_xp - train_xp])
	Game.career = null

static func _played(t: PoloTeam, lines: Dictionary) -> Array:
	var out: Array = []
	for id in lines:
		var p := t.find_id(int(id))
		if p != null:
			out.append(p)
	return out
