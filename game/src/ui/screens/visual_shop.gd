extends BaseScreen
## VISUAL UPGRADES (the Dynasty Hub's card): the program's presentation hub. Under the title, how far
## the whole program has come (PROGRAM PRESENTATION: X / Y UPGRADES, counted from VisualUpgrades);
## then a gallery of six cards, all on one screen (no scrolling): three rows of two. Each card is one
## big touch target that opens its own page (upgrade_detail.gd: the levels, previews, buying and
## wearing). A card's scene shows the level you're wearing; its state is LOCKED (the next purchase
## isn't possible yet: what it needs), AVAILABLE (it is, right now) or MAXED (everything owned).
## Polo Points pay for them, Store.looks owns them, every dynasty has them. More are in the Polo
## Points Shop. Back is always the Dynasty Hub.

var art_t := 2.0              # the cards' clock (stands still with Reduce Motion: the GOAL! frame)
var art_wait := 0.0
var cards: Array = []
var balance_label: Label = null   # the header's Polo Points number (PoloBalance)
var rival: PoloTeam = null   # the cards' other team (VisualUpgrades.preview_rival_id), read on every render
var picked := ""             # the card just tapped: its border lights while its page opens
var opened_at := 0           # (msec) when the gallery was drawn: a fresh purchase's segment fills from here

## The last purchase on a category's page ({id, seg, at}): its card's new segment fills in once on
## the way back to the gallery. Set by upgrade_detail.gd; nothing saved.
static var fresh := {}
const FILL_TIME := 0.45       # s a fresh segment takes to fill
const PICK_TIME := 0.09       # s a tapped card's border stays lit before its page opens

func _ready() -> void:
	c = Game.career
	if c == null:
		Game.goto("title")
		return
	back_target = "more"
	build("VISUAL UPGRADES", true, true)
	Store.state_changed.connect(_refresh)
	Store.products_updated.connect(_refresh)
	opened_at = Time.get_ticks_msec()
	_render()

func _exit_tree() -> void:
	if Store.state_changed.is_connected(_refresh):
		Store.state_changed.disconnect(_refresh)
	if Store.products_updated.is_connected(_refresh):
		Store.products_updated.disconnect(_refresh)

func _refresh() -> void:
	if is_inside_tree():
		_render()

func _render() -> void:
	for ch in body.get_children():
		ch.queue_free()
	for ch in header_right.get_children():
		header_right.remove_child(ch)   # (out of the tree now, so the new chips keep their names)
		ch.queue_free()
	header_right.add_child(_balance_box())
	header_right.add_child(_store_button())
	body.add_child(_summary())
	var v := UI.vbox(GAP)
	v.name = "UpgradeGrid"
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(v)
	cards = []
	rival = c.teams.get(VisualUpgrades.preview_rival_id(c))   # (only drawn: its colours, its logo)
	_upgrades(v)

## The header's balance, "1537 (coin)": a navy box with a blue edge, the amount and coin centred.
## Only shows the balance (never clickable); _render redraws it whenever Polo Points move.
func _balance_box() -> Control:
	var h := CreditCoin.height(16) + 2
	var p := PanelContainer.new()
	p.name = "PoloBalance"
	p.add_theme_stylebox_override("panel", UI.chunky(Deck.NAVY, UI.ACCENT, false, false, 6, 1, UI.BEVEL_NONE))
	p.custom_minimum_size = Vector2(0, maxi(18, h))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var amt := CreditCoin.widget(Wallet.yellow(c), 8, UI.GOLD)
	amt.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(centered(amt))
	_ignore_mouse(p)
	balance_label = amt.find_child("Amount", true, false)
	return p

## Career-only Polo Points (earned, or spent from the dynasty's own) send no Store signal, so the
## box checks the wallet each frame and updates its number the moment it moves. (A card's state
## hangs on the balance too: LOCKED / AVAILABLE, so the cards follow it.)
func _sync_balance() -> void:
	if c == null or not is_instance_valid(balance_label):
		return
	var t := CreditCoin.text(Wallet.yellow(c))
	if balance_label.text != t:
		balance_label.text = t
		for b: Control in cards:
			if is_instance_valid(b):
				b.queue_redraw()

