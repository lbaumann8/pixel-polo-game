class_name ClockCountdown
extends RefCounted
## The final seconds, seen and heard: the shot clock's and the game clock's 3, 2, 1, BUZZER!,
## decided in one place for both clocks (MatchScreen feeds it the clocks each frame of play; it
## says which one sound, if any, to make, and which big number or BUZZER! is on the pool). It
## reads the clocks' displayed seconds (ceil, as the board shows them), so it can't drift from
## what's on the screen, it stops whenever play stops, and it never touches the rules (the
## shot-clock violation and the end of the quarter are Play's and MatchFlow's, exactly as before).
##
##   * A beep when a clock's displayed second steps DOWN to 3, 2 or 1 while the game clock is
##     running; the buzzer when it steps down to 0. Each displayed second sounds at most once (a
##     frame-rate or a SIM step that skips several seconds sounds only the one it lands on), and a
##     clock that goes back UP (a new possession, the shot clock topped up to 20 by a rebound or an
##     exclusion, a new quarter) re-arms silently: nothing already heard is ever replayed.
##   * One voice at a time, by priority: QUARTER BUZZER > SHOT BUZZER > quarter beep > shot beep.
##     While the game clock is in its own final three, it owns the countdown (one number a second,
##     never two clocks chattering against each other). A shot clock with as much time left as the
##     game clock (or more) is off, as in real water polo: the quarter ends first, so it neither
##     beeps nor buzzes.
##   * The big countdown on the pool (draw_big): the number on show is the clock's own displayed
##     second, set the moment it steps down (with its beep) and gone the moment that clock reads
##     anything else; it fades out as the clock closes on the next second. Only the slam (its
##     scale and shake) runs on real time (step()), so a slowed clock never makes it sluggish, and
##     a paused match (no step, no update) freezes it exactly where it was. BUZZER! comes with the
##     buzzer itself, held BUZZ_HOLD s of real time.
##   * SIM (`fast`): the beeps and the numbers are dropped (at 16x they'd be a rattle and a
##     flicker); the buzzers and BUZZER! still come, once each. And no two countdown sounds closer
##     than MIN_GAP_MS of real time, whatever the frame rate.
## It also remembers when each clock last hit 0 (real ms) for the board's flash (flash_age).

const FINAL := 3                  # the countdown: 3, 2, 1, then the buzzer
const MIN_GAP_MS := 280           # beeps never closer than this in real time
const FLASH := 0.6                # s a clock's display flashes once it's run out

## The cues update() returns, and the sound each plays (Sfx names; see cue_sound).
const SHOT_BEEP := "shot_beep"
const SHOT_BUZZER := "shot_buzzer"
const QUARTER_BEEP := "quarter_beep"
const QUARTER_BUZZER := "quarter_buzzer"
## Every Sfx sound the countdown can make (silence() stops them all).
const SOUNDS := ["count_beep", "shot_buzzer", "quarter_buzzer"]

var _play: Object = null          # the possession whose shot clock is being watched
var _shot_s := -1                 # its displayed second last seen (-1: none yet)
var _game_s := -1                 # the game clock's displayed second last seen
var _last_ms := -1000000          # real ms the last countdown sound started
var shot_zero_ms := -1000000      # real ms the shot clock last ran out (flash_age)
var quarter_zero_ms := -1000000   # ...the game clock
var cues: Array[String] = []      # every cue made, in order (tests)
## The big countdown (draw_big): the clock that owns it ("quarter" / "shot" / ""), the number on
## show (-1: none), the real s since it slammed in, and how much of its second the clock has left
## (1 -> 0: it fades out over the last FADE of it).
var big_kind := ""
var big_s := -1
var big_age := 0.0
var big_left := 1.0
## BUZZER!: whose ("quarter" / "shot"; "" none) and the real s it's been up.
var buzz_kind := ""
var buzz_age := 0.0
var shown: Array[String] = []     # every number / BUZZER! slammed in, in order (tests)

## A fresh match (or a test): nothing seen yet.
func reset() -> void:
	_play = null
	_shot_s = -1
	_game_s = -1
	_last_ms = -1000000
	shot_zero_ms = -1000000
	quarter_zero_ms = -1000000
	big_kind = ""
	big_s = -1
	buzz_kind = ""

