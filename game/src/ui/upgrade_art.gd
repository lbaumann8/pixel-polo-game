class_name UpgradeArt
extends RefCounted
## The Visual Upgrades gallery's six little scenes, drawn in whole pixels in a box (`r`, about
## 96 x 62): `t` the clock (it steps, so nothing slides smoothly), c1 / c2 your team's colours.
## `us` / `them`: your team and its rival (VisualUpgrades.preview_rival_id), for their logos and the
## rival's colours; without them a plain shield stands in. Card art only: the page behind a card
## previews the real effects (upgrade_detail.gd).

## One line a category, on its card and its page.
const TAGS := {
	"goal": "Turn every goal into a spectacle.",
	"crowd": "Pack the stands and raise the roof.",
	"arena": "Build your home-pool advantage.",
	"broadcast": "Make every game look like prime time.",
	"pregame": "Make a grand entrance every game.",
	"scoreboard": "Put every game up on the big board.",
}

const WATER := Color("1b6fd0")
const WATER_HI := Color("6fc8ff")
const DARK := Color("081a44")
const WHITE := Color("f2f2e9")
const GOLD_HI := Color("ffe98a")
const CONFETTI := [Color("ff5a5a"), Color("ffcf3f"), Color("5fe0ff"), Color("7dff8a"), Color("f2f2e9")]

## `lv`: the level to show, as the category's page numbers it (VisualUpgrades.worn: GOAL 1 CLASSIC ..
## 4 FIRE BLAST, ARENA 1 CLASSIC POOL .. 4 CHAMPIONSHIP, the others 1 .. top); 0 its top level.
static func draw(ci: CanvasItem, id: String, r: Rect2, t: float, c1: Color, c2: Color, us: PoloTeam = null, them: PoloTeam = null, lv: int = 0) -> void:
	r = Rect2(r.position.floor(), r.size.floor())
	ci.draw_rect(r, DARK)
	var f := int(t * 8.0)
	if lv <= 0:
		lv = VisualUpgrades.top(id)
	match id:
		"goal":
			_goal(ci, r, f, c1, lv - 1)
		"crowd":
			_crowd(ci, r, f, c1, c2, lv)
		"arena":
			if lv - 1 >= VisualUpgrades.ARENA_CHAMPIONSHIP:
				_arena(ci, r, f, us, c1, c2)
			else:
				_arena_level(ci, r, t, lv - 1, us)
		"broadcast":
			_broadcast(ci, r, f, c1, c2, us, them, lv)
		"pregame":
			_pregame(ci, r, f, c1, c2, us, them, lv)
		"scoreboard":
			_scoreboard(ci, r, f, c1, c2, us, them, lv)

## POOL ARENA's lower levels on a card: the level's own little arena (arena_icon), drawn twice the
## size in whole pixels (an odd pixel at the edge is left as the scene's dark).
static func _arena_level(ci: CanvasItem, r: Rect2, t: float, lvl: int, us: PoloTeam) -> void:
	var logical := Vector2(floorf(r.size.x / 2.0), floorf(r.size.y / 2.0))
	ci.draw_set_transform(r.position, 0.0, Vector2(2, 2))
	arena_icon(ci, Rect2(Vector2.ZERO, logical), lvl, t, us)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func _box(ci: CanvasItem, r: Rect2, x: float, y: float, w: float, h: float, col: Color) -> void:
	ci.draw_rect(Rect2(r.position + Vector2(x, y), Vector2(w, h)), col)

## Water up to the box's bottom from `y`, its top edge rippling.
static func _water(ci: CanvasItem, r: Rect2, y: float, f: int) -> void:
	_box(ci, r, 0, y, r.size.x, r.size.y - y, WATER)
	var x := -((f / 2) % 8)
	while x < r.size.x:
		_box(ci, r, maxf(x, 0), y, minf(4, r.size.x - maxf(x, 0)), 1, WATER_HI)
		x += 8

## A team's mark in the 12 x 14 a shield takes: its real logo, or (no team) the shield in c1 / c2.
static func _mark(ci: CanvasItem, r: Rect2, x: float, y: float, team: PoloTeam, c1: Color, c2: Color) -> void:
	if team == null:
		_shield(ci, r, x, y, c1, c2)
	else:
		TeamLogo.draw_in(ci, Rect2(r.position + Vector2(x, y), Vector2(12, 14)), team)

static func _shield(ci: CanvasItem, r: Rect2, x: float, y: float, c1: Color, c2: Color) -> void:
	_box(ci, r, x, y, 12, 10, WHITE)
	_box(ci, r, x + 1, y + 10, 10, 2, WHITE)
	_box(ci, r, x + 3, y + 12, 6, 2, WHITE)
	_box(ci, r, x + 1, y + 1, 10, 9, c1)
	_box(ci, r, x + 3, y + 10, 6, 2, c1)
	_box(ci, r, x + 4, y + 3, 4, 5, c2)

