extends BaseScreen
## A COACHING EVENT (CoachEvents), on its own screen after PLAYER DEVELOPMENT (the postgame bulletin board), filling the page:
##   THE STORY      his own portrait (Portrait: skin, cap, face, as everywhere) or, for a team
##                  event, the school's logo; the headline, who it's about, 3-5 sentences told
##                  from the game's own numbers, and what the game recorded for him
##   THE DECISION   two big panels: each answer, what it means, and every reward (yellow) and
##                  setback (red) it carries, now and riding on the next game; one you can't
##                  afford (or that can't legally happen) can't be picked, and says why
##   THE BOTTOM     what's already riding on your next game, and CONFIRM
## Tap one, then CONFIRM: it's applied, the event cleared and the game saved at once, so it can
## never pay twice (a reload before answering shows the same event again, from
## Career.pending_event). CONTINUE goes back to the season.
## DEVELOPER MODE (coach_lab): PREVIEW shows an event on a copy of the career (or a labelled mock
## one) and applies nothing (pick either answer to look at it; CLOSE PREVIEW); a TRIGGERED event
## (ev.dev) is real, marked as changing the save, and answering it doesn't end a postgame.
## CHALLENGE RESULTS FIRST: a statistical challenge settled by the game (CoachEvents.is_stat_result)
## plays its CHALLENGE RESULT popup (ChallengeShow) over everything, one at a time, each saved as
## shown when it's closed; then the others' panels.
## RESULTS FIRST: anything the game just played settled (Career.coach_results not yet shown) comes
## before the new event, each on its own panel (PROVE ME WRONG with its own drama: HE PROVED YOU
## RIGHT! / THE GAMBLE BACKFIRED), its numbers from what was really applied. Shown once.

const PORTRAIT := Vector2i(64, 72)
const RED := Color("ff5a5a")

var ev: Dictionary = {}
var sc: Dictionary = {}
var pick := -1
var result: Array = []
var answered := false
var results: Array = []        # settled consequences to show first (then the event, if any)
var pops: Array = []           # ...the statistical challenges among them: their CHALLENGE RESULT popup (ChallengeShow) first
var from_review := true        # reached from the postgame (else the hub, after a reload)
var preview := false           # Developer Mode's PREVIEW: nothing is ever applied
var mock := false              # ...on made-up data
var pv_career: Career = null
var pv_ev: Dictionary = {}
var back_to := ""              # Developer Mode: the lab to go back to
var tour := -1                 # Developer Mode's PREVIEW ALL: this stop of coach_lab.screen_tour() (-1: not touring)
const LAB_PATH := "res://src/ui/screens/coach_lab.gd"

func setup(params: Dictionary) -> void:
	from_review = bool(params.get("review", true))
	back_to = String(params.get("back_to", ""))
	if params.has("preview") and bool(Game.settings.get("dev_mode", false)):
		preview = true
		pv_ev = params.preview
		pv_career = params.get("career")
		mock = bool(params.get("mock", false))
		tour = int(params.get("tour", -1))

func _ready() -> void:
	if preview:
		build("COACHING EVENT", true, false)
		c = pv_career
		ev = pv_ev
		sc = CoachEvents.scenario(String(ev.get("id", "")))
		_render()
		return
	c = Game.career
	if c == null:
		Game.goto("title")
		return
	results = CoachEvents.unshown(c)
	ev = c.pending_event
	sc = CoachEvents.scenario(String(ev.get("id", ""))) if not ev.is_empty() else {}
	if sc.is_empty() and not ev.is_empty():
		c.pending_event = {}   # (a scenario that no longer exists: nothing to ask)
		ev = {}
	pops = results.filter(func(r): return CoachEvents.is_stat_result(r))
	results = results.filter(func(r): return not CoachEvents.is_stat_result(r))
	if results.is_empty() and ev.is_empty() and pops.is_empty():
		_finish()
		return
	build("COACHING EVENT", false, true)
	_render()
	Sfx.music("menu")
	if not pops.is_empty():
		var show := ChallengeShow.play(self, c, pops, _after_pops)
		show.dismissed.connect(func(r: Dictionary):
			r["shown"] = true   # (one at a time, saved as it's closed: never shown twice, resumed if the app closes)
			Game.save_career())

func on_back() -> void:
	if preview:
		_close_preview()
		return
	if answered or (ev.is_empty() and not results.is_empty()):
		_leave()

