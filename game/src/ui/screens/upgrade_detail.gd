extends "res://src/ui/screens/visual_lab.gd"
## One visual upgrade's page (a card in visual_shop.gd's gallery): the big preview window, what the
## selected level is, and its levels along the bottom. The window is VISUAL UPGRADE TESTING's own
## stage, so a preview is the real effect at that level, owned or not: nothing spent, no real
## match, nothing saved. Buying and wearing go through Store as ever: one level at a time, a
## confirmation first, any owned level worn for free. Back is the gallery.
## POOL ARENA: LEVEL 0-3, bought outright in any order (a level owns every one below it) as Goal
## Celebrations are; picking a level shows your home pool at it (the real drawing, ArenaArt) in the
## same framing whatever the level: FULL ARENA (the whole building) or GAME VIEW (a match's camera),
## one button between them; PREVIEW plays the pregame reveal. Previewing never buys or equips
## anything, and nothing's written over the stage.
## On the window's corner, a badge says what you're looking at: EQUIPPED, OWNED, or PREVIEW (not yours yet).
## The panel opens on LEVEL n / N and its segmented bar, then what's NEXT and its price (or MAX
## LEVEL REACHED). A purchase lights its level card, fills its segment, counts the Polo Points
## down, plays the new level, and tells the gallery to fill its card's segment too.

const AUTO := ["goal", "crowd", "broadcast", "scoreboard"]   # short enough to play when a level's picked
const INFO_W := 172
const TIER_H := 50
const CELEB_H := 54
## A celebration card's frame, Level 0 to 3: plainer to grander (no padlocks: none is locked).
const CELEB_EDGE := [Color("5b6b8c"), Color("4fc3ff"), Color("b78bff"), Color("ffd83d")]

static var open_cat := "goal"     # (back from the store: the same page)

const Shop := preload("res://src/ui/screens/visual_shop.gd")
const FLASH_MS := 900             # a level card just bought glows this long
const FILL_TIME := 0.45           # s its segment takes to fill

var sel := 1                      # the level selected
var played := false               # it's been shown: PREVIEW says PREVIEW AGAIN
var info: VBoxContainer
var tier_row: HBoxContainer
var badge: PanelContainer         # PREVIEW / OWNED / EQUIPPED, over the window
var flash_n := 0                  # the level card just bought (0: none)
var flash_at := 0                 # (msec) when

func lab_title() -> String:
	return String(VisualUpgrades.cat(open_cat).name)

func setup(params: Dictionary) -> void:
	open_cat = String(params.get("cat", open_cat))

func _ready() -> void:
	super()
	for r: Control in rows_ui:
		r.visible = false
	for i in VisualUpgrades.CATS.size():
		if String(VisualUpgrades.CATS[i].id) == open_cat:
			cat_i = i
	game_i = 3   # the biggest game there is: every level at its best
	header_right.add_child(credits_chip())
	# the window and the panel, the levels below
	var top := UI.hbox(4)
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(top)
	var window := UI.panel(UI.INK, UI.GOLD)
	window.name = "PreviewWindow"
	window.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	window.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top.add_child(window)
	stage_cv.get_parent().remove_child(stage_cv)
	window.add_child(stage_cv)
	var over := MarginContainer.new()
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["right", "bottom"]:   # (bottom right: clear of the scoreboards and the status line)
		over.add_theme_constant_override("margin_" + side, 3)
	window.add_child(over)
	badge = PanelContainer.new()
	badge.name = "PreviewBadge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_horizontal = Control.SIZE_SHRINK_END
	badge.size_flags_vertical = Control.SIZE_SHRINK_END
	over.add_child(badge)
	var side := UI.panel(Deck.NAVY, UI.BORDER)
	side.custom_minimum_size = Vector2(INFO_W, 0)
	top.add_child(side)
	info = UI.vbox(2)
	info.name = "LevelInfo"
	side.add_child(info)
	tier_row = UI.hbox(3)
	tier_row.name = "Tiers"
	body.add_child(tier_row)
	Store.state_changed.connect(_refresh)
	sel = Store.looks.worn(cat_id())
	_refresh()
	_first.call_deferred()

func _first() -> void:
	select(sel)

## POOL ARENA: four levels from 0, bought outright (level `sel` - 1: 0 CLASSIC POOL .. 3 CHAMPIONSHIP).
func is_arena() -> bool:
	return cat_id() == "arena"

func show_status() -> bool:
	return not is_arena()

## POOL ARENA's previews show the venue alone: an empty pool, no players, no ball (a match, and
## Developer Mode's VISUAL UPGRADE TESTING, still have them).
func show_players() -> bool:
	return not is_arena()

## The page's GAME VIEW, with no attack to follow: a match's camera on the far side at midfield
## (the bleachers, the far wall, the coping and the water), the same at every level.
func arena_game_focus() -> Vector2:
	return Vector2(Geo.HALF, 2.0) if is_arena() else super()

