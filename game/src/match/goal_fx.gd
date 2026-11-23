class_name GoalFx
extends RefCounted
## GOAL CELEBRATIONS: the equipped celebration (VisualUpgrades.celeb), played at the goal the ball
## went into, for any goal in a game you play. One at a time, never mixed:
##   0 CLASSIC             the GoalShow alone (GOAL!, the splash): nothing added
##   1 CONFETTI POPPERS    a popper on each back post fires a burst of confetti up and out over
##                         the goal; it flutters down to the water and is gone
##   2 WATER EXPLOSION     a water cannon on each back post: two blue sprays punch up and fan out
##                         away from each other, clusters breaking into drops that rain back, splashes
##                         and rings on the water
##   3 GOALPOST FIRE BLAST a flame cannon on each back post roars a column of fire straight up over
##                         the goal, blue at the nozzle to white-hot, yellow, orange, red and smoke;
##                         short blasts after, embers drifting up (VisualUpgrades.FIREWORKS: the
##                         level's old name, kept so saves and the shop still find it)
## Everything is placed off the real goal (show.mouth: either end, mirrored or not, PoolView) and
## its back posts (PoolArt.BACK_ROPE behind the goal line, the cage's 0.9 m up), drawn in whole
## pixels from the show's clock alone: nothing kept per particle, so nothing to clean up, and when
## the show ends (or is skipped) it's all gone. It adds no time and touches nothing in the game: the
## goal, the score, the clocks and the restart don't know it's there.
## Two passes: draw_world in the pool's layer before the swimmers (the poppers' tubes, the water
## cannons, the burners and their glow, the rings on the water), draw over everything after
## (what flies above).
## Reduce Motion (calm): no shake, less of everything, nothing twinkling.

const T0 := 0.08               # s into the show it fires: as the ball hits the net
const POST_UP := 0.9           # m: the top of the cage (PoolArt.draw_goal)
const PALETTE := [Color("ff5a5a"), Color("ffcf3f"), Color("5fe0ff"), Color("7dff8a"), Color("ff6fae"), Color("f2f2e9")]
const SPRAY := Color("9fe4ff")
const FOAM := Color("f2fbff")
const DEEP := Color("2f8cff")
const GOLD := Color("ffd83d")

## Pieces, by celebration (calm: half).
const CONFETTI_N := 44         # a popper
const JET_N := 56              # a water cannon's stream: blobs per strand (close enough to touch)...
const JET_SPRAY := 32          # ...and the drops torn off it

## Developer Mode's GOAL CELEBRATION PREVIEW: a celebration worn in matches for testing, owned or
## not (-1: none, the real one). In memory only: never saved, gone when the game closes, and
## Store.looks (what's owned and equipped) is never touched.
static var dev_equip := -1

## The celebration a match plays: the test one if Developer Mode set one, else the equipped one.
static func equipped() -> int:
	return dev_equip if dev_equip >= VisualUpgrades.CLASSIC else Store.looks.worn_celeb()

var level := VisualUpgrades.CLASSIC
var calm := false
var c1 := Color.WHITE
var c2 := Color.BLACK
var show: GoalShow = null
var _cues := {}

## A goal: the celebration equipped, the scoring team's own colours.
func start(celeb: int, p_show: GoalShow, p_c1: Color, p_c2: Color, p_calm: bool) -> void:
	level = clampi(celeb, VisualUpgrades.CLASSIC, VisualUpgrades.FIREWORKS)
	show = p_show
	c1 = p_c1
	c2 = p_c2
	calm = p_calm
	_cues = {}

func clear() -> void:
	show = null

func active() -> bool:
	return show != null and show.active() and level != VisualUpgrades.CLASSIC

## What this celebration draws, for the tests and Developer Mode.
func parts() -> Dictionary:
	var k := 2 if calm else 1
	return {
		"poppers": 2 if level == VisualUpgrades.CONFETTI else 0,
		"confetti": CONFETTI_N * 2 / k if level == VisualUpgrades.CONFETTI else 0,
		"cannons": 2 if level == VisualUpgrades.WATER else 0,
		"drops": (JET_N * (1 if calm else JET_STRANDS) + (JET_SPRAY + JET_MIST) / k) * 2 if level == VisualUpgrades.WATER else 0,
		"ripples": 6 if level == VisualUpgrades.WATER else 0,
		"burners": 2 if level == VisualUpgrades.FIREWORKS else 0,
		"blasts": BLASTS.size() if level == VisualUpgrades.FIREWORKS else 0,
		"flames": _flame_total() + EMBER_N * 2 / k if level == VisualUpgrades.FIREWORKS else 0,
		"shake": level in [VisualUpgrades.WATER, VisualUpgrades.FIREWORKS] and not calm}

## Seconds since it fired (negative: not yet).
func age() -> float:
	return show.t - T0 if show != null else -1.0

## A frame: the sounds (and the water's jolt) at their cues.
func tick(view: PoolView) -> void:
	if not active():
		return
	var u := age()
	match level:
		VisualUpgrades.CONFETTI:
			if _cue("pop", u >= 0.0):
				Sfx.play("bang", 1.9, -13.0)
		VisualUpgrades.WATER:
			if _cue("boom", u >= 0.0):
				Sfx.play("splash", 0.6, 2.0)
				Sfx.play("dive", 0.7, -6.0)
				if view != null and not calm:
					view.shake = maxf(view.shake, 1.2)
			if _cue("rain", u >= 0.8):
				Sfx.play("splash", 1.3, -8.0)
		VisualUpgrades.FIREWORKS:
			for b in BLASTS.size():
				if _cue("blast%d" % b, u >= float(BLASTS[b][0])):
					var big := float(BLASTS[b][2]) >= 1.0   # (the short blasts: a lighter whump)
					Sfx.play("bang", 0.5 if big else 0.62, -5.0 if big else -10.0)   # the whump
					Sfx.play("dive", 0.45 if big else 0.55, -4.0 if big else -9.0)   # the roar
					if b == 0 and view != null and not calm:
						view.shake = maxf(view.shake, 0.8)

