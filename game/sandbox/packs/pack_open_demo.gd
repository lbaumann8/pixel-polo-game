extends Control
## Sandbox: the whole pack opening on a throwaway career (never saved). Run:
##   godot --path game res://sandbox/packs/pack_open_demo.tscn -- [options]
##     --pack rookie|pro|elite       which pack (default elite)
##     --steps 1101,0000,1111        PREVIEW ONLY: these upgrade results (1 = a climb) instead of a
##                                   real purchase's (the recruits made for the rating they reach)
##     --auto                        play itself: swipe, tap each card (--gap s between taps), quit
##     --rapid                       with --auto: tap ten times as fast as possible each card
##     --reveal-all T / --skip T     with --auto: press REVEAL ALL / SKIP T s into the first card
##     --resume N                    buy, show N taps of card 1, "close the game" (the career to a
##                                   save dict and back) and open the pending opening from there
##     --shots DIR                   with --auto: PNGs at every step into DIR
##     --odds                        the store's odds table instead (PackOdds)
##     --reduced                     Reduce motion
## Prints TRACE lines (every tap shown, every card shown, the summary) for the tests to read.

var op: PackOpening
var career: Career
var shots := ""
var _n := 0

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if "--reduced" in a:
		Game.motion_override = true
	theme = UI.theme   # (the game's theme: its pixel fonts and buttons, as every screen has it)
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var store := UI.label("POLO POINTS SHOP  -  PACKS", 16, UI.TEXT, "big")
	store.position = Vector2(12, 8)
	add_child(store)
	shots = PackShot.arg("--shots")
	if "--odds" in a:
		var od := PackOdds.new()
		add_child(od)
		PackShot.maybe_shoot(self, 0.4)
		return
	var c := PackShot.demo_career()
	career = c
	c.credits = 999
	var pack := PackShot.arg("--pack", "elite")
	var o := {}
	var forced := PackShot.arg("--steps")
	if forced != "":
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(forced)
		var cards: Array = []
		for code in forced.split(","):
			var st: Array = []
			for ch in code:
				st.append(ch == "1")
			var s := RecruitPacks.final_stars(st)
			var p := RecruitPacks.make_recruit(rng, s, {})
			p.id = c.new_id()
			cards.append({"pid": p.id, "stars": s, "steps": st, "p": p.to_dict()})
		o = {"id": "preview", "pack": pack, "cards": cards, "taps": cards.map(func(_x): return 0),
			"shown": cards.map(func(_x): return false), "done": false}
		for cd in cards:   # (signed onto the demo career like a real pack, so the summary's counts are true)
			c.incoming.append({"p": PoloPlayer.from_dict(cd.p), "price": 0, "legacy": false, "pack": pack, "rating": cd.stars})
		c.pack_opens.append(o)
	else:
		var out := RecruitPacks.buy(c, pack, RecruitPacks.new_request())
		if not out.ok:
			push_error("demo purchase failed: " + String(out.why))
		o = out.open
	var resume := int(PackShot.arg("--resume", "-1"))
	if resume >= 0:
		# taps shown, then the game "closes": only what the save holds comes back
		for k in resume:
			RecruitPacks.mark_tap(c, String(o.id), 0)
		var saved := JSON.stringify(c.to_dict())
		c = Career.from_dict(JSON.parse_string(saved))
		c.sandbox = true
		career = c
		o = RecruitPacks.pending(c)
		print("TRACE resume open=%s taps=%s shown=%s stars=%s" % [o.id, o.taps, o.shown, (o.cards as Array).map(func(cd): return cd.stars)])
	print("TRACE open pack=%s stars=%s steps=%s" % [o.get("pack", "?"), (o.cards as Array).map(func(cd): return cd.stars), (o.cards as Array).map(func(cd): return cd.steps)])
	op = PackOpening.new()
	add_child(op)
	op.action.connect(func(n): print("ACTION ", n))
	op.tapped.connect(func(i):
		var t := RecruitPacks.mark_tap(career, String(o.id), i)
		print("TRACE tap card=%d taps=%d stars=%d" % [i, t, RecruitPacks.stars_after(o.cards[i].steps, t)]))
	op.shown.connect(func(i):
		RecruitPacks.mark_shown(career, String(o.id), i)
		print("TRACE shown card=%d stars=%d face=%d player=%.1f" % [i, op.ratings[i], op.cards[i].stars, (op.players[i] as PoloPlayer).stars]))
	op.done.connect(func():
		RecruitPacks.finish(career, String(o.id))
		print("TRACE summary ratings=%s" % [op.ratings]))
	op.start(c, o)
	if "--auto" in a:
		_auto()