## PREGAME ARENA REVEAL on or off: saved with the settings at once, read when a match starts.
func toggle_reveal() -> void:
	Game.settings.arena_reveal = not bool(Game.settings.get("arena_reveal", true))
	Game.save_settings()
	Sfx.play("confirm")
	_refresh()

func arena_reveal_done() -> void:
	_refresh()

## FULL ARENA <-> GAME VIEW (stopping a reveal where it is: on the view picked).
func toggle_arena_view() -> void:
	arena_view = "game" if arena_view == "full" else "full"
	reveal_t = -1.0
	_refresh()

## GOAL CELEBRATIONS: four separate celebrations (level `sel` - 1: 0 CLASSIC .. 3 FIREWORKS).
func is_goal() -> bool:
	return cat_id() == "goal"

## Goal Celebrations' previews show the celebration alone: no GOAL! strip, no BAR-DOWN! (a
## match still has both; play_lab.callouts).
func callouts() -> bool:
	return not is_goal()

## A cost's "the coin": its number and the Polo Points coin.
static func price_text(n: int) -> String:
	return CreditCoin.tag(n)

func _exit_tree() -> void:
	if Store.state_changed.is_connected(_refresh):
		Store.state_changed.disconnect(_refresh)

func on_back() -> void:
	Sfx.play("back")
	Sfx.crowd(0.0)
	Game.back("visual_shop")

## The stands as a big game has them, so a level shows all it can do. POOL ARENA: the stands as your
## own CROWD ATMOSPHERE level has them (the two are separate: buying an arena never fills a seat).
func lab_style() -> Dictionary:
	if is_arena():
		return CrowdArt.style(CrowdArt.level_for(Store.looks.worn("crowd")), us, them, false, lab_crowd(), calm or HotFire.calm(), 0, LAB_SEED)
	return CrowdArt.style(lv, us, them, false, lab_crowd(), calm or HotFire.calm(), 1, LAB_SEED) if cat_id() == "crowd" else {}

## TAP TO SKIP, on the window.
func _input(event: InputEvent) -> void:
	if cine != null and event is InputEventMouseButton and event.pressed and stage_cv.get_global_rect().has_point(event.position):
		skip_preview()

func skip_preview() -> void:
	test_skip()
	_labels()

## LOCKED, AVAILABLE (the next to buy), UNLOCKED or EQUIPPED. Goal Celebrations: PURCHASE, OWNED
## or EQUIPPED (any one can be bought, whatever's owned: nothing is ever locked).
func tier_state(n: int) -> String:
	var lk := Store.looks
	if is_goal():
		if lk.worn_celeb() == n - 1:
			return "EQUIPPED"
		return "OWNED" if lk.owns_celeb(n - 1) else "PURCHASE"
	if is_arena():
		if lk.worn_arena() == n - 1:
			return "EQUIPPED"
		return "OWNED" if lk.owns_arena(n - 1) else "PURCHASE"
	if lk.worn(cat_id()) == n:
		return "EQUIPPED"
	if n <= lk.level(cat_id()):
		return "UNLOCKED"
	return "AVAILABLE" if n == lk.level(cat_id()) + 1 else "LOCKED"

## Picks a level: its description, and its preview when that's a short one.
func select(n: int) -> void:
	sel = n
	played = false
	_stop()
	lv = n
	_labels()
	_refresh()
	if cat_id() in AUTO:
		play_level()
	else:
		settled()

func _stop() -> void:
	reveal_t = -1.0
	cine = null
	bc = null
	queue.clear()
	goal_run = false

## PREVIEW / PREVIEW AGAIN: the real thing at the selected level, from the top.
func play_level() -> void:
	_stop()
	lv = sel
	if cat_id() == "crowd":
		cheer = 1.6
	preview()
	played = true
	_refresh()

func _refresh() -> void:
	if not is_inside_tree() or info == null:
		return
	for ch in header_right.get_children():
		header_right.remove_child(ch)
		ch.queue_free()
	header_right.add_child(credits_chip())
	_tiers()
	_info()
	_badge()

func _tiers() -> void:
	for ch in tier_row.get_children():
		tier_row.remove_child(ch)
		ch.queue_free()
	for i in VisualUpgrades.top(cat_id()):
		var n: int = i + 1
		var b := Deck.card(Vector2(0, CELEB_H if is_goal() or is_arena() else TIER_H), func(ci: Control, r: Rect2, mode: String): _paint_any(ci, r, mode, n), func(): select(n))
		b.name = "Tier_%d" % n
		b.set_meta("state", tier_state(n))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tier_row.add_child(b)

