class_name ArenaArt
extends RefCounted
## THE POOL ARENA UPGRADES: the home pool's venue (PoolArt.draw_pool's hooks). Each level is a
## different building, not the same one with more decorations, and each is drawn in three layers:
##   BACKGROUND    above the bleachers (draw_roof): the sky or the building's walls, the roof, the
##                 scoreboard, the lights, the banners
##   MIDDLE        the bleachers themselves (draw_bleachers, under the fans; draw_stand_front, the
##                 rail in front of them), the far wall between them and the pool
##   FOREGROUND    the deck round the pool (draw_deck): its surface, borders, gutters and grates,
##                 the building past the gameplay camera's reach; the coping (draw_water)
## The levels:
##   Level 0 CLASSIC POOL        an outdoor high school pool: open sky, a tree line, a chain-link
##                               fence, small aluminium bleachers, concrete decking, white coping
##                               tiles, a small scoreboard on posts. Nothing else.
##   Level 1 TEAM POOL           an indoor collegiate natatorium: a block wall with clerestory
##                               windows, white roof joists and clean lights, wooden gym bleachers,
##                               team banners on the wall, a digital scoreboard, a blue-and-white
##                               tiled deck, a padded far wall in the team's colours
##   Level 2 COMPETITION ARENA   a big tournament facility: a tall ceiling of steel trusses and light
##                               rigs, concrete columns, an upper concourse, team flags, tournament
##                               banners, a large electronic scoreboard, sectioned bleachers with
##                               seats, stairways and handrails, a dark blue deck border
##   Level 3 CHAMPIONSHIP ARENA  the national championship venue: a vaulted roof and light rig, a
##                               centre-hung scoreboard, the program's championship banners, lit
##                               suites, LED ribbons, premium seating with gold rails and lit
##                               steps, a polished dark deck with gold trim, and the ONLY pool-floor
##                               logo (the program's, at midfield, through the water)
## Everything past the gameplay camera's reach (the end walls, the near facade, the concourse
## outside them, the roof) is the EXPANDED ARENA: only the pregame reveal, the sprint's wide look and
## the shop's FULL ARENA view see it (reveal_view); the pool, its edges and everything the game
## plays with are exactly the size they were.
## Pure art, drawn under the swimmers, the ball, the goals and the HUD; never read by the play, the
## AI or the camera. CROWD ATMOSPHERE (CrowdArt) is separate: who's in the bleachers, how many and
## how they cheer are its alone. The arena draws the bleachers' structure behind the fans and never
## covers one: the seats are the same seats at every level.
## Only the player's home pool has it (for_match): away games and neutral sites are drawn as ever.
## Everything a frame needs is worked out once in style(), so a frame is rects, a few short strings,
## a few cached pattern tiles and cached logo textures.
## KEPT SIMPLE: each level's prestige comes from its architecture, the size of its crowd, its colours
## and its presentation (the boards, the banners), never from fine detail. Flat colour over texture,
## few small decorations, no light cones, chases or shafts; the pool and the players read first.

const TOP := 3
const NAMES := ["CLASSIC POOL", "TEAM POOL", "COMPETITION ARENA", "CHAMPIONSHIP ARENA"]
const GOLD := Color("ffd83d")
const SILVER := Color("c9d3dd")
const NAVY := Color("0b1d5c")
const WHITE := Color("f2f2e9")
const STEEL := Color("3a4058")
const LED_BG := Color("070b18")
const LED_EDGE := Color("2a3350")
const LIGHT := Color("fff6d6")
const AMBER := Color("ffb02e")
const SCORE_RED := Color("ff4a3a")
const MAX_BANNERS := 4          # title banners in the rafters (one a kind of title: NCSA, each conference)
const MAX_YEARS := 3            # years listed on a banner ('27 '29 '31), then +n
const LOGO_M := 3.0             # the floor logo's room on the pool floor, m (the biggest artwork that fits:
const LOGO_PX := 60             # never past LOGO_PX, so 60 px in the game's own view, 2 m)
## Two fictional sponsors (no real brands) on Level 2's far wall: the in-game PIXEL POLO and one more.
const SPONSORS := [["PIXEL POLO", "ffd83d", "0b1d5c"], ["DEEP END BANK", "0b1d5c", "f2f2e9"]]
## Level 2's team flags: made-up colour pairs (no real school's), the home team's every fourth flag.
const FLAG_PAIRS := [["c8102e", "f2f2e9"], ["1d4ed8", "ffd83d"], ["0b7a3b", "f2f2e9"], ["5b2a86", "ffd83d"],
	["f97316", "1f2937"], ["0f172a", "c9d3dd"], ["0e7490", "f2f2e9"], ["7a2433", "f0c93a"]]
const AISLE_COLS := 16          # Levels 2-3: a stairway every this many seat columns (PoolArt's 7 px seats)
const SEAT_PX := 7.0            # (PoolArt._stands' seat pitch)
## The expanded arena, in pool metres: past the gameplay camera's reach (PoolView._want, its *_REACH: x -2.3 ..
## 32.3, y -4.6 to 22.2), so a match's own camera never shows it.
const END_WALL := 3.6           # the end walls stand this far past each end of the pool (x -3.6, 33.6)
const WALL_M := 0.5             # their thickness
const NEAR_WALL := 23.0         # the near facade's foot (y)
const FACADE_M := [0.0, 0.5, 0.9, 1.3]   # its height by level (Level 0: a fence, FENCE_M)
const FENCE_M := 1.2            # Level 0's chain-link fence, m tall
const ENTRY_M := 1.3            # half the tunnel entries' width, either side of the goal line
## The wide shot (the pregame reveal's start, the shop's FULL ARENA): REVEAL_SPAN metres of arena
## across the screen, centred on the pool, the near facade and a strip of concourse along the bottom.
const REVEAL_SPAN := 40.0
const REVEAL_NEAR := 25.6

## Each level's materials: the deck, its joints, the coping round the water (outer, middle, the wet
## lip), the bleachers (risers, treads, benches) and the rail in front of them.
const LOOK := [
	{"deck": "cfcbc1", "joint": "b3aea2", "coping": ["f4f4ee", "dedfd8", "8d98a6"],
		"riser": "27303c", "tread": "8e98a5", "tread_face": "5f6977", "bench": "e1e5ea", "bench_face": "a7b0bb",
		"rail": "c9ced6", "edge": "a39e91"},
	{"deck": "eef0f2", "joint": "cfd6de", "coping": ["f6f6f0", "2c6bd1", "1c3f86"],
		"riser": "1c2d57", "tread": "142244", "tread_face": "142244", "bench": "d9a866", "bench_face": "b98545",
		"rail": "f2f2e9", "edge": ""},
	{"deck": "c6ccd5", "joint": "a8b0bc", "coping": ["f2f2e9", "17306b", "0c1d48"],
		"riser": "182036", "tread": "2c3756", "tread_face": "2c3756", "bench": "", "bench_face": "",
		"rail": "d3dae4", "edge": "24365f"},
	{"deck": "1f2947", "joint": "161e38", "coping": ["ffd83d", "f2f2e9", "0b1d5c"],
		"riser": "10162c", "tread": "262f50", "tread_face": "262f50", "bench": "", "bench_face": "",
		"rail": "ffd83d", "edge": "101a3c"},
]

static func look(a: Dictionary) -> Dictionary:
	return LOOK[clampi(int(a.get("lv", 0)), 0, TOP)]

static func _c(a: Dictionary, key: String) -> Color:
	return Color(String(look(a)[key]))

# ------------------------------------------------------------------ what's shown
## The arena at level `lv` (0 .. TOP) for `home`'s pool: {} without a team (nothing drawn: the
## plain venue). `titles`: titles_for()'s banners (Level 3 shows them). `calm`: Reduce Motion.
static func style(lv: int, home: PoloTeam, titles: Array = [], calm := false) -> Dictionary:
	if home == null:
		return {}
	lv = clampi(lv, 0, TOP)
	var main := home.c1
	var trim := home.c2
	if contrast(main, trim) < 0.18:   # (two colours too alike to tell apart: a neutral trim)
		trim = NAVY if lum(main) > 0.5 else WHITE
	var ink := trim if contrast(main, trim) >= 0.3 else (NAVY if lum(main) > 0.5 else WHITE)
	var deck := Color(String(LOOK[lv].deck))
	var band := main if contrast(main, deck) >= 0.12 else (main.darkened(0.4) if lum(deck) > 0.5 else main.lightened(0.3))
	var mascot := String(home.mascot).strip_edges()
	if mascot == "":
		mascot = Colleges.short_name(home)
	var conf := Colleges.conf_abbr(String(home.conf)) if String(home.conf) != "" else ""
	return {"lv": lv, "home": home, "main": main, "trim": trim, "ink": ink, "band": band,
		"deep": main.darkened(0.45) if lum(main) > 0.25 else main.lightened(0.08),
		"glow": main.lightened(0.35) if lum(main) < 0.55 else main,   # (LED light: the colour, lit up)
		"seat": _seat_colour(lv, main),
		"name": Colleges.display_name(home.name).to_upper(), "mascot": mascot.to_upper(), "conf": conf.to_upper(),
		"short": Colleges.short_name(home).to_upper(), "titles": titles.slice(0, MAX_BANNERS), "calm": calm}

## Levels 2-3's seats: the team's colour, kept off the risers' own darkness.
static func _seat_colour(lv: int, main: Color) -> Color:
	if lv < 2:
		return Color(0, 0, 0, 0)
	var s := main.darkened(0.2) if lv == 2 else main.darkened(0.42)
	if lum(s) < 0.12:
		s = s.lightened(0.25)
	return s

## The arena a match is played in: the equipped level, only when the player's own side is the home
## team and the game isn't at a neutral site; the opponent's pool and neutral venues are drawn as
## they always are ({}). Level 3's banners come from the career's records of `home`'s titles.
static func for_match(worn_level: int, home: PoloTeam, player_home: bool, neutral: bool, c: Career = null, calm := false) -> Dictionary:
	if not player_home or neutral or home == null:
		return {}
	var titles: Array = titles_for(c, home.id) if c != null else []
	return style(worn_level, home, titles, calm)

## The level a match shows: the equipped one, 0 .. TOP.
static func level_for(worn_level: int) -> int:
	return clampi(worn_level, 0, TOP)

## The level's outdoors (Level 0): sky, not a roof.
static func outdoor(a: Dictionary) -> bool:
	return not a.is_empty() and int(a.lv) == 0

## The pool-floor logo: the CHAMPIONSHIP ARENA's alone.
static func floor_logo(a: Dictionary) -> bool:
	return not a.is_empty() and int(a.lv) >= 3

## The banners a program's titles earn, from what the league actually recorded (TeamHonours: the
## dynasty's seasons and the history before it; nothing invented): one banner for its NCSA
## Championships and one for each conference it's won, each with its years, most titles first.
## [] for a school that's won nothing (Level 3 hangs team banners instead).
static func titles_for(c: Career, team_id: String) -> Array:
	if c == null or team_id == "":
		return []
	var groups := {}
	var order: Array = []
	for e: Dictionary in TeamHonours.of(c, team_id):
		var key := String(e.key)
		if not groups.has(key):
			groups[key] = {"nat": String(e.cat) == "ncsa_champ", "label": "NCSA" if String(e.cat) == "ncsa_champ" else String(e.conf), "years": []}
			order.append(key)
		if not (groups[key].years as Array).has(int(e.year)):
			(groups[key].years as Array).append(int(e.year))
	var out: Array = []
	for k in order:
		var g: Dictionary = groups[k]
		(g.years as Array).sort()
		out.append(g)
	out.sort_custom(func(a, b):
		if bool(a.nat) != bool(b.nat):
			return bool(a.nat)
		return (a.years as Array).size() > (b.years as Array).size())
	return out.slice(0, MAX_BANNERS)

