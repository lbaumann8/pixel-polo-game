class_name PenaltyFx
extends RefCounted
## THE PENALTY CAMERA: every 5 m penalty (in a game, and every shootout kick) shot like a
## broadcast's big moment. Art only: the play never reads any of it.
##
##   AIM      the ball still in the taker's hand: the camera creeps in on the goal, a tremor building
##            under it like a held breath, black bars slide in top and bottom, the edges darken and
##            throb on a heartbeat
##   SHOT     he lets fly: a hard jolt, a punch in, a white flash, speed lines rushing to the goal
##   RESULT   in (a heavy shake) or kept out (a sharp one); the bars and the zoom ease away
##
## Like ManUpCam it's one transform over the world layer (MatchScreen: view.cine), scaled about
## `pivot` (the goal end of the shot, on screen) with the shake on top; the bars, the vignette,
## the flash and the speed lines are drawn over it (draw), under the HUD.

const CREEP := 0.12          # how far the camera creeps in over the aim (1 + CREEP)
const CREEP_TIME := 1.6      # s to get there (ease-out)
const PUNCH := 0.07          # the extra push on the shot, snapping back
const BAR_H := 20.0          # px: the black bars at full
const TREMOR_MAX := 1.6      # px: the aim's tremor at its height
const SHOT_SHAKE := 7.0      # px: the shot's jolt...
const SHOT_SHAKE_T := 0.38   # ...gone in this long
const GOAL_SHAKE := 9.0
const GOAL_SHAKE_T := 0.6
const SAVE_SHAKE := 6.0
const SAVE_SHAKE_T := 0.4
const RELEASE := 0.6         # s the bars and zoom take to ease away after the result

enum Phase { IDLE, AIM, SHOT, OUT }
var phase := Phase.IDLE
var t := 0.0                 # s in this phase
var aim_t := 0.0             # s of aim (the creep and tremor)
var shake_t := 9.0           # s since the last jolt
var shake_px := 0.0
var shake_dur := 0.1
var flash := 0.0             # the white flash, 1 -> 0
var punch := 0.0             # the shot's push in, 1 -> 0
var scale := 1.0
var bars := 0.0              # 0..1
var offset := Vector2.ZERO
var pivot := Vector2.ZERO
var lines_t := 9.0           # s since the shot (the speed lines)
var _seed := 0.0
var _from_scale := 1.0
var _from_bars := 0.0

func active() -> bool:
	return phase != Phase.IDLE

## One frame. `penalty`: a penalty's play is on the water; `held`: its ball still in the taker's
## hand (and no intro holding it dead: `ready`).
func step(dt: float, penalty: bool, held: bool, ready: bool) -> void:
	t += dt
	shake_t += dt
	lines_t += dt
	flash = maxf(0.0, flash - dt / 0.12)
	punch = maxf(0.0, punch - dt / 0.3)
	match phase:
		Phase.IDLE:
			scale = 1.0
			bars = 0.0
			if penalty and held and ready:
				_go(Phase.AIM)
				aim_t = 0.0
				_seed = randf() * 100.0
		Phase.AIM:
			if not penalty:
				_go(Phase.OUT)
			elif ready:
				aim_t += dt
				var u := 1.0 - pow(1.0 - clampf(aim_t / CREEP_TIME, 0.0, 1.0), 3.0)
				scale = 1.0 + CREEP * u
				bars = clampf(aim_t / 0.35, 0.0, 1.0)
		Phase.SHOT:
			if not penalty:
				_go(Phase.OUT)
		Phase.OUT:
			var u := clampf(t / RELEASE, 0.0, 1.0)
			var e := u * u * (3.0 - 2.0 * u)
			scale = lerpf(_from_scale, 1.0, e)
			bars = lerpf(_from_bars, 0.0, e)
			if u >= 1.0 and shake_t > shake_dur:
				phase = Phase.IDLE
				scale = 1.0
				bars = 0.0
	offset = _shake()

func _go(p: int) -> void:
	phase = p
	t = 0.0
	_from_scale = scale
	_from_bars = bars

## He shoots: the jolt, the punch, the flash, the lines.
func shot() -> void:
	if phase == Phase.IDLE:
		bars = 1.0
	phase = Phase.SHOT
	t = 0.0
	punch = 1.0
	flash = 1.0
	lines_t = 0.0
	_jolt(SHOT_SHAKE, SHOT_SHAKE_T)

## The penalty's over: `outcome` "goal" (the heavy shake), "save" (a sharp one), else a small one.
func result(outcome: String) -> void:
	if phase == Phase.IDLE:
		return
	match outcome:
		"goal":
			_jolt(GOAL_SHAKE, GOAL_SHAKE_T)
		"save":
			_jolt(SAVE_SHAKE, SAVE_SHAKE_T)
			flash = 0.6
		_:
			_jolt(3.0, 0.25)
	_go(Phase.OUT)

