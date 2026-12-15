class_name ProgressCard
extends Control
## THE PLAYER CARD MOMENT: a player's own collectible card over everything (Game.overlay), turning
## what just happened to him into something you watch. One component for every progression moment:
##
## COACHING (mode "praise" / "ok" / "fail"): after a coaching decision that changed a player (a
## COACHING EVENT's answer applied at once, or a coaching challenge settled by its game: CoachEvents)
##   enter    the card pops up in the middle of the screen (a touch big, then its size)
##   banner   a challenge's verdict over it: CHALLENGE SUCCESS! (green) / CHALLENGE FAILED (red,
##            the card shakes); none for an answer that pays at once (PRAISE HIM)
##   xp       FRONT: his ROSTER CARD (Roster.paint_card, twice size, whole pixels: portrait,
##            position, cap number, name, class year, stars, the card's own XP strip: the one XP
##            bar, filling from his real XP, sparkles at the fill's edge, a pulse when it's done)
##            over a foot in the card's own colours with what it paid: "+80 XP" in green. Each
##            upgrade the XP paid for (Development's curve) fills the bar, flashes NEW UPGRADE! and
##            carries on from 0 against the next requirement. A fully developed man: MAX XP! (his
##            completed bar lit up gold) instead.
##   pp       MAX XP: the XP he couldn't use was paid as Polo Points (CoachEvents.give_xp, already
##            in the wallet): "+40 POLO POINTS" under the XP, and the coins fly into the balance
##            (PointsReward.play: the game's one earning animation, once)
##   flip     the card turns over like a trading card, squashing in whole steps
##   hot      BACK: the same card's other side (its panels, divider and border): THE FLAMING HOT
##            STAR (HotBadge.one: the roster card's own burning red star, 4x), his name, HOT STAR
##            PROGRESS (PlayerForm.momentum: the bar, its label, 100% at its end (the star's
##            threshold), the next milestone), the bar heating from the old value to the new (yellow
##            at its start to orange-red at its end, a shimmer and sparks while it moves), the star
##            pulsing, a flash when it lands; BAR FULL! if it fills. No XP change: no front phase;
##            no HOT STAR change: no flip.
##   done     COACHING COMPLETE!, then CONTINUE
## COACHING DILEMMAS (mode "protect" / "setback", CoachEvents.kept_snap): no XP, the back only.
##   protect  MOMENTUM PROTECTED! (green): DEFEND HIM paid for it, and his bar stays where it was
##   setback  MOMENTUM SLIPPED (red, the card shakes): the bar drains from where the protection
##            would have kept it to where the BAD grade really left it
## (data's "force_hot": the back is shown even when the bar didn't move: the protection held it.)
## A coaching decision never awards a Hot Star by itself (it adds progress: PlayerForm.heat_bonus);
## the star comes with the next game's grade, and that's where the unlock plays.
##
## HOT STAR UNLOCK (mode "unlock", unlock()): a Hot Star actually earned (the postgame: HotReveal,
## from PlayerForm.grade_team's rows). The 1st Hot Star (NORMAL -> HOT) gets the full sequence, a
## 2nd (HOT -> VERY HOT) a shorter one (UNLOCK_SECOND: faster heat, a smaller eruption):
##   enter      his roster card, the backdrop dimmed, popping up big         0.4 s
##   flip       over to the HOT STAR side                                    0.5 s
##   heat       the bar heats from where he was to 100%: slow at first, yellow to orange to
##              orange-red, sparks, the star brightening, the card trembling at the end    1.5 s
##   erupt      the bar flashes gold, a burst of orange / yellow / red pixels, the star swells,
##              the card shakes                                              0.4 s
##   flipback   back to the front, faster than the first flip, then a breath 0.4 + 0.1 s
##   slam       THE FLAMING STAR (the same HotBadge star, big) drops onto his star bar, shrinking
##              in whole-pixel steps; lands in the red star's own place (the card shakes, sparks fly,
##              the place pops: StarFx's heat), and from then on the card shows his real new form  0.4 s
##   celebrate  HOT STAR UNLOCKED! / [NAME] IS HEATING UP! (ON FIRE! for a 2nd), a gold glow   0.5 s
## About 4.2 s for a 1st Hot Star, 2.8 s for a 2nd. A tap (or confirm) skips straight to the
## finished card: the new star on it, the words up, CONTINUE.
##
## It only SHOWS: everything was applied, and saved, before it opened (coaching: CoachEvents.card_pair;
## the unlock: the game's grade), so skipping, tapping or closing can't change or repeat anything.
## Tests: it's over at once. Reduce Motion: the same steps, each one cut to its end, no tweening.

signal closed

const Roster := preload("res://src/ui/screens/roster.gd")
const HotBadge := preload("res://src/ui/hot_badge.gd")

const ENTER := 0.4
const BANNER := 0.6
const XP_TIME := 1.0
const BEAT := 0.25        # a breath on the front before it turns
const FLIP := 0.5
const HOT_TIME := 1.0
const DONE := 0.4
## The unlock's steps: [name, seconds]. A 2nd Hot Star's are shorter all round.
const UNLOCK_FIRST := [["enter", 0.4], ["flip", 0.5], ["heat", 1.5], ["erupt", 0.4], ["flipback", 0.4], ["pause", 0.1],
	["slam", 0.4], ["celebrate", 0.5]]
const UNLOCK_SECOND := [["enter", 0.3], ["flip", 0.35], ["heat", 0.8], ["erupt", 0.25], ["flipback", 0.3], ["pause", 0.05],
	["slam", 0.3], ["celebrate", 0.4]]
const LAND := 0.7         # the slammed star lands this far into its step
const POP_AT := 0.31      # StarFx's heat: where its star turns red (the slam lands on that frame)
const SCALE := 2.0        # the roster card, twice its size: whole pixels
const FACE_W := 204.0     # Roster.CARD x SCALE (tests check they agree)
const FACE_H := 128.0
const FOOT_MIN := 22.0    # the front's foot (what the coaching paid), in the card's own colours, at its least:
                          # the back's HOT STAR PROGRESS needs the card this tall
const ROW_BIG := 18.0     # the foot's rows: "+80 XP", "+40 POLO POINTS"...
const ROW_SMALL := 10.0   # ...and a note under them
const CARD_W := FACE_W
const BACK_SPLIT := 78.0  # the back: the star's panel above this, the progress below
const BACK_BAR_Y := 116.0 # the back's HOT STAR bar, from the card's top
const MAX_TIME := 0.6     # a fully developed man's MAX XP! (no XP to count)
const PP_TIME := 0.7      # MAX XP's Polo Points
const STAR_BIG := 4.0     # the back's flaming star: HotBadge.one at this whole-pixel scale
const FLIP_STEPS := 6.0   # (player.gd's: the flip in whole steps, pixel-style, no smooth blur)
const RED := Color("ff5a5a")
const TICK := 0.09        # the count's tick sound, at most this often
## The heat, coolest first: the bar's ten segments step through these from its left to its right,
## so a filling bar turns from yellow to orange to orange-red (flat colours, never a blend).
const HEAT_COLS := [Color("ffd23f"), Color("ffb62a"), Color("ff9a2a"), Color("ff702a"), Color("ff4a2a")]
const FLASH := Color("fff3a0")
const FIRE_BITS := [Color("ffd23f"), Color("ff9a2a"), Color("ff4a1a"), Color("ffe14a"), Color("fff6c8")]

