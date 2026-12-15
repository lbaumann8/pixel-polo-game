extends BaseScreen
## The game preview, opened from the hub's PLAY NEXT GAME: the two teams side by side (yours on
## the left, wherever the game is played) with their logos, records and ratings, then PLAY GAME, START IN SIM (the match,
## watched from kickoff) or SIM TO END (the whole game at once, straight to its summary).

const SIDE_W := 170   # every team's name on one line, in the big font
const PLAY_W := 180   # the bottom row: PLAY GAME, then START IN SIM and SIM TO END the same size
const SIM_W := 104    # (180 + 2 x 104 + 2 gaps of 6: 400 of the 480 px page)

var busy := false   # the match or the summary is already on its way: ignore more taps
var tight := false  # a coaching strip to fit: the logos a size smaller

func _ready() -> void:
	c = Game.career
	if c == null or not c.has_game():
		Game.goto("hub" if c != null else "title", {}, false)
		return
	c.catch_up()   # the days before this game are played first
	back_target = "hub"
	var n := Schedule.game_no(c.schedule, c.school, c.my_game())
	build("GAME %d" % n if n > 0 else c.round_name().to_upper(), true, true, false)
	var round := UI.label(c.round_name().to_upper(), 8, UI.DIM, "caps")
	round.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(round)
	var stakes := _coaching_panel()
	tight = stakes != null
	body.add_child(UI.spacer(0, 0, true))
	var center := CenterContainer.new()
	center.add_child(_matchup(c.opponent()))
	body.add_child(center)
	body.add_child(centered(_venue_bar(c.venue_name())))
	if stakes != null:
		body.add_child(centered(stakes))
	body.add_child(UI.spacer(0, 0, true))
	# PLAY GAME | START IN SIM | SIM TO END in one row (room for the venue bar above them): PLAY
	# the big yellow one, the two sims blue and the same size
	var buttons := UI.hbox(6)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	var play := Deck.button("PLAY GAME  >", _play, "primary", PLAY_W, 22)
	play.name = "Play"
	play.add_theme_font_override("font", UI.font_big)
	play.add_theme_font_size_override("font_size", 20)
	buttons.add_child(play)
	var sim := Deck.button("START IN SIM", _sim, "ghost", SIM_W, 22)
	sim.name = "Sim"
	buttons.add_child(sim)
	var to_end := Deck.button("SIM TO END", _sim_to_end, "danger", SIM_W, 22)
	to_end.name = "SimToEnd"
	buttons.add_child(to_end)
	body.add_child(centered(buttons))   # (no spacer under: the page fits its 270 with a card too)
	Sfx.music("menu")

const STRIP_W := 420   # the coaching strip's card: as slim as the old two lines of words
const STRIP_H := 26

## What your coaching decisions have riding on this game (CoachEvents), as a slim game card (the
## page keeps its PLAY and SIM): who it's on (his face, or the team's logo), the goal, a bar
## waiting to fill, and what a hit and a miss pay. Only who's suspended: a line of words.
## null when there's nothing.
func _coaching_panel() -> Control:
	if not c.coach_pending.is_empty():
		var e: Dictionary = c.coach_pending[0]
		for x in c.coach_pending:
			if String(x.get("k", "")) == "pmw":
				e = x   # (PROVE ME WRONG's wager first: it changes the lineup)
		var out := ""
		for p in c.team().roster:
			if p.is_suspended():
				out = p.short_name().to_upper()
		var more: int = c.coach_pending.size() - 1
		var card := UI.canvas(STRIP_W, STRIP_H, func(ci): _draw_challenge(ci, e, more, out))
		card.name = "ChallengeCard"
		var p := navy_panel(card)
		p.add_theme_stylebox_override("panel", UI.chunky(Deck.NAVY, UI.GOLD, false, false, 6, 1))
		p.name = "CoachingChallenge"
		return p
	return _coaching_text()