## A shot going in, then the celebration you've equipped over the goal (`celeb` 0 CLASSIC: the
## splash; 1 CONFETTI POPPERS; 2 WATER EXPLOSION; 3 GOALPOST FIRE BLAST), as a match shows it.
static func _goal(ci: CanvasItem, r: Rect2, f: int, c1: Color, celeb: int = 3) -> void:
	var w := r.size.x
	var h := r.size.y
	_box(ci, r, 0, 0, w, 40, Color("0f2f78"))
	# the net, the posts, the bar
	var gx := w - 44
	for i in 7:
		_box(ci, r, gx + i * 6, 12, 1, 28, Color(1, 1, 1, 0.3))
	for i in 5:
		_box(ci, r, gx, 12 + i * 6, 38, 1, Color(1, 1, 1, 0.3))
	_box(ci, r, gx - 2, 9, 42, 3, WHITE)
	_box(ci, r, gx - 2, 9, 3, 33, WHITE)
	_box(ci, r, gx + 37, 9, 3, 33, WHITE)
	_water(ci, r, 40, f)
	var posts := [gx - 1.0, gx + 38.0]
	if celeb >= 1:   # the poppers / cannons / burners on the back posts
		for px: float in posts:
			_box(ci, r, px - 1, 5, 3, 4, Color("8fa3bf") if celeb >= 2 else CONFETTI[0])
	# the shot: a ball on its way in, its trail, then the celebration
	var step := f % 24
	var bx := 6.0 + minf(step, 12) * 5.0
	var by := 32.0 - sin(minf(step, 12) / 12.0 * PI) * 10.0
	if step < 12:
		for k in 3:
			_box(ci, r, bx - 6 - k * 5, by + 2 + k, 3, 1, Color(WATER_HI, 0.8 - k * 0.25))
	_box(ci, r, bx + 1, by, 4, 6, Color("ffd23f"))
	_box(ci, r, bx, by + 1, 6, 4, Color("ffd23f"))
	_box(ci, r, bx + 2, by + 1, 2, 1, WHITE)
	if step >= 12:
		var k2 := step - 12
		for i in 6:   # the splash
			_box(ci, r, gx + 8 + i * 5, 38 - absi((i * 3 + k2) % 9), 2, 2, WATER_HI)
		match celeb:
			1:   # CONFETTI POPPERS: a fan of confetti from each post, drifting down
				for s in 2:
					var side := -1.0 if s == 0 else 1.0
					for i in 9:
						var spread := (1.0 + i * 0.9) * minf(k2, 4) / 4.0
						var px: float = posts[s] + side * spread * (1.4 if s == 0 else 0.5)
						var py := 5.0 - (6.0 + (i * 5) % 11) * minf(k2, 3) / 3.0 + maxf(0, k2 - 3) * 2.2
						if py >= 0 and py < 40:
							_box(ci, r, clampf(px, 0, w - 2), py, 2, 1 + (i + k2) % 2, CONFETTI[(i + s) % 5])
			2:   # WATER EXPLOSION: two thick jets arcing up and out, raining back down
				for s in 2:
					var side := -1.0 if s == 0 else 1.0
					var reach := minf(k2, 5) / 5.0
					var fall := maxf(0, k2 - 6) * 2.5
					for i in 16:
						var e := float(i) / 15.0
						if e > reach or (fall > 0.0 and i % 2 == 1):
							continue
						var px: float = posts[s] + side * e * (16.0 if s == 0 else 5.0)
						var py := 4.0 - 14.0 * e + 12.0 * e * e + fall
						if py >= 0 and py < 40:
							_box(ci, r, clampf(px, 0, w - 3), py, 3 if fall == 0.0 else 2, 2, WHITE if i % 3 == 0 else WATER_HI)
			3:   # GOALPOST FIRE BLAST: roaring columns of fire from both posts
				for s in 2:
					var on := k2 < 5 or k2 >= 7
					if not on:
						_box(ci, r, posts[s] + (k2 % 3) - 1, 1, 1, 1, Color("6b6375"))
						continue
					var tall := minf(9.0, 3.0 + k2 * 2.0)
					for y in int(tall):
						var e := float(y) / tall
						var fw := 3 if e < 0.5 else (2 if e < 0.8 else 1)
						var jig := 0 if e < 0.3 else ((y + f + s) % 3) - 1
						var col := WHITE if e < 0.2 else (Color("ffe14d") if e < 0.5 else (Color("ffa01f") if e < 0.8 else Color("f2521c")))
						_box(ci, r, clampf(posts[s] - 1 + jig, 0, w - 3), 4 - y, fw, 1, col)
					for y in 4:   # (the column's foot, on the post)
						_box(ci, r, posts[s] - 1, 5 + y - 4, 3, 1, Color("ffe14d") if y % 2 == 0 else Color("ffa01f"))
		Deck.shadow_text(ci, r.position.x + 5, r.position.y + minf(52.0, h - 8.0), "GOAL!", 16, UI.GOLD, "big")
	_box(ci, r, 3, 44, 7, 4, c1)

## The stands as your CROWD ATMOSPHERE level fills them: 1 SPARSE (a quarter of the seats, fans in
## everyday clothes), 2 FULL (packed, half in your colours, more cheering), 3 MAXIMUM ATMOSPHERE (a
## bouncing student section in the middle, flags waving and a giant flag).
static func _crowd(ci: CanvasItem, r: Rect2, f: int, c1: Color, c2: Color, lv: int = 3) -> void:
	var w := r.size.x
	var h := r.size.y
	_box(ci, r, 0, 0, w, 7, Color("23344f"))   # the roof and its trusses
	for i in int(w / 17.0) + 1:
		_box(ci, r, 4 + i * 17, 7, 1, 4, Color("3f5878"))
	var rows := int((h - 23.0) / 9.0)
	var mid := w * 0.5
	for row in rows:
		var y := 12.0 + row * 9
		_box(ci, r, 0, y + 6, w, 3, Color("13306e").lightened(row * 0.05))
		for i in int(w / 6.0) + 1:
			var x := 1.0 + i * 6 + (row % 2) * 3
			if x > w - 5:
				continue
			var seed := (i * 7 + row * 13) % 17
			if lv <= 1 and seed % 4 != 0:
				continue   # SPARSE: about one seat in four
			var section := lv >= 3 and absf(x + 2 - mid) < w * 0.2
			var period := 7 if lv <= 1 else 5
			var bob := 1 if (i * 3 + row * 5 + f / 2) % period < 2 else 0
			if section:
				bob = 2 if (f / 2 + row) % 4 < 2 else 0   # the student section, all together
			var shirt: Color
			if lv <= 1:
				shirt = CONFETTI[(i * 7 + row) % 5].darkened(0.25)
			elif section:
				shirt = c1 if (i + row) % 4 else c2
			else:
				shirt = c1 if seed % 2 == 0 else (c2 if seed % 5 == 1 else CONFETTI[(i * 7 + row) % 5])
			_box(ci, r, x + 1, y - bob, 3, 3, Color("e0a878") if (i + row) % 4 else Color("8a5a3a"))
			_box(ci, r, x, y + 3 - bob, 5, 3, shirt)
			if lv >= 2 and bob > 0 and (i + row) % 3 == 0:   # arms up
				_box(ci, r, x - 1, y - 2 - bob, 1, 2, Color("e0a878"))
				_box(ci, r, x + 5, y - 2 - bob, 1, 2, Color("e0a878"))
	if lv >= 3:
		for k in 2:   # the flags
			var fx := floorf(w * 0.2) + k * floorf(w * 0.55)
			_box(ci, r, fx, 8, 1, 22, WHITE)
			for i in 7:
				_box(ci, r, fx + 1 + i * 2, 9 + ((i + f / 2) % 4) / 2, 2, 8, c1 if k == 0 else c2)
		# the giant flag, passed over the student section
		var gw := floorf(w * 0.3)
		var gx := floorf(mid - gw * 0.5) + ((f / 4) % 6) - 3
		for i in int(gw / 2.0):
			var wave := ((i + f / 2) % 6) / 3
			_box(ci, r, gx + i * 2, 13 + wave, 2, 9, c1 if i % 6 < 4 else c2)
		_box(ci, r, gx + floorf(gw * 0.5) - 3, 16 + ((f / 2) % 6) / 3, 6, 3, c2)
	elif lv == 2:   # a home banner along the rail
		_box(ci, r, floorf(mid - 18), h - 16, 36, 5, c1)
		_box(ci, r, floorf(mid - 18), h - 16, 36, 1, c2)
	_water(ci, r, h - 11, f)