var p: PoloPlayer
var team: PoloTeam
var before: Dictionary = {}
var after: Dictionary = {}
var mode := "praise"      # "praise" (paid at once), "ok" (CHALLENGE SUCCESS!), "fail" (CHALLENGE FAILED), "unlock"
var note := ""            # under the XP: where it came from ("2X GAME XP (40 -> 80)")
var from_state := PlayerForm.NORMAL   # the unlock: his form before and after the star
var to_state := PlayerForm.NORMAL
var count_text := ""      # the unlock: "1 / 2" when the postgame has more than one
## Coaching: a Hot Star unlock card comes straight after this one (the coaching filled the bar and
## the star was given at once), so this one doesn't say BAR FULL! (the unlock says it all).
## Set it on the card play() returns, before its first frame.
var unlock_follows := false
var force_hot := false   # a dilemma: show the back's bar even if it held still (CoachEvents.kept_snap)
var pp := 0               # MAX XP: the Polo Points the XP he couldn't use was paid as (CoachEvents.card_pair's "pp")
var foot_h := FOOT_MIN    # the front's foot: as tall as what it says (_foot_rows)
var motion := true        # tweened (Juice); off: Reduce Motion's cuts, or (instant) all at once
var instant := false
var t := 0.0
var phases: Array = []    # [name, start, end]
var total := 0.0
var cont: Button
var fx: StarFx            # his card's stars (Roster.paint_card draws them through it)
var sparks: Array = []
var rng := RandomNumberGenerator.new()
var _closing := false
var _segs: Array = []     # the XP's way: [need, from, to] for each requirement it crosses
var _xp_dist := 0         # how far it goes (negative: down)
var _ups: Array = []      # the distances along it where an upgrade is earned
var _up_t := -10.0        # the last NEW UPGRADE! flash
var _full_t := -10.0      # BAR FULL!
var _tick_t := -10.0
var _o := Vector2.ZERO    # the card's centre on the screen now (its shake in it)
var _sc := Vector2.ONE    # the card's scale now (the entrance, the flip's squash)

## Opens the card for `player` (of `tm`) from `data` ({before, after}: CoachEvents.card_pair).
## `done` runs once it's closed. `with_motion`: force the tweening on or off (null: Juice).
static func play(player: PoloPlayer, tm: PoloTeam, data: Dictionary, mode_: String = "praise", note_: String = "",
		done: Callable = Callable(), with_motion: Variant = null) -> ProgressCard:
	var w := _make(player, tm, data, mode_, note_, done, with_motion)
	Game.overlay.add_child(w)
	return w

## THE HOT STAR UNLOCK for `player` (of `tm`): his form went from `from` to `to` (PlayerForm states:
## NORMAL -> HOT his 1st Hot Star, HOT -> VERY HOT his 2nd) and `bar0` was his HOT STAR PROGRESS
## toward it before (PlayerForm.momentum's bar). Shows the result the game already gave him; his
## XP is his own as it is now. `count`: "1 / 2" with more to come. `done` runs once it's closed.
static func unlock(player: PoloPlayer, tm: PoloTeam, from: String, to: String, bar0: float, done: Callable = Callable(),
		with_motion: Variant = null, count: String = "") -> ProgressCard:
	var second := PlayerForm.level_of(from) >= 1
	var now := CoachEvents.card_snap(player)
	var b := now.duplicate()
	b["bar"] = clampf(bar0, 0.0, 1.0)
	b["bl"] = "2ND HOT STAR PROGRESS" if second else "HOT STAR PROGRESS"
	b["next"] = "2ND HOT STAR" if second else "1ST HOT STAR"
	b["st"] = "HOT" if second else "HEATING UP"
	var a := b.duplicate()
	a["bar"] = 1.0
	a["st"] = "ON FIRE" if to == PlayerForm.VERY_HOT else "HOT"
	a["next"] = "MAX HOT STARS" if to == PlayerForm.VERY_HOT else "2ND HOT STAR"
	var w := _make(player, tm, {"before": b, "after": a}, "unlock", "", done, with_motion)
	w.from_state = from
	w.to_state = to
	w.count_text = count
	Game.overlay.add_child(w)
	return w

static func _make(player: PoloPlayer, tm: PoloTeam, data: Dictionary, mode_: String, note_: String,
		done: Callable, with_motion: Variant) -> ProgressCard:
	var w := ProgressCard.new()
	w.p = player
	w.team = tm
	w.before = data.get("before", {})
	w.after = data.get("after", {})
	w.pp = maxi(0, int(data.get("pp", 0)))
	w.force_hot = bool(data.get("force_hot", false))
	w.mode = mode_
	w.note = note_
	w.motion = Juice.enabled() if with_motion == null else bool(with_motion)
	w.instant = Game.test_mode if with_motion == null else not bool(with_motion)
	w.name = "ProgressCard"
	if done.is_valid():
		w.closed.connect(done)
	return w

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UI.theme
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rng.seed = hash([p.id if p != null else 0, mode])
	fx = StarFx.new()
	fx.host = self
	fx.force = motion
	add_child(fx)
	_plan()
	cont = Deck.button("CONTINUE  >", close, "primary", 150, 22)
	cont.name = "Continue"
	cont.visible = false
	add_child(cont)
	resized.connect(_place)
	_place()
	if instant:
		t = total
		_show_continue()
	else:
		Sfx.play("card")

# ------------------------------------------------------------------ the plan
func _plan() -> void:
	_build_xp()
	foot_h = _foot_height()
	var list: Array = []
	if is_unlock():
		list = UNLOCK_SECOND if is_second() else UNLOCK_FIRST
	else:
		list = [["enter", ENTER]]
		if mode != "praise":
			list.append(["banner", BANNER])
		if xp_moved():
			list.append(["xp", XP_TIME])
		elif pp > 0:
			list.append(["xp", MAX_TIME])   # (MAX XP!: his completed bar lights up)
		if pp > 0:
			list.append(["pp", PP_TIME])
		if hot_moved():
			list.append_array([["beat", BEAT], ["flip", FLIP], ["hot", HOT_TIME]])
		list.append(["done", DONE])
	var at := 0.0
	for ph in list:
		phases.append([ph[0], at, at + float(ph[1])])
		at += float(ph[1])
	total = at

func is_unlock() -> bool:
	return mode == "unlock"

## A 2nd Hot Star (from HOT): the shorter unlock.
func is_second() -> bool:
	return is_unlock() and PlayerForm.level_of(from_state) >= 1

func xp_moved() -> bool:
	return _xp_dist != 0

func hot_moved() -> bool:
	return force_hot or not is_equal_approx(float(before.get("bar", 0.0)), float(after.get("bar", 0.0))) \
		or not is_equal_approx(float(before.get("hb", 0.0)), float(after.get("hb", 0.0)))

func has_phase(name_: String) -> bool:
	for ph in phases:
		if ph[0] == name_:
			return true
	return false

