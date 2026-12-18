extends BaseScreen
## LEARN WP: the learning academy's hub (the title screen's LEARN WP; also the Game Guide and
## Settings). Two columns:
##
##   the sidebar (left)  the two categories as cards (an icon, the name, n/total done and a bar;
##                       the one open is gold), and under them the Polo Points card: +2 for every
##                       tutorial, a bar of what lessons have paid out of everything they're worth
##                       (n / 70) and how many tutorials are done in all
##   the pool (right)    the open category's lessons as buttons on the water, one each: its
##                       name and at the far end its reward (a coin and +2, or a tick and EARNED
##                       once done; done buttons are green). One tap starts a lesson. A pool deck
##                       across the top says what the category teaches.
##
## No career is needed: the gameplay lessons use their own teams and the UI walkthroughs a
## practice career that's never saved (LearnWP). HOW TO PLAY's lessons unlock one at a time (a
## locked lane is dimmed with a padlock and LOCKED chip; tapping it names the lesson that opens
## it); the menu walkthroughs can be taken in any order. Each lesson
## explains itself when it opens, so the hub only has to help you pick one.

const SIDE_W := 138
const CARD_H := 50
const LANE_H := 30   # (a long category scrolls inside the pool: both do)
const DECK_H := 12
const GAP := 4

var t := 0.0
var banner: Control
var list: VBoxContainer
var scroller: ScrollContainer
var cat_btns := {}
var rows := {}
var next_id := ""

func _ready() -> void:
	build("LEARN WP")
	back_target = "title"
	if LearnWP.lesson(LearnWP.selected).is_empty():
		LearnWP.selected = String(LearnWP.LESSONS[0].id)
	LearnWP.category = String(LearnWP.lesson(LearnWP.selected).cat)
	var cols := UI.hbox(GAP)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(cols)
	# ---- the sidebar: the two category cards, then the Polo Points card
	var side := UI.vbox(GAP)
	side.name = "LessonNav"
	side.custom_minimum_size = Vector2(SIDE_W, 0)
	cols.add_child(side)
	for cat in LearnWP.CATEGORIES:
		var b := _flat_button(func(): _pick_category(cat), CARD_H)
		b.name = "Cat_" + String(cat)
		b.tooltip_text = Loc.t(String(LearnWP.CAT_LINES[cat]))
		_face(b, func(ci): _draw_card(ci, cat))
		cat_btns[cat] = b
		side.add_child(b)
	banner = UI.canvas(0, 62, _draw_banner)
	banner.name = "RewardBanner"
	banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	banner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(banner)
	var reward := UI.canvas(0, GLORY_H, _draw_glory)
	reward.name = "GloryReward"
	reward.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_child(reward)
	# ---- the pool: the deck, then a lane for every lesson (a long category scrolls inside, by design)
	var pool := VBoxContainer.new()
	pool.add_theme_constant_override("separation", 0)
	var deck := UI.canvas(0, DECK_H, _draw_deck)
	deck.name = "PoolDeck"
	deck.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pool.add_child(deck)
	list = VBoxContainer.new()
	list.name = "Lessons"
	list.add_theme_constant_override("separation", 0)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroller = UI.scroll(list)
	scroller.name = "LessonScroll"
	scroller.custom_minimum_size = Vector2(0, LANE_H * 3)
	scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pool.add_child(scroller)
	var frame := PanelContainer.new()
	frame.name = "LessonPanel"
	frame.add_theme_stylebox_override("panel", UI.chunky(UI.WATER_DEEP, UI.BORDER, true, false, 2, 1, UI.BEVEL_SOFT))
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(pool)
	cols.add_child(frame)
	_fill_list()
	Sfx.music("menu")
	# (every tutorial already done but the teams not yet opened: the unlock show plays here)
	LearnProgress.show_glory.call_deferred()

func _process(dt: float) -> void:
	t += dt
	if Juice.enabled():
		if banner != null:
			banner.queue_redraw()