## A banner's years, the latest MAX_YEARS as '27 '29 '31 and +n for the rest.
static func years_text(years: Array) -> String:
	var last := years.slice(maxi(0, years.size() - MAX_YEARS))
	var parts: Array = last.map(func(y): return "'%02d" % (int(y) % 100))
	var more := years.size() - last.size()
	return " ".join(parts) + (" +%d" % more if more > 0 else "")

static func lum(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b

static func contrast(a: Color, b: Color) -> float:
	return absf(lum(a) - lum(b))

# ------------------------------------------------------------------ the wide shot
## The zoom that fits the whole arena across a `width`-px view.
static func wide_zoom(width: float) -> float:
	return width / (REVEAL_SPAN * PoolView.SX)

static func _vis(width: float, height: float, zoom: float) -> Vector2:
	return Vector2(width / (PoolView.SX * zoom), (height - PoolView.HUD_H) / (PoolView.SY * zoom))

## The wide shot's camera: the arena centred, the near facade along the bottom, the stands and the
## roof filling the top.
static func wide_cam(width: float, height: float) -> Vector2:
	var vis := _vis(width, height, wide_zoom(width))
	return Vector2(Geo.HALF - vis.x * 0.5, REVEAL_NEAR - vis.y)

## Sets `v` (its width and height already the screen's) `k` of the way from the wide shot (0) to the
## game's own camera (`end_cam`, `end_zoom`; 1, exactly). The zoom eases in geometrically (an even
## push in, no rush at the end) while the middle of the screen glides from the arena's centre to the
## game's.
static func reveal_view(v: PoolView, k: float, end_cam: Vector2, end_zoom: float) -> void:
	if k >= 1.0:
		v.zoom = end_zoom
		v.zoom_to = end_zoom
		v.cam = end_cam
		return
	var z0 := wide_zoom(v.width)
	var z := exp(lerpf(log(z0), log(end_zoom), clampf(k, 0.0, 1.0)))
	var mid0 := wide_cam(v.width, v.height) + _vis(v.width, v.height, z0) * 0.5
	var mid1 := end_cam + _vis(v.width, v.height, end_zoom) * 0.5
	v.zoom = z
	v.zoom_to = z
	v.cam = mid0.lerp(mid1, k) - _vis(v.width, v.height, z) * 0.5

# ------------------------------------------------------------------ geometry
## The water's rect on screen (PoolArt.draw_pool's).
static func water_rect(v: PoolView) -> Rect2:
	return PoolArt.water_rect(v)

## A world rect (pool metres) on screen.
static func _wrect(v: PoolView, x0: float, y0: float, x1: float, y1: float) -> Rect2:
	var a := v.to_screen(Vector2(x0, y0))
	var b := v.to_screen(Vector2(x1, y1))
	return Rect2(a, b - a).abs()

## The deck border's width round the pool, px: [along the sides (y), at the ends (x)].
static func border_px(v: PoolView, a: Dictionary) -> Vector2:
	if int(a.lv) <= 0:
		return Vector2.ZERO
	var m := 0.45 if int(a.lv) == 1 else 0.55
	return Vector2(maxf(2.0, roundf(m * v.sy())), maxf(2.0, roundf(m * v.sx())))

## (kept for older callers) the team stripe's width, px.
static func band_w(a: Dictionary) -> int:
	return 2 if int(a.lv) <= 1 else 4

static func _ring(ci: CanvasItem, r: Rect2, w: float, col: Color, far := true) -> void:
	if far:
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x, w)), col)
	ci.draw_rect(Rect2(r.position.x, r.end.y - w, r.size.x, w), col)
	ci.draw_rect(Rect2(r.position.x, r.position.y, w, r.size.y), col)
	ci.draw_rect(Rect2(r.end.x - w, r.position.y, w, r.size.y), col)

## A ring `wy` px thick along the sides and `wx` px at the ends, just outside `r` (the far side
## `far_w` px: the far wall leaves little room there).
static func _band(ci: CanvasItem, r: Rect2, wy: float, wx: float, col: Color, far_w := -1.0) -> Rect2:
	var o := Rect2(r.position - Vector2(wx, wy if far_w < 0.0 else far_w), r.size + Vector2(wx * 2.0, wy + (wy if far_w < 0.0 else far_w)))
	var fw := wy if far_w < 0.0 else far_w
	if fw > 0.0:
		ci.draw_rect(Rect2(o.position.x, o.position.y, o.size.x, fw), col)
	ci.draw_rect(Rect2(o.position.x, r.end.y, o.size.x, wy), col)
	ci.draw_rect(Rect2(o.position.x, r.position.y, wx, r.size.y), col)
	ci.draw_rect(Rect2(r.end.x, r.position.y, wx, r.size.y), col)
	return o

## The clock the art runs on: frozen with Reduce Motion.
static func _clock(a: Dictionary, t: float) -> float:
	return 0.0 if bool(a.get("calm", false)) else t

## The school's name as wide as `w` allows: in full, its short name, else the mascot.
static func _fit_name(a: Dictionary, w: float, size := 8, font := "caps") -> String:
	for n in [String(a.name), String(a.short), String(a.mascot)]:
		if Deck.text_w(n, size, font) <= w:
			return n
	return String(a.mascot)

## A fixed draw 0..999 from two ints (seeded art: the same every frame).
static func _h(a: int, b: int) -> int:
	var x := (a * 73856093) ^ (b * 19349663)
	x = (x ^ (x >> 13)) * 1274126177
	x = x ^ (x >> 16)
	return (x & 0x7fffffff) % 1000

## Midfield on screen in the background layers (they scroll with the stands: PoolArt._stands).
static func _mid(v: PoolView, scroll: float) -> float:
	return roundf(Geo.HALF * v.sx() - scroll)

# ------------------------------------------------------------------ pattern tiles
## Little repeating tiles (white on clear, tinted when drawn): built once, drawn tiled.
static var _tiles_cache := {}

static func _pattern(id: String) -> Texture2D:
	if _tiles_cache.has(id):
		return _tiles_cache[id]
	var img: Image
	match id:
		"chain":   # chain-link: a diamond mesh, 4 px
			img = Image.create(4, 4, false, Image.FORMAT_RGBA8)
			for y in 4:
				for x in 4:
					if (x + y) % 4 == 0 or posmod(x - y, 4) == 0:
						img.set_pixel(x, y, Color.WHITE)
		"tile":    # square wall tiles, 6 px, their grout lines
			img = Image.create(6, 6, false, Image.FORMAT_RGBA8)
			for k in 6:
				img.set_pixel(k, 0, Color.WHITE)
				img.set_pixel(0, k, Color.WHITE)
		"block":   # painted concrete block: 8 x 4 blocks, staggered
			img = Image.create(8, 8, false, Image.FORMAT_RGBA8)
			for x in 8:
				img.set_pixel(x, 0, Color.WHITE)
				img.set_pixel(x, 4, Color.WHITE)
			for y in range(1, 4):
				img.set_pixel(0, y, Color.WHITE)
				img.set_pixel(4, y + 4, Color.WHITE)
		_:
			img = Image.create(1, 1, false, Image.FORMAT_RGBA8)
	var tex := ImageTexture.create_from_image(img)
	_tiles_cache[id] = tex
	return tex

## THE UPPER TIER (Levels 2-3): a far bank of seating up in the background, its fans tiny (a pixel
## head, a 2 x 2 shirt: 3 px apart, rows 4 px), built once into a tile per venue and team and drawn
## along the arena in strips, each strip shifting a pixel now and then (a big crowd, never still).
const UPPER_W := 96

static func _upper_tex(a: Dictionary, rows_n: int) -> Texture2D:
	var lv := int(a.lv)
	var key := "upper_%d_%d_%s_%s" % [lv, rows_n, (a.main as Color).to_html(), (a.trim as Color).to_html()]
	if _tiles_cache.has(key):
		return _tiles_cache[key]
	var img := Image.create(UPPER_W, rows_n * 4, false, Image.FORMAT_RGBA8)
	var full := 600 if lv == 2 else 760   # (a fuller house at the championship, never a solid wall)
	for j in rows_n:
		for c in UPPER_W / 3:
			var h := _h(c + 401, j + lv * 17)
			if h >= full:
				continue
			var shirt: Color
			var pick := _h(c + 7, j + 503) % 10
			if lv >= 3:
				shirt = a.main if pick < 5 else (a.trim if pick < 8 else (GOLD if pick < 9 else WHITE))
			else:
				shirt = a.main if pick < 3 else (a.trim if pick < 4 else Color(CrowdArt.CASUAL[_h(c, j + 809) % CrowdArt.CASUAL.size()]))
			var dark := 0.4 + j * 0.04 + (0.1 if lv >= 3 else 0.0)   # (far away and in the dark: quiet)
			shirt = shirt.darkened(dark)
			var skin := Color(PoloPlayer.SKIN[h % 6]).darkened(dark)
			var x := c * 3 + (j % 2)
			var y := j * 4
			if x + 1 < UPPER_W:
				img.set_pixel(x, y, skin)
				img.set_pixel(x, y + 1, shirt)
				img.set_pixel(x + 1, y + 1, shirt)
				img.set_pixel(x, y + 2, shirt)
				img.set_pixel(x + 1, y + 2, shirt)
	var tex := ImageTexture.create_from_image(img)
	_tiles_cache[key] = tex
	return tex

## The upper tier across `r`: its seats' colour, its rows' nosings, the fans, the rail along its
## front. `scroll` the stands' own (locked to the pool like everything in the arena: no parallax).
static func _upper_tier(ci: CanvasItem, r: Rect2, a: Dictionary, t: float, scroll: float, seat_col: Color) -> void:
	r = Rect2(r.position.round(), r.size.round())
	var rows_n := int(r.size.y / 4.0)
	if rows_n < 2 or r.end.y < 0.0:
		return
	ci.draw_rect(r, seat_col)
	var tex := _upper_tex(a, rows_n)
	var strip := 32.0
	var off := fposmod(scroll, float(UPPER_W))
	var x := r.position.x - off
	while x < r.end.x:
		for s in 3:
			var sx := x + s * strip
			var dst := Rect2(sx, r.position.y, strip, rows_n * 4).intersection(r)
			if dst.size.x <= 0.0:
				continue
			ci.draw_texture_rect_region(tex, dst,
				Rect2(s * strip + (dst.position.x - sx), 0, dst.size.x, dst.size.y))
		x += UPPER_W
	ci.draw_rect(Rect2(r.position.x, r.end.y, r.size.x, 1), Color(SILVER, 0.55) if int(a.lv) == 2 else GOLD)

## Tile `id` across `r`, scrolled `off` px (so it moves with the layer it's on).
static func _tile(ci: CanvasItem, id: String, r: Rect2, col: Color, off := 0.0) -> void:
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	var tex := _pattern(id)
	var tw := float(tex.get_width())
	var sh := fposmod(off, tw)
	ci.draw_texture_rect(tex, Rect2(r.position.x - sh, r.position.y, r.size.x + sh, r.size.y), true, col)