## One frame: `play` the possession on the water (its identity: a new one re-arms the shot clock),
## `shot` its shot clock in seconds (INF: none shown, a penalty), `game` the game clock, `running`
## whether the game clock ran in live play this frame, `now_ms` real time, `fast` SIM. Returns the
## cue to sound (one of the consts) or "".
func update(play: Object, shot: float, game: float, running: bool, now_ms: int, fast := false) -> String:
	var s := -1 if is_inf(shot) else maxi(0, ceili(shot))
	var g := maxi(0, ceili(game))
	if play != _play:
		_play = play
		_shot_s = s   # a new possession: armed from wherever its clock starts, silently
		big_s = -1    # ...and no number carried over from the last one
	var shot_hit := _step_down(s, _shot_s)
	var game_hit := _step_down(g, _game_s)
	_shot_s = s
	_game_s = g
	# the shot clock is off once the quarter will end first (and at the same moment)
	var shot_on := not is_inf(shot) and shot < game
	if not shot_on:
		shot_hit = -1
	# the big number: gone the moment its clock reads anything else (a reset, a new quarter)
	if big_s > 0:
		var now_s := g if big_kind == "quarter" else (s if shot_on else -1)
		if now_s != big_s or (big_kind == "shot" and g <= FINAL and g > 0):
			big_s = -1
		else:
			big_left = clampf((game if big_kind == "quarter" else shot) - float(big_s - 1), 0.0, 1.0)
	if not running:
		return ""
	var cue := ""
	if game_hit == 0:
		cue = QUARTER_BUZZER
	elif shot_hit == 0:
		cue = SHOT_BUZZER
	elif game_hit > 0:
		cue = QUARTER_BEEP
	elif shot_hit > 0 and g > FINAL:   # (the game clock's final three owns the countdown)
		cue = SHOT_BEEP
	if cue == "":
		return ""
	var buzzer := cue == QUARTER_BUZZER or cue == SHOT_BUZZER
	if buzzer:
		_buzz("quarter" if cue == QUARTER_BUZZER else "shot")
	elif not fast:
		# the number slams in with its second (even if its beep is spaced out below)
		big_kind = "quarter" if cue == QUARTER_BEEP else "shot"
		big_s = game_hit if cue == QUARTER_BEEP else shot_hit
		big_age = 0.0
		big_left = clampf((game if cue == QUARTER_BEEP else shot) - float(big_s - 1), 0.0, 1.0)
		shown.append(str(big_s))
	if not buzzer and (fast or now_ms - _last_ms < MIN_GAP_MS):
		return ""
	if cue == QUARTER_BUZZER:
		quarter_zero_ms = now_ms
	elif cue == SHOT_BUZZER:
		shot_zero_ms = now_ms
	_last_ms = now_ms
	cues.append(cue)
	return cue

## BUZZER! (`kind` "quarter" / "shot"): the number gives way to it. Also the screen's fallback when
## a possession ends on the clock without one (it never should): once per run-out, never twice.
func _buzz(kind: String) -> void:
	big_s = -1
	buzz_kind = kind
	buzz_age = 0.0
	shown.append("BUZZER")

## The screen's word that a possession ended on the clock (`kind` "quarter" / "shot"): BUZZER! if
## it isn't up already (it comes with the buzzer; this only covers a run-out update() never saw).
func ensure_buzzer(kind: String) -> void:
	if buzz_kind == "":
		_buzz(kind)

## Real time passing (the screen's frame, never while paused): the slam and BUZZER!'s hold.
## Returns the PoolView.shake an impact this frame calls for (0 none).
func step(dt: float) -> float:
	var nb := big_age
	var bb := buzz_age
	big_age += dt
	if buzz_kind != "":
		buzz_age += dt
	var hit := impact(nb, bb)
	if buzz_kind != "" and buzz_age >= BUZZ_TOTAL:
		buzz_kind = ""
	return hit

## Something is on the pool right now (a number, or BUZZER!).
func big_up() -> bool:
	return buzz_kind != "" or big_s > 0

func buzzer_up() -> bool:
	return buzz_kind != ""

## The second a clock just stepped down to in its final three (0 the buzzer), else -1. Only a step
## down counts: the first sight of a clock, or a clock going back up, sounds nothing.
static func _step_down(now: int, before: int) -> int:
	if now < 0 or before < 0 or now >= before or now > FINAL:
		return -1
	return now

## Seconds since the clock ran out (`quarter` the game clock, else the shot clock), while its
## flash lasts; -1 otherwise.
func flash_age(quarter: bool, now_ms: int) -> float:
	var at := quarter_zero_ms if quarter else shot_zero_ms
	var age := (now_ms - at) / 1000.0
	return age if age >= 0.0 and age < FLASH else -1.0