func _clear() -> void:
	for ch in body.get_children():
		ch.queue_free()

func _render() -> void:
	_clear()
	var page := UI.vbox(4)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc_box := UI.scroll(page)
	sc_box.name = "Page"
	sc_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(sc_box)
	if preview or bool(ev.get("dev", false)):
		page.add_child(_dev_banner())
	if not results.is_empty():
		_render_results(page)
	elif ev.is_empty():
		pass   # (only challenge results, shown by their popup)
	elif not answered:
		_render_event(page)
	else:
		_render_answer(page)

# ------------------------------------------------------------------ the event
func _render_event(page: VBoxContainer) -> void:
	page.add_child(_story_panel())
	var row := UI.hbox(6)
	row.name = "Choices"
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL   # (the cards take the page's spare height: their stakes fill them)
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(row)
	var chs: Array = CoachEvents.choices_for(ev)
	for i in chs.size():
		row.add_child(_choice(i, chs[i]))
	var bottom := UI.hbox(6)
	bottom.name = "Bottom"
	page.add_child(bottom)
	bottom.add_child(_active_box())
	if preview and tour >= 0:
		bottom.add_child(_tour_bar())
		return
	if preview:
		var cl := Deck.button("CLOSE PREVIEW", _close_preview, "primary", 150, 26)
		cl.name = "ClosePreview"
		cl.add_theme_font_override("font", UI.font_big)
		cl.add_theme_font_size_override("font_size", 16)
		cl.size_flags_vertical = Control.SIZE_SHRINK_END
		bottom.add_child(cl)
		return
	var ok := Deck.button("CONFIRM  >", _confirm, "primary" if pick >= 0 else "ghost", 150, 26)
	ok.name = "Confirm"
	ok.add_theme_font_override("font", UI.font_big)
	ok.add_theme_font_size_override("font_size", 16)
	ok.disabled = pick < 0
	ok.size_flags_vertical = Control.SIZE_SHRINK_END
	bottom.add_child(ok)

## Developer Mode's mark: a PREVIEW changes nothing; a TRIGGERED event changes the save.
func _dev_banner() -> Control:
	var t := "DEVELOPER PREVIEW - NOTHING IS APPLIED" + ("  |  MOCK DATA, NOT YOUR TEAM" if mock else "")
	if not preview:
		t = "DEVELOPER TRIGGER - THIS DECISION CHANGES YOUR SAVE"
	var l := UI.label(t, 8, UI.GOLD if preview else RED, "caps")
	l.name = "DevBanner"
	return l

## PREVIEW ALL's controls: < PREV, where you are (3 / 16), NEXT >, and CLOSE back to the lab.
func _tour_bar() -> Control:
	var h := UI.hbox(4)
	h.name = "Tour"
	h.size_flags_vertical = Control.SIZE_SHRINK_END
	var n: int = load(LAB_PATH).screen_tour().size()
	var pv := Deck.button("<  PREV", func(): _tour_step(-1), "ghost", 64, 26)
	pv.name = "TourPrev"
	h.add_child(pv)
	var at := UI.label("%d / %d" % [tour + 1, n], 8, UI.GOLD, "caps")
	at.name = "TourAt"
	at.custom_minimum_size = Vector2(40, 0)
	at.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	at.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(at)
	var nx := Deck.button("NEXT  >", func(): _tour_step(1), "primary", 64, 26)
	nx.name = "TourNext"
	h.add_child(nx)
	var cl := Deck.button("CLOSE", _close_preview, "ghost", 48, 26)
	cl.name = "ClosePreview"
	h.add_child(cl)
	return h

## The tour's next (or previous) screen, in place (wrapping round; no history to step back through).
func _tour_step(d: int) -> void:
	var p: Dictionary = load(LAB_PATH).tour_params(tour + d)
	tour = int(p.tour)
	pv_ev = p.preview
	pv_career = p.career
	mock = bool(p.mock)
	c = pv_career
	ev = pv_ev
	sc = CoachEvents.scenario(String(ev.get("id", "")))
	pick = -1
	Sfx.play("click")
	_render()

func _unhandled_input(e: InputEvent) -> void:
	if tour < 0 or not e.is_pressed() or e.is_echo():
		return
	if e.is_action("ui_left"):
		_tour_step(-1)
		get_viewport().set_input_as_handled()
	elif e.is_action("ui_right"):
		_tour_step(1)
		get_viewport().set_input_as_handled()

