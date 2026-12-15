class_name ChallengeArt
extends RefCounted
## A coaching challenge drawn as a game, not a sentence: the goal's bar waiting to fill (one
## segment per goal) and what's riding on it as chips (an up arrow a
## hit, a down arrow a miss, a dot the even outcome; HOT star progress as the burning star
## itself). The pregame card (MatchupScreen) and the choice cards (CoachEventScreen) draw these.

const UP := Color("5ee36a")
const DOWN := Color("ff5a5a")
const EVEN := Color("5cc8ff")
const TROUGH := Color("081650")
const ROW_H := 11.0   # a chip row's height

## The goal's bar from x at y (top), w wide, 8 tall: `n` segments (one long one past 16),
## empty (or `have` of them filled: green once it's reached). Returns the width drawn.
static func bar(ci: CanvasItem, x: float, y: float, w: float, n: int, have: int = 0) -> float:
	var r := Rect2(x + 1, y + 1, w - 2, 8)
	ci.draw_rect(r.grow(1), UI.BORDER)
	ci.draw_rect(r, TROUGH)
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), Color("040d2a"))   # (a sunken trough)
	if have > 0:
		var fw := floorf(r.size.x * clampf(float(have) / maxf(1.0, float(n)), 0.0, 1.0))
		ci.draw_rect(Rect2(r.position, Vector2(fw, r.size.y)), UP if have >= n else UI.GOLD)
		ci.draw_rect(Rect2(r.position, Vector2(fw, 2)), Color(1, 1, 1, 0.3))
	var segs := n if n <= 16 else 1
	for i in range(1, segs):
		var sx := roundf(r.position.x + r.size.x * i / segs)
		ci.draw_rect(Rect2(sx, r.position.y, 1, r.size.y), UI.BORDER.darkened(0.3))
	return w

## "0 / 8 SAVES": the bar's count, `stat` CoachEvents' ("g", "ga", "sv", "stbl"; "" a win).
static func count_text(stat: String, n: int) -> String:
	return "0 / %d %s" % [n, String(ChallengeShow.UNITS.get(stat, ["", "WIN"])[1])]

## One chip at x, centred on y_mid: the arrow (`kind` "up", "down"; "even" a dot), its words
## (a {coin} drawn as the coin), and `hot` the burning HOT star after a + or -. Returns its width.
static func chip(ci: CanvasItem, x: float, y_mid: float, text: String, kind: String, hot: bool = false) -> float:
	var col := color_of(kind)
	var y := y_mid
	match kind:
		"up": ci.draw_colored_polygon(PackedVector2Array([Vector2(x, y + 3), Vector2(x + 7, y + 3), Vector2(x + 3.5, y - 3)]), col)
		"down": ci.draw_colored_polygon(PackedVector2Array([Vector2(x, y - 3), Vector2(x + 7, y - 3), Vector2(x + 3.5, y + 3)]), col)
		_: ci.draw_rect(Rect2(x + 2, y - 2, 4, 4), col)
	var rx := x + 11
	if text != "":
		rx += words(ci, rx, y, text, col)
	if hot:
		rx += 6.0 if text != "" else 0.0
		var sign := "-" if kind == "down" else "+"
		Deck.text(ci, rx, y, sign, 8, col)
		rx += Deck.text_w(sign, 8, "caps") + 3.0
		Deck.star_bar(ci, rx, roundf(y - 4.5), 0.0, 0.0, 1)   # (the single HOT fire star)
		rx += Deck.star_bar_w(Deck.STAR_SHAPE, 1)
	return rx - x

## Caps words at x, centred on y_mid, with the pictures in place of their words: "HOT STAR" the
## burning HOT star, a {coin} the coin ("+10% HOT STAR PROGRESS" -> "+10% * PROGRESS"). Returns
## the width drawn.
static func words(ci: CanvasItem, x: float, y_mid: float, text: String, col: Color) -> float:
	var at := x
	var parts := text.split("HOT STAR")
	for i in parts.size():
		var s := String(parts[i]).strip_edges()
		if s != "":
			at += CreditCoin.draw_text(ci, at, y_mid, s, 8, col, "caps", 8)
		if i < parts.size() - 1:
			at += 4.0 if s != "" else 0.0
			Deck.star_bar(ci, at, roundf(y_mid - 4.5), 0.0, 0.0, 1)   # (the single HOT fire star)
			at += Deck.star_bar_w(Deck.STAR_SHAPE, 1) + 4.0
	return at - x

## How wide words() draws `text`.
static func words_w(text: String) -> float:
	var w := 0.0
	var parts := text.split("HOT STAR")
	for i in parts.size():
		var s := String(parts[i]).strip_edges()
		if s != "":
			w += CreditCoin.text_w(s, 8, "caps", 8)
		if i < parts.size() - 1:
			w += (4.0 if s != "" else 0.0) + Deck.star_bar_w(Deck.STAR_SHAPE, 1) + 4.0
	return w