# ------------------------------------------------------------------ tiny scoreboard digits
## A 3 x 5 pixel font for the scoreboards' numbers and words (rows top to bottom).
const GLYPHS := {
	"0": "111101101101111", "1": "010110010010111", "2": "111001111100111", "3": "111001111001111",
	"4": "101101111001001", "5": "111100111001111", "6": "111100111101111", "7": "111001001001001",
	"8": "111101111101111", "9": "111101111001111", ":": "000010000010000", "-": "000000111000000",
	"H": "101101111101101", "O": "111101101101111", "M": "101111111101101", "E": "111100111100111",
	"G": "111100101101111", "U": "101101101101111", "S": "111100111001111", "T": "111010010010010",
	"P": "111101111100100", "R": "111101110101101", "A": "111101111101101", "C": "111100100100111",
	"I": "111010010010111", "N": "111101101101101", "L": "100100100100111", "D": "110101101101110",
}

static func tiny_w(s: String, k := 1) -> int:
	return maxi(0, s.length() * 4 * k - k)

## `s` in the 3 x 5 font, `k` px a pixel, its top-left at (x, y).
static func tiny(ci: CanvasItem, x: float, y: float, s: String, col: Color, k := 1) -> void:
	var cx := x
	for ch in s:
		var g := String(GLYPHS.get(ch, ""))
		if g != "":
			for row in 5:
				var run := -1
				for c in 4:
					var on := c < 3 and g[row * 3 + c] == "1"
					if on and run < 0:
						run = c
					elif not on and run >= 0:
						ci.draw_rect(Rect2(cx + run * k, y + row * k, (c - run) * k, k), col)
						run = -1
		cx += 4 * k

# ------------------------------------------------------------------ FOREGROUND: the deck
## The deck and the building round it: the deck's surface, the expanded arena (Level 0's grass and
## fences; the end walls, tunnels and near facade indoors), the borders round the pool, the far wall,
## the name on the near deck.
static func draw_deck(ci: CanvasItem, v: PoolView, t: float, size: Vector2, a: Dictionary, pool: PoolDef) -> void:
	if a.is_empty():
		return
	var lv := int(a.lv)
	var wr := water_rect(v)
	_surface(ci, v, size, a, wr)
	if lv == 0:
		_outdoors(ci, v, t, size, a)
	else:
		_building(ci, v, t, size, a, pool)
	_borders(ci, v, size, a, wr)
	_far_wall(ci, v, t, size, a, wr)
	_near_name(ci, v, size, a, wr)

## The deck's surface everywhere round the water, flat with its joints: Level 0 concrete with
## expansion joints; Level 1 small white tiles; Level 2 pale grey tiles; Level 3 polished dark tiles.
static func _surface(ci: CanvasItem, v: PoolView, size: Vector2, a: Dictionary, wr: Rect2) -> void:
	var lv := int(a.lv)
	ci.draw_rect(Rect2(Vector2.ZERO, size), _c(a, "deck"))
	var joint := _c(a, "joint")
	var step: Vector2 = [Vector2(3.0, 2.0), Vector2(1.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 1.0)][lv]
	if v.sx() * step.x >= 6.0:
		var x := floorf((v.cam.x - 1.0) / step.x) * step.x
		var vis := v.visible_size()
		while x < v.cam.x + vis.x + 1.0 and x < Geo.LENGTH + 40.0:
			ci.draw_rect(Rect2(v.to_screen(Vector2(x, 0)).x, 0, 1, size.y), joint)
			x += step.x
	if v.sy() * step.y >= 6.0:
		var y := floorf((v.cam.y - 1.0) / step.y) * step.y
		var vis := v.visible_size()
		while y < v.cam.y + vis.y + 1.0:
			ci.draw_rect(Rect2(0, v.to_screen(Vector2(0, y)).y, size.x, 1), joint)
			y += step.y
	# (joints only: the deck stays flat and clean, no flecks, checkered or lit tiles)

## The borders round the pool, outside the coping: Level 0 a gutter grate down each side; Level 1
## a band of blue tiles, a team-colour pinstripe; Level 2 a wide dark-blue border; Level 3 the
## team's band between gold lines, gold brackets on the corners.
static func _borders(ci: CanvasItem, v: PoolView, size: Vector2, a: Dictionary, wr: Rect2) -> void:
	var lv := int(a.lv)
	var edge := wr.grow(3)
	var b := border_px(v, a)
	var out := edge
	match lv:
		0:
			pass
		1:
			out = _band(ci, edge, b.x, b.y, Color("2c6bd1"), 2)   # (a plain blue band)
			_ring(ci, out.grow(1), 1, WHITE, false)
			_ring(ci, out.grow(2), 1, a.band, false)
			out = out.grow(2)
		2:
			out = _band(ci, edge, b.x, b.y, Color("17306b"), 2)
			_ring(ci, out.grow(1), 1, WHITE, false)
			_ring(ci, out.grow(2), 1, a.band, false)
			out = out.grow(2)
		_:
			out = _band(ci, edge, b.x, b.y, a.deep, 2)
			_ring(ci, edge.grow(1), 1, Color(GOLD, 0.8), false)
			_ring(ci, out.grow(1), 1, GOLD, false)
			out = out.grow(1)
			_corners(ci, out.grow(1), a)
	_grates(ci, v, size, a, out)

## The gutter grates along the deck, just outside the border (the near side and both ends): a dark
## channel with its slots.
static func _grates(ci: CanvasItem, v: PoolView, size: Vector2, a: Dictionary, r: Rect2) -> void:
	if v.sy() < 9.0:
		return
	var lv := int(a.lv)
	var dark: Color = [Color("7b8089"), Color("9aa3b0"), Color("7d8697"), Color("0d1326")][lv]
	var slot: Color = [Color("4c5058"), Color("6a7380"), Color("4d5566"), Color(GOLD, 0.35)][lv]
	var y := r.end.y + 3.0
	if y < size.y:
		ci.draw_rect(Rect2(r.position.x, y, r.size.x, 3), dark)
		ci.draw_rect(Rect2(r.position.x, y + 1, r.size.x, 1), slot)
	for side in 2:
		var gx := r.position.x - 6.0 if side == 0 else r.end.x + 3.0
		if gx < -4.0 or gx > size.x:
			continue
		ci.draw_rect(Rect2(gx, r.position.y, 3, r.size.y), dark)
		ci.draw_rect(Rect2(gx + 1, r.position.y, 1, r.size.y), slot)

## Level 3: gold brackets on the deck's four corners.
static func _corners(ci: CanvasItem, r: Rect2, a: Dictionary) -> void:
	var n := 9.0
	for k in 4:
		var x := r.position.x if k % 2 == 0 else r.end.x
		var y := r.position.y if k < 2 else r.end.y
		var sx := 1.0 if k % 2 == 0 else -1.0
		var sy := 1.0 if k < 2 else -1.0
		ci.draw_rect(Rect2(x - (n if sx < 0 else 0.0), y - (2.0 if sy < 0 else 0.0), n, 2), GOLD)
		ci.draw_rect(Rect2(x - (2.0 if sx < 0 else 0.0), y - (n if sy < 0 else 0.0), 2, n), GOLD)
		ci.draw_rect(Rect2(x + sx * 3.0 - (1.0 if sx < 0 else 0.0), y + sy * 3.0 - (1.0 if sy < 0 else 0.0), 1, 1), a.main)

# ------------------------------------------------------------------ the expanded arena
## Level 0, past the deck: plain grass, the chain-link fence round the pool (a gate in it on each
## goal line), the near fence standing up off the grass.
static func _outdoors(ci: CanvasItem, v: PoolView, t: float, size: Vector2, a: Dictionary) -> void:
	var grass := Color("5a9a48")
	var stands_foot := v.to_screen(Vector2(0, -1.0)).y + 3.0
	var areas: Array = [
		_wrect(v, -END_WALL - 60.0, -1.0, -END_WALL, NEAR_WALL + 40.0),
		_wrect(v, Geo.LENGTH + END_WALL, -1.0, Geo.LENGTH + END_WALL + 60.0, NEAR_WALL + 40.0),
		_wrect(v, -END_WALL, NEAR_WALL, Geo.LENGTH + END_WALL, NEAR_WALL + 40.0)]
	for r: Rect2 in areas:
		var top := maxf(r.position.y, stands_foot)
		r = Rect2(r.position.x, top, r.size.x, r.end.y - top)
		if r.end.x < 0 or r.position.x > size.x or r.size.y <= 0 or r.position.y > size.y:
			continue
		ci.draw_rect(r, grass)   # (plain grass: no tufts)
	# the fences down the ends (seen from above: a line and its posts), the gate on the goal line
	var fence := Color("9aa3ae")
	for side in 2:
		var fx := -END_WALL if side == 0 else Geo.LENGTH + END_WALL
		var px := v.to_screen(Vector2(fx, 0)).x
		if px < -4.0 or px > size.x + 4.0:
			continue
		var y_top := stands_foot
		var y_bot := v.to_screen(Vector2(0, NEAR_WALL)).y
		var g0 := v.to_screen(Vector2(0, Geo.GOAL_Y - ENTRY_M)).y
		var g1 := v.to_screen(Vector2(0, Geo.GOAL_Y + ENTRY_M)).y
		ci.draw_rect(Rect2(px, y_top, 1, g0 - y_top), fence)
		ci.draw_rect(Rect2(px, g1, 1, y_bot - g1), fence)
		var y := -1.0
		while y <= NEAR_WALL:
			if absf(y - Geo.GOAL_Y) > ENTRY_M - 0.1:
				var p := v.to_screen(Vector2(fx, y))
				if p.y >= stands_foot:
					ci.draw_rect(Rect2(p.x - 1, p.y - 1, 2, 2), Color("6f7884"))
			y += 4.0
		# the gate, swung open onto the grass
		var gp := v.to_screen(Vector2(fx, Geo.GOAL_Y - ENTRY_M))
		ci.draw_rect(Rect2(gp.x + (-1.0 if side == 0 else 0.0) * maxf(3.0, v.sx() * 0.8), gp.y, maxf(3.0, v.sx() * 0.8), 1), fence)
	# the near fence, standing FENCE_M up off the grass along the near side
	var nf := _wrect(v, -END_WALL, NEAR_WALL, Geo.LENGTH + END_WALL, NEAR_WALL)
	var fh := maxf(3.0, roundf(FENCE_M * v.sz()))
	if nf.position.y - fh < size.y:
		var band := Rect2(nf.position.x, nf.position.y - fh, nf.size.x, fh)
		_tile(ci, "chain", band, Color(fence, 0.3), -nf.position.x)
		ci.draw_rect(Rect2(band.position.x, band.position.y, band.size.x, 1), Color("b8c0ca"))
		var x := -END_WALL
		while x <= Geo.LENGTH + END_WALL + 0.01:
			var p := v.to_screen(Vector2(x, NEAR_WALL))
			ci.draw_rect(Rect2(p.x, p.y - fh, 1, fh + 1), Color("7d8794"))
			x += 6.0

