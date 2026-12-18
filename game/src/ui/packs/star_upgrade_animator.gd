class_name StarUpgradeAnimator
extends Control
## THE STARS (recruit packs): the five-star row over the card being
## upgraded, and every animation of it. It only SHOWS a rating: it never reads, rolls or changes
## one (the owner says what to show; the result was recorded at the purchase), so its timing, a
## skip, or how fast anyone taps can't change a recruit.
##
## Every filled star is the same gold, at every rating. What a climb is worth is told by how the
## star arrives, each one adding layers the last one didn't have:
##   ONE    the first star appears with a glint, then just breathes (the baseline: plain)
##   TWO    a point of light bursts into a star too big, bounces into place; the first star answers
##   THREE  anticipation, light drawn in, the star forms from it turning, a directional burst, a
##          wave of light across the three, a ripple behind the row
##   FOUR   the room hushes, the three pulse in turn, energy streams in under a build, the star
##          bursts in: a gold shockwave, layered particles, water ripples and droplets behind the
##          card, a jolt; the four bounce in sequence, a shimmer runs across them
##   FIVE   the signature: the room goes dark, the four light up one by one, gold drawn from all
##          over the screen into a big star forming over the card, turning and growing until it
##          bursts (shockwave, fragments, splash, star bubbles, ripples), then it flies to its
##          place trailing light, all five light together, a bright shimmer, FIVE-STAR RECRUIT!
## A no-climb is short and different in kind: the card gives, the stars dip, a soft tock. It never
## lights the next star (no fake near-miss) and has no red or harsh sound.
## After each climb the row keeps a quiet idle for its rating (breathing; a sparkle; a shimmer; a
## synchronised pulse with a moving highlight; a wave, shimmer and rising motes).
##
## Use:
##   var a := StarUpgradeAnimator.new(); owner.add_child(a)   (over the card)
##   a.attach_back(owner, index)          its back layer (veil, ripples, shockwaves) under the card
##   a.row_center / a.card_rect / a.card  where the row is, the card (RecruitCard: squash, jolt)
##   a.set_rating(n)                      show n stars at rest (no animation)
##   a.play_intro()                       the first star appearing
##   a.play_upgrade(to)                   the climb to `to` (2-5) from to - 1
##   a.play_attempt()                     a tap that didn't climb
##   a.finish_now()                       skip: straight to the end state, sounds stopped
##   signals: finished(stars) at the end of any sequence (also on a skip), impact(stars) on the
##   frame the new star lands
##   busy, duration, hush (0..1: the owner fades its own UI by it), motion (false: Reduce motion,
##   the same beats with no movement, particles or shake, much shorter)
## Drawn in code from star_fx.png (tools/art/make_star_fx.py), whole pixels on the 480 x 270
## canvas, the game's palette only. Sounds are assets/audio/st_*.wav, placed on the
## timelines below (tools/gen_audio.py), played on the SFX bus and only with sound effects on.

signal finished(stars: int)
signal impact(stars: int)

const ART := preload("res://assets/packs/star_fx.png")
const AUDIO := "res://assets/audio/%s.wav"
## The sprites in star_fx.png (make_star_fx.py's REGIONS).
const REG := {
	"gold": Rect2(0, 0, 17, 17), "white": Rect2(17, 0, 17, 17), "socket": Rect2(34, 0, 17, 17),
	"socket_hot": Rect2(51, 0, 17, 17), "core": Rect2(68, 0, 17, 17),
	"halo1": Rect2(0, 17, 29, 29), "halo2": Rect2(29, 17, 29, 29), "halo3": Rect2(58, 17, 29, 29),
	"spark0": Rect2(0, 46, 7, 7), "spark1": Rect2(7, 46, 7, 7), "spark2": Rect2(14, 46, 7, 7), "spark3": Rect2(21, 46, 7, 7),
	"mini_gold": Rect2(28, 46, 7, 7), "mini_white": Rect2(35, 46, 7, 7), "bubble": Rect2(42, 46, 9, 9), "drop": Rect2(51, 46, 3, 4),
}
## The star's body (make_star_fx.py's STAR), for the shimmer that runs over lit stars.
const MASK := [
	".......#.......", "......###......", "......###......", ".....#####.....", "###############",
	".#############.", "..###########..", "...#########...", "....#######....", "....#######....",
	"...#########...", "...####.####...", "..####...####..", "..###.....###..", ".##.........##.",
]
const MAX := 5
const STEP := 22.0            # star centre to star centre
## Each sequence's length (s), full motion / Reduce motion.
const DUR := {"intro": 0.45, 2: 0.5, 3: 0.85, 4: 1.25, 5: 2.4, "attempt": 0.22}
const DUR_REDUCED := {"intro": 0.15, 2: 0.2, 3: 0.25, 4: 0.35, 5: 0.7, "attempt": 0.12}
## Where each climb's new star lands (s into its sequence): impact(), the owner's card reactions.
const T_IMPACT := {2: 0.12, 3: 0.42, 4: 0.66, 5: 1.85}
const T5_BURST := 1.15        # FIVE: the big star bursts over the card
const T5_FLY := 1.55          # ...and flies to its place
const AMBER := Color("ffb13b")
const VEIL := Color(0.01, 0.03, 0.12)

var row_center := Vector2(240, 58)
var card_rect := Rect2(198, 80, 84, 118)
var card: Control = null       # the card being upgraded (RecruitCard): squashed, jolted
var motion := true
var stars := 1                 # the rating shown at rest (the end state of whatever is playing)
var mode := ""                 # "" idle, "intro", "up", "attempt"
var level := 0                 # the climb playing (2..5)
var t := 0.0
var duration := 0.0
var busy := false
var hush := 0.0                # 0..1, read by the owner to fade its buttons and hints
var dim := 0.0                 # 0..1 the veil behind the card (the back layer)
var shake := Vector2.ZERO
var idle_on := true