## A button with no box of its own: its face is drawn (see _face).
func _flat_button(cb: Callable, h: int) -> Button:
	var b := Button.new()
	for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.custom_minimum_size = Vector2(0, h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(cb)
	return b

## The drawing on top of button `b`, redrawn as it's pointed at or pressed.
func _face(b: Button, draw_cb: Callable) -> Control:
	var c := UI.canvas(0, 0, draw_cb)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(c)
	for sig in [b.button_down, b.button_up, b.mouse_entered, b.mouse_exited]:
		sig.connect(c.queue_redraw)
	return c

func _done_in(cat: String) -> int:
	return LearnWP.in_category(cat).filter(func(l): return LearnProgress.done(String(l.id))).size()

# ------------------------------------------------------------------ the sidebar
## A category card: its icon, its name, n/total done in big digits and a bar; gold while open.
func _draw_card(ci: Control, cat: String) -> void:
	var s := ci.size
	var b := ci.get_parent() as BaseButton
	var on := cat == LearnWP.category
	var hov := b != null and b.is_hovered() and not on
	var dy := 1.0 if b != null and b.is_pressed() else 0.0
	var r := Rect2(0, dy, s.x, s.y - 2.0)
	if dy == 0.0:
		ci.draw_rect(Rect2(0, 2, s.x, s.y - 2.0), UI.SHADOW)
	var fill: Color = UI.GOLD if on else (Deck.ROW_HOVER if hov else Deck.NAVY)
	ci.draw_rect(r, fill)
	ci.draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(r.size.x - 2, 1)), Color(1, 1, 1, 0.35 if on else 0.12))
	ci.draw_rect(r, UI.BORDER if on else Deck.EDGE, false, 1.0)
	var ink: Color = UI.INK if on else UI.TEXT
	var sub: Color = Color(UI.INK, 0.7) if on else UI.DIM
	# the icon, in a well
	var well := Rect2(5, 4 + dy, WELL, WELL)
	ci.draw_rect(well, UI.INK if not on else Color(UI.INK, 0.85))
	ci.draw_rect(Rect2(well.position + Vector2(1, 1), Vector2(WELL - 2, 1)), Color(1, 1, 1, 0.12))
	if cat == LearnWP.WP:
		_ball_icon(ci, well.position)
	else:
		_phone_icon(ci, well.position)
	ci.draw_rect(well, Color(1, 1, 1, 0.25) if not on else Color(UI.INK, 0.9), false, 1.0)
	# the name (up to two lines beside the icon)
	var tx := 35.0
	var tw := s.x - tx - 5.0
	var lines := _wrap_caps(String(LearnWP.CAT_NAMES[cat]), tw)
	if lines.size() == 1:
		UI.text(ci, Vector2(tx, 19 + dy), String(lines[0]), 8, ink, "caps", HORIZONTAL_ALIGNMENT_LEFT, tw)
	else:
		UI.text(ci, Vector2(tx, 13 + dy), String(lines[0]), 8, ink, "caps", HORIZONTAL_ALIGNMENT_LEFT, tw)
		UI.text(ci, Vector2(tx, 22 + dy), String(lines[1]), 8, ink, "caps", HORIZONTAL_ALIGNMENT_LEFT, tw)
	# n/total, then the bar
	var all := LearnWP.in_category(cat).size()
	var n := _done_in(cat)
	var cnt := "%d/%d" % [n, all]
	UI.text(ci, Vector2(5, 41 + dy), cnt, 8, ink, "caps")
	var bx := 5.0 + UI.text_width(cnt, 8, "caps") + 5.0
	var bar := Rect2(bx, 35 + dy, s.x - bx - 5.0, 5)
	ci.draw_rect(bar, UI.INK if not on else Color(UI.INK, 0.85))
	var k := float(n) / maxf(1.0, all)
	if k > 0.0:
		ci.draw_rect(Rect2(bar.position, Vector2(maxf(1.0, roundf(bar.size.x * k)), bar.size.y)), UI.GOOD)
	ci.draw_rect(bar, sub, false, 1.0)

const WELL := 24   # a category card's icon well, px square

