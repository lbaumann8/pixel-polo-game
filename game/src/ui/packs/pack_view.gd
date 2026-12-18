class_name PackView
extends Control
## One recruit pack's wrapper on screen (art from tools/art/make_recruit_packs.py, 64 x 92 at 1x),
## in two pieces: the top strip (rows 0..TEAR_Y-1) and the body. `peel` (0..1) tears the strip
## off from the left, following a swipe: the torn part lifts and leans; at 1 the strip is free and
## `strip_off` flies it away. `glow` runs the shader library's rarity_glow sheen over the ELITE
## wrapper (its "animated highlights"); `lift` raises it (the store's selection).

const TEAR_Y := 14
const ARTS := {
	"rookie": preload("res://assets/packs/pack_rookie.png"),
	"pro": preload("res://assets/packs/pack_pro.png"),
	"elite": preload("res://assets/packs/pack_elite.png"),
}
const GLOW := preload("res://src/ui/packs/pack_sheen.gdshader")
const SIZE := Vector2(64, 92)

var art := "rookie"
var tex: Texture2D
var peel := 0.0:
	set(v):
		peel = clampf(v, 0.0, 1.0)
		queue_redraw()
var strip_off := Vector2.ZERO        # where the freed strip has flown to (offset)
var strip_turn := 0.0                # and its turn (radians)
var strip_gone := false
var open := false                    # the strip is off: the body only, its torn edge showing

func setup(art_key: String, sheen: bool = true) -> PackView:
	art = art_key
	tex = ARTS.get(art_key, ARTS.rookie)
	custom_minimum_size = SIZE
	size = SIZE
	pivot_offset = Vector2(SIZE.x / 2.0, SIZE.y)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if sheen and art_key == "elite":
		var m := ShaderMaterial.new()
		m.shader = GLOW
		m.set_shader_parameter("period", 2.8)
		material = m
	return self

func _draw() -> void:
	var w := int(SIZE.x)
	# the body
	draw_texture_rect_region(tex, Rect2(0, TEAR_Y, w, SIZE.y - TEAR_Y), Rect2(0, TEAR_Y, w, SIZE.y - TEAR_Y))
	if open:
		# the torn edge: a ragged line of the wrapper's back (light) along the top
		for x in range(1, w - 1):
			if (x * 7) % 5 < 2:
				draw_rect(Rect2(x, TEAR_Y - 1, 1, 1), UI.DECK)
		draw_rect(Rect2(2, TEAR_Y, w - 4, 1), UI.INK)
	if strip_gone:
		return
	# the strip: the attached part in place, the torn part lifted and leaning
	var cut := int(roundf(peel * w))
	if cut < w:
		draw_texture_rect_region(tex, Rect2(cut, 0, w - cut, TEAR_Y), Rect2(cut, 0, w - cut, TEAR_Y))
	if cut > 0:
		var lift := roundf(peel * 5.0)
		draw_set_transform(Vector2(cut, TEAR_Y) + strip_off, -0.12 * peel + strip_turn, Vector2.ONE)
		draw_texture_rect_region(tex, Rect2(-cut, -TEAR_Y - lift, cut, TEAR_Y), Rect2(0, 0, cut, TEAR_Y))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# the rip's ragged edge where it's still attached
		if cut < w:
			for y in range(2, TEAR_Y, 2):
				draw_rect(Rect2(cut, y, 1, 1), UI.DECK)

## The top strip's band in local coordinates (where a swipe starts).
func strip_rect() -> Rect2:
	return Rect2(-12, -10, SIZE.x + 24, TEAR_Y + 18)