func _close_preview() -> void:
	Sfx.play("back")
	Game.back(back_to if back_to != "" else "settings")

## The story: the portrait (or logo) on the left; headline, who, the story and his record on the right.
func _story_panel() -> Control:
	var h := UI.hbox(8)
	h.add_child(_face(int(ev.get("pid", 0)), String(sc.get("subject", "player")) == "team"))
	var v := UI.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var head := UI.label(String(sc.headline), 16, UI.GOLD, "big")
	head.name = "Headline"
	v.add_child(head)
	if CoachEvents.is_special(ev):
		v.add_child(special_tag())
	var who := _who()
	if who != "":
		v.add_child(UI.label(who, 8, UI.ACCENT, "caps"))
	var d := para(fill(_story()), UI.TEXT, 360)
	d.name = "Description"
	v.add_child(d)
	var rec := _record_line()
	if rec != "":
		var r := UI.label(rec, 8, UI.ACCENT, "caps")
		r.name = "Recorded"
		r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(r)
	var p := navy_panel(h)
	p.name = "Story"
	return p

## The rare special variant's small gold mark: SPECIAL CHALLENGE - 3X GAME XP.
static func special_tag() -> Control:
	var l := UI.label("SPECIAL CHALLENGE - 3X GAME XP", 8, UI.GOLD, "caps")
	l.name = "Special"
	return l

func _story() -> String:
	if CoachEvents.is_special(ev) and sc.has("special_story"):
		return String(sc.special_story)
	var stories: Array = sc.get("stories", [""])
	return String(stories[clampi(int(ev.get("story", 0)), 0, stories.size() - 1)])

## His portrait, big, in a frame (the real one: Portrait); a team event's logo instead.
func _face(pid: int, team: bool) -> Control:
	var p := c.team().find_id(pid)
	var cv := UI.canvas(PORTRAIT.x, PORTRAIT.y, func(ci: Control):
		var r := Rect2(Vector2.ZERO, Vector2(PORTRAIT))
		ci.draw_rect(r, Color("0b1d5c"))
		if team or p == null:
			var tex := TeamLogo.art_within(c.team(), Vector2i(PORTRAIT.x - 8, PORTRAIT.y - 8))
			if tex != null:
				var sz := tex.get_size()
				ci.draw_texture_rect(tex, Rect2(((Vector2(PORTRAIT) - sz) * 0.5).floor(), sz), false)
		else:
			ci.draw_rect(Rect2(1, PORTRAIT.y - 18, PORTRAIT.x - 2, 17), Color(UI.WATER, 0.9))
			Portrait.draw_ours(ci, Vector2(PORTRAIT.x * 0.5, PORTRAIT.y - 1), p, c.team(), 2)
		ci.draw_rect(r, UI.BORDER, false, 1.0))
	cv.name = "Logo" if team or p == null else "Portrait"
	cv.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cv.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if p != null and not team:
		cv.set_meta("pid", p.id)
	return cv

## One answer, big: its name, what it means, every reward (yellow) and setback (red) it carries.
func _choice(i: int, ch: Dictionary) -> Control:
	var why := CoachEvents.blocked(c, ev, i)
	var box := UI.vbox(1)
	var special := i == 1 and CoachEvents.is_special(ev)
	var lab := UI.label(String(ch.label), 16, UI.GOLD if pick == i or special else UI.TEXT, "big")
	box.add_child(lab)
	if special:
		box.add_child(special_tag())
	box.add_child(UI.spacer(0, 2))
	box.add_child(_stakes_art(CoachEvents.stakes_art(c, ev, i)))
	if why != "":
		var w := para(why, RED, 200)
		w.name = "Blocked"
		box.add_child(w)
	var b := row_button(box, func():
		if why != "":
			Sfx.play("error")
			return
		pick = i
		_render(), pick == i, 92)
	b.name = "Choice%d" % i
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.set_meta("blocked", why)
	# the choices are cards: navy with the panel bevel; the picked one a 2 px gold edge on a warmer
	# fill (opaque: the red lines stay readable); hovered, a brighter edge; pressed, sunk
	if pick == i:
		var sel := UI.chunky(Deck.NAVY.lerp(UI.GOLD, 0.12), UI.GOLD, false, false, 4, 3, UI.BEVEL_DOUBLE)
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			b.add_theme_stylebox_override(st, sel)
	else:
		var edge := Color(UI.GOLD, 0.7) if special else UI.BORDER
		if why != "":
			edge = Color(UI.BORDER, 0.3)
		b.add_theme_stylebox_override("normal", UI.chunky(Deck.NAVY, edge, false, false, 4, 3, UI.BEVEL_SOFT))
		if why == "":
			b.add_theme_stylebox_override("hover", UI.chunky(Deck.ROW_HOVER, UI.hover_edge(edge) if not special else UI.GOLD, false, false, 4, 3, UI.BEVEL_SOFT))
			for st in ["pressed", "hover_pressed"]:
				b.add_theme_stylebox_override(st, UI.chunky(Deck.NAVY.darkened(0.15), UI.GOLD, false, false, 4, 3, UI.BEVEL_SUNK))
	if why != "":
		b.modulate = Color(1, 1, 1, 0.6)
	return b

