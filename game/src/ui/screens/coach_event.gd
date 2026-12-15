extends BaseScreen
## A COACHING EVENT (CoachEvents), on its own screen after PLAYER DEVELOPMENT (the postgame bulletin board), filling the page:
##   THE STORY      his own portrait (Portrait: skin, cap, face, as everywhere) or, for a team
##                  event, the school's logo; the headline, who it's about, 3-5 sentences told
##                  from the game's own numbers, and what the game recorded for him
##                  Its kind under the headline (PLAYER DEVELOPMENT / COACHING DILEMMA / PROGRAM
##                  OPPORTUNITY); a dilemma's stakes in two lines (CURRENT HEATING UP: 80%, AT
##                  RISK: -33%)
##   THE DECISION   two cards, read in a glance (CoachEvents.offer): the answer; GUARANTEED, its
##                  objective (yellow, with its bar: an AND target one bar each part), or a
##                  dilemma's SPEND 5 POLO POINTS / KEEP YOUR POLO POINTS; only the rewards it
##                  really carries (XP and HEATING UP, or Polo Points, never both kinds), a cost in
##                  red, what's kept in green, what's lost in red; FAILURE: NO BONUS; anything it
##                  changes in the game itself. One that can't happen (a lineup it can't make, Polo
##                  Points you don't have) can't be picked, and says why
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

const HotBadge := preload("res://src/ui/hot_badge.gd")
const PORTRAIT := Vector2i(64, 72)
const PORTRAIT_STORY := Vector2i(64, 58)   # the event's own story panel: the same face, a shorter frame
const RED := Color("ff5a5a")

var ev: Dictionary = {}
var sc: Dictionary = {}
var pick := -1
var result: Array = []
var answered := false
var hot_won := false           # the answer really paid HOT STAR PROGRESS (or a Hot Star): its burning star before that line
var results: Array = []        # settled consequences to show first (then the event, if any)
var pops: Array = []           # ...the statistical challenges among them: their CHALLENGE RESULT popup (ChallengeShow) first
var from_review := true        # reached from the postgame (else the hub, after a reload)
var preview := false           # Developer Mode's PREVIEW: nothing is ever applied
var mock := false              # ...on made-up data
var pv_career: Career = null
var pv_ev: Dictionary = {}
var back_to := ""              # Developer Mode: the lab to go back to
var tour := -1                 # Developer Mode's PREVIEW ALL: this stop of coach_lab.screen_tour() (-1: not touring)
var card: ProgressCard = null  # the progression card up now (ProgressCard), if one is
var notice: MaxXpNotice = null # ...or MAX XP's small Polo Points notice, in its place
var _cards_due := false        # ...or about to open (CONFIRM's gold flash)
var made_eid := -1             # the challenge the answer set riding on the next game (its coach_pending eid)
const FLASH := 0.2             # CONFIRM: the chosen answer flashes gold this long before the card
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
	if is_instance_valid(card) or is_instance_valid(notice) or _cards_due:
		return   # (the progression card has the back button while it's up)
	if answered or (ev.is_empty() and not results.is_empty()):
		_leave()

func _clear() -> void:
	for ch in body.get_children():
		ch.queue_free()

func _render() -> void:
	_clear()
	var page := UI.vbox(3)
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
	# (a shorter frame on the decision page: the choice cards below get its height)
	h.add_child(_face(int(ev.get("pid", 0)), String(sc.get("subject", "player")) == "team", PORTRAIT_STORY))
	var v := UI.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var head := UI.label(String(sc.headline), 16, UI.GOLD, "big")
	head.name = "Headline"
	v.add_child(head)
	if CoachEvents.is_special(ev):
		v.add_child(special_tag())
	# its kind and who it's about on one line (room for the choices below: nothing runs off the page)
	var line := UI.hbox(8)
	line.name = "KindWho"
	var kind := UI.label(String(CoachEvents.CATEGORY_NAMES.get(CoachEvents.category(ev), "")), 8, _cat_col(CoachEvents.category(ev)), "caps")
	kind.name = "Kind"
	line.add_child(kind)
	var who := _who()
	if who != "":
		var wl := UI.label(who, 8, UI.ACCENT, "caps")
		wl.name = "Who"
		wl.clip_text = true
		wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(wl)
	v.add_child(line)
	var d := para(fill(_story()), UI.TEXT, 360)
	d.name = "Description"
	v.add_child(d)
	var rec := _record_line()
	if rec != "":
		var r := UI.label(rec, 8, UI.ACCENT, "caps")
		r.name = "Recorded"
		r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(r)
	var risk := CoachEvents.risk_lines(c, ev) if not answered else []   # (the stakes before the decision; after it, the result says it)
	if not risk.is_empty():
		var rh := UI.hbox(10)
		rh.name = "Risk"
		for ln in risk:
			rh.add_child(UI.label(String(ln[0]), 16, RED if String(ln[1]) == "bad" else UI.TEXT, "big"))
		v.add_child(rh)
	var p := navy_panel(h)
	p.name = "Story"
	return p