## The Sfx sound, pitch and volume (dB) for a cue: the quarter's beep a shade lower than the shot
## clock's (the same pip, so it stays one consistent countdown); the buzzers as made.
static func cue_sound(cue: String) -> Array:
	match cue:
		SHOT_BEEP:
			return ["count_beep", 1.0, 0.0]
		QUARTER_BEEP:
			return ["count_beep", 0.89, 0.0]
		SHOT_BUZZER:
			return ["shot_buzzer", 1.0, 0.0]
		QUARTER_BUZZER:
			return ["quarter_buzzer", 1.0, 0.0]
	return []

## Plays a cue (nothing for "").
static func sound(cue: String) -> void:
	var c := cue_sound(cue)
	if not c.is_empty():
		Sfx.play(String(c[0]), float(c[1]), float(c[2]))

## Cuts off every countdown sound at once (pause, leaving the match).
static func silence() -> void:
	for n: String in SOUNDS:
		Sfx.stop(n, 0.0)

## The board's flash: `age` s since the clock ran out (flash_age; < 0 none): a light wash over
## `r` blinking fast, then gone. Only that box, never the screen.
static func draw_flash(ci: CanvasItem, r: Rect2, age: float, col: Color = Color.WHITE) -> void:
	if age < 0.0 or age >= FLASH:
		return
	if int(age / 0.1) % 2 == 1:
		return
	var a := 0.55 * (1.0 - age / FLASH)
	ci.draw_rect(r, Color(col, a))
	ci.draw_rect(r, Color(col, minf(1.0, a + 0.3)), false, 1.0)

## The game clock's final three on the board: the colour its digits are drawn in at `secs` left
## (`base` above the final three). Each new second pops in white and eases to yellow over PULSE s,
## a heartbeat in step with the beeps; at 0:00 it's back to `base` once the flash is over.
const PULSE := 0.3
const CLOCK_HOT := Color("ffd23a")
static func clock_col(secs: float, base: Color, flashing := false) -> Color:
	var s := ceili(secs)
	if s <= 0:
		return CLOCK_HOT if flashing else base
	if s > FINAL:
		return base
	var u := clampf((float(s) - secs) / PULSE, 0.0, 1.0)
	return Color.WHITE.lerp(CLOCK_HOT, u)


# ------------------------------------------------------------------ the big countdown
## 3, 2, 1 in bright red with a dark edge (BarHit's lettering, a little bigger than STEAL!), then
## BUZZER! bigger still, red on a yellow edge. Centred over the pool just under the scoreboard,
## where the callouts go, never in a box. Each slams in: SLAM_FROM x its size, dropping hard to
## just under it, a small bounce back and settled, with a jolt on the impact; the number holds,
## then fades out over the last FADE of its clock second (gone just before the next one lands).
const BIG_FS := 38                 # px: the numbers at rest (STEAL! is BarHit.WORD, 34)
const BUZZ_FS := 44                # ...BUZZER! at rest (shrunk to fit a narrow screen)
const BIG_FACE := Color("ff2a2a")
const BIG_MID := Color("9c0e1a")   # the drop layers under the numbers
const BIG_DEEP := Color("2e040c")
const BIG_EDGE := Color("0a0a12")  # (BarHit.INK)
const BUZZ_EDGE := Color("ffd83d") # BUZZER!'s yellow edge
const BUZZ_MID := Color("b3121e")
const BUZZ_DEEP := Color("3a0610")
const SLAM_FROM := 1.5             # x size a number starts at
const BUZZ_FROM := 1.7             # ...BUZZER!
const SLAM_IN := 0.07              # s: down to impact (UNDER x size)
const SLAM_SETTLE := 0.16          # s: ...bounced up to OVER and settled at 1 by here
const UNDER := 0.9
const OVER := 1.05
const FADE := 0.2                  # of the clock's second: a number fades out over its last fifth
const BUZZ_HOLD := 0.7             # s BUZZER! holds once settled...
const BUZZ_OUT := 0.2              # ...then fades
const BUZZ_TOTAL := SLAM_SETTLE + BUZZ_HOLD + BUZZ_OUT
const JOLT := 0.5                  # PoolView.shake on a number's impact...
const BUZZ_JOLT := 1.4             # ...and on BUZZER!'s
const BUZZ_FLASH := 0.12           # s of a light white wash over the screen on BUZZER!'s impact
const SHOT_SUB := "SHOT CLOCK VIOLATION"
## Pixels the word jumps on its impact, a frame-ish each (x2 for BUZZER!): a hit, not a wobble.
const KICK := [Vector2(0, 2), Vector2(-2, -1), Vector2(2, 1), Vector2(-1, 0), Vector2(1, 0)]
const KICK_STEP := 0.02