## The XP's way from before to after against the development curve: up through every requirement
## it crossed (each one an upgrade earned), or straight down (a bar reset).
func _build_xp() -> void:
	var l0 := int(before.get("l", 0))
	var x0 := int(before.get("x", 0))
	var l1 := int(after.get("l", 0))
	var x1 := int(after.get("x", 0))
	_segs = []
	_ups = []
	if l1 > l0:
		var d := 0
		for l in range(l0, l1):
			var need := Development.xp_required(l)
			var from := x0 if l == l0 else 0
			_segs.append([need, from, need])
			d += need - from
			_ups.append(d)
		if bool(after.get("max", false)) and x1 == 0:
			_xp_dist = d   # (fully developed by it: the bar ends full, not on an empty next one)
			return
		_segs.append([Development.xp_required(l1), 0, x1])
		_xp_dist = d + x1
	else:
		_segs.append([Development.xp_required(l0), x0, x1])
		_xp_dist = x1 - x0

## [need, xp, from] `k` (0..1) of the way along.
func _xp_at(k: float) -> Array:
	var d := roundi(_xp_dist * clampf(k, 0.0, 1.0))
	if _xp_dist <= 0:
		var s0: Array = _segs[0]
		return [int(s0[0]), int(s0[1]) + d, int(s0[1])]
	for i in _segs.size():
		var s: Array = _segs[i]
		var span := int(s[2]) - int(s[1])
		if d < span or i == _segs.size() - 1:
			return [int(s[0]), int(s[1]) + mini(d, span), int(s[1])]
		d -= span
	return [1, 0, 0]

## The phase's progress now: 0..1 (1 once it's over; `missing` if there's no such phase).
## Reduce Motion: 0 or 1 (the step is cut straight to its end).
func _k(name_: String, missing: float = 1.0) -> float:
	for ph in phases:
		if ph[0] == name_:
			var k := clampf((t - float(ph[1])) / maxf(0.001, float(ph[2]) - float(ph[1])), 0.0, 1.0)
			if not motion:
				return 1.0 if t >= float(ph[1]) else 0.0
			return k
	return missing

func _start(name_: String) -> float:
	for ph in phases:
		if ph[0] == name_:
			return float(ph[1])
	return INF

func _end(name_: String) -> float:
	for ph in phases:
		if ph[0] == name_:
			return float(ph[2])
	return INF

## The unlock: when the slammed star lands on his card (INF for coaching).
func land_t() -> float:
	if not has_phase("slam"):
		return INF
	return _start("slam") + (_end("slam") - _start("slam")) * (LAND if motion else 0.0)

static func _ease_out(k: float) -> float:
	return 1.0 - pow(1.0 - clampf(k, 0.0, 1.0), 3.0)

## The unlock's heat: slow to start, then building (anticipation), all the way to 1.
static func _ease_heat(k: float) -> float:
	return pow(clampf(k, 0.0, 1.0), 1.7)

## When (in the XP phase) the eased fill reaches `frac` of the way.
func _xp_time_of(frac: float) -> float:
	var x := 1.0 - pow(1.0 - clampf(frac, 0.0, 1.0), 1.0 / 3.0)
	return _start("xp") + x * XP_TIME

## The form his card's stars show now: his own (coaching); the unlock's old form until the slam
## lands, his new one from then on.
func face_state() -> String:
	if not is_unlock():
		return p.form_state()
	return to_state if t >= land_t() else from_state

# ------------------------------------------------------------------ running it
func _process(dt: float) -> void:
	if _closing:
		return
	var t0 := t
	if t < total:
		t = minf(t + dt, total)
		_events(t0, t, false)
		if t >= total:
			_show_continue()
	for s in sparks:
		s.p += s.v * dt
		s.v.y += float(s.get("g", 50.0)) * dt
		s.life -= dt
	sparks = sparks.filter(func(s): return s.life > 0.0)
	modulate.a = clampf(t / 0.15, 0.0, 1.0) if motion else 1.0
	queue_redraw()

## The one-off moments between `t0` and `t1` (a sound, a burst), each once. `skipped`: jumped
## over by a tap (no count ticks).
func _events(t0: float, t1: float, skipped: bool) -> void:
	var crossed := func(at: float) -> bool: return t0 < at and at <= t1
	var r := _card_rect()
	if crossed.call(_start("banner") + 0.001):
		var good := mode in ["ok", "protect"]
		Sfx.play("perfect" if good else "miss")
		_burst(Vector2(r.get_center().x, r.position.y - 8.0), 26 if good else 14, not good)
	# the XP count
	if xp_moved() and t1 > _start("xp") and t0 < _end("xp") and not skipped and t1 - _tick_t >= TICK and t1 < _end("xp"):
		_tick_t = t1
		Sfx.play("score_tick", 1.0 + 0.5 * _k("xp"))
	for i in _ups.size():
		if crossed.call(_xp_time_of(float(_ups[i]) / float(_xp_dist))):
			_up_t = t1
			Sfx.play("levelup")
			_burst(_bar_point(0.5), 30, false)
	if crossed.call(_end("xp")):
		Sfx.play("good" if _xp_dist >= 0 else "miss")   # (0: MAX XP!, his completed bar)
		_burst(_bar_point(1.0), 14, _xp_dist < 0)
	if crossed.call(_start("pp")):
		Sfx.play("perfect")
		_play_points()
	if crossed.call(_start("flip")) or crossed.call(_start("flipback")):
		Sfx.play("click")
	# the HOT STAR count (coaching), the heat (the unlock: faster ticks as it builds)
	for ph in ["hot", "heat"]:
		var gap := TICK * (1.6 - 0.9 * _k(ph)) if ph == "heat" else TICK
		if t1 > _start(ph) and t0 < _end(ph) and not skipped and t1 - _tick_t >= gap and t1 < _end(ph):
			_tick_t = t1
			Sfx.play("score_tick", 1.0 + 0.5 * _k(ph))
	if crossed.call(_end("hot")):
		var up := float(after.get("bar", 0.0)) >= float(before.get("bar", 0.0))
		Sfx.play("perfect" if up else "miss")
		_burst(_back_bar_point(1.0), 22, not up)
		if float(after.get("bar", 0.0)) >= 1.0 and float(before.get("bar", 0.0)) < 1.0 and not unlock_follows:
			_full_t = t1
			Sfx.play("record")
	if crossed.call(_start("done")):
		Sfx.play("confirm")
	# the unlock's big moments
	if crossed.call(_start("erupt")):
		Sfx.play("record")
		var n := 26 if is_second() else 48
		_fire_burst(_back_bar_point(0.5), n, 70.0 if is_second() else 110.0, 3)
		_fire_burst(_back_star_point(), n / 2, 60.0 if is_second() else 90.0, 2)
	if crossed.call(land_t()):
		Sfx.play("levelup")
		Sfx.play("perfect")
		_fire_burst(_slot_point(), 14 if is_second() else 24, 75.0, 2)
	if crossed.call(_start("celebrate")):
		Sfx.play("confirm")

## Finishes the step under way (its real final numbers), on to the next; CONTINUE once it's all done.
## The unlock: straight to the finished card (his new star on it, the words up), CONTINUE.
func skip() -> void:
	if _closing:
		return
	if t >= total:
		close()
		return
	if is_unlock():
		t = total
		Sfx.play("levelup")
		_show_continue()
		queue_redraw()
		return
	var t0 := t
	for ph in phases:
		if t < float(ph[2]):
			t = float(ph[2])
			break
	_events(t0, t, true)
	if t >= total:
		_show_continue()
	queue_redraw()

