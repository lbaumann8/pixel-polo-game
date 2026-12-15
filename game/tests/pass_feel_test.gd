extends RefCounted
## Passing on the touchscreen, in a real match screen stepped a 60 fps frame at a time
## (MatchScreen._touch_pass, _throw_held; PassFx): a tap passes on the way down; one tap is one
## pass, however many land in a frame; a tap just before the catch is thrown the frame he has it,
## an early one is dropped, one on the man it's going to is nothing; the run of catches climbs;
## the catch eases the ball in and the catcher can throw again at once.
##   godot --headless --path game -- --test pass_feel

const DT := 1.0 / 60.0

var r
var ms

func run(runner) -> void:
	r = runner
	print("pass_feel")
	var tree: SceneTree = runner.get_tree()
	Game.match_cfg = {"us": League.make_team(2, 1), "them": League.make_team(3, 1), "seed": 21, "minutes": 4.0, "autoplay": true}
	Game.goto("match", Game.match_cfg)
	await tree.process_frame
	ms = Game.current_screen
	if not _to_our_ball():
		r.check(false, "got to our own possession, ball in hand")
		return
	_press_passes()
	_rapid_taps()
	_held_tap()
	_early_tap()
	_tap_on_receiver()
	_release_and_reach()
	_held_mate_marker()
	_soft_gather()
	_chain()

## Our attack, ball in hand, the bot's hands off it; their men parked out of every lane.
func _to_our_ball() -> bool:
	ms.autoplay = true
	for _i in 60 * 120:
		ms._process(DT)
		var p: Play = ms.flow.play
		if ms.flow.phase == MatchFlow.Phase.ATTACK and p != null and not p.over and p.can_throw() and p.elapsed > 1.0 \
				and p.man_up <= 0.0 and not p.carry:
			ms.autoplay = false
			_clear_lanes()
			return true
	return false

func _clear_lanes() -> void:
	var p: Play = ms.flow.play
	var i := 0
	for d in p.defenders:
		if d.keeper:
			continue
		d.pos = Vector2(2.0, 2.0 + i * 0.8)
		d.target = d.pos
		d.top_speed = 0.0
		i += 1
	p.shot_clock = 30.0

func _p() -> Play:
	return ms.flow.play

## Where a tap on `s` is on the screen (AimGuide.tap_mate's spot on him).
func _on(s: Swimmer) -> Vector2:
	return ms.view.cine * (ms.view.to_screen(s.pos) + Vector2(0, -5))

## A teammate of the man with the ball, by spot, never `skip`, and never one under the shooting
## stick (a tap there is the stick's: it passes on release, MatchScreen._release).
func _mate(skip: Array = []) -> Swimmer:
	var p := _p()
	var best: Swimmer = null
	for tag in ["3", "2", "4", "1", "5"]:
		for a in p.attackers:
			if a.tag == tag and a != p.holder and not a.out and not skip.has(a) and not ms.stick.hit(_on(a)):
				if best == null:
					best = a
	return best

## Frames until the ball is in our hands again (or `cap` frames); -1 if it never is.
func _to_catch(cap := 180) -> int:
	for i in cap:
		ms._process(DT)
		if _p().can_throw():
			return i
	return -1

func _press_passes() -> void:
	var p := _p()
	var to := _mate()
	ms._press(_on(to), 0)
	r.check(p.ball.state == Ball.State.PASS and p.ball.receiver == to and not ms.aim.active,
		"a tap on a teammate passes on the touch itself, before the finger lifts")
	r.check(_to_catch() >= 0 and p.holder == to, "...and he catches it")
	r.check(p.can_throw(), "the catcher can throw again the frame he has it")
	r.check(p.holder.caught > 0.0 and p.ball.secure_t < Ball.SECURE_TIME,
		"the catch: his hands give with it and the ball eases into them")
	r.check(ms.passfx.fx.any(func(e): return e.k == "catch" and e.who == to), "the catch's ripple and pop")
	_clear_lanes()

func _releases() -> int:
	return ms.passfx.fx.filter(func(e): return e.k == "release").size()

func _rapid_taps() -> void:
	var p := _p()
	ms.passfx.fx.clear()
	var a := _mate()
	var b := _mate([a])
	for i in 6:
		ms._press(_on(a if i % 2 == 0 else b), i)
	ms._process(DT)
	r.check(_releases() == 1 and p.ball.receiver == a and ms.pass_held.is_empty(),
		"six taps in one frame: one pass, to the first man tapped, nothing held for later")
	_to_catch()
	_clear_lanes()

func _held_tap() -> void:
	var p := _p()
	var a := _mate()
	ms._press(_on(a), 0)
	var b := _mate([a])
	# into the last PASS_BUFFER of the flight
	var guard := 0
	while p.ball.state == Ball.State.PASS and (1.0 - p.ball.t) * p.ball.dur > 0.15 and guard < 200:
		ms._process(DT)
		guard += 1
	ms._press(_on(b), 1)
	r.check(not ms.pass_held.is_empty(), "a tap as the ball comes in to him is held")
	var caught_frame := -1
	for i in 60:
		ms._process(DT)
		if p.holder == a:
			caught_frame = i   # (seen holding it after a frame: the held pass didn't go)
		if p.ball.state == Ball.State.PASS and p.ball.receiver == b:
			break
	r.check(p.ball.state == Ball.State.PASS and p.ball.receiver == b and p.ball.passer == a and caught_frame == -1,
		"...and thrown to the man tapped the frame %s has it: no pause between catch and pass" % a.tag)
	r.check(ms.pass_held.is_empty(), "...once")
	_to_catch()
	_clear_lanes()

