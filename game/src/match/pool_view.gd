class_name PoolView
extends RefCounted
## Camera + projection: pool metres to screen pixels in a tilted top-down view. The camera
## follows the play along the pool and across it, like the field in Retro Bowl.

const SX := 30.0        # px per metre along the pool
const SY := 15.0        # px per metre across it (squashed: we look in at an angle)
const SZ := 18.0        # px per metre of height
const HUD_H := 24.0     # the scoreboard strip at the top of the screen

var cam := Vector2(15.0, 2.0)   # world point at the top-left of the pool area
var width := 480.0
var height := 270.0
var shake := 0.0
## Defending: the pool is drawn the other way round, so they attack left, towards your goal,
## while the play itself still runs attacking x = 30 (see MatchFlow's defence).
var mirror := false
## PLAY_ZOOM is the normal close view. Each quarter's sprint opens on the whole venue and pushes
## back in to it by the whistle (MatchScreen's sprint wide look, through ArenaArt.reveal_view).
var zoom := PLAY_ZOOM
var zoom_to := PLAY_ZOOM

## THE ARENA VIEW: the game's own camera, pulled back from the original 1.0 so a match shows about
## 50% more world (1 / PLAY_ZOOM^2): the whole pool across, the stands and deck round it. It is
## allowed a little further past the pool's sides (FAR_REACH, NEAR_REACH) to bring more of the
## arena into the picture. The swimmers are drawn smaller to match (PoolArt.PLAYER_SCALE).
const PLAY_ZOOM := 0.82
const FAR_REACH := 4.6     # m past the far side (y 0) the camera may look: the stands and, with play
                           # up by the far wall, the arena over them (its boards, banners and lights)
const NEAR_REACH := 2.2    # m past the near side (y WIDTH): the near deck
const END_REACH := 2.3     # m past each goal line

## `cine`: the transform the whole world layer is drawn through (to_screen is the world layer's own
## coordinates); taps come back through it (to_world, unzoom). It is the screen's own push in
## (`push`: the tall-screen zoom, the 6 on 5's ManUpCam, a penalty's PenaltyFx) over the camera's
## zoom (zoom_xform), always the camera's zoom of this very moment, so it can never lag a frame.
var push := Transform2D.IDENTITY
var cine: Transform2D:
	get:
		return push * zoom_xform()
	set(value):
		push = value * zoom_xform().affine_inverse()

## THE ONE CAMERA (`scaled`, every gameplay screen): the whole world layer (the pool, the deck, the
## stands and the venue over them, the swimmers, the ball, the effects) is drawn at ONE fixed scale,
## PLAY_ZOOM's, and the camera's zoom is a single transform over all of it (zoom_xform, under the
## screen's push in in `cine`). Nothing in the arena is sized or scrolled on its own,
## so zooming in or out (the pregame reveal, the sprint's wide look, a goal's push in) can never
## slide one part of the venue against another: they all scale together about the same point.
## At the normal play zoom the transform is the identity, every pixel crisp.
## Off (`scaled` false: the menus' little pool views), the zoom scales the distances only, as it
## always did.
var scaled := false
## The swimmers' size in this view (PoolArt.PLAYER_SCALE; 1, the original design, for the big
## player portraits: PlayerArt).
var body_scale := PoolArt.PLAYER_SCALE

## A gameplay screen's camera (THE ONE CAMERA).
static func new_scaled() -> PoolView:
	var v := PoolView.new()
	v.scaled = true
	return v

const WIDE_MARGIN := 2.0   # m of deck shown past each goal line in the wide view

## THE TALL-SCREEN ZOOM (an iPad's 4:3, a resized iPad window): a screen taller than 16:9 would
## show a third more pool than a phone, all of it smaller. The world layer is drawn `base` times
## bigger instead, so it shows the same AREA of pool as a 16:9 phone (a little less along it, a
## little more across) at a closer, bigger look; the HUD, stick and buttons are drawn as ever.
## It's the first part of `cine`'s push (taps come back through it); `width`/`height` are the camera's
## screen in the world layer's own pixels (fit()).
var base := 1.0
const ZOOM_CAP := 1.2

static func screen_zoom(page: Vector2) -> float:
	if page.y <= 270.5:
		return 1.0
	# (at most ZOOM_CAP: a tall resized window keeps enough pool along its length to pass in)
	return minf(ZOOM_CAP, floorf(sqrt((page.y - HUD_H) / (270.0 - HUD_H)) * 100.0) / 100.0)

## Sizes the camera for a `page`-sized screen (its zoom: screen_zoom).
func fit(page: Vector2) -> void:
	base = screen_zoom(page)
	width = page.x / base
	height = HUD_H + (page.y - HUD_H) / base

## The zoom's transform: the world layer's pixels to the screen's, scaled about the top of the
## pool's part of the screen (the scoreboard strip stays where it is).
func base_xform() -> Transform2D:
	return Transform2D(0.0, Vector2(base, base), 0.0, Vector2(0.0, HUD_H * (1.0 - base)))

func _mx(x: float) -> float:
	return Geo.LENGTH - x if mirror else x