## HOW TO PLAY's icon, in its well: a water polo ball (yellow, with the ball's two curved blue
## seams, lit top left and shaded bottom right) floating in a strip of water, a ripple at the
## waterline.
static func _ball_icon(ci: CanvasItem, at: Vector2) -> void:
	var water_y := 17
	ci.draw_rect(Rect2(at + Vector2(1, water_y), Vector2(WELL - 2, WELL - water_y - 1)), Color("0a4fc0"))
	ci.draw_rect(Rect2(at + Vector2(1, water_y + 4), Vector2(WELL - 2, WELL - water_y - 5)), Color("073a94"))
	var n := 18
	var o := at + Vector2(3, 1)
	var c := (n - 1) * 0.5
	for y in n:
		for x in n:
			var d := Vector2(x - c, y - c).length()
			if d > 8.75:
				continue
			var col := Color("ffd83d")
			var shade := x + y
			if shade > 24:
				col = Color("e0a526")
			if shade > 28:
				col = Color("c08a14")
			# the two seams: arcs bowing in towards the middle, )(
			var t := (y - c) / c
			var bow := 2.4 * (1.0 - t * t)
			if absf(x - (3.6 + bow)) < 0.75 or absf(x - (13.4 - bow)) < 0.75:
				col = Color("1f4fb8") if shade <= 24 else Color("163a8a")
			# the shine, top left
			var hl := Vector2(x - 5.0, y - 4.5).length()
			if hl < 2.3:
				col = Color("fff2a8")
			if hl < 1.0:
				col = Color.WHITE
			if d > 7.85:
				col = Color("5a3500")   # the outline
			ci.draw_rect(Rect2(o + Vector2(x, y), Vector2.ONE), col)
	# under the waterline the ball shows through the water
	ci.draw_rect(Rect2(o + Vector2(1, water_y - 1), Vector2(n - 2, n - water_y + 1)), Color("0a4fc0", 0.5))
	# the ripple along the waterline
	for k in [[2, 3], [7, 2], [12, 4], [18, 3]]:
		ci.draw_rect(Rect2(at + Vector2(k[0], water_y - 1), Vector2(k[1], 1)), Color(1, 1, 1, 0.85))
	for k in [[4, 2], [15, 3]]:
		ci.draw_rect(Rect2(at + Vector2(k[0], water_y + 2), Vector2(k[1], 1)), Color("5cc8ff", 0.6))

## LEARN THE MENUS' icon: a phone showing a menu (a gold header and list rows) with a pointer
## tapping it.
const PHONE := [
	".KKKKKKKKKK.",
	"KWWWWKKWWWWK",
	"KWKKKKKKKKwK",
	"KWKGGGGGGKwK",
	"KWKGTTTGGKwK",
	"KWKSSSSSSKwK",
	"KWKSTTTTSKwK",
	"KWKSSSSSSKwK",
	"KWKSTTDSSKwK",
	"KWKSSSSSSKwK",
	"KWKSTTTSSKwK",
	"KWKSSSSSSKwK",
	"KWKKKKKKKKwK",
	"KWWWWKKWWWwK",
	"KwwwwwwwwwwK",
	".KKKKKKKKKK.",
]
const POINTER := [
	"K......",
	"KK.....",
	"KAK....",
	"KAAK...",
	"KAAAK..",
	"KAAAAK.",
	"KAAKKKK",
	"KAK....",
	"KK.....",
]
const ICON_COLORS := {"K": "06103a", "W": "e8eefc", "w": "b9c6e8", "S": "2a68f5", "G": "ffd23f",
	"T": "ffffff", "D": "c3d4ff", "A": "ffffff"}

static func _phone_icon(ci: CanvasItem, at: Vector2) -> void:
	# a blue screen-like backdrop with a faint grid, so the phone's dark outline shows
	ci.draw_rect(Rect2(at + Vector2(1, 1), Vector2(WELL - 2, WELL - 2)), UI.BG)
	for g in range(4, WELL - 1, 5):
		ci.draw_rect(Rect2(at + Vector2(g, 1), Vector2(1, WELL - 2)), Color(1, 1, 1, 0.07))
		ci.draw_rect(Rect2(at + Vector2(1, g), Vector2(WELL - 2, 1)), Color(1, 1, 1, 0.07))
	_sprite(ci, at + Vector2(4, 3), PHONE)
	_sprite(ci, at + Vector2(13, 12), POINTER)

static func _sprite(ci: CanvasItem, at: Vector2, rows: Array) -> void:
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if ICON_COLORS.has(row[x]):
				ci.draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), Color(ICON_COLORS[row[x]]))

