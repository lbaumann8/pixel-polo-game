class_name RecruitCard
extends Control
## THE RECRUIT CARD (recruit packs): one recruit as a collectible retro
## trading card, 84 x 118 at 1x, drawn in code with the game's palette, fonts, portrait, star bar
## and attribute bars, so it shows exactly what the rest of the game shows of him and nothing new:
##   header    position, class (FR: he joins as a freshman)
##   portrait  his headshot (Portrait, CARD_ZOOM) on the pool, HIGH CEILING when his potential
##             is what lifts him (RecruitPacks.high_ceiling)
##   name      surname on the plate
##   stars     the game's one star bar: gold to CURRENT, hollow to POTENTIAL; NOW x.x POT y.y
##   attrs     his four attributes on the game's ten-tick bars (rating, room to his ceiling)
##   rating    his pack star rating as five small gold stars on the foot of the card
## ONE LOOK AT EVERY RATING: the same Pixel Polo blue frame, white light edge and deep navy inside,
## and the same gold for every star; no colour says what a card is worth (its stars do). Better
## cards get a little more on top, never a different card: THREE its foot stars twinkle in turn,
## FOUR a gold light runs round the frame and a fine gold inner line, FIVE two lights, rays in the
## window, a sheen and sparkles. Face down (the star upgrade) the back is the same at every star:
## the stars over it (StarUpgradeAnimator) carry the upgrade. All stepped (whole pixels, 12 fps),
## all off with Reduce motion. `glow` is a gold halo the reveals set (none to two pixels).
##
## `flip` (0 back .. 1 face) turns it over: the width steps down to the edge and back (PackOpening
## tweens it); `reveal` (0..1) brings the name, stars and attributes in one after another.

const SIZE := Vector2(84, 118)
const BACK := preload("res://assets/packs/card_back.png")
const FPS := 12.0
## The one frame, every rating: light edge, frame, shade (the game's palette).
const FRAME_HI := Color("ffffff")
const FRAME := Color("5cc8ff")       # UI.ACCENT
const FRAME_LO := Color("1d4ab8")    # UI.PANEL
const AMBER := Color("ffb13b")
## A small star on the card's foot, 5 x 5.
const MINI := ["..#..", ".###.", "#####", ".###.", ".#.#."]

var player: PoloPlayer
var team: PoloTeam
var stars := 1                       # the star rating the card shows (face down: so far; face up: his)
var glow := 0:                        # the stepped glow round the card, 0..5 pixels deep
	set(v):
		glow = clampi(v, 0, 6)
		queue_redraw()
var pulse := -1.0:                    # a band of light running down the card (0..1; < 0: none)
	set(v):
		pulse = v
		queue_redraw()
var bob := 0:                         # the float: whole pixels up or down, the drawing only
	set(v):
		if v != bob:
			bob = v
			queue_redraw()
var flip := 0.0:
	set(v):
		flip = clampf(v, 0.0, 1.0)
		_apply_flip()
		queue_redraw()
var reveal := 1.0:
	set(v):
		reveal = clampf(v, 0.0, 1.0)
		queue_redraw()
var lit := 0.0:                       # an outline pulse in the rating's colour (0..1), the reveals set it
	set(v):
		lit = clampf(v, 0.0, 1.0)
		queue_redraw()
var jolt := Vector2.ZERO:             # a jolt (StarUpgradeAnimator's impacts): the drawing only
	set(v):
		if v != jolt:
			jolt = v
			queue_redraw()
var animated := true                  # false: Reduce motion (no running light, rays, sheen, twinkles)
var _clock := 0.0
var _frame := -1

func setup(p: PoloPlayer, s: int, tm: PoloTeam = null) -> RecruitCard:
	player = p
	stars = s
	team = tm
	custom_minimum_size = SIZE
	size = SIZE
	pivot_offset = SIZE / 2.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	return self

func face_up() -> bool:
	return flip >= 0.5

func _process(delta: float) -> void:
	_clock += delta
	var f := int(_clock * FPS)
	if f != _frame and animated and ((stars >= 3 and face_up()) or glow > 0):
		_frame = f
		queue_redraw()

