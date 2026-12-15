extends RefCounted
## PASSING, FELT (presentation only: nothing here reads into or changes the play). Every pass gets
## a ripple off the passer's hand, a short spray trail behind the ball (longer for a long ball),
## a gold ring snapping onto the man it's for, and on the catch a ripple, a few drops thrown up and
## a white pop round his hands. A run of catches by the same side (`chain`) is what the screen's
## sounds climb with: passing rhythm is rewarded with feel, never with anything on the water.

const LONG_PASS := 12.0      # metres: a ball this far reads (and sounds) as a long one
const RELEASE_TIME := 0.22   # the ripple off the passer's hand
const CATCH_TIME := 0.3      # the catch's ripple, drops and pop
const LOCK_TIME := 0.18      # the ring snapping in onto the man the pass is for
const TAP_TIME := 0.16       # the press under your finger (an open-water pass, or a buffered tap)
const CHAIN_GAP := 2.5       # seconds from a catch to the next catch that still keeps a run going
const TRAIL_GAP := 0.45      # metres between the trail's drops
const LONG_BUMP := 0.6       # the camera's thump as your long ball's caught (PoolView.shake: under a pixel, gone in a blink)

const LIFE := {"release": RELEASE_TIME, "catch": CATCH_TIME, "lock": LOCK_TIME, "tap": TAP_TIME}

var fx: Array = []           # {k, t, at (pool metres), who (Swimmer or null), big, run}
var chain := 0               # catches in a row by `chain_side`
var chain_side := -1
var since_catch := INF
var last_long := false       # the pass in the air is a long one (for its catch)

func clear() -> void:
	fx.clear()
	chain = 0
	chain_side = -1
	since_catch = INF

func step(dt: float) -> void:
	since_catch += dt
	for e in fx:
		e.t += dt
	fx = fx.filter(func(e): return float(e.t) < float(LIFE[e.k]))

static func is_long(b: Ball) -> bool:
	return b.from.distance_to(b.to) >= LONG_PASS

## A pass just left `passer`'s hand for `receiver` (`lock`: show the ring snapping onto him).
func released(b: Ball, lock: bool) -> void:
	last_long = is_long(b)
	var at: Vector2 = b.passer.pos if b.passer != null else b.from
	fx.append({"k": "release", "t": 0.0, "at": at, "who": null, "big": last_long, "run": 0})
	if lock and b.receiver != null:
		fx.append({"k": "lock", "t": 0.0, "at": b.receiver.pos, "who": b.receiver, "big": last_long, "run": 0})

## `s` caught a pass. The run of catches it makes (1 for the first).
func caught(s: Swimmer) -> int:
	if s.side != chain_side or since_catch > CHAIN_GAP:
		chain = 0
	chain_side = s.side
	chain += 1
	since_catch = 0.0
	fx.append({"k": "catch", "t": 0.0, "at": s.pos, "who": s, "big": last_long, "run": chain})
	fx = fx.filter(func(e): return e.k != "lock" or e.who != s)   # (he has it: the lock's done)
	return chain

## A tap on open water at `world` (or on teammate `who`, followed as he swims); `live` false is a
## tap held for the next catch (dimmer).
func tapped(world: Vector2, live: bool, who: Swimmer = null) -> void:
	fx.append({"k": "tap", "t": 0.0, "at": world, "who": who, "big": live, "run": 0})