## Levels 1-3: the building past the gameplay camera's reach: the concourse outside, the end walls
## with their tunnel entries (on the goal lines), the near facade between them.
static func _building(ci: CanvasItem, v: PoolView, t: float, size: Vector2, a: Dictionary, pool: PoolDef) -> void:
	var lv := int(a.lv)
	var foot := NEAR_WALL + float(FACADE_M[lv])
	var floor_col: Color = [Color(), Color("b9bec8"), Color("7f8698"), Color("161c30")][lv]
	# the concourse: past the end walls and the near facade
	var stands_foot := v.to_screen(Vector2(0, -1.0)).y + 3.0
	for side in 2:
		var r := _wrect(v, -END_WALL - WALL_M - 60.0, -1.0, -END_WALL - WALL_M, foot + 40.0) if side == 0 \
			else _wrect(v, Geo.LENGTH + END_WALL + WALL_M, -1.0, Geo.LENGTH + END_WALL + WALL_M + 60.0, foot + 40.0)
		r = Rect2(r.position.x, maxf(r.position.y, stands_foot), r.size.x, r.end.y - maxf(r.position.y, stands_foot))
		if r.end.x > 0 and r.position.x < size.x and r.size.y > 0:
			ci.draw_rect(r, floor_col)
	var under := _wrect(v, -END_WALL - WALL_M, foot, Geo.LENGTH + END_WALL + WALL_M, foot + 40.0)
	if under.position.y < size.y:
		ci.draw_rect(under, floor_col)
		if lv >= 3:   # a polished floor: the facade's lights in it
			var y := under.position.y + 2.0
			ci.draw_rect(Rect2(under.position.x, y, under.size.x, 1), Color(GOLD, 0.25))
	# the end walls, a tunnel entry in each on the goal line
	for side in 2:
		var x0 := -END_WALL - WALL_M if side == 0 else Geo.LENGTH + END_WALL
		var wall := _wrect(v, x0, -1.0, x0 + WALL_M, foot)
		wall = Rect2(wall.position.x, maxf(wall.position.y, stands_foot), wall.size.x, wall.end.y - maxf(wall.position.y, stands_foot))
		if wall.end.x < -4 or wall.position.x > size.x + 4 or wall.size.y <= 0:
			continue
		var face: Color = [Color(), Color("d6dae2"), Color("5a6178"), Color("131c3e")][lv]
		ci.draw_rect(wall, face)
		ci.draw_rect(Rect2(wall.position.x + (wall.size.x - 1 if side == 0 else 0.0), wall.position.y, 1, wall.size.y), Color(1, 1, 1, 0.25))
		_entry(ci, v, t, a, x0, side)
	_facade(ci, v, t, size, a, foot)

## A tunnel entry through an end wall: a dark way out, framed (Level 1 the team stripe, Level 2
## steel with a team header, Level 3 gold, a lit marquee and two lit pylons).
static func _entry(ci: CanvasItem, v: PoolView, t: float, a: Dictionary, x0: float, side: int) -> void:
	var lv := int(a.lv)
	var r := _wrect(v, x0, Geo.GOAL_Y - ENTRY_M, x0 + WALL_M, Geo.GOAL_Y + ENTRY_M)
	var frame: Color = [Color(), a.band, Color("8b9bc2"), GOLD][lv]
	ci.draw_rect(r.grow(1), frame)
	ci.draw_rect(r, Color("05081a"))
	var inner := side == 0
	ci.draw_rect(Rect2(r.position.x + (r.size.x - 2 if inner else 0.0), r.position.y + 1, 2, r.size.y - 2), Color("1c2550"))   # (the tunnel's lit far end)
	if lv >= 2:   # the header over it
		var h := maxf(2.0, roundf(v.sy() * 0.35))
		ci.draw_rect(Rect2(r.position.x - 1, r.position.y - 1 - h, r.size.x + 2, h), a.main)
		ci.draw_rect(Rect2(r.position.x - 1, r.position.y - 2 - h, r.size.x + 2, 1), frame)
	if lv >= 3:   # the marquee's lights and two lit pylons beside the entry
		for e in [-1.0, 1.0]:
			var p := _wrect(v, x0, Geo.GOAL_Y + e * (ENTRY_M + 0.9) - 0.4, x0 + WALL_M, Geo.GOAL_Y + e * (ENTRY_M + 0.9) + 0.4)
			ci.draw_rect(p, a.deep)
			ci.draw_rect(Rect2(p.position.x, p.position.y, p.size.x, 1), GOLD)
			ci.draw_rect(Rect2(p.get_center().x - 1, p.position.y + 2, 2, maxf(1.0, p.size.y - 4)), Color(LIGHT, 0.6))

## The near facade between the end walls: Level 1 a low painted wall with the team stripe, Level 2
## a glass balustrade between steel mullions, Level 3 a navy facade with a gold cap, a lit strip,
## gold pilasters and the school's name at midfield.
static func _facade(ci: CanvasItem, v: PoolView, t: float, size: Vector2, a: Dictionary, foot: float) -> void:
	var lv := int(a.lv)
	var r := _wrect(v, -END_WALL - WALL_M, NEAR_WALL, Geo.LENGTH + END_WALL + WALL_M, foot)
	if r.position.y > size.y or r.end.y < 0:
		return
	match lv:
		1:
			ci.draw_rect(r, Color("dfe3ea"))
			ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), WHITE)
			ci.draw_rect(Rect2(r.position.x, r.get_center().y - 1, r.size.x, 2), Color("2c6bd1"))
		2:
			ci.draw_rect(r, Color("3a5a8c"))
			ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color("8b9bc2"))
			ci.draw_rect(Rect2(r.position.x, r.position.y + 1, r.size.x, 1), a.main)
			ci.draw_rect(Rect2(r.position.x, r.position.y + 3, r.size.x, 1), Color(1, 1, 1, 0.18))   # (the glass catching the light)
		_:
			ci.draw_rect(r, Color("101a3c"))
			ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), GOLD)
			var x := -END_WALL + 5.0
			while x < Geo.LENGTH + END_WALL:
				if absf(x - Geo.HALF) > 6.0:
					var px := v.to_screen(Vector2(x, 0)).x
					ci.draw_rect(Rect2(px - 1, r.position.y + 2, 2, r.size.y - 2), Color(GOLD, 0.6))
				x += 10.0
			var mid := v.to_screen(Vector2(Geo.HALF, 0)).x
			var big := r.size.y >= 15.0
			var font := "big" if big else "caps"
			var fs := 16 if big else 8
			if r.size.y >= 6.0:
				var name := _fit_name(a, v.sx() * 9.0, fs, font)
				var w := Deck.text_w(name, fs, font)
				Deck.text(ci, mid - w * 0.5, r.get_center().y + 2, name, fs, GOLD, font, 0, -1, true)

# ------------------------------------------------------------------ MIDDLE: the far wall (in play)
## The far wall, between the bleachers' rail and the pool (what a match sees most), the bleachers'
## shadow along its top: Level 0 a plain concrete curb; Level 1 padded, one name panel at midfield;
## Level 2 a glass-fronted fascia with the name panel and two sponsor boards; Level 3 one LED ribbon
## end to end, the name at midfield and GO <MASCOT>! at the quarter marks.
static func _far_wall(ci: CanvasItem, v: PoolView, t: float, size: Vector2, a: Dictionary, wr: Rect2) -> void:
	var top := v.to_screen(Vector2(0, -1.0)).y + 3.0   # (under the stands' rail and edge)
	var bot := wr.position.y - 3.0 - 2.0                # (over the deck edge and its stripe)
	var h := bot - top
	if h < 2.0 or bot < 0.0 or top > size.y:
		return
	var lv := int(a.lv)
	var xa := v.to_screen(Vector2(-END_WALL, 0)).x
	var xb := v.to_screen(Vector2(Geo.LENGTH + END_WALL, 0)).x
	var wall := Rect2(minf(xa, xb), top, absf(xb - xa), h)
	match lv:
		0:
			wall = Rect2(0, top, size.x, h)
			ci.draw_rect(wall, Color("bdb8ac"))
			ci.draw_rect(Rect2(0, wall.end.y - 1, size.x, 1), Color("e2ded4"))   # (the curb's lit edge)
		1:
			ci.draw_rect(wall, Color("18234a"))
			ci.draw_rect(Rect2(wall.position, Vector2(wall.size.x, 1)), a.band)
			ci.draw_rect(Rect2(wall.position.x, wall.end.y - 1, wall.size.x, 1), Color("0e1533"))
			_panel(ci, v, a, Geo.HALF, 4.0, top, h, a.main, a.ink, String(a.mascot))
		2:
			ci.draw_rect(wall, Color("24365f"))
			ci.draw_rect(Rect2(wall.position, Vector2(wall.size.x, 1)), Color("8b9bc2"))
			ci.draw_rect(Rect2(wall.position.x, wall.position.y + 1, wall.size.x, 1), Color(1, 1, 1, 0.12))
			_panel(ci, v, a, Geo.HALF, 5.0, top, h, a.main, a.ink, _fit_name(a, v.sx() * 5.0 - 6.0))
			for i in 2:
				var sp: Array = SPONSORS[i]
				_panel(ci, v, a, Geo.HALF + (-9.0 if i == 0 else 9.0), 3.6, top, h, Color(String(sp[2])), Color(String(sp[1])), String(sp[0]))
		_:
			ci.draw_rect(wall, LED_EDGE)
			var in_r := wall.grow(-1) if h >= 5 else wall
			ci.draw_rect(in_r, LED_BG)
			# the ribbon: one steady band in the team's colour, its words lit (no chase)
			ci.draw_rect(in_r, Color(a.main, 0.18))
			var words: Array = [[Geo.HALF, _fit_name(a, v.sx() * 6.0)], [Geo.HALF - 9.0, "GO %s!" % String(a.mascot)], [Geo.HALF + 9.0, "GO %s!" % String(a.mascot)]]
			if in_r.size.y >= 6:
				for wd in words:
					var cx := v.to_screen(Vector2(float(wd[0]), 0)).x
					Deck.text(ci, cx - 40, in_r.get_center().y, String(wd[1]), 8, a.glow if wd == words[0] else WHITE, "caps", 1, 80, true)
			ci.draw_rect(Rect2(in_r.position.x, in_r.position.y, in_r.size.x, 1), Color(1, 1, 1, 0.08))
	ci.draw_rect(Rect2(0, top, size.x, 1), Color(0, 0, 0, 0.18))   # (the bleachers' shadow)

## A panel on the far wall `w` metres wide centred on x = `cx`: its fill, a lit top, its word.
static func _panel(ci: CanvasItem, v: PoolView, a: Dictionary, cx: float, w: float, top: float, h: float, fill: Color, ink: Color, word: String) -> void:
	var xa := v.to_screen(Vector2(cx - w * 0.5, 0)).x
	var xb := v.to_screen(Vector2(cx + w * 0.5, 0)).x
	var r := Rect2(minf(xa, xb), top, absf(xb - xa), h)
	ci.draw_rect(r, fill)
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), fill.lightened(0.3))
	if h >= 7 and Deck.text_w(word) <= r.size.x - 4:
		Deck.text(ci, r.position.x, r.get_center().y, word, 8, ink, "caps", 1, r.size.x, true)