## True the first frame `now` is (each cue once a goal).
func _cue(id: String, now: bool) -> bool:
	if not now or _cues.has(id):
		return false
	_cues[id] = true
	return true

## A fixed 0..1 for (`a`, `b`).
static func _n(a: int, b: int) -> float:
	var v := sin(float(a) * 12.9898 + float(b) * 78.233) * 43758.5453
	return v - floorf(v)

## How much is left as the show fades back to play (1 .. 0).
func _fade() -> float:
	return 1.0 - clampf((show.t - show.out_at()) / GoalShow.OUT, 0.0, 1.0)

# ------------------------------------------------------------------ where the goal is
## The goal it went into, on screen: {far, near} the tops of its two back posts, {mouth} where
## it crossed the line (on the water), {water} the waterline under the posts, {out} +1 / -1 the
## way into the pool on screen, {s} the camera's zoom (pixels scale with it).
func goal_points(v: PoolView) -> Dictionary:
	return points(v, show.mouth)

## goal_points for a goal crossing the line at `at` (pool metres; at.x is which goal: 0 or GOAL_X).
## {far_w, near_w}: the water at the foot of each back post.
static func points(v: PoolView, at: Vector2) -> Dictionary:
	var gx := at.x
	var back := gx + PoolArt.BACK_ROPE * (1.0 if gx > Geo.HALF else -1.0)
	var far := v.to_screen(Vector2(back, Geo.GOAL_Y - Geo.GOAL_HALF), POST_UP)
	var near := v.to_screen(Vector2(back, Geo.GOAL_Y + Geo.GOAL_HALF), POST_UP)
	var mouth := v.to_screen(Vector2(gx, clampf(at.y, Geo.GOAL_Y - Geo.GOAL_HALF + 0.2, Geo.GOAL_Y + Geo.GOAL_HALF - 0.2)))
	var line := v.to_screen(Vector2(gx, Geo.GOAL_Y))
	var mid := v.to_screen(Vector2(Geo.HALF, Geo.GOAL_Y))
	return {"far": far, "near": near, "mouth": mouth, "water": near.y + roundf(POST_UP * v.sz()),
		"far_w": far + Vector2(0, roundf(POST_UP * v.sz())), "near_w": near + Vector2(0, roundf(POST_UP * v.sz())),
		"out": 1.0 if mid.x > line.x else -1.0, "s": clampf(v.zoom, 0.6, 1.6), "top": far.y}

## A point in the pool's layer onto the screen's (the HUD layer: the 6 on 5 push in, ManUpCam).
static func _lift(v: PoolView, p: Vector2) -> Vector2:
	return (v.cine * p).round()

static func _px(ci: CanvasItem, p: Vector2, w: float, h: float, c: Color) -> void:
	ci.draw_rect(Rect2(roundf(p.x), roundf(p.y), w, h), c)

# ------------------------------------------------------------------ the two passes
## In the pool's layer, before the swimmers: what sits on the goal and the water.
func draw_world(ci: CanvasItem, v: PoolView) -> void:
	if not active() or v == null or age() < -0.05:
		return
	var g := goal_points(v)
	match level:
		VisualUpgrades.CONFETTI:
			_poppers(ci, g)
		VisualUpgrades.WATER:
			_cannons(ci, g)
			_jet_ripples(ci, g)
		VisualUpgrades.FIREWORKS:
			_burners(ci, g)

## Over everything (the HUD's layer): what flies above the goal.
func draw(ci: CanvasItem, _size: Vector2, v: PoolView) -> void:
	if not active() or v == null or age() < 0.0:
		return
	var g := goal_points(v)
	for k in ["far", "near", "mouth", "far_w", "near_w"]:
		g[k] = _lift(v, g[k])
	match level:
		VisualUpgrades.CONFETTI:
			_confetti(ci, g)
		VisualUpgrades.WATER:
			_jets(ci, g)
		VisualUpgrades.FIREWORKS:
			_fire(ci, g)

# ------------------------------------------------------------------ 1 CONFETTI POPPERS
const POP_LIFE := 2.1          # s a piece can last (it's gone sooner if it reaches the water)

## The two poppers, a little tube on each back post, kicking back as they fire, a puff off the top.
func _poppers(ci: CanvasItem, g: Dictionary) -> void:
	var u := age()
	if u > 1.4:
		return
	for k in 2:
		var p: Vector2 = g.far if k == 0 else g.near
		var kick := 1.0 if u >= 0.0 and u < 0.1 else 0.0
		var col: Color = PALETTE[k * 3]
		_px(ci, p + Vector2(-1, -5 + kick), 3, 5, col)           # the tube
		_px(ci, p + Vector2(-1, -5 + kick), 1, 5, col.lightened(0.4))
		_px(ci, p + Vector2(-2, -6 + kick), 5, 1, GOLD)            # its gold rim
		if u >= 0.0 and u < 0.22:                                   # the puff
			var r := 2.0 + u * 30.0
			var a := 0.9 * (1.0 - u / 0.22)
			for d in [Vector2(-1, -1), Vector2(1, -1), Vector2(0, -1.4), Vector2(-1.3, -0.4), Vector2(1.3, -0.4)]:
				_px(ci, p + Vector2(0, -7) + d * r, 2, 2, Color(1, 1, 1, a))