const ART_W := 200
const HEAD_H := 28.0   # the top slot: the target and its bar, or GUARANTEED
const FAIL_H := 10.0   # a split card's IF FAIL line
const STRIP_MIN := 12.0  # a strip's pitch: never tighter than this...
const STRIP_MAX := 24.0  # ...and spread to fill the card up to this

## A choice's stakes as a picture (CoachEvents.stakes_art, ChallengeArt's chips), the same shape on
## both cards so they line up: the top slot holds the target in the big font with its empty bar
## and count (a challenge) or GUARANTEED (an answer that pays at once); under it every reward
## (green), setback (red), middle outcome (blue) or note is a full-width tinted strip, the strips
## spread down the card to fill it. A challenge whose setbacks are all what missing it costs
## (stakes_art's split) reads as two outcomes: IF BANKS 3 G+A (IF YOU WIN...) over the rewards,
## then IF FAIL (IF YOU LOSE) over the rest.
func _stakes_art(a: Dictionary) -> Control:
	var goal := String(a.goal)
	var rows: Array = a.rows
	var split := bool(a.get("split", false))
	var fail_at := -1   # the strip IF FAIL goes over
	if split:
		var ordered: Array = rows.filter(func(r): return String(r[1]) == "note")
		ordered.append_array(rows.filter(func(r): return String(r[1]) == "up"))
		fail_at = ordered.size()
		ordered.append_array(rows.filter(func(r): return not String(r[1]) in ["note", "up"]))
		rows = ordered
		if fail_at >= rows.size():
			fail_at = -1
	var head := goal
	var fail_text := "IF FAIL"
	if split:
		var you := goal.begins_with("WIN") or goal.begins_with("LOSE")
		head = ("IF YOU %s" if you else "IF %s") % goal
		if String(a.stat) == "":
			fail_text = "IF YOU LOSE"   # (the target is the win itself)
	var extra := FAIL_H if fail_at >= 0 else 0.0
	var cv := UI.canvas(ART_W, int(HEAD_H + extra + rows.size() * STRIP_MIN), func(ci: Control):
		var w := ci.size.x
		if goal != "":
			if Deck.text_w(head, 16, "big") <= w:
				Deck.text(ci, 0, 7, head, 16, UI.GOLD, "big")
			else:
				Deck.text(ci, 0, 7, Deck.fit(head, w, 8, "caps"), 8, UI.GOLD)
			ChallengeArt.bar(ci, 0, 15, 132, int(a.n))
			Deck.text(ci, 140, 20, ChallengeArt.count_text(String(a.stat), int(a.n)), 8, UI.DIM)
		else:
			Deck.text(ci, 0, 7, "GUARANTEED", 16, ChallengeArt.UP, "big")
			Deck.text(ci, 0, 20, "APPLIED RIGHT AWAY", 8, UI.DIM)
		if rows.is_empty():
			return
		var pitch := floorf(clampf((ci.size.y - HEAD_H - extra) / rows.size(), STRIP_MIN, STRIP_MAX))
		var y := HEAD_H
		for j in rows.size():
			if j == fail_at:
				Deck.text(ci, 0, y + 4, fail_text, 8, ChallengeArt.DOWN)
				y += FAIL_H
			var r: Array = rows[j]
			var kind := String(r[1])
			var h := pitch - 2.0
			var col := UI.DIM if kind == "note" else ChallengeArt.color_of(kind)
			ci.draw_rect(Rect2(0, y, w, h), Color(col, 0.05 if kind == "note" else 0.14))
			ci.draw_rect(Rect2(0, y, 2, h), Color(col, 0.35 if kind == "note" else 1.0))
			var mid := y + floorf(h * 0.5)
			if kind == "note":
				Deck.text(ci, 8, mid, String(r[0]), 8, UI.DIM)
			else:
				ChallengeArt.chip(ci, 7, mid, String(r[0]), kind, bool(r[2]))
			y += pitch)
	cv.name = "Stakes"
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return cv