## The water layer, under the swimmers: ripples, the lock ring, the press under your finger.
func draw_under(ci: CanvasItem, v: PoolView) -> void:
	for e in fx:
		var u := float(e.t) / float(LIFE[e.k])
		var out := 1.0 - (1.0 - u) * (1.0 - u)   # ease out: quick off the mark, settling
		var at: Vector2 = e.who.pos if e.who != null else e.at
		var c := (v.to_screen(at) + Vector2(0, PoolArt.ps(3))).round()
		match String(e.k):
			"release":
				var rx := roundi(lerpf(5.0, 15.0 if e.big else 11.0, out))
				PoolArt._ring_spans(ci, c, rx, maxi(2, int(rx / 3.0)), Color(1, 1, 1, 0.6 * (1.0 - u)), 1)
			"catch":
				var rx := roundi(lerpf(7.0, 18.0 if e.big else 14.0, out))
				PoolArt._ring_spans(ci, c, rx, maxi(2, int(rx / 3.0)), Color(UI.WATER_SHINE, 0.75 * (1.0 - u)), 1)
				if u < 0.5:
					PoolArt._ring_spans(ci, c, maxi(3, rx - 5), maxi(1, int((rx - 5) / 3.0)), Color(1, 1, 1, 0.5 * (1.0 - 2.0 * u)), 1)
			"lock":
				# from wide to his ring: the pass is his, at a glance
				var rx := roundi(lerpf(20.0, 12.0, out))
				PoolArt._ring_spans(ci, c, rx, maxi(3, int(rx / 3.0)), Color(UI.GOLD, 0.35 + 0.65 * u), 1)
			"tap":
				var tc := (v.to_screen(at) + (Vector2(0, PoolArt.ps(-5)) if e.who != null else Vector2.ZERO)).round()
				var r := roundi(lerpf(7.0, 3.0, out))
				var col := Color(UI.TEXT, (0.9 if e.big else 0.5) * (1.0 - u * 0.7))
				PoolArt._ring_spans(ci, tc, r, maxi(1, int(r / 2.0)), col, 1)

## Over the swimmers: the catch's pop round his hands and the drops it throws up.
func draw_over(ci: CanvasItem, v: PoolView) -> void:
	for e in fx:
		if e.k != "catch":
			continue
		var s: Swimmer = e.who
		var u := float(e.t) / CATCH_TIME
		var sea := v.to_screen(s.pos).round()
		# a few drops thrown up off the water round him, falling back
		var n := 6 if e.big else 4
		for i in n:
			var side := -1.0 if i % 2 == 0 else 1.0
			var spread := 3.0 + 2.0 * float(i >> 1)
			var lift := (9.0 - 1.5 * float(i >> 1)) * 4.0 * u * (1.0 - u)
			var q := sea + Vector2(side * spread * (0.5 + u), 1.0 - lift)
			ci.draw_rect(Rect2(roundf(q.x), roundf(q.y), 1, 1), Color(1, 1, 1, 0.85 * (1.0 - u)))
		# the pop: four corners bursting off the ball in his hands, gone in a blink
		if u < 0.6:
			var k := u / 0.6
			var p := (v.to_screen(s.pos, 0.9 * PoolArt.PLAYER_SCALE) + Vector2(2 * s.facing * (-1.0 if v.mirror else 1.0), -1)).round()
			var d := roundf(lerpf(3.0, 6.0, k))
			var hot: bool = int(e.run) >= 3   # (a run going: the pop goes gold)
			var col := Color(UI.GOLD.lightened(0.3) if hot else Color.WHITE, 0.9 * (1.0 - k))
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					ci.draw_rect(Rect2(p.x + sx * d - (1.0 if sx < 0 else 0.0), p.y + sy * d - (1.0 if sy < 0 else 0.0), 2, 1), col)

## The ball's spray trail on a pass: a few drops strung out behind it along its flight, fading.
## Worked out from the flight alone (Play.pass_z), so it's never left behind.
static func draw_trail(ci: CanvasItem, v: PoolView, b: Ball) -> void:
	if b.state != Ball.State.PASS:
		return
	var dist := b.from.distance_to(b.to)
	if dist < 0.5:
		return
	var big := dist >= LONG_PASS
	var n := 4 if big else 3
	var du := TRAIL_GAP / dist
	for i in range(1, n + 1):
		var u := b.t - du * float(i)
		if u <= 0.0:
			break
		var q := v.to_screen(b.from.lerp(b.to, u), Play.pass_z(u, b.peak)).round()
		var a := (0.6 if big else 0.5) * (1.0 - float(i - 1) / float(n))
		var w := 2 if i <= 2 else 1
		ci.draw_rect(Rect2(q.x - floorf(w / 2.0), q.y, w, w if i == 1 else 1), Color(1, 1, 1, a))