var back: Control              # the layer under the card
var slots: Array = []          # per star: {form, scale, rot, off, halo, vis}
var parts: Array = []
var rings: Array = []          # {at, r0, r1, t, dur, col, col2, ry, back, thick}
var bands: Array = []          # shimmer passes over the lit stars: {t, dur, w}
var trail: Array = []          # the FIVE star's flight: recent positions
var big := {}                  # the FIVE star while it's over the card: {at, scale, rot, form, halo}
var banner := {}               # {text, t, size, hold}
var _cues: Array = []          # [time, Callable], in order
var _cue_i := 0
var _idle_t := 0.0
var _idle_next := 0.0
var _clock := 0.0
var _rng := RandomNumberGenerator.new()
var _players: Array = []

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.seed = 1955
	for i in MAX:
		slots.append(_rest(i < stars))
	back = Control.new()
	back.name = "StarBack"
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.draw.connect(_draw_back)

## Puts the back layer (veil, ripples, shockwaves) into `parent` at child `index` (under the card).
func attach_back(parent: Node, index: int = -1) -> void:
	if back.get_parent() != null:
		back.get_parent().remove_child(back)
	parent.add_child(back)
	if index >= 0:
		parent.move_child(back, index)

func _exit_tree() -> void:
	if is_instance_valid(back) and back.get_parent() != null and back.get_parent() != self:
		back.queue_free()

func _rest(lit: bool) -> Dictionary:
	return {"form": "gold" if lit else "socket", "scale": Vector2.ONE, "rot": 0.0, "off": Vector2.ZERO, "halo": 0, "vis": true}

func slot_pos(i: int) -> Vector2:
	return (row_center + Vector2((i - (MAX - 1) / 2.0) * STEP, 0)).round()

# ------------------------------------------------------------------ the API
func set_rating(n: int) -> void:
	_stop_sequence()
	stars = clampi(n, 0, MAX)
	_settle_slots()
	queue_redraw()

func play_intro() -> void:
	_start("intro", 1)
	if not motion:
		_cue(0.0, func(): _snd("st_one"))
		_cue(0.02, func(): slots[0] = _rest(true))
		return
	slots[0].vis = false
	_cue(0.0, func(): _snd("st_one"))
	_cue(0.04, func(): _spark(slot_pos(0), 0.18))
	_cue(0.12, func():
		_burst(slot_pos(0), 4, [UI.GOLD, Color.WHITE], 30.0, -PI / 2, TAU, 0.0, 0.3))
	_cue(0.3, func(): _spark(slot_pos(0) + Vector2(6, -6), 0.24))

func play_upgrade(to: int) -> void:
	to = clampi(to, 2, MAX)
	_start("up", to)
	level = to
	_snd_at(0.0, "st_up%d" % to)
	_cue(_impact_t(), func(): impact.emit(level))
	if not motion:
		_cues_reduced(to)
	else:
		call("_cues_%d" % to)

func play_attempt() -> void:
	_start("attempt", stars)
	_cue(0.0, func(): _snd("st_soft"))
	if motion and card != null:
		_squash_card(Vector2(1.04, 0.93), 0.2)

## Skip: the end state now (the rating as the owner last asked), the sound cut short.
func finish_now() -> void:
	if mode == "":
		return
	for p in _players:
		if p.playing:
			p.stop()
	parts = parts.filter(func(pt): return pt.k in ["px", "mini", "drop", "bubble"])
	rings = []
	bands = []
	trail = []
	big = {}
	_end()

# ------------------------------------------------------------------ sequencing
func _start(m: String, to: int) -> void:
	_stop_sequence()
	mode = m
	busy = true
	t = 0.0
	stars = to
	var table: Dictionary = DUR if motion else DUR_REDUCED
	duration = float(table["intro" if m == "intro" else ("attempt" if m == "attempt" else to)])
	_cues = []
	_cue_i = 0
	# the row as it stands before: lit up to the last rating, the new star's socket still empty
	var lit_before := to if m == "attempt" else to - 1
	for i in MAX:
		slots[i] = _rest(i < lit_before)
	bands = []

func _stop_sequence() -> void:
	mode = ""
	busy = false
	_cues = []
	_cue_i = 0
	dim = 0.0
	hush = 0.0
	shake = Vector2.ZERO
	big = {}
	trail = []
	if card != null and is_instance_valid(card):
		card.set("jolt", Vector2.ZERO)

func _cue(at: float, f: Callable) -> void:
	_cues.append([at, f])
	_cues.sort_custom(func(a, b): return a[0] < b[0])

func _snd_at(at: float, n: String) -> void:
	_cue(at, func(): _snd(n))

func _impact_t() -> float:
	if not motion:
		return duration * 0.3
	return float(T_IMPACT[level])

func _end() -> void:
	var was := mode
	mode = ""
	busy = false
	dim = 0.0
	hush = 0.0
	shake = Vector2.ZERO
	big = {}
	_settle_slots()
	if card != null and is_instance_valid(card):
		card.set("jolt", Vector2.ZERO)
		card.scale = Vector2.ONE
	_idle_t = 0.0
	_idle_next = 0.6
	queue_redraw()
	back.queue_redraw()
	if was != "":
		finished.emit(stars)

func _settle_slots() -> void:
	for i in MAX:
		slots[i] = _rest(i < stars)

func _process(delta: float) -> void:
	_clock += delta
	if mode != "":
		t += delta
		while _cue_i < _cues.size() and float(_cues[_cue_i][0]) <= t:
			var f: Callable = _cues[_cue_i][1]
			_cue_i += 1
			f.call()
		_animate()
		if t >= duration:
			while _cue_i < _cues.size():   # (a long frame: nothing is lost)
				var f2: Callable = _cues[_cue_i][1]
				_cue_i += 1
				f2.call()
			_end()
	elif motion and idle_on and visible:
		_idle(delta)
	_step_fx(delta)
	if banner.size() > 0:
		banner.t = float(banner.t) + delta
		if float(banner.t) > float(banner.hold):
			banner = {}
	queue_redraw()
	back.queue_redraw()

# ------------------------------------------------------------------ curves
static func _k(x: float, a: float, b: float) -> float:
	return clampf((x - a) / (b - a), 0.0, 1.0)

static func _out(k: float) -> float:
	return 1.0 - pow(1.0 - k, 3.0)

static func _in(k: float) -> float:
	return k * k * k

## A value released from `from` settling on 1 with a damped overshoot, `u` s after the release.
static func _settle(u: float, from: float, freq: float = 16.0, damp: float = 8.0) -> float:
	if u <= 0.0:
		return from
	return 1.0 + (from - 1.0) * exp(-damp * u) * cos(freq * u)