func _shot(name: String) -> void:
	if shots == "":
		return
	await RenderingServer.frame_post_draw
	_n += 1
	var path := shots.path_join("%02d_%s.png" % [_n, name])
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path)

func _until(stages: Array, limit: float = 10.0) -> void:
	var t := 0.0
	while not op.stage in stages and t < limit:
		await get_tree().process_frame
		t += get_process_delta_time()

func _sleep(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _auto() -> void:
	var gap := float(PackShot.arg("--gap", "0.7"))
	var skip_at := float(PackShot.arg("--skip", "-1"))
	var all_at := float(PackShot.arg("--reveal-all", "-1"))
	await _sleep(0.2)
	await _shot("enter_flying")
	await _until(["open"])
	await _sleep(0.4)
	await _shot("pack_ready")
	var tw := create_tween()
	tw.tween_property(op.pack, "peel", 0.55, 0.35)
	await tw.finished
	await _shot("swipe_peel")
	op._tear(false)
	await _sleep(0.3)
	await _shot("torn_light")
	await _until(["focus", "reveal", "summary"])
	await _sleep(0.45)
	await _shot("card_ready")
	if skip_at >= 0.0 or all_at >= 0.0:
		await _sleep(maxf(skip_at, all_at))
		await _shot("before_jump")
		if skip_at >= 0.0:
			op._skip()
		else:
			op._reveal_all()
		await _until(["summary"], 20.0)
		await _sleep(1.0)
		await _shot("summary")
		await _sleep(float(PackShot.arg("--hold", "0.3")))
		get_tree().quit()
		return
	var card := -1
	var guard := 0
	while op.stage != "summary" and guard < 400:
		guard += 1
		if op.stage == "focus" and op.active != card:
			card = op.active
			await _sleep(0.3)
		if op.stage in ["focus", "tap"]:
			var i := op.active
			var k := int(op.taps[i])
			if k >= (op.steps[i] as Array).size():
				await get_tree().process_frame   # (its last tap is still playing out)
				continue
			if "--rapid" in OS.get_cmdline_user_args():
				for r in 10:
					op._press()
					await get_tree().process_frame
				await _until(["reveal", "summary"], 15.0)
				continue
			op._press()
			var hit := bool(op.steps[i][k])
			var s := RecruitPacks.stars_after(op.steps[i], k + 1)
			await _sleep(0.22 if hit else 0.1)
			if hit and s >= 5:
				await _sleep(0.55)
				await _shot("c%d_five_dark" % i)
				await _sleep(0.6)
				await _shot("c%d_five_stars" % i)
				await _sleep(0.35)
				await _shot("c%d_five_banner" % i)
			else:
				await _shot("c%d_tap%d_%s" % [i, k + 1, ("up%d" % s) if hit else "same"])
			await _until(["focus", "reveal", "summary"])
			await _sleep(gap)
		elif op.stage == "reveal":
			var i := op.active
			await _sleep(0.55)
			await _shot("c%d_turning" % i)
			while op.stage == "reveal" and not op._waiting_next:
				await get_tree().process_frame
			await _sleep(0.3)
			await _shot("c%d_revealed_%dstar" % [i, op.ratings[i]])
			if op.stage == "reveal":
				op._press()
				await _until(["focus", "summary"])
		else:
			await get_tree().process_frame
	await _sleep(1.0)
	await _shot("summary")
	await _sleep(float(PackShot.arg("--hold", "0.3")))
	get_tree().quit()
