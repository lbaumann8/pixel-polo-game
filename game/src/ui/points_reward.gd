class_name PointsReward
extends Control
## THE POLO POINTS EARNING ANIMATION: LEARN WP's +2 wallet flight (learn_done), for every Polo
## Point earned by playing, anywhere in the game. One of it, over everything (Game.overlay).
##
##   PointsReward.play(amount, source)  one coin per point (MAX_COINS at most, each carrying its
##                                      share) flies from `source` (viewport pixels; null: the
##                                      middle of the screen) in learn_done's arc into the balance;
##                                      each landing ticks the number up (bounce, flash, sparks), the
##                                      last one pulses it gold. No "+N" label anywhere (not at the
##                                      source, not beside the balance): the flying coins and the
##                                      number going up are the only sign of points earned
##   the balance                        the screen's own Polo Points chip (YellowChip) when one is
##                                      up; otherwise learn_done's little wallet of its own in the
##                                      top-right corner, sliding in for the flight and away after
##   pending rewards                    every coin earned in a dynasty (Wallet.grant_yellow: games,
##                                      wins, achievements, championships, a new season, coaching)
##                                      is listed in Wallet.unshown; whatever no screen has played
##                                      flies as soon as a screen with the balance is up and
##                                      settled with no popup over it, from the screen's
##                                      reward_source() (null: not yet) or the middle
##
## It only shows. The coins are in the balance, and saved, before anything flies; the chip's number
## is only held back by what's still listed or in the air (shown_balance), and is the real balance
## again when they've landed. A reward is listed once and taken off once, so it's never shown twice
## (a reopened screen finds it gone). Rewards close together fly together, each a beat after the
## last. Bought points, Pixel Polo +'s grant and refunds never come through here; nor do spends.
## Reduce Motion / tests: nothing flies, the balance is simply right.

const LEAD := 0.3          # a reward's first coin leaves its source this long after it's played
const FLY_START := 0.9     # (learn_done's: its card opens first)
const FLY_GAP := 0.22      # between coins
const FLY_TIME := 0.55     # one coin's flight
const MAX_COINS := 8
const SPREAD := 1.1        # a big reward's coins all leave within this long
const STAGGER := 0.15      # a reward right after another: its coins a beat behind
const SETTLE := 0.35       # a balance must have been up this long before pending rewards fly to it
const AFTER := 1.4         # our own wallet stays this long after the last landing
const WALLET_W := 56.0     # (learn_done's wallet: just the balance and its coin)
const WALLET_H := 22.0

static var _inst: PointsReward = null
## Tests only: run the animation although motion is off there (Juice). Always false in the game.
static var force_motion := false

var t := 0.0
var batches: Array = []     # {n, src, t0, coins: [{at, v, landed}], left}
var afters: Array = []      # {n, t0}: a reward all landed, AFTER s ago at most (our wallet stays for it)
var sparks: Array = []
var rng := RandomNumberGenerator.new()
var hit := -10.0            # t of the last landing (the bounce and flash)
var last_land := -10.0
var wallet_t0 := -1.0       # our own wallet came in (-1: not up)
var _chip: Control = null
var _chip_seen := 0.0       # how long the chip found has been up
var _look := 0.0            # the next chip search, throttled
var _held := false          # the chip's number is ours to hold right now...
var _shown := -1            # ...and what it says
var _held_chip: Control = null   # ...on which chip
var _idle := true

# ------------------------------------------------------------------ the API
## The one PointsReward, made the first time it's needed (null with no overlay: some tests).
static func instance() -> PointsReward:
	if is_instance_valid(_inst) and _inst.is_inside_tree() and not _inst.is_queued_for_deletion():
		return _inst
	if Game.overlay == null:
		return null
	_inst = PointsReward.new()
	_inst.name = "PointsReward"
	Game.overlay.add_child(_inst)
	return _inst

## Shows `amount` Polo Points just earned flying from `source` (viewport pixels; null: the middle
## of the screen) into the balance. `listed`: coins Wallet.grant_yellow listed (a dynasty's): up to
## `amount` come off the dynasty's unshown list, so the same coins never fly twice; false for the
## shared vault's earned coins (the Lucky Spin), which are never listed. Changes no balance.
static func play(amount: int, source: Variant = null, listed: bool = true) -> void:
	if amount <= 0:
		return
	if listed:
		Wallet.take_unshown(_career(), amount)
	var me := instance()
	if me == null:
		return
	if not _motion():
		me._release()
		return
	me._add(amount, source)