func _early_tap() -> void:
	var p := _p()
	# a long ball, then a tap the moment it's gone: well before the catch
	var far: Swimmer = null
	for a in p.attackers:
		if a != p.holder and not a.out and not ms.stick.hit(_on(a)) and (far == null or a.pos.distance_to(p.holder.pos) > far.pos.distance_to(p.holder.pos)):
			far = a
	ms._press(_on(far), 0)
	for i in 8:
		ms._process(DT)
	var other := _mate([far])
	ms._press(_on(other), 1)
	var held_then: bool = not ms.pass_held.is_empty()
	_to_catch()
	for i in 3:
		ms._process(DT)
	r.check(p.holder == far and p.ball.state == Ball.State.HELD,
		"a tap long before the catch (%s) is dropped, not thrown late: he keeps it" % ("held, then expired" if held_then else "not held"))
	_clear_lanes()

func _tap_on_receiver() -> void:
	var p := _p()
	var a := _mate()
	ms._press(_on(a), 0)
	for i in 7:
		ms._process(DT)
	ms._press(_on(a), 1)
	r.check(ms.pass_held.is_empty(), "a tap on the man the ball's going to is nothing more")
	_to_catch()
	_clear_lanes()

func _chain() -> void:
	var p := _p()
	var runs: Array = []
	var used: Array = []
	for i in 4:
		var to := _mate(used)
		if to == null:
			break
		used = [p.holder]
		ms._press(_on(to), 0)
		if _to_catch() < 0 or p.holder != to:
			break
		runs.append(ms.passfx.chain)
		_clear_lanes()
	r.check(runs == [runs[0], runs[0] + 1, runs[0] + 2, runs[0] + 3] if runs.size() == 4 else false,
		"A -> B -> C -> D: four passes in a row, the run climbing with each catch (%s)" % [runs])
	r.check(p.can_throw() and p.aim_info(Vector2(Geo.GOAL_X, Geo.GOAL_Y)).mode != "none", "...and the last man can shoot straight off it")

## The release sweeps up out of his hands (no one-frame pop off the water), and the receiver's hand
## comes up to meet the ball before it gets there.
func _release_and_reach() -> void:
	var p := _p()
	for i in 20:
		ms._process(DT)   # (the last catch settled into his hands, ball down on the water)
	_clear_lanes()
	var a := _mate()
	var held_z := p.ball.look().z
	ms._press(_on(a), 0)
	r.check(p.ball.look().z < 0.5 and absf(p.ball.look().z - held_z) < 0.05,
		"the release starts from the ball in his hands (z %.2f), not overhead" % p.ball.look().z)
	var reached := false
	var guard := 0
	while p.ball.state == Ball.State.PASS and guard < 200:
		ms._process(DT)
		guard += 1
		if p.ball.t * p.ball.dur >= Ball.RELEASE_BLEND:
			r.check(p.ball.look().is_equal_approx(Vector3(p.ball.pos.x, p.ball.pos.y, p.ball.z)), "...then it's on its flight") if guard == 6 else null
		if a.reach > 0.35:
			reached = true
	r.check(reached, "the receiver's hand comes up to meet the pass before the catch")
	_to_catch()
	_clear_lanes()

## A tap on a teammate held for the catch shows under your thumb, on him.
func _held_mate_marker() -> void:
	var p := _p()
	var a := _mate()
	ms._press(_on(a), 0)
	var guard := 0
	while p.ball.state == Ball.State.PASS and (1.0 - p.ball.t) * p.ball.dur > 0.15 and guard < 200:
		ms._process(DT)
		guard += 1
	var b := _mate([a])
	ms._press(_on(b), 1)
	r.check(not ms.pass_held.is_empty() and ms.passfx.fx.any(func(e): return e.k == "tap" and e.who == b),
		"a held tap on a teammate is marked on him")
	_to_catch()
	_clear_lanes()

## A pass that comes down just past its man is gathered as a catch, in look and sound, but stays a
## pick-up for the play (no catch and shoot window).
func _soft_gather() -> void:
	var p := _p()
	var a := _mate()
	ms.passfx.fx.clear()
	var land := p.lead_point(a)
	p.pass_at(land)
	# he's held just outside CATCH_R of where it lands, then let go to swim to it
	var away := (a.pos - land).normalized()
	if away == Vector2.ZERO:
		away = Vector2(-1, 0)
	var saved := a.top_speed
	var guard := 0
	while p.ball.state == Ball.State.PASS and guard < 200:
		a.pos = land + away * (Play.CATCH_R + 0.2)
		a.vel = Vector2.ZERO
		a.top_speed = 0.0
		ms._process(DT)
		guard += 1
	a.top_speed = saved
	r.check(p.ball.state == Ball.State.LOOSE and p.soft_land, "a pass down just past him lies there, his to gather")
	var caught := false
	for i in 90:
		ms._process(DT)
		if p.holder == a:
			caught = true
			break
	r.check(caught and a.caught > 0.0 and ms.passfx.fx.any(func(e): return e.k == "catch" and e.who == a),
		"...gathered with the catch's give and pop, not just stuck to him")
	r.check(p.catch_t == INF and not p.soft_land, "...and it's still a pick-up for the play: no catch and shoot")
	_clear_lanes()