## The flip: the card's width in whole steps (an eighth at a time), so it turns like a hand-drawn
## card, never a smooth squash.
func _apply_flip() -> void:
	var k := absf(cos(flip * PI))
	scale.x = maxf(1.0 / 8.0, roundf(k * 8.0) / 8.0)

func _draw() -> void:
	draw_set_transform(Vector2(0, bob) + jolt)
	_halo()
	if not face_up():
		_draw_back()
	else:
		_draw_face()
	if pulse >= 0.0 and pulse <= 1.0:
		_pulse_band()

## The glow round the card: `glow` rings of whole pixels in gold, the outer ones dithered (no
## alpha), the outermost flickering a step at a time.
func _halo() -> void:
	if glow <= 0:
		return
	var w := SIZE.x
	var h := SIZE.y
	var f := int(_clock * FPS / 2.0) if animated else 0
	for d in range(1, glow + 1):
		var col := UI.GOLD if d == 1 else (AMBER if d == 2 else UI.BRONZE)
		if d >= 3:
			var on := (d + f) % 2
			for x in range(-d, int(w) + d):
				if (x + on) % 2 == 0:
					draw_rect(Rect2(x, -d, 1, 1), col)
					draw_rect(Rect2(x, h + d - 1, 1, 1), col)
			for y in range(-d, int(h) + d):
				if (y + on) % 2 == 0:
					draw_rect(Rect2(-d, y, 1, 1), col)
					draw_rect(Rect2(w + d - 1, y, 1, 1), col)
		else:
			draw_rect(Rect2(-d, -d, w + d * 2, h + d * 2), col, false, 1.0)

## Face down: the pack's card back in its frame, the same at every star (the stars over it
## carry the upgrade).
func _draw_back() -> void:
	draw_texture(BACK, Vector2.ZERO)
	var w := SIZE.x
	var h := SIZE.y
	draw_rect(Rect2(0.5, 0.5, w - 1, h - 1), UI.INK, false, 1.0)
	draw_rect(Rect2(1.5, 1.5, w - 3, h - 3), FRAME, false, 1.0)
	draw_rect(Rect2(2.5, 2.5, w - 5, h - 5), FRAME_LO, false, 1.0)

## The tap's pulse: a light band running down the card, 3 pixels of pool light, white core.
func _pulse_band() -> void:
	var y := roundf(pulse * (SIZE.y + 6)) - 3
	draw_rect(Rect2(2, y, SIZE.x - 4, 3), UI.WATER_SHINE)
	draw_rect(Rect2(2, y + 1, SIZE.x - 4, 1), Color.WHITE)

