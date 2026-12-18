class_name PackShop
extends VBoxContainer
## RECRUIT PACKS in the Polo Points Shop (store.gd's PACKS tab): the three packs on a shelf, the
## chosen one's details and odds, and BUY. Buying asks first (what it costs, the signings it uses,
## next season's roster), then buys, signs and SAVES in one step (RecruitPacks.purchase) before the
## opening screen (pack_open) shows it. An opening the game closed during comes back here as
## UNOPENED PACK (RecruitPacks.pending): the recruits are already signed; it only shows them.
##   the shelf   each wrapper (PackView) on its shadow, floating a pixel or two; the chosen one
##               lifted, a gold bracket under it; its name and price below
##   the panel   name, what's in it, the exact chance of each final star rating
##               (RecruitPacks.final_lines) and of each upgrade (upgrade_lines), the signings and
##               roster it means, BUY (or why not: the coins it needs, the signings, the market)
## No career open (the shop from the title screen): a note instead; packs belong to a dynasty.

static var chosen := "pro"

var c: Career
var shelf: Control
var views := {}              # id -> PackView
var panel: VBoxContainer
var buy_btn: Button
var _t := 0.0
var _busy := false           # a BUY being handled: further presses are ignored
var _req := ""               # this BUY's request id (one purchase however often it's pressed)

func _init(career: Career, pick: String = "") -> void:
	c = career
	if pick != "" and not PackData.pack(pick).is_empty():
		chosen = pick
	if PackData.pack(chosen).is_empty():
		chosen = String(PackData.PACKS[0].id)
	name = "PackShop"
	add_theme_constant_override("separation", 4)

func _ready() -> void:
	if c == null:
		var note := UI.label("Recruit packs sign recruits for a dynasty. Start or continue one to open packs.", 8, UI.DIM)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.custom_minimum_size = Vector2(300, 0)
		var cc := CenterContainer.new()
		cc.custom_minimum_size = Vector2(0, 80)
		cc.add_child(note)
		add_child(cc)
		return
	var pend := RecruitPacks.pending(c)
	if not pend.is_empty():
		add_child(_pending_strip(pend))
	var row := UI.hbox(6)
	add_child(row)
	shelf = Control.new()
	shelf.name = "Shelf"
	shelf.custom_minimum_size = Vector2(3 * 72 + 4, 136)
	shelf.draw.connect(_draw_shelf)
	row.add_child(shelf)
	for i in PackData.PACKS.size():
		var pk: Dictionary = PackData.PACKS[i]
		var id := String(pk.id)
		var v := PackView.new().setup(String(pk.art))
		v.name = "Pack_" + id
		v.tooltip_text = String(pk.name)
		v.gui_input.connect(_pack_input.bind(id))
		v.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		views[id] = v
		shelf.add_child(v)
	panel = UI.vbox(2)
	panel.name = "Details"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UI.chunky(Deck.NAVY, UI.GOLD, false, false, 6, 4))
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.add_child(panel)
	row.add_child(frame)
	_place()
	_details()

func _process(delta: float) -> void:
	if c == null:
		return
	_t += delta
	if not Game.reduce_motion():
		_place()

## The wrappers on the shelf: side by side, floating in steps; the chosen one lifted.
func _place() -> void:
	var f := int(_t * 12.0)
	for i in PackData.PACKS.size():
		var id := String(PackData.PACKS[i].id)
		var v: PackView = views[id]
		var bob := 0.0 if Game.reduce_motion() else roundf(sin(f / 12.0 * 2.2 + i * 1.7) * 1.5)
		v.position = Vector2(4 + i * 72, 18 + bob - (8 if id == chosen else 0))
	shelf.queue_redraw()

func _draw_shelf() -> void:
	for i in PackData.PACKS.size():
		var pk: Dictionary = PackData.PACKS[i]
		var id := String(pk.id)
		var x := 4 + i * 72
		var on := id == chosen
		var w := 44 if on else 50
		shelf.draw_rect(Rect2(x + (64 - w) / 2, 114, w, 3), UI.SHADOW)
		if on:   # a gold bracket under the chosen pack
			shelf.draw_rect(Rect2(x - 2, 112, 68, 1), UI.GOLD)
			shelf.draw_rect(Rect2(x - 2, 108, 1, 4), UI.GOLD)
			shelf.draw_rect(Rect2(x + 65, 108, 1, 4), UI.GOLD)
		Deck.text(shelf, x, 124, String(pk.name).replace(" PACK", ""), 8, UI.GOLD if on else UI.TEXT, "caps", 1, 64)
		var col := UI.TEXT if Wallet.can_afford_yellow(c, int(pk.price)) else UI.BAD
		CreditCoin.draw_amount(shelf, x, 133, str(int(pk.price)), 8, col, "caps", 8, 1, 64)
	Deck.text(shelf, 4, 6, "YOUR POLO POINTS: %d" % c.wallet(), 8, UI.GOLD, "caps")

func _pack_input(e: InputEvent, id: String) -> void:
	var tap: bool = (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed)
	if tap and id != chosen:
		select(id)

func select(id: String) -> void:
	if PackData.pack(id).is_empty():
		return
	chosen = id
	_req = ""
	Sfx.play("pk_select")
	_place()
	_details()