## MAX XP's coins fly from "+40 POLO POINTS" into the balance (PointsReward: its own chip, or its
## corner wallet when there's none), once: only as many as are still waiting to be shown
## (Wallet.unshown), so coins already shown on another screen never fly twice. They were in the
## wallet, and saved, before the card opened; a card closed first leaves them to the screen.
func _play_points() -> void:
	var n := mini(pp, Wallet.unshown_for(PointsReward._career()))
	if n > 0:
		PointsReward.play(n, _card_rect().get_center() + _pp_at())

func close() -> void:
	if _closing:
		return
	_closing = true
	Sfx.play("back")
	closed.emit()
	queue_free()

## Gone without a word (its screen went first): nothing more to show, nothing to call.
func dismiss() -> void:
	_closing = true
	queue_free()

func is_done() -> bool:
	return t >= total

func _show_continue() -> void:
	if cont == null or cont.visible:
		return
	cont.visible = true
	_place()
	Juice.enter(cont)   # (confirm on a keyboard or controller closes it too: _input)

func _place() -> void:
	if cont == null:
		return
	var r := _card_rect()
	var vs := get_viewport_rect().size
	var ins := UI.safe_insets(vs)
	var sz := cont.get_combined_minimum_size()
	cont.size = sz
	cont.position = Vector2(roundf(r.get_center().x - sz.x * 0.5), minf(r.end.y + 21.0, vs.y - sz.y - 2.0 - ins.w))

