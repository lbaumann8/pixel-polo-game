extends RefCounted
## POOL ARENA (VisualUpgrades' arena, ArenaArt, the shop's page): prices, buying in any order, a
## level owning those below it, equipping, saving and old saves, home / away / neutral matches,
## the crowd kept separate, the title banners only for titles won, team colours, and a match played
## exactly the same at every level.
##   godot --headless --path game -- --test arena
## Screenshots (needs a window): --test arena_png <dir>

var r

func run(runner) -> void:
	r = runner
	print("arena")
	Store.reset_for_tests()
	_levels()
	_buying()
	_saves()
	await _on_disk()
	_style()
	_titles()
	await _matches()
	await _sprint_wide()
	await _same_game()
	_reveal_camera()
	_one_camera()
	await _reveal()
	await _page()
	Store.reset_for_tests()
	Game.career = null
	Game.goto("title")
	await _frames(2)

func _frames(n: int = 3) -> void:
	for i in n:
		await r.get_tree().process_frame

func _career(seed_n: int, school := "CULA") -> Career:
	var c := Career.new_game(school, "A", "R", seed_n)
	c.queue.clear()
	return c

# ------------------------------------------------------------------ the levels
func _levels() -> void:
	var cd := VisualUpgrades.cat("arena")
	r.check(not cd.is_empty() and String(cd.name) == "POOL ARENA" and VisualUpgrades.top("arena") == 4, "a POOL ARENA category, LEVEL 0-3")
	var names: Array = (cd.tiers as Array).map(func(t): return String(t[0]))
	r.check(names == ["CLASSIC POOL", "TEAM POOL", "COMPETITION ARENA", "CHAMPIONSHIP ARENA"] and names == ArenaArt.NAMES, "the four names, the same in the shop and the art")
	r.check(VisualUpgrades.ARENA_PRICES == [0, 100, 250, 500] and VisualUpgrades.price_of("arena", 1) == 0 and VisualUpgrades.price_of("arena", 4) == 500
		and VisualUpgrades.category_cost("arena") == 850, "free, 100, 250, 500 (850 for all three)")
	r.check(int(VisualUpgrades.BUILT.arena) == 4, "all four built")
	var ids: Array = VisualUpgrades.CATS.map(func(c): return String(c.id))
	r.check(ids.size() == 6 and ids.find("arena") == ids.find("crowd") + 1, "six categories, POOL ARENA after CROWD ATMOSPHERE (%s)" % str(ids))
	r.check(UpgradeArt.TAGS.arena == "Build your home-pool advantage.", "its line: BUILD YOUR HOME-POOL ADVANTAGE.")

# ------------------------------------------------------------------ buying, equipping
func _buying() -> void:
	var c := _career(901)
	c.credits = 0
	var v := CoinVault.new()
	var lk := VisualUpgrades.new()
	r.check(lk.owns_arena(0) and lk.worn_arena() == 0 and lk.worn("arena") == 1 and lk.level("arena") == 1, "CLASSIC POOL owned and equipped from the start")
	r.check(not lk.owns_arena(1) and not lk.owns_arena(2) and not lk.owns_arena(3), "nothing else owned")
	v.credit(99, "a")
	r.check(lk.arena_block(1, c, v) == "NOT ENOUGH POLO POINTS" and lk.buy_arena(1, c, v) != "" and v.balance == 99 and not lk.owns_arena(1),
		"99 can't buy TEAM POOL (100): nothing spent, nothing owned")
	v.credit(151, "b")
	r.check(lk.arena_block(2, c, v) == "" and lk.buy_arena(2, c, v) == "" and v.balance == 0, "COMPETITION ARENA first, out of order: exactly 250")
	r.check(lk.owns_arena(2) and lk.owns_arena(1) and not lk.owns_arena(3) and lk.worn_arena() == 2, "...owns it and TEAM POOL below it, wears it, not CHAMPIONSHIP")
	r.check(lk.arena_block(1, c, v) == "ALREADY OWNED", "TEAM POOL is never sold again under a higher level")
	r.check(lk.equip_arena(1) and lk.worn_arena() == 1 and lk.equip_arena(0) and lk.worn_arena() == 0, "any owned level equips (TEAM POOL, CLASSIC)")
	r.check(not lk.equip_arena(3) and lk.worn_arena() == 0 and not lk.equip("arena", 4), "a level not owned can't be equipped")
	v.credit(500, "c")
	r.check(lk.buy_arena(3, c, v) == "" and v.balance == 0 and lk.worn_arena() == 3 and lk.arena_top() == 3, "CHAMPIONSHIP: exactly 500, nothing more for the levels below, worn")
	r.check(lk.equip("arena", 3) and lk.worn("arena") == 3, "the shop's level numbers (1-4) equip too")
	var paid := lk.bought.filter(func(b): return String(b.what).begins_with("arena:"))
	r.check(paid.size() == 2 and int(paid[0].n) == 250 and int(paid[1].n) == 500, "the record: two purchases, 250 and 500")
	r.check(lk.tier_block("arena", c, v) == "BOUGHT ONE BY ONE" and lk.buy_tier("arena", c, v) != "", "the tier ladder never sells an arena")
	r.check(lk.level("crowd") == 1 and lk.worn("crowd") == 1, "buying arenas never touches CROWD ATMOSPHERE")
	r.check(lk.buy_arena(4, c, v) != "" and lk.buy_arena(-1, c, v) != "", "no such levels")