## The Polo Points card: +2 for every tutorial, earned of everything they're worth, tutorials done.
func _draw_banner(ci: Control) -> void:
	var s := ci.size
	var r := Rect2(0, 0, s.x, s.y - 2.0)
	ci.draw_rect(Rect2(0, 2, s.x, s.y - 2.0), UI.SHADOW)
	ci.draw_rect(r, Color("3d3410"))
	var glow := 0.5 + 0.5 * sin(t * 3.0) if Juice.enabled() else 1.0
	ci.draw_rect(Rect2(1, 1, s.x - 2, 1), Color(1, 1, 1, 0.1 + 0.12 * glow))
	ci.draw_rect(r, UI.GOLD, false, 1.0)
	var all_done := LearnProgress.count() >= LearnProgress.total()
	# the content block, centred in the card's height. It is 78 px tall at its roomiest; a shorter
	# card (the side column shares its height with the cards above and below it, so it depends on
	# the screen's shape) first loses up to 7 px above the big number, then up to 5 above the last
	# line (no closer to the bar), and under 71 px drops the last line (the team card under it
	# also counts the tutorials)
	var squeeze := clampf(86.0 - r.size.y, 0.0, 12.0)
	var lift := minf(squeeze, 7.0)
	var lift2 := squeeze - lift
	var block := 80.0 - squeeze   # (80 with no squeeze: a roomy card is laid out exactly as before)
	var show_count := r.size.y >= 71.0
	if not show_count:
		block = 66.0 - lift
	var top := floorf(maxf(4.0 if squeeze == 0.0 else 3.0, (r.size.y - block) * 0.5))
	CreditCoin.draw(ci, Vector2(6, top), 16)
	var tx := 27.0
	var tw := s.x - tx - 5.0
	if all_done:
		UI.text(ci, Vector2(tx, top + 7), "EVERY TUTORIAL", 8, UI.GOLD, "caps", HORIZONTAL_ALIGNMENT_LEFT, tw)
		UI.text(ci, Vector2(tx, top + 16), "COMPLETE!", 8, UI.GOLD, "caps", HORIZONTAL_ALIGNMENT_LEFT, tw)
	else:
		UI.text(ci, Vector2(tx, top + 7), "+%d POLO POINTS" % LearnProgress.PER, 8, UI.GOLD, "caps", HORIZONTAL_ALIGNMENT_LEFT, tw)
		UI.text(ci, Vector2(tx, top + 16), "PER TUTORIAL", 8, UI.DIM, "caps", HORIZONTAL_ALIGNMENT_LEFT, tw)
	# the points earned so far, big, out of everything lessons are worth
	var big := "%d" % LearnProgress.earned()
	var rest := " / %d" % LearnProgress.potential()
	var bw := UI.text_width(big, 16, "big")
	var rw := UI.text_width(rest, 8, "caps")
	var bx := floorf((s.x - bw - rw) * 0.5)
	UI.text_shadow(ci, Vector2(bx, top + 40 - lift), big, 16, UI.GOLD, "big")
	UI.text(ci, Vector2(bx + bw, top + 40 - lift), rest, 8, UI.DIM, "caps")
	UI.text(ci, Vector2(0, top + 50 - lift), "POLO POINTS EARNED", 8, UI.TEXT, "caps", HORIZONTAL_ALIGNMENT_CENTER, s.x)
	var bar := Rect2(6, top + 56 - lift, s.x - 12, 7)
	ci.draw_rect(bar, UI.INK)
	var k := clampf(float(LearnProgress.earned()) / maxf(1.0, LearnProgress.potential()), 0.0, 1.0)
	if k > 0.0:
		ci.draw_rect(Rect2(bar.position, Vector2(maxf(1.0, roundf(bar.size.x * k)), bar.size.y)), UI.GOLD)
		ci.draw_rect(Rect2(bar.position, Vector2(maxf(1.0, roundf(bar.size.x * k)), 1)), Color(1, 1, 1, 0.45))
	ci.draw_rect(bar, Color(UI.GOLD, 0.6), false, 1.0)
	if show_count:
		UI.text(ci, Vector2(0, top + 76 - lift - lift2), "%d / %d TUTORIALS DONE" % [LearnProgress.count(), LearnProgress.total()], 8, UI.DIM, "caps", HORIZONTAL_ALIGNMENT_CENTER, s.x)

## The team reward card, under the Polo Points card: finishing every tutorial opens the Road to
## Glory's Tier 2 schools (LearnProgress.check_glory). A padlock and UNLOCK n TEAMS until then;
## a tick and n TEAMS UNLOCKED once earned.
const GLORY_H := 40