## A tap (or click) anywhere, or confirm / back: finish the step; once it's all done, confirm or
## back closes it (a tap closes it through CONTINUE). Nothing gets through to the screen behind.
func _input(e: InputEvent) -> void:
	if _closing or e.is_echo():
		return
	var key := e.is_action_pressed("ui_accept") or e.is_action_pressed("ui_cancel")
	var tap: bool = (e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and e.pressed) \
		or (e is InputEventScreenTouch and e.pressed and not ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch", true))
	if not key and not tap:
		return
	if t < total:
		skip()
		get_viewport().set_input_as_handled()
	elif key:
		close()
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not _closing:
		skip()   # (the device's back: like a tap; it never reaches the screen behind while the card is up)

# ------------------------------------------------------------------ where things are
## The card's height: the face, and the foot under it (as tall as what it says).
func card_h() -> float:
	return FACE_H + foot_h

func _card_rect() -> Rect2:
	var vs := get_viewport_rect().size
	var c0 := Vector2(roundf(vs.x * 0.5), roundf(vs.y * 0.5 - 8.0))
	return Rect2((c0 - Vector2(CARD_W, card_h()) * 0.5).round(), Vector2(CARD_W, card_h()))

## The card in its own drawing space: centred on the origin.
func _local() -> Rect2:
	return Rect2(-Vector2(CARD_W, card_h()) * 0.5, Vector2(CARD_W, card_h()))

## The front's one XP bar (the roster card's own strip, at SCALE), in the card's own space.
func _xp_strip() -> Rect2:
	return Rect2(_local().position + Vector2(5.0, Roster.XP_Y) * SCALE, Vector2(Roster.CARD.x - 10.0, 2.0) * SCALE)

## A point `f` along the front's XP bar, in screen pixels (bursts).
func _bar_point(f: float) -> Vector2:
	var b := _xp_strip()
	return _card_rect().get_center() + Vector2(b.position.x + b.size.x * f, b.get_center().y)

## The back's HOT STAR bar, in the card's own space (room at its right for its 100%), and a
## point `f` along it on the screen.
func _back_bar() -> Rect2:
	var lr := _local()
	var room := Deck.text_w("100%") + 6.0
	var extra := roundf(maxf(0.0, card_h() - FACE_H - FOOT_MIN) * 0.5)   # (a taller card: the progress centred in it)
	return Rect2(lr.position.x + 10.0, lr.position.y + BACK_BAR_Y + extra, CARD_W - 20.0 - room, 10.0)

func _back_bar_point(f: float) -> Vector2:
	var b := _back_bar()
	return _card_rect().get_center() + Vector2(b.position.x + b.size.x * f, b.get_center().y)

## The back's flaming star's middle, in the card's space / on the screen.
func _back_star() -> Vector2:
	var lr := _local()
	return Vector2(0.0, lr.position.y + 50.0)

func _back_star_point() -> Vector2:
	return _card_rect().get_center() + _back_star()

## The place on his star bar the new red star goes in (StarFx.form_place: his last red star),
## its middle in the card's space. Vector2.INF: none (his form shows no red star).
func slot_local() -> Vector2:
	var place := StarFx.form_place(p.stars, p.stars, to_state)
	if place < 0:
		return Vector2.INF
	var w: float = float(Deck.STAR_SHAPE.w)
	return _local().position + (Vector2(Roster.STAR_X + Deck.star_x(place), Roster.STAR_Y) + Vector2(w, w) * 0.5) * SCALE

func _slot_point() -> Vector2:
	var s := slot_local()
	return _card_rect().get_center() + (s if s != Vector2.INF else Vector2.ZERO)

## Draws from here on at `local` (the card's own space) and `k` times the card's scale.
func _at(local: Vector2, k: float = 1.0) -> void:
	draw_set_transform(_o + local * _sc, 0.0, _sc * k)

# ------------------------------------------------------------------ drawing
func _draw() -> void:
	PauseMenu._backdrop(self, t if motion else 0.0)
	var r := _card_rect()
	# the card's entrance: from 60% with a little overshoot (in sixteenths: it stays crisp)
	var s := 1.0
	var ke := _k("enter")
	if motion and ke < 1.0:
		var x := ke - 1.0
		s = 0.6 + 0.4 * (1.0 + 2.70158 * x * x * x + 1.70158 * x * x)
		s = roundf(s * 16.0) / 16.0
	# the flips: squashed in whole steps, a touch lifted; the back up from halfway over, the front
	# again from halfway back
	var sx := 1.0
	var lift := 1.0
	var back := false
	for ph in ["flip", "flipback"]:
		if not has_phase(ph):
			continue
		var kf := _k(ph, 0.0)
		if kf >= 0.5:
			back = ph == "flip"
		if motion and kf > 0.0 and kf < 1.0:
			sx = maxf(0.02, roundf(absf(cos(kf * PI)) * FLIP_STEPS) / FLIP_STEPS)
			lift = 1.0 + roundf(sin(kf * PI) * 0.06 * 16.0) / 16.0
	var shake := _shake()
	# its glow: gold (red for a failure), breathing; the unlock's brighter once the star is on
	var gcol := RED if mode in ["fail", "setback"] else UI.GOLD
	var breathe := 0.5 + 0.5 * sin(t * 3.0) if motion else 1.0
	var gold_on := is_unlock() and t >= land_t()
	_o = r.get_center() + shake
	_sc = Vector2(sx * s * lift, s * lift)
	var lr := _local()
	# (in the card's own space, so it turns with the card: never a box left standing mid-flip)
	_at(Vector2.ZERO)
	if ke >= 1.0:
		var a := 0.22 if gold_on else 0.10
		draw_rect(lr.grow(3), Color(gcol, a + 0.08 * breathe))
		draw_rect(lr.grow(5), Color(gcol, a * 0.5 + 0.04 * breathe))
		if gold_on:
			draw_rect(lr.grow(8), Color(gcol, 0.05 + 0.04 * breathe))
	if back:
		_draw_back(lr)
	else:
		_draw_front(lr)
		_draw_slam(lr)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# the eruption's white flash over the whole screen, a few frames
	if motion and has_phase("erupt"):
		var kx := _k("erupt", 0.0)
		if kx > 0.0 and kx < 0.35:
			draw_rect(Rect2(Vector2.ZERO, size), Color(FLASH, (0.35 if not is_second() else 0.2) * (1.0 - kx / 0.35)))
	_draw_words(r)
	for sp in sparks:
		var z := float(sp.get("s", 2.0))
		draw_rect(Rect2((sp.p as Vector2).round(), Vector2(z, z)), Color(sp.c, clampf(float(sp.life) * 2.0, 0.0, 1.0)))

## How far the card is shaken now (whole pixels): a failed challenge's verdict, the heat's
## trembling as it nears 100%, the eruption, the slam's landing.
func _shake() -> Vector2:
	if not motion:
		return Vector2.ZERO
	if mode in ["fail", "setback"]:
		var kb := _k("banner", 1.0)
		if kb > 0.0 and kb < 0.6:
			return Vector2(roundf(sin(t * 70.0) * 3.0 * (1.0 - kb / 0.6)), 0)
		return Vector2.ZERO
	if not is_unlock():
		return Vector2.ZERO
	var kh := _k("heat", 0.0)
	if kh > 0.65 and kh < 1.0:
		var a := 1.0 + 1.5 * (kh - 0.65) / 0.35
		return Vector2(roundf(sin(t * 95.0) * a), roundf(cos(t * 71.0) * a * 0.5))
	var kx := _k("erupt", 0.0)
	if kx > 0.0 and kx < 1.0:
		var a := (2.0 if is_second() else 4.0) * (1.0 - kx)
		return Vector2(roundf(sin(t * 80.0) * a), roundf(cos(t * 63.0) * a))
	var since := t - land_t()
	if since >= 0.0 and since < 0.25:
		var a := (3.0 if is_second() else 5.0) * (1.0 - since / 0.25)
		return Vector2(roundf(sin(t * 60.0) * a * 0.5), roundf(absf(cos(t * 90.0)) * a))   # (a thump: down)
	return Vector2.ZERO

## The words round the card: the verdict and COACHING COMPLETE! (coaching), HOT STAR UNLOCKED! and
## [NAME] IS HEATING UP! (the unlock), which of how many, TAP TO SKIP.
func _draw_words(r: Rect2) -> void:
	if mode != "praise" and not is_unlock() and t >= _start("banner"):
		var words := {"ok": "CHALLENGE SUCCESS!", "protect": "MOMENTUM PROTECTED!", "setback": "MOMENTUM SLIPPED"}
		_title(String(words.get(mode, "CHALLENGE FAILED")), r.position.y - 11.0, UI.GOOD if mode in ["ok", "protect"] else RED, _k("banner"))
	if t >= _start("done"):
		_title("COACHING COMPLETE!", r.end.y + 10.0, UI.GOLD, _k("done"))
	if not is_unlock():
		return
	var vs := get_viewport_rect().size
	if count_text != "":
		Deck.ctext(self, Rect2(0, r.position.y - 30.0, vs.x, 9), "HOT STAR  %s" % count_text, 8, UI.DIM)
	if t >= _start("celebrate"):
		var k := _k("celebrate")
		_title("2ND HOT STAR UNLOCKED!" if is_second() else "HOT STAR UNLOCKED!", r.position.y - 11.0, UI.GOLD, k)
		var word := "IS ON FIRE!" if to_state == PlayerForm.VERY_HOT else "IS HEATING UP!"
		var name := "%s %s" % [p.first.to_upper(), p.last.to_upper()]
		if Deck.text_w("%s %s" % [name, word], 16, "big") > vs.x - 16.0:
			name = p.last.to_upper()
		_title(Deck.fit("%s %s" % [name, word], vs.x - 16.0, 16, "big"), r.end.y + 10.0,
			PlayerForm.FIRE_RED if to_state == PlayerForm.VERY_HOT else HotReveal.YELLOW, clampf(k * 1.4 - 0.2, 0.0, 1.0))
	elif motion and t > 0.3:
		var blink := 0.6 + 0.4 * sin(t * 5.0)
		Deck.ctext(self, Rect2(0, vs.y - 12.0, vs.x, 9), "TAP TO SKIP", 8, Color(UI.TEXT, blink))

## Big text centred at `y`, ink-outlined, popping in with `k`.
func _title(s: String, y: float, col: Color, k: float) -> void:
	var w := get_viewport_rect().size.x
	var sc := PointsReward.pop(k) if motion else 1.0
	draw_set_transform(Vector2(roundf(w * 0.5), roundf(y)), 0.0, Vector2(sc, sc))
	var r := Rect2(-w * 0.5, -8.0, w, 16.0)
	for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 2), Vector2(1, 2), Vector2(-1, 2)]:
		Deck.ctext(self, Rect2(r.position + d, r.size), s, 16, UI.INK, "big")
	Deck.ctext(self, r, s, 16, col, "big")
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## The card's border colour: the roster card's resting one (white; a DEV RECRUIT's blue, an injured
## man's red), gold once an unlocked star is on it.
func _edge() -> Color:
	if is_unlock() and t >= land_t():
		return UI.GOLD
	if p.is_injured():
		return Roster.INJURY_EDGE
	if DevArt.is_dev(p):
		return DevArt.EDGE
	return UI.TEXT

## A 2 px border round `r` (the roster card's 1 px, at SCALE).
func _border(r: Rect2, col: Color) -> void:
	draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), col)
	draw_rect(Rect2(r.position.x, r.end.y - 2, r.size.x, 2), col)
	draw_rect(Rect2(r.position, Vector2(2, r.size.y)), col)
	draw_rect(Rect2(r.end.x - 2, r.position.y, 2, r.size.y), col)

# ------------------------------------------------------------------ the front: his roster card
func _draw_front(r: Rect2) -> void:
	var state := face_state()
	if is_unlock() and motion:
		# his star's own place pops as the slammed star lands (StarFx's heat, from its red pop)
		fx.pose(from_state, to_state, t - land_t() + POP_AT)
	else:
		fx.pose(state, state, 0.0)
	var edge := _edge()
	_at(r.position, SCALE)
	Roster.paint_card(self, p, team, fx, state, edge, false, false, true, false, _xp_fill_now())
	_at(Vector2.ZERO)
	_draw_strip()
	# the foot: the card goes on down in its own colours, the gold divider over it
	var info: Color = Roster.card_panels(p)[1]
	var foot := Rect2(r.position.x, r.position.y + FACE_H - 2.0, r.size.x, foot_h + 2.0)
	draw_rect(foot, info)
	draw_rect(Rect2(foot.position.x, foot.position.y, foot.size.x, 2), DevArt.CYAN if DevArt.is_dev(p) else Roster.DIVIDER)
	_border(r, edge)
	_draw_foot(Rect2(r.position.x + 8, r.position.y + FACE_H, r.size.x - 16, foot_h))