## A match on TV at your BROADCAST PRESENTATION level: 1 CLASSIC (the board, team marks, scores and
## the clock); 2 GAMEDAY (+ the LIVE tag, logos that pulse, a scoring notice sliding in); 3
## ENHANCED (+ a lower-third: the scorer's portrait and stat line).
static func _broadcast(ci: CanvasItem, r: Rect2, f: int, c1: Color, c2: Color, us: PoloTeam, them: PoloTeam, lv: int = 3) -> void:
	var w := r.size.x
	var h := r.size.y
	_box(ci, r, 0, 0, w, h, Color("123a8a"))
	_water(ci, r, 34, f)
	for i in 3:   # the players in the water
		var px := 16.0 + i * floorf((w - 30) / 3.0) + ((f / 4 + i * 3) % 6)
		_box(ci, r, px, 39 + (i % 2) * 5, 4, 3, c1 if i != 1 else (them.c1 if them != null else c2))
		_box(ci, r, px + 1, 38 + (i % 2) * 5, 2, 1, Color("e0a878"))
	# the scoreboard
	_box(ci, r, 6, 5, w - 12, 25, WHITE if lv >= 2 else Color("8fa3bf"))
	_box(ci, r, 7, 6, w - 14, 23, DARK)
	var mid := 17.5
	var pulse := lv >= 2 and (f / 6) % 4 == 0
	_mark(ci, r, 8, 10 - (1 if pulse else 0), us, c1, c2)
	_mark(ci, r, w - 20, 10 - (1 if pulse else 0), them, c2, c1)
	var home := 3 + (f / 24) % 5
	if lv >= 2:   # LIVE between the scores
		var tag_w := Deck.text_w("LIVE", 8) + 6
		var tag_x := floorf(w * 0.5 - tag_w * 0.5)
		Deck.shadow_text(ci, r.position.x + tag_x - 12, r.position.y + mid, str(home), 16, UI.GOLD, "big")
		Deck.shadow_text(ci, r.position.x + tag_x + tag_w + 3, r.position.y + mid, "2", 16, WHITE, "big")
		_box(ci, r, tag_x, 13, tag_w, 9, Color("ff4040") if (f / 4) % 2 == 0 else Color("a02828"))
		Deck.text(ci, r.position.x + tag_x + 3, r.position.y + mid, "LIVE", 8, WHITE)
	else:   # the plain clock between the scores
		var cx := floorf(w * 0.5)
		Deck.shadow_text(ci, r.position.x + cx - 26, r.position.y + mid, str(home), 16, UI.GOLD, "big")
		Deck.shadow_text(ci, r.position.x + cx + 20, r.position.y + mid, "2", 16, WHITE, "big")
		Deck.text(ci, r.position.x + cx - 16, r.position.y + mid - 4, "Q2", 8, UI.DIM, "caps", HORIZONTAL_ALIGNMENT_CENTER, 32)
		Deck.text(ci, r.position.x + cx - 16, r.position.y + mid + 4, "%d:%02d" % [4 - (f / 60) % 4, 59 - (f / 8) % 60], 8, WHITE, "caps", HORIZONTAL_ALIGNMENT_CENTER, 32)
	if lv == 2:   # a scoring notice, sliding in now and then
		var cyc := f % 48
		if cyc < 32:
			var slide := minf(cyc * 8.0, 54.0)
			_box(ci, r, w - 6 - slide, h - 17, slide, 11, UI.GOLD)
			_box(ci, r, w - 6 - slide, h - 17, 3, 11, c1)
			if slide >= 54.0:
				Deck.text(ci, r.position.x + w - 54, r.position.y + h - 11, "GOAL!", 8, UI.INK)
	elif lv >= 3:   # the lower-third: a portrait and the stat line, sliding in by steps
		var slide := minf((f % 48) * 6.0, w - 12)
		_box(ci, r, 6, h - 21, slide, 13, UI.GOLD)
		_box(ci, r, 6, h - 21, minf(slide, 4), 13, c1)
		if slide >= 16:   # the portrait
			_box(ci, r, 11, h - 20, 9, 11, DARK)
			_box(ci, r, 13, h - 19, 5, 5, Color("e0a878"))
			_box(ci, r, 12, h - 14, 7, 4, c1)
		if slide >= w - 12:
			Deck.text(ci, r.position.x + 23, r.position.y + h - 15, "3 GOALS TODAY", 8, UI.INK)