# ------------------------------------------------------------------ saves
func _saves() -> void:
	var lk := VisualUpgrades.new()
	lk.arenas = [2]
	lk.arena = 1
	lk.celebs = [1]
	lk.unlocked = {"crowd": 3}
	var back := VisualUpgrades.from_dict(lk.to_dict())
	r.check(back.arenas == [2] and back.worn_arena() == 1 and back.owns_arena(2) and back.celebs == [1] and back.level("crowd") == 3, "owned and equipped arenas save, the rest alongside")
	var old := VisualUpgrades.from_dict({"unlocked": {"crowd": 2, "broadcast": 3}, "equipped": {"crowd": 2}, "celebs": [2], "celeb": 2,
		"celeb_v": VisualUpgrades.CELEB_V, "crowd_v": VisualUpgrades.CROWD_V, "pregame_v": VisualUpgrades.PREGAME_V})
	r.check(old.arenas.is_empty() and old.worn_arena() == 0 and old.level("crowd") == 2 and old.level("broadcast") == 3 and old.worn_celeb() == 2,
		"an older save (no arena): CLASSIC POOL, everything else as it was")
	var bad := VisualUpgrades.from_dict({"arenas": [1, 7, 0, 1], "arena": 3, "celeb_v": 1})
	r.check(bad.arenas == [1] and bad.worn_arena() == 0, "a damaged save: only real levels kept, never wearing one not owned")
	var cf := ConfigFile.new()   # (the store's own file format)
	cf.set_value("s", "looks", lk.to_dict())
	var cf2 := ConfigFile.new()
	cf2.parse(cf.encode_to_text())
	var disk := VisualUpgrades.from_dict(cf2.get_value("s", "looks", {}))
	r.check(disk.arenas == [2] and disk.worn_arena() == 1, "through the store file's text and back")

## Bought on one run, there on the next: Store's real save (in the test's own folder), and a new
## season or a new dynasty keeps it (account-wide).
func _on_disk() -> void:
	var kept_store := FileAccess.get_file_as_string(Store.SAVE_PATH) if FileAccess.file_exists(Store.SAVE_PATH) else ""
	var was_test := Game.test_mode
	Game.test_mode = false
	Store.reset_for_tests()
	var c := _career(902)
	c.credits = 0
	Game.career = c
	Store.bank.credit(600, "ARENA-DISK")
	r.check(Store.buy_arena(3) == "" and Store.vault == 100, "Store buys CHAMPIONSHIP ARENA: 500 of 600")
	Store.equip_arena(1)
	Store._load()
	r.check(Store.looks.owns_arena(3) and Store.looks.worn_arena() == 1 and Store.vault == 100, "restarted: still owned, still wearing TEAM POOL, the coins still spent")
	Game.career = _career(903, "HURST")
	r.check(Store.looks.owns_arena(3) and Store.looks.worn_arena() == 1, "another dynasty: the same arenas (account-wide)")
	Game.test_mode = was_test
	Game.career = null
	Store.reset_for_tests()
	if kept_store != "":
		var sf := FileAccess.open(Store.SAVE_PATH, FileAccess.WRITE)
		sf.store_string(kept_store)
		sf.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Store.SAVE_PATH))
	Store._load()
	await _frames(1)

