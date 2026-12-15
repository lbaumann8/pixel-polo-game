class_name WaterArt
extends RefCounted
## THE WATER: one renderer for every pool (PoolArt.draw_pool: the match, the POOL ARENA previews,
## the pregame intro, the title), in two passes either side of the pool-floor art (the coping,
## Level 3's logo: ArenaArt.draw_water). It is the original, clean pixel-art water:
##   draw_floor()   the base blue, the deep middle of the pool (one broad band of the darker blue)
##                  and the thin darker stripes of shading along it. All placed in pool metres, so
##                  they move and scale with the pool.
##   draw_surface() the small 1 px highlights drifting slowly along the pool, as they always did.
##                  Reduce Motion (`calm`) holds them still.
## Every venue (ArenaArt level `lv`, -1 a plain one) uses the same water; the venue's identity is its
## stands, colours and decor (ArenaArt).
## Pure art: nothing reads it.

const DEEP := Vector2(0.3, 0.7)            # the deep band, from / to across the pool (of its width)
const STRIPES := [2.5, 7.5, 12.5, 17.5]   # m across the pool: the darker stripes...
const STRIPE_PX := 3.0                    # ...this thick
const SHINES := 110           # the drifting highlights (the original count)

# ------------------------------------------------------------------ floor: the body of the water
## The water in `wr`: its base colour and the darker shading along it.
static func draw_floor(ci: CanvasItem, v: PoolView, wr: Rect2, pool: PoolDef, _lv: int = -1) -> void:
	ci.draw_rect(wr, pool.water)
	var y0 := v.to_screen(Vector2(0.0, Geo.WIDTH * DEEP.x)).y
	var y1 := v.to_screen(Vector2(0.0, Geo.WIDTH * DEEP.y)).y
	ci.draw_rect(Rect2(wr.position.x, y0, wr.size.x, y1 - y0), pool.water_deep)
	for yy in STRIPES:
		var a := v.to_screen(Vector2(-0.5, yy))
		var b := v.to_screen(Vector2(Geo.LENGTH + 0.5, yy))
		ci.draw_rect(Rect2(minf(a.x, b.x), a.y, absf(b.x - a.x), STRIPE_PX), pool.tile_line)

# ------------------------------------------------------------------ surface: the highlights
## On top of the floor art: the small highlights catching the light, drifting along the pool.
static func draw_surface(ci: CanvasItem, v: PoolView, t: float, size: Vector2, wr: Rect2, pool: PoolDef, _lv: int = -1, calm: bool = false) -> void:
	var vis := wr.intersection(Rect2(Vector2(-4, 0), size + Vector2(4, 0)))
	if vis.size.x <= 0.0 or vis.size.y <= 0.0:
		return
	var tt := 0.0 if calm else t
	for i in SHINES:
		var wx := fposmod(i * 7.31 + tt * (0.25 + (i % 5) * 0.05), 33.0) - 1.5
		var wy := fposmod(i * 3.77 + (0.0 if calm else sin(tt * 0.7 + i) * 0.3), Geo.WIDTH)
		var sp := v.to_screen(Vector2(wx, wy))
		if not vis.has_point(sp):
			continue
		ci.draw_rect(Rect2(sp.x, sp.y, 2 + i % 3, 1), pool.water_shine)
