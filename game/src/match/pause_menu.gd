class_name PauseMenu
extends RefCounted
## THE PAUSE MENU (a match's PAUSED and SIM PAUSED): its own screen-over-the-game, not the plain
## popup. The match behind it sinks under a navy wash with slow broadcast stripes and scanlines;
## the panel (gold-edged) carries a title plate with a pulsing pause (or SIM's fast-forward) mark,
## a mini scoreboard (both crests on their colours, the score with the leader in gold, the quarter
## and the clock), then the choices stacked full width, each with its own pixel icon.
##
## Same shape as Game.dialog for everything that reaches into it: the layer's children are
## [backdrop, centre, ...], the centre holds the panel ("Popup"), and every button's text is its
## label (MatchScreen._add_challenges, the sim/pause tests).
##   info: {us, them, score: [a, b], q, clock, shoot: bool, so: [a, b], no_clock: bool}
##         (no_clock: SIM PAUSED's board, crests and score only, the score centred in the well)
##   buttons: [[label, Callable, style], ...] as Game.dialog's.

const W := 236.0
const BTN_H := 22
const STRIPE_GAP := 22.0
const STRIPE_W := 9.0
const INK := Color("06103a")
const WASH := Color(0.01, 0.025, 0.1, 0.92)   # the match behind sinks under a deep navy
const FILL := Color("07123d")     # the panel (a shade under the popup navy)
const PLATE := Color("0e2468")    # the title plate and the clock pill
const BTN_DARK := 0.16            # the buttons' edges, a touch darker than everywhere else
const BTN_FILL := Color("0f2770")  # every choice is dark blue; its style shows in the edge
const BTN_HOVER := Color("16359a")
const BTN_DOWN := Color("0a1c55")

static var _icons := {}

static func open(title: String, info: Dictionary, buttons: Array, sim := false) -> Control:
	var layer := Control.new()
	layer.name = "PauseMenu"
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.theme = UI.theme
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var juice := Juice.enabled()
	var t0 := Time.get_ticks_msec()
	var clock := func() -> float: return (Time.get_ticks_msec() - t0) / 1000.0 if juice else 0.0
	# 0: the backdrop (wash, drifting stripes, scanlines, a darker top and bottom)
	var back := UI.canvas(0, 0, func(ci: Control): _backdrop(ci, clock.call()))
	back.name = "Backdrop"
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	# 1: the centre (in the safe area), holding the panel
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	var vp := Game.get_viewport().get_visible_rect().size if Game.is_inside_tree() else Vector2(480, 270)
	var ins := UI.safe_insets(vp) if Game.is_inside_tree() else Vector4.ZERO
	center.offset_left = ins.x
	center.offset_top = ins.y
	center.offset_right = -ins.z
	center.offset_bottom = -ins.w
	layer.add_child(center)
	var pw := minf(W, vp.x - 16.0)
	var p := PanelContainer.new()
	p.name = "Popup"
	p.add_theme_stylebox_override("panel", UI.popup_frame(UI.GOLD, FILL, 7, 6))
	p.custom_minimum_size = Vector2(pw, 0)
	center.add_child(p)
	var v := UI.vbox(6)
	p.add_child(v)
	var head := UI.canvas(0, 26, func(ci: Control): _header(ci, title, sim, clock.call()))
	head.name = "TitlePlate"
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(head)
	if not info.is_empty():
		var board := UI.canvas(0, 42, func(ci: Control): _board(ci, info))
		board.name = "MiniBoard"
		board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(board)
	var col := UI.vbox(4)
	col.name = "Buttons"
	v.add_child(col)
	var i := 0
	for bd in buttons:
		var cb: Callable = bd[1]
		var style: String = bd[2] if bd.size() > 2 else "normal"
		var label := String(bd[0])
		var btn := UI.button(label, func():
			layer.queue_free()
			if cb.is_valid():
				cb.call(), style, 0, BTN_H)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_dress(btn, label, style)
		col.add_child(btn)
		if juice:
			Juice.enter(btn, i + 1)
		i += 1
	Game.overlay.add_child(layer)
	Sfx.play("card")
	if juice:
		# the wash fades up, the panel drops in with a little overshoot; the stripes and the
		# pause mark keep moving while it's up
		back.modulate.a = 0.0
		layer.create_tween().tween_property(back, "modulate:a", 1.0, 0.16)
		p.pivot_offset = Vector2(pw / 2.0, 60)
		p.scale = Vector2(0.86, 0.86)
		p.modulate.a = 0.0
		var tw := layer.create_tween().set_parallel(true)
		tw.tween_property(p, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "modulate:a", 1.0, 0.12)
		var ticker := Ticker.new()
		ticker.targets = [back, head]
		layer.add_child(ticker)
	return layer