func _draw_glory(ci: Control) -> void:
	var s := ci.size
	var won := LearnProgress.glory_earned()
	var n := LearnProgress.glory_teams()
	var r := Rect2(0, 0, s.x, s.y - 2.0)
	ci.draw_rect(Rect2(0, 2, s.x, s.y - 2.0), UI.SHADOW)
	ci.draw_rect(r, Color("123d22") if won else Deck.NAVY)
	ci.draw_rect(Rect2(1, 1, s.x - 2, 1), Color(1, 1, 1, 0.12))
	ci.draw_rect(r, UI.GOOD if won else UI.GOLD, false, 1.0)
	# the icon well: a padlock (2x), or a tick once the teams are open
	var well := Rect2(5, 6, 24, 26)
	ci.draw_rect(well, Color(UI.INK, 0.7))
	ci.draw_rect(well, Color(1, 1, 1, 0.22), false, 1.0)
	ci.draw_set_transform(well.position + Vector2(5, 4), 0.0, Vector2(2, 2))
	if won:
		_tick(ci, Vector2(0, 1), UI.GOOD)
	else:
		_padlock(ci, Vector2.ZERO, UI.GOLD)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var tx := 34.0
	var tw := s.x - tx - 4.0
	if won:
		UI.text(ci, Vector2(tx, 12), Deck.fit("REWARD EARNED", tw), 8, UI.GOOD, "caps", HORIZONTAL_ALIGNMENT_LEFT, tw)
		UI.text(ci, Vector2(tx, 22), Deck.fit("%d TEAMS UNLOCKED" % n, tw), 8, UI.TEXT, "caps", HORIZONTAL_ALIGNMENT_LEFT, tw)
		UI.text(ci, Vector2(tx, 32), Deck.fit("ROAD TO GLORY", tw), 8, UI.DIM, "caps", HORIZONTAL_ALIGNMENT_LEFT, tw)
	else:
		UI.text(ci, Vector2(tx, 12), Deck.fit("UNLOCK %d TEAMS" % n, tw), 8, UI.GOLD, "caps", HORIZONTAL_ALIGNMENT_LEFT, tw)
		UI.text(ci, Vector2(tx, 22), Deck.fit("FINISH EVERY", tw), 8, UI.TEXT, "caps", HORIZONTAL_ALIGNMENT_LEFT, tw)
		UI.text(ci, Vector2(tx, 32), Deck.fit("TUTORIAL (%d/%d)" % [LearnProgress.count(), LearnProgress.total()], tw), 8, UI.TEXT, "caps", HORIZONTAL_ALIGNMENT_LEFT, tw)

# ------------------------------------------------------------------ the pool
## The pool deck across the top: what this category teaches, tiles under it.
func _draw_deck(ci: Control) -> void:
	var s := ci.size
	ci.draw_rect(Rect2(Vector2.ZERO, s), UI.DECK)
	var x := 0.0
	while x < s.x:
		ci.draw_rect(Rect2(x, 0, 1, s.y - 2), UI.DECK_DARK)
		x += 16.0
	ci.draw_rect(Rect2(0, s.y - 2, s.x, 2), UI.DECK_DARK)
	UI.text(ci, Vector2(6, 8), String(LearnWP.CAT_LINES[LearnWP.category]), 8, UI.INK, "caps", HORIZONTAL_ALIGNMENT_LEFT, s.x - 12)

func _fill_list() -> void:
	for ch in list.get_children():
		list.remove_child(ch)
		ch.queue_free()
	rows.clear()
	var lessons := LearnWP.in_category(LearnWP.category)
	next_id = ""
	for l in lessons:
		if not LearnProgress.done(String(l.id)):
			next_id = String(l.id)
			break
	for i in lessons.size():
		var id := String(lessons[i].id)
		var b := _flat_button(func(): _select(id), LANE_H)
		b.name = "Lesson_" + id
		b.tooltip_text = String(lessons[i].desc)
		var need := LearnWP.locked_by(id)
		if need != "":
			b.tooltip_text = "LOCKED: FINISH %s FIRST." % LearnWP.title(need)
			b.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
		_face(b, func(ci): _draw_lane(ci, id))
		list.add_child(b)
		rows[id] = b
		Juice.enter(b, i)
	_scroll_to_selected.call_deferred()

## The button colours of a lesson: [fill, hover fill, pressed fill, border]. Still to do: navy;
## done: green.
const LANE_TODO := ["0b1d5c", "1a3a9a", "081548", "ffffff"]
const LANE_DONE := ["1d6b34", "24803f", "175a2b", "7fe35f"]
const LANE_LOCKED := ["0a1640", "0a1640", "0a1640", "3a4a7a"]