## The walk out at your PREGAME PRESENTATION level: 1 GAMEDAY (the lit hallway, both logos on the
## glass doors, the venue's sign over them); 2 PRIMETIME (a dark hallway, spotlights sweeping, the
## doors opening on a bright, lit-up pool).
static func _pregame(ci: CanvasItem, r: Rect2, f: int, c1: Color, c2: Color, us: PoloTeam, them: PoloTeam, lv: int = 2) -> void:
	var w := r.size.x
	var h := r.size.y
	var prime := lv >= 2
	var cx := floorf(w * 0.5)
	var top := 12.0   # (under the venue's sign)
	_box(ci, r, 0, 0, w, h, Color("0f1f4a"))
	_box(ci, r, 10, top, w - 20, h - top, Color("cdeeff") if prime else Color("9fdcff"))
	_box(ci, r, 10, h * 0.5, w - 20, h * 0.5, WATER)
	for i in 3:
		_box(ci, r, 10, h * 0.5 + 6 + i * 8, w - 20, 1, WATER_HI)
	for i in 3:   # the light that comes through
		_box(ci, r, cx - 22 + i * 19, top, 6, h - top, Color(1, 1, 1, 0.28 if prime else 0.18))
	# the doors, sliding apart and back, by steps
	var phase := (f / 2) % 40
	var open := float(clampi(phase - 6, 0, 12) if phase < 26 else clampi(38 - phase, 0, 12)) * 2.0
	var dw := cx - 10
	for side in 2:
		var x := 10.0 - open if side == 0 else cx + open
		var vis_x := maxf(x, 0.0)
		var vis_w := minf(x + dw, w) - vis_x
		_box(ci, r, vis_x, top, vis_w, h - top, Color("6fb4e8", 0.82) if not prime else Color("3f6e9e", 0.9))
		_box(ci, r, vis_x, top, vis_w, 1, WHITE)
		for g in 3:   # the glass's shine
			var gx := x + 6 + g * 4
			if gx > 0 and gx < w - 2:
				_box(ci, r, gx, top + 6 + g * 3, 2, 18, Color(1, 1, 1, 0.3))
		var sx := x + dw * 0.5 - 6
		if sx > 1 and sx < w - 13:
			_mark(ci, r, sx, h * 0.5 - 6, us if side == 0 else them, c1 if side == 0 else c2, c2 if side == 0 else c1)
		var hx := x + dw - 4 if side == 0 else x + 2
		if hx > 0 and hx < w - 2:
			_box(ci, r, hx, h * 0.5 - 2, 2, 10, Color("c9d3dd"))
	# the frame, and the venue's sign over the doors
	var wall := Color("0a1128") if prime else Color("23344f")
	_box(ci, r, 0, 0, w, top, wall)
	_box(ci, r, 0, 0, 10, h, wall)
	_box(ci, r, w - 10, 0, 10, h, wall)
	_box(ci, r, cx - 24, 2, 48, 8, UI.GOLD if prime else Color("c9d3dd"))
	_box(ci, r, cx - 23, 3, 46, 6, DARK)
	for i in 5:
		_box(ci, r, cx - 19 + i * 8, 5, 5, 2, (UI.GOLD if prime else WHITE) if (i + f / 3) % 5 != 0 or not prime else c1)
	if prime:   # the spotlights, sweeping the dark hallway
		for k in 2:
			var sweep := sin(f * 0.18 + k * PI) * 0.5 + 0.5
			var sx := 2.0 + k * (w - 10.0)
			for i in 6:
				var bx := sx + (cx - sx) * sweep * (i / 6.0) + (i if k == 0 else -i)
				_box(ci, r, clampf(bx, 0, w - 4), 10 + i * 6, 4, 5, Color(1, 0.95, 0.7, 0.16))
			_box(ci, r, sx, 9, 6, 3, Color("fff6d6"))