## Redraws its targets every frame (the drifting stripes, the pulsing mark).
class Ticker extends Node:
	var targets: Array = []
	func _process(_dt: float) -> void:
		for n in targets:
			if is_instance_valid(n):
				(n as CanvasItem).queue_redraw()

# ------------------------------------------------------------------ drawing
static func _backdrop(ci: Control, t: float) -> void:
	var s := ci.size
	ci.draw_rect(Rect2(Vector2.ZERO, s), WASH)
	# broadcast stripes, drifting right
	var slope := s.y * 0.55
	var off := fmod(t * 8.0, STRIPE_GAP)
	var x := -slope - STRIPE_GAP + off
	while x < s.x + STRIPE_GAP:
		ci.draw_colored_polygon(PackedVector2Array([
			Vector2(x + slope, 0), Vector2(x + slope + STRIPE_W, 0),
			Vector2(x + STRIPE_W, s.y), Vector2(x, s.y)]), Color(0.36, 0.55, 1.0, 0.03))
		x += STRIPE_GAP
	# a heavier top and bottom (the eye goes to the middle)
	for k in 6:
		var a := 0.07 * (6 - k) / 6.0
		ci.draw_rect(Rect2(0, k * 4, s.x, 4), Color(0, 0, 0.05, a))
		ci.draw_rect(Rect2(0, s.y - (k + 1) * 4, s.x, 4), Color(0, 0, 0.05, a))
	# scanlines
	var y := 0.0
	while y < s.y:
		ci.draw_rect(Rect2(0, y, s.x, 1), Color(0, 0, 0, 0.09))
		y += 3.0

static func _header(ci: Control, title: String, sim: bool, t: float) -> void:
	var w := ci.size.x
	var h := ci.size.y
	var plate := PLATE
	ci.draw_rect(Rect2(0, 0, w, h), plate)
	# fine stripes across the plate, then its lit top and gold foot
	var x := -h
	while x < w:
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x + h, 0), Vector2(x + h + 3, 0),
			Vector2(x + 3, h), Vector2(x, h)]), Color(1, 1, 1, 0.045))
		x += 7.0
	ci.draw_rect(Rect2(0, 0, w, 1), UI.bevel_light(plate, true))
	ci.draw_rect(Rect2(0, h - 2, w, 1), Color(UI.GOLD, 0.9))
	ci.draw_rect(Rect2(0, h - 1, w, 1), Color(INK, 0.8))
	# corner studs
	for cx in [3.0, w - 5.0]:
		ci.draw_rect(Rect2(cx, 4, 2, 2), Color(UI.GOLD, 0.7))
		ci.draw_rect(Rect2(cx, h - 7, 2, 2), Color(UI.GOLD, 0.7))
	# the mark + the title, centred together
	var size := 16
	var tw := UI.text_width(title, size, "big")
	var room := w - 30.0
	if tw > room:
		size = 12
		tw = minf(UI.text_width(title, size, "big"), room)
	var mark_w := 11.0
	var gap := 6.0
	var x0 := floorf((w - (mark_w + gap + tw)) / 2.0)
	var pulse := 0.72 + 0.28 * cos(t * 3.2)
	_mark(ci, Vector2(x0, floorf(h / 2.0) - 6.0), sim, pulse)
	var base := Vector2(x0 + mark_w + gap, floorf(h / 2.0) + size * 0.36)
	for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 2), Vector2(1, 2), Vector2(-1, 2)]:
		UI.text(ci, base + d, title, size, INK, "big", HORIZONTAL_ALIGNMENT_LEFT, room)
	UI.text(ci, base, title, size, UI.GOLD, "big", HORIZONTAL_ALIGNMENT_LEFT, room)