## A pixel padlock, 7 wide and 9 tall: the shackle, then the body with a keyhole.
static func _padlock(ci: CanvasItem, at: Vector2, col: Color) -> void:
	ci.draw_rect(Rect2(at + Vector2(2, 0), Vector2(3, 1)), col)
	ci.draw_rect(Rect2(at + Vector2(1, 1), Vector2(1, 3)), col)
	ci.draw_rect(Rect2(at + Vector2(5, 1), Vector2(1, 3)), col)
	ci.draw_rect(Rect2(at + Vector2(0, 4), Vector2(7, 5)), col)
	ci.draw_rect(Rect2(at + Vector2(3, 5), Vector2(1, 2)), UI.INK)

## A lesson's button on the water (raised with a shadow, sinking when pressed): a glossy top
## half and faint sporty stripes towards the far end; at the left an icon well (a gold play
## arrow, or a green tick once done), then its name, and at the far end its reward in a framed
## chip (a coin and +2 to earn, or a tick and EARNED once done).
func _draw_lane(ci: Control, id: String) -> void:
	var l := LearnWP.lesson(id)
	var s := ci.size
	var done := LearnProgress.done(id)
	var locked := not LearnWP.unlocked(id)
	var b := ci.get_parent() as BaseButton
	var hov := b != null and b.is_hovered() and not locked
	var down := b != null and b.is_pressed() and not locked
	# the button (on the pool's own water: nothing between the buttons)
	var st: Array = LANE_DONE if done else (LANE_LOCKED if locked else LANE_TODO)
	var fill := Color(st[2] if down else (st[1] if hov else st[0]))
	var border := Color(st[3])
	if hov and not down:
		border = UI.hover_edge(border)
	var box := Rect2(4, 1, s.x - 9, s.y - 3)
	ci.draw_style_box(UI.chunky(fill, border, not down, down), box)
	var o := Vector2(1, 2) if down else Vector2.ZERO
	# the inside of the box (inside its border and bevel)
	var inner := Rect2(box.position + o + Vector2(2, 2), box.size - Vector2(4, 4))
	# a glossy top half
	ci.draw_rect(Rect2(inner.position, Vector2(inner.size.x, floorf(inner.size.y * 0.5))), Color(1, 1, 1, 0.06))
	ci.draw_rect(Rect2(inner.position, Vector2(inner.size.x, 1)), Color(1, 1, 1, 0.1))
	# faint diagonal stripes, fading in towards the far end
	var stripe_from := inner.end.x - 120.0
	var sx := stripe_from
	while sx < inner.end.x + inner.size.y:
		var fade := clampf((sx - stripe_from) / 120.0, 0.0, 1.0)
		var col := Color(1, 1, 1, 0.07 * fade)
		for yy in int(inner.size.y):
			var px := sx - yy
			if px >= stripe_from and px < inner.end.x:
				ci.draw_rect(Rect2(px, inner.position.y + yy, 2, 1), col)
		sx += 7.0
	var mid := floorf(inner.position.y + inner.size.y * 0.5)
	var base := mid + 4.0   # (caps text centred on the box)
	# the icon well: a play arrow, or a tick once done
	var wsz := inner.size.y - 4.0
	var well := Rect2(inner.position.x + 3, inner.position.y + 2, wsz, wsz)
	ci.draw_rect(well, Color(UI.INK, 0.6))
	ci.draw_rect(well, Color(1, 1, 1, 0.22) if not hov else Color(1, 1, 1, 0.5), false, 1.0)
	var wc := well.get_center().floor()
	if done:
		_tick(ci, wc - Vector2(3, 3), UI.GOOD)
	elif locked:
		_padlock(ci, wc - Vector2(3, 4), UI.DIM)
	else:
		var arrow: Color = UI.TEXT if hov else UI.GOLD
		for j in 5:   # a pixel play arrow, 5 wide and 9 tall
			ci.draw_rect(Rect2(wc.x - 2 + j, wc.y - 4 + j, 1, 9 - j * 2), arrow)
	# the reward chip at the far end
	var chip_h := 13.0
	var right := inner.end.x - 4.0
	var chip: Rect2
	if done:
		var word := "EARNED"
		var ww := UI.text_width(word, 8, "caps")
		chip = Rect2(right - (ww + 18.0), mid - floorf(chip_h * 0.5), ww + 18.0, chip_h)
		ci.draw_rect(chip, Color(0, 0, 0, 0.3))
		ci.draw_rect(chip, Color(UI.GOOD, 0.8), false, 1.0)
		_tick(ci, Vector2(chip.position.x + 4, mid - 3), UI.GOOD)
		UI.text(ci, Vector2(chip.position.x + 13, base), word, 8, UI.GOOD, "caps")
	elif locked:
		var word := "LOCKED"
		var ww := UI.text_width(word, 8, "caps")
		chip = Rect2(right - (ww + 18.0), mid - floorf(chip_h * 0.5), ww + 18.0, chip_h)
		ci.draw_rect(chip, Color(0, 0, 0, 0.3))
		ci.draw_rect(chip, Color(UI.DIM, 0.6), false, 1.0)
		_padlock(ci, Vector2(chip.position.x + 4, mid - 4), UI.DIM)
		UI.text(ci, Vector2(chip.position.x + 13, base), word, 8, UI.DIM, "caps")
	else:
		var amt := "+%d" % LearnProgress.PER
		var aw := UI.text_width(amt, 8, "caps")
		var coin := CreditCoin.height(10)
		chip = Rect2(right - (aw + coin + 11.0), mid - floorf(chip_h * 0.5), aw + coin + 11.0, chip_h)
		ci.draw_rect(chip, Color(0, 0, 0, 0.3))
		ci.draw_rect(chip, Color(UI.GOLD, 0.8), false, 1.0)
		CreditCoin.draw(ci, Vector2(chip.position.x + 4, mid - floorf(coin * 0.5)), 10)
		UI.text(ci, Vector2(chip.position.x + 6 + coin, base), amt, 8, UI.GOLD, "caps")
	# the name
	var tx := well.end.x + 8.0
	var tw := chip.position.x - 8.0 - tx
	UI.text_shadow(ci, Vector2(tx, base), Deck.fit(String(l.title), tw), 8, UI.DIM if locked else UI.TEXT, "caps", HORIZONTAL_ALIGNMENT_LEFT, tw, Color(UI.INK, 0.7))