## Squash and stretch on a settle: x and y swap a little of their scale, dying away.
static func _squash(u: float, amt: float = 0.14) -> Vector2:
	if u <= 0.0:
		return Vector2.ONE
	var w := amt * exp(-9.0 * u) * sin(20.0 * u)
	return Vector2(1.0 + w, 1.0 - w)

## A quick swell to `amp` and back over [at, at + len].
static func _pop(x: float, at: float, len: float, amp: float) -> float:
	if x < at or x > at + len:
		return 1.0
	return 1.0 + amp * sin(PI * (x - at) / len)

## A hop up `h` px over [at, at + len] (whole pixels).
static func _hop(x: float, at: float, len: float, h: float) -> float:
	if x < at or x > at + len:
		return 0.0
	return -roundf(h * sin(PI * (x - at) / len))

static func _flash(x: float, at: float, len: float = 0.04) -> bool:
	return x >= at and x < at + len

# ------------------------------------------------------------------ the climbs (cues)
func _cues_2() -> void:
	var n := 1
	_cue(0.04, func(): _spark(slot_pos(n), 0.08, 0))
	_cue(0.12, func():
		_burst(slot_pos(n), 10, [UI.GOLD, Color.WHITE, AMBER], 62.0, -PI / 2, TAU, 70.0, 0.4)
		_banner("STAR UPGRADE!", 8, 0.75))
	_cue(0.34, func(): _spark(slot_pos(n) + Vector2(7, -7), 0.2))

func _cues_3() -> void:
	var n := 2
	_cue(0.06, func(): _gather(slot_pos(n), 20, 24.0, 40.0, 0.03, 0.3, 0.0))
	_cue(0.42, func():
		var at := slot_pos(n)
		_burst(at, 16, [UI.GOLD, Color.WHITE, AMBER], 85.0, -PI / 2 + 0.35, 1.7, 80.0, 0.5)
		_burst(at, 5, ["mini_gold"], 55.0, -PI / 2 + 0.35, 1.4, 110.0, 0.6)
		_ring(at, 4.0, 28.0, 0.22, Color.WHITE, UI.GOLD, 1.0, false)
		_ring(row_center + Vector2(0, 4), 12.0, 86.0, 0.55, UI.WATER_SHINE, UI.ACCENT, 0.34, true)
		_banner("STAR UPGRADE!", 16, 0.8))
	_cue(0.52, func(): _ring(row_center + Vector2(0, 4), 8.0, 62.0, 0.5, UI.ACCENT, UI.WATER_LIGHT, 0.34, true))

func _cues_4() -> void:
	var n := 3
	_cue(0.25, func():
		for i in 3:
			_gather(slot_pos(n), 4, 0.0, 0.0, 0.0, 0.32 + i * 0.03, 0.0, slot_pos(i))
		_gather(slot_pos(n), 12, 46.0, 80.0, 0.04, 0.34, 0.0))
	_cue(0.66, func():
		var at := slot_pos(n)
		_ring(at, 6.0, 120.0, 0.55, UI.GOLD, Color.WHITE, 1.0, true, 2)
		_ring(at, 4.0, 30.0, 0.2, Color.WHITE, UI.GOLD, 1.0, false)
		_burst(at, 24, [UI.GOLD, Color.WHITE, AMBER, UI.GOLD], 100.0, -PI / 2, TAU, 70.0, 0.55)
		_burst(at, 10, ["mini_gold", "mini_white"], 60.0, -PI / 2, TAU, 120.0, 0.85)
		for k in 6:
			_spark(at + Vector2(_rng.randf_range(-44, 44), _rng.randf_range(-16, 20)), 0.3 + k * 0.03, -1, 0.05 * k)
		_splash(0.8)
		_squash_card(Vector2(1.05, 0.94), 0.35)
		_banner("FOUR STARS!", 16, 0.85))
	_cue(0.74, func(): _ripple_card(1, 0.0))

func _cues_5() -> void:
	var n := 4
	var f := _form_at()
	_cue(0.30, func():
		var sz := get_viewport_rect().size
		for k in 34:
			var from := Vector2(_rng.randf_range(0, sz.x), _rng.randf_range(0, sz.y))
			if from.distance_to(f) < 110.0:
				from = f + (from - f).normalized() * 130.0 if from != f else f + Vector2(130, 0)
			_seek(from, f, 0.015 * k, _rng.randf_range(0.42, 0.62), _rng.randf_range(-0.9, 0.9)))
	_cue(0.42, func():
		for k in 5:
			var from := Vector2(f.x + _rng.randf_range(-90, 90), card_rect.end.y + 30)
			_seek(from, f, 0.06 * k, 0.55, _rng.randf_range(-0.4, 0.4), "bubble"))
	_cue(0.70, func(): big = {"at": f, "scale": 1.0, "rot": 0.0, "form": "spark1", "halo": 0})
	_cue(T5_BURST, func():
		_ring(f, 10.0, 200.0, 0.65, UI.GOLD, Color.WHITE, 1.0, true, 3)
		_cue_ring_later(f)
		_ring(f, 6.0, 44.0, 0.22, Color.WHITE, UI.GOLD, 1.0, false, 2)
		_burst(f, 40, [UI.GOLD, Color.WHITE, AMBER, UI.GOLD], 125.0, -PI / 2, TAU, 70.0, 0.7)
		_burst(f, 14, ["mini_gold", "mini_white", "mini_gold"], 75.0, -PI / 2, TAU, 120.0, 1.0)
		for k in 10:
			_spark(f + Vector2(_rng.randf_range(-70, 70), _rng.randf_range(-50, 40)), 0.3, -1, 0.04 * k)
		_splash(1.0)
		_ripple_card(3, 0.0)
		_squash_card(Vector2(1.07, 0.92), 0.4))
	_cue(T5_BURST + 0.1, func():
		for k in 6:
			_seek(f + Vector2(_rng.randf_range(-40, 40), 30), f + Vector2(_rng.randf_range(-70, 70), -120), 0.08 * k, 1.1, 0.3, "bubble_up"))
	_cue(1.85, func():
		var at := slot_pos(n)
		_ring(at, 4.0, 32.0, 0.25, Color.WHITE, UI.GOLD, 1.0, false, 2)
		_burst(at, 14, [UI.GOLD, Color.WHITE], 70.0, -PI / 2, TAU, 60.0, 0.45)
		trail = [])
	_cue(1.90, func(): _banner("FIVE-STAR RECRUIT!", 16, 2.2, true))
	_cue(2.02, func():
		for i in MAX:
			_spark(slot_pos(i) + Vector2(7, -8), 0.24, -1, i * 0.05))