## A line of the event's caps text, its Polo Points drawn as the coin ("-15{coin}: ..."; an older
## save's "-15 PP" too). Wrapped at `w` when given; a plain caps Label when there's no amount.
func caps_line(t: String, col: Color, w: int = 0) -> Control:
	t = coins(t)
	if CreditCoin.has_tag(t):
		var rl := CreditCoin.rich(t, 8, col, "caps", float(w))
		rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return rl
	if w <= 0:
		return UI.label(t, 8, col, "caps")
	var l := para(t, col, w)
	l.add_theme_font_override("font", UI.font_caps)
	return l

static var _PP := RegEx.create_from_string("(\\d) ?PP\\b")

## "15 PP" -> "15{coin}" (text written before amounts carried the coin).
static func coins(t: String) -> String:
	return _PP.sub(t, "$1" + CreditCoin.TAG, true)

func _kind_col(k: String) -> Color:
	match k:
		"good": return UI.GOLD
		"bad": return RED
	return UI.ACCENT

## What's already riding on your next game (CoachEvents' pending consequences), or the event's
## own reminder that nothing is.
func _active_box() -> Control:
	var v := UI.vbox(0)
	v.name = "Active"
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UI.label("ACTIVE COACHING CHALLENGES", 8, UI.GOLD, "caps"))
	var lines := pending_lines(c)
	if lines.is_empty():
		v.add_child(UI.label("NONE YET: PICK AN ANSWER, THEN CONFIRM", 8, UI.DIM, "caps"))
	for ln in lines:
		var l := caps_line(String(ln), UI.ACCENT)
		if l is Label:
			l.clip_text = true
		v.add_child(l)
	return v

## The pending consequences, one line each: "HEGEDUS 3 GOALS + ASSISTS - 2X GAME XP".
static func pending_lines(car: Career) -> Array:
	var out: Array = []
	for e in car.coach_pending:
		out.append("%s - %s" % [String(e.label), String(e.reward)])
	for p in car.team().roster:
		if p.is_suspended():
			out.append("%s SUSPENDED - %d GAME%s" % [p.short_name().to_upper(), p.susp, "" if p.susp == 1 else "S"])
	return out

func _who() -> String:
	var p := c.team().find_id(int(ev.get("pid", 0)))
	if p == null or String(sc.get("subject", "player")) == "team":
		var lead := "" if p == null else "  -  LEADER %s" % p.short_name().to_upper()
		return Colleges.display_name(c.team().name).to_upper() + lead
	return "#%d %s  |  %s  |  %s" % [p.number, p.short_name().to_upper(), Deck.pos_tag(p), ["", "FRESHMAN", "SOPHOMORE", "JUNIOR", "SENIOR"][clampi(p.year, 0, 4)]]

## What the game recorded for him (never anything it didn't): "THE GAME: 2 GOALS AND 4 ASSISTS".
func _record_line() -> String:
	var v: Dictionary = ev.get("vars", {})
	if String(ev.id) == "practice_discipline":
		return "A PRACTICE-WEEK MATTER: NOTHING HAPPENED IN A GAME"
	if v.has("line") and String(sc.get("subject", "player")) == "player":
		return "LAST GAME: %s" % String(v.line).to_upper()
	return ""

## The scenario's words with this game's numbers in them ({name}, {saves}...).
func fill(t: String) -> String:
	t = Loc.t(t)   # (the player's LANGUAGE: the scenario's words first, then its names and numbers)
	for k in ev.get("vars", {}):
		t = t.replace("{%s}" % k, Loc.t(str(ev.vars[k])))
	return t