## STORE (coin): the blue button that opens the Polo Points Shop.
func _store_button() -> Button:
	var b := Deck.button("STORE", func(): Game.goto("store"), "normal", 0, maxi(18, CreditCoin.height(16) + 2))
	CreditCoin.set_button(b, "STORE" + CreditCoin.TAG)
	b.name = "StoreButton"
	b.tooltip_text = "Polo Points Shop"
	return b

# ------------------------------------------------------------------ PROGRAM PRESENTATION
const SUMMARY_H := 13

## "PROGRAM PRESENTATION: X / Y UPGRADES", and a pip for every one of them, lit as owned. X and Y
## are counted from VisualUpgrades (never written down here), and redrawn after every purchase.
func summary_text() -> String:
	return "PROGRAM PRESENTATION: %d / %d UPGRADES" % [Store.looks.total_owned(), VisualUpgrades.total_buyable()]

func _summary() -> Control:
	var p := PanelContainer.new()
	p.name = "ProgramProgress"
	p.add_theme_stylebox_override("panel", UI.chunky(Deck.NAVY, UI.BORDER_HI, false, false, 5, 0, UI.BEVEL_NONE))
	p.custom_minimum_size = Vector2(0, SUMMARY_H)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UI.hbox(6)
	p.add_child(row)
	var l := UI.label(summary_text(), 8, UI.GOLD if Store.looks.total_owned() >= VisualUpgrades.total_buyable() else UI.TEXT, "caps")
	l.name = "ProgramText"
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	var pips := UI.canvas(0, 0, _paint_pips)
	pips.name = "ProgramPips"
	pips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(pips)
	_ignore_mouse(p)
	return p

## The pips: one a purchase, category by category, a gap between categories.
func _paint_pips(ci: Control) -> void:
	var lk := Store.looks
	var n := VisualUpgrades.total_buyable()
	var gaps := VisualUpgrades.CATS.size() - 1
	var pw := floorf(clampf((ci.size.x - gaps * 3.0 - (n - 1) * 1.0) / n, 3.0, 12.0))
	var total_w := n * pw + (n - 1) * 1.0 + gaps * 3.0
	var x := floorf(ci.size.x - total_w)
	var y := floorf(ci.size.y * 0.5) - 2
	for cd in VisualUpgrades.CATS:
		var id := String(cd.id)
		var lit := lk.owned_count(id)
		for k in VisualUpgrades.buyable_count(id):
			ci.draw_rect(Rect2(x, y, pw, 5), UI.INK)
			ci.draw_rect(Rect2(x + 1, y + 1, pw - 2, 3), UI.GOLD if k < lit else Deck.NAVY_HEAD.lightened(0.1))
			x += pw + 1
		x += 2

# ------------------------------------------------------------------ the cards
## The cards fill the page under the summary, each row an equal share (at 480 x 270, 1440 x 810
## on screen: about 72 px a row); never shorter than CARD_H. The scene is as tall as the card lets
## it be (never under ART_H), about 1.6 times as wide (never under ART_W).
const CARD_H := 66
const ART_W := 96
const ART_H := 58
const GAP := 4
## The rows, in pairs.
const ROWS := [["goal", "crowd"], ["arena", "pregame"], ["broadcast", "scoreboard"]]

## The art moves about ten times a second (never with Reduce Motion, never in a test).
func _process(dt: float) -> void:
	_sync_balance()
	if cards.is_empty() or not Juice.enabled():
		return
	art_t += dt
	art_wait -= dt
	if art_wait <= 0.0:
		art_wait = 0.1
		for b: Control in cards:
			b.queue_redraw()

## Six cards: what it is, how far you've come, tap anywhere on it for its page.
func _upgrades(v: VBoxContainer) -> void:
	var i := 0
	for ids: Array in ROWS:
		var row := UI.hbox(GAP + 1)
		row.name = "Row%d" % i
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(row)
		for id: String in ids:
			var card := _upgrade_card(VisualUpgrades.cat(id))
			row.add_child(card)
			cards.append(card)
			Juice.enter(card, i)
			i += 1