## FIVE: a second, amber shockwave just behind the first.
func _cue_ring_later(f: Vector2) -> void:
	get_tree().create_timer(0.08).timeout.connect(func():
		if mode == "up" and level == 5:
			_ring(f, 8.0, 150.0, 0.55, AMBER, UI.GOLD, 1.0, true, 2))

## Reduce motion: the same moments, no movement. The new star lights white for a beat, then gold.
func _cues_reduced(to: int) -> void:
	var n := to - 1
	slots[n] = _rest(false)
	_cue(duration * 0.3, func():
		slots[n] = _rest(true)
		slots[n].form = "white")
	_cue(duration * 0.3 + 0.06, func(): slots[n].form = "gold")
	if to >= 3:
		_cue(duration * 0.3, func(): slots[n].halo = mini(to - 1, 3))
	if to == 5:
		_cue(duration * 0.35, func(): _banner("FIVE-STAR RECRUIT!", 16, 2.0, false))
	elif to == 4:
		_cue(duration * 0.3, func(): _banner("FOUR STARS!", 16, 0.8))
	else:
		_cue(duration * 0.3, func(): _banner("STAR UPGRADE!", 8 if to == 2 else 16, 0.7))

# ------------------------------------------------------------------ the climbs (per frame)
func _animate() -> void:
	if mode == "intro":
		_anim_intro()
	elif mode == "attempt":
		_anim_attempt()
	elif mode == "up" and motion:
		call("_anim_%d" % level)
	shake = shake.round()
	if card != null and is_instance_valid(card):
		card.set("jolt", shake)

func _anim_intro() -> void:
	if not motion:
		return
	var s: Dictionary = slots[0]
	s.vis = t >= 0.05
	if t < 0.12:
		s.form = "white"
		s.scale = Vector2.ONE * lerpf(0.25, 1.35, _out(_k(t, 0.05, 0.12)))
	else:
		s.form = "gold"
		s.scale = Vector2.ONE * _settle(t - 0.12, 1.35, 18.0, 9.0) * _squash(t - 0.12, 0.1)

func _anim_attempt() -> void:
	if not motion:
		return
	for i in stars:
		var s: Dictionary = slots[i]
		s.scale = Vector2.ONE * (2.0 - _pop(t, 0.0, 0.16, 0.12))
		s.off = Vector2(0, -_hop(t, 0.0, 0.16, 1.0))

func _anim_2() -> void:
	var n := 1
	var s: Dictionary = slots[n]
	if t < 0.04:
		s.form = "socket"
	elif t < 0.06:
		s.vis = false                      # (the point of light: a spark, from the cue)
	elif t < 0.12:
		s.vis = true
		s.form = "white"
		s.scale = Vector2.ONE * lerpf(0.25, 1.7, _out(_k(t, 0.06, 0.12)))
		s.off = Vector2(0, -6)
	else:
		var u := t - 0.12
		s.form = "white" if u < 0.03 else "gold"
		s.scale = Vector2.ONE * _settle(u, 1.7, 17.0, 8.0) * _squash(u, 0.16)
		s.off = Vector2(0, -roundf(6.0 * exp(-9.0 * u) * absf(cos(13.0 * u))))
	# the first star answers
	var o: Dictionary = slots[0]
	o.scale = Vector2.ONE * _pop(t, 0.16, 0.18, 0.25)
	o.form = "white" if _flash(t, 0.16, 0.03) else "gold"

func _anim_3() -> void:
	var n := 2
	# anticipation: the row crouches, the socket blinks
	for i in MAX:
		var s: Dictionary = slots[i]
		if i < n:
			var crouch := _k(t, 0.0, 0.08) * (1.0 - _k(t, 0.08, 0.14))
			s.scale = Vector2(1.0 + 0.12 * crouch, 1.0 - 0.18 * crouch)
			s.off = Vector2(0, roundf(2.0 * crouch))
	var s2: Dictionary = slots[n]
	if t < 0.30:
		s2.form = "socket_hot" if (_flash(t, 0.04, 0.04) or _flash(t, 0.2, 0.03) or _flash(t, 0.27, 0.03)) else "socket"
		s2.scale = Vector2.ONE * _pop(t, 0.0, 0.14, 0.15)
	elif t < 0.42:
		var k := _k(t, 0.30, 0.42)
		s2.form = "core" if t < 0.38 else "white"
		s2.scale = Vector2.ONE * lerpf(0.3, 1.6, _out(k))
		s2.rot = lerpf(-0.9, 0.25, _out(k))
		s2.halo = 1
	else:
		var u := t - 0.42
		s2.form = "white" if u < 0.04 else "gold"
		s2.scale = Vector2.ONE * _settle(u, 1.6, 15.0, 7.0) * _squash(u, 0.15)
		s2.rot = 0.25 * exp(-7.0 * u) * cos(12.0 * u)
		s2.halo = 2 if u < 0.12 else (1 if u < 0.3 else 0)
	# the wave of light across the three
	for i in 3:
		var at := 0.50 + i * 0.08
		var s: Dictionary = slots[i]
		if t >= 0.48:
			s.form = "white" if _flash(t, at, 0.04) else "gold"
			s.scale = (s.scale as Vector2) * _pop(t, at, 0.14, 0.28)
			s.off = Vector2(0, _hop(t, at, 0.14, 3.0))