func _confirm() -> void:
	if preview or answered or pick < 0 or CoachEvents.blocked(c, ev, pick) != "":
		return
	answered = true
	var p := c.team().find_id(int(ev.get("pid", -1)))
	var before := {"wallet": c.wallet(), "xp": CoachEvents.xp_sum(c.team()), "susp": p.susp if p != null else 0}
	result = CoachEvents.apply(c, ev, pick)
	if result.is_empty():
		result = [["DONE.", "info"]]
	CoachEvents.note_decision(c, ev, pick, result, before)
	if bool(ev.get("dev", false)):
		c.pending_event = {}   # (a developer's event: answered once, saved now; no postgame to close)
	else:
		c.close_postgame()   # (clears the event: answered once, saved now)
	Game.save_career()
	Sfx.play("confirm")
	_render()

# ------------------------------------------------------------------ the answer
func _render_answer(page: VBoxContainer) -> void:
	page.add_child(_story_panel())
	var v := UI.vbox(2)
	v.name = "Result"
	var ch: Dictionary = CoachEvents.choices_for(ev)[pick]
	v.add_child(UI.label("YOUR DECISION: %s" % String(ch.label), 16, UI.GOLD, "big"))
	for ln in result:
		if String(ln[0]) == "":
			continue
		v.add_child(caps_line(String(ln[0]).to_upper(), _kind_col(String(ln[1])), 440))
	page.add_child(navy_panel(v))
	page.add_child(_continue_row())

func _continue_row() -> Control:
	var bottom := UI.hbox(4)
	bottom.alignment = BoxContainer.ALIGNMENT_END
	var cont := Deck.button("CONTINUE  >", _leave, "primary", 150, 26)
	cont.name = "Continue"
	cont.add_theme_font_override("font", UI.font_big)
	cont.add_theme_font_size_override("font_size", 16)
	bottom.add_child(cont)
	return bottom

# ------------------------------------------------------------------ the results first
func _render_results(page: VBoxContainer) -> void:
	for r in results:
		page.add_child(_result_panel(r))
	page.add_child(_continue_row())

