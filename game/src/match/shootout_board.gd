class_name ShootoutBoard
extends RefCounted
## The shootout on the match screen (Shootout, MatchFlow):
##   the MATCHUP card   before the first kick and after every pair (Lineup): the pair up now
##                      head to head (portraits, VS), the pair after them under UP NEXT, each
##                      pair's results stamped on, the pairs rotating up through it.
##   the KICK intro     a moment before each kick, the ball dead: ROUND 3 (or SUDDEN DEATH), whose
##                      kick and who's taking it, and what rides on it (MUST SCORE!, SAVE IT TO WIN!).
##   the TRACKER        bottom centre through every kick: each side's kicks so far, a green ball in,
##                      a red cross missed, the kick being taken pulsing gold, the rest still to come.
## Only drawing and taps: the shootout itself is MatchFlow's.

const PANEL_BG := Color(0.02, 0.04, 0.1, 0.86)
const PIP := 7.0
const PIP_GAP := 4.0
const ROW_H := 11.0
const MAX_COLS := 8          # sudden death past this many rounds: the latest MAX_COLS
const KICK_INTRO := 1.5      # s the kick intro holds the ball dead (a tap skips it)
const INTRO_GRACE := 0.4     # s before the line-up takes a tap (a tap left over from the 4th)

# ------------------------------------------------------------------ the tracker
## Each side's kicks, bottom centre: `st` (MatchState.kicks), `names` [yours, theirs] (Scoreboard
## abbreviations), `cols` their caps, `now` {side, n}: the kick being taken (pulsing), or {}.
## `lift`: px up off the bottom edge. Returns its rect.
static func tracker(ci: CanvasItem, size: Vector2, st: MatchState, names: Array, cols: Array, now: Dictionary,
		t: float, lift: float = 0.0) -> Rect2:
	var taken := st.kicks_taken()
	var cur_side := int(now.get("side", -1))
	var rounds := maxi(Shootout.ROUNDS, maxi(int(taken[0]), int(taken[1])))
	if cur_side >= 0:
		rounds = maxi(rounds, int(taken[cur_side]) + 1)   # (the kick being taken: its round)
	var first := maxi(0, rounds - MAX_COLS)
	var ncol := rounds - first
	var name_w := maxf(UI.text_width(String(names[0]), 8, "caps"), UI.text_width(String(names[1]), 8, "caps")) + 10.0
	var w := 6.0 + name_w + ncol * (PIP + PIP_GAP) - PIP_GAP + 6.0
	var sudden := rounds > Shootout.ROUNDS
	var h := 6.0 + 2.0 * ROW_H + (10.0 if sudden else 0.0)
	var r := Rect2(roundf((size.x - w) / 2.0), roundf(size.y - h - 4.0 - lift), w, h)
	ci.draw_rect(r, PANEL_BG)
	ci.draw_rect(r, Color(UI.GOLD, 0.7), false, 1.0)
	var y0 := r.position.y + 3.0
	if sudden:
		UI.text(ci, Vector2(r.position.x, y0 + 7.0), "SUDDEN DEATH", 8, UI.WARN, "caps", HORIZONTAL_ALIGNMENT_CENTER, w)
		y0 += 10.0
	for side in 2:
		var ry := y0 + side * ROW_H
		ci.draw_rect(Rect2(r.position.x + 5.0, ry + 2.0, 3.0, 7.0), cols[side])
		UI.text(ci, Vector2(r.position.x + 10.0, ry + 8.0), String(names[side]), 8, UI.TEXT, "caps")
		var ks: Array = st.kicks[side]
		for c in ncol:
			var k := first + c
			var pr := Rect2(r.position.x + 6.0 + name_w + c * (PIP + PIP_GAP), ry + 2.0, PIP, PIP)
			if k < ks.size():
				_pip(ci, pr, 1 if bool(ks[k]) else -1)
			elif side == cur_side and k == int(now.get("n", -1)):
				var a := 0.55 + 0.45 * sin(t * 9.0)
				ci.draw_rect(pr, Color(UI.GOLD, 0.25 * a))
				ci.draw_rect(pr, Color(UI.GOLD, a), false, 1.0)
			else:
				ci.draw_rect(pr, Color(UI.DIM, 0.45), false, 1.0)
	return r

## One kick's mark: 1 in (a green ball), -1 missed (a red cross).
static func _pip(ci: CanvasItem, r: Rect2, v: int) -> void:
	if v > 0:
		ci.draw_rect(r, UI.GOOD)
		ci.draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(2, 2)), Color(1, 1, 1, 0.8))
		ci.draw_rect(r, Color("1d5a12"), false, 1.0)
	else:
		ci.draw_rect(r, Color("3a0a12"))
		for i in int(r.size.x):
			ci.draw_rect(Rect2(r.position + Vector2(i, i), Vector2(1, 1)), UI.BAD)
			ci.draw_rect(Rect2(r.position + Vector2(r.size.x - 1 - i, i), Vector2(1, 1)), UI.BAD)