# ------------------------------------------------------------------ the details
func _details() -> void:
	for ch in panel.get_children():
		panel.remove_child(ch)
		ch.queue_free()
	var pk := PackData.pack(chosen)
	var n := int(pk.count)
	var head := UI.hbox(6)
	head.add_child(UI.label(String(pk.name), 16, UI.GOLD, "big"))
	head.add_child(UI.spacer(0, 0, true))
	head.add_child(UI.label("%d RECRUIT%s" % [n, "" if n == 1 else "S"], 8, UI.TEXT, "caps"))
	panel.add_child(head)
	var blurb := UI.label(String(pk.blurb), 8, UI.DIM)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.custom_minimum_size = Vector2(200, 0)
	panel.add_child(blurb)
	# the odds: each recruit starts at one star and gets four upgrade taps
	var odds := UI.hbox(8)
	panel.add_child(UI.label("EVERY RECRUIT: 1 STAR + %d UPGRADE TAPS" % PackData.TAPS, 8, UI.ACCENT, "caps"))
	var left := UI.vbox(0)
	left.add_child(UI.label("FINAL RATING", 8, UI.DIM, "caps"))
	for l in RecruitPacks.final_lines(chosen):
		left.add_child(_odds_line(String(l[0]), String(l[1])))
	var right := UI.vbox(0)
	right.add_child(UI.label("EACH TAP", 8, UI.DIM, "caps"))
	for l in RecruitPacks.upgrade_lines(chosen):
		right.add_child(_odds_line(String(l[0]), String(l[1])))
	odds.add_child(left)
	odds.add_child(right)
	panel.add_child(odds)
	var after := RecruitPacks.roster_after(c, chosen)
	var note := "USES %d SIGNING%s (%d OF %d LEFT)  -  ROSTER NEXT SEASON %d / %d" % [n, "" if n == 1 else "S",
		Recruiting.slots_left(c), Recruiting.SIGN_MAX, int(after.projected), int(after.cap)]
	panel.add_child(UI.label(note, 8, UI.WARN if int(after.over) > 0 else UI.TEXT, "body"))
	var block := RecruitPacks.buy_block(c, chosen)
	buy_btn = UI.button("", _ask, "primary" if block == "" else "normal", 0, 20)
	buy_btn.name = "Buy"
	CreditCoin.set_button(buy_btn, "BUY  %s" % CreditCoin.tag(int(pk.price)))
	buy_btn.disabled = block != ""
	panel.add_child(buy_btn)
	if block != "":
		var why := UI.label(CreditCoin.plain(block), 8, UI.BAD)
		why.name = "Why"
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		why.custom_minimum_size = Vector2(200, 0)
		panel.add_child(why)

func _odds_line(a: String, b: String) -> Control:
	var h := UI.hbox(4)
	var l := UI.label(a, 8, UI.TEXT, "body")
	l.custom_minimum_size = Vector2(62, 0)
	h.add_child(l)
	h.add_child(UI.label(b, 8, UI.GOLD, "body"))
	return h

# ------------------------------------------------------------------ buying
## BUY: what it costs and what it means, then CONFIRM buys (once).
func _ask() -> void:
	if _busy or RecruitPacks.buy_block(c, chosen) != "":
		return
	var pk := PackData.pack(chosen)
	var n := int(pk.count)
	var after := RecruitPacks.roster_after(c, chosen)
	var body := "%s for %s.\n%d recruit%s, signed at once: %s of this season's %d signings. They join your roster as freshmen next season." % [
		String(pk.name), CreditCoin.tag(int(pk.price)), n, "" if n == 1 else "s", "uses %d" % n, Recruiting.SIGN_MAX]
	if int(after.over) > 0:
		body += "\nNext season's roster would be %d / %d: %d to cut after the season." % [int(after.projected), int(after.cap), int(after.over)]
	_req = RecruitPacks.new_request()
	var req := _req
	var layer := Game.dialog("BUY %s?" % String(pk.name), body, [["CANCEL", func(): pass, "normal"], ["BUY AND OPEN", func(): _buy(req), "primary"]], "reward")
	# BUY AND OPEN can sit right where BUY was: a double-click mustn't confirm the purchase too, so
	# the dialog's buttons wake a moment after it opens
	var btns := layer.find_children("*", "Button", true, false)
	for b in btns:
		(b as Button).disabled = true
	get_tree().create_timer(0.35).timeout.connect(func():
		for b in btns:
			if is_instance_valid(b):
				(b as Button).disabled = false)

func _buy(req: String) -> void:
	if _busy:
		return
	_busy = true
	var out := RecruitPacks.purchase(c, chosen, req)
	if not bool(out.ok):
		_busy = false
		Sfx.play("error")
		Game.toast(CreditCoin.plain(String(out.why)), UI.BAD)
		_details()
		return
	if not bool(out.repeat) and not bool(out.saved):
		Game.toast("Couldn't save just now: your pack is signed and will be saved with your next save.", UI.WARN)
	Sfx.play("pk_buy")
	Sfx.play("pk_coins")
	Game.goto("pack_open", {"open": String(out.open.id)})

## UNOPENED PACK: an opening the game closed during (its recruits signed already).
func _pending_strip(o: Dictionary) -> Control:
	var p := PanelContainer.new()
	p.name = "Pending"
	p.add_theme_stylebox_override("panel", UI.chunky(Deck.NAVY, UI.GOLD, false, false, 6, 2))
	var h := UI.hbox(6)
	p.add_child(h)
	var pk := PackData.pack(String(o.get("pack", "")))
	h.add_child(UI.label("UNOPENED %s: ITS RECRUITS ARE ALREADY SIGNED" % String(pk.get("name", "PACK")), 8, UI.GOLD, "caps"))
	h.add_child(UI.spacer(0, 0, true))
	var b := UI.button("OPEN IT", func(): Game.goto("pack_open", {"open": String(o.id)}), "primary", 0, 16)
	b.name = "OpenPending"
	h.add_child(b)
	return p