## Levels 2-3: the school's name on the near deck at midfield (Level 3 in gold, underlined): the
## one piece of lettering on the deck.
static func _near_name(ci: CanvasItem, v: PoolView, size: Vector2, a: Dictionary, wr: Rect2) -> void:
	var lv := int(a.lv)
	if lv < 2 or v.zoom < 0.8:
		return
	var y0 := wr.end.y + 3.0 + border_px(v, a).x + 9.0
	if y0 > size.y:
		return
	var mid := v.to_screen(Vector2(Geo.HALF, Geo.WIDTH)).x
	var name := String(a.name)
	var w := Deck.text_w(name, 16, "big")
	var col: Color = Color("17306b") if lv < 3 else GOLD
	var ty := y0 + 7.0
	Deck.text(ci, mid - w * 0.5 + 1, ty + 1, name, 16, Color(0, 0, 0, 0.3), "big", 0, -1, true)
	Deck.text(ci, mid - w * 0.5, ty, name, 16, col, "big", 0, -1, true)
	if lv >= 3:
		ci.draw_rect(Rect2(mid - w * 0.5, ty + 7, w, 1), GOLD)

# ------------------------------------------------------------------ MIDDLE: the bleachers
## The bleachers' structure, behind the fans (PoolArt._stands draws them on it, seat by seat, as
## CROWD ATMOSPHERE seats them: nothing here hides one). Rows are 8 px (`top` + 8 * row), the
## seats SEAT_PX apart, scrolling with `scroll`. Returns the colour of an empty seat (clear: the
## bench itself is the seat).
##   Level 0  small aluminium bleachers: open risers, a footboard and a seat plank a row, frames
##   Level 1  wooden gym bleachers: closed navy risers, honey-coloured benches, team-colour ends
##   Level 2  sectioned bleachers: team-colour seats, concrete treads, a stairway and handrail
##            between sections
##   Level 3  premium seating: deep team-colour seats, lit stair nosings, gold handrails
static func draw_bleachers(ci: CanvasItem, v: PoolView, t: float, size: Vector2, a: Dictionary, top: float, bottom: float, scroll: float, rows: int) -> Color:
	var lv := int(a.lv)
	var y0 := maxf(0.0, top)
	if bottom <= y0:
		return a.seat
	if lv == 0:
		_bleacher_units(ci, size, a, top, y0, bottom, scroll, rows)
		return a.seat
	ci.draw_rect(Rect2(0, y0, size.x, bottom - y0), _c(a, "riser"))
	for row in rows:
		var y := top + row * 8.0
		if y < -8.0:
			continue
		var back := rows - 1 - row
		var k := back * 0.07
		match lv:
			1:
				ci.draw_rect(Rect2(0, y, size.x, 1), _c(a, "tread").darkened(k))
				ci.draw_rect(Rect2(0, y + 4, size.x, 1), Color("e9c084").darkened(k))
				ci.draw_rect(Rect2(0, y + 5, size.x, 2), _c(a, "bench").darkened(k))
				ci.draw_rect(Rect2(0, y + 7, size.x, 1), _c(a, "bench_face").darkened(0.35 + k))
			_:
				ci.draw_rect(Rect2(0, y + 7, size.x, 1), _c(a, "tread").darkened(k))
	if lv == 1:   # the team's colours on the bleachers' section ends
		var x := -fposmod(scroll + 63.0, 126.0)
		while x < size.x:
			ci.draw_rect(Rect2(roundf(x), y0, 3, bottom - y0), a.band)
			ci.draw_rect(Rect2(roundf(x) + 3, y0, 1, bottom - y0), Color(a.trim, 0.7))
			x += 126.0
	if lv >= 2:
		_aisles(ci, t, size, a, top, y0, bottom, scroll, rows)
	return a.seat

## THE VENUE'S SIZE: each level's stands are bigger than the last (its capacity: CROWD ATMOSPHERE
## still decides how many of the seats are taken). Level 0 three rows of small bleachers with grass
## between them; Level 1 four rows end to end; Levels 2-3 five, sectioned, and an upper tier of
## seating in the background (_upper_tier: Level 3's a whole packed upper bowl). (Never more than
## five: the roof above needs its room for the boards and the banners.)
const ROWS := [3, 4, 5, 5]
const UNIT_COLS := 10           # Level 0: a bleacher unit's seat columns...
const UNIT_PERIOD := 18         # ...one every this many columns (the rest grass and fence)

static func rows(a: Dictionary, plain: int) -> int:
	return plain if a.is_empty() else int(ROWS[clampi(int(a.lv), 0, TOP)])

## Is there a seat in column `i` at all? Level 0's gaps between its bleachers have none.
static func seat(a: Dictionary, i: int) -> bool:
	return a.is_empty() or int(a.lv) != 0 or posmod(i, UNIT_PERIOD) < UNIT_COLS

## The championship's restless crowd (Level 3): now and then a fan shifts in their seat, a pixel
## up and back (px, up negative). Still with Reduce Motion.
static func idle(a: Dictionary, t: float, i: int, row: int) -> float:
	if a.is_empty() or int(a.lv) < 3 or bool(a.get("calm", false)):
		return 0.0
	var h := _h(i * 3 + 1, row + 71)
	var up := 0.06
	return -1.0 if fposmod(t / (2.0 + (h % 7) * 0.3) + h / 1000.0, 1.0) < up else 0.0

## Level 0's bleachers: small aluminium units (UNIT_COLS seats wide) standing on the grass, the fence
## showing between them; open risers, a footboard and a seat plank a row, a frame at each end and
## the middle, a school banner zip-tied to the fence in every other gap.
static func _bleacher_units(ci: CanvasItem, size: Vector2, a: Dictionary, top: float, y0: float, bottom: float, scroll: float, rows: int) -> void:
	var grass := Color("5a9a48")
	ci.draw_rect(Rect2(0, y0, size.x, bottom - y0), grass)
	var period := UNIT_PERIOD * SEAT_PX
	var u := floori((scroll - 8.0) / period)
	var x := u * period - scroll - 3.0
	while x < size.x + 4.0:
		var w := UNIT_COLS * SEAT_PX + 5.0
		var gap := Rect2(x + w, y0, period - w, bottom - y0)
		# the gap: grass, its tufts, the fence carrying on down to it and the odd banner
		_tile(ci, "chain", Rect2(gap.position.x, y0, gap.size.x, minf(10.0, bottom - y0)), Color("aeb6c0", 0.3), scroll)
		if posmod(u, 3) == 0 and gap.size.x >= 26.0:
			_fence_banner(ci, Rect2(roundf(gap.get_center().x) - 12, y0 + 1, 24, 10), a, posmod(u, 4) == 0)
		# the unit itself
		var r := Rect2(roundf(x), y0, w, bottom - y0)
		if r.end.x > 0.0 and r.position.x < size.x:
			ci.draw_rect(Rect2(r.position + Vector2(2, 2), r.size), Color(0, 0, 0, 0.18))   # (its shadow on the grass)
			ci.draw_rect(r, _c(a, "riser"))
			for row in rows:
				var y := top + row * 8.0
				if y < -8.0:
					continue
				var kd := (rows - 1 - row) * 0.07
				ci.draw_rect(Rect2(r.position.x, y + 1, w, 1), _c(a, "tread").darkened(kd))
				ci.draw_rect(Rect2(r.position.x, y + 2, w, 1), _c(a, "tread_face").darkened(kd))
				ci.draw_rect(Rect2(r.position.x, y + 5, w, 1), _c(a, "bench").darkened(kd))
				ci.draw_rect(Rect2(r.position.x, y + 6, w, 1), _c(a, "bench_face").darkened(kd))
			for fx in [r.position.x, r.end.x - 2.0]:
				ci.draw_rect(Rect2(roundf(fx), y0, 2, bottom - y0), Color("4a5463"))
			ci.draw_rect(Rect2(r.position.x, y0, w, 1), Color("c9ced6"))   # (the top rail)
		x += period
		u += 1

## A school banner on the chain-link: the team's colour (or its trim), grommets, the logo.
static func _fence_banner(ci: CanvasItem, r: Rect2, a: Dictionary, main: bool) -> void:
	var fill: Color = a.main if main else a.trim
	var edge: Color = a.trim if main else a.main
	ci.draw_rect(Rect2(r.position + Vector2(1, 1), r.size), Color(0, 0, 0, 0.2))
	ci.draw_rect(r, fill)
	ci.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), edge)
	ci.draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), edge)
	for gx in [r.position.x + 1, r.end.x - 2]:
		ci.draw_rect(Rect2(gx, r.position.y + 1, 1, 1), Color("d8dde4"))
	TeamLogo.draw_in(ci, Rect2(r.position.x + 7, r.position.y + 1, 10, 8), a.home)

## Is seat column `i` a stairway (Levels 2-3)? Its empty seats aren't drawn: the stairs show.
static func aisle(a: Dictionary, i: int) -> bool:
	return not a.is_empty() and int(a.lv) >= 2 and posmod(i, AISLE_COLS) == 0

## Levels 2-3: the stairways between sections, on the aisle columns: a plain stair and a handrail
## down the middle (Level 3: gold).
static func _aisles(ci: CanvasItem, t: float, size: Vector2, a: Dictionary, top: float, y0: float, bottom: float, scroll: float, rows: int) -> void:
	var lv := int(a.lv)
	var span := AISLE_COLS * SEAT_PX
	var n := floori(scroll / span)
	var x := n * span - scroll
	var step: Color = Color("7d8597") if lv == 2 else Color("1d2442")
	var rail: Color = Color("d3dae4") if lv == 2 else GOLD
	while x < size.x + 8.0:
		var ax := roundf(x) - 1.0
		ci.draw_rect(Rect2(ax, y0, 8, bottom - y0), step)
		ci.draw_rect(Rect2(ax + 3, y0, 1, bottom - y0), rail)
		x += span

## The rail along the front of the bleachers and the edge under it (after the fans: it never
## crosses one), at `bottom`.
static func draw_stand_front(ci: CanvasItem, size: Vector2, a: Dictionary, bottom: float) -> void:
	var lv := int(a.lv)
	ci.draw_rect(Rect2(0, bottom, size.x, 1), _c(a, "rail"))
	var edge: Color = a.band if lv == 1 else _c(a, "edge")
	ci.draw_rect(Rect2(0, bottom + 1, size.x, 2), edge)
	if lv == 3:
		ci.draw_rect(Rect2(0, bottom + 2, size.x, 1), Color(a.glow, 0.45))

# ------------------------------------------------------------------ BACKGROUND: above the bleachers
## The background above the bleachers (0 .. `top`), scrolling with them (`scroll`, PoolArt._stands):
## Level 0 the sky, a tree line, a chain-link fence and a small scoreboard on posts; Level 1 a block
## wall, clerestory windows, white joists and clean lights, team banners, a digital scoreboard;
## Level 2 a tall truss ceiling, light rigs, team flags, concrete columns, an upper concourse,
## tournament banners and a large scoreboard; Level 3 the vault, the light rig, the centre-hung
## scoreboard, the championship banners, lit suites and an LED ribbon.
static func draw_roof(ci: CanvasItem, v: PoolView, t: float, size: Vector2, a: Dictionary, top: float, scroll: float) -> void:
	if a.is_empty() or top < 6.0:
		return
	match int(a.lv):
		0:
			_sky(ci, v, t, size, a, top, scroll)
		1:
			_natatorium(ci, v, t, size, a, top, scroll)
		2:
			_tournament(ci, v, t, size, a, top, scroll)
		_:
			_championship(ci, v, t, size, a, top, scroll)