## The card's own XP strip, following the count (-1: his own, when nothing's moving).
func _xp_fill_now() -> float:
	if not xp_moved():
		return -1.0
	var kx := _k("xp")
	var cur := _xp_at(_ease_out(kx) if motion else kx)
	return clampf(float(cur[1]) / maxf(1.0, float(cur[0])), 0.0, 1.0)

## Fully developed before this card (no XP to count: MAX XP!).
func was_maxed() -> bool:
	return bool(before.get("max", false)) and not xp_moved()

## What the card's one XP bar (Roster.paint_card's strip, drawn by it) does over it: a glint and
## sparkles at the fill's edge while it fills, a red ghost of what's going if it drops, a pulse
## when it's done. MAX XP!: his completed bar, full and gold, flashing as it lights up.
func _draw_strip() -> void:
	if is_unlock() or not has_phase("xp"):
		return
	var bar := _xp_strip()
	var kx := _k("xp")
	var maxed := was_maxed()
	if maxed and t >= _start("xp"):
		var on := motion and kx < 1.0 and int(t / 0.08) % 2 == 0
		draw_rect(bar, UI.INK)
		draw_rect(bar, Color.WHITE if on else UI.GOLD)
	var fill := _xp_fill_now()
	var now := roundf(bar.size.x * (1.0 if maxed else maxf(0.0, fill)))
	if _xp_dist < 0:
		var cur := _xp_at(_ease_out(kx) if motion else kx)
		var lost := roundf(bar.size.x * clampf(float(cur[2]) / maxf(1.0, float(cur[0])), 0.0, 1.0)) - now
		if lost >= 1.0:   # (what's going: a red ghost that fades)
			draw_rect(Rect2(bar.position.x + now, bar.position.y, lost, bar.size.y), Color(RED, 0.6 * (1.0 - kx)))
	# a glint at the fill's edge while it moves
	if motion and xp_moved() and kx > 0.0 and kx < 1.0:
		draw_rect(Rect2(bar.position.x + now - 1.0, bar.position.y - 2, 2, bar.size.y + 4), Color(1, 1, 1, 0.85))
		if rng.randf() < 0.5:
			_spark(Vector2(bar.position.x + now, bar.position.y + rng.randf_range(0, bar.size.y)), UI.GOLD)
	# the pulse when it's done (MAX XP!: as it lights up)
	var at := _start("xp") if maxed else _end("xp")
	var pulse := clampf(1.0 - (t - at) / 0.35, 0.0, 1.0) if t >= at and motion else 0.0
	if pulse > 0.0:
		draw_rect(bar.grow(1), Color(1, 1, 1, 0.55 * pulse))
		draw_rect(bar.grow(2), Color(UI.GOLD, 0.8 * pulse), false, 1.0)

## The foot's rows, top to bottom: "xp" (+80 XP / NEW UPGRADE! / a drop), "max" (MAX XP!), "pp"
## (+40 POLO POINTS), "note" (where it came from, or the upgrades to spend), "maxed" (a fully
## developed man's card with nothing else to say: MAX POTENTIAL).
func _foot_rows() -> Array:
	var rows: Array = []
	if is_unlock():
		return rows
	if xp_moved():
		rows.append("xp")
	elif pp > 0:
		rows.append("max")
	if pp > 0:
		rows.append("pp")
	if note != "" or _ups.size() > 0:
		rows.append("note")
	if rows.is_empty() and bool(after.get("max", false)):
		rows.append("maxed")
	return rows

func _row_h(row: String) -> float:
	return ROW_BIG if row in ["xp", "max", "pp"] else ROW_SMALL

func _foot_height() -> float:
	var h := 0.0
	for row in _foot_rows():
		h += _row_h(row)
	return maxf(FOOT_MIN, roundf(h + 10.0)) if h > 0.0 else FOOT_MIN

## A foot row's middle, in the card's own space ("" or a missing one: the foot's middle).
func _row_y(row: String) -> float:
	var rows := _foot_rows()
	var h := 0.0
	for x in rows:
		h += _row_h(x)
	var y := _local().position.y + FACE_H + roundf((foot_h - h) * 0.5) + 1.0
	for x in rows:
		if x == row:
			return y + _row_h(x) * 0.5
		y += _row_h(x)
	return _local().position.y + FACE_H + foot_h * 0.5

## "+40 POLO POINTS"'s middle, in the card's own space (where MAX XP's coins fly from).
func _pp_at() -> Vector2:
	return Vector2(0.0, _row_y("pp"))

## What the coaching paid him, centred in the foot: +80 XP (green), or the drop (red), NEW
## UPGRADE! as an upgrade comes in; MAX XP! (gold) for a fully developed man; +40 POLO POINTS for
## the XP he couldn't use; the note.
func _draw_foot(r: Rect2) -> void:
	var cx := r.get_center().x
	for row in _foot_rows():
		var y := _row_y(row)
		match row:
			"xp":
				if t >= _start("xp"):
					var up := _xp_dist > 0
					var col := (UI.GOOD if mode != "fail" else UI.TEXT) if up else RED
					var k := PointsReward.pop((t - _start("xp")) / 0.4) if motion else 1.0
					var label := ("+%d XP" if up else "%d XP") % _xp_dist
					if t - _up_t < 0.8 and motion:
						label = "NEW UPGRADE!"
						col = UI.GOLD
					_pop_text(label, Vector2(cx, y), 16, col, "big", k)
			"max":
				if t >= _start("xp"):
					_pop_text("MAX XP!", Vector2(cx, y), 16, UI.GOLD, "big", PointsReward.pop((t - _start("xp")) / 0.4) if motion else 1.0)
			"pp":
				if t >= _start("pp"):
					_pop_text("+%d POLO POINTS" % pp, Vector2(cx, y), 16, UI.GOLD, "big", PointsReward.pop((t - _start("pp")) / 0.4) if motion else 1.0)
			"note":
				var box := Rect2(r.position.x - 4, y - 4.5, r.size.x + 8, 9)
				if note != "":
					Deck.ctext(self, box, Deck.fit(note, r.size.x + 8), 8, RED if mode == "fail" else UI.DIM)
				elif t >= _end("xp"):
					Deck.ctext(self, box, "%d NEW UPGRADE%s TO SPEND" % [_ups.size(), "" if _ups.size() == 1 else "S"], 8, UI.GOLD)
			"maxed":
				Deck.ctext(self, Rect2(r.position.x, y - 4.5, r.size.x, 9), "MAX POTENTIAL", 8, UI.GOLD)

