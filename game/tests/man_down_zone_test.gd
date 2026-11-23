extends RefCounted
## THE MAN-DOWN ZONE (ManDownZone): five lanes from the coaching sketch, the ball side stepping out,
## the rest shifting as a unit, the old ball side recovering, nobody swimming faster than he can.
##   godot --headless --path game -- --test man_down

var r   # the test runner

const DT := 1.0 / 60.0

func run(runner) -> void:
	r = runner
	print("man-down zone")
	Store.reset_for_tests()
	Game.progress = Progression.fresh()
	var c := Career.new_game("SJCU", "A", "B", 71)
	c.queue.clear()
	var f := MatchFlow.new(c.team(), c.teams["CULA"], 99, 2.0)
	f._start_attack(Play.Kind.HALF_COURT)
	var p := f.play
	var gone := p.defenders[3]
	p._exclusion(gone, p.attackers[3])
	p.freeze = 0.0
	for a in p.attackers:
		a.pos = a.home
		a.vel = Vector2.ZERO
		a.target = a.home
	_ball_to(p, "3")
	_settle(p, 3.0)

	var lanes := {}
	for d in p.defenders:
		if d != gone:
			lanes[d.zlane] = d
	r.check(gone.zlane == -1 and lanes.size() == 5 and not lanes.has(-1),
		"five lanes, one each, none for the excluded man (%s)" % str(lanes.keys()))
	var L := ManDownZone.Lane
	var top_point: Swimmer = lanes.get(L.TOP_POINT)
	var bot_point: Swimmer = lanes.get(L.BOT_POINT)
	var mid: Swimmer = lanes.get(L.MID)
	var top_flat: Swimmer = lanes.get(L.TOP_FLAT)
	var three := _tag(p, "3")
	var two := _tag(p, "2")

	# ball at 3 (top point): his lane man is out on him, hand up; the lanes round the man he left shade over
	r.check(p.zone_primary == top_point and top_point.pos.distance_to(three.pos) < 1.3,
		"ball at 3: the top-point lane man steps out to him (%.2f m off)" % top_point.pos.distance_to(three.pos))
	r.check(top_point.zreach > 0.5 and top_point.mark == three, "...his hand up in the lane, and he's the one on 3")
	var bot_flat: Swimmer = lanes.get(L.BOT_FLAT)
	var mid_y_top := mid.pos.y
	var flat_y_top := bot_flat.pos.y
	var tp_out := top_point.pos

	# swing it to 2: the old ball side recovers, the new one steps up, the middle slides down
	var vmax := 0.0
	_ball_to(p, "2")
	for i in int(3.0 / DT):
		_tick(p)
		for d in p.defenders:
			if not d.out:
				vmax = maxf(vmax, d.speed() / (d.top_speed * d.pace))
	r.check(p.zone_primary == bot_point and bot_point.pos.distance_to(two.pos) < 1.3,
		"ball at 2: the bottom-point lane man steps out (%.2f m off)" % bot_point.pos.distance_to(two.pos))
	r.check(top_point.pos.distance_to(three.pos) > tp_out.distance_to(three.pos) + 0.8 and top_point.zreach < 0.05,
		"...the old one recovers into his lane (%.2f -> %.2f m from 3), his hand down" % [tp_out.distance_to(three.pos), top_point.pos.distance_to(three.pos)])
	var one := _tag(p, "1")
	r.check(mid.pos.y - mid_y_top > 0.4 and bot_flat.pos.distance_to(one.pos) < 1.2,
		"...and the zone shifts with it: the middle %.2f m down to C, the bottom flat stays on his post man 1 (%.2f m off)" % [mid.pos.y - mid_y_top, bot_flat.pos.distance_to(one.pos)])
	r.check(bot_flat.pos.x > one.pos.x, "...goal side of him")
	r.check(vmax <= 1.2 + 0.01, "nobody swims faster than his own pace allows (%.2f of it at most)" % vmax)

	# ball at 4 (next to the top post man): the flats never leave their post men for him
	_ball_to(p, "4")
	_settle(p, 3.0)
	var five := _tag(p, "5")
	r.check(p.zone_primary != top_flat and p.zone_primary != bot_flat and top_flat.pos.distance_to(five.pos) < 1.2
		and top_flat.mark == five, "ball at 4: the top flat stays on his post man 5 (%.2f m off), somebody else steps out" % top_flat.pos.distance_to(five.pos))
	_ball_to(p, "C")
	_settle(p, 3.0)
	r.check(p.zone_primary != bot_flat and bot_flat.pos.distance_to(one.pos) < 1.2,
		"ball at C: the bottom flat stays on 1 (%.2f m off)" % bot_flat.pos.distance_to(one.pos))

	# a wing: the flat on that side goes out, the post-side lanes cover the man he left
	_ball_to(p, "5")
	_settle(p, 3.0)
	var w5 := _tag(p, "5")
	var aim := ManDownZone.wing_aim(w5)
	var u := (aim - w5.pos).normalized()
	var gap := top_flat.pos.distance_to(w5.pos)
	var off := absf((top_flat.pos - w5.pos).cross(u))
	r.check(p.zone_primary == top_flat and gap > 1.8 and gap < 3.0 and off < 0.6,
		"ball on the top wing: the top flat slides into his shooting lane, not onto him (%.2f m off him, %.2f m off the lane)" % [gap, off])
	r.check(top_flat.zblock and top_flat.zreach >= ManDownZone.BLOCK_UP - 0.001,
		"...and his block is up (%.2f)" % top_flat.zreach)
	var near := Geo.GOAL_Y - signf(Geo.GOAL_Y - w5.pos.y) * (Geo.GOAL_HALF - 0.15)
	var cov := []
	for k in 13:
		var cy := lerpf(Geo.GOAL_Y - Geo.GOAL_HALF + 0.05, Geo.GOAL_Y + Geo.GOAL_HALF - 0.05, k / 12.0)
		cov.append("X" if not p.arm_block(cy, 0.8).is_empty() else ".")
	print("  wing block across the mouth (top to bottom): ", "".join(cov))
	var lo := INF
	for k in 61:
		var cy := lerpf(Geo.GOAL_Y - Geo.GOAL_HALF + 0.05, Geo.GOAL_Y + Geo.GOAL_HALF - 0.05, k / 60.0)
		if not p.arm_block(cy, 0.8).is_empty() and absf(cy - near) < absf(lo - near):
			lo = cy
	var x := p.sure_block(lo, 0.8) if lo != INF else {}
	r.check(not x.is_empty() and int(x.get("i", -1)) == p.defenders.find(top_flat),
		"...his block is on his near-post side: a shot between him and the near post is the red X, his")
	r.check(_near_side(top_flat, w5), "...the hand's on the near post's side of him")
	r.check(p.arm_block(aim.y + signf(Geo.GOAL_Y - w5.pos.y) * 0.9, 0.8).is_empty(), "...the far post isn't the arm's (his body's in that lane)")

	# the bottom wing: the same, mirrored
	var w1 := _tag(p, "1")
	_ball_to(p, "1")
	_settle(p, 3.0)
	var bf: Swimmer = lanes.get(L.BOT_FLAT)
	var cov1 := []
	for k in 13:
		var cy := lerpf(Geo.GOAL_Y - Geo.GOAL_HALF + 0.05, Geo.GOAL_Y + Geo.GOAL_HALF - 0.05, k / 12.0)
		cov1.append("X" if not p.arm_block(cy, 0.8).is_empty() else ".")
	print("  bottom wing block across the mouth (top to bottom): ", "".join(cov1))
	r.check(p.zone_primary == bf and bf.zblock and _near_side(bf, w1)
		and not p.arm_block(Geo.GOAL_Y + Geo.GOAL_HALF - 0.2, 0.8).is_empty(),
		"ball on the bottom wing: his flat in the lane, the block on his near-post side, the near post's the red X")
	_ball_to(p, "5")
	_settle(p, 3.0)

	# the ball in the air: they read the pass, before the catch
	p.ball.state = Ball.State.PASS
	p.ball.receiver = _tag(p, "1")
	p.ball.to = p.ball.receiver.pos
	ManDownZone.update(p, DT)
	r.check(p.zone_primary == lanes.get(L.BOT_FLAT), "a pass to the bottom wing: the bottom flat is the one going (as it's thrown)")

	# the man-up over: the zone's gone
	p.man_up = 0.0
	ManDownZone.update(p, DT)
	var none := true
	for d in p.defenders:
		none = none and d.zlane == -1
	r.check(none and not p.zone_set, "6 on 6 again: nobody's in a lane")
	_camera()
	await _dev_test()