# ------------------------------------------------------------------ the kick intro
## The moment before a kick (MatchFlow.kick_info: side, taker, round, sudden, win, lose), `age`
## seconds in: the round as a callout, then a plate under it with whose kick and the stakes.
static func kick_intro(ci: CanvasItem, size: Vector2, info: Dictionary, age: float) -> void:
	if info.is_empty() or age < 0.0 or age > KICK_INTRO:
		return
	var left := KICK_INTRO - age
	var head := "SUDDEN DEATH" if bool(info.sudden) else "ROUND %d" % int(info.round)
	Hud.callout(ci, size, head, EventBanner.RED if bool(info.sudden) else EventBanner.YELLOW, age, left)
	var p: PoloPlayer = info.taker
	var mine := int(info.side) == 0
	var who := ("YOUR SHOT: %s" if mine else "THEIR SHOT: %s") % (p.tag() if p != null else "")
	var lines := [[who, UI.TEXT]]
	# what rides on it, from your side: green when it's yours to win, red when it's yours to lose
	if bool(info.win):
		lines.append(["SCORE TO WIN IT!", UI.GOOD] if mine else ["SAVE IT OR IT'S OVER!", UI.BAD])
	elif bool(info.lose):
		lines.append(["MUST SCORE!", UI.BAD] if mine else ["SAVE IT TO WIN!", UI.GOOD])
	elif not mine:
		lines.append(["YOU'RE IN GOAL: TAP TO DIVE", UI.DIM])
	var a := clampf(left / 0.25, 0.0, 1.0) * clampf(age / 0.15, 0.0, 1.0)
	var w := 0.0
	for ln in lines:
		w = maxf(w, UI.text_width(String(ln[0]), 8, "caps"))
	w = minf(w + 16.0, size.x - 24.0)
	var r := Rect2(roundf((size.x - w) / 2.0), Hud.CALLOUT_BOTTOM + 2.0, w, 6.0 + lines.size() * 10.0)
	ci.draw_rect(r, Color(PANEL_BG, PANEL_BG.a * a))
	ci.draw_rect(r, Color(UI.GOLD, 0.8 * a), false, 1.0)
	for i in lines.size():
		var ln: Array = lines[i]
		UI.text(ci, r.position + Vector2(0, 11 + i * 10), String(ln[0]), 8, Color(ln[1], a), "caps", HORIZONTAL_ALIGNMENT_CENTER, w)