func _paint_any(ci: Control, r: Rect2, mode: String, n: int) -> void:
	if is_goal():
		_paint_celeb(ci, r, mode, n)
	elif is_arena():
		_paint_arena(ci, r, mode, n)
	else:
		_paint_tier(ci, r, mode, n)
	var a := flash_left() if n == flash_n else 0.0
	if a > 0.0:   # just bought: a gold glow fading out, NEW! on its corner
		var box := Rect2(r.position, r.size - Vector2(1, 2))
		ci.draw_rect(box.grow(-1), Color(UI.GOLD, 0.28 * a))
		Shop._ring(ci, box, Color(UI.GOLD, a))
		Shop._ring(ci, box.grow(-1), Color(UI.GOLD, a))
		var tw := Deck.text_w("NEW!") + 6
		ci.draw_rect(Rect2(box.end.x - tw - 3, box.position.y + 3, tw, 10), Color(UI.GOLD, a))
		Deck.text(ci, box.end.x - tw, box.position.y + 8, "NEW!", 8, Color(UI.INK, a))

func _paint_tier(ci: Control, r: Rect2, mode: String, n: int) -> void:
	var st := tier_state(n)
	var picked := n == sel
	var top_tier := n == VisualUpgrades.top(cat_id())
	var down := mode == "down"
	var box := Rect2(r.position + (Vector2(1, 2) if down else Vector2.ZERO), r.size - Vector2(1, 2))
	var fill: Color = Deck.NAVY_HEAD.lightened(0.14) if picked else (Deck.NAVY_HEAD if st != "LOCKED" else Deck.NAVY)
	var edge: Color = UI.GOLD if (picked or mode == "hover" or top_tier) else UI.BORDER
	Deck.frame(ci, box, fill, edge, not down)
	if picked:   # the selected one: a second line, and a notch up to its description
		ci.draw_rect(Rect2(box.position + Vector2(2, 2), Vector2(box.size.x - 4, 1)), UI.GOLD)
		ci.draw_rect(Rect2(box.position + Vector2(2, box.size.y - 3), Vector2(box.size.x - 4, 1)), UI.GOLD)
	if top_tier:   # the ultimate tier's corners
		for k in 2:
			ci.draw_rect(Rect2(box.position + Vector2(3 if k == 0 else box.size.x - 8, 4), Vector2(5, 2)), UI.GOLD)
	var x := box.position.x + 6
	var y := box.position.y
	var tier: Array = VisualUpgrades.cat(cat_id()).tiers[n - 1]
	var sy := y + 39
	if named():   # (the level's own name as the title, no LEVEL n)
		Deck.shadow_text(ci, x, y + 13, String(tier[0]), 16, UI.GOLD if st != "LOCKED" else UI.DIM, "big", 0, box.size.x - 11)
		sy = y + 32
	else:
		Deck.shadow_text(ci, x, y + 13, "LEVEL %d" % n, 16, UI.GOLD if st != "LOCKED" else UI.DIM, "big")
		var short: String = tier[2] if tier.size() > 2 else tier[0]   # (a name too long for the card)
		Deck.text(ci, x, y + 26, Deck.fit(short, box.size.x - 11), 8, UI.TEXT if st != "LOCKED" else UI.DIM)
	match st:
		"EQUIPPED":
			_pill(ci, x, sy, "EQUIPPED", UI.GOLD, UI.INK)
		"UNLOCKED":
			_pill(ci, x, sy, "UNLOCKED", UI.ACCENT, UI.INK)
		_:
			var price := str(VisualUpgrades.price_of(cat_id(), n))
			var col := UI.TEXT if st == "AVAILABLE" else UI.DIM
			if st == "LOCKED":   # the padlock
				ci.draw_rect(Rect2(x + 1, sy - 5, 5, 2), col)
				ci.draw_rect(Rect2(x, sy - 3, 7, 6), col)
			var at := x + (10.0 if st == "LOCKED" else 0.0)
			Deck.text(ci, at, sy, price, 8, col)
			var coin := CreditCoin.height(16)
			ci.draw_texture_rect(CreditCoin.texture(16), Rect2(Vector2(at + Deck.text_w(price) + CreditCoin.GAP, roundf(sy - 2 - coin * 0.5)), Vector2(coin, coin)), false)

## Levels shown by their names alone, never "LEVEL n" (PREGAME PRESENTATION).
func named() -> bool:
	return cat_id() == "pregame"

## Level `n`'s name in this category.
func tier_name(n: int) -> String:
	return String(VisualUpgrades.cat(cat_id()).tiers[n - 1][0])

func _pill(ci: Control, x: float, y: float, t: String, fill: Color, ink: Color) -> void:
	ci.draw_rect(Rect2(x, y - 5, Deck.text_w(t) + 6, 10), fill)
	Deck.text(ci, x + 3, y, t, 8, ink)

