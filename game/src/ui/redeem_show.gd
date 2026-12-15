class_name RedeemShow
extends Control
## CODE REDEEMED!: the popup over the shop when a redeem code pays (the LUCKY SPIN's gold frame and
## confetti). One line per reward, whatever the code gave, then CONTINUE. Its coins fly into the
## balance as it opens (PointsReward). It only shows: everything is owned, and saved, before it opens.

var result := {}            # Store.redeem_code's
var _confetti: Array = []   # [pos, vel, color] in whole pixels
var _fx: Control

static func open(res: Dictionary) -> RedeemShow:
	var p := RedeemShow.new()
	p.name = "RedeemShow"
	p.result = res
	Game.overlay.add_child(p)
	PointsReward.play(int(res.reward), null, false)   # (after the popup: the coins fly over it)
	return p

## The reward lines: [kind ("plus" / "coin"), text].
static func lines(res: Dictionary) -> Array:
	var out: Array = []
	if bool(res.plus):
		out.append(["plus", "PIXEL POLO+ UNLOCKED" if bool(res.new_plus) else "PIXEL POLO+ ALREADY ACTIVE"])
	if int(res.coins) > 0:
		out.append(["coin", "+%s COINS" % commas(int(res.coins))])
	if int(res.points) > 0:
		out.append(["coin", "+%s POLO POINTS" % commas(int(res.points))])
	return out

static func commas(n: int) -> String:
	var s := str(n)
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ",")
		i -= 3
	return s

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var p := PanelContainer.new()
	p.name = "RedeemPopup"
	p.add_theme_stylebox_override("panel", UI.popup_frame(UI.GOLD, Deck.NAVY, 14, 10))
	p.custom_minimum_size = Vector2(250, 0)
	center.add_child(p)
	var v := UI.vbox(7)
	p.add_child(v)
	var title := UI.label("CODE REDEEMED!", 20, UI.GOLD, "big")
	title.name = "RedeemShowTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_shadow_color", Color(0.01, 0.03, 0.12, 0.9))
	title.add_theme_constant_override("shadow_offset_x", 1)
	title.add_theme_constant_override("shadow_offset_y", 1)
	v.add_child(title)
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", UI.chunky(Color("071447"), Color("14318c"), false, false, 10, 6, UI.BEVEL_SUNK))
	v.add_child(plate)
	var rows := UI.vbox(5)
	rows.name = "RedeemRewards"
	plate.add_child(rows)
	for l in lines(result):
		var row := UI.hbox(7)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(_star() if l[0] == "plus" else CreditCoin.icon(16))
		row.add_child(UI.label(String(l[1]), 16, UI.TEXT if l[0] == "plus" else UI.GOLD, "big"))
		rows.add_child(row)
	if int(result.bonus) > 0:   # (what PIXEL POLO + comes with, so the balance adds up)
		var b := UI.label("Pixel Polo+ bonus: +%d Polo Points" % int(result.bonus), 8, UI.DIM)
		b.name = "RedeemBonus"
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rows.add_child(b)
	var go := Deck.button("CONTINUE", close, "primary", 110, 24)
	go.name = "RedeemContinue"
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(go)
	_fx = UI.canvas(0, 0, func(ci: Control):
		for c in _confetti:
			ci.draw_rect(Rect2((c[0] as Vector2).floor(), Vector2(2, 2)), c[2]))
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fx)
	Sfx.play("record" if bool(result.plus) else "levelup")
	Juice.enter(p)
	if Juice.enabled():
		_burst()

## PIXEL POLO +'s star.
func _star() -> Control:
	var s := UI.canvas(18, 18, func(ci: Control):
		Deck.pat(ci, Vector2.ZERO, Deck.STAR, {"#": UI.INK}, 2.0)
		Deck.pat(ci, Vector2.ZERO, Deck.STAR_INNER, {"#": UI.GOLD}, 2.0))
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return s

func _burst() -> void:
	var c := get_viewport_rect().size * 0.5
	var cols := [UI.GOLD, Color.WHITE, LuckyWheel.C10, Color("fff2a8")]
	for i in 60:
		var a := randf_range(-PI * 0.95, -PI * 0.05)
		_confetti.append([c + Vector2(randf_range(-90, 90), -30), Vector2(cos(a), sin(a)) * randf_range(60, 170), cols[i % cols.size()]])

func _process(delta: float) -> void:
	if _confetti.is_empty():
		return
	for c in _confetti:
		c[1].y += 220.0 * delta
		c[0] += c[1] * delta
	_confetti = _confetti.filter(func(c): return c[0].y < size.y + 4)
	_fx.queue_redraw()

func close() -> void:
	queue_free()

func _unhandled_input(e: InputEvent) -> void:
	if not e.is_echo() and (e.is_action_pressed("ui_accept") or e.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		close()