## Each popper's burst: up and out of its post (the far one up the screen, the near one out over
## the roof), slowing, then fluttering down to the water, each piece gone when it gets there.
func _confetti(ci: CanvasItem, g: Dictionary) -> void:
	var u0 := age()
	var n := CONFETTI_N / (2 if calm else 1)
	var fade := _fade()
	var cols := PALETTE + [c1.lightened(0.15), c2.lightened(0.15)]
	for k in 2:
		var from: Vector2 = (g.far if k == 0 else g.near) + Vector2(0, -7)
		for i in n:
			var u := u0 - 0.04 * _n(i, k + 11)                     # (not quite all at once)
			if u < 0.0 or u > POP_LIFE * (0.75 + 0.25 * _n(i, k + 3)) or _n(i, k + 9) > fade:
				continue
			# launched in a fan, mostly up, leaning out over the pool and away from the other post
			var lean := (_n(i, k + 1) - 0.5) * 2.2
			var a := -PI * 0.5 + lean * 0.62 + float(g.out) * 0.18
			var sp := (95.0 + 95.0 * _n(i, k + 2)) * float(g.s)
			var v0 := Vector2(cos(a) * 1.15, sin(a)) * sp
			if k == 1:
				v0.y *= 0.92
			var q := from + _drag(v0, u, 3.2, 18.0 * float(g.s))
			q.x += sin(u * 7.0 + i * 1.7) * 2.5 * minf(1.0, u * 2.0)   # the flutter as it falls
			if q.y >= float(g.water) + 2.0:
				continue                                            # in the water: gone
			var flip := (int(u * 10.0 + _n(i, 7) * 4.0)) % 3
			var w: int = [2, 1, 2][flip]
			var h: int = [1, 2, 2][flip] if i % 4 != 0 else 1
			_px(ci, q, w, h, cols[(i + k * 3) % cols.size()])

## Where a thrown piece is `u` s on: launched at `v0` px/s, slowed by drag `k`, falling at most
## `vt` px/s (linear drag: the classic closed form, so nothing has to be stepped or kept).
static func _drag(v0: Vector2, u: float, k: float, vt: float) -> Vector2:
	var e := (1.0 - exp(-k * u)) / k
	return v0 * e + Vector2(0, vt * (u - e))

# ------------------------------------------------------------------ 2 WATER EXPLOSION
## A water cannon on each back post, firing together (u: s since they fired):
##   0.00-0.20 ACTIVATE   the cannons kick, a white burst off each nozzle, the jets punch up
##   0.20-0.70 STREAMS    two thick streams climb and fan out, away from each other along the goal
##                        line and out over the pool, spray tearing off them; they peak
##   0.70-1.20 BREAK UP   the streams come apart into falling drops, splashing into the pool
##   1.20-1.50 SETTLE     the last drops and the rings on the water fade away
## Mirror images of each other: the far one leans away from us, the near one towards us. Each
## stream is a run of blobs poured out of the nozzle one after another, each flying on its own
## (gravity, no drag: the closed form, nothing stepped or kept), so it bends into a real arc and,
## as each blob's little difference in speed grows, comes apart into drops by itself.
const JET_LIFE := 1.5          # s, the whole thing
const JET_POUR := 0.5          # s the cannons pour for
const JET_STRANDS := 2         # strands a cannon fires, fanned (the outer one lower and wider)
const JET_G := 620.0           # px/s² the water falls at (zoom 1)
const JET_RISE := 52.0         # px over its nozzle a stream peaks at full power (zoom 1), room allowing
const JET_RISE_MIN := 30.0     # ...and at least, however little room there is over the goal
const JET_OUT := 0.3           # its speed out over the pool, against its speed up...
const JET_SIDE := 0.15         # ...and along the goal line, away from the other cannon
const JET_NOZZLE := 7.0        # px over the post's top the water leaves the cannon
const CYAN := Color("5fe8ff")  # the bright highlights
const STEEL := Color("8fa3bf")

## How hard the cannons are pouring `te` s after they fired: a kick, then steady, then easing off.
static func jet_power(te: float) -> float:
	if te < 0.05:
		return 0.8 + 0.3 * te / 0.05
	if te < 0.2:
		return lerpf(1.1, 1.0, (te - 0.05) / 0.15)
	if te < 0.36:
		return 1.0
	return lerpf(1.0, 0.6, clampf((te - 0.36) / (JET_POUR - 0.36), 0.0, 1.0))

## Cannon `k`'s (0 far, 1 near) launch velocity for strand `j`, at full power, px/s:
## x out over the pool (on screen), y up, z along the goal line (on screen: down is towards us).
## Both peak at the same height: what fits over the far post (its lean away from us lifts it up
## the screen, the first kick a little more), so the far one isn't lost under the scoreboard.
static func _jet_v(g: Dictionary, k: int, j: int) -> Vector3:
	var s := float(g.s)
	var room := ((g.far as Vector2).y - JET_NOZZLE - PoolView.HUD_H * 0.5) / (1.21 + 2.2 * JET_SIDE)
	var rise := clampf(room, JET_RISE_MIN * s, JET_RISE * s)
	var up := sqrt(2.0 * JET_G * s * rise) * (1.0 if j == 0 else 0.86)
	var lean := 1.0 if j == 0 else 1.7
	return Vector3(float(g.out) * JET_OUT * lean * up, up, (-1.0 if k == 0 else 1.0) * JET_SIDE * lean * up)