func _info() -> void:
	for ch in info.get_children():
		info.remove_child(ch)
		ch.queue_free()
	if is_goal():
		_celeb_card()
		return
	if is_arena():
		_arena_card()
		return
	var id := cat_id()
	var lk := Store.looks
	var tier: Array = VisualUpgrades.cat(id).tiers[sel - 1]
	var st := tier_state(sel)
	info.add_child(_progress_row())
	info.add_child(_next_row())
	var worn := UI.label("EQUIPPED: %s" % tier_name(lk.worn(id)) if named() else "WEARING LEVEL %d" % lk.worn(id), 8, UI.DIM, "caps")
	worn.name = "Wearing"
	info.add_child(worn)
	var head := UI.label(String(tier[0]) if named() else "LEVEL %d: %s" % [sel, tier[0]], 8, UI.GOLD, "caps")
	head.name = "LevelHead"
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.custom_minimum_size = Vector2(INFO_W - 12, 0)
	info.add_child(head)
	var d := para(String(tier[1]), UI.TEXT, INFO_W - 12)
	d.name = "LevelDesc"
	info.add_child(d)
	var gap := UI.spacer(0, 0)
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(gap)
	if st == "LOCKED":
		info.add_child(UI.label("PREVIEW AVAILABLE", 8, UI.ACCENT, "caps"))
	var pv := UI.button("PREVIEW AGAIN" if played else ("PREVIEW" if named() else "PREVIEW LEVEL %d" % sel), play_level, "ghost", 0, 18)
	pv.name = "DetailPreview"
	info.add_child(pv)
	info.add_child(_action(st))

## The one thing this level can do now.
func _action(st: String) -> Button:
	var id := cat_id()
	var lk := Store.looks
	var b := UI.button("", func(): _act(st), "primary", 0, 20)
	b.name = "DetailAction"
	match st:
		"EQUIPPED":
			b.text = "EQUIPPED"
			b.disabled = true
		"UNLOCKED":
			b.text = "EQUIP" if named() else "EQUIP LEVEL %d" % sel
		"LOCKED":
			b.text = "UNLOCK LEVEL %d FIRST" % (lk.level(id) + 1)
			b.disabled = true
		_:
			if lk.tier_block(id, c) == "COMING IN A LATER UPDATE":
				b.text = "COMING IN A LATER UPDATE"
				b.disabled = true
			else:
				CreditCoin.set_button(b, "UNLOCK  " + CreditCoin.tag(lk.next_price(id)))
	return b

func _act(st: String) -> void:
	if is_goal():
		_celeb_act(st)
		return
	if is_arena():
		_arena_act(st)
		return
	var id := cat_id()
	if st == "UNLOCKED":
		Store.equip_level(id, sel)
		Sfx.play("confirm")
		return
	var n := Store.looks.level(id) + 1
	var price := Store.looks.next_price(id)
	var why := Store.looks.tier_block(id, c)
	if why == "NOT ENOUGH POLO POINTS":
		StorePrompt.need(c, price, String(VisualUpgrades.cat(id).name), Callable())
		return
	if why != "":
		Game.toast(why, UI.WARN)
		return
	var what := "BUY %s?" % tier_name(n) if named() else "UNLOCK %s LEVEL %d?" % [VisualUpgrades.cat(id).name, n]
	Game.dialog(what, "COST: %s\nYOU HAVE: %s" % [CreditCoin.tag(price), CreditCoin.tag(c.wallet())], [
		["CANCEL", Callable(), "ghost"],
		["CONFIRM", func(): do_buy(id), "primary"]])

## The confirmed purchase: says it's done only once it is.
func do_buy(id: String) -> void:
	var was := PointsReward.shown_balance(c)
	var why := Store.buy_tier(id)
	if why == "":
		bought(Store.looks.level(id), was)
		Game.toast("%s UNLOCKED AND EQUIPPED" % tier_name(Store.looks.level(id)) if named() else "LEVEL %d UNLOCKED" % Store.looks.level(id), UI.GOLD)
	else:
		Game.toast(why, UI.WARN)