func _jolt(px: float, dur: float) -> void:
	shake_px = px
	shake_dur = dur
	shake_t = 0.0

## The shake now, whole px: the last jolt dying away (squared), or the aim's tremor building.
func _shake() -> Vector2:
	var o := Vector2.ZERO
	if Game.reduce_motion():
		return o   # Reduce Motion: no jolts, no tremor (the creep, bars and flash stay)
	if shake_t < shake_dur:
		var k := 1.0 - shake_t / shake_dur
		var a := shake_px * k * k
		o += Vector2(sin(shake_t * 97.0 + 0.3) + 0.5 * sin(shake_t * 151.0), cos(shake_t * 83.0) + 0.5 * cos(shake_t * 131.0 + 1.1)) * a * 0.7
	if phase == Phase.AIM:
		var k := clampf(aim_t / CREEP_TIME, 0.0, 1.0)
		var a := TREMOR_MAX * k * k
		var s := floorf(aim_t * 24.0)   # (a fresh nudge 24 times a second: a nervous camera, not a wobble)
		o += Vector2(sin(s * 12.9898 + _seed), cos(s * 78.233 + _seed)) * a
	return o.round()

## The world layer's transform (scaled about the pivot, the shake on top); the identity at rest.
func xform() -> Transform2D:
	var sc := scale + PUNCH * punch * punch
	if is_equal_approx(sc, 1.0) and offset == Vector2.ZERO:
		return Transform2D.IDENTITY
	return Transform2D(0.0, Vector2(sc, sc), 0.0, (pivot * (1.0 - sc) + offset).round())

## Over the world layer, under the HUD: the vignette and its heartbeat, the speed lines, the bars,
## the flash. `goal_at`: the goal on screen (the lines rush there).
func draw(ci: CanvasItem, size: Vector2, goal_at: Vector2, clock: float) -> void:
	if phase == Phase.IDLE and flash <= 0.0:
		return
	# the edges darkening, throbbing on a heartbeat (two beats, a rest) while he aims
	var beat := 0.0
	if phase == Phase.AIM:
		var ph := fmod(aim_t, 0.9)
		beat = maxf(0.0, 1.0 - absf(ph - 0.05) / 0.08) + 0.6 * maxf(0.0, 1.0 - absf(ph - 0.25) / 0.08)
	var v := bars * (0.6 + 0.4 * beat)
	if v > 0.0:
		for i in 8:
			var d := 6.0 + i * 7.0
			var a := v * (1.0 - i / 8.0) * 0.3
			var c := Color(0.35 * beat, 0, 0.03, a)
			ci.draw_rect(Rect2(0, 0, d, size.y), c)
			ci.draw_rect(Rect2(size.x - d, 0, d, size.y), c)
	# speed lines: streaks from the edges rushing to the goal, just after the shot
	if lines_t < 0.45:
		var k := 1.0 - lines_t / 0.45
		for i in 22:
			var ang := TAU * (i / 22.0) + 0.13 * sin(i * 7.1)
			var dir := Vector2.from_angle(ang)
			var far := size.length() * 0.6
			var near := lerpf(far * 0.8, 40.0 + 18.0 * (i % 3), clampf(lines_t / 0.16, 0.0, 1.0))
			var a := goal_at + dir * far
			var b := goal_at + dir * near
			var steps := int(a.distance_to(b) / 2.0)
			var wide := 2.0 if i % 2 == 0 else 1.0
			for j in steps:
				var f := float(j) / maxf(1.0, steps)
				var q := a.lerp(b, f).round()
				ci.draw_rect(Rect2(q, Vector2(wide, wide)), Color(1, 1, 1, 0.9 * k * (0.25 + 0.75 * f)))
	# the bars, top and bottom
	if bars > 0.0:
		var h := roundf(BAR_H * (1.0 - pow(1.0 - bars, 3.0)))
		ci.draw_rect(Rect2(0, 0, size.x, h), Color(0, 0, 0, 0.92))
		ci.draw_rect(Rect2(0, size.y - h, size.x, h), Color(0, 0, 0, 0.92))
		if h >= 2.0:
			var gold := Color(UI.GOLD, 0.5 + 0.3 * sin(clock * 6.0)) if phase == Phase.AIM else Color(UI.GOLD, 0.4 * bars)
			ci.draw_rect(Rect2(0, h - 2.0, size.x, 2), gold)
			ci.draw_rect(Rect2(0, size.y - h, size.x, 2), gold)
	if flash > 0.0:
		ci.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.55 * flash))