## Where water fired from cannon `k` at `v` is `a` s on: on screen, and how high over the pool
## (z, under 0: back in).
static func _jet_at(g: Dictionary, k: int, v: Vector3, a: float) -> Vector3:
	var w: Vector2 = g.far_w if k == 0 else g.near_w
	var p: Vector2 = g.far if k == 0 else g.near
	var h := (w.y - p.y + JET_NOZZLE) + v.y * a - 0.5 * JET_G * float(g.s) * a * a
	return Vector3(w.x + v.x * a, w.y + v.z * a - h, h)

## Where cannon `k`'s main stream comes down, on the water.
static func _jet_landing(g: Dictionary, k: int) -> Vector2:
	var v := _jet_v(g, k, 0)
	var w: Vector2 = g.far_w if k == 0 else g.near_w
	var p: Vector2 = g.far if k == 0 else g.near
	var gs := JET_G * float(g.s)
	var t := (v.y + sqrt(v.y * v.y + 2.0 * gs * (w.y - p.y + JET_NOZZLE))) / gs
	return w + Vector2(v.x, v.z) * t

## The cannons on the posts (a squat steel barrel, kicking as it fires, a white burst off the
## nozzle), in the pool's layer: the swimmers in front of the goal go over them.
func _cannons(ci: CanvasItem, g: Dictionary) -> void:
	var u := age()
	if u > JET_LIFE:
		return
	var a := 1.0 - clampf((u - 1.2) / 0.3, 0.0, 1.0)
	for k in 2:
		var p: Vector2 = g.far if k == 0 else g.near
		var kick := 1.0 if u >= 0.0 and u < 0.1 else 0.0
		_px(ci, p + Vector2(-2, -3 + kick), 5, 3, Color(0.23, 0.29, 0.39, a))   # the mount
		_px(ci, p + Vector2(-1, -6 + kick), 3, 4, Color(STEEL, a))            # the barrel
		_px(ci, p + Vector2(-1, -6 + kick), 1, 4, Color(0.84, 0.89, 0.94, a))
		_px(ci, p + Vector2(-2, -7 + kick), 5, 1, Color(CYAN, a))             # its rim
		if u >= 0.0 and u < 0.2:                                            # the burst off it
			var r := 2.0 + u * 40.0
			var f := 1.0 - u / 0.2
			for d in [Vector2(-1, -0.6), Vector2(1, -0.6), Vector2(0, -1.2), Vector2(-1.4, 0), Vector2(1.4, 0), Vector2(-0.6, -1.1), Vector2(0.6, -1.1)]:
				_px(ci, p + Vector2(-1, -JET_NOZZLE - 1) + d * r, 3, 2, Color(FOAM, 0.9 * f))
		if u >= 0.0 and u < JET_POUR:                                       # pouring: it boils at the nozzle
			var b := int(u * 30.0)
			for d in 3:
				_px(ci, p + Vector2(-2 + d * 2, -JET_NOZZLE - 1 - (b + d) % 2), 2, 2, FOAM if (b + d) % 3 else CYAN)

## The rings where the streams come down, a white boil on the water under each, and the foam at
## the foot of each post where the cannon's kick hits the pool.
func _jet_ripples(ci: CanvasItem, g: Dictionary) -> void:
	var u := age()
	if u < 0.0 or u > JET_LIFE:
		return
	var s := float(g.s)
	var fade := _fade()
	for k in 2:
		var w: Vector2 = g.far_w if k == 0 else g.near_w
		if u < 0.35:                                                        # the kick at the post's foot
			var e := u / 0.35
			_oval(ci, w + Vector2(0, 1), roundi((3.0 + 8.0 * e) * s), maxi(1, roundi((1.0 + 2.0 * e) * s)), Color(SPRAY, 0.7 * (1.0 - e) * fade), false)
		var c := _jet_landing(g, k)
		var boil := clampf((u - 0.7) / 0.15, 0.0, 1.0) * (1.0 - clampf((u - 1.05) / 0.35, 0.0, 1.0))
		if boil > 0.0:
			var rw := roundi((5.0 + 5.0 * boil) * s)
			_oval(ci, c, rw, maxi(1, rw / 3), Color(FOAM, 0.75 * boil * fade), true)
		for n in 3:
			var t0: float = [0.74, 0.92, 1.08][n]
			var r := u - t0
			if r < 0.0 or r > 0.42:
				continue
			var e := r / 0.42
			var rx := roundi((4.0 + 20.0 * (1.0 - pow(1.0 - e, 2.0))) * s)
			_oval(ci, c + Vector2(0, 1), rx, maxi(2, rx / 3), Color(SPRAY, 0.85 * (1.0 - e) * fade), false)

## An ellipse on the water in whole pixels: a ring (or, `fill`, a patch of foam).
static func _oval(ci: CanvasItem, c: Vector2, rx: int, ry: int, col: Color, fill: bool) -> void:
	if rx < 1 or ry < 1:
		return
	for dy in range(-ry, ry + 1):
		var hw := roundi(rx * sqrt(maxf(0.0, 1.0 - float(dy * dy) / float(ry * ry))))
		var y := roundf(c.y) + dy
		if fill:
			ci.draw_rect(Rect2(roundf(c.x) - hw, y, 2 * hw + 1, 1), col)
			continue
		var nxt := roundi(rx * sqrt(maxf(0.0, 1.0 - float((absi(dy) + 1) * (absi(dy) + 1)) / float(ry * ry))))
		var w := maxi(1, hw - nxt)   # (fills the steps near the top and bottom, so the ring is unbroken)
		ci.draw_rect(Rect2(roundf(c.x) - hw, y, w, 1), col)
		ci.draw_rect(Rect2(roundf(c.x) + hw - w + 1, y, w, 1), col)