# ------------------------------------------------------------------ GOAL CELEBRATIONS
## A celebration's card along the bottom: its little scene, LEVEL n, its name, and what it is to
## you (EQUIPPED, OWNED, or PURCHASE and its price). The frame grows grander with the level.
func _paint_celeb(ci: Control, r: Rect2, mode: String, n: int) -> void:
	var lvl := n - 1
	var st := tier_state(n)
	var picked := n == sel
	var down := mode == "down"
	var box := Rect2(r.position + (Vector2(1, 2) if down else Vector2.ZERO), r.size - Vector2(1, 2))
	var edge: Color = UI.GOLD if (picked or mode == "hover") else CELEB_EDGE[lvl]
	Deck.frame(ci, box, Deck.NAVY_HEAD.lightened(0.14) if picked else Deck.NAVY_HEAD, edge, not down)
	if picked:
		ci.draw_rect(Rect2(box.position + Vector2(2, 2), Vector2(box.size.x - 4, 1)), UI.GOLD)
		ci.draw_rect(Rect2(box.position + Vector2(2, box.size.y - 3), Vector2(box.size.x - 4, 1)), UI.GOLD)
	for k in lvl:   # prestige: a pip a level
		ci.draw_rect(Rect2(box.end.x - 8 - k * 5, box.position.y + 5, 3, 3), CELEB_EDGE[lvl])
	if lvl == VisualUpgrades.FIREWORKS:   # the premium one's corners
		for k in 2:
			ci.draw_rect(Rect2(box.position + Vector2(3 if k == 0 else box.size.x - 8, box.size.y - 6), Vector2(5, 2)), UI.GOLD)
	var icon := Rect2(box.position + Vector2(5, 5), Vector2(28, 26))
	Deck.frame(ci, icon.grow(1), UI.INK, CELEB_EDGE[lvl])
	var team := c.team() if c != null else us
	UpgradeArt.celeb_icon(ci, icon, lvl, art_clock(), team.c1, team.c2)
	var x := icon.end.x + 5
	var y := box.position.y
	Deck.shadow_text(ci, x, y + 13, "LEVEL %d" % lvl, 16, UI.GOLD, "big")
	var tier: Array = VisualUpgrades.cat("goal").tiers[lvl]
	Deck.text(ci, x, y + 26, Deck.fit(String(tier[2]), box.end.x - x - 4), 8, UI.TEXT)
	var px := box.position.x + 5
	var sy := y + 42
	match st:
		"EQUIPPED":
			_pill(ci, px, sy, "EQUIPPED", UI.GOLD, UI.INK)
		"OWNED":
			_pill(ci, px, sy, "OWNED", UI.ACCENT, UI.INK)
		_:
			_pill(ci, px, sy, "PURCHASE", UI.TEXT, UI.INK)
			var price := str(VisualUpgrades.celeb_price(lvl))
			var at := px + Deck.text_w("PURCHASE") + 11
			Deck.text(ci, at, sy, price, 8, UI.TEXT)
			var coin := CreditCoin.height(16)
			ci.draw_texture_rect(CreditCoin.texture(16), Rect2(Vector2(at + Deck.text_w(price) + CreditCoin.GAP, roundf(sy - 2 - coin * 0.5)), Vector2(coin, coin)), false)

## The cards' little scenes' clock (standing still with Reduce Motion).
func art_clock() -> float:
	return t if Juice.enabled() else 2.0

## The selected celebration: what it is, where you stand with it, PREVIEW, and PURCHASE / EQUIP.
func _celeb_card() -> void:
	var lk := Store.looks
	var lvl := sel - 1
	var tier: Array = VisualUpgrades.cat("goal").tiers[lvl]
	var st := tier_state(sel)
	info.add_child(_progress_row())
	info.add_child(_next_row())
	var worn := UI.label("EQUIPPED: %s" % VisualUpgrades.celeb_name(lk.worn_celeb()), 8, UI.DIM, "caps")
	worn.name = "Wearing"
	worn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	worn.custom_minimum_size = Vector2(INFO_W - 12, 0)
	info.add_child(worn)
	var head := UI.label("LEVEL %d: %s" % [lvl, tier[0]], 8, UI.GOLD, "caps")
	head.name = "LevelHead"
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.custom_minimum_size = Vector2(INFO_W - 12, 0)
	info.add_child(head)
	var d := para(String(tier[1]), UI.TEXT, INFO_W - 12)
	d.name = "LevelDesc"
	info.add_child(d)
	var gap := UI.spacer(0, 0)
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(gap)
	var pv := UI.button("PREVIEW AGAIN" if played else "PREVIEW", play_level, "ghost", 0, 18)
	pv.name = "DetailPreview"
	info.add_child(pv)
	var b := UI.button("", func(): _act(st), "primary", 0, 20)
	b.name = "DetailAction"
	match st:
		"EQUIPPED":
			b.text = "EQUIPPED"
			b.disabled = true
		"OWNED":
			b.text = "EQUIP"
		_:
			CreditCoin.set_button(b, "PURCHASE  " + CreditCoin.tag(VisualUpgrades.celeb_price(lvl)))
	info.add_child(b)

func _celeb_act(st: String) -> void:
	var lvl := sel - 1
	if st == "OWNED":
		Store.equip_celeb(lvl)
		Sfx.play("confirm")
		Game.toast("%s EQUIPPED" % VisualUpgrades.celeb_name(lvl), UI.GOLD)
		return
	if st != "PURCHASE":
		return
	var price := VisualUpgrades.celeb_price(lvl)
	var why := Store.looks.celeb_block(lvl, c)
	if why == "NOT ENOUGH POLO POINTS":
		StorePrompt.need(c, price, VisualUpgrades.celeb_name(lvl), Callable())
		return
	if why != "":
		Game.toast(why, UI.WARN)
		return
	Game.dialog("BUY %s?" % VisualUpgrades.celeb_name(lvl), "COST: %s\nYOU HAVE: %s" % [CreditCoin.tag(price), CreditCoin.tag(c.wallet())], [
		["CANCEL", Callable(), "ghost"],
		["CONFIRM", func(): do_buy_celeb(lvl), "primary"]])

## The confirmed purchase: says it's done only once it is (and wears it).
func do_buy_celeb(lvl: int) -> void:
	var was := PointsReward.shown_balance(c)
	var why := Store.buy_celeb(lvl)
	if why == "":
		bought(lvl + 1, was)
		Game.toast("%s UNLOCKED AND EQUIPPED" % VisualUpgrades.celeb_name(lvl), UI.GOLD)
	else:
		Game.toast(why, UI.WARN)