## The card: [face] TITLE / GOAL | 0 / N bar | ^ hit  v miss.
func _draw_challenge(ci: CanvasItem, e: Dictionary, more: int, out: String) -> void:
	var k := String(e.get("k", ""))
	var t := c.team()
	var pid := int(e.get("rep", -1)) if k == "susp" else int(e.get("pid", -1))
	var p := t.find_id(pid) if k != "team" and k != "invest" else null
	# who it's on: a framed face, or the team's logo for a team bet
	var box := Rect2(2, 2, STRIP_H - 4, STRIP_H - 4)
	ci.draw_rect(box.grow(2), UI.GOLD)
	ci.draw_rect(box.grow(1), Deck.NAVY)
	ci.draw_rect(box, Color("081650"))
	if p != null:
		var col: Array = Portrait.colors_ours(p, t)
		ci.draw_texture_rect(Portrait.texture_zoomed(p, col[0], col[1], Vector2i(box.size)), box, false)
	else:
		TeamLogo.draw_in(ci, box.grow(-1), t)
	# the title (small) and the goal (big)
	var x := box.end.x + 8
	var stat := String(e.get("stat", ""))
	var n := int(e.get("n", 1)) if stat != "" else 1
	var unit := String(ChallengeShow.UNITS.get(stat, ["", "WIN"])[1])
	var goal := "WIN THE GAME"
	var who := p.short_name().to_upper() if p != null else ""
	if stat != "":
		goal = "%s %d %s" % [who, n, unit]
		if String(e.get("need", "")) == "win" or k == "result":
			goal = "WIN + " + goal
		elif k == "learn":
			goal = "LOSE + " + goal
	elif e.has("pp"):
		goal = String(e.get("label", goal))   # (a decision made now: "WIN WITHOUT X", "WIN WITH X STARTING")
	elif k == "susp":
		goal = "%s STARTS" % who
	elif k == "pmw":
		goal = "WIN WITH %s" % who
	var text_w := 168.0
	var title := String(e.get("title", "COACHING CHALLENGE")).to_upper()
	if bool(e.get("special", false)):
		title = "SPECIAL: " + title
	# more riding on it (dim), and who sits out (red): tags after the title
	var tags: Array = []
	if more > 0:
		tags.append(["+%d MORE" % more, UI.DIM])
	if out != "":
		tags.append(["%s OUT" % out, Color("ff5a5a")])
	var tags_w := 0.0
	for tg in tags:
		tags_w += Deck.text_w(String(tg[0]), 8, "caps") + 6.0
	var shown := Deck.fit(title, text_w - tags_w, 8, "caps")
	Deck.text(ci, x, 6, shown, 8, UI.ACCENT)
	var tx := x + Deck.text_w(shown, 8, "caps")
	for tg in tags:
		tx += 6.0
		Deck.text(ci, tx, 6, String(tg[0]), 8, tg[1])
		tx += Deck.text_w(String(tg[0]), 8, "caps")
	if Deck.text_w(goal, 16, "big") <= text_w:
		Deck.text(ci, x, 17, goal, 16, UI.GOLD, "big")
	else:
		Deck.text(ci, x, 18, Deck.fit(goal, text_w, 8, "caps"), 8, UI.GOLD)
	# the bar: one segment per goal (or one long one), empty until the game fills it
	var bx := x + text_w + 8
	var bw := 96.0
	Deck.text(ci, bx, 6, ChallengeArt.count_text(stat, n), 8, UI.DIM)
	ChallengeArt.bar(ci, bx - 1, 12, bw, n)
	# what it pays: up a hit, down a miss (HOT star progress: the burning star)
	var hit := ""
	var miss := ""
	if e.has("pp"):
		# (a decision made now: its XP, MAX XP's Polo Points, or a team challenge's Polo Points; or no bonus)
		if int(e.get("max_pp", 0)) > 0:
			hit = "MAX XP +%d{coin}" % int(e.max_pp)
		elif int(e.get("rxp", 0)) > 0:
			hit = "+%d XP" % int(e.rxp)
		elif int(e.pp) > 0:
			hit = "+%d{coin}" % int(e.pp)
	elif k == "pmw":
		hit = "1.5X TEAM"
		miss = "0.75X TEAM"
	else:
		if e.has("mult"):
			hit = "%s XP" % CoachEvents.mx(float(e.mult))
		elif e.has("xp"):
			# (a fully developed man's: the Polo Points it pays him instead)
			hit = "+%d XP" % int(e.xp) if k == "team" else CoachEvents.xp_text(c, int(e.get("pid", -1)), int(e.xp), "chal")
		elif e.has("coins"):
			hit = "+%d{coin}" % int(e.coins)
		if float(e.get("fail_mult", 0.0)) > 0.0:
			miss = "%s XP" % CoachEvents.mx(float(e.fail_mult))
	var hot_hit := (k != "pmw" and e.has("hot_gain") and not e.has("pp")) or (e.has("pp") and int(e.get("rpct", 0)) > 0)   # (drawn as "+" and the burning HOT star)
	var hot_miss := k != "pmw" and e.has("hot_loss")
	var rows: Array = []
	if hit != "" or hot_hit:
		rows.append([hit, "up", hot_hit])
	if miss != "" or hot_miss:
		rows.append([miss, "down", hot_miss])
	var y0 := 13.0 - (rows.size() - 1) * 6.0
	for i in rows.size():
		ChallengeArt.chip(ci, bx + bw + 10, y0 + i * 12.0, String(rows[i][0]), String(rows[i][1]), bool(rows[i][2]))