func _upgrade_card(cd: Dictionary) -> Control:
	var id := String(cd.id)
	var b := Deck.card(Vector2(0, CARD_H), func(ci: Control, r: Rect2, mode: String): _paint_card(ci, r, mode, cd), func(): open(id))
	b.name = "Upgrade_" + id
	b.set_meta("state", state(id))
	b.tooltip_text = String(cd.name)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return b

## A card tapped (Deck.card has played its click): its border lights gold for a moment, then its page.
func open(id: String) -> void:
	if picked != "":
		return   # (a second tap while the first opens)
	picked = id
	for b: Control in cards:
		b.queue_redraw()
	if Juice.enabled():
		await get_tree().create_timer(PICK_TIME).timeout
		if not is_inside_tree():
			return
	Game.goto("upgrade_detail", {"cat": id})

func state(id: String) -> String:
	return Store.looks.card_state(id, c)

## The card: its scene on the left, as big as the card allows; on the right its name, its line,
## LEVEL n / N with the segmented bar, and its status along the bottom.
func _paint_card(ci: Control, r: Rect2, mode: String, cd: Dictionary) -> void:
	var id := String(cd.id)
	var st := state(id)
	var locked := st == "LOCKED"
	var maxed := st == "MAXED"
	var hot := mode != "normal" or picked == id
	var down := mode == "down" or picked == id
	var box := Rect2(r.position + (Vector2(1, 2) if down else Vector2.ZERO), r.size - Vector2(1, 2))
	var fill: Color = Deck.NAVY.darkened(0.35) if locked else Deck.NAVY
	if mode == "hover":
		fill = fill.lightened(0.08)
	var edge: Color = UI.GOLD if (hot or maxed) else (Color(UI.BORDER_HI, 0.55) if locked else UI.BORDER)
	Deck.frame(ci, box, fill, edge, not down)
	if maxed:   # a second gold line just inside: the finished card
		_ring(ci, box.grow(-2), Color(UI.GOLD, 0.65))
	elif picked == id:
		_ring(ci, box.grow(-2), UI.GOLD)
	for k in 4:   # the corners
		var cx := box.position.x + (3.0 if k % 2 == 0 else box.size.x - 6.0)
		var cy := box.position.y + (box.size.y - 6.0 if k >= 2 else 3.0)
		var cc: Color = UI.GOLD if (st == "AVAILABLE" or maxed or hot) else edge
		ci.draw_rect(Rect2(cx, cy, 3, 1), cc)
		ci.draw_rect(Rect2(cx + (0 if k % 2 == 0 else 2), cy + (0 if k < 2 else -2), 1, 3), cc)
	# the scene: the level you're wearing
	var art := art_rect(box)
	Deck.frame(ci, art.grow(1), UI.INK, UI.GOLD if (hot or maxed) else (Color(UI.ACCENT, 0.5) if locked else UI.ACCENT))
	var team := c.team()
	UpgradeArt.draw(ci, id, art, art_t, team.c1, team.c2, team, rival, Store.looks.worn(id))
	if locked:   # muted, a padlock in its corner
		ci.draw_rect(art, Color(0.02, 0.05, 0.2, 0.42))
		var lr := Rect2(art.position + Vector2(2, 2), Vector2(13, 13))
		ci.draw_rect(lr, UI.INK)
		_padlock(ci, lr.position.x + 3, lr.position.y + 3, UI.DIM)
	elif st == "AVAILABLE":   # a gold tab on the scene: something to buy
		_upgrade_tab(ci, art)
	# the words
	var tx := art.end.x + 7
	var tw := box.end.x - tx - 6
	var y := _title(ci, tx, box.position.y + 4, tw, String(cd.name), UI.GOLD if not locked else UI.DIM.lerp(UI.GOLD, 0.5))
	var status_y := box.end.y - 8
	var level_y := status_y - 11
	_tagline(ci, tx, y + 5, tw, level_y - 10, id, UI.ACCENT if not locked else UI.DIM)
	_level_row(ci, tx, level_y, tw, id, st)
	_status(ci, tx, status_y, tw, id, st, hot)