## Level 0: open sky in flat bands, a few clouds, the trees past the fence, the fence behind the
## bleachers and the school's small scoreboard on its posts.
static func _sky(ci: CanvasItem, v: PoolView, t: float, size: Vector2, a: Dictionary, top: float, scroll: float) -> void:
	var hz := top - 16.0   # (the horizon: the tree line's foot)
	var bands := [Color("3d86d6"), Color("5698e0"), Color("70abe9"), Color("8fc0f0")]
	for i in 4:
		var b0 := hz * i / 4.0
		var b1 := hz * (i + 1) / 4.0 + (16.0 if i == 3 else 0.0)
		ci.draw_rect(Rect2(0, roundf(b0), size.x, roundf(b1) - roundf(b0)), bands[i])
	# clouds, drifting (still with Reduce Motion)
	var drift := _clock(a, t) * 2.0
	var cstep := 230.0
	var cx := -fposmod(scroll - drift, cstep) - cstep * 0.5
	var ci_n := floori((scroll - drift) / cstep)
	while cx < size.x + cstep:
		var hsh := _h(ci_n, 5)
		var cy := roundf(hz * (0.15 + (hsh % 40) / 100.0))
		if cy > 2.0:
			var w := 14.0 + hsh % 12
			ci.draw_rect(Rect2(roundf(cx), cy, w, 3), Color("f4f8ff"))
			ci.draw_rect(Rect2(roundf(cx) + 3, cy - 2, w * 0.5, 2), Color("f4f8ff"))
		cx += cstep
		ci_n += 1
	# the tree line
	var tx := -fposmod(scroll, 16.0) - 16.0
	var tn := floori(scroll / 16.0) - 1
	ci.draw_rect(Rect2(0, hz - 3.0, size.x, 19.0), Color("2f6a3c"))
	while tx < size.x:   # (a simple tree line: broad crowns, a few heights)
		var th := 3.0 + (_h(tn, 9) % 3) * 2.0
		ci.draw_rect(Rect2(roundf(tx) + 2, hz - 3.0 - th, 12, th), Color("2f6a3c"))
		ci.draw_rect(Rect2(roundf(tx) + 4, hz - 5.0 - th, 8, 2), Color("2f6a3c"))   # (a rounded crown)
		tx += 16.0
		tn += 1
	ci.draw_rect(Rect2(0, top - 4.0, size.x, 4.0), Color("4f8f43"))   # (grass behind the bleachers)
	# the small scoreboard on its two posts, over the fence at midfield
	var mid := _mid(v, scroll)
	var bw := 46.0
	var bh := 17.0
	var by := maxf(1.0, top - 34.0)
	if top >= 26.0 and mid > -bw and mid < size.x + bw:
		for e in [-1.0, 1.0]:
			ci.draw_rect(Rect2(mid + e * 14.0 - 1, by + bh, 2, top - by - bh), Color("7d8794"))
		_board_small(ci, Rect2(mid - bw * 0.5, by, bw, bh), a)
	# the chain-link fence behind the bleachers: its mesh, top rail and posts
	var fy := top - 13.0
	_tile(ci, "chain", Rect2(0, fy, size.x, 13.0), Color("aeb6c0", 0.3), scroll)
	ci.draw_rect(Rect2(0, fy, size.x, 1), Color("c3cad3"))
	var px := -fposmod(scroll, 80.0)
	while px < size.x:
		ci.draw_rect(Rect2(roundf(px), fy - 1, 1, 14.0), Color("8d96a2"))
		px += 80.0

## The high school's scoreboard: a white frame, a black face, HOME and GUEST, red digits, the
## team's colour along the top.
static func _board_small(ci: CanvasItem, r: Rect2, a: Dictionary) -> void:
	ci.draw_rect(r.grow(1), Color(0, 0, 0, 0.25))
	ci.draw_rect(r, Color("e8e8e0"))
	ci.draw_rect(r.grow(-1), Color("14181e"))
	ci.draw_rect(Rect2(r.position.x + 1, r.position.y + 1, r.size.x - 2, 2), a.band)
	tiny(ci, r.position.x + 3, r.position.y + 4, "HOME", WHITE)
	tiny(ci, r.end.x - 3 - tiny_w("GUEST"), r.position.y + 4, "GUEST", WHITE)
	tiny(ci, r.position.x + 3 + (tiny_w("HOME") - tiny_w("00")) * 0.5, r.position.y + 10, "00", SCORE_RED)
	tiny(ci, r.end.x - 3 - (tiny_w("GUEST") + tiny_w("00")) * 0.5, r.position.y + 10, "00", SCORE_RED)

## Level 1: a clean indoor natatorium. The ceiling (its deck, white joists and a beam, a light under
## each bay), clerestory windows along the top of a painted block wall, the team's stripe along it,
## team banners and the digital scoreboard at midfield.
static func _natatorium(ci: CanvasItem, v: PoolView, t: float, size: Vector2, a: Dictionary, top: float, scroll: float) -> void:
	var wall_h := minf(30.0, roundf(top * 0.62))
	var wt := top - wall_h   # (the wall's top)
	# the ceiling
	ci.draw_rect(Rect2(0, 0, size.x, wt), Color("2b3448"))
	var bx := -fposmod(scroll, 64.0)
	while bx < size.x:   # the joists, white, a light in each bay
		ci.draw_rect(Rect2(roundf(bx), 0, 1, wt), Color("aeb5c2"))
		var lx := roundf(bx + 32.0)
		var ly := maxf(2.0, wt - 6.0)
		ci.draw_rect(Rect2(lx - 4, ly, 9, 2), Color("e9edf2"))
		ci.draw_rect(Rect2(lx - 3, ly + 2, 7, 1), LIGHT)
		bx += 64.0
	ci.draw_rect(Rect2(0, wt - 2.0, size.x, 2), Color("c9ced8"))   # the beam along the wall
	# the wall: clerestory windows, then white tiles with a band of blue ones along the foot
	var win_h := minf(6.0, maxf(0.0, wall_h - 18.0))
	ci.draw_rect(Rect2(0, wt, size.x, wall_h), Color("eef2f6"))   # (a plain painted wall: no tile grid)
	var blue_y := top - 13.0
	if blue_y > wt + win_h + 2.0:
		ci.draw_rect(Rect2(0, blue_y, size.x, 6), Color("2c6bd1"))
		ci.draw_rect(Rect2(0, blue_y, size.x, 1), Color("1c4fa8"))
	if win_h >= 3.0:   # (a thin blue tile line under the windows)
		ci.draw_rect(Rect2(0, wt + win_h + 1.0, size.x, 2), Color("2c6bd1"))
	if win_h >= 3.0:
		ci.draw_rect(Rect2(0, wt, size.x, win_h), Color("a8d4f2"))
		ci.draw_rect(Rect2(0, wt + 1, size.x, 1), Color("d6ecfb"))
		var mx := -fposmod(scroll, 32.0)
		while mx < size.x:
			ci.draw_rect(Rect2(roundf(mx), wt, 1, win_h), Color("5a6a85"))
			mx += 32.0
		ci.draw_rect(Rect2(0, wt + win_h, size.x, 1), Color("8f98a8"))
	ci.draw_rect(Rect2(0, top - 7.0, size.x, 1), WHITE)
	ci.draw_rect(Rect2(0, top - 6.0, size.x, 2), a.band)
	# the digital scoreboard and the team banners either side of it
	var mid := _mid(v, scroll)
	var bw := 60.0
	var bh := minf(22.0, wall_h - 4.0)
	var by := top - 8.0 - bh
	var x := -fposmod(scroll + 54.0, 108.0)
	var k := floori((scroll + 54.0) / 108.0)
	while x < size.x + 12.0:
		if absf(x + 6.0 - mid) > bw * 0.5 + 12.0:
			_wall_banner(ci, Rect2(roundf(x), wt + win_h + 2.0, 12.0, minf(18.0, top - 9.0 - wt - win_h - 2.0)), a, k % 2 == 0)
		x += 108.0
		k += 1
	if bh >= 12.0:
		_board_digital(ci, Rect2(mid - bw * 0.5, by, bw, bh), a, Color("6b7384"))

## A team banner hanging on the wall: the team's colour (or its trim), a notched foot, the logo.
static func _wall_banner(ci: CanvasItem, r: Rect2, a: Dictionary, main: bool) -> void:
	if r.size.y < 8.0:
		return
	var fill: Color = a.main if main else a.trim
	var edge: Color = a.trim if main else a.main
	ci.draw_rect(Rect2(r.position.x + 1, r.position.y + 1, r.size.x, r.size.y), Color(0, 0, 0, 0.18))
	ci.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, r.size.y - 2), fill)
	ci.draw_rect(Rect2(r.position.x, r.end.y - 2, 4, 2), fill)
	ci.draw_rect(Rect2(r.end.x - 4, r.end.y - 2, 4, 2), fill)
	ci.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), edge)
	if r.size.y >= 14.0:
		TeamLogo.draw_in(ci, Rect2(r.position.x + 1, r.position.y + 2, r.size.x - 2, r.size.x - 2), a.home)

## A college's digital scoreboard: framed, a black face, HOME and GUEST, big amber digits, the
## clock in red between them.
static func _board_digital(ci: CanvasItem, r: Rect2, a: Dictionary, frame: Color) -> void:
	ci.draw_rect(Rect2(r.position + Vector2(1, 2), r.size), Color(0, 0, 0, 0.3))
	ci.draw_rect(r, frame)
	var f := r.grow(-1)
	ci.draw_rect(f, Color("0a0d14"))
	ci.draw_rect(Rect2(f.position.x, f.position.y, f.size.x * 0.5 - 8, 2), a.main)
	ci.draw_rect(Rect2(f.get_center().x + 8, f.position.y, f.size.x * 0.5 - 8, 2), Color("8b9bc2"))
	var big := 2 if f.size.y >= 19.0 else 1
	tiny(ci, f.position.x + 3, f.position.y + 4, "HOME", WHITE)
	tiny(ci, f.end.x - 3 - tiny_w("GUEST"), f.position.y + 4, "GUEST", WHITE)
	var dy := f.position.y + 10.0
	tiny(ci, f.position.x + 3, dy, "0", AMBER, big)
	tiny(ci, f.end.x - 3 - tiny_w("0", big), dy, "0", AMBER, big)
	var clock := "8:00"
	tiny(ci, f.get_center().x - tiny_w(clock) * 0.5, dy, clock, SCORE_RED)
	if f.size.y >= 19.0:
		tiny(ci, f.get_center().x - tiny_w("P1") * 0.5, dy + 6, "P1", Color(AMBER, 0.8))