## One settled consequence: its verdict (PROVE ME WRONG's in its own words), whose it was, what
## the game decided, and exactly what was applied.
func _result_panel(r: Dictionary) -> Control:
	var ok: bool = r.outcome == "ok"
	var void_ := String(r.outcome) == "void"
	var head := ""
	var col := UI.GOLD if ok else RED
	var quote := ""
	var name := CoachEvents._name(c, int(r.pid))
	match String(r.k):
		"pmw":
			head = "HE PROVED YOU RIGHT!" if ok else ("PROVE ME WRONG: VOID" if void_ else "THE GAMBLE BACKFIRED")
			quote = ("%s answered the challenge and helped the team secure a victory." % name) if ok else \
				("" if void_ else "Giving %s the start did not produce the result the team needed." % name)
		"chal", "learn":
			head = ("SPECIAL CHALLENGE COMPLETE!" if bool(r.get("special", false)) else "COACHING CHALLENGE COMPLETE") if ok else "CHALLENGE FAILED"
		"result":
			head = ("LEGENDARY!" if bool(r.get("special", false)) else "%s: BONUS EARNED" % String(r.title)) if ok else "%s: NO BONUS" % String(r.title)
		"team":
			head = "THE TEAM BACKED IT UP" if ok else "THE TEAM CAME UP SHORT"
		"invest":
			head = "THE INVESTMENT PAID OFF" if ok else "THE INVESTMENT IS LOST"
		"susp":
			head = "SUSPENSION SERVED"
			col = UI.GOLD
	if String(r.outcome) == "even":
		head = "%s: NORMAL GAME XP" % String(r.title)
		col = UI.ACCENT
	if void_:
		col = UI.DIM
	var h := UI.hbox(8)
	h.add_child(_face(int(r.pid), String(r.k) == "invest"))
	var v := UI.vbox(1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var hl := UI.label(head, 16, col, "big")
	hl.name = "Verdict"
	v.add_child(hl)
	v.add_child(UI.label("%s  -  %s" % [String(r.title), String(r.label)], 8, UI.ACCENT, "caps"))
	if quote != "":
		v.add_child(para("\"%s\"" % quote, UI.TEXT, 360))
	if String(r.note) != "":
		v.add_child(UI.label(String(r.note).to_upper(), 8, UI.DIM, "caps"))
	v.add_child(UI.spacer(0, 2))
	v.add_child(_result_art(r))
	var p := navy_panel(h)
	p.name = "Settled_%d" % int(r.eid)
	p.set_meta("result", r)
	return p

const RESULT_W := 360
const DRAIN_AT := 0.45    # s before his bar starts emptying
const DRAIN_TIME := 0.9

## What was applied, as chips (ChallengeArt: up a reward, down a penalty, a dot the rest). PROVE ME
## WRONG's in numbers: the team's and his game XP, and on a loss his XP bar emptying to zero.
func _result_art(r: Dictionary) -> Control:
	var rows: Array = []   # [text, kind]
	var reset := String(r.k) == "pmw" and r.has("lost")
	if String(r.k) == "pmw" and r.has("team_xp"):
		var up := String(r.outcome) == "ok"
		var kind := "up" if up else "down"
		var name := CoachEvents._name(c, int(r.pid))
		rows.append(["TEAM %s   %d -> %d XP" % [CoachEvents.mx(float(r.team_mult)), int(r.team_xp[0]), int(r.team_xp[1])], kind])
		rows.append(["%s %s   %d -> %d XP" % [name, "2X" if up else CoachEvents.mx(float(r.team_mult)), int(r.his_xp[0]), int(r.his_xp[1])], kind])
	else:
		for ln in r.get("lines", []):
			rows.append([coins(String(ln[0]).to_upper()), {"good": "up", "bad": "down"}.get(String(ln[1]), "even")])
	var lost := int(r.get("lost", 0))
	var need := maxi(1, int(r.get("need", 1)))
	var drain := {"k": 0.0 if Juice.enabled else 1.0}
	var bar_h := 24.0 if reset else 0.0
	var cv := UI.canvas(RESULT_W, int(rows.size() * ChallengeArt.ROW_H + bar_h), func(ci):
		for j in rows.size():
			ChallengeArt.chip(ci, 0, j * ChallengeArt.ROW_H + ChallengeArt.ROW_H * 0.5, Deck.fit(String(rows[j][0]), RESULT_W - 12, 8, "caps"), String(rows[j][1]))
		if reset:
			var y := rows.size() * ChallengeArt.ROW_H + 4.0
			var k: float = drain.k
			var name := CoachEvents._name(c, int(r.pid))
			Deck.text(ci, 0, y + 4, "%s XP BAR" % name, 8, UI.DIM)
			var now := roundi(lost * (1.0 - k))
			Deck.rtext(ci, 200, y + 4, "%d / %d" % [now, need], 8, ChallengeArt.DOWN if k >= 1.0 else UI.TEXT)
			var br := Rect2(0, y + 10, 200, 8)
			ci.draw_rect(br.grow(1), UI.BORDER)
			ci.draw_rect(br, ChallengeArt.TROUGH)
			var full := br.size.x * clampf(float(lost) / need, 0.0, 1.0)
			var left := roundf(full * (1.0 - k))
			if full - left >= 1.0:   # (what's draining: a red ghost that fades)
				ci.draw_rect(Rect2(br.position.x + left, br.position.y, full - left, br.size.y), Color(ChallengeArt.DOWN, 0.55 * (1.0 - k)))
			if left >= 1.0:
				ci.draw_rect(Rect2(br.position, Vector2(left, br.size.y)), Color("4fb3ff"))
				ci.draw_rect(Rect2(br.position, Vector2(left, 2)), Color("9ad6ff"))
			if k >= 1.0:
				Deck.text(ci, 210, y + 14, "RESET  -%d XP" % lost, 8, ChallengeArt.DOWN))
	cv.name = "ResultArt"
	if reset and not drain.k >= 1.0:
		var tw := cv.create_tween()
		tw.tween_interval(DRAIN_AT)
		tw.tween_method(func(v: float):
			drain.k = v
			cv.queue_redraw(), 0.0, 1.0, DRAIN_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	return cv

## The challenge results are all closed: the rest of the screen (other results, the event), or
## nothing left to show.
func _after_pops() -> void:
	pops = []
	if results.is_empty() and ev.is_empty():
		_finish()

func _leave() -> void:
	if not results.is_empty():
		# the settled consequences have been shown (once): now the event, if there is one
		CoachEvents.mark_shown(c)
		results = []
		Game.save_career()
		if not ev.is_empty() and not answered:
			_render()
			return
		if not answered:
			_finish()
			return
	if back_to != "":
		Game.back(back_to)
		return
	Game.goto("hub")

## Nothing (more) to ask: the postgame is over, if this screen was its end.
func _finish() -> void:
	CoachEvents.mark_shown(c)
	if from_review and c.pending_event.is_empty():
		c.close_postgame()
	Game.save_career()
	Game.goto("hub")