var _art_wait := 0.0

## The celebration and arena cards' scenes move about ten times a second (never with Reduce Motion).
func lab_tick(dt: float) -> void:
	super(dt)
	if flash_n > 0 and tier_row != null:   # a purchase's glow and its segment filling
		for b in tier_row.get_children():
			(b as Control).queue_redraw()
		var pr := info.find_child("LevelProgress", true, false) as Control if info != null else null
		if pr != null:
			pr.queue_redraw()
		if flash_left() <= 0.0:
			flash_n = 0
	if not (is_goal() or is_arena()) or tier_row == null or not Juice.enabled():
		return
	_art_wait -= dt
	if _art_wait <= 0.0:
		_art_wait = 0.1
		for b in tier_row.get_children():
			(b as Control).queue_redraw()

# ------------------------------------------------------------------ POOL ARENA
## A 1 px ring just round `r`.
static func _ring_px(ci: Control, r: Rect2, col: Color) -> void:
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), col)
	ci.draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), col)
	ci.draw_rect(Rect2(r.position.x, r.position.y, 1, r.size.y), col)
	ci.draw_rect(Rect2(r.end.x - 1, r.position.y, 1, r.size.y), col)

## An arena level's card along the bottom: its little arena, LEVEL n, its name, and what it is to
## you (EQUIPPED, OWNED, or PURCHASE and its price; LEVEL 0 is FREE). Grander frames up the levels.
func _paint_arena(ci: Control, r: Rect2, mode: String, n: int) -> void:
	var lvl := n - 1
	var st := tier_state(n)
	var picked := n == sel
	var down := mode == "down"
	var box := Rect2(r.position + (Vector2(1, 2) if down else Vector2.ZERO), r.size - Vector2(1, 2))
	var edge: Color = UI.GOLD if (picked or mode == "hover") else CELEB_EDGE[lvl]
	Deck.frame(ci, box, Deck.NAVY_HEAD.lightened(0.2) if picked else Deck.NAVY_HEAD, edge, not down)
	if picked:   # the one on the stage: a second gold line inside, a gold ring round it
		ci.draw_rect(Rect2(box.position + Vector2(2, 2), Vector2(box.size.x - 4, 1)), UI.GOLD)
		ci.draw_rect(Rect2(box.position + Vector2(2, box.size.y - 3), Vector2(box.size.x - 4, 1)), UI.GOLD)
		_ring_px(ci, box.grow(1), Color(UI.GOLD, 0.55))
	for k in lvl:   # prestige: a pip a level
		ci.draw_rect(Rect2(box.end.x - 8 - k * 5, box.position.y + 5, 3, 3), CELEB_EDGE[lvl])
	if lvl == VisualUpgrades.ARENA_CHAMPIONSHIP:
		for k in 2:
			ci.draw_rect(Rect2(box.position + Vector2(3 if k == 0 else box.size.x - 8, box.size.y - 6), Vector2(5, 2)), UI.GOLD)
	var icon := Rect2(box.position + Vector2(5, 5), Vector2(28, 26))
	Deck.frame(ci, icon.grow(1), UI.INK, UI.GOLD if picked else CELEB_EDGE[lvl])
	var team := c.team() if c != null else us
	UpgradeArt.arena_icon(ci, icon, lvl, art_clock(), team)
	var x := icon.end.x + 5
	var y := box.position.y
	Deck.shadow_text(ci, x, y + 13, "LEVEL %d" % lvl, 16, UI.GOLD, "big")
	var tier: Array = VisualUpgrades.cat("arena").tiers[lvl]
	Deck.text(ci, x, y + 26, Deck.fit(String(tier[2]), box.end.x - x - 4), 8, UI.TEXT)
	var px := box.position.x + 5
	var sy := y + 42
	match st:
		"EQUIPPED":
			_pill(ci, px, sy, "EQUIPPED", UI.GOLD, UI.INK)
		"OWNED":
			_pill(ci, px, sy, "OWNED", UI.ACCENT, UI.INK)
		_:
			_pill(ci, px, sy, "PURCHASE", UI.TEXT, UI.INK)
			var price := str(VisualUpgrades.arena_price(lvl))
			var at := px + Deck.text_w("PURCHASE") + 11
			Deck.text(ci, at, sy, price, 8, UI.TEXT)
			var coin := CreditCoin.height(16)
			ci.draw_texture_rect(CreditCoin.texture(16), Rect2(Vector2(at + Deck.text_w(price) + CreditCoin.GAP, roundf(sy - 2 - coin * 0.5)), Vector2(coin, coin)), false)

