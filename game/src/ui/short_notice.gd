class_name ShortNotice
extends Control
## PLAYING SHORT's MAN DOWN! / MAN UP! SCREEN: every time a team's fourth man is ROLLED, so it can't make seven
## (MatchFlow._personal_foul), the match stops under a big warning. Yours short: red, MAN DOWN!,
## "Due to a lack of bench players, you will be playing a man down for the rest of the game."
## Your opponent short: the same screen in green, MAN UP!, "...%s will be playing a man down...".
## MAN DOWN!: yellow and black hazard tape top and bottom (crawling), a flashing warning sign
## either side of the title. MAN UP!: a pool lane rope top and bottom instead (its floats drifting
## and bobbing), a floating +1 chip either side. Both: a pulse round the edge of the screen. Only the yellow RESUME button closes it (a tap anywhere else
## just finishes the slam-in); `done` runs then (MatchScreen: the match carries on).
## DEV: Developer Tools' PREVIEW MAN DOWN SCREEN / PREVIEW MAN UP SCREEN show them over the DEV
## screen (preview()); nothing in any match changes.

signal finished

## The two looks, [main, bright, deep, panel, scan line, tape, screen tint]: yours (red, the
## yellow hazard tape), theirs (green; the name plate's green).
const RED_LOOK := [Color("e8382c"), Color("ff6a4a"), Color("5a0a0a"), Color("2a0608"), Color("3d0a0c"), Color("ffd23f"), Color(0.12, 0.0, 0.01, 0.78)]
const GREEN_LOOK := [Color("2fc94a"), Color("7dff8a"), Color("0a4a16"), Color("062a0e"), Color("0a3d16"), Color("5ee86a"), Color(0.0, 0.1, 0.03, 0.78)]
const YELLOW := Color("ffd23f")
const INK := Color("0a0a12")
const W := 330.0
const H := 178.0
const TAPE := 12.0              # the hazard tape's / lane rope's height
const T_SLAM := 0.28            # the panel's slam in
const T_WORD := 0.18            # MAN DOWN! pops in
const T_DONE := 0.9

var team_name := ""
var mine := true
var RED: Color
var RED_HI: Color
var RED_DEEP: Color
var PANEL: Color
var PANEL_HI: Color
var TAPE_C: Color
var TINT: Color
var motion := true
var t := 0.0
var resume: Button
var body: Label

## Shows the hazard screen over `parent` for `team` (`yours`: your team is the one short).
static func play(parent: Node, team: String, yours: bool, done: Callable = Callable(), with_motion: Variant = null) -> ShortNotice:
	var s := ShortNotice.new()
	s.name = "ShortNotice"
	s.team_name = team
	s.mine = yours
	var look: Array = RED_LOOK if yours else GREEN_LOOK
	s.RED = look[0]
	s.RED_HI = look[1]
	s.RED_DEEP = look[2]
	s.PANEL = look[3]
	s.PANEL_HI = look[4]
	s.TAPE_C = look[5]
	s.TINT = look[6]
	s.motion = Juice.enabled() if with_motion == null else bool(with_motion)
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.mouse_filter = Control.MOUSE_FILTER_STOP
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.theme = UI.theme
	if done.is_valid():
		s.finished.connect(done)
	parent.add_child(s)
	s._build()
	return s

## Developer Tools: the hazard screen over whatever's showing: `yours` your team short (red; the
## loaded dynasty's name when there is one), else your opponent (green; its next opponent's).
## Nothing is changed or saved.
static func preview(yours: bool = true) -> ShortNotice:
	if Game.overlay == null:
		return null
	var nm := "PIXEL POLO" if yours else "RIVAL U"
	if Game.career != null and Game.career.team() != null:
		if yours:
			nm = Colleges.short_name(Game.career.team())
		elif Game.career.opponent() != null:
			nm = Colleges.short_name(Game.career.opponent())
	return play(Game.overlay, nm, yours)

## The words under the title: yours, or theirs with their name.
static func message(team: String, yours: bool) -> String:
	if yours:
		return Loc.t("Due to a lack of bench players, you will be playing a man down for the rest of the game.")
	return Loc.f("Due to a lack of bench players, %s will be playing a man down for the rest of the game.", [team.to_upper()])

func _build() -> void:
	body = Label.new()
	body.name = "Body"
	body.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED   # (already translated: message)
	body.text = message(team_name, mine)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	body.add_theme_color_override("font_color", UI.TEXT)
	body.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	body.add_theme_constant_override("shadow_offset_x", 1)
	body.add_theme_constant_override("shadow_offset_y", 1)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body)
	resume = Deck.button("RESUME", _resume, "primary", 130, 24)
	resume.name = "Resume"
	add_child(resume)
	resized.connect(_place)
	_place()
	t = 0.0 if motion else T_DONE
	Sfx.play("whistle")
	Sfx.play("dq" if mine else "cheer")
	Game.vibrate(60)