## Each kind's colour: development the XP blue, a dilemma the warning red, the program gold.
static func _cat_col(cat: String) -> Color:
	match cat:
		"dev": return XP_COL
		"dilemma": return RED
	return UI.GOLD

## The rare special variant's small gold mark.
static func special_tag() -> Control:
	var l := UI.label("RARE SPECIAL CHALLENGE", 8, UI.GOLD, "caps")
	l.name = "Special"
	return l

func _story() -> String:
	if CoachEvents.is_special(ev) and sc.has("special_story"):
		return String(sc.special_story)
	var stories: Array = sc.get("stories", [""])
	return String(stories[clampi(int(ev.get("story", 0)), 0, stories.size() - 1)])

## His portrait, big, in a frame (the real one: Portrait); a team event's logo instead.
func _face(pid: int, team: bool, frame: Vector2i = PORTRAIT) -> Control:
	var p := c.team().find_id(pid)
	var cv := UI.canvas(frame.x, frame.y, func(ci: Control):
		var r := Rect2(Vector2.ZERO, Vector2(frame))
		ci.draw_rect(r, Color("0b1d5c"))
		if team or p == null:
			var tex := TeamLogo.art_within(c.team(), Vector2i(frame.x - 8, frame.y - 8))
			if tex != null:
				var sz := tex.get_size()
				ci.draw_texture_rect(tex, Rect2(((Vector2(frame) - sz) * 0.5).floor(), sz), false)
		else:
			ci.draw_rect(Rect2(1, frame.y - 18, frame.x - 2, 17), Color(UI.WATER, 0.9))
			Portrait.draw_ours(ci, Vector2(frame.x * 0.5, frame.y - 1), p, c.team(), 2)
		ci.draw_rect(r, UI.BORDER, false, 1.0))
	cv.name = "Logo" if team or p == null else "Portrait"
	cv.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cv.clip_contents = true   # (a shorter frame crops the face's top, never draws past it)
	cv.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if p != null and not team:
		cv.set_meta("pid", p.id)
	return cv

## One answer, as a card: its name, then CoachEvents.offer() in a glance.
func _choice(i: int, ch: Dictionary) -> Control:
	var why := CoachEvents.blocked(c, ev, i)
	var box := UI.vbox(1)
	var special := i == 1 and CoachEvents.is_special(ev)
	var lab := UI.label(String(ch.label), 16, UI.GOLD if pick == i or special else UI.TEXT, "big")
	lab.name = "ChoiceLabel"
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.custom_minimum_size = Vector2(CARD_W, 0)
	box.add_child(lab)
	if special:
		box.add_child(special_tag())
	box.add_child(UI.spacer(0, 2))
	box.add_child(offer_card(c, ev, i))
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

const CARD_W := 200
const GREEN := Color("5ee36a")   # rewards (ChallengeArt.UP)