# ------------------------------------------------------------------ the art's choices
func _style() -> void:
	var t := League.make_team(2, 1)
	r.check(ArenaArt.style(2, null).is_empty(), "no team: nothing drawn (the plain venue)")
	r.check(int(ArenaArt.style(0, t).get("lv", -1)) == 0 and ArenaArt.outdoor(ArenaArt.style(0, t)) and not ArenaArt.outdoor(ArenaArt.style(1, t)),
		"Level 0 is its own venue: the outdoor high school pool (the only one outdoors)")
	r.check([0, 1, 2, 3].map(func(n): return ArenaArt.floor_logo(ArenaArt.style(n, t))) == [false, false, false, true], "the pool-floor logo: Level 3 alone")
	# each venue bigger than the last: its stands' seats over a stretch of 180 columns (CROWD
	# ATMOSPHERE still decides how many are taken), Level 0's grass gaps between its bleachers
	var seats: Array = []
	for lv in 4:
		var a := ArenaArt.style(lv, t)
		var cols := range(180).filter(func(i): return ArenaArt.seat(a, i)).size()
		seats.append(cols * ArenaArt.rows(a, 4))
	r.check(seats[0] < seats[1] and seats[1] < seats[2] and seats[2] <= seats[3], "the stands grow level by level (%s seats)" % str(seats))
	r.check(not ArenaArt.seat(ArenaArt.style(0, t), ArenaArt.UNIT_COLS) and ArenaArt.seat(ArenaArt.style(1, t), ArenaArt.UNIT_COLS),
		"Level 0: small bleacher units with grass between; indoors, seats end to end")
	r.check(ArenaArt.rows({}, 4) == 4 and ArenaArt.seat({}, ArenaArt.UNIT_COLS), "a plain venue's stands as ever")
	r.check(WaterArt.SHINES == 110 and not ClassDB.class_has_method("WaterArt", "tile") and not (WaterArt as Script).get_script_constant_map().has("LOOKS"),
		"the water: the original water (drifting highlights), no ripple textures")
	r.check(WaterArt.DEEP == Vector2(0.3, 0.7) and WaterArt.STRIPES == [2.5, 7.5, 12.5, 17.5], "the water: the original darker shading, the deep band and its stripes")
	r.check(not (PoolArt as Script).get_script_method_list().any(func(m): return String(m.name) in ["_rope", "_vrope", "_goal_rope"]), "no floating ropes in the pool")
	var calm := ArenaArt.style(3, t, [], true)
	r.check(ArenaArt.idle(calm, 1.23, 5, 2) == 0.0 and ArenaArt.idle(ArenaArt.style(1, t), 1.23, 5, 2) == 0.0,
		"the restless crowd: Levels 2-3 only, never with Reduce Motion")
	for lv in range(0, 4):
		var a := ArenaArt.style(lv, t)
		r.check(int(a.lv) == lv and a.home == t and a.main == t.c1, "Level %d: the home team's own colours" % lv)
	var c := _career(904)
	var home := c.team()
	r.check(not ArenaArt.for_match(3, home, true, false, c).is_empty(), "home: the equipped arena")
	r.check(ArenaArt.for_match(3, home, false, false, c).is_empty(), "away: the other school's pool as ever, never yours")
	r.check(ArenaArt.for_match(3, home, true, true, c).is_empty(), "a neutral site: the plain venue")
	r.check(int(ArenaArt.for_match(0, home, true, false, c).get("lv", -1)) == 0, "home with CLASSIC POOL: the outdoor pool")
	# colours that can't be told apart get a neutral trim; the team's own colours are never changed
	var same := League.make_team(3, 1)
	same.c1 = Color("1b3a8a")
	same.c2 = Color("1d3d90")
	var a2 := ArenaArt.style(2, same)
	r.check(ArenaArt.contrast(a2.main, a2.trim) >= 0.18 and ArenaArt.contrast(a2.main, a2.ink) >= 0.3, "two near-identical colours: a neutral trim and readable lettering")
	r.check(same.c1 == Color("1b3a8a") and same.c2 == Color("1d3d90"), "the team's colours themselves untouched")
	var cream := League.make_team(4, 1)
	cream.c1 = Pools.get_def().deck
	var a3 := ArenaArt.style(1, cream)
	r.check(ArenaArt.contrast(a3.band, Pools.get_def().deck) >= 0.1, "a team colour the deck's own shade: its stripe darkened to show")
	r.check(String(ArenaArt.style(3, c.team()).mascot) == "BEARS", "the LED boards' GO BEARS! from the team's own mascot")

# ------------------------------------------------------------------ title banners
func _titles() -> void:
	var c := _career(905)
	c.legacy = []   # (no history before the dynasty: what's won is only what this test records)
	r.check(ArenaArt.titles_for(c, c.school).is_empty() and (ArenaArt.style(3, c.team(), ArenaArt.titles_for(c, c.school)).titles as Array).is_empty(),
		"nothing won: no title banners (team banners hang instead)")
	var conf := String(c.team().conf)
	var other := ""
	for id in c.teams:
		if id != c.school:
			other = id
			break
	c.champions_log.append({"season": "2026-27", "conf": {conf: other}, "nat": other})
	r.check(ArenaArt.titles_for(c, c.school).is_empty() and ArenaArt.titles_for(c, other).size() == 2, "another school's titles are never yours")
	c.champions_log.append({"season": "2027-28", "conf": {conf: c.school}, "nat": ""})
	c.champions_log.append({"season": "2028-29", "conf": {conf: c.school}, "nat": c.school})
	var mine := ArenaArt.titles_for(c, c.school)
	r.check(mine.size() == 2 and bool(mine[0].nat) and mine[0].years == [2029] and not bool(mine[1].nat) and mine[1].years == [2028, 2029],
		"one NCSA banner ('29), one conference banner ('28 '29), national first (%s)" % str(mine))
	r.check(ArenaArt.years_text([2024, 2025, 2027, 2029, 2031]) == "'27 '29 '31 +2", "many titles: the latest three and +2, never crowded")
	var a := ArenaArt.for_match(3, c.team(), true, false, c)
	r.check((a.titles as Array).size() == 2, "Level 3 at home hangs them")
	c.champions_log.append({"season": "2029-30", "conf": {}, "nat": ""})   # (a later season, nothing won)
	r.check(ArenaArt.titles_for(c, c.school).size() == 2, "they stay up in later seasons")