## The board over the water at your SCOREBOARD level: 1 CLASSIC (a dark navy board, team marks and
## abbreviations, yellow scores, the quarter and the clock); 2 ENHANCED (double borders, team
## colours, bigger scores); 3 PREMIUM (a silver frame, your colours against a rival's, the clock in
## its own panel, and every so often your score rolling up with a flash).
static func _scoreboard(ci: CanvasItem, r: Rect2, f: int, c1: Color, c2: Color, us: PoloTeam, them: PoloTeam, lv: int = 3) -> void:
	var w := r.size.x
	var h := r.size.y
	_box(ci, r, 0, 0, w, h, Color("123a8a"))
	for i in int(w / 15.0):   # the arena's lights
		_box(ci, r, 8 + i * 15, 3, 3, 2, Color(1, 1, 1, 0.3 if (f / 6 + i) % 3 == 0 else 0.12))
	_water(ci, r, h - 14, f)
	var y := floorf((h - 14.0) * 0.5) - 8.0
	var x0 := floorf((w - 84.0) / 2.0)
	var rival := [them.c1, them.c2] if them != null else [Color("1d4ab8"), UI.GOLD]
	var cyc := f % 40
	var home := 3 + (f / 40) % 6
	var secs := 59 - (f / 8) % 60
	if lv <= 1:   # CLASSIC
		_box(ci, r, x0, y + 2, 84, 16, Scoreboard.INK)
		_box(ci, r, x0 + 1, y + 3, 82, 14, Scoreboard.NAVY)
		for k in 2:
			var px := x0 + 2.0 if k == 0 else x0 + 69.0
			_mark(ci, r, px, y + 3, us if k == 0 else them, c1 if k == 0 else rival[0], c2 if k == 0 else rival[1])
			var tm: PoloTeam = us if k == 0 else them
			var ab := Scoreboard.abbr(tm) if tm != null else ("HOM" if k == 0 else "AWY")
			Deck.text(ci, r.position.x + (x0 + 15.0 if k == 0 else x0 + 50.0), r.position.y + y + 7, ab.substr(0, 3), 8, WHITE, "caps", HORIZONTAL_ALIGNMENT_CENTER, 19)
			Deck.text(ci, r.position.x + (x0 + 15.0 if k == 0 else x0 + 50.0), r.position.y + y + 14, str(home) if k == 0 else "2", 8, UI.GOLD, "caps", HORIZONTAL_ALIGNMENT_CENTER, 19)
		Deck.text(ci, r.position.x + x0 + 34, r.position.y + y + 7, "Q4", 8, UI.DIM, "caps", HORIZONTAL_ALIGNMENT_CENTER, 16)
		Deck.text(ci, r.position.x + x0 + 32, r.position.y + y + 14, ":%02d" % secs, 8, WHITE, "caps", HORIZONTAL_ALIGNMENT_CENTER, 20)
		return
	if lv == 2:   # ENHANCED
		_box(ci, r, x0 - 1, y, 86, 20, WHITE)
		_box(ci, r, x0, y + 1, 84, 18, Scoreboard.EDGE2)
		_box(ci, r, x0 + 1, y + 2, 82, 16, Scoreboard.INK)
		for k in 2:
			var px := x0 + 2.0 if k == 0 else x0 + 58.0
			var fill: Color = Scoreboard.team_fill(c1 if k == 0 else rival[0])
			_box(ci, r, px, y + 3, 24, 14, fill)
			_box(ci, r, px, y + 16, 24, 1, c2 if k == 0 else rival[1])
			_mark(ci, r, px + (1 if k == 0 else 11), y + 3, us if k == 0 else them, c1 if k == 0 else rival[0], c2 if k == 0 else rival[1])
			Deck.text(ci, r.position.x + px + (13 if k == 0 else 0), r.position.y + y + 10, str(home) if k == 0 else "2", 16, UI.GOLD, "big", HORIZONTAL_ALIGNMENT_CENTER, 11)
		Deck.text(ci, r.position.x + x0 + 28, r.position.y + y + 6, "Q4", 8, UI.GOLD, "caps", HORIZONTAL_ALIGNMENT_CENTER, 28)
		Deck.text(ci, r.position.x + x0 + 28, r.position.y + y + 13, ":%02d" % secs, 8, WHITE, "caps", HORIZONTAL_ALIGNMENT_CENTER, 28)
		return
	# PREMIUM
	_box(ci, r, x0 + 1, y + 1, 84, 20, Color(0, 0, 0, 0.35))
	_box(ci, r, x0, y, 84, 20, Scoreboard.SILVER_LO)
	_box(ci, r, x0, y, 84, 1, Scoreboard.SILVER_HI)
	_box(ci, r, x0 + 1, y + 1, 82, 18, Scoreboard.INK)
	# the teams' panels, a shield on each
	for k in 2:
		var px := x0 + 2.0 if k == 0 else x0 + 68.0
		var fill: Color = Scoreboard.team_fill(c1) if k == 0 else (Scoreboard.team_fill(rival[0]) if them != null else rival[0])
		_box(ci, r, px, y + 2, 14, 16, fill)
		_box(ci, r, px, y + 15, 14, 1, c2 if k == 0 else rival[1])
		_mark(ci, r, px + 1, y + 1, us if k == 0 else them, c1 if k == 0 else rival[0], c2 if k == 0 else rival[1])
	# the scores in silver-edged wells, yours going up now and then
	for k in 2:
		var wx := x0 + 17.0 if k == 0 else x0 + 54.0
		_box(ci, r, wx, y + 1, 13, 18, Scoreboard.SILVER)
		_box(ci, r, wx + 1, y + 2, 11, 16, Scoreboard.WELL)
		if k == 0 and cyc < 8:
			_box(ci, r, wx + 1, y + 2, 11, 16, Color(c1, 0.6 * (1.0 - cyc / 8.0)))
		var lift := maxf(0.0, 3.0 - cyc) if k == 0 else 0.0
		Deck.text(ci, r.position.x + wx, r.position.y + y + 10 + lift, str(home) if k == 0 else "2", 16, UI.GOLD, "big", HORIZONTAL_ALIGNMENT_CENTER, 13)
		if k == 0 and cyc < 6:
			_box(ci, r, wx, y + 1, 13, 1, UI.GOLD)
	# the clock's own panel, a pixel proud of the board
	var cx := x0 + 31.0
	_box(ci, r, cx, y - 1, 22, 22, Scoreboard.SILVER_LO)
	_box(ci, r, cx, y - 1, 22, 1, Scoreboard.SILVER_HI)
	_box(ci, r, cx + 1, y, 20, 20, Scoreboard.NAVY)
	_box(ci, r, cx + 2, y + 1, 18, 8, Color("23409a"))
	Deck.text(ci, r.position.x + cx + 2, r.position.y + y + 5, "Q4", 8, UI.GOLD, "caps", HORIZONTAL_ALIGNMENT_CENTER, 18)
	Deck.text(ci, r.position.x + cx, r.position.y + y + 13, ":%02d" % secs, 8, WHITE, "caps", HORIZONTAL_ALIGNMENT_CENTER, 22)