## The unlock's slam: the flaming star, big, dropping onto his star bar in whole-pixel steps
## (10x his card's pixels down to its own 2x), landing in his new red star's place.
func _draw_slam(lr: Rect2) -> void:
	if not is_unlock() or not motion:
		return
	var ks := _k("slam", 0.0)
	if ks <= 0.0 or ks >= LAND:
		return
	var target := slot_local()
	if target == Vector2.INF:
		return
	var u := ks / LAND
	var big := roundf(lerpf(10.0, SCALE, u * u))
	var from := Vector2(0.0, lr.position.y + 20.0)
	var c := from.lerp(target, u * u)
	var half := Vector2(4.5, 4.5) * big
	var very := to_state == PlayerForm.VERY_HOT
	# a trail of heat behind it, the star's own pixels a step bigger and dark
	if u > 0.15:
		_at((from.lerp(target, maxf(0.0, u * u - 0.12)) - half).round(), big)
		Deck.pat(self, Vector2.ZERO, Deck.STAR, {"#": Color(StarFx.RIM_POP, 0.35)})
	_at((c - half).round(), big)
	HotBadge.one(self, Vector2.ZERO, very, t)
	_at(Vector2.ZERO)

# ------------------------------------------------------------------ the back: HOT STAR PROGRESS
## A DEV RECRUIT's back: the top keeps his light-blue panel, the lower half (name, HOT STAR
## PROGRESS, the bar, NEXT) goes a deep DEV navy (DevArt.EDGE_DARK) under the cyan divider, so
## the white, blue and heat-coloured words on it read (on his pale ice they didn't).
const DEV_ST_MAX := 0.59   # (HEATING UP's colour on it: up to the bar's orange, HEAT_COLS[2])

## The back's lower panel: the roster card's info panel; a DEV RECRUIT's deep navy.
static func back_info(pl: PoloPlayer) -> Color:
	var info: Color = Roster.card_panels(pl)[1]
	if DevArt.is_dev(pl):
		info = Roster.hurt_tint(DevArt.EDGE_DARK) if pl.is_injured() else DevArt.EDGE_DARK
	return info

func _draw_back(r: Rect2) -> void:
	var panels := Roster.card_panels(p)
	var x0 := r.position.x
	var y := r.position.y
	var w := r.size.x
	# (in the card's own space, like everything on it: drawn before this, its panels landed at the
	# screen's top left as a stray box, and the back showed the backdrop's stripes through it)
	_at(Vector2.ZERO)
	var dev := DevArt.is_dev(p)
	draw_rect(r, back_info(p))
	draw_rect(Rect2(x0, y, w, BACK_SPLIT), panels[0])
	draw_rect(Rect2(x0, y + BACK_SPLIT, w, 2), DevArt.CYAN if DevArt.is_dev(p) else Roster.DIVIDER)
	# his position and cap number in the corners, as on the front (the card's own 2x type)
	_at(r.position, SCALE)
	Deck.text(self, 5, 7, Deck.pos_tag(p), 8, UI.TEXT)
	if p.number > 0:
		Deck.rtext(self, Roster.CARD.x - 5, 7, "#%d" % p.number, 8, UI.TEXT)
	_at(Vector2.ZERO)
	# where the bar is now
	var b0 := float(before.get("bar", 0.0))
	var b1 := float(after.get("bar", 0.0))
	var heating := is_unlock()
	var ph := "heat" if heating else "hot"
	var kh := _k(ph, 0.0)
	var e := (_ease_heat(kh) if heating else _ease_out(kh)) if motion else kh
	var bar_now := lerpf(b0, b1, e)
	var moving := motion and kh > 0.0 and kh < 1.0
	var settled := t >= _end(ph)
	# THE FLAMING HOT STAR: brighter as the bar heats, pulsing while it moves, swelling as it erupts
	var glow := clampf(bar_now, 0.0, 1.0) if heating else (1.0 if moving else 0.4)
	var big := STAR_BIG
	var kx := _k("erupt", 0.0)
	if motion and heating and kx > 0.0 and kx < 1.0:
		big = STAR_BIG + (2.0 if kx < 0.5 else 1.0) * (0.5 if is_second() else 1.0)
		big = roundf(big)
		glow = 1.0
	elif motion and not heating and kh > 0.0 and (kh < 0.12 or (settled and t - _end(ph) < 0.15)):
		big = STAR_BIG + 1.0   # (a pop as it starts and as it lands)
	var pulse := moving and int(t / 0.09) % 2 == 0
	var very := to_state == PlayerForm.VERY_HOT if heating else p.heat >= 1
	_draw_hot_star(_back_star(), big, glow, pulse, very)
	if moving and rng.randf() < (0.25 + 0.5 * kh if heating else 0.35):
		var sc := _back_star()
		_spark(sc + Vector2(rng.randf_range(-20, 20), rng.randf_range(-22, 14)), HEAT_COLS[rng.randi_range(0, 2)])
	# his name (the front's 2x type), the bar's label and his status
	_at(r.position, SCALE)
	Deck.ctext(self, Rect2(0, BACK_SPLIT * 0.5 + 2.0, Roster.CARD.x, 9), Deck.fit(p.short_name(), Roster.CARD.x - 10.0), 8, UI.TEXT)
	_at(Vector2.ZERO)
	var label := String(after.get("bl", "HOT STAR PROGRESS"))
	var st := String(after.get("st", "")) if (settled and not heating) or (heating and t >= _start("erupt")) else String(before.get("st", ""))
	# (a DEV RECRUIT's HEATING UP stays in the bar's yellow-to-orange, never its red end)
	var st_col := PlayerForm.FIRE_RED if st in ["HOT", "ON FIRE"] else _heat_col(clampf(bar_now, 0.0, DEV_ST_MAX if dev else 1.0))
	var bar := _back_bar()
	Deck.text(self, bar.position.x, bar.position.y - 7.0, Deck.fit(label, w - 24.0 - Deck.text_w(st)), 8, UI.ACCENT)
	Deck.rtext(self, r.end.x - 10.0, bar.position.y - 7.0, st, 8, st_col)
	# the bar itself
	var flash := 0.0
	if heating and kx > 0.0:
		flash = 1.0 - kx if motion else 0.0
	_draw_heat_bar(bar, b0, bar_now, moving, flash, b1 >= b0, kh, heating)
	var done_pulse := clampf(1.0 - (t - _end(ph)) / 0.35, 0.0, 1.0) if settled and motion else 0.0
	if done_pulse > 0.0:
		draw_rect(bar.grow(1), Color(1, 1, 1, 0.55 * done_pulse))
		draw_rect(bar.grow(2), Color(UI.GOLD, 0.8 * done_pulse), false, 1.0)
	# where he is, as the profile's bar says it: his real starting percentage counting up (or down)
	# to his real new one with the fill, gold at 100% (the Hot Star's threshold)
	Deck.rtext(self, r.end.x - 10.0, bar.get_center().y, pct_text(bar_now), 8, UI.GOLD if bar_now >= 1.0 else UI.TEXT)
	# BAR FULL! over it as it fills (the unlock: from its eruption on)
	if (t - _full_t < 1.0 and motion) or (heating and t >= _start("erupt")):
		var k := PointsReward.pop((t - (_start("erupt") if heating else _full_t)) / 0.4) if motion else 1.0
		_pop_text("BAR FULL!", bar.get_center(), 16, UI.GOLD, "big", k)
	Deck.ctext(self, Rect2(x0, bar.end.y + 5.0, w, 9), Deck.fit("NEXT: %s" % String(after.get("next", "")), w - 16), 8, UI.DIM)
	_border(r, _edge())

## The bar's percentage, as the player page's momentum bar shows it ("40%").
static func pct_text(bar: float) -> String:
	return "%d%%" % roundi(clampf(bar, 0.0, 1.0) * 100.0)