## Shows whatever the screen's dynasty has earned and not yet seen fly (Wallet.unshown), from
## `source`. Returns the amount (0: nothing to show).
static func play_unshown(source: Variant = null) -> int:
	var n := Wallet.unshown_for(_career())
	if n > 0:
		play(n, source)
	return n

## What the balance should say now: the real one, less what's still to fly in (the chip is built
## with this, so a reward that hasn't flown yet doesn't show early). The real one with motion off.
static func shown_balance(c: Career) -> int:
	var v := Wallet.yellow(c)
	if not _motion():
		return v
	v -= Wallet.unshown_for(c)
	if is_instance_valid(_inst):
		v -= _inst.pending()
	return v

## A Control's centre in viewport pixels (a reward's source).
static func at(n: Control) -> Vector2:
	if n == null or not is_instance_valid(n) or not n.is_inside_tree():
		return Vector2.ZERO
	return n.get_global_transform_with_canvas() * (n.size * 0.5)

static func _motion() -> bool:
	return Juice.enabled() or force_motion

## Coins still in the air (landed ones are in the number already).
func pending() -> int:
	var n := 0
	for b in batches:
		n += int(b.left)
	return n

func is_busy() -> bool:
	return not batches.is_empty()

## The dynasty whose balance is on screen: the screen's own career (a BaseScreen's `c`), else the game's.
static func _career() -> Career:
	var s := Game.current_screen
	if s != null and is_instance_valid(s):
		var sc = s.get("c")
		if sc is Career:
			return sc
	return Game.career

# ------------------------------------------------------------------ running it
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UI.theme
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rng.seed = 7

func _add(amount: int, source: Variant) -> void:
	var src: Vector2 = source if source is Vector2 else get_viewport_rect().size * 0.5
	var n := clampi(amount, 1, MAX_COINS)
	var gap := FLY_GAP if n <= 4 else minf(FLY_GAP, SPREAD / float(n - 1))
	var start := t + LEAD
	for b in batches:
		start = maxf(start, float(b.coins[0].at) + STAGGER)
	var coins: Array = []
	for i in n:
		coins.append({"at": start + i * gap, "v": amount / n + (1 if i < amount % n else 0), "landed": false})
	batches.append({"n": amount, "src": src.round(), "t0": t, "coins": coins, "left": amount})
	move_to_front()   # (over any popup opened since)
	_idle = false

func _process(dt: float) -> void:
	t += dt
	_look -= dt
	var car := _career()
	var waiting := Wallet.unshown_for(car) > 0
	if _idle and not waiting and not _held:
		return
	var chip := _find_chip()
	_chip_seen = _chip_seen + dt if chip != null else 0.0
	if waiting:
		_flush(chip, car)
	var dst := _dst(chip)
	# a coin reaching the balance: the number ticks up its share, the balance bounces and sparks
	for b in batches:
		var coins: Array = b.coins
		for k in coins.size():
			var co: Dictionary = coins[k]
			if co.landed or t < float(co.at) + FLY_TIME:
				continue
			co.landed = true
			b.left = int(b.left) - int(co.v)
			hit = t
			last_land = t
			var last := int(b.left) <= 0
			Sfx.play("score_tick", 1.0 + 0.08 * (k + 1))
			if last:
				Sfx.play("coins", 1.15, -3.0)
				afters.append({"n": int(b.n), "t0": t})
			_burst(dst, 22 if last else 10)
			if chip != null:
				Juice.pop(chip, 0.18 if last else 0.08)
	batches = batches.filter(func(b): return int(b.left) > 0)
	afters = afters.filter(func(f): return t - float(f.t0) < AFTER)
	for s in sparks:
		s.p += s.v * dt
		s.v.y += 60.0 * dt
		s.life -= dt
	sparks = sparks.filter(func(s): return s.life > 0.0)
	# our own wallet, when there's no balance on the screen to fly to
	if chip == null and (not batches.is_empty() or not afters.is_empty()):
		if wallet_t0 < 0.0:
			wallet_t0 = t
	elif batches.is_empty() and afters.is_empty():
		wallet_t0 = -1.0
	_hold(chip, car)
	_idle = batches.is_empty() and afters.is_empty() and sparks.is_empty()
	queue_redraw()