## A choice's card body (CoachEvents.offer):
##   GUARANTEED / a dilemma's SPEND 5 POLO POINTS (big), then its rewards one a line, and anything
##   it changes in the game (OUT NEXT GAME in red)
##   a challenge (challenge_body): its name, the objective, its bar, IF SUCCESSFUL: the rewards,
##   IF FAILED: NO BONUS, LINEUP CHANGE: what it does to the lineup
static func offer_card(car: Career, e: Dictionary, i: int) -> Control:
	var o := CoachEvents.offer(car, e, i)
	var dilemma := String(o.get("cat", "")) == "dilemma"
	var safe := String(o.head) == "GUARANTEED" or dilemma
	if not safe:
		var team := Colleges.display_name(car.team().name).to_upper() if bool(o.team) else ""
		var view := {"name": String(o.name), "objective": String(o.head), "stat": String(o.stat), "n": int(o.n),
			"rows": o.rows, "miss": String(o.miss).replace("FAILURE: ", ""), "effects": o.effects, "team": team}
		var body := challenge_body(view, 0)
		body.name = "Offer"
		return body
	var v := UI.vbox(1)
	v.name = "Offer"
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := UI.label(String(o.head), 16, (RED if i == 0 else UI.TEXT) if dilemma else UI.TEXT, "big")
	head.name = "OfferHead"
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.custom_minimum_size = Vector2(CARD_W, 0)
	v.add_child(head)
	var rows := UI.vbox(0)
	rows.name = "OfferRewards"
	for rw in o.rows:
		rows.add_child(reward_row(String(rw[0]), String(rw[1]), 8))
	if (o.rows as Array).is_empty():
		rows.add_child(UI.label("NO REWARD", 8, UI.DIM, "caps"))
	v.add_child(rows)
	for fx in o.effects:
		var bad := String(fx[1]) == "bad"
		var l := UI.label(String(fx[0]), 16 if bad else 8, RED if bad else UI.ACCENT, "big" if bad else "caps")
		l.name = "OfferEffect"
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(CARD_W, 0)
		v.add_child(l)
	return v