## The water's colours: mostly bright blue and cyan, then light blue, white only for the foam and
## the glints (W_BLUE..W_FOAM: where a 0..1 roll falls, ~30 / 30 / 25 / 15 %).
const W_BLUE := Color("5cc8ff")
const W_LIGHT := Color("a6e4ff")
const W_SHADE := Color("1556c4")    # the shadow under the bigger clusters, so they read on the pool
const W_MIX := [0.30, 0.60, 0.85]
const JET_FAN := 0.18          # how far each blob's launch strays sideways (x, z), of its speed up...
const JET_LIFT := 0.08         # ...and up and down (a little: the far one stays clear of the scoreboard)
const JET_MIST := 28           # the fine cyan mist round a cannon's spray
const SPLASH := 0.16           # s a landing drop's splash lasts

## The water's colour for a 0..1 roll (W_MIX).
static func _water(h: float) -> Color:
	if h < W_MIX[0]:
		return W_BLUE
	if h < W_MIX[1]:
		return CYAN
	if h < W_MIX[2]:
		return W_LIGHT
	return FOAM

## The two sprays over everything: a fine mist round them, then three layers of the streams (a
## shadow under the big clusters, the water, the glints and splashes), then the drops torn off.
func _jets(ci: CanvasItem, g: Dictionary) -> void:
	var u := age()
	if u < 0.0 or u > JET_LIFE:
		return
	var s := float(g.s)
	var fade := _fade() * (1.0 - clampf((u - 1.2) / 0.3, 0.0, 1.0))
	if fade <= 0.0:
		return
	var big := 3 if s < 1.25 else 4
	var strands := 1 if calm else JET_STRANDS
	_mist(ci, g, u, fade)
	for layer in 3:
		for k in 2:
			for j in strands:
				_stream(ci, g, k, j, u, layer, big, fade)
	_spray(ci, g, u, fade)

## The four ways a cluster's loose bits sit off it.
const CLUSTER := [Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1)]

## One strand of cannon `k`'s spray, one layer of it. Every blob leaves the nozzle at its own angle
## and speed, so the strand fans out as it flies: tight clusters of water off the post, coming apart
## into smaller and fewer drops the further they go and the further they fall; a splash where each
## lands.
func _stream(ci: CanvasItem, g: Dictionary, k: int, j: int, u: float, layer: int, big: int, fade: float) -> void:
	var v0 := _jet_v(g, k, j)
	var gs := JET_G * float(g.s)
	var seed := k * 7 + j * 3
	for i in JET_N:
		var te := JET_POUR * float(i) / float(JET_N)
		var a := u - te
		if a < 0.0:
			break                                                           # (not out of the nozzle yet)
		var v := _blob_v(v0, te, i, seed)
		var q := _jet_at(g, k, v, a)
		if q.z < 0.0:
			if layer == 2 and i % 3 != 2:
				_splash(ci, g, k, v, a, i, seed, fade)
			continue
		var p := Vector2(q.x, q.y)
		var past := maxf(0.0, a - v.y / gs)                                 # s past the top of its arc
		var d := clampf(a / 0.8 + past / 0.4, 0.0, 1.0)                    # 0 a cluster .. 1 a scatter of drops
		if _n(i, seed + 4) < 0.06 + 0.4 * d:
			continue                                                        # (the gaps)
		var sz := big if d < 0.35 else (big - 1 if d < 0.7 else 1 + int(_n(i, seed + 5) < 0.3))
		var o := Vector2(sz >> 1, sz >> 1)
		var col := FOAM if a < 0.04 else _water(_n(i, seed + 6))
		# a cluster's loose bits: a pixel or two beside it, drifting off as it goes
		var bits := 0 if sz < 2 else (2 if d < 0.3 else 1)
		var spread := 1.0 + roundf(d * 3.0)
		match layer:
			0:
				if sz >= 2:
					_px(ci, p - o + Vector2(0, 1), sz, sz, Color(W_SHADE, 0.7 * fade))
			1:
				_px(ci, p - o, sz, sz, Color(col, fade))
				for b in bits:
					var dir: Vector2 = CLUSTER[(i + b * 2 + j) % 4]
					var bc := _water(_n(i, seed + 7 + b))
					_px(ci, p + dir * (float(sz >> 1) + spread), maxi(1, sz - 2), 1 if b else maxi(1, sz - 2), Color(bc, fade))
			2:
				if sz >= 2 and i % 4 == 0:
					_px(ci, p - o, 1, 1, Color(FOAM, fade))                 # (the glint)

## Blob `i`'s launch: the strand's velocity at the power it left at, its angle and speed a little
## its own (sideways more than up), so no two take the same path and the spray fans out.
static func _blob_v(v0: Vector3, te: float, i: int, seed: int) -> Vector3:
	var v := v0 * jet_power(te)
	var up := v.y
	v.y *= 1.0 + (_n(i, seed + 2) - 0.5) * JET_LIFT
	v.x += (_n(i, seed + 1) - 0.5) * JET_FAN * up
	v.z += (_n(i, seed + 3) - 0.5) * JET_FAN * up
	return v