## The scene's rect in a card's box.
static func art_rect(box: Rect2) -> Rect2:
	var ah := maxf(ART_H, floorf(box.size.y - 8.0))
	ah -= fmod(ah, 2.0)   # (even, so POOL ARENA's twice-size scenes land on whole pixels)
	var aw := clampf(floorf(ah * 1.6), ART_W, floorf(box.size.x * 0.46))
	aw -= fmod(aw, 2.0)
	return Rect2(box.position.x + 5, box.position.y + floorf((box.size.y - ah) * 0.5), aw, ah)

## A 1 px ring just inside `r`.
static func _ring(ci: Control, r: Rect2, col: Color) -> void:
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), col)
	ci.draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), col)
	ci.draw_rect(Rect2(r.position.x, r.position.y, 1, r.size.y), col)
	ci.draw_rect(Rect2(r.end.x - 1, r.position.y, 1, r.size.y), col)

## A padlock, 7 x 7, its top left at (x, y).
static func _padlock(ci: Control, x: float, y: float, col: Color) -> void:
	ci.draw_rect(Rect2(x + 1, y, 5, 1), col)
	ci.draw_rect(Rect2(x + 1, y, 1, 3), col)
	ci.draw_rect(Rect2(x + 5, y, 1, 3), col)
	ci.draw_rect(Rect2(x, y + 3, 7, 4), col)
	ci.draw_rect(Rect2(x + 3, y + 4, 1, 2), UI.INK)

## The AVAILABLE tab on a scene's top right: gold, an arrow up, pulsing gently.
func _upgrade_tab(ci: Control, art: Rect2) -> void:
	var lift := 1.0 if int(art_t * 2.5) % 2 == 0 else 0.0
	var tr := Rect2(art.end.x - 14, art.position.y + 1, 13, 12)
	ci.draw_rect(tr, UI.INK)
	ci.draw_rect(tr.grow(-1), UI.GOLD)
	for i in 4:   # the arrow up
		ci.draw_rect(Rect2(tr.position.x + 3 + i, tr.position.y + 6 - i - lift, 7 - i * 2, 1), UI.INK)
	ci.draw_rect(Rect2(tr.position.x + 5, tr.position.y + 6 - lift, 3, 3), UI.INK)

## The name in the big font: on one line if it fits `w`, else on two (split at the space that
## evens them best). Returns the y under it.
func _title(ci: Control, x: float, y: float, w: float, title: String, col: Color) -> float:
	if Deck.text_w(title, 16, "big") <= w or not title.contains(" "):
		Deck.shadow_text(ci, x, y + 7, Deck.fit(title, w, 16, "big"), 16, col, "big")
		return y + 15
	var words := title.split(" ")
	var cut := 1
	var best := INF
	for k in range(1, words.size()):
		var d := absf(Deck.text_w(" ".join(words.slice(0, k)), 16, "big") - Deck.text_w(" ".join(words.slice(k)), 16, "big"))
		if d < best:
			best = d
			cut = k
	Deck.shadow_text(ci, x, y + 7, Deck.fit(" ".join(words.slice(0, cut)), w, 16, "big"), 16, col, "big")
	Deck.shadow_text(ci, x, y + 19, Deck.fit(" ".join(words.slice(cut)), w, 16, "big"), 16, col, "big")
	return y + 26

## Its line, in as many lines of `w` as there's room for above `bottom` (the last one cut short
## with a dot if it runs over).
## (Its SHORT line when the whole one won't fit: never a line cut off mid-word.)
func _tagline(ci: Control, x: float, y: float, w: float, bottom: float, id: String, col: Color) -> void:
	var room := int((bottom - y) / 8.0) + 1
	var lines: Array = _lines(String(UpgradeArt.TAGS[id]).to_upper(), w)
	if lines.size() > room and SHORT.has(id):
		lines = _lines(String(SHORT[id]).to_upper(), w)
	for li in mini(lines.size(), room):
		var line: String = lines[li]
		if li == room - 1 and lines.size() > room:
			line = Deck.fit(" ".join(lines.slice(li)), w)
		Deck.text(ci, x, y + li * 8, line, 8, col)