func _anim_4() -> void:
	var n := 3
	dim = 0.5 * _out(_k(t, 0.0, 0.15)) * (1.0 - _k(t, 1.05, 1.25))
	hush = _k(t, 0.0, 0.12) * (1.0 - _k(t, 1.05, 1.25))
	for i in 3:
		var s: Dictionary = slots[i]
		var at := 0.10 + i * 0.10
		s.form = "white" if (_flash(t, at, 0.03) or _flash(t, 0.66, 0.03)) else "gold"
		s.scale = Vector2.ONE * _pop(t, at, 0.12, 0.35)
		s.halo = 1 if (t >= at and t < at + 0.1) or (t >= 0.66 and t < 0.8) else 0
	var s3: Dictionary = slots[n]
	if t < 0.62:
		var heat := _k(t, 0.3, 0.62)
		var period := lerpf(0.16, 0.04, heat)
		s3.form = "socket_hot" if t > 0.3 and fmod(t, period) < period * 0.5 else "socket"
		s3.off = Vector2(_rng.randi_range(-1, 1), _rng.randi_range(-1, 1)) if heat > 0.2 and int(t * 30.0) % 2 == 0 else Vector2.ZERO
		s3.scale = Vector2.ONE * (1.0 + 0.12 * heat * (0.5 + 0.5 * sin(t * 60.0)))
		s3.halo = 1 if heat > 0.5 else 0
	elif t < 0.66:
		s3.form = "white"
		s3.off = Vector2.ZERO
		s3.scale = Vector2.ONE * lerpf(0.3, 2.2, _out(_k(t, 0.62, 0.66)))
		s3.halo = 0
	else:
		var u := t - 0.66
		s3.form = "white" if u < 0.04 else "gold"
		s3.scale = Vector2.ONE * _settle(u, 2.2, 14.0, 6.0) * _squash(u, 0.18)
		s3.halo = 3 if u < 0.14 else (2 if u < 0.3 else (1 if u < 0.45 else 0))
	# the jolt
	var j := t - 0.66
	shake = Vector2(roundf(2.0 * exp(-14.0 * j) * sin(j * 70.0)), roundf(1.0 * exp(-14.0 * j) * sin(j * 53.0))) if j > 0.0 and j < 0.25 else Vector2.ZERO
	# the four bounce in sequence
	if t >= 0.8:
		for i in 4:
			var at := 0.80 + i * 0.06
			var s: Dictionary = slots[i]
			s.off = Vector2(0, _hop(t, at, 0.14, 5.0))
			var land := t - (at + 0.14)
			if land > 0.0 and land < 0.12:
				s.scale = (s.scale as Vector2) * Vector2(1.0 + 0.15 * (1.0 - land / 0.12), 1.0 - 0.15 * (1.0 - land / 0.12))
	if t >= 0.95 and bands.is_empty() and t < 1.0:
		bands.append({"t": 0.0, "dur": 0.3, "w": 3.0})

func _anim_5() -> void:
	var n := 4
	var f := _form_at()
	dim = 0.85 * _out(_k(t, 0.0, 0.25)) * (1.0 - 0.7 * _k(t, 1.95, 2.4))
	hush = _k(t, 0.0, 0.15) * (1.0 - _k(t, 2.1, 2.4))
	# the four light up in turn (and stay bright through the build)
	for i in 4:
		var s: Dictionary = slots[i]
		var at := 0.15 + i * 0.12
		s.form = "white" if _flash(t, at, 0.04) else "gold"
		s.scale = Vector2.ONE * _pop(t, at, 0.14, 0.4)
		s.halo = 2 if t >= at and t < at + 0.12 else (1 if t >= at and t < 1.85 else 0)
	# the empty socket calls, harder and harder
	var s4: Dictionary = slots[n]
	if t < 1.85:
		var heat := _k(t, 0.4, 1.1)
		var period := lerpf(0.25, 0.05, heat)
		s4.vis = true
		s4.form = "socket_hot" if t > 0.4 and fmod(t, period) < period * 0.5 else "socket"
		s4.scale = Vector2.ONE * (1.0 + 0.15 * heat * (0.5 + 0.5 * sin(t * 40.0)))
		s4.halo = 1 if heat > 0.6 else 0
	# the big star over the card: forming, bursting, holding, flying
	if t >= 0.70 and t < 1.85:
		if t < 0.85:
			big.form = "spark1" if t < 0.78 else "spark2"
			big.scale = 1.0 + _k(t, 0.7, 0.85)
			big.rot = 0.0
		elif t < 1.08:
			big.form = "core"
			var k := _k(t, 0.85, 1.15)
			big.scale = lerpf(1.0, 3.3, _out(k))
			big.rot = -TAU * (1.0 - _out(k))
			big.halo = 0
		elif t < T5_BURST:
			big.form = "white"
			big.scale = lerpf(1.0, 3.3, _out(_k(t, 0.85, 1.15)))
			big.rot = -TAU * (1.0 - _out(_k(t, 0.85, 1.15)))
		elif t < T5_FLY:
			var u := t - T5_BURST
			big.form = "white" if u < 0.05 else "gold"
			big.scale = 3.0 * _settle(u, 1.1, 10.0, 6.0) * (1.0 + 0.04 * sin(u * 9.0))
			big.rot = 0.08 * sin(u * 7.0)
			big.halo = 3
			big.at = f
		else:
			var k2 := _k(t, T5_FLY, 1.85)
			var e := k2 * k2 * (3.0 - 2.0 * k2)
			var to := slot_pos(n)
			var ctrl := (f + to) * 0.5 + Vector2(0, -70)
			var p := f.lerp(ctrl, e).lerp(ctrl.lerp(to, e), e)
			big.at = p
			big.scale = lerpf(3.0, 1.2, e)
			big.rot = TAU * e
			big.form = "gold"
			big.halo = 2
			trail.push_front(p)
			if trail.size() > 14:
				trail.pop_back()
	elif t >= 1.85:
		big = {}
		var u := t - 1.85
		s4.form = "white" if u < 0.04 else "gold"
		s4.scale = Vector2.ONE * _settle(u, 1.5, 15.0, 7.0) * _squash(u, 0.16)
		s4.halo = 2 if u < 0.2 else 1
	# the burst's jolt
	var j := t - T5_BURST
	shake = Vector2(roundf(3.0 * exp(-11.0 * j) * sin(j * 62.0)), roundf(2.0 * exp(-11.0 * j) * sin(j * 47.0))) if j > 0.0 and j < 0.35 else Vector2.ZERO
	# all five together: a white beat, then a wave of hops in time with the blips
	if t >= 1.85:
		for i in MAX:
			var s: Dictionary = slots[i]
			var at := 1.88 + i * 0.05
			if i < n:
				s.form = "white" if _flash(t, 1.85, 0.04) or _flash(t, at, 0.03) else "gold"
				s.scale = Vector2.ONE * _pop(t, at, 0.14, 0.3)
			s.off = Vector2(0, _hop(t, at, 0.16, 5.0))
			s.halo = 2 if t < 2.15 else 1
	if t >= 2.0 and bands.is_empty() and t < 2.05:
		bands.append({"t": 0.0, "dur": 0.28, "w": 5.0})
	if t >= 2.15 and bands.is_empty() and t < 2.2:
		bands.append({"t": 0.0, "dur": 0.24, "w": 3.0})