# ------------------------------------------------------------------ matches
func _cfg(c: Career, extra: Dictionary) -> Dictionary:
	var d := {"us": VisualUpgrades.preview_team(c, c.school), "them": VisualUpgrades.preview_team(c, VisualUpgrades.preview_rival_id(c)), "seed": 31, "career": true,
		"minutes": 2.0, "autoplay": true, "intro": false}
	d.merge(extra, true)
	return d

func _matches() -> void:
	Store.reset_for_tests()
	var c := _career(906)
	Game.career = c
	Store.looks.arenas = [3]
	Store.looks.arena = 3
	Game.goto("match", _cfg(c, {"home": true, "neutral": false}))
	await _frames(2)
	var ms = Game.current_screen
	r.check(not ms.arena.is_empty() and int(ms.arena.lv) == 3 and ms.arena.home.id == c.school, "a home game: your CHAMPIONSHIP ARENA, your school's")
	r.check(int(ms.stand_style.lv) == 1, "...with your own CROWD ATMOSPHERE (SPARSE): the two separate")
	Game.goto("match", _cfg(c, {"home": false, "neutral": false}))
	await _frames(2)
	r.check(Game.current_screen.arena.is_empty(), "an away game: their pool, none of yours")
	Game.goto("match", _cfg(c, {"home": true, "neutral": true}))
	await _frames(2)
	r.check(Game.current_screen.arena.is_empty(), "a neutral site: neither school's arena")
	Store.looks.arena = 0
	Store.looks.unlocked = {"crowd": 3}
	Store.looks.equipped = {"crowd": 3}
	Game.goto("match", _cfg(c, {"home": true, "neutral": false}))
	await _frames(2)
	ms = Game.current_screen
	r.check(int(ms.arena.get("lv", -1)) == 0 and int(ms.stand_style.lv) == 3, "CLASSIC POOL with MAXIMUM ATMOSPHERE: the outdoor pool, its bleachers packed")
	# CROWD ATMOSPHERE is the crowd's alone: the same stands (level, fill, seats) at every arena level
	Store.looks.arenas = [3]
	var crowds: Array = []
	for lv in 4:
		Store.looks.arena = lv
		Game.goto("match", _cfg(c, {"home": true, "neutral": false}))
		await _frames(2)
		ms = Game.current_screen
		var st: Dictionary = ms.stand_style
		crowds.append([int(st.lv), float(st.crowd), ms.crowd])   # (the seats' seed is each match's own draw, whatever the arena)
		r.check(int(ms.arena.lv) == lv and (ms.sprint.bodies() if ms.sprint != null else ms.flow.play.bodies()).size() >= 12, "arena level %d: the match's players all there" % lv)
	r.check(crowds.all(func(x): return x == crowds[0]), "the crowd the same at every arena level (%s)" % str(crowds[0]))
	# the entrance shows the same arena
	Store.looks.arena = 2
	var cfg := _cfg(c, {"home": true, "neutral": false, "intro": true})
	Game.goto("match", cfg)
	await _frames(2)
	ms = Game.current_screen
	r.check(ms.intro != null and int(ms.intro.arena.get("lv", 0)) == 2, "the pregame entrance's pool: the same arena")