## A Goal Celebration's little scene (`lvl` 0 CLASSIC .. 3 GOALPOST FIRE BLAST, the shop's cards; about
## 28 x 26): the goal on the water, and what happens over it. Whole pixels, the clock stepping.
static func celeb_icon(ci: CanvasItem, r: Rect2, lvl: int, t: float, c1: Color, c2: Color) -> void:
	r = Rect2(r.position.floor(), r.size.floor())
	ci.draw_rect(r, DARK)
	var w := r.size.x
	var h := r.size.y
	var f := int(t * 8.0)
	var wy := h - 6.0                       # the waterline
	var gx := w * 0.5 - 7.0                 # the goal: 14 wide, 8 tall
	var gy := wy - 8.0
	_water(ci, r, wy, f)
	for i in 3:                             # the net
		_box(ci, r, gx + 3 + i * 4, gy + 2, 1, 6, Color(1, 1, 1, 0.3))
	_box(ci, r, gx, gy, 14, 2, WHITE)       # the bar and the posts
	_box(ci, r, gx, gy, 2, 8, WHITE)
	_box(ci, r, gx + 12, gy, 2, 8, WHITE)
	var step := f % 16                      # each loops: 16 frames, two seconds
	match lvl:
		0:   # CLASSIC: the ball in the net, the splash
			_box(ci, r, gx + 6, wy - 4, 3, 3, Color("ffd23f"))
			if step < 8:
				_box(ci, r, gx + 3 - step / 2, wy - 2 - step % 3, 1, 1, WATER_HI)
				_box(ci, r, gx + 11 + step / 2, wy - 2 - (step + 1) % 3, 1, 1, WATER_HI)
		1:   # CONFETTI POPPERS: a popper on each post, a fan of confetti up and drifting down
			_box(ci, r, gx, gy - 3, 2, 3, CONFETTI[0])
			_box(ci, r, gx + 12, gy - 3, 2, 3, CONFETTI[2])
			for i in 10:
				var side := -1.0 if i % 2 == 0 else 1.0
				var px := (gx + 1 if i % 2 == 0 else gx + 13) + side * (1 + (i / 2) * 1.6) * minf(step, 6) / 6.0
				var py := gy - 4 - (2 + (i * 7) % 9) * minf(step, 5) / 5.0 + maxf(0, step - 6) * 0.9
				if py < wy - 1:
					_box(ci, r, clampf(px, 0, w - 2), maxf(py, 0), 1 + (i + step) % 2, 1, CONFETTI[i % 5])
		2:   # WATER EXPLOSION: a water cannon on each post, two thick jets arcing up and out, raining back
			for k in 2:
				var side := -1.0 if k == 0 else 1.0
				var bx := gx + (0.0 if k == 0 else 12.0)
				_box(ci, r, bx, gy - 2, 2, 2, Color("8fa3bf"))
				var reach := minf(step, 6) / 6.0 * 1.3          # how far along its arc the jet has got
				var fall := maxf(0, step - 7) * 1.3             # then it breaks up and drops
				for i in 14:
					var e := float(i) / 10.0
					if e > reach or (fall > 0.0 and i % 2 == 1) or step > 13:
						continue
					var px := bx + side * e * 7.0
					var py := gy - 3 - 20.0 * e + 18.0 * e * e + fall
					if py < wy - 1 and py >= 0:
						var thick := 2 if fall == 0.0 else 1
						_box(ci, r, clampf(px, 0, w - 2), py, thick, thick, WHITE if i % 3 == 0 else WATER_HI)
		3:   # GOALPOST FIRE BLAST: a burner on each post, columns of fire roaring up
			for k in 2:
				var bx := gx + k * 12
				_box(ci, r, bx, gy - 2, 2, 2, Color("8fa3bf"))
				var on := step < 6 or (step >= 8 and step < 10 and k == 0) or (step >= 10 and step < 12 and k == 1) or step >= 13
				if not on:
					for i in 2:   # smoke and an ember after it
						_box(ci, r, bx + (i + step) % 3 - 1, maxf(0, gy - 10 - i * 5 - (step % 4) * 2), 1, 1, Color("ffa01f") if i == 0 else Color("6b6375"))
					continue
				var tall := minf(gy - 3.0, 6.0 + (gy - 9.0) * minf(1.0, float(step % 8 + 1) / 3.0))
				for y in int(tall):
					var e := float(y) / tall
					var fw := 1 if e < 0.25 else (2 if e < 0.75 else 3)
					var jig := 0 if e < 0.4 else ((y + f + k) % 3) - 1
					var col := Color("5f9dff") if e < 0.15 else (WHITE if e < 0.35 else (Color("ffe14d") if e < 0.6 else (Color("ffa01f") if e < 0.85 else Color("f2521c"))))
					_box(ci, r, clampf(bx + 1 - (fw >> 1) + jig, 0, w - 3), gy - 3 - y, fw, 1, col)