# ------------------------------------------------------------------ the matchup card
## The shootout between kicks, a televised head-to-head: the pair of shooters up now big in the
## middle (portraits, team colours, VS), the pair after them small and dimmed underneath (UP
## NEXT), the kicks so far on the tracker, one button. Two kinds:
##
## The INTRO (round 0, level after the fourth), `age` seconds in:
##   0      the pool goes dark; both sides' colours sweep in from the edges, their crests on them
##   SLAM   SHOOTOUT! slams down on a starburst: a white flash, a shockwave, the screen jolts
##   COIN   SHOOTOUT! shrinks away; the Polo Point coin goes up, flips and lands: who shoots first
##   OPEN   the card dissolves in: NOW UP, the first pair sliding in from the sides, the next
##          pair rising into UP NEXT; then START SHOOTOUT
##
## A ROUND card (after each pair: MatchFlow.so_breaks), `age` seconds in:
##   0      the card dissolves in with the pair just taken still up front
##   STAMP  each one's result stamped on his card at once: a green flash and tick (in), a red flash
##          and X (missed or saved), the card jolting
##   ROTATE the finished pair slides up and away, UP NEXT's pair rises into the big places,
##          growing and brightening, the pair after it slides up from below into UP NEXT
##   then   NOW UP again, and CONTINUE
##
## Only drawing and taps: a tap (after INTRO_GRACE) skips to the end; the button goes on. Nothing
## here touches the shootout (MatchFlow's break_done starts the next kick).
class Lineup:
	extends RefCounted
	const SLAM := 0.32
	const WORD_OUT := 1.0
	const COIN := 1.15
	const COIN_DUR := 0.7
	const OPEN := 2.45          # the intro's card (after the coin's call has been read)
	const INTRO_DONE := OPEN + 0.85
	const STAMP := 0.35
	const ROTATE := 1.6
	const ROT_DUR := 0.7
	const ROUND_DONE := ROTATE + ROT_DUR + 0.2
	const WIPE := 0.22          # the dissolve in
	# the card's rows (px from its top)
	const MAIN_Y := 20.0
	const MAIN_H := 72.0
	const NEXT_Y := 106.0
	const NEXT_H := 32.0
	const TRACK_Y := 142.0
	const BTN_Y := 184.0
	const SMALL_W := 120.0
	const VS_GAP := 60.0

	var rnd := 0                # pairs done when it came up (0: the intro)
	var results: Array = []     # a round card: [yours in?, theirs in?] for the pair just taken
	var age := 0.0
	var start_rect := Rect2()
	var _cues: Array = []

	func _init(pairs_done: int = 0, res: Array = []) -> void:
		rnd = pairs_done
		results = res
		if rnd == 0:
			_cues = [[0.02, "sweep"], [SLAM, "slam"], [COIN, "coin"], [COIN + COIN_DUR, "land"], [OPEN, "deal"],
				[OPEN + 0.45, "deal"], [INTRO_DONE - 0.12, "ready"]]
		else:
			var any_in := results.has(true)
			var any_out := results.has(false)
			_cues = [[0.02, "deal"]]
			if any_in:
				_cues.append([STAMP, "stamp_in"])
			if any_out:
				_cues.append([STAMP + (0.06 if any_in else 0.0), "stamp_out"])
			_cues += [[ROTATE, "whoosh"], [ROTATE + ROT_DUR, "deal"], [ROUND_DONE - 0.12, "ready"]]

	func done_at() -> float:
		return INTRO_DONE if rnd == 0 else ROUND_DONE

	func done() -> bool:
		return age >= done_at()

	## Moves the card on `dt`: the cues passed on the way (MatchScreen plays them).
	func step(dt: float) -> Array:
		var was := age
		age += dt
		var out := []
		for c: Array in _cues:
			if was < float(c[0]) and age >= float(c[0]):
				out.append(String(c[1]))
		return out

	## A tap at `pos`: "skip" (to the end), "start" (the button), or "" (nothing).
	func tap(pos: Vector2) -> String:
		if age < INTRO_GRACE:
			return ""
		if not done():
			age = done_at()
			return "skip"
		return "start" if start_rect.has_point(pos) else ""

	## Over the pool. `names` [yours, theirs] (short names), `cols` their caps; `can_edit`: a
	## person's to go on (else a bot or SIM does, and there's no button).
	func draw(ci: CanvasItem, size: Vector2, flow: MatchFlow, names: Array, cols: Array, t: float, can_edit: bool) -> void:
		var a := age
		var teams := [flow.us, flow.them]
		var intro := rnd == 0
		_backdrop(ci, size, teams, cols, a if intro else 9.0, t)
		# the card's place: centred in the safe area, clear of the scoreboard
		var w := minf(size.x - 24.0, 430.0)
		var h := BTN_Y + (24.0 if can_edit else 2.0)
		var safe := UI.safe_rect(size)
		var top := clampf(roundf((size.y - h) / 2.0 + 6.0), 30.0, maxf(30.0, safe.end.y - h - 2.0))
		var r := Rect2(roundf((size.x - w) / 2.0), top, w, h)
		var c0 := OPEN if intro else 0.0          # when the card's up
		var jolt := Vector2.ZERO
		if intro:
			var s := a - SLAM
			if s >= 0.0 and s < 0.24:
				var k := 1.0 - s / 0.24
				jolt = Vector2(roundf(sin(s * 95.0) * 5.0 * k), roundf(cos(s * 71.0) * 3.0 * k))
		else:
			var s := a - STAMP
			if s >= 0.0 and s < 0.2:
				var k := 1.0 - s / 0.2
				jolt = Vector2(roundf(sin(s * 110.0) * 3.0 * k), roundf(cos(s * 90.0) * 2.0 * k))
		if Game.reduce_motion():
			jolt = Vector2.ZERO   # Reduce Motion: the card slams and stamps without shaking
		ci.draw_set_transform(jolt)
		if intro and a < OPEN + 0.1:
			_intro_show(ci, size, flow, a, t)
		if a >= c0:
			_frame(ci, r)
			_pairs(ci, r, flow, teams, cols, a, t)
			_heading(ci, r, flow, a)
			var abbr := [Scoreboard.abbr(flow.us), Scoreboard.abbr(flow.them)]
			var ta := clampf((a - c0 - 0.3) / 0.3, 0.0, 1.0) if intro else 1.0
			if ta > 0.0:
				var sudden := maxi(int(flow.state.kicks_taken()[0]), int(flow.state.kicks_taken()[1])) >= Shootout.ROUNDS
				var tb := r.position.y + TRACK_Y + (38.0 if sudden else 28.0) + 4.0
				ShootoutBoard.tracker(ci, Vector2(size.x, tb), flow.state, abbr, cols, {}, t)
			_button(ci, r, can_edit, a, t)
			if a - c0 < WIPE:
				_wipe(ci, size, (a - c0) / WIPE)
		ci.draw_set_transform(Vector2.ZERO)
		if intro:
			var s := a - SLAM
			if s >= 0.0 and s < 0.16:
				ci.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.75 * (1.0 - s / 0.16)))

	# --- the intro before the card: SHOOTOUT! slammed down, then the coin toss
	func _intro_show(ci: CanvasItem, size: Vector2, flow: MatchFlow, a: float, t: float) -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.5).round()
		# SHOOTOUT!
		var s := a - SLAM + 0.1
		if s >= 0.0 and a < WORD_OUT + 0.25:
			var word := Loc.t("SHOOTOUT!")
			var hero := BarHit.word_fs(word, 1.45, size.x - 40.0)
			var sc := 1.0
			if s < 0.1:
				sc = lerpf(2.6, 1.0, _ease(s / 0.1))
			elif s < 0.16:
				sc = lerpf(0.9, 1.0, (s - 0.1) / 0.06)
			var out := clampf((a - WORD_OUT) / 0.25, 0.0, 1.0)
			sc *= lerpf(1.0, 0.2, out)
			var fs := maxi(8, int(roundf(hero * sc)))
			var land := a - SLAM
			if land >= 0.0 and out <= 0.0:
				var ww := BarHit._width(word, fs)
				var k := clampf(1.0 - land / 0.9, 0.0, 1.0)
				var grow := 1.0 + 0.08 * sin(land * 18.0)
				BarHit.spikes(ci, c, (ww * 0.5 + 16.0) * grow, (fs * 0.55 + 16.0) * grow, k)
				if land < 0.34:
					var rad := 24.0 + 620.0 * land
					for j in 40:
						var q := (Vector2(c) + Vector2.from_angle(TAU * j / 40.0) * Vector2(rad, rad * 0.55)).round()
						ci.draw_rect(Rect2(q.x - 1, q.y - 1, 2, 2), Color(1, 1, 1, 0.85 * (1.0 - land / 0.34)))
			BarHit.lettering(ci, c, word, fs, clampf(s / 0.06, 0.0, 1.0) * (1.0 - out))
		# the coin: the Polo Point coin (CreditCoin) flipping end over end, landing face up
		if a < COIN:
			return
		var fade := 1.0 - clampf((a - OPEN) / 0.1, 0.0, 1.0)
		var u := clampf((a - COIN) / COIN_DUR, 0.0, 1.0)
		var tex := CreditCoin.texture(48)
		var sz := Vector2(tex.get_width(), tex.get_height()) * 1.5     # (20 px drawn 30: chunky)
		var lift := -sin(PI * u) * 46.0
		var turn := cos(u * PI * 9.0) if u < 1.0 else 1.0
		var cc := Vector2(c.x, roundf(c.y - 6.0 + lift))
		# its shadow on the water, shrinking as it rises
		var shw := roundf(sz.x * lerpf(1.0, 0.5, -lift / 46.0))
		ci.draw_rect(Rect2(roundf(c.x - shw / 2.0), c.y - 6.0 + sz.y / 2.0 + 3.0, shw, 2), Color(0, 0, 0, 0.35 * fade))
		var wv := roundf(sz.x * absf(turn))
		if wv < 3.0:
			ci.draw_rect(Rect2(cc.x - 1.5, cc.y - sz.y / 2.0, 3, sz.y), Color(Color(CreditCoin.P_COLORS["E"]), fade))
		else:
			var tint := Color(1, 1, 1, fade) if turn > 0.0 else Color(0.82, 0.72, 0.55, fade)
			ci.draw_texture_rect(tex, Rect2(roundf(cc.x - wv / 2.0), roundf(cc.y - sz.y / 2.0), wv, sz.y), false, tint)
		if u >= 1.0:
			var landed := a - COIN - COIN_DUR
			var ring := 1.0 - clampf(landed / 0.3, 0.0, 1.0)
			if ring > 0.0:
				var g := 8.0 + 14.0 * (1.0 - ring)
				ci.draw_rect(Rect2(cc - sz / 2.0 - Vector2(g, g), sz + Vector2(g, g) * 2.0), Color(UI.GOLD, ring), false, 1.0)
			var text := "COIN TOSS: YOU SHOOT FIRST" if flow.state.so_first == 0 else "COIN TOSS: THEY SHOOT FIRST"
			var n := clampi(int(landed / 0.016), 0, text.length())
			var shown := text if Loc.current != Loc.DEFAULT or n >= text.length() else text.substr(0, n)
			var tw := UI.text_width(text, 8, "caps") + 16.0
			var pr := Rect2(roundf(c.x - tw / 2.0), c.y + 22.0, tw, 15.0)
			ci.draw_rect(pr, Color(Hud.CARD, 0.92 * fade))
			ci.draw_rect(pr, Color(UI.GOLD, fade), false, 1.0)
			UI.text(ci, pr.position + Vector2(0, 11), shown, 8, Color(UI.TEXT, fade), "caps", HORIZONTAL_ALIGNMENT_CENTER, tw)

	# --- the heading on its plate: NOW UP, or ROUND n while a round's results are up
	func _heading(ci: CanvasItem, r: Rect2, flow: MatchFlow, a: float) -> void:
		var since: float
		var word: String
		if rnd == 0:
			word = Loc.t("NOW UP")
			since = a - OPEN - 0.05
		elif a < ROTATE + ROT_DUR:
			word = Loc.t("ROUND %d") % rnd
			since = a
		else:
			word = Loc.t("NOW UP")
			since = a - ROTATE - ROT_DUR
		if since < 0.0:
			return
		var sc := 1.0
		if since < 0.1:
			sc = lerpf(1.7, 1.0, _ease(since / 0.1))
		elif since < 0.16:
			sc = lerpf(0.92, 1.0, (since - 0.1) / 0.06)
		var fs := maxi(8, int(roundf(22.0 * sc)))
		var c := Vector2(r.get_center().x, r.position.y + 1.0)
		var ww := BarHit._width(word, 22)
		var cap := roundf(22 * 0.55)
		var pr := Rect2(roundf(c.x - ww / 2.0 - 10.0), roundf(c.y - cap / 2.0 - 7.0), roundf(ww + 20.0), cap + 18.0)
		ci.draw_rect(Rect2(pr.position + Vector2(2, 3), pr.size), Color(0, 0, 0, 0.5))
		ci.draw_rect(pr, Hud.CARD)
		ci.draw_rect(pr, UI.GOLD, false, 1.0)
		ci.draw_rect(pr.grow(-2.0), Color(UI.GOLD, 0.28), false, 1.0)
		BarHit.lettering(ci, c, word, fs, clampf(since / 0.05, 0.0, 1.0))   # (word already in the player's language)
		# sudden death: said under it, in red
		var up := rnd if a >= ROTATE + ROT_DUR or rnd == 0 else rnd - 1    # the pair in the big places
		if up >= Shootout.ROUNDS:
			UI.text(ci, Vector2(r.position.x, pr.end.y + 8.0), "SUDDEN DEATH", 8, Color(BarHit.RED, 0.6 + 0.4 * sin(a * 6.0)), "caps",
				HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

	# --- the pairs: where each one is now in the rotation
	func _pairs(ci: CanvasItem, r: Rect2, flow: MatchFlow, teams: Array, cols: Array, a: float, t: float) -> void:
		var main := _slot("main", r)
		var next := _slot("next", r)
		if rnd == 0:
			var u := _ease(clampf((a - OPEN - 0.12) / 0.32, 0.0, 1.0))
			var v := _ease(clampf((a - OPEN - 0.45) / 0.3, 0.0, 1.0))
			_up_next_label(ci, r, v)
			_pair(ci, _mix(_slot("below", r), next, v), 1, flow, teams, cols, -1.0, false, t)
			_pair(ci, _mix(_slot("sides", r), main, u), 0, flow, teams, cols, -1.0, a >= INTRO_DONE - 0.2, t)
			return
		var u := _ease(clampf((a - ROTATE) / ROT_DUR, 0.0, 1.0))
		var lbl := 1.0 - clampf((a - ROTATE) / 0.15, 0.0, 1.0) + clampf((a - ROTATE - ROT_DUR + 0.15) / 0.15, 0.0, 1.0)
		_up_next_label(ci, r, clampf(lbl, 0.0, 1.0))
		# the finished pair going up and away (underneath), the one after next coming up from below,
		# UP NEXT's rising into the big places (on top)
		var gone := _ease(clampf((a - ROTATE) / (ROT_DUR * 0.75), 0.0, 1.0))
		_pair(ci, _mix(main, _slot("top", r), gone), rnd - 1, flow, teams, cols, a - STAMP, false, t)
		_pair(ci, _mix(_slot("below", r), next, u), rnd + 1, flow, teams, cols, -1.0, false, t)
		_pair(ci, _mix(next, main, u), rnd, flow, teams, cols, -1.0, u >= 1.0, t)

	func _up_next_label(ci: CanvasItem, r: Rect2, v: float) -> void:
		if v <= 0.0:
			return
		var y := r.position.y + NEXT_Y - 4.0
		UI.text(ci, Vector2(r.position.x, y), "UP NEXT", 8, Color(UI.DIM, 0.85 * v), "caps", HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

	## A slot's geometry: {l, r (the two cards' rects), vs (centre), big (0 small .. 1 big), a}.
	func _slot(name: String, r: Rect2) -> Dictionary:
		var cx := r.get_center().x
		match name:
			"main", "sides", "top":
				var cw := floorf((r.size.x - 20.0 - VS_GAP) / 2.0)
				var y := r.position.y + MAIN_Y
				var g := {"l": Rect2(r.position.x + 10.0, y, cw, MAIN_H), "r": Rect2(r.end.x - 10.0 - cw, y, cw, MAIN_H),
					"vs": Vector2(cx, y + MAIN_H / 2.0), "big": 1.0, "a": 1.0}
				if name == "sides":
					g.l.position.x -= cw * 0.6
					g.r.position.x += cw * 0.6
					g.a = 0.0
				elif name == "top":
					g.l.position.y -= 40.0
					g.r.position.y -= 40.0
					g.vs.y -= 40.0
					g.a = 0.0
				return g
			_:
				var y := r.position.y + NEXT_Y + (20.0 if name == "below" else 0.0)
				return {"l": Rect2(cx - 16.0 - SMALL_W, y, SMALL_W, NEXT_H), "r": Rect2(cx + 16.0, y, SMALL_W, NEXT_H),
					"vs": Vector2(cx, y + NEXT_H / 2.0), "big": 0.0, "a": 0.0 if name == "below" else 1.0}

	static func _mix(g1: Dictionary, g2: Dictionary, u: float) -> Dictionary:
		return {"l": _rlerp(g1.l, g2.l, u), "r": _rlerp(g1.r, g2.r, u), "vs": (g1.vs as Vector2).lerp(g2.vs, u),
			"big": lerpf(g1.big, g2.big, u), "a": lerpf(g1.a, g2.a, u)}

	static func _rlerp(a: Rect2, b: Rect2, u: float) -> Rect2:
		return Rect2(a.position.lerp(b.position, u).round(), a.size.lerp(b.size, u).round())

	## Pair `k` (from 0: the k-th kick of each side) at `g`. `stamp` s since its results were
	## stamped (< 0: none to show); `active`: the pair up now, waiting (gold, pulsing).
	func _pair(ci: CanvasItem, g: Dictionary, k: int, flow: MatchFlow, teams: Array, cols: Array, stamp: float, active: bool, t: float) -> void:
		var al := float(g.a)
		if al <= 0.01:
			return
		var b := float(g.big)
		for side in 2:
			var p: PoloPlayer = Shootout.taker(flow.so_order[side], k)
			if p == null:
				continue
			var res := -1
			var ks: Array = flow.state.kicks[side]
			if stamp >= 0.0 and k < ks.size():
				res = 1 if bool(ks[k]) else 0
			var first := side == flow.state.so_first
			_card(ci, g.l if side == 0 else g.r, side, p, teams[side], cols, b, al, res, stamp, active, first and b > 0.6, t)
		# VS between them
		var fs := int(roundf(lerpf(10.0, 26.0, b)))
		var vc: Vector2 = (g.vs as Vector2).round()
		if b > 0.6:
			var pulse := 1.0 + (0.06 * sin(t * 5.0) if active else 0.0)
			BarHit.spikes(ci, vc, 22.0 * b * pulse, 15.0 * b * pulse, 0.85 * al * b)
		BarHit.lettering(ci, vc + Vector2(0, 1), "VS", fs, al, UI.GOLD if b > 0.5 else Color(UI.DIM), BarHit.ORANGE if b > 0.5 else Color("4b5a8a"),
			BarHit.RED if b > 0.5 else Color("2a3560"))

	## One shooter's card: his side's colours, his portrait (the roster's own headshot: Portrait)
	## facing the middle, his number, name and crest; dimmed when small. `res` his kick in this
	## pair (1 in, 0 out, -1 none yet): stamped over the portrait from `stamp` s.
	func _card(ci: CanvasItem, cr: Rect2, side: int, p: PoloPlayer, tm: PoloTeam, cols: Array, b: float, al: float,
			res: int, stamp: float, active: bool, first: bool, t: float) -> void:
		var col: Color = cols[side]
		var left := side == 0
		# the card: its colour deep, a lit top edge, the cap colour round it
		ci.draw_rect(Rect2(cr.position + Vector2(2, 3), cr.size), Color(0, 0, 0, 0.45 * al))
		ci.draw_rect(cr, Color(Color("0b1d5c").lerp(col, 0.35).darkened(0.25), al))
		ci.draw_rect(Rect2(cr.position, Vector2(cr.size.x, 2)), Color(col.lightened(0.2), al))
		# a stripe of the team colour on the outer edge
		var sx := cr.position.x if left else cr.end.x - 3.0
		ci.draw_rect(Rect2(sx, cr.position.y, 3, cr.size.y), Color(col, al))
		# the portrait, facing the middle
		var ph := roundf(lerpf(29.0, 58.0, b))
		var pw := roundf(ph * 26.0 / 29.0)
		var px := cr.position.x + 6.0 if left else cr.end.x - 6.0 - pw
		var pr := Rect2(px, roundf(cr.position.y + (cr.size.y - ph) / 2.0), pw, ph)
		ci.draw_rect(pr.grow(1.0), Color(0, 0, 0, 0.45 * al))
		ci.draw_rect(pr, Color(col.darkened(0.55), al))
		var pc: Array = Portrait.colors_ours(p, tm) if side == 0 else [col, tm.c1]
		ci.draw_texture_rect(Portrait.texture(p, pc[0], pc[1]), pr, false, Color(1, 1, 1, al))
		# the words, beside it
		var tx := pr.end.x + 6.0 if left else cr.position.x + 6.0
		var tw := cr.end.x - 6.0 - tx if left else pr.position.x - 6.0 - tx
		var align := HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT
		if b >= 0.5:
			var lx := tx if left else tx + tw - 20.0
			if al > 0.6:   # (a crest can't fade: gone once the card's mostly faded)
				TeamLogo.draw_in(ci, Rect2(lx, cr.position.y + 7.0, 20, 12), tm)
			UI.text_shadow(ci, Vector2(tx, cr.position.y + 40.0), "#%d" % p.number, 16, Color(UI.GOLD, al), "big", align, tw)
			UI.text_shadow(ci, Vector2(tx, cr.position.y + 54.0), p.short_name(), 8, Color(UI.TEXT, al), "caps", align, tw)
			UI.text(ci, Vector2(tx, cr.position.y + 65.0), Colleges.short_name(tm).to_upper(), 8, Color(UI.DIM, 0.8 * al), "caps", align, tw)
		else:
			UI.text(ci, Vector2(tx, cr.position.y + cr.size.y / 2.0 + 4.0), p.tag(), 8, Color(UI.TEXT, al), "caps", align, tw)
		# small: dimmed, waiting its turn
		if b < 1.0:
			ci.draw_rect(cr, Color(0.02, 0.04, 0.1, 0.42 * (1.0 - b) * al))
		ci.draw_rect(cr, Color(col.lightened(0.15), 0.7 * al), false, 1.0)
		# up now: a pulsing gold edge, and who shoots first
		if active:
			var gl := 0.55 + 0.45 * sin(t * 5.0 + (0.0 if left else 1.4))
			ci.draw_rect(cr.grow(1.0), Color(UI.GOLD, gl), false, 1.0)
			ci.draw_rect(cr.grow(3.0), Color(UI.GOLD, 0.25 * gl), false, 1.0)
		if first:
			var fw := UI.text_width("1ST", 8, "caps") + 6.0
			var fr := Rect2(cr.position.x + 4.0 if left else cr.end.x - 4.0 - fw, cr.position.y - 5.0, fw, 10.0)
			ci.draw_rect(fr, Color(UI.GOLD, al))
			UI.text(ci, fr.position + Vector2(0, 8), "1ST", 8, Color(UI.INK, al), "caps", HORIZONTAL_ALIGNMENT_CENTER, fw)
		# the result
		if res >= 0 and stamp >= 0.0:
			var gc: Color = UI.GOOD if res == 1 else Color("ff3b3b")
			ci.draw_rect(cr, Color(gc, 0.22 * al))
			if stamp < 0.22:
				ci.draw_rect(cr, Color(gc, 0.7 * (1.0 - stamp / 0.22) * al))
				if stamp < 0.08:
					ci.draw_rect(cr.grow(2.0), Color(1, 1, 1, 0.9 * al), false, 2.0)
			var sc := lerpf(1.9, 1.0, _ease(stamp / 0.12)) if stamp < 0.12 else 1.0
			var cell := maxf(1.0, roundf(lerpf(2.0, 4.0, b) * sc))
			_mark(ci, pr.get_center(), res == 1, cell, al * clampf(stamp / 0.04, 0.0, 1.0))
			ci.draw_rect(cr, Color(gc, al), false, 1.0)

	const CHECK := ["........##", ".......###", "......###.", "##...###..", "###.###...", ".#####....", "..###.....", "...#......"]
	const CROSS := ["##....##", "###..###", ".######.", "..####..", "..####..", ".######.", "###..###", "##....##"]

	## A pixel tick (in) or X (missed) of `cell` px squares centred on `c`: an ink edge, then the colour.
	static func _mark(ci: CanvasItem, c: Vector2, ok: bool, cell: float, al: float) -> void:
		var pat: Array = CHECK if ok else CROSS
		var col: Color = UI.GOOD if ok else Color("ff3b3b")
		var hi: Color = col.lightened(0.45)
		var n := (pat[0] as String).length()
		var o := (c - Vector2(n, pat.size()) * cell / 2.0).round()
		for pass_i in 3:
			for y in pat.size():
				var row: String = pat[y]
				for x in n:
					if row[x] != "#":
						continue
					var q := o + Vector2(x, y) * cell
					match pass_i:
						0:
							ci.draw_rect(Rect2(q - Vector2(1, 1), Vector2(cell + 2.0, cell + 2.0)), Color(BarHit.INK, al))
						1:
							ci.draw_rect(Rect2(q, Vector2(cell, cell)), Color(col, al))
						2:
							if y == 0 or (pat[y - 1] as String)[x] != "#":
								ci.draw_rect(Rect2(q, Vector2(cell, 1)), Color(hi, al))

	# --- the card's frame: navy, a gold edge, an inner line, notched corners
	func _frame(ci: CanvasItem, r: Rect2) -> void:
		ci.draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.5))
		ci.draw_rect(r, Hud.CARD)
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x, minf(r.size.y, 30.0))), Color(1, 1, 1, 0.03))
		ci.draw_rect(r, UI.GOLD, false, 1.0)
		ci.draw_rect(r.grow(-3.0), Color(UI.GOLD, 0.28), false, 1.0)
		for cnr in [r.position, Vector2(r.end.x - 2, r.position.y), Vector2(r.position.x, r.end.y - 2), r.end - Vector2(2, 2)]:
			ci.draw_rect(Rect2(cnr, Vector2(2, 2)), Color(0.02, 0.04, 0.1, 0.9))

	# --- the pixel dissolve: dark blocks over everything going out in a scattered order
	static func _wipe(ci: CanvasItem, size: Vector2, u: float) -> void:
		var cs := 12.0
		for y in int(ceilf(size.y / cs)):
			for x in int(ceilf(size.x / cs)):
				var h := fposmod(sin(x * 12.9898 + y * 78.233) * 43758.5453, 1.0)
				if h > u:
					ci.draw_rect(Rect2(x * cs, y * cs, cs, cs), Color(0.02, 0.04, 0.1, 0.95))

	# --- the backdrop: the dark, both sides' colours on a diagonal, their crests, speed lines
	func _backdrop(ci: CanvasItem, size: Vector2, teams: Array, cols: Array, a: float, t: float) -> void:
		ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.04, 0.1, 0.72 * clampf(a / 0.2, 0.0, 1.0)))
		var e := _ease(clampf(a / SLAM, 0.0, 1.0))
		var mid := size.x * 0.5
		var lean := 26.0
		var fade := lerpf(1.0, 0.55, clampf((a - WORD_OUT) / 0.4, 0.0, 1.0))
		for side in 2:
			var off := (1.0 - e) * size.x * 0.62 * (-1.0 if side == 0 else 1.0)
			var base: Color = Color("0b1d5c").lerp(cols[side] as Color, 0.5)
			var pts: PackedVector2Array
			if side == 0:
				pts = PackedVector2Array([Vector2(-4, 0), Vector2(mid + lean, 0), Vector2(mid - lean, size.y), Vector2(-4, size.y)])
			else:
				pts = PackedVector2Array([Vector2(mid + lean, 0), Vector2(size.x + 4, 0), Vector2(size.x + 4, size.y), Vector2(mid - lean, size.y)])
			for i in pts.size():
				pts[i] = (pts[i] + Vector2(off, 0)).round()
			ci.draw_colored_polygon(pts, Color(base, 0.78 * fade))
			for j in 4:
				var y := roundf(size.y * (0.18 + 0.2 * j))
				var x0 := off + (0.0 if side == 0 else mid)
				ci.draw_rect(Rect2(roundf(x0), y, mid, 1), Color(cols[side], 0.12 * fade))
			var tex := TeamLogo.art(teams[side], TeamLogo.ART_BOXES["40"])
			if tex != null:
				var ts := Vector2(tex.get_width(), tex.get_height()) * 2.0
				var c := Vector2(size.x * (0.22 if side == 0 else 0.78) + off, size.y * 0.5)
				ci.draw_texture_rect(tex, Rect2((c - ts / 2.0).round(), ts), false, Color(1, 1, 1, 0.3 * fade))
			for j in 9:
				var y := roundf(size.y * fmod(0.07 + j * 0.113 + side * 0.05, 1.0))
				var ln := 18.0 + 10.0 * (j % 3)
				var run := fmod(t * (140.0 + 30.0 * (j % 4)) + j * 53.0, mid + 40.0)
				var x := (run - 20.0) if side == 0 else (size.x - run + 20.0 - ln)
				ci.draw_rect(Rect2(roundf(x + off), y, ln, 1), Color(1, 1, 1, 0.08 * fade))
		if a >= SLAM:
			var glow := 1.0 - clampf((a - SLAM) / 0.5, 0.0, 1.0)
			var ca := Color(UI.GOLD, (0.35 + 0.65 * glow) * fade)
			var top := Vector2(mid + lean, 0)
			var bot := Vector2(mid - lean, size.y)
			var steps := int(size.y / 2.0)
			for i in steps:
				var p := top.lerp(bot, float(i) / steps).round()
				ci.draw_rect(Rect2(p.x - (1 if glow > 0.3 else 0), p.y, 2 + (2 if glow > 0.3 else 0), 2), ca)

	# --- START SHOOTOUT / CONTINUE (or, while the card's still moving, TAP TO SKIP)
	func _button(ci: CanvasItem, r: Rect2, can_edit: bool, a: float, t: float) -> void:
		start_rect = Rect2()
		if not can_edit:
			return
		var by := r.position.y + BTN_Y
		var bw := 136.0
		var br := Rect2(roundf(r.get_center().x - bw / 2.0), by, bw, 20.0)
		var pop := a - (done_at() - 0.12)
		if pop < 0.0:
			UI.text(ci, Vector2(r.position.x, by + 13.0), "TAP TO SKIP", 8, Color(UI.DIM, 0.55 + 0.25 * sin(t * 5.0)), "caps", HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			return
		var sc: float = lerpf(0.4, 1.0, _ease(clampf(pop / 0.12, 0.0, 1.0))) if pop < 0.12 else 1.0 + 0.05 * clampf(1.0 - (pop - 0.12) / 0.1, 0.0, 1.0)
		var dr := Rect2(br.get_center() - br.size * sc / 2.0, br.size * sc).abs()
		dr.position = dr.position.round()
		dr.size = dr.size.round()
		var glow := 0.5 + 0.5 * sin(t * 4.0)
		ci.draw_rect(dr.grow(2.0 + glow), Color(UI.GOLD, 0.12 + 0.12 * glow))
		ci.draw_rect(Rect2(dr.position + Vector2(0, 2), dr.size), UI.SHADOW)
		ci.draw_rect(dr, UI.GOLD)
		ci.draw_rect(Rect2(dr.position, Vector2(dr.size.x, 2)), UI.GOLD.lightened(0.45))
		ci.draw_rect(Rect2(dr.position.x, dr.end.y - 2.0, dr.size.x, 2), UI.GOLD.darkened(0.2))
		if sc >= 0.95:
			UI.text(ci, dr.position + Vector2(0, 14), "START SHOOTOUT" if rnd == 0 else "CONTINUE", 8, UI.INK, "caps", HORIZONTAL_ALIGNMENT_CENTER, dr.size.x)
		start_rect = br

	static func _ease(x: float) -> float:
		return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)