## THE SPRINT'S WIDE LOOK (MatchScreen.sprint_wide_t): the game's own close camera never reaches
## past the pool's edges, so each quarter's swim-off opens wide on the venue (the stands and the
## roof on screen: the equipped arena, seen in play) and is back on the close camera by the whistle.
## Driven frame by frame (`paused` stops the screen's own clock).
func _sprint_wide() -> void:
	Store.reset_for_tests()
	var c := _career(908)
	Game.career = c
	Store.looks.arenas = [3]
	Store.looks.arena = 3
	Game.motion_override = false
	Game.goto("match", _cfg(c, {"home": true, "neutral": false}))
	await _frames(1)
	var ms = Game.current_screen
	ms.paused = true
	ms._frame(1.0 / 60.0)
	r.check(ms.flow.phase == MatchFlow.Phase.SPRINT and int(ms.arena.lv) == 3, "a home quarter opens on the sprint, the CHAMPIONSHIP ARENA equipped")
	r.check(ms.view.zoom < 0.6 and ms.view.cam.y < -1.0, "...wide on the whole venue: the stands and the roof in the picture (zoom %.2f, top %.1f m)" % [ms.view.zoom, ms.view.cam.y])
	var n := 0
	while not ms.sprint.started() and n < 600:
		ms._frame(1.0 / 60.0)
		n += 1
	r.check(ms.sprint.started() and ms.view.zoom == PoolView.PLAY_ZOOM and ms.view.cam.is_equal_approx(ms._sprint_close_cam()) and ms.sprint_wide_t < 0.0,
		"...and exactly the game's own close camera at the whistle (zoom %.2f, %s)" % [ms.view.zoom, str(ms.view.cam)])
	# Reduce Motion: held wide, then a cut at the whistle (no push in)
	Game.motion_override = true
	Game.goto("match", _cfg(c, {"home": true, "neutral": false}))
	await _frames(1)
	ms = Game.current_screen
	ms.paused = true
	ms._frame(1.0 / 60.0)
	var held := true
	n = 0
	while not ms.sprint.started() and n < 600:
		held = held and ms.view.zoom < 0.6
		ms._frame(1.0 / 60.0)
		n += 1
	r.check(held and ms.view.zoom == PoolView.PLAY_ZOOM, "Reduce Motion: wide through the line-up, cut to the close camera at the whistle")
	Game.motion_override = false
	# after the pregame ARENA REVEAL the first sprint is already on its close camera (the reveal
	# came down onto it): no second wide look
	Game.goto("match", _cfg(c, {"home": true, "neutral": false, "intro": true}))
	await _frames(1)
	ms = Game.current_screen
	ms.paused = true
	r.check(ms.intro != null and ms.intro.arena_extra() > 0.0, "a home game with the ARENA REVEAL on")
	n = 0
	while ms.intro != null and n < 3000:
		ms._frame(1.0 / 60.0)
		n += 1
	ms._frame(1.0 / 60.0)
	r.check(ms.intro == null and ms.view.zoom == PoolView.PLAY_ZOOM and ms.sprint_wide_t < 0.0, "...its first sprint straight on the close camera (no second wide look)")
	Game.motion_override = null

## The arena is only drawn: the same seed plays the same game, to the same score, at every level.
func _same_game() -> void:
	var c := _career(907)
	Game.career = c
	var results := []
	for lv in [0, 3]:
		Store.looks.arenas = [3]
		Store.looks.arena = lv
		Game.goto("match", _cfg(c, {"home": true, "seed": 55, "career": false}))
		await _frames(2)
		var ms = Game.current_screen
		var guard := 0
		while ms.flow.phase != MatchFlow.Phase.FINAL and guard < 200000:
			guard += 1
			ms._process(1.0 / 30.0)
			if ms.flow.phase == MatchFlow.Phase.BREAK and not ms.flow.state.is_last_quarter():
				ms.flow.break_done()
		r.check(int(ms.arena.get("lv", 0)) == lv, "level %d in the match" % lv)
		results.append([ms.flow.state.score.duplicate(), ms.flow.state.shots.duplicate(), guard])
	r.check(results[0] == results[1], "CLASSIC and CHAMPIONSHIP: the very same game (%s, %s)" % [str(results[0]), str(results[1])])

# ------------------------------------------------------------------ the shop
func _node(name: String) -> Node:
	return Game.current_screen.find_child(name, true, false)