## The slam's scale `age` s in, from `from` x size: an accelerating drop to UNDER (it hits), a
## quick bounce up to OVER and down to 1.
static func slam(age: float, from: float) -> float:
	if age < SLAM_IN:
		var u := age / SLAM_IN
		return lerpf(from, UNDER, u * u)
	if age < SLAM_SETTLE:
		var u := (age - SLAM_IN) / (SLAM_SETTLE - SLAM_IN)
		if u < 0.5:
			return lerpf(UNDER, OVER, 1.0 - pow(1.0 - u * 2.0, 2.0))
		return lerpf(OVER, 1.0, (u - 0.5) * 2.0)
	return 1.0

## The impact's jolt to the word `age` s in (x `k`); none once it's over, or with Reduce Motion.
static func kick(age: float, k: float) -> Vector2:
	if age < SLAM_IN or Game.reduce_motion():
		return Vector2.ZERO
	var i := int((age - SLAM_IN) / KICK_STEP)
	return KICK[i] * k if i < KICK.size() else Vector2.ZERO

## The PoolView.shake an impact this frame calls for: step() hands it back once per slam (0 none).
func impact(before_number: float, before_buzz: float) -> float:
	if buzz_kind != "" and before_buzz < SLAM_IN and buzz_age >= SLAM_IN:
		return BUZZ_JOLT
	if big_s > 0 and before_number < SLAM_IN and big_age >= SLAM_IN:
		return JOLT
	return 0.0

## The word's centre: under the scoreboard (and anything hung under it: `top`), the same for the
## numbers and BUZZER!, low enough that even the biggest start of the slam clears `top`.
static func big_y(top: float) -> float:
	var half := roundf(maxf(BIG_FS * SLAM_FROM, BUZZ_FS * BUZZ_FROM) * 0.55) * 0.5
	return roundf(maxf(Hud.CALLOUT_Y, maxf(Hud.CALLOUT_TOP, top) + half + 3.0))

## The font size for `text` at `fs` x `sc`, whole pixels, shrunk to fit `room` px across.
static func fit_fs(text: String, fs: int, sc: float, room: float) -> int:
	var w := 0.0
	for ch in text:
		w += UI.text_width(ch, fs, "big")
	return maxi(8, int(floorf(minf(fs * sc, fs * room / maxf(1.0, w)))))

## The big countdown over the pool. `top`: the lowest of the HUD hung under the scoreboard;
## `numbers`: the numbers may show now (live play, nothing bigger up, not SIM); `buzzer`: BUZZER!
## may. Nothing is kept between frames: it's all read off the state above.
func draw_big(ci: CanvasItem, size: Vector2, top: float, numbers := true, buzzer := true) -> void:
	var cy := big_y(top)
	if buzz_kind != "":
		if not buzzer:
			return
		var a := 1.0 - clampf((buzz_age - SLAM_SETTLE - BUZZ_HOLD) / BUZZ_OUT, 0.0, 1.0)
		if a <= 0.0:
			return
		if buzz_age >= SLAM_IN and buzz_age < SLAM_IN + BUZZ_FLASH and not Game.reduce_motion():
			ci.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.22 * (1.0 - (buzz_age - SLAM_IN) / BUZZ_FLASH)))
		var fs := fit_fs("BUZZER!", BUZZ_FS, slam(buzz_age, BUZZ_FROM) * lerpf(0.6, 1.0, a), size.x - 24.0)   # (out as the callouts go: shrinking as it fades)
		var c := Vector2(roundf(size.x * 0.5), cy) + kick(buzz_age, 2.0)
		BarHit.lettering(ci, c, "BUZZER!", fs, a, BIG_FACE, BUZZ_MID, BUZZ_DEEP, BUZZ_EDGE)
		if buzz_kind == "shot" and buzz_age >= SLAM_SETTLE:
			var sy := cy + roundf(BUZZ_FS * 0.55 * 0.5) + 14.0
			UI.text_shadow(ci, Vector2(0, sy), SHOT_SUB, 8, Color(UI.TEXT, a), "caps", HORIZONTAL_ALIGNMENT_CENTER, size.x)
		return
	if big_s <= 0 or not numbers:
		return
	var na := clampf(big_left / FADE, 0.0, 1.0)
	if na <= 0.0:
		return
	var d := str(big_s)
	var nfs := fit_fs(d, BIG_FS, slam(big_age, SLAM_FROM), size.x - 24.0)
	var nc := Vector2(roundf(size.x * 0.5), cy) + kick(big_age, 1.0)
	BarHit.lettering(ci, nc, d, nfs, na, BIG_FACE, BIG_MID, BIG_DEEP, BIG_EDGE)