## `text` (translated) in lines of the caps font no wider than `w`.
static func _wrap_caps(text: String, w: float) -> Array:
	text = Loc.t(text)
	var out: Array = []
	var line := ""
	for word: String in Loc.units(text):
		var trial := word if line == "" else line + Loc.gap() + word
		if UI.text_width(trial, 8, "caps") > w and line != "":
			out.append(line)
			line = word
		else:
			line = trial
	if line != "":
		out.append(line)
	return out

## A pixel tick in a 7 x 7 box.
static func _tick(ci: CanvasItem, at: Vector2, col: Color) -> void:
	var pts := [[6, 1], [5, 2], [4, 3], [3, 4], [2, 5], [1, 4], [0, 3], [6, 0], [5, 1], [4, 2], [3, 3], [2, 4], [1, 3]]
	for p in pts:
		ci.draw_rect(Rect2(at + Vector2(p[0], p[1]), Vector2.ONE), col)

# ------------------------------------------------------------------ picking
func _pick_category(cat: String) -> void:
	if cat == LearnWP.category:
		return
	Sfx.play("click")
	LearnWP.category = cat
	for c in cat_btns:
		(cat_btns[c] as Control).get_child(0).queue_redraw()
	var deck := find_child("PoolDeck", true, false) as CanvasItem
	if deck != null:
		deck.queue_redraw()
	_fill_list()
	LearnWP.selected = next_id if next_id != "" else String(LearnWP.in_category(cat)[0].id)
	scroller.scroll_vertical = 0

## A tap on a lane starts that lesson.
## (HOW TO PLAY goes in order: a locked lane only says which lesson opens it.)
func _select(id: String) -> void:
	var need := LearnWP.locked_by(id)
	if need != "":
		Sfx.play("error")
		Game.toast("FINISH %s TO UNLOCK" % LearnWP.title(need), UI.DIM)
		return
	LearnWP.selected = id
	_start()

## The lane last played (or the next one up) in view.
func _scroll_to_selected() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame   # (once the lanes are laid out)
	var id := LearnWP.selected if rows.has(LearnWP.selected) else next_id
	var b := rows.get(id) as Control
	if b != null and is_instance_valid(scroller):
		scroller.ensure_control_visible(b)

func _start() -> void:
	Sfx.play("confirm")
	LearnWP.start(LearnWP.selected)

func on_back() -> void:
	Sfx.play("back")
	Game.back("title")