func _page() -> void:
	Store.reset_for_tests()
	var c := _career(908)
	c.credits = 0
	Game.career = c
	var win: Window = r.get_window()
	var was := win.size
	win.size = Vector2i(480, 270)
	Game.goto("visual_shop")
	await _frames()
	var rows := []
	for row: Control in _node("UpgradeGrid").get_children():
		rows.append(row.get_children().map(func(ch): return String(ch.name)))
	r.check(rows == [["Upgrade_goal", "Upgrade_crowd"], ["Upgrade_arena", "Upgrade_pregame"], ["Upgrade_broadcast", "Upgrade_scoreboard"]],
		"the gallery: three rows of two, POOL ARENA third (%s)" % str(rows))
	r.check(Game.current_screen.progress("arena") == "LEVEL 0 / 3" and Game.current_screen.state("arena") != "MAXED", "its card: LEVEL 0 / 3, not maxed")
	(_node("Upgrade_arena") as BaseButton).pressed.emit()
	await _frames()
	var d = Game.current_screen
	r.check(Game.current_name == "upgrade_detail" and d.cat_id() == "arena" and d.title_label.text == "POOL ARENA", "the card opens POOL ARENA's page")
	r.check(_node("Tiers").get_child_count() == 4 and d.sel == 1 and _node("Tier_1").get_meta("state") == "EQUIPPED", "four levels, CLASSIC POOL equipped and selected")
	r.check(["Tier_2", "Tier_3", "Tier_4"].all(func(n): return _node(n).get_meta("state") == "PURCHASE"), "the other three on sale at once (any order)")
	var coins := Wallet.yellow(c)
	var cams: Array = []
	for n in range(1, 5):
		(_node("Tier_%d" % n) as BaseButton).pressed.emit()
		await _frames()
		r.check(d.sel == n and int(d.lab_arena().get("lv", 0)) == n - 1 and String(_node("LevelDesc").text) == String(VisualUpgrades.cat("arena").tiers[n - 1][1]),
			"LEVEL %d: picked, previewed on the stage, its description" % (n - 1))
		r.check(not d.lab_arena().is_empty() and d.lab_arena().home.id == c.school, "...your own program's pool")
		r.check(not d.show_players() and d.play != null, "...the venue alone: no players, no ball on the stage (the possession only frames the camera)")
		d._process(1.0 / 30.0)
		cams.append([d.view.cam, d.view.zoom])
		r.check(d.arena_view == "full" and is_equal_approx(d.view.zoom, ArenaArt.wide_zoom(d.view.width)) and d.view.zoom < 1.0, "...FULL ARENA: the whole arena, wider than a match's camera")
		r.check(not d.show_status(), "...nothing written over the stage")
	r.check(cams.all(func(cz): return cz == cams[0]), "every level in the very same framing (they compare)")
	(_node("ArenaView") as BaseButton).pressed.emit()
	await _frames()
	d._process(1.0 / 30.0)
	r.check(d.arena_view == "game" and d.view.zoom == PoolView.PLAY_ZOOM and String(_node("ArenaView").text) == "FULL ARENA", "GAME VIEW: a match's own camera; the button offers FULL ARENA back")
	(_node("ArenaView") as BaseButton).pressed.emit()
	await _frames()
	d._process(1.0 / 30.0)
	r.check(d.arena_view == "full" and d.view.zoom < 1.0, "...and back to FULL ARENA")
	(_node("DetailPreview") as BaseButton).pressed.emit()
	await _frames()
	var zooms: Array = []
	for i in 70:
		d._process(1.0 / 30.0)
		zooms.append(d.view.zoom)
	r.check(d.reveal_t > 0.0 and zooms.front() < 0.5 and zooms.back() > zooms.front(), "PREVIEW plays the pregame reveal: the whole arena, pushing in")
	for i in 60:
		d._process(1.0 / 30.0)
	await _frames()
	r.check(d.reveal_t < 0.0 and d.arena_view == "game" and d.view.zoom == PoolView.PLAY_ZOOM and String(_node("DetailPreview").text) == "PREVIEW AGAIN" and String(_node("ArenaView").text) == "FULL ARENA",
		"...landing on the game view, PREVIEW AGAIN")
	var was_reveal := bool(Game.settings.arena_reveal)
	(_node("RevealToggle") as BaseButton).pressed.emit()
	await _frames()
	r.check(bool(Game.settings.arena_reveal) == not was_reveal and String(_node("RevealToggle").text) == ("OFF" if was_reveal else "ON"), "PREGAME REVEAL: the page's switch flips the setting")
	(_node("RevealToggle") as BaseButton).pressed.emit()
	await _frames()
	r.check(Wallet.yellow(c) == coins and Store.looks.arenas.is_empty() and Store.looks.worn_arena() == 0, "previews buy nothing and equip nothing")
	# not enough: nothing bought
	r.check(String(_node("DetailAction").text).begins_with("PURCHASE") and Store.looks.arena_block(3, c) == "NOT ENOUGH POLO POINTS", "short of Polo Points: PURCHASE says so")
	Store.bank.credit(260, "T-ARENA")
	(_node("Tier_3") as BaseButton).pressed.emit()
	await _frames()
	d.do_buy_arena(2)
	await _frames()
	r.check(Store.looks.owns_arena(2) and Store.looks.worn_arena() == 2 and Wallet.yellow(c) == coins + 10, "COMPETITION ARENA bought: 250, equipped")
	r.check(_node("Tier_2").get_meta("state") == "OWNED" and _node("Tier_3").get_meta("state") == "EQUIPPED" and _node("Tier_4").get_meta("state") == "PURCHASE",
		"TEAM POOL comes with it, CHAMPIONSHIP still for sale")
	(_node("Tier_2") as BaseButton).pressed.emit()
	await _frames()
	(_node("DetailAction") as BaseButton).pressed.emit()
	await _frames()
	r.check(Store.looks.worn_arena() == 1 and _node("Tier_2").get_meta("state") == "EQUIPPED", "EQUIP: TEAM POOL worn, one at a time")
	r.check(d.body.get_combined_minimum_size().y <= d.body.size.y and _node("LevelInfo").get_parent().get_combined_minimum_size().y <= (_node("PreviewWindow") as Control).size.y,
		"the page fits, nothing to scroll")
	var tw: float = (_node("Tier_4") as Control).size.x - 43
	for tier in VisualUpgrades.cat("arena").tiers:
		r.check(Deck.fit(String(tier[2]), tw) == String(tier[2]), "%s fits its level card" % tier[2])
	d.on_back()
	await _frames()
	r.check(Game.current_name == "visual_shop" and Game.current_screen.progress("arena") == "LEVEL 2 / 3", "back to the gallery: LEVEL 2 / 3")
	win.size = was