# ------------------------------------------------------------------ POOL ARENA
## The gallery card: your home pool as a CHAMPIONSHIP ARENA, in your colours. The vaulted roof and
## its light rig, one title banner, the stands and their LED ribbon, the gold-trimmed deck, and the
## centrepiece: your logo on the pool floor, seen through the water.
static func _arena(ci: CanvasItem, r: Rect2, f: int, team: PoloTeam, c1: Color, c2: Color) -> void:
	var w := r.size.x
	var h := r.size.y
	_box(ci, r, 0, 0, w, 7, Color("0c1126"))     # the vault
	_box(ci, r, 0, 7, w, 8, Color("131b3a"))
	_box(ci, r, 0, 4, w, 1, Color("3a4058"))      # the rig
	for i in 4:   # its lamps and stepped beams
		var lx := 12.0 + i * 24
		_box(ci, r, lx - 2, 5, 5, 1, Color("fff6d6"))
		for k in 3:
			_box(ci, r, lx - 1 - k * 2, 6 + k * 3, 3 + k * 4, 3, Color(1, 0.96, 0.84, 0.07))
	# one title banner at midfield
	var bx := floorf(w * 0.5) - 7
	_box(ci, r, bx - 1, 5, 16, 12, UI.GOLD)
	_box(ci, r, bx, 6, 14, 10, c1.darkened(0.45))
	_box(ci, r, bx + 4, 8, 6, 2, UI.GOLD)
	_box(ci, r, bx + 6, 7, 2, 5, UI.GOLD)
	_box(ci, r, bx + 3, 13, 8, 1, WHITE)
	# the LED ribbon along the front of the upper stands, a slow chase on it
	_box(ci, r, 0, 17, w, 3, Color("070b18"))
	for i in int(w / 4.0):
		var on := posmod(i - f / 2, 12) < 2
		_box(ci, r, 1 + i * 4, 18, 3, 1, c1 if on else Color(c1, 0.25))
	# the stands
	for row in 3:
		var y := 20.0 + row * 5
		_box(ci, r, 0, y, w, 5, Color("141c36"))
		for i in 18:
			var x := 1.0 + i * 6 + (row % 2) * 3
			if x > w - 4:
				continue
			var bob := 1 if (i * 3 + row * 5 + f / 2) % 9 < 2 else 0
			_box(ci, r, x, y + 1 - bob, 4, 3, c1 if (i + row) % 3 == 0 else Color("c9d3dd").darkened(0.2 + row * 0.1))
	_box(ci, r, 0, 35, w, 1, Color("8b9bc2"))
	# the LED far wall, the deck, its stripe and gold trim
	_box(ci, r, 0, 36, w, 4, Color("070b18"))
	_box(ci, r, floorf(w * 0.5) - 12, 37, 24, 2, c1.lightened(0.3))
	_box(ci, r, 0, 40, w, 2, Color("e5e0d1"))
	_box(ci, r, 0, 42, w, 1, c1)
	_box(ci, r, 0, 43, w, 1, UI.GOLD)
	_water(ci, r, 44, f)
	# the centrepiece: the logo on the pool floor, through the water
	var lr := Rect2(r.position + Vector2(floorf(w * 0.5) - 14, 45), Vector2(28, h - 46))
	_box(ci, r, lr.position.x - r.position.x - 2, 45, 32, 1, Color(0.03, 0.32, 0.74, 0.8))
	if team != null:
		var tex := TeamLogo.art(team, Vector2i(lr.size))
		if tex == null:
			tex = TeamLogo.texture(team)
		var dim := Vector2(tex.get_width(), tex.get_height())
		ci.draw_texture_rect(tex, Rect2((lr.get_center() - dim * 0.5).floor(), dim), false, Color(0.85, 0.93, 1.0, 0.45))
	else:
		_shield(ci, r, floorf(w * 0.5) - 6, 46, c1, c2)

