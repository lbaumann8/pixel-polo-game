class_name PackFx
extends Control
## The pack opening's effects, drawn in code as whole-pixel rects and flat polygons (no textures,
## no shaders, no blur: cheap on the web build and crisp at any scale). Two of them run: BACK
## under the cards (the dim, a tier's tint, rays, rings, light from the pack, shadows) and FRONT
## over them (particles, the rising bubbles). Everything steps at FPS, like hand-drawn frames.
##   dim      0..1   the room darkens round the pack (a navy veil; never a flash)
##   tint     a colour washed over the dim (EPIC pink, LEGENDARY gold), `tint_k` 0..1
##   rays     sunbursts behind a card: {at, col, k (0..1 size), spin}
##   rings    expanding pixel rings: {at, col, r, r1, t, dur}
##   beam     light out of the torn pack: {at, w, h} (h grows)
##   shadows  solid drop shadows under cards and the pack (Rect2s, SHADOW blue like the buttons')
##   parts    particles: {p, v, col, life, t, g, size}

const FPS := 12.0
const VEIL := Color(0.01, 0.03, 0.12)

var front := false
var dim := 0.0
var tint := Color.TRANSPARENT
var tint_k := 0.0
var rays: Array = []
var rings: Array = []
var beam := {}
var shadows: Array = []
var parts: Array = []
var bubbles := false
var motion := true
var shake := Vector2.ZERO        # the EPIC / LEGENDARY jolt (PackOpening._nudge): everything drawn moves
var _clock := 0.0
var _bub: Array = []
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_rng.seed = 5150

func _process(delta: float) -> void:
	_clock += delta
	var alive: Array = []
	for pt in parts:
		pt.t += delta
		if pt.t < pt.life:
			pt.v += Vector2(0, float(pt.g)) * delta
			pt.p += pt.v * delta
			alive.append(pt)
	parts = alive
	var keep: Array = []
	for rg in rings:
		rg.t += delta
		if rg.t < rg.dur:
			keep.append(rg)
	rings = keep
	if bubbles and motion:
		if _bub.size() < 26 and _rng.randf() < delta * 10.0:
			var sz := get_viewport_rect().size
			_bub.append({"p": Vector2(_rng.randf_range(0, sz.x), sz.y + 2), "s": _rng.randf_range(10, 26), "w": _rng.randf() * TAU})
		var nb: Array = []
		for b in _bub:
			b.p.y -= b.s * delta
			if b.p.y > -4:
				nb.append(b)
		_bub = nb
	queue_redraw()

## A burst of `n` particles from `at`: `spread` radians round `dir`, speed `speed`, falling with `g`.
func burst(at: Vector2, n: int, cols: Array, speed: float = 70.0, dir: float = -PI / 2, spread: float = TAU, g: float = 90.0, life: float = 0.7) -> void:
	if not motion:
		return
	for i in n:
		var a := dir + _rng.randf_range(-spread / 2.0, spread / 2.0)
		var s := speed * _rng.randf_range(0.45, 1.0)
		parts.append({"p": at, "v": Vector2(cos(a), sin(a)) * s, "col": cols[i % cols.size()],
			"life": life * _rng.randf_range(0.6, 1.0), "t": 0.0, "g": g, "size": 1 + int(i % 3 == 0)})

func ring(at: Vector2, col: Color, r1: float, dur: float) -> void:
	if not motion:
		return
	rings.append({"at": at, "col": col, "r": 4.0, "r1": r1, "t": 0.0, "dur": dur})

func _draw() -> void:
	var sz := get_viewport_rect().size
	draw_set_transform(shake)
	if not front:
		if dim > 0.0:
			draw_rect(Rect2(Vector2.ZERO, sz), Color(VEIL, minf(0.94, 0.82 * dim)))
		if tint_k > 0.0 and tint.a > 0.0:
			draw_rect(Rect2(Vector2.ZERO, sz), Color(tint, 0.28 * tint_k))
		var step := float(int(_clock * FPS)) / FPS
		for r in rays:
			_rays(r, step)
		for rg in rings:
			_ring(rg)
		if not beam.is_empty() and float(beam.h) > 0.0:
			_beam()
		for s in shadows:
			draw_rect(s, UI.SHADOW)
	else:
		for b in _bub:
			var x := roundf(b.p.x + sin(_clock * 2.0 + b.w) * 2.0)
			draw_rect(Rect2(x, roundf(b.p.y), 1, 1), UI.WATER_SHINE)
		for pt in parts:
			var q: Vector2 = pt.p.round()
			draw_rect(Rect2(q, Vector2(pt.size, pt.size)), pt.col)

## A sunburst: 12 flat wedges in two of the tier's colours, turning in steps.
func _rays(r: Dictionary, step: float) -> void:
	var k := float(r.k)
	if k <= 0.0:
		return
	var at: Vector2 = r.at
	var reach := 120.0 * k
	var spin := step * float(r.get("spin", 0.35)) if motion else 0.0
	var n := 12
	for i in n:
		var a0 := spin + i * TAU / n
		var a1 := a0 + TAU / n * 0.45
		var col: Color = r.col if i % 2 == 0 else r.get("col2", r.col)
		draw_colored_polygon(PackedVector2Array([at, at + Vector2(cos(a0), sin(a0)) * reach, at + Vector2(cos(a1), sin(a1)) * reach]), col)

## A ring of single pixels, stepping outward and thinning.
func _ring(rg: Dictionary) -> void:
	var k := clampf(float(rg.t) / float(rg.dur), 0.0, 1.0)
	var r := lerpf(float(rg.r), float(rg.r1), 1.0 - pow(1.0 - k, 2.0))
	r = floorf(r / 2.0) * 2.0
	var at: Vector2 = rg.at
	var n := int(r * 1.6) + 12
	var skip := 1 + int(k * 3.0)   # (it breaks up as it fades: no alpha, fewer pixels)
	for i in n:
		if i % skip != 0:
			continue
		var a := i * TAU / n
		draw_rect(Rect2((at + Vector2(cos(a), sin(a)) * r).round(), Vector2(2, 2) if k < 0.5 else Vector2(1, 1)), rg.col)

## Light out of the open pack: 2-px shafts, white in the middle, gold, then the pool's light blue
## at the edges, each its own height (they flicker a step at a time), tops cut in stairs.
func _beam() -> void:
	var at: Vector2 = beam.at
	var w := float(beam.w)
	var h := float(beam.h)
	var f := int(_clock * FPS) if motion else 0
	var n := int(w / 2.0)
	for i in n:
		var u := absf((i + 0.5) / n * 2.0 - 1.0)          # 0 centre .. 1 edge
		var hh := h * (1.0 - 0.55 * u) * (0.82 + 0.18 * float((i * 7 + f * 3) % 5) / 4.0)
		hh = floorf(hh / 3.0) * 3.0
		var col := Color.WHITE if u < 0.3 else (UI.GOLD if u < 0.7 else UI.WATER_SHINE)
		draw_rect(Rect2(at.x - w / 2.0 + i * 2, at.y - hh, 2, hh), col)
	# motes rising in the light
	for k in 6:
		var y := fposmod(float(f * 2 + k * 11), maxf(h, 1.0))
		draw_rect(Rect2(at.x - w / 2.0 + float((k * 13) % int(maxf(w, 1.0))), at.y - y, 1, 1), Color.WHITE)