## Level 2: a big tournament facility. A tall ceiling of steel trusses and professional light rigs,
## a line of team flags, concrete columns between dark wall panels, an upper concourse with its
## railing along the top of the bleachers, two tournament banners and the large scoreboard.
static func _tournament(ci: CanvasItem, v: PoolView, t: float, size: Vector2, a: Dictionary, top: float, scroll: float) -> void:
	var wall_h := minf(24.0, roundf(top * 0.45))
	var wt := top - wall_h
	ci.draw_rect(Rect2(0, 0, size.x, wt), Color("141b30"))
	var ty := maxf(2.0, wt - 30.0)
	_truss(ci, size, ty, scroll)
	_rigs(ci, size, ty + 5.0, top, scroll, 120.0, 0.0)
	_flags(ci, size, ty + 7.0 if wt - ty > 18.0 else -100.0, scroll, a)
	# the wall: panels between concrete columns
	ci.draw_rect(Rect2(0, wt, size.x, wall_h), Color("1e2a4a"))
	# the elevated sections: an upper tier of seating along the wall, in the dark
	_upper_tier(ci, Rect2(0, wt + 2.0, size.x, top - 8.0 - (wt + 2.0)), a, t, scroll, Color("141c33"))
	var cx := -fposmod(scroll + 72.0, 144.0)
	while cx < size.x + 8.0:
		ci.draw_rect(Rect2(roundf(cx), ty + 5.0, 6, top - ty - 5.0), Color("4f5972"))
		ci.draw_rect(Rect2(roundf(cx), ty + 5.0, 1, top - ty - 5.0), Color("6f7a96"))
		cx += 144.0
	# the upper concourse along the top of the bleachers: its walkway and railing
	ci.draw_rect(Rect2(0, top - 4.0, size.x, 4.0), Color("2a3556"))
	ci.draw_rect(Rect2(0, top - 7.0, size.x, 1), SILVER)
	# the large scoreboard, the tournament banners either side
	var mid := _mid(v, scroll)
	var bw := 84.0
	var bh := minf(28.0, top - 8.0 - (ty + 6.0))
	var by := top - 8.0 - bh
	if bh >= 14.0:
		_board_big(ci, Rect2(mid - bw * 0.5, by, bw, bh), a, t)
	var tb := ("%s TOURNAMENT" % String(a.conf)) if String(a.conf) != "" else "TOURNAMENT"
	var w := clampf(Deck.text_w(tb) + 10.0, 66.0, 92.0)
	for e in [-1.0, 1.0]:
		var r := Rect2(roundf(mid + e * (bw * 0.5 + 8.0 + w * 0.5) - w * 0.5), top - 19.0, w, 10.0)
		if r.position.y < wt:
			continue
		ci.draw_rect(Rect2(r.position + Vector2(1, 1), r.size), Color(0, 0, 0, 0.3))
		ci.draw_rect(r, NAVY)
		ci.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), GOLD)
		ci.draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), GOLD)
		var s := tb if Deck.text_w(tb) <= w - 4 else "TOURNAMENT"
		Deck.text(ci, r.position.x, r.get_center().y, Deck.fit(s, w - 4), 8, GOLD, "caps", 1, w, true)

## A line of team flags on a wire across the ceiling, the home team's every fourth.
static func _flags(ci: CanvasItem, size: Vector2, y: float, scroll: float, a: Dictionary) -> void:
	if y < 0.0:
		return
	ci.draw_rect(Rect2(0, y, size.x, 1), Color("6a7190"))
	var step := 36.0
	var x := -fposmod(scroll, step)
	var k := floori(scroll / step)
	while x < size.x:
		var c1: Color
		var c2: Color
		if posmod(k, 4) == 0:
			c1 = a.main
			c2 = a.trim
		else:
			var p: Array = FLAG_PAIRS[_h(k, 3) % FLAG_PAIRS.size()]
			c1 = Color(String(p[0]))
			c2 = Color(String(p[1]))
		var fx := roundf(x) + 6.0
		ci.draw_rect(Rect2(fx, y + 1, 6, 6), c1)
		ci.draw_rect(Rect2(fx, y + 2, 6, 1), c2)
		ci.draw_rect(Rect2(fx, y + 7, 2, 2), c1)
		ci.draw_rect(Rect2(fx + 4, y + 7, 2, 2), c1)
		x += step
		k += 1

## A large electronic scoreboard: a steel frame, a video strip running along its top, the two
## teams' panels, big amber digits and a red clock.
static func _board_big(ci: CanvasItem, r: Rect2, a: Dictionary, t: float) -> void:
	ci.draw_rect(Rect2(r.position + Vector2(1, 2), r.size), Color(0, 0, 0, 0.35))
	ci.draw_rect(r, Color("8b9bc2"))
	ci.draw_rect(r.grow(-1), Color("3a4058"))
	var f := r.grow(-2)
	ci.draw_rect(f, Color("080b12"))
	# the video strip
	ci.draw_rect(Rect2(f.position.x + 1, f.position.y + 1, f.size.x - 2, 2), Color(a.main, 0.6))   # (a steady strip)
	var py := f.position.y + 4.0
	var ph := f.size.y - 5.0
	var pw := 26.0
	ci.draw_rect(Rect2(f.position.x + 1, py, pw, ph), Color(a.main, 0.35))
	ci.draw_rect(Rect2(f.end.x - 1 - pw, py, pw, ph), Color("1b2648"))
	tiny(ci, f.position.x + 1 + (pw - tiny_w("HOME")) * 0.5, py + 1, "HOME", WHITE)
	tiny(ci, f.end.x - 1 - pw + (pw - tiny_w("GUEST")) * 0.5, py + 1, "GUEST", WHITE)
	var big := 2 if ph >= 17.0 else 1
	tiny(ci, f.position.x + 1 + (pw - tiny_w("00", big)) * 0.5, py + 7, "00", AMBER, big)
	tiny(ci, f.end.x - 1 - pw + (pw - tiny_w("00", big)) * 0.5, py + 7, "00", AMBER, big)
	var cx := f.get_center().x
	tiny(ci, cx - tiny_w("8:00") * 0.5, py + 1, "8:00", SCORE_RED)
	tiny(ci, cx - tiny_w("PER") * 0.5, py + 8, "PER", Color(WHITE, 0.8))
	tiny(ci, cx - tiny_w("1") * 0.5, py + 14, "1", AMBER)

## Level 3: the national championship venue. The vaulted roof and its light rig; the centre-hung
## scoreboard over midfield, the program's championship banners either side (two team banners if
## it hasn't won one); a row of lit suites above the seating and the LED ribbon along its front.
static func _championship(ci: CanvasItem, v: PoolView, t: float, size: Vector2, a: Dictionary, top: float, scroll: float) -> void:
	var vault := [Color("0a0f22"), Color("0d1329"), Color("111934"), Color("151e3e")]
	for i in 4:
		var y0 := roundf(top * i / 4.0)
		ci.draw_rect(Rect2(0, y0, size.x, roundf(top * (i + 1) / 4.0) - y0), vault[i])
	var ry := maxf(2.0, top - 56.0)
	# the upper bowl, packed: dark navy seating full of the program's colours, under the rig
	var ub := Rect2(0, ry + 7.0, size.x, top - 14.0 - (ry + 7.0))
	_upper_tier(ci, ub, a, t, scroll, Color("0d1430"))
	_truss(ci, size, ry, scroll)
	_rigs(ci, size, ry + 5.0, top - 15.0, scroll, 96.0, 0.0)
	# the suites: a band of lit glass boxes over the top row, gold above and below
	var sy := top - 13.0
	ci.draw_rect(Rect2(0, sy, size.x, 8.0), Color("0f1633"))
	var wx := -fposmod(scroll, 24.0)
	while wx < size.x:   # (evenly lit glass)
		ci.draw_rect(Rect2(roundf(wx) + 2, sy + 2, 20, 4), Color("ffd98a", 0.3))
		wx += 24.0
	ci.draw_rect(Rect2(0, sy, size.x, 1), GOLD)
	ci.draw_rect(Rect2(0, sy + 7.0, size.x, 1), Color(GOLD, 0.6))
	# the centre-hung scoreboard and the banners either side of it
	var mid := _mid(v, scroll)
	var jw := 76.0 if size.x >= 300.0 else 64.0
	var jb := top - 9.0   # (hung in front of the suites, clear of the ribbon)
	var jh := minf(34.0, jb - (ry + 9.0))
	var jx := mid - jw * 0.5
	var titles: Array = a.titles
	var hang := ry + 4.0
	var foot := top - 8.0
	if titles.is_empty():
		for e in [-1.0, 1.0]:
			_team_banner(ci, Vector2(roundf(mid + e * (jw * 0.5 + 24.0)), foot), a, true, hang)
	else:
		for i in titles.size():
			var e := -1.0 if i % 2 == 0 else 1.0
			var off := jw * 0.5 + 10.0 + 23.0 + floorf(i / 2.0) * 54.0
			_title_banner(ci, Vector2(roundf(mid + e * off), foot), titles[i], a, hang)
	if jh >= 12.0:
		_jumbotron(ci, Rect2(jx, jb - jh, jw, jh), a, t, hang)
	# the LED ribbon along the front of the seating: one steady line in the team's colour
	ci.draw_rect(Rect2(0, top - 5.0, size.x, 5.0), LED_EDGE)
	ci.draw_rect(Rect2(0, top - 4.0, size.x, 3.0), LED_BG)
	ci.draw_rect(Rect2(0, top - 3.0, size.x, 1), Color(a.main, 0.6))

## The centre-hung scoreboard: a four-sided box on cables from the rig (its front and two angled
## sides), gold-trimmed, the program's logo and CHAMPIONSHIP on its screen, an LED ring under it.
static func _jumbotron(ci: CanvasItem, r: Rect2, a: Dictionary, t: float, hang: float) -> void:
	r = Rect2(r.position.round(), r.size.round())
	for e in [0.25, 0.75]:   # its cables
		ci.draw_rect(Rect2(roundf(r.position.x + r.size.x * e), hang, 1, r.position.y - hang), Color(SILVER, 0.5))
	ci.draw_rect(Rect2(r.position.x - 1, r.position.y - 3, r.size.x + 2, 3), Color("2a3350"))   # the cap
	ci.draw_rect(Rect2(r.position.x - 1, r.position.y - 3, r.size.x + 2, 1), GOLD)
	var side := 5.0
	ci.draw_rect(Rect2(r.position.x, r.position.y, side, r.size.y), Color("161d3c"))
	ci.draw_rect(Rect2(r.end.x - side, r.position.y, side, r.size.y), Color("10162e"))
	ci.draw_rect(Rect2(r.position.x + 1, r.position.y + 2, side - 2, r.size.y - 5), Color(a.main, 0.35))
	ci.draw_rect(Rect2(r.end.x - side + 1, r.position.y + 2, side - 2, r.size.y - 5), Color(a.main, 0.25))
	var face := Rect2(r.position.x + side, r.position.y, r.size.x - side * 2.0, r.size.y)
	ci.draw_rect(face, GOLD)
	var scr := face.grow(-1)
	ci.draw_rect(scr, Color("0a1030"))
	var tw := "CHAMPIONSHIP"
	var text_room := scr.size.y >= 24.0 and Deck.text_w(tw) <= scr.size.x - 2
	var lh := scr.size.y - (11.0 if text_room else 4.0)
	TeamLogo.draw_in(ci, Rect2(scr.position.x + 2, scr.position.y + 2, scr.size.x - 4, lh), a.home)
	if text_room:
		Deck.text(ci, scr.position.x, scr.end.y - 5.0, tw, 8, GOLD, "caps", 1, scr.size.x, true)
	# the LED ring under it: steady
	ci.draw_rect(Rect2(r.position.x, r.end.y, r.size.x, 3), LED_BG)
	ci.draw_rect(Rect2(r.position.x + 1, r.end.y + 1, r.size.x - 2, 1), Color(a.glow, 0.7))