## A level's little arena (the page's level cards, about 28 x 26): each its own venue, read at a
## glance. LEVEL 0 sky, a fence, metal bleachers and a concrete deck; LEVEL 1 a lit indoor wall,
## team banners, wooden bleachers and blue-and-white tiles; LEVEL 2 trusses, rigs, flags, a big
## board and sectioned seating; LEVEL 3 the dark vault, gold, the centre-hung board and the floor logo.
static func arena_icon(ci: CanvasItem, r: Rect2, lvl: int, t: float, team: PoloTeam) -> void:
	r = Rect2(r.position.floor(), r.size.floor())
	var c1 := team.c1 if team != null else Color("2f6fe0")
	var c2 := team.c2 if team != null else WHITE
	var w := r.size.x
	var h := r.size.y
	var f := int(t * 8.0)
	match lvl:
		0:
			_box(ci, r, 0, 0, w, 5, Color("5698e0"))           # the sky
			_box(ci, r, 0, 5, w, 5, Color("8fc0f0"))
			_box(ci, r, 3 + (f / 8) % 4, 2, 5, 1, WHITE)        # a cloud
			for i in int(w / 3.0):                              # the tree line
				_box(ci, r, i * 3, 7 + (i * 5) % 3, 3, 4, Color("2f6a3c"))
			_box(ci, r, 9, 1, 10, 5, Color("e8e8e0"))           # the little scoreboard
			_box(ci, r, 10, 2, 8, 3, Color("14181e"))
			_box(ci, r, 11, 3, 2, 1, Color("ff4a3a"))
			_box(ci, r, 15, 3, 2, 1, Color("ff4a3a"))
			_box(ci, r, 11, 6, 1, 4, Color("7d8794"))
			_box(ci, r, 16, 6, 1, 4, Color("7d8794"))
			_box(ci, r, 0, 10, w, 1, Color("c3cad3"))           # the fence
			for i in int(w / 2.0):
				_box(ci, r, i * 2 + (1 if i % 2 == 0 else 0), 11, 1, 1, Color("aeb6c0"))
			_box(ci, r, 0, 12, w, 5, Color("27303c"))           # the metal bleachers
			_box(ci, r, 0, 13, w, 1, Color("e1e5ea"))
			_box(ci, r, 0, 15, w, 1, Color("e1e5ea"))
			_box(ci, r, 0, 17, w, 1, Color("c9ced6"))
			_box(ci, r, 0, 18, w, 2, Color("cfcbc1"))           # the concrete deck, white coping
			_box(ci, r, 0, 20, w, 1, Color("f4f4ee"))
		1:
			_box(ci, r, 0, 0, w, 4, Color("2b3448"))            # the ceiling, its joists and lights
			for i in 3:
				_box(ci, r, 2 + i * 10, 0, 1, 4, Color("aeb5c2"))
				_box(ci, r, 5 + i * 10, 2, 3, 1, Color("fff6d6"))
			_box(ci, r, 0, 4, w, 2, Color("a8d4f2"))            # clerestory windows
			_box(ci, r, 0, 6, w, 6, Color("cdd2da"))            # the block wall
			_box(ci, r, 2, 6, 3, 5, c1)                         # team banners
			_box(ci, r, w - 5, 6, 3, 5, c1)
			_box(ci, r, 2, 6, 3, 1, c2)
			_box(ci, r, w - 5, 6, 3, 1, c2)
			_box(ci, r, 8, 5, 12, 6, Color("6b7384"))           # the digital scoreboard
			_box(ci, r, 9, 6, 10, 4, Color("0a0d14"))
			_box(ci, r, 10, 8, 2, 2, Color("ffb02e"))
			_box(ci, r, 16, 8, 2, 2, Color("ffb02e"))
			_box(ci, r, 0, 11, w, 1, c1)                        # the team stripe
			_box(ci, r, 0, 12, w, 5, Color("1c2d57"))           # the wooden bleachers
			_box(ci, r, 0, 13, w, 1, Color("d9a866"))
			_box(ci, r, 0, 15, w, 1, Color("d9a866"))
			_box(ci, r, 0, 17, w, 1, Color("18234a"))           # the padded wall
			_box(ci, r, 11, 17, 6, 1, c1)
			_box(ci, r, 0, 18, w, 1, Color("eef0f2"))           # white tiles, the blue band
			_box(ci, r, 0, 19, w, 1, Color("2c6bd1"))
			for i in int(w / 4.0):
				_box(ci, r, i * 4, 19, 2, 1, Color("4a86e0"))
			_box(ci, r, 0, 20, w, 1, Color("f6f6f0"))
		2:
			_box(ci, r, 0, 0, w, 7, Color("141b30"))            # the tall ceiling
			_box(ci, r, 0, 1, w, 1, Color("3a4058"))            # a truss
			_box(ci, r, 0, 3, w, 1, Color("3a4058"))
			for i in 3:                                         # the light rigs
				_box(ci, r, 2 + i * 10, 4, 5, 1, Color("fff6d6"))
				_box(ci, r, 1 + i * 10, 5, 7, 2, Color(1, 0.96, 0.84, 0.08))
			var fl := [c1, Color("c8102e"), Color("0b7a3b"), Color("ffd83d"), c1, Color("5b2a86"), Color("f97316")]
			for i in 7:                                         # the team flags
				_box(ci, r, 1 + i * 4, 6, 2, 2, fl[i])
			_box(ci, r, 0, 8, w, 4, Color("1e2a4a"))            # the wall, its columns
			_box(ci, r, 1, 8, 2, 4, Color("4f5972"))
			_box(ci, r, w - 3, 8, 2, 4, Color("4f5972"))
			_box(ci, r, 7, 3, 14, 8, Color("8b9bc2"))           # the big scoreboard
			_box(ci, r, 8, 4, 12, 6, Color("080b12"))
			_box(ci, r, 8, 4, 12, 1, c1.lightened(0.3))
			_box(ci, r, 9, 6, 4, 3, Color(c1, 0.6))
			_box(ci, r, 10, 7, 2, 2, Color("ffb02e"))
			_box(ci, r, 16, 7, 2, 2, Color("ffb02e"))
			_box(ci, r, 0, 11, w, 1, Color("c9d3dd"))           # the concourse rail
			_box(ci, r, 0, 12, w, 5, Color("182036"))           # sectioned seating, a stairway
			for row in 2:
				for i in 9:
					_box(ci, r, 1 + i * 3, 13 + row * 2, 2, 1, c1.darkened(0.15))
			_box(ci, r, 13, 12, 2, 5, Color("7d8597"))
			_box(ci, r, 0, 17, w, 1, Color("24365f"))           # the glass fascia
			_box(ci, r, 0, 18, w, 1, Color("c6ccd5"))           # the grey deck, its dark blue border
			_box(ci, r, 0, 19, w, 1, Color("17306b"))
			_box(ci, r, 0, 20, w, 1, Color("f2f2e9"))
		_:
			_box(ci, r, 0, 0, w, 6, Color("0a0f22"))            # the vault
			_box(ci, r, 0, 6, w, 4, Color("111934"))
			_box(ci, r, 0, 1, w, 1, Color("3a4058"))            # the rig
			for i in 4:
				_box(ci, r, 1 + i * 7, 2, 3, 1, Color("fff6d6"))
			_box(ci, r, 2, 2, 5, 7, UI.GOLD)                    # championship banners
			_box(ci, r, 3, 3, 3, 5, c1.darkened(0.45))
			_box(ci, r, w - 7, 2, 5, 7, UI.GOLD)
			_box(ci, r, w - 6, 3, 3, 5, c1.darkened(0.45))
			_box(ci, r, 9, 2, 10, 7, UI.GOLD)                   # the centre-hung scoreboard
			_box(ci, r, 10, 3, 8, 5, Color("0a1030"))
			_box(ci, r, 12, 4, 4, 3, c1)
			for i in 3:                                         # its LED ring
				var on := posmod(i - f / 3, 3) == 0
				_box(ci, r, 10 + i * 3, 9, 2, 1, c1.lightened(0.35) if on else Color(c1, 0.4))
			_box(ci, r, 0, 10, w, 2, Color("0f1633"))           # the suites
			for i in int(w / 4.0):
				_box(ci, r, 1 + i * 4, 10, 2, 1, Color(1.0, 0.85, 0.54, 0.7))
			_box(ci, r, 0, 12, w, 1, c1.lightened(0.3))         # the LED ribbon
			_box(ci, r, 0, 13, w, 4, Color("10162c"))           # premium seats, gold rails
			for row in 2:
				for i in 9:
					_box(ci, r, 1 + i * 3, 13 + row * 2, 2, 1, c1.darkened(0.3))
			_box(ci, r, 13, 13, 1, 4, UI.GOLD)
			_box(ci, r, 0, 17, w, 1, Color("070b18"))           # the LED far wall
			for i in 9:
				_box(ci, r, 1 + i * 3, 17, 1, 1, c1.lightened(0.35) if posmod(i - f / 2, 9) < 2 else Color(c1, 0.25))
			_box(ci, r, 0, 18, w, 1, Color("1f2947"))           # the polished deck, gold trim
			_box(ci, r, 0, 19, w, 1, UI.GOLD)
			_box(ci, r, 0, 20, w, 1, UI.GOLD)
	_box(ci, r, 0, 21, w, h - 21, WATER)
	_box(ci, r, 2 + (f / 2) % 6, 23, 3, 1, WATER_HI)
	if lvl >= 3:   # the championship logo on the pool floor (the only one)
		_box(ci, r, 10, 22, 8, 1, Color(UI.GOLD, 0.6))
		_box(ci, r, 10, h - 1, 8, 1, Color(UI.GOLD, 0.6))
		_box(ci, r, 12, 22, 4, h - 22, Color(c1.lerp(WATER, 0.45), 1.0))