## DEV's MAN-DOWN DEFENSE TEST: its button opens a match on their attack, one of your perimeter men
## is excluded a few seconds in, and the flats end up on the post men.
func _dev_test() -> void:
	var was_dev: bool = Game.settings.get("dev_mode", false)
	Game.settings.dev_mode = true
	DevGate.try_unlock("8008")
	Game.goto("dev_settings")
	for i in 3:
		await r.get_tree().process_frame
	var btn: Button = Game.current_screen.find_child("ManDownTest", true, false)
	r.check(btn != null, "dev: Developer Tools has MAN-DOWN DEFENSE TEST")
	if btn != null:
		btn.pressed.emit()
		await r.get_tree().process_frame
		var ms = Game.current_screen
		r.check(Game.current_name == "match" and ms.md_test and ms.flow.phase == MatchFlow.Phase.DEFENSE,
			"dev: ...it opens a match on their attack (%s)" % Game.current_name)
		ms.autoplay = true   # (a bot plays your attacks in between, so it keeps coming back to defence)
		var excl := 0
		var held := 0
		var near := 0
		var since := 0.0
		var last: Play = null
		for i in int(240.0 / DT):
			ms._process(DT)
			var p: Play = ms.flow.play
			if p == null or ms.flow.phase != MatchFlow.Phase.DEFENSE or p.kind == Play.Kind.PENALTY:
				since = 0.0
				continue
			if p.excluded != null and p != last:
				last = p
				excl += 1
			since = since + DT if p.man_up > 0.0 and p.freeze <= 0.0 else 0.0
			if excl >= 3 and held > 120:
				break
			if p.man_up > 0.0 and p.zone_set and since > 1.0:
				for d in p.defenders:
					if d.zlane in ManDownZone.POST and d != p.zone_primary:
						var post := _tag(p, ManDownZone.POST[d.zlane])
						if post != null:
							held += 1
							near += 1 if d.pos.distance_to(post.pos) < 1.5 else 0
		r.check(excl >= 2, "dev: ...one of yours is excluded in their possessions (%d)" % excl)
		r.check(held > 0 and float(near) / held > 0.9, "dev: ...and the flats stay on the post men (%d of %d frames)" % [near, held])
	Game.settings.dev_mode = was_dev
	DevGate.lock()
	Game.goto("title")
	await r.get_tree().process_frame