## The flaming star (HotBadge.one, the game's own) centred on `c`, `big` times its pixels, over a
## halo of its own shape: dark orange to gold to pale yellow as `glow` rises, blinking with `pulse`.
func _draw_hot_star(c: Vector2, big: float, glow: float, pulse: bool, very: bool) -> void:
	var half := Vector2(4.5, 4.5) * big
	var tl := (c - half).round()
	var rim: Color = StarFx.RIM_WARM if glow < 0.4 else (StarFx.RIM_GOLD if glow < 0.8 else StarFx.RIM_FLASH)
	var a := 0.35 + 0.45 * glow
	if pulse:
		a = minf(1.0, a + 0.3)
	for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		Deck.pat(self, tl + d * big, Deck.STAR, {"#": Color(rim, a)}, big)
	if glow >= 0.8:
		for d in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2)]:
			Deck.pat(self, tl + d * big, Deck.STAR, {"#": Color(StarFx.RIM_POP, 0.25 + (0.2 if pulse else 0.0))}, big)
	_at(tl, big)
	HotBadge.one(self, Vector2.ZERO, very, t if motion else 0.0)
	_at(Vector2.ZERO)

## The colour the heat has `f` (0..1) of the way along the bar.
static func _heat_col(f: float) -> Color:
	return HEAT_COLS[clampi(int(f * HEAT_COLS.size()), 0, HEAT_COLS.size() - 1)]

## The HOT STAR bar: ten segments (the profile bar's), each its own heat colour, filled to `now`;
## a shimmer of light and rising heat pixels while it moves, sparks off its edge, a red ghost of
## what's going if it goes down, the gold and white flash of an eruption (`flash` 0..1).
func _draw_heat_bar(bar: Rect2, b0: float, now: float, moving: bool, flash: float, up: bool, kh: float, heating: bool) -> void:
	draw_rect(bar.grow(1), UI.BORDER)
	draw_rect(bar, ChallengeArt.TROUGH)
	var fill := roundf(bar.size.x * clampf(now, 0.0, 1.0))
	for i in 10:
		var a := roundf(bar.size.x * i / 10.0)
		var b := minf(roundf(bar.size.x * (i + 1) / 10.0), fill)
		if b <= a:
			break
		var col := _heat_col((i + 0.5) / 10.0)
		if flash > 0.0:
			col = FLASH if int(t / 0.05) % 2 == 0 else UI.GOLD
		draw_rect(Rect2(bar.position.x + a, bar.position.y, b - a, bar.size.y), col)
		draw_rect(Rect2(bar.position.x + a, bar.position.y, b - a, 2), col.lightened(0.45))
		draw_rect(Rect2(bar.position.x + a, bar.end.y - 1, b - a, 1), col.darkened(0.25))
	if not up:
		var ghost := roundf(bar.size.x * clampf(b0, 0.0, 1.0)) - fill
		if ghost >= 1.0:
			draw_rect(Rect2(bar.position.x + fill, bar.position.y, ghost, bar.size.y), Color(RED, 0.6 * (1.0 - kh)))
	# the shimmer: light columns drifting through the fill, heat pixels rising off its top
	if moving and up and fill >= 4.0:
		var off := int(t * 70.0)
		for x in range(0, int(fill)):
			if (x + off) % 16 == 0:
				draw_rect(Rect2(bar.position.x + x, bar.position.y + 2, 1, bar.size.y - 3), Color(1, 1, 1, 0.4))
		var step := int(t * 12.0)
		for x in range(2, int(fill), 7):
			var hgt := (x / 7 + step) % 3
			if hgt > 0:
				draw_rect(Rect2(bar.position.x + x, bar.position.y - 1 - hgt, 1, 1), Color(_heat_col(float(x) / bar.size.x), 0.7))
	for i in range(1, 10):   # (the ten segments)
		draw_rect(Rect2(bar.position.x + roundf(bar.size.x * i / 10.0), bar.position.y, 1, bar.size.y), Color(ChallengeArt.TROUGH, 0.7))
	if moving:
		draw_rect(Rect2(bar.position.x + fill - 1.0, bar.position.y - 1, 2, bar.size.y + 2), Color(1, 1, 1, 0.85))
		if rng.randf() < (0.35 + 0.55 * kh if heating else 0.45):
			_spark(Vector2(bar.position.x + fill, bar.position.y + rng.randf_range(0, bar.size.y)), _heat_col(now))
	# the unlock nearing 100%: the whole bar throbs
	if heating and moving and kh > 0.7 and int(t / 0.08) % 2 == 0:
		draw_rect(bar.grow(1), Color(FLASH, 0.25), false, 1.0)

## Text centred on `at` (in the card's own drawing space), popped by `k`, with a dark outline.
func _pop_text(s: String, at: Vector2, size_: int, col: Color, font: String, k: float) -> void:
	var w := Deck.text_w(s, size_, font) + 8.0
	var r := Rect2(at.x - w * 0.5, at.y - size_ * 0.5, w, size_)
	if k != 1.0:
		var c0 := r.get_center()
		r = Rect2(c0 - r.size * 0.5 * k, r.size * k)
	for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1), Vector2(0, -1)]:
		Deck.ctext(self, Rect2(r.position + d, r.size), s, size_, UI.INK, font)
	Deck.ctext(self, r, s, size_, col, font)

# ------------------------------------------------------------------ sparkles
func _spark(at: Vector2, col: Color) -> void:
	# (`at` is in the card's drawing space: back to the screen's)
	var r := _card_rect()
	var sp := r.get_center() + at
	sparks.append({"p": sp, "v": Vector2(rng.randf_range(-20, 20), rng.randf_range(-40, -10)), "life": rng.randf_range(0.3, 0.6), "c": col})

func _burst(at: Vector2, n: int, bad: bool) -> void:
	if not motion:
		return
	for _i in n:
		var a := rng.randf_range(0.0, TAU)
		var sp := rng.randf_range(30.0, 95.0)
		var c := (RED if rng.randf() < 0.75 else Color.WHITE) if bad else (UI.GOLD if rng.randf() < 0.6 else (UI.GOOD if rng.randf() < 0.5 else Color.WHITE))
		sparks.append({"p": at, "v": Vector2(cos(a), sin(a)) * sp, "life": rng.randf_range(0.4, 0.9), "c": c})

## The unlock's fire: `n` square pixels of orange, yellow and red (2 or 3 px: `big` the most)
## flying out from `at` (screen) at up to `speed`, a little gravity, gone in under a second.
func _fire_burst(at: Vector2, n: int, speed: float, big: int) -> void:
	if not motion:
		return
	for i in n:
		var a := rng.randf_range(0.0, TAU)
		var sp := rng.randf_range(speed * 0.35, speed)
		sparks.append({"p": at + Vector2(rng.randf_range(-6, 6), rng.randf_range(-3, 3)), "v": Vector2(cos(a), sin(a) * 0.8 - 0.25) * sp,
			"life": rng.randf_range(0.35, 0.85), "c": FIRE_BITS[rng.randi_range(0, FIRE_BITS.size() - 1)],
			"s": float(big if i % 3 == 0 else 2), "g": 90.0})