## A shorter line for a card whose name takes two lines.
const SHORT := {
	"goal": "Every goal, a spectacle.",
	"crowd": "Pack the stands.",
	"arena": "Your home-pool edge.",
	"broadcast": "Prime-time TV looks.",
	"pregame": "A grand entrance.",
	"scoreboard": "The big board.",
}

## LEVEL n / N and the bar beside it: a segment a level, gold as far as you own, blue past it; the
## one you're wearing has a tick under it. MAXED: every segment gold with a shine.
func _level_row(ci: Control, x: float, y: float, w: float, id: String, st: String) -> void:
	var maxed := st == "MAXED"
	var t := progress(id)
	Deck.text(ci, x, y, t, 8, UI.GOLD if maxed else UI.TEXT)
	var bx := x + Deck.text_w(t) + 5
	segments(ci, Rect2(bx, y - 3, x + w - bx, 7), id, maxed)

## The segmented bar in `r`; a fresh purchase's segment fills in from the left (FILL_TIME).
func segments(ci: Control, r: Rect2, id: String, maxed: bool) -> void:
	var lit: Array = lit_segments(id)
	var n := lit.size()
	var sw := floorf((r.size.x - (n - 1) * 2.0) / n)
	if sw < 3:
		return
	var worn := worn_segment(id)
	for k in n:
		var seg := Rect2(r.position.x + k * (sw + 2), r.position.y, sw, r.size.y - 1)
		ci.draw_rect(seg, UI.INK)
		var inner := seg.grow(-1)
		ci.draw_rect(inner, Deck.NAVY_HEAD.lightened(0.12))
		if lit[k]:
			var part := fill_part(id, k)
			var lr := Rect2(inner.position, Vector2(floorf(inner.size.x * part), inner.size.y))
			ci.draw_rect(lr, UI.GOLD)
			ci.draw_rect(Rect2(lr.position, Vector2(lr.size.x, 1)), Color("ffe98a") if maxed else Color(1, 1, 1, 0.35))
			if part < 1.0 and part > 0.0:
				ci.draw_rect(Rect2(lr.end.x - 1, inner.position.y, 1, inner.size.y), UI.TEXT)
		if k == worn:
			ci.draw_rect(Rect2(seg.position.x + floorf(sw * 0.5) - 2, seg.end.y + 1, 4, 1), UI.TEXT)

## How far segment `k` of `id` is filled (1 unless it's the one just bought, filling in).
func fill_part(id: String, k: int) -> float:
	if fresh.is_empty() or String(fresh.get("id", "")) != id or int(fresh.get("seg", -1)) != k:
		return 1.0
	if not Juice.enabled():
		return 1.0
	var since := (Time.get_ticks_msec() - maxi(opened_at, int(fresh.get("at", 0)))) / 1000.0 - 0.15
	if since >= FILL_TIME:
		fresh = {}
		return 1.0
	return clampf(since / FILL_TIME, 0.0, 1.0)

## The bar's segments, lit or not. GOAL CELEBRATIONS and POOL ARENA: one for each bought level (1-3,
## any order for the celebrations); the others: one a level, the free first one always lit.
static func lit_segments(id: String) -> Array:
	var lk := Store.looks
	var out: Array = []
	if id == "goal":
		for n in range(VisualUpgrades.CONFETTI, VisualUpgrades.FIREWORKS + 1):
			out.append(lk.owns_celeb(n))
	elif id == "arena":
		for n in range(VisualUpgrades.ARENA_TEAM, VisualUpgrades.ARENA_CHAMPIONSHIP + 1):
			out.append(lk.owns_arena(n))
	else:
		for n in VisualUpgrades.top(id):
			out.append(n < lk.level(id))
	return out

## The segment of the level worn (-1: the free one that has none, GOAL's CLASSIC, ARENA's LEVEL 0).
static func worn_segment(id: String) -> int:
	var w := Store.looks.worn(id)
	return w - 2 if id == "goal" or id == "arena" else w - 1

## The segment a level of `id` lights (its page's Tier_n).
static func segment_of(id: String, n: int) -> int:
	return n - 2 if id == "goal" or id == "arena" else n - 1