## The pause bars (or SIM's ▶▶), 11 x 12, ink-edged, breathing with `a`.
static func _mark(ci: Control, o: Vector2, sim: bool, a: float) -> void:
	var c := Color(UI.GOLD, a)
	if sim:
		for k in 2:
			var bx := o.x + k * 5.0
			ci.draw_colored_polygon(PackedVector2Array([Vector2(bx - 1, o.y - 1), Vector2(bx + 7, o.y + 6),
				Vector2(bx - 1, o.y + 13)]), INK)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(bx, o.y + 1), Vector2(bx + 5, o.y + 6),
				Vector2(bx, o.y + 11)]), c)
		return
	for bx in [o.x, o.x + 7.0]:
		ci.draw_rect(Rect2(bx - 1, o.y - 1, 6, 14), INK)
		ci.draw_rect(Rect2(bx, o.y, 4, 12), c)
		ci.draw_rect(Rect2(bx, o.y, 4, 1), Color(1, 1, 1, 0.55 * a))

static func _board(ci: Control, info: Dictionary) -> void:
	var w := ci.size.x
	var h := ci.size.y
	var us: PoloTeam = info.get("us")
	var them: PoloTeam = info.get("them")
	var sc: Array = info.get("score", [0, 0])
	# the well
	ci.draw_rect(Rect2(0, 0, w, h), INK)
	ci.draw_rect(Rect2(1, 1, w - 2, h - 2), Color("060f33"))
	ci.draw_rect(Rect2(1, 1, w - 2, 1), Color(0, 0, 0, 0.5))
	ci.draw_rect(Rect2(1, h - 2, w - 2, 1), Color(UI.BORDER_HI, 0.25))
	var side_w := 58.0
	for side in 2:
		var tm: PoloTeam = us if side == 0 else them
		if tm == null:
			continue
		var sx := 1.0 if side == 0 else w - 1.0 - side_w
		# the team's colour: a wash over its end, a bar on the outside edge with a trim line
		ci.draw_rect(Rect2(sx, 1, side_w, h - 2), Color(tm.c1, 0.28))
		var bar_x := sx if side == 0 else sx + side_w - 3.0
		ci.draw_rect(Rect2(bar_x, 1, 3, h - 2), tm.c1)
		ci.draw_rect(Rect2(bar_x + (3.0 if side == 0 else -1.0), 1, 1, h - 2), Color(TeamLogo.trim_for(tm.c1, tm.c2), 0.9))
		# the 28 x 20 box: the medium artwork file, not the tiny list mark
		var lbox := Vector2(TeamLogo.box(TeamLogo.MEDIUM))
		var lx := floorf(sx + (side_w - lbox.x) / 2.0 + (1.5 if side == 0 else -1.5))
		TeamLogo.draw_in(ci, Rect2(Vector2(lx, 3), lbox), tm)
		UI.text(ci, Vector2(sx + 2, h - 6), Scoreboard.abbr(tm), 8, UI.TEXT, "caps", HORIZONTAL_ALIGNMENT_CENTER, side_w - 4)
	# the score: the leader's number in gold (SIM PAUSED's board has no clock pill under it: the
	# score sits in the middle of the well instead)
	var shoot := bool(info.get("shoot", false))
	var clockless := bool(info.get("no_clock", false)) and not shoot
	var a := int(sc[0])
	var b := int(sc[1])
	var cx := w / 2.0
	var size := 20
	var base := floorf(h / 2.0) + 8.0 if clockless else 23.0
	var lead_a := UI.GOLD if a > b else UI.TEXT
	var lead_b := UI.GOLD if b > a else UI.TEXT
	var na := str(a)
	var nb := str(b)
	var wa := UI.text_width(na, size, "big")
	_num(ci, Vector2(cx - 11.0 - wa, base), na, size, lead_a)
	_num(ci, Vector2(cx + 11.0, base), nb, size, lead_b)
	ci.draw_rect(Rect2(cx - 3, base - 8, 6, 2), INK)
	ci.draw_rect(Rect2(cx - 3, base - 9, 6, 2), UI.DIM)
	# the quarter and the clock (or the shootout's tally) in a pill; none on SIM PAUSED's board
	# (a shootout's tally stays: it's the score that decides it)
	if clockless:
		return
	var line := ""
	if shoot:
		var so: Array = info.get("so", [0, 0])
		line = "PENS %d-%d" % [int(so[0]), int(so[1])]
	else:
		line = "Q%d  %s" % [int(info.get("q", 1)), String(info.get("clock", ""))]
	var lw := UI.text_width(line, 8, "caps") + 10.0
	var pill := Rect2(floorf(cx - lw / 2.0), h - 14, lw, 11)
	ci.draw_rect(pill, PLATE)
	ci.draw_rect(Rect2(pill.position, Vector2(pill.size.x, 1)), Color(UI.BORDER_HI, 0.5))
	UI.text(ci, Vector2(pill.position.x, pill.end.y - 3), line, 8, UI.DIM, "caps", HORIZONTAL_ALIGNMENT_CENTER, pill.size.x)