## A drop's splash on the water, for SPLASH s after it lands: a fleck of foam where it went in and
## two little drops kicked up and out.
func _splash(ci: CanvasItem, g: Dictionary, k: int, v: Vector3, a: float, i: int, seed: int, fade: float) -> void:
	var w: Vector2 = g.far_w if k == 0 else g.near_w
	var p: Vector2 = g.far if k == 0 else g.near
	var gs := JET_G * float(g.s)
	var land := (v.y + sqrt(v.y * v.y + 2.0 * gs * (w.y - p.y + JET_NOZZLE))) / gs
	var e := (a - land) / SPLASH
	if e < 0.0 or e > 1.0:
		return
	var q := _jet_at(g, k, v, land)
	var at := Vector2(q.x, q.y + q.z)
	if e < 0.45:
		_px(ci, at + Vector2(-1, 0), 3, 1, Color(FOAM, fade * (1.0 - e)))
	var hop := sin(PI * e) * (2.0 + 2.0 * _n(i, seed + 8))
	for side in [-1.0, 1.0]:
		_px(ci, at + Vector2(side * (1.0 + 3.0 * e), -hop), 1, 1, Color(CYAN if side < 0.0 else W_LIGHT, fade * (1.0 - e * 0.5)))

## The mist: tiny cyan specks hanging round each spray, wider than it and gone sooner.
func _mist(ci: CanvasItem, g: Dictionary, u: float, fade: float) -> void:
	var n := JET_MIST / (2 if calm else 1)
	for k in 2:
		for i in n:
			var te := 0.03 + (JET_POUR - 0.05) * _n(i, k + 61)
			var a := u - te
			var life := 0.35 + 0.3 * _n(i, k + 62)
			if a < 0.05 or a > life:
				continue
			var v := _jet_v(g, k, i % JET_STRANDS) * jet_power(te) * 0.8
			var up := v.y
			v.x += (_n(i, k + 63) - 0.5) * 0.7 * up
			v.z += (_n(i, k + 64) - 0.5) * 0.7 * up
			var q := _jet_at(g, k, v, a)
			if q.z < 0.0:
				continue
			var al := 0.6 * (1.0 - a / life) * fade
			_px(ci, Vector2(q.x, q.y), 1, 1, Color(CYAN if i % 3 else W_LIGHT, al))

## The spray: drops torn off each stream as it climbs, flying wide of it.
func _spray(ci: CanvasItem, g: Dictionary, u: float, fade: float) -> void:
	var n := JET_SPRAY / (2 if calm else 1)
	for k in 2:
		for i in n:
			if _n(i, k + 41) > fade:
				continue
			var te := 0.02 + (JET_POUR - 0.08) * _n(i, k + 42)
			var a := u - te
			if a < 0.0:
				continue
			var jit := Vector3(_n(i, k + 43) - 0.5, _n(i, k + 44) - 0.4, _n(i, k + 45) - 0.5) * 0.5
			var v := _jet_v(g, k, i % JET_STRANDS) * jet_power(te) * (Vector3.ONE + jit)
			var q := _jet_at(g, k, v, a)
			if q.z < 0.0:
				continue
			var sz := i % 3
			_px(ci, Vector2(q.x, q.y), 2 if sz == 0 else 1, 2 if sz == 1 else 1, _water(_n(i, k + 46)))

# ------------------------------------------------------------------ 3 GOALPOST FIRE BLAST
## A flame cannon on each back post, roaring columns of fire straight up (u: s since the goal):
##   0.00-0.62 BLAST      both fire together: a whump, a blue jet off each nozzle turning white-hot,
##                        then yellow and orange, billowing out at the top into red and smoke
##   0.78-1.04 BOTH       a short blast...
##   0.94-1.20 BOTH       ...and another
##   1.14-1.50 BLAST      both again, the big finish
##   1.50-2.00 SMOKE      the last flames rise and go dark, embers drifting up and out
## Each flame is a puff poured out of the nozzle one after another, rising fast and slowing as it
## grows (a closed form: nothing stepped or kept), its colour by how long it's been burning.
const FIRE_LIFE := 2.0         # s, the whole thing
## The blasts: [s it starts, s it lasts, power, which posts (1 far, 2 near, 3 both)].
const BLASTS := [[0.0, 0.62, 1.0, 3], [0.78, 0.26, 0.8, 3], [0.94, 0.26, 0.8, 3], [1.14, 0.36, 1.05, 3]]
const FLAME_RATE := 120.0      # puffs a second a nozzle pours
const FLAME_LIFE := 0.42       # s a puff burns (at full power)
const FLAME_RISE := 64.0       # px over its nozzle the column reaches at full power (zoom 1), room allowing
const FLAME_RISE_MIN := 26.0   # ...and at least
const FLAME_NOZZLE := 7.0      # px over the post's top the fire leaves the burner
const EMBER_N := 28            # embers a burner throws
const F_BLUE := Color("5f9dff")
const F_WHITE := Color("fffbe8")
const F_YELLOW := Color("ffe14d")
const F_ORANGE := Color("ffa01f")
const F_RED := Color("f2521c")
const F_SMOKE := Color("3b3442")

## Whether burner `k` (0 far, 1 near) fires in blast `b`.
static func _fires(b: int, k: int) -> bool:
	return (int(BLASTS[b][3]) & (1 << k)) != 0

## The puffs a burner pours in blast `b` (calm: half).
func _puffs(b: int) -> int:
	return int(float(BLASTS[b][1]) * FLAME_RATE) / (2 if calm else 1)

## Puffs in the whole celebration, both burners.
func _flame_total() -> int:
	var n := 0
	for b in BLASTS.size():
		for k in 2:
			if _fires(b, k):
				n += _puffs(b)
	return n

## When the last fire's out, s after the goal.
static func fire_end() -> float:
	var e := 0.0
	for bl in BLASTS:
		e = maxf(e, float(bl[0]) + float(bl[1]))
	return e + FLAME_LIFE * 1.15   # (the longest-burning puff)