## A pending challenge's goal in a few words ("STEVENS 3 G+A", "WIN + ...", "WIN THE GAME");
## `who` the short name of the player it's on ("" for the team).
static func goal_text(e: Dictionary, who: String) -> String:
	var k := String(e.get("k", ""))
	var stat := String(e.get("stat", ""))
	if stat != "":
		var g := "%s %d %s" % [who, int(e.get("n", 1)), String(ChallengeShow.UNITS.get(stat, ["", ""])[1])]
		if String(e.get("need", "")) == "win" or k == "result":
			return "WIN + " + g
		if k == "learn":
			return "LOSE + " + g
		return g
	if e.has("pp"):
		return String(e.get("label", "WIN THE GAME"))   # (a decision made now: its own words, "WIN WITHOUT X")
	match k:
		"susp": return "%s STARTS" % who
		"pmw": return "WIN WITH %s" % who
	return "WIN THE GAME"

const LIVE_W := 264   # the pause menu's challenge card: the popup's column
const LIVE_H := 28

## THE PAUSE MENU'S CHALLENGE (a career match): each coaching challenge riding on this game, where
## it stands right now: [face] TITLE / GOAL | count and a bar filling as he gets there (a win-only
## one: the score as it stands). null when nothing's riding on it. Only reports: the challenge
## settles at the final whistle, as ever (CoachEvents.award_game).
static func live_card(c: Career, st: MatchState) -> Control:
	if c == null or st == null:
		return null
	var list: Array = c.coach_pending.filter(func(e): return String(e.get("k", "")) != "susp" or e.has("pp"))
	if list.is_empty():
		return null
	var v := UI.vbox(2)
	v.name = "PauseChallenges"
	for e in list:
		v.add_child(UI.canvas(LIVE_W, LIVE_H, func(ci): _live_row(ci, c, st, e)))
	return v

static func _live_row(ci: CanvasItem, c: Career, st: MatchState, e: Dictionary) -> void:
	var t := c.team()
	var k := String(e.get("k", ""))
	var p := t.find_id(int(e.get("pid", -1))) if k != "team" and k != "invest" else null
	ci.draw_rect(Rect2(0, 0, LIVE_W, LIVE_H), Deck.NAVY)
	ci.draw_rect(Rect2(0, 0, LIVE_W, LIVE_H), UI.GOLD, false, 1.0)
	var box := Rect2(4, 4, LIVE_H - 8, LIVE_H - 8)
	ci.draw_rect(box.grow(1), UI.GOLD)
	ci.draw_rect(box, TROUGH)
	if p != null:
		var col: Array = Portrait.colors_ours(p, t)
		ci.draw_texture_rect(Portrait.texture_zoomed(p, col[0], col[1], Vector2i(box.size)), box, false)
	else:
		TeamLogo.draw_in(ci, box.grow(-1), t)
	var x := box.end.x + 6
	var bw := 84.0
	var bx := LIVE_W - bw - 6
	var tw := bx - x - 6
	var title := String(e.get("title", "COACHING CHALLENGE")).to_upper()
	if bool(e.get("special", false)):
		title = "SPECIAL: " + title
	Deck.text(ci, x, 8, Deck.fit(title, tw, 8, "caps"), 8, UI.ACCENT)
	var who := p.short_name().to_upper() if p != null else ""
	Deck.text(ci, x, 20, Deck.fit(goal_text(e, who), tw, 8, "caps"), 8, UI.GOLD)
	# where it stands: his count against the target, or (a win-only one) the score
	var pr := CoachEvents.live_progress(st, t, e)
	if not pr.is_empty():
		# ONE bar, one count (a combined total: his two numbers added)
		var have := int(pr.have)
		var n := int(pr.n)
		var unit := String(ChallengeShow.UNITS.get(String(e.stat), ["", ""])[1])
		Deck.text(ci, bx, 8, "%d / %d %s" % [have, n, unit], 8, UP if have >= n else UI.TEXT, "caps", 0, bw)
		bar(ci, bx - 1, 14, bw, n, have)
	elif String(e.get("need", "")) in ["margin", "hold"]:
		# a team result past just winning: where it stands against its number
		var d0 := int(st.score[0]) - int(st.score[1])
		var gn := int(e.get("gn", 0))
		var ok := d0 >= gn if String(e.need) == "margin" else int(st.score[1]) <= gn
		var txt := ("BY %d (NEED %d)" % [d0, gn]) if String(e.need) == "margin" else ("ALLOWED %d (MAX %d)" % [int(st.score[1]), gn])
		Deck.text(ci, bx, 8, txt, 8, UP if ok else UI.TEXT, "caps", 0, bw)
		bar(ci, bx - 1, 14, bw, 1, 1 if ok else 0)
	else:
		var d := int(st.score[0]) - int(st.score[1])
		var words := "LEADING" if d > 0 else ("TIED" if d == 0 else "TRAILING")
		Deck.text(ci, bx, 8, "%s %d-%d" % [words, int(st.score[0]), int(st.score[1])], 8, UP if d > 0 else (UI.TEXT if d == 0 else DOWN), "caps", 0, bw)
		bar(ci, bx - 1, 14, bw, 1, 1 if d > 0 else 0)

static func color_of(kind: String) -> Color:
	match kind:
		"up": return UP
		"down": return DOWN
	return EVEN