## FIVE: where the big star forms: over the card, a little above its middle.
func _form_at() -> Vector2:
	return (card_rect.get_center() + Vector2(0, -12)).round()

# ------------------------------------------------------------------ idle
func _idle(delta: float) -> void:
	_idle_t += delta
	for i in MAX:
		slots[i] = _rest(i < stars)
	match stars:
		1:
			# breathing: a soft glow comes and goes
			var b := 0.5 + 0.5 * sin(_idle_t * 2.4)
			slots[0].halo = 1 if b > 0.72 else 0
		2:
			if _idle_t >= _idle_next:
				_idle_next = _idle_t + 1.7
				var i := int(_idle_t / 1.7) % 2
				_spark(slot_pos(i) + Vector2(6, -6), 0.26)
		3:
			if _idle_t >= _idle_next:
				_idle_next = _idle_t + 2.4
				bands.append({"t": 0.0, "dur": 0.55, "w": 2.0, "only": 3})
		4:
			var ph := fmod(_idle_t, 2.4)
			for i in 4:
				slots[i].scale = Vector2.ONE * _pop(ph, 0.0, 0.22, 0.12)
				slots[i].halo = 1 if ph < 0.22 else 0
			if _idle_t >= _idle_next:
				_idle_next = _idle_t + 2.4
				get_tree().create_timer(1.2).timeout.connect(func(): if mode == "" and stars == 4: bands.append({"t": 0.0, "dur": 0.4, "w": 2.0}))
		5:
			for i in MAX:
				var w := sin(_idle_t * 3.0 - i * 0.7)
				slots[i].off = Vector2(0, roundf(-w))
				slots[i].halo = 1 if w > 0.85 else 0   # (the glow rides the wave's crest)
			if _idle_t >= _idle_next:
				_idle_next = _idle_t + 1.8
				bands.append({"t": 0.0, "dur": 0.45, "w": 3.0})
			if _rng.randf() < delta * 3.0:
				var at := slot_pos(_rng.randi_range(0, 4)) + Vector2(_rng.randf_range(-6, 6), -4)
				parts.append({"k": "px", "p": at, "v": Vector2(_rng.randf_range(-4, 4), -14), "g": 0.0, "life": 0.9, "t": 0.0,
					"col": UI.GOLD if _rng.randf() < 0.7 else Color.WHITE, "size": 1})

# ------------------------------------------------------------------ effects
func _burst(at: Vector2, n: int, kinds: Array, speed: float, dir: float, spread: float, g: float, life: float) -> void:
	if not motion:
		return
	for i in n:
		var a := dir + _rng.randf_range(-spread / 2.0, spread / 2.0)
		var v := Vector2(cos(a), sin(a)) * speed * _rng.randf_range(0.45, 1.0)
		var kind = kinds[i % kinds.size()]
		if kind is String:
			parts.append({"k": "mini", "spr": kind, "p": at, "v": v, "g": g, "life": life * _rng.randf_range(0.7, 1.0), "t": 0.0,
				"rot": _rng.randf() * TAU, "spin": _rng.randf_range(-9, 9)})
		else:
			parts.append({"k": "px", "p": at, "v": v, "g": g, "life": life * _rng.randf_range(0.6, 1.0), "t": 0.0,
				"col": kind, "size": 1 + int(i % 3 == 0)})

## Light drawn toward `to`: `n` motes from a ring of radius r0..r1 round it (or from `from`).
func _gather(to: Vector2, n: int, r0: float, r1: float, delay_step: float, travel: float, _swirl: float, from: Vector2 = Vector2.INF) -> void:
	if not motion:
		return
	for i in n:
		var src := from
		if src == Vector2.INF:
			var a := _rng.randf() * TAU
			src = to + Vector2(cos(a), sin(a) * 0.7) * _rng.randf_range(r0, r1)
		else:
			src += Vector2(_rng.randf_range(-3, 3), _rng.randf_range(-3, 3))
		_seek(src, to, i * delay_step * 0.5, travel, _rng.randf_range(-0.7, 0.7))

## One mote travelling from `from` to `to`, curving (`curl`), speeding up, with a short trail.
func _seek(from: Vector2, to: Vector2, delay: float, travel: float, curl: float, kind: String = "seek") -> void:
	if not motion:
		return
	parts.append({"k": kind, "from": from, "to": to, "p": from, "delay": delay, "life": delay + travel, "t": 0.0,
		"curl": curl, "trail": [], "col": UI.GOLD if _rng.randf() < 0.75 else Color.WHITE})

func _spark(at: Vector2, life: float, frame: int = -1, delay: float = 0.0) -> void:
	if not motion:
		return
	parts.append({"k": "spark", "p": at.round(), "life": life + delay, "delay": delay, "t": 0.0, "frame": frame})

func _ring(at: Vector2, r0: float, r1: float, dur: float, col: Color, col2: Color, ry: float, on_back: bool, thick: int = 1) -> void:
	if not motion:
		return
	rings.append({"at": at, "r0": r0, "r1": r1, "t": 0.0, "dur": dur, "col": col, "col2": col2, "ry": ry, "back": on_back, "thick": thick})

## Water behind the card: flat ripples on the pool's surface from under it.
func _ripple_card(n: int, delay: float) -> void:
	var at := Vector2(card_rect.get_center().x, card_rect.end.y - 8).round()
	var cols := [UI.WATER_SHINE, UI.ACCENT, UI.GOLD]
	for k in n:
		var d := delay + k * 0.12
		var r1 := 120.0 + k * 30.0
		var col: Color = cols[k % cols.size()]
		if d <= 0.0:
			_ring(at, 24.0, r1, 0.8, col, UI.WATER_LIGHT, 0.26, true)
		else:
			get_tree().create_timer(d).timeout.connect(func(): if mode == "up": _ring(at, 24.0, r1, 0.8, col, UI.WATER_LIGHT, 0.26, true))