## The 6 on 5 camera (ManUpCam): an animated push in, a brief impact shake, a hold, a smooth way out.
func _camera() -> void:
	var cam := ManUpCam.new()
	cam.pivot = Vector2(300, 150)
	r.check(cam.xform() == Transform2D.IDENTITY, "camera: at rest the world is drawn pixel for pixel")
	cam.push()
	var scales: Array[float] = []
	var shook_early := false
	var shook := false
	var shake_max := 0.0
	var time := 0.0
	while time < 0.7:
		cam.step(DT, true)
		time += DT
		scales.append(cam.scale)
		if cam.offset != Vector2.ZERO:
			shook = true
			shake_max = maxf(shake_max, cam.offset.length())
			shook_early = shook_early or time < ManUpCam.SHAKE_FROM - 0.01 or time > ManUpCam.SHAKE_TO + 0.02
	var at := func(s: float) -> float: return scales[clampi(int(s / DT) - 1, 0, scales.size() - 1)]
	r.check(at.call(0.1) > 1.02 and at.call(0.1) < ManUpCam.ZOOM - 0.02 and at.call(0.3) < ManUpCam.ZOOM,
		"camera: the push in is animated over several frames (%.3f at 0.1 s, %.3f at 0.3 s)" % [at.call(0.1), at.call(0.3)])
	r.check(absf(at.call(0.46) - ManUpCam.ZOOM) < 0.005, "camera: ...and it's in by 0.45 s (%.3f)" % at.call(0.46))
	r.check(at.call(0.1) - 1.0 > (ManUpCam.ZOOM - 1.0) * 0.4, "camera: ...easing out (quick first, settling)")
	r.check(shook and not shook_early and shake_max >= 3.0,
		"camera: a noticeable shake (%.1f px) only as it lands, %.2f-%.2f s" % [shake_max, ManUpCam.SHAKE_FROM, ManUpCam.SHAKE_TO])
	r.check(cam.phase == ManUpCam.Phase.HOLD, "camera: then it holds, pushed in")
	# the hold: the penalty's nervous tremor, 15% gentler, once it's built
	var trem_max := 0.0
	var trem_moves := 0
	var last := Vector2.ZERO
	for i in int(2.5 / DT):
		cam.step(DT, true)
		if i * DT > ManUpCam.TREMOR_BUILD:
			trem_max = maxf(trem_max, cam.offset.length())
			trem_moves += 1 if cam.offset != last else 0
		last = cam.offset
	r.check(is_equal_approx(ManUpCam.TREMOR_MAX, PenaltyFx.TREMOR_MAX * 0.85) and trem_moves > 5
		and trem_max >= 1.0 and trem_max <= ceilf(ManUpCam.TREMOR_MAX) * sqrt(2.0) + 0.01,
		"camera: a held tremor while it's 6 on 5 (%.1f px at most, %d nudges)" % [trem_max, trem_moves])
	# the way out: smooth, about half a second, no impact shake (the tremor fading with it)
	var out_shake := 0.0
	var steps := 0
	var mid := 0.0
	while cam.active() and steps < 120:
		cam.step(DT, false)
		steps += 1
		out_shake = maxf(out_shake, cam.offset.length())
		if steps == 15:
			mid = cam.scale
	r.check(out_shake <= trem_max + 0.01 and steps * DT > 0.4 and steps * DT < 0.62 and mid > 1.02 and mid < ManUpCam.ZOOM - 0.02,
		"camera: out again over %.2f s, no jolt (%.3f halfway)" % [steps * DT, mid])
	r.check(cam.xform() == Transform2D.IDENTITY, "camera: and back pixel for pixel")
	# taps go through it, at either end of the pool
	for mirror in [false, true]:
		var v := PoolView.new()
		v.mirror = mirror
		v.snap_to(Vector2(26.0, 10.0))
		cam.push(false)
		for i in 40:
			cam.step(DT, true)
		v.cine = cam.xform()
		var w := Vector2(27.3, 8.1)
		var tap: Vector2 = v.cine * v.to_screen(w)
		r.check(v.to_world(tap).distance_to(w) < 0.06, "camera: a tap on a player still finds him, pushed in (%s)" % ("mirrored" if mirror else "attacking right"))

## Flat `d`'s blocking hand is on the near post's side of the wing `w`'s line to him.
func _near_side(d: Swimmer, w: Swimmer) -> bool:
	var dir := d.pos - w.pos
	var near := Vector2(Geo.GOAL_X, Geo.GOAL_Y - signf(Geo.GOAL_Y - w.pos.y) * Geo.GOAL_HALF)
	return signf((ManDownZone.block_hand(d, w) - w.pos).cross(dir)) == signf((near - w.pos).cross(dir))

func _tag(p: Play, t: String) -> Swimmer:
	for a in p.attackers:
		if a.tag == t:
			return a
	return null

func _ball_to(p: Play, t: String) -> void:
	p.give_ball(_tag(p, t))

## Just the defence: the attack stands on its 4-2 spots with the ball where it's put.
func _tick(p: Play) -> void:
	PlayAI._defend(p, DT)
	for d in p.defenders:
		d.step(DT)

func _settle(p: Play, secs: float) -> void:
	for i in int(secs / DT):
		_tick(p)