## How tall burner `k`'s column gets, px over its nozzle: both the same, the near post's height
## (as tall as it can, under the scoreboard), so the two shoot out alike.
static func _flame_rise(g: Dictionary, _k: int) -> float:
	var room := (g.near as Vector2).y - FLAME_NOZZLE - PoolView.HUD_H - 4.0
	var s := float(g.s)
	return clampf(room, FLAME_RISE_MIN * s, FLAME_RISE * s)

## Is burner `k` firing `u` s after the goal (and how hard).
static func _firing(k: int, u: float) -> float:
	for b in BLASTS.size():
		var bl: Array = BLASTS[b]
		if _fires(b, k) and u >= float(bl[0]) and u < float(bl[0]) + float(bl[1]):
			return float(bl[2])
	return 0.0

## The fire's colour `e` (0..1) of the way through a puff's burn.
static func _flame_col(e: float) -> Color:
	if e < 0.06:
		return F_BLUE
	if e < 0.22:
		return F_WHITE
	if e < 0.48:
		return F_YELLOW
	if e < 0.72:
		return F_ORANGE
	if e < 0.86:
		return F_RED
	return F_SMOKE

## The burners on the posts (a steel coil on a mount, kicking as it lights, glowing while it
## fires) and the fire's glow on the water under them, in the pool's layer.
func _burners(ci: CanvasItem, g: Dictionary) -> void:
	var u := age()
	if u > FIRE_LIFE:
		return
	var a := (1.0 - clampf((u - 1.7) / 0.3, 0.0, 1.0)) * _fade()
	var s := float(g.s)
	for k in 2:
		var p: Vector2 = g.far if k == 0 else g.near
		var w: Vector2 = g.far_w if k == 0 else g.near_w
		var on := _firing(k, u)
		var kick := 1.0 if on > 0.0 and int(u * 30.0) % 2 == 0 else 0.0
		if on > 0.0:                                                        # the glow on the water
			var fl := 0.8 + 0.2 * sin(u * 47.0 + k)
			_oval(ci, w + Vector2(0, 1), roundi(11.0 * s), maxi(2, roundi(3.0 * s)), Color(F_ORANGE, 0.28 * fl * a), true)
			_oval(ci, w + Vector2(0, 1), roundi(5.0 * s), maxi(1, roundi(1.5 * s)), Color(F_YELLOW, 0.4 * fl * a), true)
			for i in 3:                                                     # the reflection, shimmering
				var y := 3 + i * 2
				var hw := 4 - i + int(_n(int(u * 20.0), i + k * 5) * 3.0)
				_px(ci, w + Vector2(-hw, y), hw * 2 + 1, 1, Color(F_ORANGE if i else F_YELLOW, 0.35 * a))
		_px(ci, p + Vector2(-2, -2), 5, 2, Color(0.23, 0.26, 0.32, a))           # the mount
		_px(ci, p + Vector2(-2, -6 + kick), 5, 4, Color(STEEL, a))                # the coil
		_px(ci, p + Vector2(-2, -5 + kick), 5, 1, Color(0.36, 0.4, 0.48, a))
		_px(ci, p + Vector2(-2, -3 + kick), 5, 1, Color(0.36, 0.4, 0.48, a))
		_px(ci, p + Vector2(-2, -6 + kick), 1, 4, Color(0.84, 0.89, 0.94, a))
		_px(ci, p + Vector2(-1, -7 + kick), 3, 1, Color(F_ORANGE, a) if on > 0.0 else Color(0.17, 0.19, 0.23, a))   # its nozzle

## The fire over everything: the smoke, the glow round the flames, the flames, the jets off the
## nozzles, the flash as each blast lights, the embers.
func _fire(ci: CanvasItem, g: Dictionary) -> void:
	var u := age()
	if u < 0.0 or u > FIRE_LIFE:
		return
	var fade := _fade() * (1.0 - clampf((u - 1.75) / 0.25, 0.0, 1.0))
	if fade <= 0.0:
		return
	for layer in 3:
		for k in 2:
			for b in BLASTS.size():
				if _fires(b, k):
					_column(ci, g, k, b, u, _flame_rise(g, k), layer, fade)
	for k in 2:
		var rise := _flame_rise(g, k)
		_jet(ci, g, k, u, rise, fade)
		for b in BLASTS.size():
			if _fires(b, k):
				_lightup(ci, g, k, u - float(BLASTS[b][0]), float(BLASTS[b][2]), fade)
		_embers(ci, g, k, u, rise, fade)

## Where burner `k`'s nozzle is.
static func _nozzle(g: Dictionary, k: int) -> Vector2:
	return (g.far if k == 0 else g.near) + Vector2(0, -FLAME_NOZZLE)