# ------------------------------------------------------------------ the pregame reveal
## The camera: from the wide shot to the game's camera, exactly, with no jump on the way.
func _reveal_camera() -> void:
	var v := PoolView.new()
	v.width = 480.0
	v.height = 270.0
	var end := PoolView.new()
	end.snap_to(Vector2(15.0, 10.0))
	ArenaArt.reveal_view(v, 0.0, end.cam, PoolView.PLAY_ZOOM)
	r.check(is_equal_approx(v.zoom, ArenaArt.wide_zoom(480.0)) and v.cam.is_equal_approx(ArenaArt.wide_cam(480.0, 270.0)), "the reveal starts on the wide shot")
	var vis := v.visible_size()
	r.check(v.cam.x < -ArenaArt.END_WALL - ArenaArt.WALL_M and v.cam.x + vis.x > Geo.LENGTH + ArenaArt.END_WALL + ArenaArt.WALL_M and v.cam.y < -2.6
		and v.cam.y + vis.y > ArenaArt.NEAR_WALL + 1.3, "...which takes in the whole building: both end walls, the roof, the near facade")
	ArenaArt.reveal_view(v, 1.0, end.cam, PoolView.PLAY_ZOOM)
	r.check(v.cam == end.cam and v.zoom == PoolView.PLAY_ZOOM, "...and ends exactly on the game's camera")
	var last_z := 0.0
	var last_mid := Vector2.ZERO
	var smooth := true
	for i in 61:
		ArenaArt.reveal_view(v, i / 60.0, end.cam, PoolView.PLAY_ZOOM)
		var mid := v.cam + v.visible_size() * 0.5
		if i > 0:
			smooth = smooth and v.zoom >= last_z and mid.distance_to(last_mid) < 0.8 and v.zoom / last_z < 1.06
		last_z = v.zoom
		last_mid = mid
	r.check(smooth, "...pushing in evenly: the zoom only grows, never jumps, the middle glides")
	r.check(ArenaArt.wide_cam(480.0, 270.0).x + ArenaArt._vis(480.0, 270.0, ArenaArt.wide_zoom(480.0)).x * 0.5 == Geo.HALF, "...the floor logo at the wide shot's centre")

func _reveal() -> void:
	Store.reset_for_tests()
	var c := _career(909)
	Game.career = c
	Store.looks.arenas = [3]
	Store.looks.arena = 3
	var kept := bool(Game.settings.arena_reveal)
	Game.settings.arena_reveal = true
	Game.goto("match", _cfg(c, {"home": true, "neutral": false, "intro": true, "autoplay": false}))
	await _frames(2)
	var ms = Game.current_screen
	var it: PregameIntro = ms.intro
	r.check(it != null and it.arena_reveal and int(it.arena.lv) == 3, "a home game: the entrance reveals your arena")
	var extra := it.arena_extra()
	r.check(extra > 1.0 and absf(it.length() - it.lead() - PregameIntro.TOTAL - extra) < 0.001, "...taking %.1f s more" % extra)
	var arena_s := PregameIntro.ARENA_HOLD + PregameIntro.ARENA_ZOOM + (PregameIntro.TOTAL + extra - PregameIntro.DOLLY_END - PregameIntro.ARENA_HOLD - PregameIntro.ARENA_ZOOM)
	r.check(arena_s >= 3.0 and arena_s <= 5.0, "the arena part, through the doors to the game: %.1f s (3-5)" % arena_s)
	# the match holds still through it
	var clock: float = ms.flow.state.clock
	var phase: int = ms.flow.phase
	for i in 90:
		ms._process(1.0 / 30.0)
	r.check(ms.intro != null and ms.flow.state.clock == clock and ms.flow.phase == phase and ms.intros_done == 0, "nothing moves in the game while it plays")
	r.check(it.reveal() == 0.0, "...the wide shot holds through the doors")
	for i in 45:
		ms._process(1.0 / 30.0)
	r.check(it.reveal() > 0.0 and it.reveal() < 1.0 and it.stage() == "REVEAL", "...then pushes in (%.2f)" % it.reveal())
	# skipped: once, straight to the game, a controller button too
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	ms._input(pad)
	r.check(ms.intro == null and ms.intros_done == 1 and it.skipped, "a controller button skips it")
	ms._input(pad)
	ms._process(1.0 / 30.0)
	r.check(ms.intros_done == 1 and ms.sprint != null, "...once: the game starts, its opening sprint and all, a single time")
	# away, neutral, switched off, Reduce Motion: the entrance as it was
	for row in [[{"home": false}, "an away game"], [{"neutral": true}, "a neutral site"]]:
		var cfg := _cfg(c, {"home": true, "neutral": false, "intro": true, "autoplay": false})
		cfg.merge(row[0], true)
		Game.goto("match", cfg)
		await _frames(2)
		r.check(not Game.current_screen.intro.arena_reveal and Game.current_screen.intro.arena_extra() == 0.0, "%s: the entrance as ever" % row[1])
	Game.settings.arena_reveal = false
	Game.goto("match", _cfg(c, {"home": true, "neutral": false, "intro": true, "autoplay": false}))
	await _frames(2)
	r.check(not Game.current_screen.intro.arena_reveal and is_equal_approx(Game.current_screen.intro.length(), Game.current_screen.intro.lead() + PregameIntro.TOTAL), "PREGAME REVEAL off: the entrance as ever")
	Game.settings.arena_reveal = true
	Game.goto("match", _cfg(c, {"home": true, "neutral": false, "intro": true, "autoplay": false, "reduce_motion": true}))
	await _frames(2)
	r.check(Game.current_screen.intro.arena_extra() == 0.0 and Game.current_screen.intro.length() == PregameIntro.CALM_TOTAL, "Reduce Motion: no camera move, the calm entrance")
	Game.settings.arena_reveal = kept
	Game.goto("title")
	await _frames(2)