## Pending rewards fly once a balance is up and settled, nothing is over it, and the screen says
## where from. Motion off: they're just taken off the list (the balance is already right).
func _flush(chip: Control, car: Career) -> void:
	if not _motion():
		Wallet.take_unshown(car, Wallet.unshown_for(car))
		return
	if chip == null or _chip_seen < SETTLE or Game.is_changing_screen() or _blocked():
		return
	var scr := Game.current_screen
	var src: Variant = null
	if scr != null and scr.has_method("reward_source"):
		src = scr.call("reward_source")
		if src == null:
			return   # (the screen isn't ready to show it yet)
	play(Wallet.unshown_for(car), src)

## A popup over the screen (anything on the overlay that takes taps): pending rewards wait for it.
func _blocked() -> bool:
	for n in Game.overlay.get_children():
		if n == self or not n is Control:
			continue
		var cn := n as Control
		if cn.visible and cn.mouse_filter == Control.MOUSE_FILTER_STOP and not cn.is_queued_for_deletion():
			return true
	return false

## The chip's number while coins are listed or in the air: the real balance less them; the real
## balance again once they're in.
func _hold(chip: Control, car: Career) -> void:
	if chip == null:
		return
	if not batches.is_empty() or (_motion() and Wallet.unshown_for(car) > 0):
		var v := shown_balance(car)
		if v != _shown or not _held or chip != _held_chip:
			CreditCoin.set_button(chip as Button, CreditCoin.tag(v))
			_shown = v
			_held_chip = chip
		_held = true
	elif _held:
		_release()

## The chip says the real balance again.
func _release() -> void:
	_held = false
	_shown = -1
	_held_chip = null
	var chip := _find_chip(true)
	if chip is Button:
		CreditCoin.set_button(chip as Button, CreditCoin.tag(Wallet.yellow(_career())))

## The screen's Polo Points chip, if it's up (searched at most every 0.2 s).
func _find_chip(now: bool = false) -> Control:
	if is_instance_valid(_chip) and _chip.is_inside_tree() and not _chip.is_queued_for_deletion() and _chip.is_visible_in_tree():
		return _chip
	_chip = null
	if _look > 0.0 and not now:
		return null
	_look = 0.2
	var s := Game.current_screen
	if s == null or not is_instance_valid(s) or not s.is_inside_tree() or s.is_queued_for_deletion():
		return null
	# (the first one showing: a screen may keep a hidden one, as the home screen's unused header does)
	for ch in s.find_children("YellowChip", "Button", true, false):
		if (ch as Control).is_visible_in_tree() and not ch.is_queued_for_deletion():
			_chip = ch
			break
	return _chip

func _chip_rect(chip: Control) -> Rect2:
	var xf := chip.get_global_transform_with_canvas()
	return Rect2(xf.origin, chip.size * xf.get_scale())

## learn_done's wallet place: the top-right corner, where the balance chip sits on other screens.
func _wallet_rect() -> Rect2:
	var vs := get_viewport_rect().size
	var ins := UI.safe_insets(vs)
	var r := Rect2(roundf(vs.x - ins.z - 6.0 - WALLET_W), roundf(3.0 + ins.y), WALLET_W, WALLET_H)
	if wallet_t0 >= 0.0:
		var u := clampf((t - wallet_t0) / 0.45, 0.0, 1.0)   # (slides down into place...)
		var off := (1.0 - u) * (1.0 - u)
		if batches.is_empty():
			var v := clampf((t - last_land - (AFTER - 0.4)) / 0.4, 0.0, 1.0)   # (...and back up once it's done)
			off = maxf(off, v * v)
		r.position.y = roundf(r.position.y - off * 30.0)
	return r

## Where the coins go: the chip's coin, or our wallet's.
func _dst(chip: Control) -> Vector2:
	if chip != null:
		var cr := _chip_rect(chip)
		return Vector2(cr.end.x - 10.0, cr.get_center().y)
	var wr := _wallet_rect()
	return Vector2(wr.end.x - 9.0, wr.get_center().y)

func _burst(c0: Vector2, n: int) -> void:
	for _i in n:
		var a := rng.randf_range(0.0, TAU)
		var sp := rng.randf_range(30.0, 90.0)
		sparks.append({"p": c0, "v": Vector2(cos(a), sin(a)) * sp, "life": rng.randf_range(0.4, 0.9),
			"c": UI.GOLD if rng.randf() < 0.75 else Color.WHITE})