# ------------------------------------------------------------------ the face
func _draw_face() -> void:
	var rank := stars - 1
	var mid := FRAME
	var hi := FRAME_HI
	var lo := FRAME_LO
	var w := int(SIZE.x)
	var h := int(SIZE.y)
	# frame: INK, the blue frame two deep with its white light edge (top and left), the shade inside;
	# the pulse brightens it
	draw_rect(Rect2(0, 0, w, h), UI.INK)
	draw_rect(Rect2(1, 1, w - 2, h - 2), hi if lit > 0.5 else mid)
	draw_rect(Rect2(1, 1, w - 2, 1), hi)
	draw_rect(Rect2(1, 1, 1, h - 2), hi)
	draw_rect(Rect2(3, 3, w - 6, h - 6), lo)
	draw_rect(Rect2(4, 4, w - 8, h - 8), Deck.NAVY)
	if rank >= 3:
		draw_rect(Rect2(5, 5, w - 10, h - 10), UI.GOLD, false)   # a fine gold inner line
	# header: position and class on INK
	var pos := player.pos_text()
	var pw := _tw(pos, "caps")
	draw_rect(Rect2(6, 6, pw + _tw("FR", "body") + 9, 9), UI.INK)
	Deck.text(self, 8, 10.5, pos, 8, UI.GOLD, "caps")
	Deck.text(self, 8 + pw + 4, 10.5, "FR", 8, UI.DIM, "body")
	# the portrait on the pool (rays behind him on a LEGENDARY)
	var win := Rect2(7, 17, w - 14, 42)
	draw_rect(win, UI.WATER_DEEP)
	for y in range(int(win.position.y), int(win.end.y)):
		if (y - int(win.position.y)) % 4 == 0:
			draw_rect(Rect2(win.position.x, y, win.size.x, 1), UI.WATER)
	if rank >= 4:
		draw_texture(_rays_tex(Vector2i(win.size), int(_clock * FPS) if animated else 0), win.position)
	if player != null:
		var cols := [Color("f2f2e9"), UI.GOLD]
		if team != null:
			cols = Portrait.colors_ours(player, team)
		var tex := Portrait.texture_zoomed(player, cols[0], cols[1], Portrait.CARD_ZOOM)
		draw_texture(tex, Vector2(win.position.x + floorf((win.size.x - tex.get_width()) / 2.0), win.end.y - tex.get_height()))
	draw_rect(win, UI.INK, false)
	if player != null and RecruitPacks.high_ceiling(player):
		var tw := _tw("HIGH CEILING", "body") + 4
		var tag := Rect2(win.end.x - tw - 1, win.end.y - 9, tw, 8)
		draw_rect(tag, UI.INK)
		Deck.text(self, tag.position.x + 2, tag.position.y + 4, "HIGH CEILING", 8, UI.GOOD, "body")
	# name, stars, attributes: they come in one after another as `reveal` runs
	if reveal > 0.05:
		draw_rect(Rect2(6, 60, w - 12, 10), UI.PLATE)
		draw_rect(Rect2(6, 69, w - 12, 1), UI.PLATE_D)
		Deck.text(self, 6, 64.5, player.last.to_upper(), 8, UI.TEXT, "caps", 1, w - 12)
	if reveal > 0.3:
		var bw := Deck.star_bar_w()
		Deck.star_bar(self, floorf((w - bw) / 2.0), 72, player.stars, player.pot_stars)
		Deck.text(self, 7, 85, "NOW " + PlayerForm.star_text(player.stars), 8, UI.GOLD, "body")
		Deck.text(self, 6, 85, "POT " + PlayerForm.star_text(player.pot_stars), 8, UI.DIM, "body", 2, w - 13)
	if reveal > 0.55:
		var keys := Attributes.keys_for(player)
		var shown := int(clampf((reveal - 0.55) / 0.45, 0.0, 1.0) * 4.0 + 0.999)
		for i in mini(shown, keys.size()):
			var k: String = keys[i]
			var cx := 6 + (i % 2) * 36
			var cy := 90 + (i / 2) * 7
			Deck.text(self, cx + 1, cy + 2.5, String(k).to_upper(), 8, UI.DIM, "body")
			Deck.attr_bar(self, Rect2(cx + 15, cy, 21, 5), Attributes.value(player, k) / 10.0, Attributes.ceiling(player, k) / 10.0)
	# the rating: five small stars on the foot, gold to his rating (the same gold at every rating)
	var band := Rect2(5, h - 14, w - 10, 9)
	draw_rect(band, UI.INK)
	var f := int(_clock * FPS) if animated else -1
	var sx := floorf(band.get_center().x - (5 * 5 + 4 * 2) / 2.0)
	for i in PackData.MAX_STARS:
		var on := i < stars
		var tw := on and rank >= 2 and f >= 0 and (f / 2) % 14 == i   # THREE up: a twinkle runs along
		_mini_star(Vector2(sx + i * 7, band.position.y + 2), UI.GOLD if on else UI.PLATE, tw)
	# moving gold light on the best cards
	if animated:
		if rank >= 3:
			_runner(f, UI.GOLD, 0)
		if rank >= 4:
			_runner(f, UI.GOLD, 1)
			_sheen(f)
			_twinkle(f)
	if lit > 0.5:
		draw_rect(Rect2(-1, -1, w + 2, h + 2), hi, false)   # (the pulse: a solid outline, never half-transparent)