func _panel() -> Rect2:
	var safe := UI.inset_rect(size, 8, 6, 8, 6)
	var w := minf(W, safe.size.x)
	var h := minf(H, safe.size.y)
	return Rect2((safe.get_center() - Vector2(w, h) * 0.5).floor(), Vector2(w, h))

func _place() -> void:
	var pr := _panel()
	# (the wrap width first, or the label works its height out one word a line)
	body.custom_minimum_size = Vector2(pr.size.x - 36, 0)
	body.size = Vector2(pr.size.x - 36, 0)
	body.position = Vector2(pr.position.x + 18, pr.position.y + TAPE + 58)
	resume.position = Vector2(floorf(pr.get_center().x - resume.size.x * 0.5), pr.end.y - TAPE - resume.size.y - 8)

func _process(dt: float) -> void:
	t += dt
	queue_redraw()

func _gui_input(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
		accept_event()
		t = maxf(t, T_DONE)   # (a tap: straight to the finished picture; only RESUME closes it)

## RESUME: gone, and the match carries on.
func _resume() -> void:
	if is_queued_for_deletion():
		return
	set_process(false)
	finished.emit()
	queue_free()

# ------------------------------------------------------------------ the picture
func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(t * 7.0) if motion else 1.0
	# the screen darkened and stained red, a red pulse round its edge
	draw_rect(Rect2(Vector2.ZERO, size), TINT)
	for i in 6:
		var a := (0.22 - i * 0.035) * (0.55 + 0.45 * pulse)
		draw_rect(Rect2(Vector2.ZERO, size).grow(-i * 3.0), Color(RED, a), false, 3.0)
	var pr := _panel()
	# the slam in: from big, with a short shake
	var k := clampf(t / T_SLAM, 0.0, 1.0)
	var sc := lerpf(1.35, 1.0, 1.0 - pow(1.0 - k, 3.0))
	var shake := Vector2.ZERO
	if motion and t >= T_SLAM and t < T_SLAM + 0.22:
		var j := int((t - T_SLAM) / 0.03)
		shake = Vector2([4, -4, 3, -3, 2, -1, 1, 0][j % 8], [2, -2, 1, -1, 1, 0, 0, 0][j % 8])
	var c := pr.get_center()
	draw_set_transform(c + shake, 0.0, Vector2(sc, sc))
	var r := Rect2(-pr.size * 0.5, pr.size)
	_frame(r, pulse)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	body.visible = k >= 1.0
	resume.visible = k >= 1.0
	body.position.x = pr.position.x + 18 + shake.x
	if k < 1.0:
		return
	# MAN DOWN! / MAN UP!, popping in, a warning sign / a +1 chip either side
	var s := t - T_SLAM - T_WORD
	if s < 0.0 and motion:
		return
	var word := Loc.t("MAN DOWN!" if mine else "MAN UP!")
	var pop := BarHit.pop(s) if motion and s < BarHit.OUT_AT else 1.0
	var fs := BarHit.word_fs(word, pop, pr.size.x - 90.0)
	var wy := pr.position.y + TAPE + 26
	BarHit.lettering(self, Vector2(c.x + shake.x, wy), word, fs, 1.0, Color.WHITE, RED, RED_DEEP)
	var half := BarHit._width(word, fs) * 0.5
	var lit := not motion or int(t * 4.0) % 2 == 0
	for side in [-1, 1]:
		_sign(Vector2(c.x + side * (half + 22.0) + shake.x, wy), lit)
	# the team, on a black plate
	var who := team_name.to_upper()
	var tw := UI.text_width(who, 8, "caps") + 16.0
	var plate := Rect2(Vector2(floorf(c.x - tw * 0.5 + shake.x), wy + 14), Vector2(tw, 12))
	draw_rect(plate, INK)
	draw_rect(plate, TAPE_C, false, 1.0)
	UI.text(self, Vector2(plate.position.x, plate.position.y + 9), who, 8, TAPE_C, "caps", HORIZONTAL_ALIGNMENT_CENTER, plate.size.x)

## The panel (drawn about 0, 0): a deep box in the screen's colour, a thick pulsing border, the
## hazard tape (MAN DOWN!) or a lane rope (MAN UP!) top and bottom, rivets in the corners.
func _frame(r: Rect2, pulse: float) -> void:
	draw_rect(Rect2(r.position + Vector2(4, 5), r.size), Color(0, 0, 0, 0.55))
	draw_rect(r, PANEL)
	# scan lines
	var y := r.position.y + TAPE + 2
	while y < r.end.y - TAPE - 2:
		draw_rect(Rect2(r.position.x + 3, y, r.size.x - 6, 1), PANEL_HI)
		y += 3
	_tape(Rect2(r.position + Vector2(3, 3), Vector2(r.size.x - 6, TAPE)), 1.0)
	_tape(Rect2(Vector2(r.position.x + 3, r.end.y - TAPE - 3), Vector2(r.size.x - 6, TAPE)), -1.0)
	draw_rect(r, RED.lerp(RED_HI, pulse), false, 3.0)
	draw_rect(r.grow(-4), Color(RED_DEEP, 0.9), false, 1.0)
	for corner in [r.position + Vector2(6, TAPE + 7), Vector2(r.end.x - 9, r.position.y + TAPE + 7),
			Vector2(r.position.x + 6, r.end.y - TAPE - 10), Vector2(r.end.x - 9, r.end.y - TAPE - 10)]:
		draw_rect(Rect2(corner, Vector2(3, 3)), Color("9aa0aa"))
		draw_rect(Rect2(corner + Vector2(0, 2), Vector2(3, 1)), Color("50545c"))

## A pool's lane rope across `r`: a taut line, round floats on it in the screen's colour and
## white, drifting sideways (`dir`) and bobbing as if on the water when there's motion.
func _rope(r: Rect2, dir: float) -> void:
	draw_rect(r, Color(PANEL.darkened(0.4)))
	var cy := r.get_center().y
	draw_rect(Rect2(r.position.x, cy - 1, r.size.x, 2), Color(INK, 0.8))
	var step := 10.0
	var off := fmod(t * 14.0 * dir, step * 2.0) if motion else 0.0
	var x := r.position.x - step * 2.0 + off
	var n := 0
	while x < r.end.x + step:
		var bx := x + step * 0.5
		if bx > r.position.x + 4.0 and bx < r.end.x - 4.0:
			var bob := sin(t * 5.0 + bx * 0.15) if motion else 0.0
			var col := RED_HI if (n + (1 if off >= step else 0)) % 2 == 0 else Color("f2f2f2")
			var at := Vector2(bx, cy + roundf(bob))
			draw_circle(at, 5.0, INK)
			draw_circle(at, 4.0, col)
			draw_rect(Rect2(at + Vector2(-2, -3), Vector2(2, 1)), Color(1, 1, 1, 0.7))   # (its shine)
		x += step
		n += 1
	draw_rect(r, INK, false, 1.0)

## MAN UP!'s chip beside the title: a round green badge, +1, floating
## up and down (`bob`) and brightening on the beat (`lit`).
func _chip(at: Vector2, lit: bool) -> void:
	var bob := roundf(sin(t * 4.0) * 2.0) if motion else 0.0
	var c := at + Vector2(0, bob - 3)
	draw_circle(c + Vector2(1, 2), 13.0, Color(0, 0, 0, 0.45))
	draw_circle(c, 13.0, INK)
	draw_circle(c, 11.0, RED_HI if lit else RED)
	draw_circle(c, 8.0, Color(RED_DEEP, 0.55))
	draw_arc(c, 9.5, PI * 1.1, PI * 1.6, 6, Color(1, 1, 1, 0.6), 1.0)
	UI.text(self, Vector2(c.x - 13, c.y + 5), "+1", 16, Color.WHITE, "big", HORIZONTAL_ALIGNMENT_CENTER, 26)

## MAN DOWN!'s hazard tape (yellow and black) in `r`, the stripes crawling sideways (`dir`) when
## there's motion; MAN UP! has a lane rope there instead (_rope).
func _tape(r: Rect2, dir: float) -> void:
	if not mine:
		_rope(r, dir)
		return
	draw_rect(r, TAPE_C)
	var step := 12.0
	var off := fmod(t * 18.0 * dir, step) if motion else 0.0
	var box := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var x := r.position.x - step * 2.0 + off
	while x < r.end.x + step:
		var stripe := PackedVector2Array([Vector2(x, r.end.y), Vector2(x + step * 0.5, r.end.y),
			Vector2(x + step * 0.5 + r.size.y, r.position.y), Vector2(x + r.size.y, r.position.y)])
		for poly in Geometry2D.intersect_polygons(stripe, box):
			draw_colored_polygon(poly, INK)
		x += step
	draw_rect(r, INK, false, 1.0)

## MAN DOWN!'s warning sign: a yellow triangle, black-edged, with a "!" (flashing when `lit`);
## MAN UP! has a +1 chip there instead (_chip).
func _sign(at: Vector2, lit: bool) -> void:
	if not mine:
		_chip(at, lit)
		return
	var h := 22.0
	var w := 24.0
	var top := at + Vector2(0, -h * 0.5 - 4)
	var tri := PackedVector2Array([top, top + Vector2(w * 0.5, h), top + Vector2(-w * 0.5, h)])
	var edge := PackedVector2Array([top + Vector2(0, -3), top + Vector2(w * 0.5 + 3, h + 2), top + Vector2(-w * 0.5 - 3, h + 2)])
	draw_colored_polygon(edge, INK)
	draw_colored_polygon(tri, TAPE_C if lit else RED_HI)
	draw_rect(Rect2(top + Vector2(-1.5, 7), Vector2(3, 8)), INK)
	draw_rect(Rect2(top + Vector2(-1.5, 17), Vector2(3, 3)), INK)