## THE ONE CAMERA (PoolView.scaled): at every zoom the reveal, the sprint's wide look and a goal's
## push in go through, the whole world layer scales as one. The stands' midfield seat sits over the
## half-way line, the stands' front on the pool's far side, the goals on their end walls, and a
## swimmer's size against the pool never changes: nothing slides or grows on its own.
func _one_camera() -> void:
	var v := PoolView.new_scaled()
	v.fit(Vector2(480, 270))
	var ok_mid := true
	var ok_front := true
	var ok_rows := true
	var ok_goal := true
	var zooms := [ArenaArt.wide_zoom(v.width), 0.5, 0.7, PoolView.PLAY_ZOOM, 1.0, 1.3]
	for z in zooms:
		for cx in [-2.0, 6.5, 13.0]:
			v.zoom = z
			v.zoom_to = z
			v.cam = Vector2(cx, -2.0)
			var c := v.cine
			# midfield, in the stands (the seat over it: CrowdArt._centre) and on the water
			var seat_x: float = (c * Vector2(CrowdArt._centre(v) * 7.0 - PoolArt.stand_scroll(v), 0.0)).x
			var line_x: float = (c * v.to_screen(Vector2(Geo.HALF, 0.0))).x
			ok_mid = ok_mid and absf(seat_x - line_x) <= 7.0 * c.get_scale().x
			# the stands' front (PoolArt._stands: world y -1) against the pool's far edge, on screen
			var front := c * v.to_screen(Vector2(0.0, -1.0))
			var edge := c * v.to_screen(Vector2(0.0, 0.0))
			ok_front = ok_front and absf((edge.y - front.y) - PoolView.SY * z) <= c.get_scale().y + 0.01   # (a pixel's rounding)
			# a row of the stands (8 px drawn) is a fixed share of the pool's width at every zoom
			ok_rows = ok_rows and is_equal_approx(8.0 * c.get_scale().y / (PoolView.SY * z), 8.0 / (PoolView.SY * PoolView.PLAY_ZOOM))
			# the goal's cage back against the end wall: a fixed gap, scaled with the zoom
			var back := c * v.to_screen(Vector2(Geo.GOAL_X + PoolArt.BACK_ROPE, 0.0))
			var wall := c * v.to_screen(Vector2(Geo.GOAL_X + PoolArt.END_WATER, 0.0))
			ok_goal = ok_goal and absf((wall.x - back.x) - (PoolArt.END_WATER - PoolArt.BACK_ROPE) * PoolView.SX * z) <= 1.5
	r.check(ok_mid, "one camera: the stands' midfield stays over the half-way line at every zoom and pan")
	r.check(ok_front, "one camera: the stands' front stays on the pool's far side at every zoom")
	r.check(ok_rows, "one camera: the stands scale with the pool, never on their own")
	r.check(ok_goal, "one camera: each goal stays against its end wall at every zoom")
	# the play zoom draws through the identity (crisp pixels), and taps come back exactly
	v.zoom = PoolView.PLAY_ZOOM
	r.check(v.cine.is_equal_approx(Transform2D.IDENTITY), "one camera: the play zoom is drawn 1:1")
	for z in zooms:
		v.zoom = z
		var w := Vector2(21.3, 7.7)
		r.check(v.to_world(v.cine * v.to_screen(w)).distance_to(w) < 0.1, "one camera: a tap at zoom %.2f lands where it's drawn" % z)
	# the swimmers on screen at 90-95% of their original size (the camera's pull-back included)
	var on_screen := PoolArt.PLAYER_SCALE * PoolView.PLAY_ZOOM
	r.check(PoolView.new().body_scale == PoolArt.PLAYER_SCALE and on_screen >= 0.9 and on_screen <= 0.95, "the swimmers are drawn at PLAYER_SCALE in the pool (%.2f of their original size on screen)" % on_screen)
	# nothing across the water: the pool's ends meet the goals
	r.check(PoolArt.END_WATER > PoolArt.BACK_ROPE and PoolArt.END_WATER < PoolArt.BACK_ROPE + 0.2, "each goal's cage stands against its end wall")