## A small star on the card's foot (gold, or the plate's grey for one he hasn't got); `shine`
## turns its body white for a frame (the twinkle).
func _mini_star(at: Vector2, col: Color, shine: bool) -> void:
	for y in MINI.size():
		var row: String = MINI[y]
		for x in row.length():
			if row[x] == "#":
				draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), Color.WHITE if shine else col)
	if col == UI.GOLD and not shine:
		draw_rect(Rect2(at + Vector2(2, 0), Vector2.ONE), Color.WHITE)

## A light running round the frame (12 steps a second), `n` = which of two (opposite sides).
func _runner(f: int, c: Color, n: int) -> void:
	var w := int(SIZE.x) - 2
	var h := int(SIZE.y) - 2
	var per := 2 * (w + h)
	for k in 6:
		var p := ((f * 3 + k + n * per / 2) % per + per) % per
		var at := Vector2.ZERO
		if p < w:
			at = Vector2(1 + p, 1)
		elif p < w + h:
			at = Vector2(w, 1 + p - w)
		elif p < 2 * w + h:
			at = Vector2(w - (p - w - h), h)
		else:
			at = Vector2(1, h - (p - 2 * w - h))
		draw_rect(Rect2(at, Vector2(2, 2)), c if k >= 4 else AMBER)

## Light rays turning slowly behind the portrait: wedges of the pool's lighter blues, made once
## per step as textures (RAY_STEPS of them) and cached, so a frame draws one texture.
const RAY_STEPS := 24
static var _ray_cache := {}

static func _rays_tex(sz: Vector2i, f: int) -> Texture2D:
	var k := "%d:%d:%d" % [sz.x, sz.y, f % RAY_STEPS]
	if _ray_cache.has(k):
		return _ray_cache[k]
	var img := Image.create(sz.x, sz.y, false, Image.FORMAT_RGBA8)
	var c := Vector2(sz.x / 2.0, sz.y - 14.0)
	var phase := float(f % RAY_STEPS) / RAY_STEPS
	for y in sz.y:
		for x in sz.x:
			var d := Vector2(x, y) - c
			var a := fposmod(atan2(d.y, d.x) / TAU * 10.0 + phase, 1.0)
			if a < 0.32:
				img.set_pixel(x, y, UI.WATER_LIGHT if d.length() > 18.0 else UI.WATER_SHINE)
	var tex := ImageTexture.create_from_image(img)
	_ray_cache[k] = tex
	return tex

func _tw(t: String, font: String) -> int:
	return int(ceilf(Deck.font_of(font).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x))

## A diagonal sheen sweeping over the frame (frame pixels only, never the portrait or text).
func _sheen(f: int) -> void:
	var w := int(SIZE.x)
	var h := int(SIZE.y)
	var t := (f * 4) % (w + h + 60) - 30
	for y in h:
		var x := t - y
		for dx in 2:
			var px := x + dx
			if px < 0 or px >= w:
				continue
			if px <= 2 or px >= w - 3 or y <= 2 or y >= h - 3:
				draw_rect(Rect2(px, y, 1, 1), Color.WHITE)

## A few gold twinkles round the card's edge.
func _twinkle(f: int) -> void:
	var spots := [Vector2(3, 20), Vector2(SIZE.x - 4, 40), Vector2(12, SIZE.y - 4), Vector2(SIZE.x - 20, 3), Vector2(3, 80)]
	for i in spots.size():
		var phase := (f + i * 5) % 18
		if phase < 4:
			var p: Vector2 = spots[i]
			draw_rect(Rect2(p, Vector2(1, 1)), Color.WHITE)
			if phase in [1, 2]:
				draw_rect(Rect2(p + Vector2(-1, 0), Vector2(3, 1)), UI.GOLD)
				draw_rect(Rect2(p + Vector2(0, -1), Vector2(1, 3)), UI.GOLD)
				draw_rect(Rect2(p, Vector2(1, 1)), Color.WHITE)