static func _num(ci: Control, pos: Vector2, s: String, size: int, col: Color) -> void:
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 2), Vector2(1, 2), Vector2(-1, 2), Vector2(0, -1)]:
		ci.draw_string(UI.font_big, pos + d, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, INK)
	ci.draw_string(UI.font_big, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

# ------------------------------------------------------------------ buttons
## A choice's icon on its left, in the button's own text colour (its text stays its label).
static func _dress(b: Button, label: String, style: String) -> void:
	var st: Array = UI.BUTTON_STYLES.get(style, UI.BUTTON_STYLES.normal)
	# dark blue for all; RESUME keeps a gold edge and gold text, a danger choice a red edge
	var fc := UI.GOLD if style == "primary" else Color.WHITE
	var edge := Color(st[3]).darkened(BTN_DARK * 0.5)
	if style == "primary" or style == "danger":
		edge = Color(st[0])
	b.add_theme_stylebox_override("normal", UI.chunky(BTN_FILL, edge))
	b.add_theme_stylebox_override("hover", UI.chunky(BTN_HOVER, UI.hover_edge(edge)))
	b.add_theme_stylebox_override("pressed", UI.chunky(BTN_DOWN, edge, false, true))
	b.add_theme_stylebox_override("hover_pressed", UI.chunky(BTN_DOWN, edge, false, true))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, fc)
	b.icon = _icon(_icon_kind(label))
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.expand_icon = false
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.add_theme_constant_override("h_separation", 6)
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(k, fc)

static func _icon_kind(label: String) -> String:
	match label:
		"RESUME", "CONTINUE SIM":
			return "play"
		"SIM":
			return "ff"
		"RETURN TO GAME":
			return "back"
		"SIM TO END":
			return "end"
		"QUIT MATCH":
			return "exit"
	return "dot"

const ICONS := {
	"play": [
		"xx....",
		"xxxx..",
		"xxxxxx",
		"xxxxxx",
		"xxxx..",
		"xx...."],
	"ff": [
		"x...x...",
		"xx..xx..",
		"xxx.xxx.",
		"xxxxxxxx",
		"xxx.xxx.",
		"xx..xx..",
		"x...x..."],
	"back": [
		"...x...",
		"..xx...",
		".xxxxxx",
		"xxxxxxx",
		".xxxxxx",
		"..xx...",
		"...x..."],
	"end": [
		"x....xx",
		"xx...xx",
		"xxx..xx",
		"xxxx.xx",
		"xxx..xx",
		"xx...xx",
		"x....xx"],
	"exit": [
		"x.....x",
		"xx...xx",
		".xx.xx.",
		"..xxx..",
		".xx.xx.",
		"xx...xx",
		"x.....x"],
	"dot": [
		".xxx.",
		"xxxxx",
		"xxxxx",
		"xxxxx",
		".xxx."],
}

static func _icon(kind: String) -> ImageTexture:
	if _icons.has(kind):
		return _icons[kind]
	var rows: Array = ICONS.get(kind, ICONS.dot)
	var img := Image.create(String(rows[0]).length(), rows.size(), false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in rows.size():
		var r := String(rows[y])
		for x in r.length():
			if r[x] == "x":
				img.set_pixel(x, y, Color.WHITE)
	var t := ImageTexture.create_from_image(img)
	_icons[kind] = t
	return t