## A splash off the card's foot: droplets up and falling back, a few star bubbles.
func _splash(strength: float) -> void:
	if not motion:
		return
	var base := Vector2(card_rect.get_center().x, card_rect.end.y - 4)
	for i in int(14 * strength):
		var x := _rng.randf_range(-card_rect.size.x * 0.6, card_rect.size.x * 0.6)
		var v := Vector2(x * 0.9 + _rng.randf_range(-20, 20), -_rng.randf_range(90, 160) * strength)
		parts.append({"k": "drop", "p": base + Vector2(x * 0.5, 0), "v": v, "g": 300.0, "life": 0.9, "t": 0.0})
	for i in int(6 * strength):
		var p := base + Vector2(_rng.randf_range(-40, 40), -_rng.randf_range(0, 20))
		parts.append({"k": "px", "p": p, "v": Vector2(_rng.randf_range(-30, 30), -_rng.randf_range(60, 120)), "g": 260.0,
			"life": 0.7, "t": 0.0, "col": UI.WATER_SHINE, "size": 1})

func _squash_card(to: Vector2, dur: float) -> void:
	if card == null or not is_instance_valid(card) or not motion:
		return
	var tw := card.create_tween()
	tw.tween_property(card, "scale", to, 0.05).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func _banner(text: String, sz: int, hold: float, letters: bool = false) -> void:
	banner = {"text": text, "t": 0.0, "size": sz, "hold": hold, "letters": letters and motion}

func _step_fx(delta: float) -> void:
	var alive: Array = []
	for pt in parts:
		pt.t = float(pt.t) + delta
		if float(pt.t) >= float(pt.life):
			continue
		match String(pt.k):
			"seek", "bubble", "bubble_up":
				var k := clampf((float(pt.t) - float(pt.delay)) / (float(pt.life) - float(pt.delay)), 0.0, 1.0)
				if k > 0.0:
					var from: Vector2 = pt.from
					var to: Vector2 = pt.to
					var e := k * k if pt.k == "seek" else k
					var side := (to - from).orthogonal() * float(pt.curl) * sin(PI * e) * (0.5 if pt.k == "seek" else 0.2)
					if pt.k != "seek":
						side += Vector2(sin(float(pt.t) * 9.0) * 2.0, 0)
					var trl: Array = pt.trail
					trl.push_front(pt.p)
					if trl.size() > 5:
						trl.pop_back()
					pt.p = from.lerp(to, e) + side
			"spark":
				pass
			_:
				pt.v = (pt.v as Vector2) + Vector2(0, float(pt.get("g", 0.0))) * delta
				pt.p = (pt.p as Vector2) + (pt.v as Vector2) * delta
				if pt.k == "mini":
					pt.rot = float(pt.rot) + float(pt.spin) * delta
		alive.append(pt)
	parts = alive
	var keep: Array = []
	for rg in rings:
		rg.t = float(rg.t) + delta
		if float(rg.t) < float(rg.dur):
			keep.append(rg)
	rings = keep
	var nb: Array = []
	for b in bands:
		b.t = float(b.t) + delta
		if float(b.t) < float(b.dur):
			nb.append(b)
	bands = nb

# ------------------------------------------------------------------ drawing
func _spr(ci: CanvasItem, name: String, at: Vector2, scl: Vector2 = Vector2.ONE, rot: float = 0.0, tint: Color = Color.WHITE) -> void:
	var r: Rect2 = REG[name]
	ci.draw_set_transform((at + shake).round(), rot, scl)
	ci.draw_texture_rect_region(ART, Rect2(-(r.size / 2.0).floor(), r.size), r, tint)
	ci.draw_set_transform(Vector2.ZERO)

## A star's glow, `h` steps (1-3). At rest: the dithered halo sprites. Scaled or turning: stepped
## solid outlines (the white silhouette tinted bronze, then amber, then gold, each a little bigger),
## because a dithered ring blown up stops being pixel art.
func _glow(at: Vector2, scl: Vector2, rot: float, h: int) -> void:
	if h <= 0:
		return
	if absf(scl.x - 1.0) < 0.05 and absf(scl.y - 1.0) < 0.05 and absf(rot) < 0.01:
		_spr(self, "halo%d" % mini(h, 3), at)
		return
	var cols := [UI.GOLD, AMBER, UI.BRONZE]
	for k in range(mini(h, 3), 0, -1):
		var px := 17.0 * scl.x
		var grow := (px + 4.0 * k) / px
		_spr(self, "white", at, scl * grow, rot, cols[k - 1])

func _draw_back() -> void:
	var ci := back
	var sz := get_viewport_rect().size
	if dim > 0.0:
		ci.draw_rect(Rect2(Vector2.ZERO, sz), Color(VEIL, 0.75 * dim))
	for rg in rings:
		if rg.back:
			_draw_ring(ci, rg)

func _draw() -> void:
	# the plate the row sits on
	var w := (MAX - 1) * STEP + 17.0 + 10.0
	var plate := Rect2(roundf(row_center.x - w / 2.0), roundf(row_center.y - 12), w, 24)
	draw_rect(plate.grow(1), UI.INK)
	draw_rect(plate, Deck.NAVY)
	draw_rect(Rect2(plate.position.x, plate.position.y, plate.size.x, 1), UI.SHADOW)
	for rg in rings:
		if not rg.back:
			_draw_ring(self, rg)
	# the five star's flight trail
	for i in trail.size():
		var p: Vector2 = trail[i]
		var c := Color.WHITE if i < 2 else (UI.GOLD if i < 6 else (AMBER if i < 10 else UI.BRONZE))
		var s := 4 if i < 4 else (3 if i < 9 else 2)
		draw_rect(Rect2((p + shake).round() - Vector2(s, s) / 2.0, Vector2(s, s)), c)
	# the stars
	for i in MAX:
		var s: Dictionary = slots[i]
		if not s.vis:
			continue
		var at: Vector2 = slot_pos(i) + (s.off as Vector2)
		_glow(at, s.scale, float(s.rot), int(s.halo))
		_spr(self, String(s.form), at, s.scale, s.rot)
	for b in bands:
		_draw_band(b)
	for pt in parts:
		if pt.k in ["seek", "bubble", "bubble_up"]:
			_draw_seek(pt)
	if not big.is_empty() and String(big.form) != "":
		if not String(big.form).begins_with("spark"):
			_glow(big.at, Vector2.ONE * float(big.scale), float(big.rot) + 0.001, int(big.get("halo", 0)))
		_spr(self, String(big.form), big.at, Vector2.ONE * float(big.scale), float(big.rot))
	for pt in parts:
		if not pt.k in ["seek", "bubble", "bubble_up"]:
			_draw_part(pt)
	if not banner.is_empty():
		_draw_banner()