## ONE CHALLENGE, the same everywhere it's shown (a choice's card, the confirmation after it, with
## `have` from the game's real numbers): `view` is CoachEvents.offer's or pending_view's
##   STEAL CHALLENGE                 its name (blue caps; TEAM: the school for a team one)
##   RECORD 1 STEAL NEXT GAME        the objective (gold: big when it fits one line, else caps)
##   [#####.....] 0 / 1 STEALS       its bar: exactly ONE, always (a combined total: one count)
##   IF SUCCESSFUL: +120 XP  +25% HEATING UP
##   IF FAILED: NO BONUS
##   LINEUP CHANGE:                  (only when it changes the lineup)
##   FITZGERALD STARTS NEXT GAME
##   CRUZ MOVES TO THE BENCH
## Every line wraps inside its width (the rewards flow onto a 2nd line when they must), so nothing
## ever runs past the panel. Small type except the objective: it all fits the page with no scroll.
static func challenge_body(view: Dictionary, have: int = 0) -> VBoxContainer:
	var v := UI.vbox(1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if String(view.get("name", "")) != "":
		var nm := _wrap(UI.label(String(view.name), 8, UI.ACCENT, "caps"))
		nm.name = "OfferName"
		v.add_child(nm)
	if String(view.get("team", "")) != "":
		v.add_child(_wrap(UI.label("TEAM: %s" % String(view.team), 8, UI.ACCENT, "caps")))
	var obj := String(view.get("objective", ""))
	var big := Deck.text_w(obj, 16, "big") <= CARD_W
	var head := _wrap(UI.label(obj, 16 if big else 8, UI.GOLD, "big" if big else "caps"))
	head.name = "OfferHead"
	v.add_child(head)
	var stat := String(view.get("stat", ""))
	v.add_child(progress_bar(stat, int(view.get("n", 1)), have))
	var items: Array = []
	for rw in view.get("rows", []):
		items.append(reward_row(String(rw[0]), String(rw[1]), 8))
	if items.is_empty():
		items.append(UI.label("NO REWARD", 8, UI.DIM, "caps"))
	var ok := section_row("IF SUCCESSFUL:", GREEN, items)
	ok.name = "OfferRewards"
	v.add_child(ok)
	var miss := String(view.get("miss", ""))
	if miss != "":
		var fail := section_row("IF FAILED:", RED, [UI.label(miss, 8, UI.DIM, "caps")])
		fail.name = "OfferMiss"
		v.add_child(fail)
	var fx: Array = view.get("effects", [])
	if not fx.is_empty():
		# LINEUP CHANGE: the first change on its line, the rest under it
		for j in fx.size():
			var f: Array = fx[j]
			var l := _wrap(UI.label(String(f[0]), 8, RED if String(f[1]) == "bad" else UI.TEXT, "caps"))
			l.name = "OfferEffect"
			if j == 0:
				l.size_flags_horizontal = Control.SIZE_FILL
				var lr := section_row("LINEUP CHANGE:", UI.GOLD, [l])
				lr.name = "OfferLineup"
				v.add_child(lr)
			else:
				v.add_child(l)
	return v

## A label that wraps inside whatever width it's given (never pushing its panel wider).
static func _wrap(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(1, 0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

## A section's heading and what's under it on one line ("IF SUCCESSFUL: +120 XP  +25% HEATING UP"),
## flowing onto the next line when the panel is too narrow for them all.
static func section_row(head: String, col: Color, items: Array) -> Control:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 5)
	f.add_theme_constant_override("v_separation", 0)
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := UI.label(head, 8, col, "caps")
	h.name = "OfferIf" if head == "IF SUCCESSFUL:" else "SectionHead"
	f.add_child(h)
	for it in items:
		var c := it as Control
		c.custom_minimum_size.x = 0.0
		if c is Label:
			(c as Label).autowrap_mode = TextServer.AUTOWRAP_OFF   # (a flow item is its own width: the flow wraps it)
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		f.add_child(c)
	return f

const XP_COL := Color("4fb3ff")   # XP, as the XP bars draw it

## One reward line: XP in the XP bars' blue; HEATING UP after the game's burning Hot Star
## (hot_icon: HotBadge's fire, its flicker); Polo Points in green with the coin.
static func reward_row(t: String, kind: String, size: int = 16) -> Control:
	var font := "big" if size >= 16 else "caps"
	match kind:
		"hot":
			var row := UI.hbox(HOT_LINE_GAP)
			row.name = "RewardHot"
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			# the game's burning Hot Star, its box just the star and the fire above it (about the text's height)
			var reach := HotBadge.one_reach()
			var icon := UI.canvas(9 + 2 * int(reach.side), 9 + int(reach.up), func(ci: Control):
				HotBadge.one(ci, Vector2(int(reach.side), int(reach.up))))
			icon.name = "HotIcon"
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if Juice.enabled():
				var tm := Timer.new()
				tm.wait_time = HotBadge.FLICKER
				tm.autostart = true
				tm.timeout.connect(icon.queue_redraw)
				icon.add_child(tm)
			row.add_child(icon)
			var l := UI.label(t, size, GREEN, font)
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(l)
			return row
		"max":
			# MAX XP (+3 POLO POINTS): the words in the XP blue, the Polo Points in the currency's gold
			var mrow := UI.hbox(0)
			mrow.name = "RewardMax"
			mrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var cut := t.find(" (")
			var ml := UI.label(t.substr(0, cut) if cut >= 0 else t, size, XP_COL, font)
			ml.name = "MaxXp"
			mrow.add_child(ml)
			if cut >= 0:
				var pl := UI.label(t.substr(cut), size, UI.GOLD, font)
				pl.name = "MaxPP"
				mrow.add_child(pl)
			return mrow
		"pp", "cost":
			var r := CreditCoin.rich("%s{coin}" % t, size, GREEN if kind == "pp" else RED, font)
			r.name = "RewardPP" if kind == "pp" else "RewardCost"
			return r
		"keep", "loss":
			var kl := UI.label(t, size, GREEN if kind == "keep" else RED, font)
			kl.name = "RewardKeep" if kind == "keep" else "RewardLoss"
			kl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			kl.custom_minimum_size = Vector2(CARD_W, 0)
			return kl
		"info":
			var il := UI.label(t, 8, UI.DIM, "caps")
			il.name = "RewardNote"
			il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			il.custom_minimum_size = Vector2(CARD_W, 0)
			return il
	var x := UI.label(t, size, XP_COL, font)
	x.name = "RewardXP"
	return x

const BAR_W := 100.0

## A challenge's progress, under its objective: "5 / 8 SAVES" over the coaching bar (ChallengeArt.bar:
## a segment a save, gold filling, green when made; a win's is "0 / 1 WIN"), never past full.
## `stat` "" for a win. Read from the game's real numbers by whoever passes `have`.
static func progress_bar(stat: String, n: int, have: int, unit_override: String = "") -> Control:
	var unit := String(ChallengeShow.UNITS.get(stat, ["", "WIN"])[1]) if unit_override == "" else unit_override
	var n2 := maxi(1, n) if stat != "" else 1
	var cv := UI.canvas(CARD_W, 12, func(ci: Control):
		ChallengeArt.bar(ci, 0, 1, BAR_W, n2, mini(have, n2))
		Deck.text(ci, BAR_W + 6, 6, "%d / %d %s" % [mini(have, n2) if stat == "" else have, n2, unit], 8, ChallengeArt.UP if have >= n2 else UI.TEXT))
	cv.name = "ProgressBar"
	cv.set_meta("progress", [have, n2, unit])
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
			out.append("%s BENCHED - OUT NEXT GAME" % p.short_name().to_upper())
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
	# (the progression card's before: the man the event is about, as he is now)
	var him: PoloPlayer = p if String(sc.get("subject", "player")) == "player" else null
	var snap := CoachEvents.card_snap(him)
	var prog0 := PlayerForm.progress_of(him)
	var heat0 := him.heat if him != null else 0
	# a dilemma about his HEATING UP: his card as the protection would keep him (the BAD grade
	# forgiven), read before anything is applied (CoachEvents.dilemma_card)
	# (HOLD HIM ACCOUNTABLE: the start read on the bar he's really on, so the setback only drains:
	# CoachEvents.setback_snap)
	var keep := CoachEvents.kept_snap(c, ev) if pick == 0 else CoachEvents.setback_snap(c, ev)
	var seq0 := c.coach_seq
	result = CoachEvents.apply(c, ev, pick)
	made_eid = c.coach_seq if c.coach_seq > seq0 else -1   # (a challenge it set on the next game)
	hot_won = him != null and (PlayerForm.progress_of(him) > prog0 + 0.0001 or him.heat > heat0)
	# his card's after: read NOW, before anything else moves him. (closing the postgame below can run
	# the week's training, which gives every player its XP: that must never show as the decision's;
	# it was the stray "COACHING COMPLETE! +10 XP" on a challenge that paid nothing yet)
	var cd := CoachEvents.card_pair(him, snap) if pick == 0 and CoachEvents.category(ev) == "dev" else {}
	var card_mode := "praise"
	if not keep.is_empty() and not result.is_empty():
		# DEFEND HIM: the bar held where it was (PROTECTED); HOLD HIM ACCOUNTABLE: the setback the
		# grade gave him, his bar dropping from where it would have been to where it is
		cd = {"before": keep, "after": CoachEvents.card_snap(him), "force_hot": true}
		card_mode = "protect" if pick == 0 else "setback"
	if result.is_empty():
		result = [["DONE.", "info"]]
	CoachEvents.note_decision(c, ev, pick, result, before)
	if bool(ev.get("dev", false)):
		c.pending_event = {}   # (a developer's event: answered once, saved now; no postgame to close)
	else:
		c.close_postgame()   # (clears the event: answered once, saved now)
	Game.save_career()
	Sfx.play("confirm")
	# applied and saved: now it's shown. A decision that moved his XP or HOT STAR PROGRESS (PRAISE
	# HIM...) plays his progression card after a gold flash on the answer; anything riding on the
	# next game (CHALLENGE HIM...) is shown when the game settles it (its CHALLENGE COMPLETE popup)
	if cd.is_empty():
		_render()
		return
	_cards_due = true
	_flash_choice()
	if Juice.enabled():
		await get_tree().create_timer(FLASH).timeout
	if not is_inside_tree():
		return
	_render()
	_show_card(him, cd, card_mode, "", func(): _cards_due = false)

## His coaching card (ProgressCard.play), and when the decision unlocked a Hot Star (the card's
## data says so: CoachEvents.card_pair's "unlock"; the star is already his) the unlock cinematic
## straight after it (ProgressCard.unlock: the game's one, the full sequence for a 1st Hot Star,
## the shorter for a 2nd). Then `done`, back on this screen.
## MAX XP with nothing else on his card ("only_pp": a fully developed man's XP, paid as Polo
## Points): no card, MAX XP's small notice (MaxXpNotice) and its coins, then `done`.
func _show_card(q: PoloPlayer, cd: Dictionary, mode: String, note: String, done: Callable) -> void:
	if bool(cd.get("only_pp", false)):
		notice = MaxXpNotice.play(int(cd.get("pp", 0)), func():
			notice = null
			done.call())
		return
	card = ProgressCard.play(q, c.team(), cd, mode, note, func():
		card = null
		if not cd.has("unlock") or not is_inside_tree():
			done.call()
			return
		var u: Array = cd.unlock
		card = ProgressCard.unlock(q, c.team(), PlayerForm.state_of(int(u[0])), PlayerForm.state_of(int(u[1])),
			float(cd.before.get("bar", 0.0)), func():
				card = null
				done.call()))
	if cd.has("unlock"):
		card.unlock_follows = true   # (no BAR FULL!: the star itself comes next)

func _exit_tree() -> void:
	if is_instance_valid(card):
		card.dismiss()   # (the screen went first: its card goes with it)
	if is_instance_valid(notice):
		notice.dismiss()

## CONFIRM: the chosen answer flashes gold (FLASH), the decision being made.
func _flash_choice() -> void:
	var b := body.find_child("Choice%d" % pick, true, false) as Control
	if b == null or not Juice.enabled():
		return
	var tw := b.create_tween()
	tw.tween_property(b, "modulate", Color(1.5, 1.3, 0.6), FLASH * 0.4)
	tw.tween_property(b, "modulate", Color.WHITE, FLASH * 0.6)

## Where coaching Polo Points fly from (PointsReward): the answer's or a settled result's panel;
## null (not yet) while a challenge result or a progression card is up.
func reward_source() -> Variant:
	if is_instance_valid(card) or is_instance_valid(notice) or _cards_due or not pops.is_empty():
		return null
	for n in ["Result", "Settled_*"]:
		var hit: Array = body.find_children(n, "", true, false)
		if not hit.is_empty():
			return PointsReward.at(hit[0] as Control)
	return get_viewport_rect().size * 0.5

# ------------------------------------------------------------------ the answer
func _render_answer(page: VBoxContainer) -> void:
	page.add_child(_story_panel())
	var v := UI.vbox(2)
	v.name = "Result"
	var ch: Dictionary = CoachEvents.choices_for(ev)[pick]
	var dec := UI.label("YOUR DECISION: %s" % String(ch.label), 16, UI.GOLD, "big")
	dec.name = "Decision"
	v.add_child(dec)
	# a challenge set on the next game: shown as the challenge itself (its objective, its bar at
	# 0 / N, what it pays, what it changes), the same panel the pause menu then fills as he plays
	var made := _made_challenge()
	if not made.is_empty():
		var box := UI.vbox(1)
		box.name = "ActiveChallenge"
		box.add_child(UI.label("ACTIVE CHALLENGE", 8, UI.GOLD, "caps"))
		var body := challenge_body(CoachEvents.pending_view(c, made), 0)
		body.name = "ChallengeBody"
		box.add_child(body)
		v.add_child(box)
	var starred := false
	for ln in result:
		if String(ln[0]) == "":
			continue
		if not made.is_empty() and String(ln[1]) == "info" and (String(ln[0]).begins_with("NEXT GAME:") or String(ln[0]).contains("TO THE BENCH")):
			continue   # (said by the challenge panel above)
		var t := String(ln[0]).to_upper()
		var col := _kind_col(String(ln[1]))
		if hot_won and not starred and t.begins_with("+") and (t.contains("HEATING UP") or t.contains("HOT STAR PROGRESS")):
			v.add_child(hot_line(t, col, 440))   # (the burning star in front of what it paid)
			starred = true
		else:
			v.add_child(caps_line(t, col, 440))
	page.add_child(navy_panel(v))
	page.add_child(_continue_row())

## The challenge this answer set riding on the next game ({} if none, or it's settled already).
func _made_challenge() -> Dictionary:
	if made_eid < 0 or c == null:
		return {}
	for e in c.coach_pending:
		if int(e.get("eid", -1)) == made_eid:
			return e
	return {}

## THE FLAMING HOT STAR as an icon: the same single burning star the choices' HOT STAR lines draw
## (Deck.star_bar with one red star: HotBadge's fire on Deck.STAR_SHAPE) at `scale` whole pixels,
## in a fixed box holding the flames' full reach (above, and as much below so the star itself is
## centred in it). Its fire flickers (a repaint each of HotBadge's flame frames) without the box
## ever changing size.
static func hot_icon(scale: float) -> Control:
	var reach := HotBadge.one_reach()
	var sw := Deck.star_bar_w(Deck.STAR_SHAPE, 1)
	var w := int((sw + 2.0 * float(reach.side)) * scale)
	var h := int((9.0 + 2.0 * float(reach.up)) * scale)
	var icon := UI.canvas(w, h, func(ci: Control):
		ci.draw_set_transform(Vector2(float(reach.side), float(reach.up)) * scale, 0.0, Vector2.ONE * scale)
		Deck.star_bar(ci, 0, 0, 0.0, 0.0, 1)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE))
	icon.name = "HotIcon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if Juice.enabled():
		var tm := Timer.new()
		tm.wait_time = HotBadge.FLICKER
		tm.autostart = true
		tm.timeout.connect(icon.queue_redraw)
		icon.add_child(tm)
	return icon

## YOUR DECISION's HOT STAR PROGRESS line with the burning star in front of it: the star at its
## own pixels (9 px, the 8 px caps' height), centred on the line, a small gap before "+10%".
const HOT_LINE_GAP := 3
func hot_line(t: String, col: Color, w: int) -> Control:
	var row := UI.hbox(HOT_LINE_GAP)
	row.name = "HotLine"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := hot_icon(1.0)
	row.add_child(icon)
	var l := caps_line(t, col, w - int(icon.custom_minimum_size.x) - HOT_LINE_GAP)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	return row

## A heading with THE FLAMING HOT STAR right after it when a result paid HOT STAR PROGRESS (`hot`),
## at twice its pixels to sit with the 16 px type, centred on the heading's line. No star: the
## heading as it was.
const HOT_ICON_SCALE := 2.0
func hot_heading(head: Label, hot: bool) -> Control:
	if not hot:
		return head
	var row := UI.hbox(6)
	row.name = "HotHeading"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(head)
	row.add_child(hot_icon(HOT_ICON_SCALE))
	return row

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
	var simple := r.has("pp")   # (a decision made now: Polo Points or no bonus, never a penalty)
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
	if simple:
		head = ("%s: BONUS EARNED" % String(r.title)) if ok else ("%s: NO BONUS" % String(r.title))
		if String(r.k) == "pmw":
			head = "HE PROVED YOU RIGHT!" if ok else "%s: NO BONUS" % String(r.title)
		col = UI.GOLD if ok else UI.ACCENT
		quote = ("%s answered the challenge and helped the team win." % name) if ok and String(r.k) == "pmw" else ""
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
	v.add_child(hot_heading(hl, bool(r.get("hot", false))))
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
	var settled := pops.filter(func(r): return (r as Dictionary).has("card") and String(r.outcome) in ["ok", "fail"])
	pops = []
	_cards_due = not settled.is_empty()
	_play_cards(settled, func():
		_cards_due = false
		if results.is_empty() and ev.is_empty():
			_finish())

## Each settled challenge's progression card (its CHALLENGE RESULT popup said what happened; the
## card shows what it did to him), one after another, then `done`.
func _play_cards(list: Array, done: Callable) -> void:
	if not is_inside_tree():
		return
	var q: PoloPlayer = null
	while not list.is_empty() and q == null:
		q = c.team().find_id(int(list[0].pid))
		if q == null:
			list = list.slice(1)
	if list.is_empty():
		done.call()
		return
	var r: Dictionary = list[0]
	_show_card(q, r.card, String(r.outcome), card_note(r), func(): _play_cards(list.slice(1), done))

## Under the card's XP: what a settled challenge did to his game XP (its `applied`).
static func card_note(r: Dictionary) -> String:
	var a: Dictionary = r.get("applied", {})
	match String(a.get("kind", "")):
		"pp":
			return "%s" % CoachEvents.pp_words(int(a.pp))
		"mult":
			return "%s GAME XP (%d -> %d)" % [CoachEvents.mx(float(a.mult)), int(a.base), int(a.xp)]
		"xp":
			return "+%d XP REWARD, WITH HIS GAME XP" % int(a.xp) if int(a.xp) > 0 else ""
	return "NORMAL GAME XP"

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