## The selected arena level: what it is, where you stand with it, PREVIEW, and PURCHASE / EQUIP.
func _arena_card() -> void:
	var lk := Store.looks
	var lvl := sel - 1
	var tier: Array = VisualUpgrades.cat("arena").tiers[lvl]
	var st := tier_state(sel)
	# PREGAME ARENA REVEAL: ON / OFF (Game.settings, saved): home games open on the whole arena
	var rv := UI.hbox(4)
	rv.name = "RevealRow"
	var rl := UI.label("PREGAME REVEAL", 8, UI.ACCENT, "caps")
	rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rv.add_child(rl)
	var on := bool(Game.settings.get("arena_reveal", true))
	var tb := Deck.button("ON" if on else "OFF", toggle_reveal, "tab_on" if on else "tab", 34, 13)
	tb.name = "RevealToggle"
	rv.add_child(tb)
	info.add_child(rv)
	info.add_child(_progress_row())
	info.add_child(_next_row())
	var worn := UI.label("EQUIPPED: %s" % VisualUpgrades.arena_name(lk.worn_arena()), 8, UI.DIM, "caps")
	worn.name = "Wearing"
	worn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	worn.custom_minimum_size = Vector2(INFO_W - 12, 0)
	info.add_child(worn)
	var head := UI.label("LEVEL %d: %s" % [lvl, tier[0]], 8, UI.GOLD, "caps")
	head.name = "LevelHead"
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.custom_minimum_size = Vector2(INFO_W - 12, 0)
	info.add_child(head)
	var d := para(String(tier[1]), UI.TEXT, INFO_W - 12)
	d.name = "LevelDesc"
	info.add_child(d)
	var gap := UI.spacer(0, 0)
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(gap)
	var row := UI.hbox(3)
	info.add_child(row)
	var pv := UI.button("PREVIEW AGAIN" if played else "PREVIEW", play_level, "ghost", 0, 18)
	pv.name = "DetailPreview"
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(pv)
	var tv := UI.button("GAME VIEW" if arena_view == "full" else "FULL ARENA", toggle_arena_view, "ghost", 0, 18)
	tv.name = "ArenaView"
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(tv)
	var b := UI.button("", func(): _act(st), "primary", 0, 20)
	b.name = "DetailAction"
	match st:
		"EQUIPPED":
			b.text = "EQUIPPED"
			b.disabled = true
		"OWNED":
			b.text = "EQUIP"
		_:
			CreditCoin.set_button(b, "PURCHASE  " + CreditCoin.tag(VisualUpgrades.arena_price(lvl)))
	info.add_child(b)

func _arena_act(st: String) -> void:
	var lvl := sel - 1
	if st == "OWNED":
		Store.equip_arena(lvl)
		Sfx.play("confirm")
		Game.toast("%s EQUIPPED" % VisualUpgrades.arena_name(lvl), UI.GOLD)
		return
	if st != "PURCHASE":
		return
	var price := VisualUpgrades.arena_price(lvl)
	var why := Store.looks.arena_block(lvl, c)
	if why == "NOT ENOUGH POLO POINTS":
		StorePrompt.need(c, price, VisualUpgrades.arena_name(lvl), Callable())
		return
	if why != "":
		Game.toast(why, UI.WARN)
		return
	Game.dialog("BUY %s?" % VisualUpgrades.arena_name(lvl), "COST: %s\nYOU HAVE: %s" % [CreditCoin.tag(price), CreditCoin.tag(c.wallet())], [
		["CANCEL", Callable(), "ghost"],
		["CONFIRM", func(): do_buy_arena(lvl), "primary"]])

## The confirmed purchase: says it's done only once it is (and equips it, as every purchase here).
func do_buy_arena(lvl: int) -> void:
	var was := PointsReward.shown_balance(c)
	var why := Store.buy_arena(lvl)
	if why == "":
		bought(lvl + 1, was)
		Game.toast("%s UNLOCKED AND EQUIPPED" % VisualUpgrades.arena_name(lvl), UI.GOLD)
	else:
		Game.toast(why, UI.WARN)

# ------------------------------------------------------------------ progress, NEXT, the badge, feedback
## LEVEL n / N (as the gallery's card says it) and the segmented bar: gold as far as you own, blue
## past it, the worn level ticked; a fresh purchase's segment fills in.
func _progress_row() -> Control:
	var id := cat_id()
	var maxed := Store.looks.maxed(id)
	var cv := UI.canvas(0, 12, func(ci: Control):
		var t := progress_text()
		Deck.text(ci, 0, 6, t, 8, UI.GOLD if maxed else UI.TEXT)
		var x := Deck.text_w(t) + 5
		var lit: Array = Shop.lit_segments(id)
		var n := lit.size()
		var sw := floorf((ci.size.x - x - (n - 1) * 2.0) / n)
		var worn := Shop.worn_segment(id)
		var fresh_k := Shop.segment_of(id, flash_n) if flash_n > 0 else -1
		for k in n:
			var seg := Rect2(x + k * (sw + 2), 2, sw, 7)
			ci.draw_rect(seg, UI.INK)
			var inner := seg.grow(-1)
			ci.draw_rect(inner, Deck.NAVY_HEAD.lightened(0.12))
			if lit[k]:
				var part := fill_part() if k == fresh_k else 1.0
				var lr := Rect2(inner.position, Vector2(floorf(inner.size.x * part), inner.size.y))
				ci.draw_rect(lr, UI.GOLD)
				ci.draw_rect(Rect2(lr.position, Vector2(lr.size.x, 1)), Color("ffe98a") if maxed else Color(1, 1, 1, 0.35))
			if k == worn:
				ci.draw_rect(Rect2(seg.position.x + floorf(sw * 0.5) - 2, seg.end.y + 1, 4, 1), UI.TEXT))
	cv.name = "LevelProgress"
	cv.custom_minimum_size = Vector2(INFO_W - 12, 12)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return cv