func _draw_seek(pt: Dictionary) -> void:
	if float(pt.t) < float(pt.delay):
		return
	if pt.k == "seek":
		var trl: Array = pt.trail
		for i in trl.size():
			draw_rect(Rect2((trl[i] as Vector2 + shake).round(), Vector2.ONE), AMBER if i < 2 else UI.BRONZE)
		draw_rect(Rect2((pt.p as Vector2 + shake).round(), Vector2(2, 2)), pt.col)
	else:
		_spr(self, "bubble", pt.p)

func _draw_part(pt: Dictionary) -> void:
	var k := clampf(float(pt.t) / float(pt.life), 0.0, 1.0)
	match String(pt.k):
		"px":
			if k > 0.7 and int(float(pt.t) * 24.0) % 2 == 0:
				return   # (flickers out: no alpha)
			var col: Color = pt.col
			if k > 0.55 and col == UI.GOLD:
				col = AMBER
			draw_rect(Rect2((pt.p as Vector2 + shake).round(), Vector2.ONE * int(pt.size)), col)
		"mini":
			if k > 0.75 and int(float(pt.t) * 20.0) % 2 == 0:
				return
			_spr(self, String(pt.spr), pt.p, Vector2.ONE, roundf(float(pt.rot) / (PI / 4.0)) * PI / 4.0)
		"drop":
			_spr(self, "drop", pt.p)
		"spark":
			if float(pt.t) < float(pt.delay):
				return
			var u := (float(pt.t) - float(pt.delay)) / maxf(0.01, float(pt.life) - float(pt.delay))
			var fr: int = int(pt.frame) if int(pt.frame) >= 0 else [0, 1, 2, 3, 1, 0][mini(int(u * 6.0), 5)]
			_spr(self, "spark%d" % fr, pt.p)

func _draw_ring(ci: CanvasItem, rg: Dictionary) -> void:
	var k := clampf(float(rg.t) / float(rg.dur), 0.0, 1.0)
	var r := lerpf(float(rg.r0), float(rg.r1), 1.0 - pow(1.0 - k, 2.0))
	var ry := float(rg.ry)
	var at: Vector2 = rg.at
	var n := int(r * 1.8) + 14
	var skip := 1 + int(k * 3.0)            # (it breaks up as it fades: fewer pixels, never alpha)
	var thick := int(rg.thick) if k < 0.5 else 1
	for i in n:
		if i % skip != 0:
			continue
		var a := i * TAU / n
		var p := at + Vector2(cos(a) * r, sin(a) * r * ry) + (shake if not rg.back else Vector2.ZERO)
		var col: Color = rg.col2 if k < 0.2 else rg.col
		ci.draw_rect(Rect2(p.round(), Vector2(thick, thick)), col)
		if k < 0.35 and thick > 1:
			ci.draw_rect(Rect2((at + Vector2(cos(a) * (r - 3), sin(a) * (r - 3) * ry)).round(), Vector2.ONE), rg.col2)

## A diagonal band of white running over the lit stars, left to right.
func _draw_band(b: Dictionary) -> void:
	var k := clampf(float(b.t) / float(b.dur), 0.0, 1.0)
	var lit := mini(stars, int(b.get("only", MAX)))
	if lit <= 0:
		return
	var x0 := slot_pos(0).x - 20.0
	var x1 := slot_pos(lit - 1).x + 20.0
	var bx := lerpf(x0, x1, k)
	var bw := float(b.w)
	for i in lit:
		var s: Dictionary = slots[i]
		if String(s.form) != "gold" or (s.scale as Vector2) != Vector2.ONE:
			continue
		var o := slot_pos(i) + (s.off as Vector2) + shake - Vector2(7, 7)
		for y in 15:
			var row: String = MASK[y]
			for x in 15:
				if row[x] != "#":
					continue
				var d := (o.x + x + y * 0.5) - bx
				if d >= 0.0 and d < bw:
					draw_rect(Rect2(o + Vector2(x, y), Vector2.ONE), Color.WHITE)

func _draw_banner() -> void:
	var text := String(banner.text)
	var sz := int(banner.size)
	var font := "big" if sz >= 16 else "caps"
	var u := float(banner.t)
	var y := row_center.y - 26.0 - (4.0 if sz >= 16 else 0.0)
	if bool(banner.letters):
		var total := Deck.text_w(text, sz, font)
		var x := roundf(row_center.x - total / 2.0)
		for i in text.length():
			var at := i * 0.025
			if u < at:
				break
			var ch := text[i]
			var hop := -roundf(4.0 * maxf(0.0, 1.0 - (u - at) / 0.12) * sin(minf(1.0, (u - at) / 0.12) * PI))
			var col := Color.WHITE if u - at < 0.05 else UI.GOLD
			Deck.shadow_text(self, x, y + hop, ch, sz, col, font)
			x += Deck.text_w(text.substr(0, i + 1), sz, font) - Deck.text_w(text.substr(0, i), sz, font)
	else:
		var rise := roundf(4.0 * maxf(0.0, 1.0 - u / 0.12)) if motion else 0.0
		Deck.shadow_text(self, row_center.x - 150, y + rise, text, sz, UI.GOLD, font, 1, 300)

# ------------------------------------------------------------------ sound
func _snd(n: String) -> void:
	if not Sfx.sfx_on or not ResourceLoader.exists(AUDIO % n):
		return
	var p: AudioStreamPlayer = null
	for q in _players:
		if not q.playing:
			p = q
			break
	if p == null:
		p = AudioStreamPlayer.new()
		p.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
		add_child(p)
		_players.append(p)
	p.stream = load(AUDIO % n)
	p.play()