## Only a suspension (no challenge): the slim two-line strip of words.
func _coaching_text() -> Control:
	var head := ""
	var segs: Array = []   # the second line: [text, color], joined
	var red := Color("ff5a5a")
	for e in c.coach_pending:
		if String(e.k) == "pmw" and not e.has("pp"):
			var n := CoachEvents._name(c, int(e.pid))
			head = "HIGH-STAKES COACHING DECISION: %s STARTING" % n
			segs = [["WIN: TEAM 1.5X / %s 2X XP" % n, UI.GOLD], ["LOSS: TEAM 0.75X / %s XP BAR RESET" % n, red]]
			break
	if head == "":
		var items: Array = c.coach_pending.map(func(e): return "%s - %s" % [String(e.label), String(e.reward)])
		if not items.is_empty():
			head = "COACHING CHALLENGE ACTIVE" + ("" if items.size() == 1 else " (%d)" % items.size())
			segs.append([String(items[0]), UI.ACCENT])
	for p in c.team().roster:
		if p.is_suspended():
			if head == "":
				head = "COACHING DECISION"
				segs.append(["%s BENCHED: MISSES THIS GAME" % p.short_name().to_upper(), red])
			else:
				head += "  -  %s BENCHED" % p.short_name().to_upper()
	if head == "":
		return null
	var v := UI.vbox(0)
	var t := UI.label(head, 8, UI.GOLD, "caps")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var line := UI.hbox(6)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	for s in segs.slice(0, 2):
		line.add_child(CreditCoin.rich(String(s[0]), 8, s[1], "caps"))
	v.add_child(line)
	var p := navy_panel(v)
	p.add_theme_stylebox_override("panel", UI.chunky(Deck.NAVY, UI.BORDER, false, false, 6, 1))
	p.name = "CoachingChallenge"
	return p

const VENUE_W := 300        # the venue bar: wide enough for every pool name in the big font
const VENUE_TEXT_W := 284   # (inside its padding)

## WHERE IT'S PLAYED: a navy bar, a thin white border, VENUE small above the pool's name (the
## home team's own: Career.venue_name) in the yellow big font, both centred. A name too long for
## one line in the big font wraps onto two; a neutral site says so.
func _venue_bar(named: String) -> Control:
	var v: BoxContainer = UI.hbox(8) if tight else UI.vbox(0)   # (a coaching card below: one line, VENUE beside the name)
	if tight:
		v.alignment = BoxContainer.ALIGNMENT_CENTER
	var p := navy_panel(v)
	p.add_theme_stylebox_override("panel", UI.chunky(Deck.NAVY, UI.BORDER, false, false, 8, 2))   # (a slim bar)
	p.name = "VenueBar"
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.custom_minimum_size = Vector2(VENUE_W, 0)
	var head := UI.label("VENUE", 8, UI.ACCENT, "caps")
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(head)
	var name := UI.label("NEUTRAL SITE" if named == "" else named.to_upper(), 16, UI.GOLD, "big")
	name.name = "Venue"
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var room := (STRIP_W - 16.0 - UI.text_width("VENUE", 8, "caps") - 8.0) if tight else float(VENUE_TEXT_W)   # (one line: the bar may grow to the card's width)
	if UI.text_width(name.text, 16, "big") > room:
		name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name.custom_minimum_size = Vector2(room, 0)
	v.add_child(name)
	return p

## Your team on the left, the opponent on the right (home, away or neutral).
func _matchup(opp: PoloTeam) -> Control:
	var h := UI.hbox(8)
	h.add_child(_side(c.team()))
	var vs := UI.label("VS", 20, UI.DIM, "big")
	vs.custom_minimum_size.y = 60
	vs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vs.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(vs)
	h.add_child(_side(opp))
	return h