## The same words as the gallery's card.
func progress_text() -> String:
	var lk := Store.looks
	var id := cat_id()
	if id == "goal":
		return "%d / %d OWNED" % [lk.owned_count(id), VisualUpgrades.buyable_count(id)]
	if id == "arena":
		return "LEVEL %d / %d" % [lk.owned_count(id), VisualUpgrades.buyable_count(id)]
	return "LEVEL %d / %d" % [lk.level(id), VisualUpgrades.top(id)]

## NEXT: the next level to buy and its price; MAX LEVEL REACHED once there's nothing left.
func _next_row() -> Control:
	var lk := Store.looks
	var id := cat_id()
	var n := lk.next_buy(id)
	if n == 0:
		var m := UI.label("MAX LEVEL REACHED", 8, UI.GOLD, "caps")
		m.name = "MaxReached"
		return m
	var row := UI.hbox(3)
	row.name = "NextRow"
	var what: String
	if id == "goal" or id == "arena":
		var tier: Array = VisualUpgrades.cat(id).tiers[n - 1]
		what = "NEXT: %s" % (tier[2] if tier.size() > 2 else tier[0])
	else:
		what = "NEXT: %s" % tier_name(n) if named() else "NEXT: LEVEL %d" % n
	var l := UI.label(what, 8, UI.ACCENT, "caps")
	l.name = "NextText"
	row.add_child(l)
	var ok := lk.next_block(id, c) == ""
	var amt := CreditCoin.widget(lk.next_cost(id), 8, UI.TEXT if ok else UI.DIM)
	amt.name = "NextCost"
	row.add_child(amt)
	return row

## What the window shows: EQUIPPED, OWNED, or a PREVIEW of something not yours yet.
func _badge() -> void:
	if badge == null:
		return
	for ch in badge.get_children():
		badge.remove_child(ch)
		ch.queue_free()
	var st := tier_state(sel)
	var t := "PREVIEW: NOT OWNED"
	var fill := Color(UI.INK, 0.85)
	var edge := UI.ACCENT
	var ink := UI.TEXT
	if st == "EQUIPPED":
		t = "EQUIPPED"
		fill = UI.GOLD
		edge = UI.INK
		ink = UI.INK
	elif st == "UNLOCKED" or st == "OWNED":
		t = "OWNED"
		fill = Color(UI.INK, 0.85)
		edge = UI.GOLD
		ink = UI.GOLD
	badge.add_theme_stylebox_override("panel", UI.chunky(fill, edge, false, false, 4, 1, UI.BEVEL_NONE))
	var l := UI.label(t, 8, ink, "caps")
	l.name = "BadgeText"
	badge.add_child(l)
	badge.set_meta("state", st)

## How much of a purchase's glow is left (1 .. 0).
func flash_left() -> float:
	if flash_n == 0:
		return 0.0
	if not Juice.enabled():
		return 1.0 if Time.get_ticks_msec() - flash_at < FLASH_MS else 0.0
	return clampf(1.0 - float(Time.get_ticks_msec() - flash_at) / FLASH_MS, 0.0, 1.0)

## How far the fresh segment has filled.
func fill_part() -> float:
	if not Juice.enabled():
		return 1.0
	return clampf((Time.get_ticks_msec() - flash_at) / 1000.0 / FILL_TIME, 0.0, 1.0)

## A purchase went through (level `n`, as Tier_n): the cheer, its card glowing and popping, its
## segment filling (here and on the gallery's card), the Polo Points counting down from `was`, and
## the new level played on the stage.
func bought(n: int, was: int) -> void:
	Sfx.play("coins")
	Sfx.play("levelup", 1.0, -4.0)
	flash_n = n
	flash_at = Time.get_ticks_msec()
	Shop.fresh = {"id": cat_id(), "seg": Shop.segment_of(cat_id(), n), "at": flash_at}
	_refresh()
	var card := tier_row.get_node_or_null("Tier_%d" % n) as Control
	if card != null:
		Juice.pop(card, 0.08)
	var chip := header_right.get_node_or_null("YellowChip") as Button
	if chip != null:
		Juice.count(chip, was, PointsReward.shown_balance(c))
	if n == sel:
		play_level()