## The bottom line: AVAILABLE "UPGRADE  125 (coin)", LOCKED a padlock and what it needs, MAXED
## "MAX LEVEL"; an arrow at the right on every card (it's all one button).
func _status(ci: Control, x: float, y: float, w: float, id: String, st: String, hot: bool) -> void:
	var lk := Store.looks
	var nudge := 1.0 if (hot or int(art_t * 3.0) % 2 == 0) else 0.0
	var ax := x + w - 5
	for i in 4:   # the arrow
		ci.draw_rect(Rect2(ax + nudge + i, y - 3 + i, 1, 7 - i * 2), UI.GOLD if st != "LOCKED" or hot else UI.DIM)
	var room := ax - x - 4
	match st:
		"MAXED":
			_star(ci, x, y - 3)
			Deck.text(ci, x + 9, y, "MAX LEVEL", 8, UI.GOLD)
		"AVAILABLE":
			var label := "BUY" if id == "goal" or id == "arena" else "UPGRADE"
			Deck.text(ci, x, y, label, 8, UI.GOLD)
			_price(ci, x + Deck.text_w(label) + 5, y, lk.next_cost(id), UI.TEXT)
		_:
			_padlock(ci, x, y - 4, UI.DIM)
			var why := lk.next_block(id, c)
			if why == "NOT ENOUGH POLO POINTS":
				var need := lk.next_cost(id)
				var t := "NEED"
				Deck.text(ci, x + 10, y, t, 8, UI.DIM)
				var px := x + 10 + Deck.text_w(t) + 4
				_price(ci, px, y, need, UI.DIM)
				var short := need - Wallet.yellow(c)
				var more := "(%d MORE)" % short
				var mx := px + Deck.text_w(str(need)) + CreditCoin.GAP + CreditCoin.height(16) + 4
				if short > 0 and mx + Deck.text_w(more) <= x + room:
					Deck.text(ci, mx, y, more, 8, Color(UI.DIM, 0.7))
			else:
				Deck.text(ci, x + 10, y, Deck.fit("COMING SOON" if why == "COMING IN A LATER UPDATE" else why, room - 10), 8, UI.DIM)

## A little gold star, 7 x 7.
static func _star(ci: Control, x: float, y: float) -> void:
	ci.draw_rect(Rect2(x + 3, y, 1, 7), UI.GOLD)
	ci.draw_rect(Rect2(x, y + 2, 7, 2), UI.GOLD)
	ci.draw_rect(Rect2(x + 1, y + 4, 2, 2), UI.GOLD)
	ci.draw_rect(Rect2(x + 4, y + 4, 2, 2), UI.GOLD)

## A price: its number and the Polo Points coin.
static func _price(ci: Control, x: float, y: float, n: int, col: Color) -> void:
	var t := str(n)
	Deck.text(ci, x, y, t, 8, col)
	var coin := CreditCoin.height(16)
	ci.draw_texture_rect(CreditCoin.texture(16), Rect2(Vector2(x + Deck.text_w(t) + CreditCoin.GAP, roundf(y - 2 - coin * 0.5)), Vector2(coin, coin)), false)

## Everything in it owned (Goal Celebrations: all three bought, whatever order).
func _maxed(id: String) -> bool:
	return Store.looks.maxed(id)

## LEVEL n / N as the category's page counts (GOAL CELEBRATIONS: how many owned; POOL ARENA from
## LEVEL 0, the free CLASSIC POOL).
func progress(id: String) -> String:
	var lk := Store.looks
	if id == "goal":
		return "%d / %d OWNED" % [lk.owned_count(id), VisualUpgrades.buyable_count(id)]
	if id == "arena":
		return "LEVEL %d / %d" % [lk.owned_count(id), VisualUpgrades.buyable_count(id)]
	return "LEVEL %d / %d" % [lk.level(id), VisualUpgrades.top(id)]

## `t` in lines of at most `w` px, whole words.
static func _lines(t: String, w: float) -> Array:
	t = Loc.t(t)   # (the player's LANGUAGE: translated whole, then wrapped)
	var out: Array = []
	var line := ""
	for word: String in Loc.units(t):
		var next := word if line == "" else line + Loc.gap() + word
		if Deck.text_w(next) <= w or line == "":
			line = next
		else:
			out.append(line)
			line = word
	out.append(line)
	return out