## Burner `k`'s puffs from blast `b`, one layer (0 smoke, 1 the glow round the flames, 2 the
## flames). Each rises fast and slows, swelling and swaying, white-hot to yellow to orange to red,
## the last of it smoke.
func _column(ci: CanvasItem, g: Dictionary, k: int, b: int, u: float, rise: float, layer: int, fade: float) -> void:
	var bl: Array = BLASTS[b]
	var t0 := float(bl[0])
	var dur := float(bl[1])
	var power := float(bl[2])
	var n := _puffs(b)
	var s := float(g.s)
	var base := _nozzle(g, k)
	var seed := 17 + b * 5          # (the same for both burners: identical columns)
	for i in n:
		var into := dur * float(i) / float(n)
		var a := u - t0 - into
		if a < 0.0:
			break
		# a kick as it lights, tailing off as it shuts
		var pw := power * (1.15 if into < 0.07 else 1.0) * lerpf(1.0, 0.6, clampf((into - (dur - 0.1)) / 0.1, 0.0, 1.0))
		var life := FLAME_LIFE * (0.75 + 0.4 * _n(i, seed + 1)) * (0.8 + 0.2 * pw)
		if a > life:
			continue
		var e := a / life
		# up the column nearly evenly (a little quicker off the nozzle), so it's a column, not a ball
		var h := rise * pw * (0.85 + 0.25 * _n(i, seed + 2)) * (0.7 * e + 0.3 * (1.0 - pow(1.0 - e, 3.0)))
		var sway := sin(into * 37.0 + a * 15.0 + float(i)) * (0.4 + 2.6 * e) + (_n(i, seed + 3) - 0.5) * 4.0 * e
		# both lean the same way, out over the pool
		var q := base + Vector2(sway * s + float(g.out) * h * 0.1, -h)
		var ce := clampf(e + (_n(i, seed + 4) - 0.5) * 0.12, 0.0, 1.0)
		var col := _flame_col(ce)
		var sz := maxi(1, roundi(lerpf(1.5, 5.5, pow(e, 0.8)) * s))
		match layer:
			0:
				if ce >= 0.86:                                              # the smoke, drawn under it all
					_blob(ci, q, sz, Color(F_SMOKE, 0.5 * (1.0 - ce) / 0.14 * fade))
			1:
				if ce >= 0.2 and ce < 0.86 and sz >= 3:                     # the glow round the flames
					_blob(ci, q, sz + 2, Color(F_ORANGE if ce < 0.7 else F_RED, 0.25 * fade))
			2:
				if ce < 0.86:
					_blob(ci, q, sz, Color(col, fade * (0.8 if ce >= 0.72 else 1.0)))
					if ce < 0.5 and sz >= 3 and i % 2 == 0:                 # its hot heart
						_px(ci, q - Vector2(0, 1), 1, 2, Color(F_WHITE, fade))

## A puff of fire `sz` px across at `c`: a square with its corners off.
static func _blob(ci: CanvasItem, c: Vector2, sz: int, col: Color) -> void:
	var o := c - Vector2(sz >> 1, sz >> 1)
	if sz <= 2:
		_px(ci, o, sz, sz, col)
		return
	_px(ci, o + Vector2(0, 1), sz, sz - 2, col)
	_px(ci, o + Vector2(1, 0), sz - 2, 1, col)
	_px(ci, o + Vector2(1, sz - 1), sz - 2, 1, col)

## The jet off burner `k`'s nozzle while it fires: a narrow blue flame turning white-hot, solid
## where the puffs are still too quick to fill it.
func _jet(ci: CanvasItem, g: Dictionary, k: int, u: float, rise: float, fade: float) -> void:
	var pw := _firing(k, u)
	if pw <= 0.0:
		return
	var base := _nozzle(g, k)
	var tall := roundi(rise * pw * 0.28)
	var flick := int(u * 30.0) % 2
	for y in tall:
		var e := float(y) / float(maxi(1, tall))
		var w := 1 if e < 0.2 else (2 if e < 0.6 else 3)
		var col := F_BLUE if e < 0.3 else (F_WHITE if e < 0.75 else F_YELLOW)
		var x := -float(w >> 1) + (float(flick) if e > 0.5 and y % 3 == 0 else 0.0)
		_px(ci, base + Vector2(x, -y - 1), w, 1, Color(col, fade))
	_px(ci, base + Vector2(-1, -1), 3, 1, Color(F_BLUE.lightened(0.3), fade))

## The whump as a blast lights, `b` s in: a white-gold flash off the nozzle, swelling and gone.
func _lightup(ci: CanvasItem, g: Dictionary, k: int, b: float, power: float, fade: float) -> void:
	if b < 0.0 or b > 0.1:
		return
	var e := b / 0.1
	var s := float(g.s)
	var c := _nozzle(g, k) + Vector2(0, -3)
	var r := roundi((3.0 + 7.0 * e) * s * power)
	_oval(ci, c, r, maxi(1, r * 3 / 4), Color(F_ORANGE, 0.55 * (1.0 - e) * fade), true)
	_oval(ci, c, maxi(1, r / 2), maxi(1, r * 3 / 8), Color(F_WHITE, 0.9 * (1.0 - e) * fade), true)

## The embers: sparks flung up out of the fire, slowing, drifting up and away, flickering out.
func _embers(ci: CanvasItem, g: Dictionary, k: int, u: float, rise: float, fade: float) -> void:
	var n := EMBER_N / (2 if calm else 1)
	var s := float(g.s)
	var base := _nozzle(g, k)
	for i in n:
		var b := i % BLASTS.size()
		if not _fires(b, k):
			b = 0
		var bl: Array = BLASTS[b]
		var te := float(bl[0]) + float(bl[1]) * _n(i, 81)
		var a := u - te
		var life := 0.55 + 0.45 * _n(i, 82)
		if a < 0.0 or a > life:
			continue
		var v0 := Vector2(((_n(i, 83) - 0.5) * 70.0 + float(g.out) * 14.0) * s, -(rise * 2.6 + rise * 1.6 * _n(i, 84)))
		var q := base + Vector2(0, -rise * 0.3) + _drag(v0, a, 2.4, -14.0 * s)
		if q.y < PoolView.HUD_H:
			continue
		if not calm and (int(a * 20.0) + i) % 4 == 0:
			continue                                                        # (the flicker)
		var e := a / life
		_px(ci, q, 1, 1, Color(F_YELLOW if e < 0.4 else (F_ORANGE if e < 0.75 else F_RED), fade))