# ------------------------------------------------------------------ drawing
func _draw() -> void:
	if _idle and batches.is_empty():
		return
	var chip := _chip if is_instance_valid(_chip) and _chip.is_inside_tree() else null
	var hitk := clampf(1.0 - (t - hit) / 0.3, 0.0, 1.0)
	var glow := clampf(1.0 - (t - last_land) / 1.2, 0.0, 1.0) if batches.is_empty() else 0.0
	var box: Rect2
	if chip != null:
		box = _chip_rect(chip)
		# the chip flashes with each landing and keeps a gold pulse round it once they're all in
		if hitk > 0.0:
			draw_rect(box.grow(-1), Color(1, 1, 1, 0.35 * hitk))
		if glow > 0.0:
			draw_rect(box.grow(1), Color(UI.GOLD, 0.9 * glow), false, 1.0)
			draw_rect(box.grow(2), Color(UI.GOLD, 0.4 * glow), false, 1.0)
	elif wallet_t0 >= 0.0:
		box = _wallet_rect()
		draw_wallet(self, box, shown_balance(_career()), hitk, batches.is_empty(), glow)
	var dst := _dst(chip)
	# the coins in flight
	for b in batches:
		for co in b.coins:
			var u := (t - float(co.at)) / FLY_TIME
			if not co.landed and u >= 0.0 and u < 1.0:
				draw_flight(self, b.src, dst, u)
	for s in sparks:
		draw_rect(Rect2((s.p as Vector2).round(), Vector2(2, 2)), Color(s.c, clampf(float(s.life), 0.0, 1.0)))

# ------------------------------------------------------------------ shared with learn_done
## A pop: a quarter bigger and back over k = 0..1 (1 with motion off).
static func pop(k: float) -> float:
	if not _motion():
		return 1.0
	var u := clampf(k, 0.0, 1.0)
	return 1.0 + 0.25 * sin(u * PI) * (1.0 - u) if u < 1.0 else 1.0

static func arc(a: Vector2, c: Vector2, b: Vector2, u: float) -> Vector2:
	return a.lerp(c, u).lerp(c.lerp(b, u), u)

## One coin `u` (0..1) of the way from `src` to `dst`: an arc out to the right and up into it,
## eased at both ends, shrinking from 2x as it goes, a short gold trail behind it.
static func draw_flight(ci: CanvasItem, src: Vector2, dst: Vector2, u: float) -> void:
	var e := u * u * (3.0 - 2.0 * u)   # (smoothstep: eases out of the source and into the wallet)
	var ctrl := Vector2(lerpf(src.x, dst.x, 0.85), src.y - 24.0)   # (out to the right, then up in)
	for k in 5:   # (a short trail behind it)
		var tp := arc(src, ctrl, dst, maxf(0.0, e - 0.06 * (k + 1)))
		ci.draw_rect(Rect2(tp.round() - Vector2.ONE, Vector2(2, 2)), Color(UI.GOLD, 0.7 - 0.12 * k))
	var p := arc(src, ctrl, dst, e)
	var s := lerpf(2.0, 1.0, e)
	ci.draw_set_transform((p - Vector2(8, 8) * s).round(), 0.0, Vector2(s, s))
	CreditCoin.draw(ci, Vector2.ZERO, 16)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## The POLO POINTS wallet (balance + coin, no label) at `wr`: it bounces with `hit` (0..1, the
## last landing), its edge is gold once `done`, and it glows with `glow` (0..1).
static func draw_wallet(ci: CanvasItem, wr: Rect2, value: int, hit: float, done: bool, glow: float) -> void:
	var sc := 1.0 + 0.18 * hit * hit
	var grown := Rect2(wr.get_center() - wr.size * sc * 0.5, wr.size * sc)
	grown = Rect2(grown.position.round(), grown.size.round())
	var border := UI.GOLD if done or hit > 0.0 else Color(UI.GOLD, 0.55)
	if glow > 0.0:
		ci.draw_rect(grown.grow(3), Color(UI.GOLD, 0.25 * glow))
	Deck.frame(ci, grown, Deck.NAVY, border, true, UI.BEVEL_RAISED)
	if hit > 0.0:
		ci.draw_rect(grown.grow(-1), Color(1, 1, 1, 0.35 * hit))
	var col := UI.GOLD if hit > 0.0 else UI.TEXT
	CreditCoin.draw_amount(ci, grown.end.x - 4, grown.get_center().y, str(value), 8, col, "caps", 16, 2)
