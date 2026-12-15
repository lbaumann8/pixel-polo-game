class_name MaxXpNotice
extends Control
## MAX XP's small reward: a fully developed man's coaching XP, paid as Polo Points, with nothing
## else on his card to show (CoachEvents.card_pair's "only_pp"). Instead of the progression card,
## a little notice in the middle of the screen, in a toast's gold frame (UI.toast_box) and the big
## pixel font:
##     MAX XP!
##     +4 POLO POINTS
## It pops in, the coins fly from it into the balance (PointsReward.play: the game's one earning
## animation), and it's gone after about a second (TIME); then `done`. A tap ends it at once.
## It only SHOWS: the points were in the wallet, and saved, before it opened. Its coins fly once,
## and only those still waiting to be shown (Wallet.unshown), however it ends.
## Tests (and with no motion): over at once.

signal closed

const TIME := 1.0
const COINS_AT := 0.25    # the coins leave once it has popped in
const OUT := 0.15         # its fade at the end

var pp := 0
var t := 0.0
var motion := true
var _flown := false
var _closing := false
var _box: PanelContainer

## Shows `amount` MAX XP Polo Points over everything (Game.overlay); `done` once it's gone.
## `with_motion`: force the animation on or off (null: Juice, and never in tests).
static func play(amount: int, done: Callable = Callable(), with_motion: Variant = null) -> MaxXpNotice:
	var w := MaxXpNotice.new()
	w.pp = amount
	w.motion = (Juice.enabled() and not Game.test_mode) if with_motion == null else bool(with_motion)
	w.name = "MaxXpNotice"
	if done.is_valid():
		w.closed.connect(done)
	Game.overlay.add_child(w)
	return w

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP   # (the brief beat it's up: nothing behind it is pressed by accident)
	theme = UI.theme
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_box = PanelContainer.new()
	_box.name = "Box"
	_box.theme = UI.theme
	_box.add_theme_stylebox_override("panel", UI.toast_box(UI.GOLD))
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := UI.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(v)
	for line in ["MAX XP!", "+%d POLO POINTS" % pp]:
		var l := UI.label(line, 16, UI.GOLD, "big")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_shadow_color", UI.INK)
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 1)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	add_child(_box)
	resized.connect(_place)
	_place()
	if not motion:
		_finish.call_deferred()
		return
	Sfx.play("perfect")
	_process(0.0)

func _place() -> void:
	if _box == null:
		return
	var sz := _box.get_combined_minimum_size()
	_box.size = sz
	_box.pivot_offset = (sz * 0.5).round()
	var vs := get_viewport_rect().size
	_box.position = ((vs - sz) * 0.5 - Vector2(0, 8)).round()

## Where its coins leave from: its middle, in viewport pixels.
func source() -> Vector2:
	return _box.position + _box.size * 0.5 if _box != null else get_viewport_rect().size * 0.5

func _process(dt: float) -> void:
	if _closing:
		return
	t += dt
	var k := PointsReward.pop(t / 0.3)
	_box.scale = Vector2(k, k)
	_box.modulate.a = clampf((TIME - t) / OUT, 0.0, 1.0)
	if t >= COINS_AT:
		_fly()
	if t >= TIME:
		_finish()

## The coins, once: as many as are still waiting to be shown (never coins already shown elsewhere).
func _fly() -> void:
	if _flown:
		return
	_flown = true
	var n := mini(pp, Wallet.unshown_for(PointsReward._career()))
	if n > 0:
		PointsReward.play(n, source())

func _finish() -> void:
	if _closing:
		return
	_fly()
	_closing = true
	closed.emit()
	queue_free()

## A tap, or confirm / back: it's over (its coins still fly).
func _input(e: InputEvent) -> void:
	if _closing or e.is_echo():
		return
	var tap: bool = (e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and e.pressed) \
		or (e is InputEventScreenTouch and e.pressed)
	if tap or e.is_action_pressed("ui_accept") or e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()

## Gone without a word (its screen went first): nothing more to show, nothing to call.
func dismiss() -> void:
	_closing = true
	queue_free()