## The world layer's own drawing scale (THE ONE CAMERA): PLAY_ZOOM's when `scaled`, else the zoom.
func draw_zoom() -> float:
	return PLAY_ZOOM if scaled else zoom

## How much the camera's transform scales the world layer: 1 at the play zoom (always 1 unscaled).
func draw_k() -> float:
	return zoom / PLAY_ZOOM if scaled else 1.0

## The camera's zoom over the world layer: scaled about the screen's top-left corner (to_screen
## puts the scoreboard strip's line where it has to be, so the pool's top stays under it).
func zoom_xform() -> Transform2D:
	var k := draw_k()
	return Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO)

## The screen in the world layer's own pixels (what the arena has to fill): bigger than the screen
## when the camera's pulled back, smaller when it's pushed in.
func draw_size() -> Vector2:
	return Vector2(width, height) / draw_k()

func sx() -> float:
	return SX * draw_zoom()

func sy() -> float:
	return SY * draw_zoom()

func sz() -> float:
	return SZ * draw_zoom()

## Metres of pool on screen, along and across (the camera's real zoom, whatever it's drawn at).
func visible_size() -> Vector2:
	return Vector2(width / (SX * zoom), (height - HUD_H) / (SY * zoom))

## The whole pool, end to end (the sprint). Snaps there; wide(false) eases back in.
func wide(on: bool) -> void:
	zoom_to = width / ((Geo.LENGTH + WIDE_MARGIN * 2.0) * SX) if on else PLAY_ZOOM
	if on:
		zoom = zoom_to

## Centre the camera on `focus` (metres), clamped so we never look past the stands. A view
## wider than the pool (or taller) is centred on it.
func _want(focus: Vector2) -> Vector2:
	var vis := visible_size()
	return Vector2(
		_clamp_or_centre(_mx(focus.x) - vis.x * 0.5, -END_REACH, Geo.LENGTH + END_REACH - vis.x),
		_clamp_or_centre(focus.y - vis.y * 0.5, -FAR_REACH, Geo.WIDTH + NEAR_REACH - vis.y))

static func _clamp_or_centre(v: float, lo: float, hi: float) -> float:
	return clampf(v, lo, hi) if lo <= hi else (lo + hi) * 0.5

func follow(focus: Vector2, dt: float) -> void:
	var k := clampf(dt * 3.5, 0.0, 1.0)
	if zoom != zoom_to:
		zoom = lerpf(zoom, zoom_to, k)
		if absf(zoom - zoom_to) < 0.004:
			zoom = zoom_to
	cam = cam.lerp(_want(focus), k)
	shake = maxf(0.0, shake - dt * 8.0)

func snap_to(focus: Vector2) -> void:
	zoom = zoom_to
	cam = _want(focus)

## Where the camera should look during an attack: between the ball and the goal.
static func attack_focus(ball: Vector2) -> Vector2:
	return Vector2(lerpf(ball.x, 27.5, 0.45), lerpf(ball.y, Geo.GOAL_Y, 0.45))

## Your attack (you tap to pass): along the pool as attack_focus, but across it the whole attack,
## wing to wing, whenever it fits, so every man is on screen to be tapped, the far corner too.
## When it doesn't fit (a break, spread over the pool), the ball's side, but the ball always in view.
const FRAME_MARGIN := 1.4      # m kept clear above the top man (his head) and below the bottom one
func attack_frame(p: Play) -> Vector2:
	var b := p.ball.pos
	var f := attack_focus(b)
	var lo := b.y
	var hi := b.y
	for a in p.attackers:
		if not a.out:
			lo = minf(lo, a.pos.y)
			hi = maxf(hi, a.pos.y)
	var half := visible_size().y * 0.5 / (cine.get_scale().y / (base * draw_k())) - FRAME_MARGIN   # (pushed in: less fits; the tall-screen zoom and the camera's are in visible_size already)
	if hi - lo <= half * 2.0:
		f.y = (lo + hi) * 0.5
	return Vector2(f.x, clampf(f.y, b.y - half, b.y + half))

func to_screen(p: Vector2, z: float = 0.0) -> Vector2:
	var jitter := Vector2.ZERO
	if shake > 0.0 and not Game.reduce_motion():   # Reduce Motion: no screen jolts
		jitter = Vector2(sin(shake * 37.0), cos(shake * 23.0)) * shake * 1.5
	return Vector2(roundf((_mx(p.x) - cam.x) * sx()), roundf(pool_top() + (p.y - cam.y) * sy() - z * sz())) + jitter.round()

## The top of the pool's part of the screen in the world layer's pixels: HUD_H on screen once the
## camera's transform (zoom_xform) has scaled it.
func pool_top() -> float:
	return HUD_H / draw_k()

## A point on the actual screen (a tap) back into the world layer's coordinates.
func unzoom(s: Vector2) -> Vector2:
	return cine.affine_inverse() * s

func to_world(s: Vector2) -> Vector2:
	s = unzoom(s)
	return Vector2(_mx(s.x / sx() + cam.x), (s.y - pool_top()) / sy() + cam.y)