## One team: big logo, name, seed and record, then its team overall as a big number (OVR), and
## under it OFFENSE, DEFENSE and GOALKEEPING in stars (PoloTeam.rating_stars of offense_display,
## defense_display, goalkeeping_display: the game's star bar, the same for all three). Display
## only: every number is the team's own, worked out as always.
func _side(t: PoloTeam) -> Control:
	var v := UI.vbox(0)   # (packed: the whole preview fits the page without scrolling)
	v.custom_minimum_size.x = SIDE_W
	var logo := TeamLogo.widget(t, TeamLogo.LARGE, 2 if tight else 3)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(logo)
	v.add_child(UI.team_title(Colleges.display_name(t.name).to_upper(), t.mascot, SIDE_W, UI.GOLD if t.id == c.school else UI.TEXT))
	var seed := Schedule.seed_of(c.season, c.cur().kind, t.id, t.conf)
	# the team overall, big: the number, OVR beside it, then (small) its seed and record
	var ovr := t.overall_display()
	var big := UI.hbox(3)
	big.name = "Overall"
	big.set_meta("overall", ovr)
	big.alignment = BoxContainer.ALIGNMENT_CENTER
	# the number and OVR as one piece: the same dark outline on both, OVR centred on the number
	var n := UI.label(str(ovr), 24, UI.GOLD, "big")
	n.name = "OverallNumber"
	var tag := UI.label("OVR", 16, UI.TEXT, "big")
	tag.name = "OverallTag"
	for l in [n, tag]:
		l.add_theme_color_override("font_outline_color", UI.INK)
		l.add_theme_constant_override("outline_size", 2)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		big.add_child(l)
	big.add_child(UI.spacer(6, 0))
	var rec := UI.label(("#%d  " % seed if seed > 0 else "") + "(%s)" % c.record_text(t.id), 8, UI.DIM, "caps")
	rec.name = "Record"
	rec.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	big.add_child(rec)
	v.add_child(big)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 0)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for row in [["OFFENSE", t.offense_display()], ["DEFENSE", t.defense_display()], ["GOALKEEPING", t.goalkeeping_display()]]:
		var l := UI.label(String(row[0]), 8, UI.DIM, "caps")
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(l)
		var st := PoloTeam.rating_stars(float(row[1]))
		var bar := UI.canvas(int(Deck.star_bar_w()), 9, func(ci): Deck.star_bar(ci, 0, 0, st, float(Deck.STAR_PLACES)))
		bar.name = "Stars" + String(row[0])
		bar.set_meta("stars", st)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(bar)
	v.add_child(grid)
	return v

func _play() -> void:
	_start(false)

## START IN SIM: the very match PLAY GAME starts, from 0:00 at 0-0, with the match's live SIM on from
## kickoff (MatchScreen.sim_at_start): watched, and the pause menu's RETURN TO GAME takes it over.
func _sim() -> void:
	_start(true)

func _start(in_sim: bool) -> void:
	if busy or not c.has_game():
		return
	busy = true
	Game.match_cfg = _match_cfg(in_sim)
	Game.goto("match", Game.match_cfg)

## SIM TO END: the whole game worked out at once, never on the match screen. The very match PLAY
## GAME would start (same teams, difficulty, quarter length, gameplan, home pool or neutral site),
## then SimFinish from 0:00 at 0-0: the engine the match's own SIM TO END uses, so the box score,
## stats and score are a played game's. Then exactly what full time does: DYNAMIC's game counted
## (Difficulty.after_game), the career's postgame (Career.finish_my_game: stats, XP, form,
## injuries, the record, standings, recruiting, the schedule on), saved, and the game summary.
## Once: `busy`, and finish_my_game settles a box only once.
func _sim_to_end() -> void:
	if busy or not c.has_game():
		return
	busy = true
	var cfg := _match_cfg(false)
	Game.match_cfg = cfg
	var flow := MatchFlow.new(cfg.us, cfg.them, int(cfg.seed), float(cfg.minutes), Difficulty.level_for(true))
	flow.home = bool(cfg.home)
	flow.set_gameplan(c.gameplan)
	SimFinish.run(flow, bool(cfg.neutral), flow.rng.randi())
	Difficulty.after_game(true, flow.state.score[0], flow.state.score[1], flow.us, flow.them)
	c.last_summary = c.finish_my_game(flow.state.box(flow.us, flow.them))
	Game.save_career()
	Game.goto("game_summary")

## The match PLAY GAME and START IN SIM start (`in_sim`: SIM on from kickoff).
func _match_cfg(in_sim: bool) -> Dictionary:
	return {"us": c.team(), "them": c.opponent(), "seed": randi(),
		"career": true, "home": c.is_home(), "pool": c.venue().id, "venue": c.venue_name(), "stage": PregameIntro.label_for(c.cur(), c.my_game()),
		"neutral": Schedule.is_neutral(c.my_game()), "importance": _importance(),
		"title": _title_at_stake(),
		"minutes": float(MatchState.quarter_min_for(true)),   # (read once: a change in Settings is for the next game)
		"start_sim": in_sim}

## The championship a win here takes: "conf" or "nat".
func _title_at_stake() -> String:
	var kind := Schedule.game_kind(c.cur(), c.my_game())
	return String({"conf_final": "conf", "nat_final": "nat"}.get(kind, ""))

## How much this game matters to the crowd: 2 the NCSA Championship, 1 the conference tournament
## or a big opponent (CoachEvents' own rule for a big game), 0 otherwise.
func _importance() -> int:
	var kind := String(c.cur().get("kind", ""))
	if kind.begins_with("nat_"):
		return 2
	return 1 if kind.begins_with("conf_") or CoachEvents.big_game(c) else 0