## A steel truss across the roof: two chords, its web a zigzag of pixels.
static func _truss(ci: CanvasItem, size: Vector2, y: float, scroll: float) -> void:
	ci.draw_rect(Rect2(0, y, size.x, 1), STEEL)
	ci.draw_rect(Rect2(0, y + 4, size.x, 1), STEEL)
	var x := -fposmod(scroll, 8.0)
	var k := floori(scroll / 8.0)
	while x < size.x:
		for j in 3:
			var dy := j if posmod(k, 2) == 0 else 2 - j
			ci.draw_rect(Rect2(roundf(x) + j * 2, y + 1 + dy, 2, 1), Color("2a2f44"))
		x += 8.0
		k += 1

## Professional light rigs hung under a truss every `step` px: a bar of three lamps each, their
## stepped cones of light falling to `top`.
static func _rigs(ci: CanvasItem, size: Vector2, y: float, top: float, scroll: float, step: float, alpha: float) -> void:
	var x := -fposmod(scroll + step * 0.5, step)
	while x < size.x + 16.0:
		var lx := roundf(x)
		ci.draw_rect(Rect2(lx - 8, y, 17, 1), Color("6a7190"))
		for j in 3:
			var px := lx - 7 + j * 6
			ci.draw_rect(Rect2(px, y + 1, 4, 2), Color("8a91ad"))
			ci.draw_rect(Rect2(px, y + 3, 4, 1), LIGHT)
		var by := y + 4.0
		var w := 15.0
		while alpha > 0.0 and by < top:
			ci.draw_rect(Rect2(lx - floorf(w * 0.5), by, w, 4), Color(LIGHT, alpha))
			by += 4.0
			w += 4.0
		x += step

## A team banner hanging from the truss (`hang`) to just over the stands (`foot`: its foot's middle).
static func _team_banner(ci: CanvasItem, foot: Vector2, a: Dictionary, grand: bool, hang: float) -> void:
	var w := 30.0 if grand else 24.0
	var h := minf(34.0 if grand else 28.0, foot.y - hang - 2.0)
	if h < 12.0:
		return
	var r := Rect2(foot.x - w * 0.5, foot.y - h, w, h)
	var edge: Color = GOLD if grand else a.trim
	ci.draw_rect(Rect2(r.position.x + 4, hang, 1, r.position.y - hang), Color(SILVER, 0.5))   # (its wires)
	ci.draw_rect(Rect2(r.end.x - 5, hang, 1, r.position.y - hang), Color(SILVER, 0.5))
	ci.draw_rect(r.grow(1), edge)
	ci.draw_rect(r, a.main)
	ci.draw_rect(Rect2(r.position.x, r.end.y - 4, w, 1), edge)
	if h >= 18.0:
		TeamLogo.draw_in(ci, Rect2(r.position.x + 1, r.end.y - 4 - 14, w - 2, 13), a.home)
	if grand and h >= 30.0:
		Deck.text(ci, r.position.x, r.position.y + 5, Deck.fit(String(a.mascot), w - 2, 8, "body"), 8, a.ink, "body", 1, w, true)

## A title banner: NCSA in gold, a conference in silver; the title and its years.
static func _title_banner(ci: CanvasItem, foot: Vector2, title: Dictionary, a: Dictionary, hang: float) -> void:
	var w := 46.0
	var h := minf(40.0, foot.y - hang - 2.0)
	if h < 12.0:
		return
	var nat := bool(title.nat)
	var edge := GOLD if nat else SILVER
	var r := Rect2(foot.x - w * 0.5, foot.y - h, w, h)
	ci.draw_rect(Rect2(r.position.x + 6, hang, 1, r.position.y - hang), Color(SILVER, 0.5))
	ci.draw_rect(Rect2(r.end.x - 7, hang, 1, r.position.y - hang), Color(SILVER, 0.5))
	ci.draw_rect(r.grow(1), edge)
	ci.draw_rect(r, a.deep)
	ci.draw_rect(Rect2(r.position.x + 2, r.position.y + 2, w - 4, 1), edge)
	ci.draw_rect(Rect2(r.position.x + 2, r.end.y - 3, w - 4, 1), edge)
	var champs := "CHAMPIONS" if Deck.text_w("CHAMPIONS", 8, "body") <= w - 4 else "CHAMPS"
	# (what fits, the title and its years always: a short banner drops CHAMPIONS, never the title)
	var room := int((r.size.y - 4.0) / 7.0)
	var lines: Array = [String(title.label), champs, years_text(title.years)] if room >= 3 else [String(title.label), years_text(title.years)]
	var y := r.end.y - 7.0 - 7.0 * (lines.size() - 1)
	if room < 2:
		lines = [String(title.label)]
		y = r.get_center().y
	for i in lines.size():
		var col := edge if String(lines[i]) != champs else WHITE
		Deck.text(ci, r.position.x + 1, y, Deck.fit(lines[i], w - 2, 8, "body"), 8, col, "body", 1, w - 2, true)
		y += 7.0
	if nat and r.size.y >= 36.0:   # a star on the national banner
		var c := Vector2(r.get_center().x, r.position.y + 7)
		ci.draw_rect(Rect2(c.x - 3, c.y - 1, 7, 2), GOLD)
		ci.draw_rect(Rect2(c.x - 1, c.y - 3, 3, 6), GOLD)

## After the fans (never hiding one): Levels 2-3's seating kept a little dark (the light's on the
## pool), a shade over the upper rows; Level 3 also an occasional camera flash in the stands (`t`;
## none with Reduce Motion). No light shafts or washes.
static func draw_over_stands(ci: CanvasItem, size: Vector2, a: Dictionary, top: float, bottom: float, scroll: float, t: float = 0.0) -> void:
	if a.is_empty():
		return
	var lv := int(a.lv)
	var y0 := maxf(0.0, top)
	var h := bottom - y0
	if lv < 2 or h <= 0.0:
		return
	# the darker seating: the back rows in shade, a step at a time
	for k in 3:
		var yk := top + k * 8.0
		if yk + 8.0 > y0:
			ci.draw_rect(Rect2(0, maxf(y0, yk), size.x, yk + 8.0 - maxf(y0, yk)), Color(0.0, 0.01, 0.06, 0.16 - k * 0.05))
	if lv < 3:
		return
	flashes(ci, size, a, y0, bottom, t)

## Camera flashes in a band of the stands (y0 .. y1): a few seats lighting up white for a beat,
## a different few every beat. Level 3 only.
static func flashes(ci: CanvasItem, size: Vector2, a: Dictionary, y0: float, y1: float, t: float) -> void:
	if bool(a.get("calm", false)) or y1 - y0 < 4.0 or int(a.get("lv", 0)) < 3:
		return
	var beat := floori(t * 4.0)
	for i in 2:   # (a camera now and then: an occasional flash, never a sparkle field)
		var hsh := _h(beat * 5 + i, 613)
		if hsh > 380:
			continue
		var p := Vector2(float((hsh * 41 + i * 157) % int(maxf(1.0, size.x))), y0 + float((hsh * 7 + i * 23) % int(maxf(1.0, y1 - y0)))).floor()
		if fposmod(t * 4.0, 1.0) < 0.35:
			ci.draw_rect(Rect2(p.x - 1, p.y, 3, 1), Color(1, 1, 1, 0.9))
			ci.draw_rect(Rect2(p.x, p.y - 1, 1, 3), Color(1, 1, 1, 0.9))

# ------------------------------------------------------------------ FOREGROUND: the water's edge
## The water's floor art: the coping round it (three pixels, each level's own tiles) and Level 3's
## logo on the pool floor. (The water itself and the light on it: WaterArt.)
static func draw_water(ci: CanvasItem, v: PoolView, t: float, size: Vector2, a: Dictionary, wr: Rect2, pool: PoolDef) -> void:
	if a.is_empty():
		return
	var cop: Array = look(a).coping
	_ring(ci, wr.grow(3), 1, Color(String(cop[0])))
	_ring(ci, wr.grow(2), 1, Color(String(cop[1])))
	_ring(ci, wr.grow(1), 1, Color(String(cop[2]), 0.85))
	if floor_logo(a):
		_floor_mark(ci, v, t, a, pool)

## A pixel ring (or disc, `inner` 0) round `c`: between radii `inner` and `outer`, row by row.
static func _disc(ci: CanvasItem, c: Vector2, outer: float, inner: float, col: Color) -> void:
	var R := int(outer)
	for dy in range(-R, R + 1):
		var xo := floorf(sqrt(maxf(0.0, outer * outer - dy * dy)))
		var xi := floorf(sqrt(maxf(0.0, inner * inner - dy * dy))) if absf(dy) < inner else -1.0
		if xi < 0.0:
			ci.draw_rect(Rect2(c.x - xo, c.y + dy, xo * 2.0 + 1.0, 1), col)
		else:
			ci.draw_rect(Rect2(c.x - xo, c.y + dy, xo - xi, 1), col)
			ci.draw_rect(Rect2(c.x + xi + 1.0, c.y + dy, xo - xi, 1), col)

## THE CHAMPIONSHIP MARK (Level 3 alone): the program's logo painted on the pool floor at
## midfield, seen through the water: its own proportions and pixels (the artwork file, or the
## template at a whole-number scale), LOGO_M wide at any zoom, inside a painted medallion of tile
## line rimmed in gold, tinted by the water over it, a faint shadow under it.
static func _floor_mark(ci: CanvasItem, v: PoolView, t: float, a: Dictionary, pool: PoolDef) -> void:
	var c := v.to_screen(Vector2(Geo.HALF, Geo.GOAL_Y))
	var target := clampi(int(LOGO_M * v.sx()), 12, LOGO_PX)
	var tex := TeamLogo.art(a.home, Vector2i(target, target))
	var dim: Vector2
	if tex == null:
		tex = TeamLogo.texture(a.home)
		var k := maxi(1, target / tex.get_width())
		dim = Vector2(tex.get_width(), tex.get_height()) * k
	else:
		dim = Vector2(tex.get_width(), tex.get_height())
	var r := Rect2((c - dim * 0.5).floor(), dim)
	if c.x + dim.x < 0 or c.x - dim.x > ci.get_viewport_rect().size.x * 4.0:
		return
	# the medallion: a painted disc of tile line round it, rimmed in gold, in whole pixels
	var pad := maxf(3.0, roundf(v.sx() * 0.2))
	var rad := floorf(maxf(dim.x, dim.y) * 0.5 * 1.2 + pad)
	var cc := r.get_center().floor()
	_disc(ci, cc, rad - 2.0, 0.0, Color(pool.water_deep.darkened(0.15), 0.35))
	_disc(ci, cc, rad, rad - 2.0, Color(pool.tile_line, 0.9))
	_disc(ci, cc, rad - 2.0, rad - 3.0, Color(GOLD, 0.35))
	_disc(ci, cc, rad + 1.0, rad, Color(GOLD, 0.2))
	# its shadow on the floor, then the logo through the water (tinted towards it, never opaque)
	ci.draw_texture_rect(tex, Rect2(r.position + Vector2(1, 1), dim), false, Color(pool.water_deep.darkened(0.55), 0.25))
	var tint := Color.WHITE.lerp(pool.water_shine, 0.25)
	tint.a = 0.42
	ci.draw_texture_rect(tex, r, false, tint)
