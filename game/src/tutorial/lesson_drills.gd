class_name LessonDrills
extends RefCounted
## LEARN WP's gameplay drills (Drill subclasses), one per mechanic, each set up by a Lesson step
## with the numbers it needs. Every one plays on the real match engine (DrillFlow): the passes,
## shots, interceptions, blocks, keepers, fouls, exclusions, 6 on 5s and drops are the game's own.
## A drill only decides who's in the water, what it does by itself in a demo, and what counts.
## A DEMO ALWAYS SHOWS WHAT IT'S ABOUT, first time: it plays the real mechanic but makes sure of
## the outcome it's demonstrating (the entry fed until the exclusion is whistled, the shooter's
## keeper a beat late, the saves made, no shots where a demo is about movement), so nobody ever has
## to watch one again because the dice went the other way.

const GOOD := Color("7fe35f")
const GOLD := Color("ffd23f")
const RED := Color("ff5a4a")
const WHITE := Color("ffffff")
const CYAN := Color("4ff0ff")

## The perimeter in order round the arc (right wing to left wing): a demo's ball goes round it.
const ARC := ["1", "2", "3", "4", "5"]

## The defenders' numbers as a formation reads them (your defence: X1..X5 by the tag they guard, X6 the centre's).
static func d_name(d: Swimmer) -> String:
	return "X6" if d.dtag == "C" else "X" + d.dtag

static func our_holder(p: Play) -> Swimmer:
	if p == null or p.holder == null or p.over or not p.attackers.has(p.holder):
		return null
	return p.holder

# ============================================================== PASSING
## Tap a teammate to pass. Who's in the water, whether the defence is, how many passes to how many
## different teammates, and whether a lost ball fails it (the final challenge: in one possession).
class Passes extends Drill:
	var keep: Array = PlaySetup.TAGS
	var defenders := false
	var need := 3
	var mates := 1
	var clean := false
	var lanes := false
	var target_tag := ""        # the teammate to find (ringed), "" any
	var route: Array = []       # demo: who the ball goes to, in order
	var holder_tag := "3"
	var text := "TAP A TEAMMATE TO PASS"
	var passes := 0
	var got := {}
	var _passer: Swimmer = null
	var _recovered := false
	var _wait := 0.0
	var _ri := 0
	var _end_t := -1.0

	func _init() -> void:
		id = "passes"

	func instruction() -> String:
		return text

	func progress() -> String:
		var s := "PASSES: %d / %d" % [mini(passes, need), need]
		if mates > 1:
			s += "     TEAMMATES: %d / %d" % [mini(got.size(), mates), mates]
		if clean:
			s += "     NO TURNOVERS!"
		return s

	func start(flow: DrillFlow) -> void:
		var p := flow.attack()
		if defenders:
			strip_to(p, keep, keep, true, holder_tag)
		else:
			strip(p, keep, false, holder_tag)
		_passer = null
		_recovered = false
		_wait = 1.0
		if clean:
			passes = 0   # (the challenge is one possession: a new one starts the count again)
			got = {}

	func thrown(flow: DrillFlow) -> void:
		_passer = flow.play.ball.passer

	func on_event(flow: DrillFlow, e: Dictionary) -> void:
		match String(e.k):
			"recover":
				_recovered = true
			"catch":
				if _recovered or _passer == null or not bool(e.get("pass", true)):
					_recovered = false
					_passer = null
					return
				var by: Swimmer = flow.play.holder
				_passer = null
				if not target_tag in ["", "*"] and by.tag != target_tag:
					return
				passes += 1
				got[by.tag] = true
				if passes >= need and got.size() >= mates:
					complete = true
			"end":
				if String(e.outcome) in ["steal", "turnover"] and not complete:
					if clean:
						fail("PICKED OFF! A DEFENDER GOT TO THE BALL. CHECK THE LANE IS GREEN BEFORE YOU PASS.")

	func tick(flow: DrillFlow, dt: float) -> void:
		super(flow, dt)
		var p := flow.play
		if not demo or complete or p == null:
			return
		var h := LessonDrills.our_holder(p)
		if h == null or not p.can_throw():
			return
		_wait -= dt
		if _wait > 0.0:
			return
		_wait = 1.4
		if _ri < route.size():
			var mate := by_tag(p.attackers, String(route[_ri]))
			_ri += 1
			if mate != null and p.pass_to(mate):
				thrown(flow)

	func marks(flow: DrillFlow) -> Array:
		var out: Array = []
		var p := flow.play
		var h := LessonDrills.our_holder(p)
		if p != null and p.ball.state == Ball.State.PASS and p.ball.receiver != null:
			out.append({"k": "ring", "s": p.ball.receiver, "col": LessonDrills.GOLD})
		if h == null or p.ball.state != Ball.State.HELD:
			return out
		for a in p.attackers:
			if a == h or a.out:
				continue
			if target_tag == "*" or (target_tag != "" and a.tag == target_tag):
				out.append({"k": "ring", "s": a, "col": LessonDrills.GOLD, "label": "PASS HERE"})
			if lanes:
				out.append({"k": "lane", "from": h.pos, "to": a.pos, "ok": p.pass_risk(a.pos, a) == null})
		return out

# ============================================================== COUNTERATTACK
## Lead a swimmer on the break: three of yours away up the pool (the real counter: Play.carry,
## PlayAI's lanes). A pass counts when the man was swimming and it was thrown in front of him, caught
## in his hands or gathered in his stride. A ball nobody gets to starts the break over.
class LeadPasses extends Drill:
	const MOVING := 0.8
	const AHEAD := 0.25
	const START_X := 8.0
	const LANES := {"4": Vector2(START_X, 6.0), "3": Vector2(START_X + 1.0, Geo.GOAL_Y), "2": Vector2(START_X, 14.0)}
	const RUN_ON := 1.0
	const CHASE := 1.6
	const BREAK_OVER := 0.8
	var need := 3
	var guide := false          # a gold spot where a lead pass to each runner should land
	var passes := 0
	var _pass := {}
	var _loose_t := -1.0
	var _wait := 0.8
	var _turn := 0

	func _init() -> void:
		id = "lead"

	func instruction() -> String:
		return "TAP THE WATER JUST AHEAD OF A SWIMMER TO LEAD HIM" if not guide else "TAP A GOLD SPOT: THE BALL LANDS IN FRONT OF HIM"

	func progress() -> String:
		return "LEAD PASSES: %d / %d" % [mini(passes, need), need]

	func start(flow: DrillFlow) -> void:
		var p := flow.attack()
		strip(p, LANES.keys(), false, "3")
		for a in p.attackers:
			place(a, LANES[a.tag])
			a.vel = Vector2(a.top_speed * (PlaySetup.CARRY_SWIM if a == p.holder else PlaySetup.BREAK_SWIM), 0.0)
		p.kind = Play.Kind.COUNTER
		p.counter_t = 5.0
		p.carry = true
		p._hold_ball()
		p.break_n = p.break_numbers()
		_pass = {}
		_loose_t = -1.0
		_wait = 0.8

	func thrown(flow: DrillFlow) -> void:
		var b := flow.play.ball
		var r := b.receiver
		_loose_t = -1.0
		if r == null:
			_pass = {"receiver": null, "moving": false, "ahead": 0.0}
			return
		var dir := r.vel.normalized() if r.vel.length() > 0.05 else Vector2.ZERO
		_pass = {"receiver": r, "moving": r.vel.length() >= MOVING, "ahead": (b.to - r.pos).dot(dir)}

	func on_event(flow: DrillFlow, e: Dictionary) -> void:
		match String(e.k):
			"recover":
				if not _pass.is_empty() and flow.play.holder == _pass.receiver and _loose_t <= RUN_ON:
					_judge(flow)
				_pass = {}
				_loose_t = -1.0
			"catch":
				if not _pass.is_empty():
					_judge(flow)
				_pass = {}

	func _judge(flow: DrillFlow) -> void:
		var by: Swimmer = flow.play.holder
		if by == _pass.receiver and _pass.moving and float(_pass.ahead) >= AHEAD:
			passes += 1
			if passes >= need:
				complete = true

	func tick(flow: DrillFlow, dt: float) -> void:
		super(flow, dt)
		var p := flow.play
		if p == null or p.over or complete:
			return
		if p.ball.state == Ball.State.LOOSE and not _pass.is_empty():
			_loose_t = maxf(_loose_t, 0.0) + dt
			if _loose_t >= CHASE:
				reset_after(0.0)
		elif not p.carry and p.ball.state == Ball.State.HELD:
			reset_after(BREAK_OVER)
		if demo and p.carry and p.can_throw() and LessonDrills.our_holder(p) != null:
			_wait -= dt
			if _wait <= 0.0:
				_wait = 1.1
				var mates := p.attackers.filter(func(a): return a != p.holder and not a.out)
				if not mates.is_empty():
					_turn += 1
					var m: Swimmer = mates[_turn % mates.size()]
					var at := p.lead_point(m) + m.vel.normalized() * 1.2
					if p.pass_at(at):
						thrown(flow)

	func marks(flow: DrillFlow) -> Array:
		var out: Array = []
		var p := flow.play
		if p == null:
			return out
		for a in p.attackers:
			if a.out or a == p.holder or a.vel.length() < 0.3:
				continue
			out.append({"k": "arrow", "from": a.pos, "to": a.pos + a.vel.normalized() * 2.6, "col": LessonDrills.GOOD})
			if (guide or demo) and LessonDrills.our_holder(p) != null and p.ball.state == Ball.State.HELD:
				out.append({"k": "spot", "at": p.lead_point(a) + a.vel.normalized() * 1.2, "col": LessonDrills.GOLD, "label": "LEAD"})
		if p.ball.state == Ball.State.PASS and p.ball.receiver != null:
			out.append({"k": "ring", "s": p.ball.receiver, "col": LessonDrills.GOLD})
		return out

## Finish the break: the same counter, now with their keeper in goal and `backs` defenders swimming
## back. A goal from it completes it; the break settling, a save, a miss or a lost ball: TRY AGAIN.
class Break extends Drill:
	const START_X := 9.0
	const LANES := {"4": Vector2(START_X, 6.0), "3": Vector2(START_X + 1.0, Geo.GOAL_Y), "2": Vector2(START_X, 14.0)}
	const BACKS := {"3": Vector2(START_X - 2.5, Geo.GOAL_Y + 1.0), "4": Vector2(START_X - 3.0, 7.0)}
	const DEMO_LATE := 0.8          # s: a demo's keeper reacts this late (the shot is in before he moves)
	var backs := 0
	var need := 1
	var goals := 0
	var _think := 0.0
	var _passed := false
	var _bot := RandomNumberGenerator.new()

	func _init() -> void:
		id = "break"
		shooting = true
		_bot.seed = 5

	func instruction() -> String:
		return "PASS IT FORWARD, THEN PULL THE STICK BACK AND SCORE BEFORE THE DEFENSE GETS BACK!"

	func progress() -> String:
		return "COUNTERATTACK GOALS: %d / %d" % [mini(goals, need), need]

	func start(flow: DrillFlow) -> void:
		var p := flow.attack()
		var def_tags: Array = BACKS.keys().slice(0, backs)
		strip_to(p, LANES.keys(), def_tags, true, "3")
		for a in p.attackers:
			place(a, LANES[a.tag])
			a.vel = Vector2(a.top_speed * (PlaySetup.CARRY_SWIM if a == p.holder else PlaySetup.BREAK_SWIM), 0.0)
		for d in p.defenders:
			place(d, BACKS[d.dtag])
			d.vel = Vector2(d.top_speed * 0.6, 0.0)
		p.kind = Play.Kind.COUNTER
		p.counter_t = 5.0
		p.carry = true
		p.keeper_late = DEMO_LATE if demo else 0.06   # (the tutorial keeper: a touch slower than a match's; a demo's, beaten)
		p._hold_ball()
		p.break_n = p.break_numbers()
		_think = 0.6
		_passed = false

	func on_event(_flow: DrillFlow, e: Dictionary) -> void:
		if String(e.k) != "end" or complete:
			return
		if String(e.outcome) == "goal":
			goals += 1
			complete = goals >= need
		elif not demo:
			match String(e.outcome):
				"save":
					fail("SAVED! ON A BREAK, GET CLOSE AND AIM FOR A CORNER, AWAY FROM THE KEEPER.")
				"miss":
					fail("WIDE! AIM INSIDE THE POSTS: THE GOLD RETICLE MUST BE IN THE GOAL.")
				_:
					fail("THE BALL WAS LOST. PASS AHEAD OF YOUR SWIMMERS, AWAY FROM THE DEFENDERS.")

	func tick(flow: DrillFlow, dt: float) -> void:
		super(flow, dt)
		var p := flow.play
		if p == null or p.over or complete or failed:
			return
		if not p.carry and p.ball.state == Ball.State.HELD and not demo:
			fail("THE BREAK IS OVER: THE DEFENSE GOT BACK. SHOOT WHILE YOU STILL HAVE THE EXTRA MAN!")
			return
		if demo:
			# one lead pass forward to a free runner, then the shot into the far corner from the keeper
			_think -= dt
			var h := LessonDrills.our_holder(p)
			if _think <= 0.0 and h != null and p.can_throw():
				_think = 0.3
				if not _passed:
					var best: Swimmer = null
					for a in p.attackers:
						if a != h and not a.out and a.pos.x > h.pos.x - 0.5 and p.pass_risk(p.lead_point(a), a) == null:
							if best == null or a.pos.x > best.pos.x:
								best = a
					if best != null and p.pass_to(best):
						_passed = true
				elif h.pos.x >= 21.0 or not p.carry:
					var y := Geo.GOAL_Y + (1.15 if p.keeper.pos.y < Geo.GOAL_Y else -1.15)
					p.shoot_at(Vector2(Geo.GOAL_X, y), 0.8)

	func marks(flow: DrillFlow) -> Array:
		var out: Array = []
		var p := flow.play
		if p == null:
			return out
		out.append({"k": "arrow", "from": Vector2(START_X + 4.0, Geo.GOAL_Y), "to": Vector2(Geo.FIVE_M, Geo.GOAL_Y), "col": LessonDrills.GOOD})
		for d in p.defenders:
			out.append({"k": "ring", "s": d, "col": LessonDrills.RED, "label": "GETTING BACK"})
		return out

# ============================================================== SHOOTING
## Shoot with the stick. mode: "any" (any shot), "control" (white or yellow power, on target),
## "corner" (a goal across into the far corner, then one inside the near post), "clear" (a defender
## with his arm up: a shot that isn't blocked, on target), "goal" (score).
## The shot blocker (`blocker`) is posed for the lesson: goal side of the shooter, BLOCK_GAP off him,
## his arm held up in the game's own BLOCK state (DefenseFormation.arm_zone: the arm ShotModel stops
## shots on and the aim guide puts its red X on), and giving room (back_off), so he never fouls or
## strips the shooter. Everything a shot does against that arm is the game's.
class Shots extends Drill:
	const SPOT := Vector2(25.0, 11.8)
	const CORNER := 0.3
	const LATE := 0.06
	const CHEAT := 0.2
	## With a blocker the shooter starts further out (BLOCK_SPOT) and the blocker sits BLOCK_GAP goal
	## side of him: far enough off that his hand covers only one side of the goal, leaving a clear lane.
	const BLOCK_SPOT := Vector2(22.0, 11.8)
	const BLOCK_GAP := 2.6           # m goal side of the shooter: out of contact (no foul, no strip)
	var mode := "any"
	var need := 1
	var keeper := false
	var blocker := false
	var spot := SPOT
	var demo_aims: Array = []   # demo: [goal y, power] per shot
	var count := 0
	var cross := 0
	var near := 0
	var note := ""
	var note_t := 0.0
	var _k := 0.0
	var _blocked := false
	var _wait := 1.0
	var _di := 0

	func _init() -> void:
		id = "shots"
		passing = false
		shooting = true

	func instruction() -> String:
		if note_t > 0.0:
			return note
		match mode:
			"any":
				return "PUT YOUR FINGER ON THE STICK, PULL IT BACK, AIM AT THE GOAL AND LET GO!"
			"control":
				return "A CONTROLLED SHOT: PULL BACK TO WHITE OR YELLOW DOTS, ON TARGET, THEN RELEASE"
			"corner":
				return "PULL DOWN TO AIM HIGH, ACROSS: THE FAR CORNER" if cross < 1 else "PULL UP TO AIM LOW, INSIDE THE NEAR POST"
			"clear":
				return "SEE THE RED X? THAT SHOT HITS HIS ARM. AIM WHERE THE DOTS REACH THE GOAL"
		return "BEAT THE DEFENDER AND THE GOALIE: SCORE!"

	func progress() -> String:
		match mode:
			"corner":
				return "FAR CORNER: %d / 1     NEAR POST: %d / 1" % [mini(cross, 1), mini(near, 1)]
			"goal":
				return "GOALS: %d / %d" % [mini(count, need), need]
		return "SHOTS: %d / %d" % [mini(count, need), need]

	func focus() -> String:
		return "stick"

	func start(flow: DrillFlow) -> void:
		var p := flow.attack()
		var s := strip_to(p, ["2"], ["2"] if blocker else [], keeper, "2")
		place(s, BLOCK_SPOT if blocker and spot == SPOT else spot)
		if blocker and not p.defenders.is_empty():
			_pose(p)
		if keeper:
			p.keeper_late = Break.DEMO_LATE if demo else LATE
			if mode == "corner":
				p.keeper_spot = Geo.GOAL_Y - CHEAT if cross >= 1 else NAN
				p.keeper_dive = KeeperDive.LEFT if cross >= 1 else KeeperDive.RIGHT
				if not is_nan(p.keeper_spot):
					p.keeper.pos.y = p.keeper_spot
		p._hold_ball()
		_blocked = false
		_wait = 1.0

	## The blocker in his pose: in the lane, arm up, giving room (never a foul or a strip).
	func _pose(p: Play) -> void:
		if not blocker or p == null or p.defenders.is_empty() or p.attackers.is_empty():
			return
		var d: Swimmer = p.defenders[0]
		var s: Swimmer = p.attackers[0]
		if p.holder != s or p.ball.state != Ball.State.HELD:
			return
		var at := s.pos + (Geo.goal_center() - s.pos).normalized() * BLOCK_GAP
		d.pos = at
		d.home = at
		d.target = at
		d.vel = Vector2.ZERO
		d.mark = s
		d.back_off = 1.0
		d.press = DefenseFormation.Press.BLOCK
		d.press_on = s
		d.press_t = 9.0
		d.block_arm = 1.0
		d.block_side = DefenseFormation.arm_side(d, s.pos)

	func settled(flow: DrillFlow) -> void:
		_pose(flow.play)

	func shot(_flow: DrillFlow, power_k: float) -> void:
		_k = power_k
		_blocked = false
		if mode == "any":
			count += 1
			complete = count >= need

	## Which side of the goal a shot that crossed at `cross_y` went in, from the shooter's side.
	static func corner_of(cross_y: float, from_y: float) -> String:
		var far := (Geo.GOAL_Y - cross_y) * signf(from_y - Geo.GOAL_Y)
		if far >= CORNER:
			return "cross"
		if far <= -CORNER:
			return "near"
		return "middle"

	func _say(t: String) -> void:
		note = t
		note_t = 2.4

	func on_event(flow: DrillFlow, e: Dictionary) -> void:
		if demo:
			if String(e.k) == "end" and String(e.outcome) == "goal":
				count += 1
				complete = count >= demo_aims.size()
			return
		match String(e.k):
			"block":
				_blocked = true
				if mode in ["clear", "goal"]:
					_say("BLOCKED! THE RED X MEANT HIS ARM WAS IN THE WAY. AIM AROUND IT")
				reset_after(1.2)
			"end":
				var out := String(e.outcome)
				var b := flow.play.ball
				var on_target := out in ["goal", "save"]
				match mode:
					"control":
						if on_target and _k < AimGuide.DOT_STEPS[1]:
							count += 1
							complete = count >= need
						elif _k >= AimGuide.DOT_STEPS[1]:
							_say("TOO HARD: THE DOTS WERE RED-ORANGE. PULL BACK A LITTLE LESS")
						elif out == "miss":
							_say("WIDE! KEEP THE GOLD RETICLE INSIDE THE POSTS")
					"corner":
						if out == "goal" and b.shot.has("cross_y"):
							var side := corner_of(float(b.shot.cross_y), b.from.y)
							if cross < 1 and side == "cross":
								cross += 1
							elif cross >= 1 and side == "near":
								near += 1
								complete = true
							else:
								_say("A GOAL, BUT NOT IN THE GOLD ZONE: AIM FOR IT")
						elif out == "save":
							_say("SAVED! AIM RIGHT INTO THE GOLD ZONE")
					"clear":
						if on_target and not _blocked:
							count += 1
							complete = count >= need
					"goal":
						if out == "goal":
							count += 1
							complete = count >= need
						elif out == "save":
							_say("SAVED! TRY THE OTHER SIDE OF THE GOAL")

	func tick(flow: DrillFlow, dt: float) -> void:
		super(flow, dt)
		note_t = maxf(0.0, note_t - dt)
		var p := flow.play
		_pose(p)
		if not demo or complete or p == null or not p.can_throw():
			return
		_wait -= dt
		if _wait > 0.25:
			return
		p.raise_ball(true)
		if _wait > 0.0:
			return
		_wait = 1.6
		# (a demo's shots go round its aims until that many have gone in: it always shows its goals)
		var a: Array = demo_aims[_di % demo_aims.size()]
		_di += 1
		p.shoot_at(Vector2(Geo.GOAL_X, float(a[0])), float(a[1]))

	## A demo pulls the stick back over the run-up to each shot (full and held from the ball going
	## up), aimed and powered as the shot it's about to throw; it lets go as the shot goes.
	const PULL_FROM := 0.95   # s before the shot the pull starts...
	const PULL_FULL := 0.25   # ...and is all the way back
	func demo_knob(flow: DrillFlow) -> Variant:
		var p := flow.play
		if not demo or complete or p == null or demo_aims.is_empty() or not p.can_throw() or _wait > PULL_FROM:
			return null
		var a: Array = demo_aims[_di % demo_aims.size()]
		var aim_t := clampf((Geo.GOAL_Y - float(a[0])) / ShotStick.AIM_SPAN, -1.0, 1.0)
		var pt := clampf((float(a[1]) - AimGuide.SHOT_BASE) / (1.0 - AimGuide.SHOT_BASE), 0.0, 1.0)
		var back := ShotStick.DEAD + pt * (ShotStick.REACH - ShotStick.DEAD)
		var k := clampf((PULL_FROM - _wait) / (PULL_FROM - PULL_FULL), 0.0, 1.0)
		k = 1.0 - (1.0 - k) * (1.0 - k)   # (eased: quick off the mark, settling at the back)
		return Vector2(-back, aim_t * ShotStick.SPREAD * back) * k

	func marks(flow: DrillFlow) -> Array:
		var out: Array = []
		var p := flow.play
		if p == null:
			return out
		match mode:
			"corner":
				if cross < 1:
					out.append({"k": "aim", "y0": Geo.GOAL_Y - Geo.GOAL_HALF + 0.05, "y1": Geo.GOAL_Y - CORNER, "col": LessonDrills.GOLD, "label": "FAR CORNER"})
				else:
					out.append({"k": "aim", "y0": Geo.GOAL_Y + CORNER, "y1": Geo.GOAL_Y + Geo.GOAL_HALF - 0.05, "col": LessonDrills.GOLD, "label": "NEAR POST"})
			"any", "control":
				out.append({"k": "aim", "y0": Geo.GOAL_Y - Geo.GOAL_HALF + 0.05, "y1": Geo.GOAL_Y + Geo.GOAL_HALF - 0.05, "col": LessonDrills.GOOD, "label": "THE GOAL"})
		if blocker:
			for d in p.defenders:
				out.append({"k": "ring", "s": d, "col": LessonDrills.RED})
				# his arm: the red X where a shot that way is stopped (gone while you aim: the guide shows it)
				var z := DefenseFormation.arm_zone(d)
				if not z.is_empty() and not p.attackers.is_empty() and p.holder == p.attackers[0]:
					out.append({"k": "block", "from": p.holder.pos, "at": z.hand, "label": "SHOT BLOCKER", "idle": true})
		return out

# ============================================================== GOALKEEPING
## You're in goal: one of theirs with the ball about 6 m out, and when he shoots you tap: the goal
## opening blocks the middle, the top left jumps LEFT, the bottom right jumps RIGHT (KeeperDive.zone_at).
## `zones`: where his shots can go. A save counts when you dove that way (`guide`, `each`) or dove at
## all (the challenge: `limit` shots, `need` saves, else TRY AGAIN). `practice`: `limit` shots, one
## at each zone in turn, then on, saved or not (the SAVE! or the goal is the feedback).
class Saves extends Drill:
	const SPOTS := [Vector2(23.6, 10.0), Vector2(24.0, 7.4), Vector2(24.0, 12.6), Vector2(24.6, 8.6), Vector2(24.6, 11.4)]
	const HOLD := Vector2(0.9, 1.6)
	const SIDE_AIM := Vector2(0.75, 1.25)
	const MIDDLE_AIM := 0.3
	const DEMO_AIM := 0.35          # of his reach past the lunge: well inside his hands
	var _lunge := -1.0
	var _reach := 0.0
	const DEMO_POWER := 0.45
	var flow_keeper_y := Geo.GOAL_Y
	const NAMES := {KeeperDive.LEFT: "LEFT", KeeperDive.CENTRE: "MIDDLE", KeeperDive.RIGHT: "RIGHT"}
	const TAP_TEXT := {KeeperDive.CENTRE: "TAP BETWEEN THE GOALPOSTS TO BLOCK THE MIDDLE!",
		KeeperDive.LEFT: "TAP THE TOP LEFT TO JUMP LEFT!", KeeperDive.RIGHT: "TAP THE BOTTOM RIGHT TO JUMP RIGHT!"}
	const LABELS := {KeeperDive.CENTRE: "BLOCK", KeeperDive.LEFT: "JUMP LEFT", KeeperDive.RIGHT: "JUMP RIGHT"}
	var zones: Array = [KeeperDive.LEFT, KeeperDive.CENTRE, KeeperDive.RIGHT]
	var need := 3
	var limit := 0               # the challenge: shots he gets (0: as many as it takes)
	var guide := false           # the tap zone for the shot coming is lit
	var each := false            # practice: one save each way in `zones`
	var practice := false        # `limit` shots round the zones, then on: no pass mark
	var saves := 0
	var shots := 0
	var by_side := {}
	var zone := KeeperDive.LEFT
	var _shot_rep := false       # a demo: this rep's one shot has gone
	var _wait := 0.0
	var _dive := {}
	var _order: Array = []

	func _init() -> void:
		id = "saves"
		passing = false
		rng.seed = 41

	func phase() -> int:
		return MatchFlow.Phase.DEFENSE

	func focus() -> String:
		return ""   # (the tap zones run well past the goal: a guided step lights its own, marks)

	func instruction() -> String:
		if demo:
			return "WATCH: THE GOALIE TRACKS THE BALL, THEN DIVES AS THE SHOT COMES"
		if guide and zones.size() == 1:
			return TAP_TEXT[zones[0]]
		if practice:
			return "READ THE SHOT! TAP THE CORRECT ZONE TO MAKE THE SAVE!"
		return "MIDDLE = BLOCK   TOP LEFT = JUMP LEFT   BOTTOM RIGHT = JUMP RIGHT"

	func progress() -> String:
		if practice:
			return "PRACTICE SHOTS: %d / %d     SAVES: %d" % [mini(shots, limit), limit, saves]
		if limit > 0:
			return "SAVES: %d / %d NEEDED     SHOTS: %d / %d" % [saves, need, shots, limit]
		var s := "SAVES: %d / %d" % [mini(saves, need), need]
		if each:
			for z in zones:
				s += "   %s %s" % [NAMES[z], "OK" if int(by_side.get(z, 0)) > 0 else "-"]
		return s

	func start(flow: DrillFlow) -> void:
		var p := flow.defend()
		var shooter := strip(p, PlaySetup.TAGS, true, "3")
		for a in p.attackers.duplicate():
			if a != shooter:
				p.attackers.erase(a)
		place(shooter, SPOTS[rng.randi() % SPOTS.size()])
		p._hold_ball()
		zone = _next_zone()
		_wait = rng.randf_range(HOLD.x, HOLD.y)
		_dive = {}
		_shot_rep = false

	func _next_zone() -> int:
		var left: Array = zones
		if practice:
			# one at each zone in turn, the order shuffled once (the seeded rng: the same every time)
			if shots % zones.size() == 0:
				var order := zones.duplicate()
				for i in range(order.size() - 1, 0, -1):
					var j := rng.randi() % (i + 1)
					var tmp = order[i]
					order[i] = order[j]
					order[j] = tmp
				_order = order
			return _order[shots % _order.size()]
		if each:
			left = zones.filter(func(z): return int(by_side.get(z, 0)) == 0)
			if left.is_empty():
				left = zones
		return left[rng.randi() % left.size()]

	func _aim_y() -> float:
		if demo:
			# (a demo's: where a full dive puts his hands, from where he is; the first one, before
			# his dive's been seen, straight at him: every one's a save)
			if _lunge < 0.0:
				return flow_keeper_y
			var side := float(zone) if zone != KeeperDive.CENTRE else (1.0 if flow_keeper_y < Geo.GOAL_Y else -1.0)
			return clampf(flow_keeper_y + side * (_lunge + _reach * DEMO_AIM), Geo.GOAL_Y - Geo.GOAL_HALF + 0.15, Geo.GOAL_Y + Geo.GOAL_HALF - 0.15)
		if zone == KeeperDive.CENTRE:
			return Geo.GOAL_Y + rng.randf_range(-MIDDLE_AIM, MIDDLE_AIM)
		return Geo.GOAL_Y + float(zone) * rng.randf_range(SIDE_AIM.x, SIDE_AIM.y)

	func their_throw(flow: DrillFlow, dt: float) -> bool:
		var p := flow.play
		if demo and bool(flow.opp_plan.get("shot", false)) and not p.over and p.can_throw():
			# a demo's shot: the wind-up as ever, then thrown exactly where it was aimed (the exact
			# flight your own shots have), so it's never sprayed out of his reach
			flow.opp_plan.t -= dt
			if float(flow.opp_plan.t) <= 0.0:
				var y := float((flow.opp_plan.target as Vector2).y)
				flow.opp_plan = {}
				p._shoot(y, DEMO_POWER, true)
			return true
		if p.over or not p.can_throw() or not flow.opp_plan.is_empty() or flow.opp_holder != p.holder:
			return false
		if demo and _shot_rep:
			reset_after(0.6)   # (a demo's rebound: no second shot at a goalie still getting up, a new rep)
			return true
		_wait -= dt
		if _wait > 0.0:
			return true
		_wait = rng.randf_range(HOLD.x, HOLD.y)   # (a rebound in his hands: he looks, then shoots again)
		flow_keeper_y = p.keeper.pos.y
		_shot_rep = true
		_dive = {}
		p.raise_ball(true)
		flow.opp_plan = {"target": Vector2(Geo.GOAL_X, _aim_y()), "power": DEMO_POWER if demo else rng.randf_range(0.55, 0.8), "shot": true,
			"t": MatchFlow.OPP_SHOT_WINDUP * KeeperDuel.WINDUP}
		flow.events.append({"k": "windup"})
		return true

	func dived(side: int) -> void:
		_dive = {"tapped": true, "side": side}

	func on_event(_flow: DrillFlow, e: Dictionary) -> void:
		match String(e.k):
			"save":
				if demo:
					saves += 1
				elif not _dive.is_empty() and (limit > 0 or not (each or guide) or int(_dive.side) == zone) and zone in zones:
					if limit > 0 or not each or int(by_side.get(zone, 0)) == 0:
						saves += 1
						by_side[zone] = int(by_side.get(zone, 0)) + 1
				_dive = {}
			"end":
				if String(e.outcome) in ["goal", "save", "miss"]:
					shots += 1
				if demo:
					complete = saves >= 3
				elif practice:
					complete = shots >= limit
				elif limit <= 0:
					var all_each := true
					for z in zones:
						if each and int(by_side.get(z, 0)) == 0:
							all_each = false
					complete = saves >= need and all_each
				elif saves >= need:
					complete = true
				elif shots >= limit:
					fail("%d OF %d SAVED: YOU NEED %d. WAIT FOR THE SHOT: MIDDLE = BLOCK, TOP LEFT = JUMP LEFT, BOTTOM RIGHT = JUMP RIGHT." % [saves, limit, need])

	## A demo's goalie dives himself, through the same duel your tap goes through, at the moment
	## the bot aims for (KeeperDuel.bot) with none of its error: every save shown is a clean one.
	func tick(flow: DrillFlow, dt: float) -> void:
		super(flow, dt)
		var du := flow.duel
		if not demo or du == null or du.tapped or du.state != KeeperDuel.State.FLIGHT:
			return
		var go := du.flight - du.ideal_up(KeeperDuel.BOT_AIM) * du.slowmo
		_lunge = du.lunge
		_reach = du.reach
		if du.t < maxf(0.08, go) - dt:
			return
		# his own dive model, run ahead to the ball's arrival for each way he could go: the one that
		# has the ball deepest in his hands (none covers it and it's at him: the body block)
		var left := (du.flight - du.t) / maxf(du.slowmo, 0.01)
		var best := 99
		var best_at := INF
		for side in [KeeperDive.LEFT, KeeperDive.CENTRE, KeeperDive.RIGHT]:
			var a: KeeperDive = du._new_dive(side)
			a.advance(left)
			var at := a.covers(du.cross_y)
			if at >= 0.0 and at < best_at:
				best_at = at
				best = side
		if best != 99:
			du.dive(best)

	func marks(flow: DrillFlow) -> Array:
		var out: Array = []
		var p := flow.play
		if p == null or demo:
			return out
		if guide:
			out.append({"k": "goal", "side": zone, "col": LessonDrills.GOLD, "label": "TAP HERE: " + String(LABELS[zone])})
		elif not p.attackers.is_empty():
			out.append({"k": "ring", "s": p.attackers[0], "col": LessonDrills.RED, "label": "SHOOTER"})
		return out

# ============================================================== EXCLUSIONS
## Your full six against their six: the centre on 2 m with his man on his back. A ball into him
## from the open side (Play.center_entry "open": the green ring) and his beaten man hangs on: the
## game's own exclusion roll (Play._roll_center_foul). Completes when your attack draws one.
class CentreFeed extends Drill:
	const DEMO_FEED := 5.0      # s: a demo feeds the centre by now, open side or not
	const DEMO_HOLD := 0.45     # s: the centre has it this long, and the whistle goes
	var need := 1
	var drawn := 0
	var _wait := 1.2
	var _ri := 0
	var _t := 0.0
	var _fed := 0.0

	func _init() -> void:
		id = "centre"
		shooting = true

	func instruction() -> String:
		return "WORK IT AROUND. WHEN YOUR CENTER IS RINGED GREEN, TAP HIM: HIS MAN MAY BE EXCLUDED!"

	func progress() -> String:
		return "EXCLUSIONS DRAWN: %d / %d" % [mini(drawn, need), need]

	func start(flow: DrillFlow) -> void:
		var p := flow.attack()
		p.shot_clock = INF
		p.ai_drop = -1   # (their plain PRESS: no drop to take the entry away; the lesson says a drop would)
		var h := by_tag(p.attackers, "3")
		if h != null:
			p.give_ball(h)
		_wait = 1.2
		_t = 0.0
		_fed = 0.0

	func on_event(_flow: DrillFlow, e: Dictionary) -> void:
		if String(e.k) == "exclusion":
			drawn += 1
			if drawn >= need:
				complete = true

	func rep_over(_flow: DrillFlow) -> bool:
		return true

	func tick(flow: DrillFlow, dt: float) -> void:
		super(flow, dt)
		var p := flow.play
		if p == null or p.over:
			return
		if p.man_up > 0.0 and not complete:
			reset_after(1.5)   # (practice: the power play isn't this step's; a fresh 6 on 6)
		if not demo or complete:
			return
		_t += dt
		var c := by_tag(p.attackers, "C")
		var h := LessonDrills.our_holder(p)
		# the centre has it, his guard on his back: the whistle the game's roll gives most of the
		# time (Play._roll_center_foul), here every time: the real exclusion (Play._exclusion)
		if c != null and h == c and p.man_up <= 0.0:
			_fed += dt
			if _fed >= DEMO_HOLD:
				var g: Swimmer = null
				for d in p.defenders:
					if d.mark == c and not d.out:
						g = d
				if g == null:
					g = p._nearest_defender(c.pos)
				if g != null:
					p._exclusion(g, c)
			return
		if h == null or not p.can_throw():
			return
		_wait -= dt
		if _wait > 0.0:
			return
		_wait = 1.1
		if c != null and h != c and (p.center_entry(h.pos, c) == "open" or (_t >= DEMO_FEED and p.pass_risk(c.pos, c) == null)):
			p.pass_to(c)
			return
		var next := String(LessonDrills.ARC[_ri % LessonDrills.ARC.size()])
		_ri += 1
		var m := by_tag(p.attackers, next)
		if m != null and m != h:
			p.pass_to(m)

	func marks(flow: DrillFlow) -> Array:
		var out: Array = []
		var p := flow.play
		if p == null or p.man_up > 0.0:
			return out
		var c := by_tag(p.attackers, "C")
		var h := LessonDrills.our_holder(p)
		if c == null:
			return out
		var open := h != null and h != c and p.center_entry(h.pos, c) == "open"
		out.append({"k": "ring", "s": c, "col": LessonDrills.GOOD if open else LessonDrills.GOLD, "label": "OPEN! FEED HIM" if open else "YOUR CENTER"})
		for d in p.defenders:
			if d.mark == c and not d.out:
				out.append({"k": "ring", "s": d, "col": LessonDrills.RED, "label": "HIS GUARD"})
		if h != null and h != c and p.ball.state == Ball.State.HELD:
			out.append({"k": "lane", "from": h.pos, "to": c.pos, "ok": open})
		return out

## THREE EXCLUSIONS AND OUT: their attack, held, the ball with their centre, and your 2 m defender
## on him, already on two exclusions. He fouls him (ordinary fouls: the whistle, a free throw, and
## nothing counted, as often as he likes), then he's excluded a third time (the real
## Play._exclusion, collected by MatchFlow as in a match: ROLLED and the game's own notice, his
## replacement named).
class ExclusionsOut extends Drill:
	const BEATS := [0.9, 2.1, 3.3]     # s into a rep: foul, foul, exclusion (later reps: foul, exclusion)
	const NEXT_REP := 1.6
	var who_player: PoloPlayer = null
	var who: Swimmer = null
	var fouls := 0
	var reps := 0
	var _t := 0.0
	var _beat := 0
	var _after := -1.0

	func _init() -> void:
		id = "excl_out"
		passing = false
		demo = true
		demo_keeper = 1.0

	func phase() -> int:
		return MatchFlow.Phase.DEFENSE

	func excl(flow: DrillFlow) -> int:
		return flow.state.pf_of(who_player)

	func instruction() -> String:
		return "WATCH: FOULS DON'T COUNT AGAINST HIM. EXCLUSIONS DO: THREE AND HE'S OUT"

	func progress() -> String:
		return "EXCLUSIONS: %d / 3" % mini(_last_excl, 3)

	var _last_excl := 0

	func start(flow: DrillFlow) -> void:
		var p := flow.defend()
		p.shot_clock = INF
		who = null
		var c := by_tag(p.attackers, "C")
		for d in p.defenders:
			if (who_player != null and d.player == who_player) or (who_player == null and d.dtag == "C"):
				who = d
		if who == null and not p.defenders.is_empty():
			who = p.defenders[0]
		if who_player == null and who != null:
			who_player = who.player
		if who_player != null and flow.state.pf_of(who_player) < MatchState.ROLL_AT - 1:
			# (he comes in already on two: the demo shows only the third, the one that rolls him)
			flow.state.pf[who_player.id] = MatchState.ROLL_AT - 1
		if c != null:
			p.give_ball(c)
		reps += 1
		_t = 0.0
		_beat = 1 if reps > 1 else 0   # (after the first: one foul, then the exclusion)

	func their_throw(_flow: DrillFlow, _dt: float) -> bool:
		return true   # (their centre holds it: this is about the whistles)

	func rep_over(_flow: DrillFlow) -> bool:
		return true   # (a possession that ended some other way: a fresh one, the count kept)

	func tick(flow: DrillFlow, dt: float) -> void:
		super(flow, dt)
		var p := flow.play
		if complete or p == null:
			return
		_last_excl = excl(flow)
		for d in p.defenders:
			d.back_off = 1.0   # (no holding fouls of their own: the demo's whistles are its own beats)
		if _after >= 0.0:
			_after += dt
			if _after > 3.4:
				complete = true
			return
		_t += dt
		if _beat >= BEATS.size():
			if _t > BEATS[BEATS.size() - 1] + NEXT_REP:
				if _last_excl >= 3:
					_after = 0.0
				else:
					flow.start_rep()
			return
		if _t < BEATS[_beat] or p.freeze > 0.0 or who == null or who.out:
			return
		var c := by_tag(p.attackers, "C")
		if c == null:
			return
		if _beat < BEATS.size() - 1:
			fouls += 1
			p._ordinary_foul(c, who, false)
		else:
			p._exclusion(who, c)
		_beat += 1

	func marks(flow: DrillFlow) -> Array:
		if who == null or who.out:
			return [{"k": "spot", "at": Geo.REENTRY, "col": LessonDrills.RED, "label": "EXCLUDED: %d / 3" % excl(flow)}]
		return [{"k": "ring", "s": who, "col": LessonDrills.RED if excl(flow) >= 2 else LessonDrills.GOLD,
			"label": "EXCLUSIONS: %d / 3" % excl(flow)}]

# ============================================================== 6 ON 5
## Your power play: their man in the box (Play.open_man_up: the 4-2, the 20 s man-up clock that
## starts on the first pass). mode: "watch" (the ball goes round by itself), "pass" (passes in the
## 6 on 5), "clear" (a shot that isn't blocked, on target), "score" (a goal before it's 6 on 6 again).
class ManUp extends Drill:
	var mode := "pass"
	var need := 3
	var count := 0
	var _passer: Swimmer = null
	var _wait := 1.0
	var _ri := 0
	var _blocked := false
	var note := ""
	var note_t := 0.0

	func _init() -> void:
		id = "manup"
		shooting = true

	func instruction() -> String:
		if note_t > 0.0:
			return note
		match mode:
			"watch":
				return "WATCH THE BALL MOVE: EVERY PASS MAKES THE FIVE DEFENDERS SHIFT"
			"pass":
				return "6 ON 5! MOVE THE BALL AROUND THE 4-2: THEY CAN'T COVER EVERYONE"
			"clear":
				return "FIND THE OPEN MAN (GREEN RING) AND SHOOT WHERE THERE'S NO RED X"
		return "SCORE BEFORE THE 20 SECONDS RUN OUT AND IT'S 6 ON 6 AGAIN!"

	func progress() -> String:
		match mode:
			"watch":
				return "6 ON 5"
			"pass":
				return "PASSES IN THE 6 ON 5: %d / %d" % [mini(count, need), need]
			"clear":
				return "CLEAN SHOTS: %d / %d" % [mini(count, need), need]
		return "POWER PLAY GOALS: %d / %d" % [mini(count, need), need]

	func start(flow: DrillFlow) -> void:
		var p := flow.attack()
		p.shot_clock = Play.SHOT_CLOCK
		p.open_man_up(Play.MAN_UP_TIME, null)
		var h := by_tag(p.attackers, "3")
		if h != null and not h.out:
			p.give_ball(h)
		_passer = null
		_wait = 1.2
		_blocked = false

	func thrown(flow: DrillFlow) -> void:
		_passer = flow.play.ball.passer

	func shot(_flow: DrillFlow, _k: float) -> void:
		_blocked = false

	func on_event(flow: DrillFlow, e: Dictionary) -> void:
		match String(e.k):
			"catch":
				if mode in ["pass", "watch"] and _passer != null and bool(e.get("pass", true)) and flow.play.man_up > 0.0:
					count += 1
					if mode == "pass" and count >= need:
						complete = true
					if mode == "watch" and count >= 6:
						complete = true
				_passer = null
			"block":
				_blocked = true
				note = "BLOCKED! A DEFENDER'S ARM WAS IN THE LANE (THE RED X)"
				note_t = 2.2
			"even":
				if mode == "score" and not complete and not demo:
					fail("TIME'S UP: THE EXCLUDED PLAYER IS BACK. MOVE IT QUICKLY AND SHOOT FROM THE OPEN MAN.")
			"end":
				var out := String(e.outcome)
				if mode == "clear" and out in ["goal", "save"] and not _blocked:
					count += 1
					complete = count >= need
				elif mode == "score":
					if out == "goal":
						count += 1
						complete = count >= need
					elif not demo and not complete:
						fail("NO GOAL THIS TIME. PASS UNTIL SOMEONE IS OPEN, THEN SHOOT AWAY FROM THE BLOCKERS.")

	func tick(flow: DrillFlow, dt: float) -> void:
		super(flow, dt)
		note_t = maxf(0.0, note_t - dt)
		var p := flow.play
		if p == null or p.over or complete:
			return
		if mode in ["pass", "clear"] and p.man_up <= 0.0 and p.excluded == null:
			reset_after(0.8)   # (practice: it's 6 on 6 again, so a new power play)
		if not demo:
			return
		var h := LessonDrills.our_holder(p)
		if h == null or not p.can_throw():
			return
		_wait -= dt
		if _wait > 0.0:
			return
		_wait = 1.2
		var order := ["1", "2", "3", "4", "5", "C"]
		for i in order.size():
			var m := by_tag(p.attackers, String(order[(_ri + i) % order.size()]))
			if m != null and m != h and not m.out:
				_ri += i + 1
				if p.pass_to(m):
					thrown(flow)
				return

	## The 6 on 5 numbers (by the 4-2's attacker tags, PlaySetup.HOME_4_2): 1, 2, 3, 6 down the
	## 2 m line from the top, 4 and 5 out at 5 m (top, bottom).
	const NUMBERS_4_2 := {"5": "1", "4": "2", "C": "3", "1": "6", "3": "4", "2": "5"}

	func marks(flow: DrillFlow) -> Array:
		var out: Array = []
		var p := flow.play
		if p == null:
			return out
		for a in p.attackers:
			if a.out:
				continue
			out.append({"k": "label", "s": a, "text": String(NUMBERS_4_2.get(a.tag, a.tag)), "col": LessonDrills.WHITE})
		if p.man_up > 0.0:
			out.append({"k": "spot", "at": Geo.REENTRY, "col": LessonDrills.RED, "label": "EXCLUDED"})
		return out

## Their power play, one of yours in the box: the game's own man-down zone (ManDownZone) defends it
## and you're in goal. mode: "watch" (the bot keeper, the zone to look at) or "stop" (no goal until
## it's 6 on 6 again, or the possession ends without one).
class ManDown extends Drill:
	var mode := "stop"

	func _init() -> void:
		id = "mandown"
		passing = false

	func phase() -> int:
		return MatchFlow.Phase.DEFENSE

	func focus() -> String:
		return "goal" if not demo else ""

	func instruction() -> String:
		if demo:
			return "WATCH YOUR FIVE: THEY PACK THE MIDDLE AND GET ARMS UP IN THE LANES"
		return "THEY HAVE 6 ON 5: STOP THEM! TAP YOUR GOAL WHEN THEY SHOOT"

	func progress() -> String:
		return "HOLD THEM UNTIL IT'S 6 ON 6"

	func start(flow: DrillFlow) -> void:
		var p := flow.defend()
		p.shot_clock = Play.SHOT_CLOCK
		p.open_man_up(Play.MAN_UP_TIME, null)

	func on_event(_flow: DrillFlow, e: Dictionary) -> void:
		match String(e.k):
			"even":
				complete = true   # (they never scored in the 6 on 5)
			"end":
				var out := String(e.outcome)
				if out in ["goal", "penalty"]:
					if demo:
						complete = true
					else:
						fail("THEY SCORED ON THE POWER PLAY. WATCH THE SHOOTER'S ARM AND TAP AS HE SHOOTS.")
				else:
					complete = true

	func rep_over(_flow: DrillFlow) -> bool:
		return true

	## A demo is about the zone moving: their ball goes round the 4-2 and nobody shoots.
	var _wait := 1.4
	var _ri := 0
	var _passes := 0
	func their_throw(flow: DrillFlow, dt: float) -> bool:
		if not demo:
			return false
		var p := flow.play
		if p.over or not p.can_throw():
			return true
		_wait -= dt
		if _wait > 0.0:
			return true
		_wait = 1.4
		var order := ["1", "2", "3", "4", "5", "C"]
		for i in order.size():
			var m := by_tag(p.attackers, String(order[(_ri + i) % order.size()]))
			if m != null and m != p.holder and not m.out:
				_ri += i + 1
				if p.pass_to(m):
					_passes += 1
					if _passes >= 6:
						complete = true
				break
		return true

	func marks(flow: DrillFlow) -> Array:
		var out: Array = []
		var p := flow.play
		if p == null:
			return out
		for d in p.defenders:
			if not d.out:
				out.append({"k": "ring", "s": d, "col": LessonDrills.CYAN})
		if p.man_up > 0.0:
			out.append({"k": "spot", "at": Geo.REENTRY, "col": LessonDrills.RED, "label": "EXCLUDED"})
		return out

# ============================================================== THE DROPS
## Your defence against their set attack, with drop `f` as your gameplan (MatchFlow.drop): the
## formation is the game's own (DefenseFormation), called with the real CALL DROP (FormationBar).
## mode: "explain" (their ball held, everyone's number shown), "watch" (called for you, their ball
## goes round the arc with no shots, every defender's job shown), "call" (their ball held until
## you call it, then live), "defend" (a whole real possession: call it and stop them scoring),
## "swaps" (3-4: you call it, then their ball goes round the arc and the piston swaps are counted).
## need: possessions to stop in a row ("defend") or swaps to see ("swaps"). rule ("defend"):
## "no_excl" (an exclusion drawn fails it: 4-5's two men on the center), "shots" (only a
## possession that ends on their shot counts: the 5 DROP's outside shooters).
class Drop extends Drill:
	var f: int = DefenseFormation.F.M_DROP
	var mode := "explain"
	var need := 1
	var rule := ""
	var called := false
	var passes := 0
	var stops := 0
	var swaps := 0
	var _last_in := ""
	var _shot := false
	var _wait := 1.6
	var _ri := 0
	var _after := -1.0
	var _formed := false

	func _init() -> void:
		id = "drop"
		passing = false
		calls = true

	func phase() -> int:
		return MatchFlow.Phase.DEFENSE

	func focus() -> String:
		if mode in ["call", "swaps"] and not called:
			return "drop"
		return "goal" if mode == "defend" and called else ("drop" if mode == "defend" else "")

	func instruction() -> String:
		var nm: String = DefenseFormation.NAMES[f]
		match mode:
			"explain":
				return "YOUR SIX DEFENDERS: X1 TO X5 ROUND THE ARC, X6 ON THEIR CENTER"
			"watch":
				return "WATCH THE %s: THE ARROWS SHOW WHERE EACH DEFENDER IS GOING" % nm
			"call":
				return "TAP CALL DROP (BOTTOM RIGHT) TO SWITCH FROM PRESS TO THE %s" % nm if not called else "THE %s IS ON! WATCH IT DEFEND" % nm
			"swaps":
				return "CALL THE %s YOURSELF" % nm if not called else "WATCH THE GOLD PISTONS: ONE COMES OUT, THE OTHER DROPS IN"
		match rule:
			"no_excl":
				return "CALL THE %s. NO GOAL, AND NO EXCLUSION DRAWN ON THEIR CENTER" % nm
			"shots":
				return "CALL THE %s. THEY'LL SHOOT FROM OUTSIDE: TAP YOUR GOAL TO STOP IT" % nm
		if need > 1:
			return "CALL THE %s AND STOP THEM %d TIMES IN A ROW" % [nm, need]
		return "CALL THE %s, THEN STOP THEM SCORING. TAP YOUR GOAL WHEN THEY SHOOT" % nm

	func progress() -> String:
		var nm: String = DefenseFormation.NAMES[f]
		if mode == "swaps":
			return "PISTON SWAPS: %d / %d" % [swaps, need]
		if mode == "defend" and need > 1:
			return "STOPS IN A ROW: %d / %d" % [stops, need]
		match mode:
			"call", "defend":
				return "%s CALLED: %s" % [nm, "YES" if called else "NOT YET"]
		return "FORMATION: %s" % (DefenseFormation.NAMES[flow_formation] if flow_formation >= 0 else "PRESS")

	var flow_formation := -1

	func start(flow: DrillFlow) -> void:
		flow.drop = f
		flow.first_drop = f
		var p := flow.defend()
		p.shot_clock = Play.SHOT_CLOCK if mode == "defend" else INF
		called = false
		_formed = false
		_after = -1.0
		_wait = 1.6
		_shot = false
		_last_in = ""
		flow_formation = DefenseFormation.F.PRESS

	func their_throw(flow: DrillFlow, dt: float) -> bool:
		var p := flow.play
		match mode:
			"explain":
				return true
			"call":
				return not called
			"defend":
				return false
			"swaps":
				if not called:
					return true
		# watch (and swaps once it's called): no shots, the ball round the arc once the drop is set
		if p.over or not p.can_throw() or not _formed:
			return true
		_wait -= dt
		if _wait > 0.0:
			return true
		_wait = 1.8
		var h := p.holder
		for i in LessonDrills.ARC.size():
			var tag := String(LessonDrills.ARC[(_ri + i) % LessonDrills.ARC.size()])
			var m := by_tag(p.attackers, tag)
			if m != null and m != h and not m.out:
				_ri += i + 1
				if p.pass_to(m):
					passes += 1
				break
		return true

	func on_event(_flow: DrillFlow, e: Dictionary) -> void:
		match String(e.k):
			"formation":
				flow_formation = int(e.f)
				if int(e.f) == f:
					_formed = true
					called = true
					if mode == "call":
						_after = 0.0
			"drop_called":
				if int(e.f) == f:
					called = true
			"piston":
				# (the first one is the drop going on; every change after it is a swap)
				var now_in := String(e.get("in", ""))
				if mode == "swaps" and called and _formed and now_in != "":
					if _last_in != "" and now_in != _last_in:
						swaps += 1
					_last_in = now_in
			"shot":
				_shot = true
			"exclusion":
				if mode == "defend" and rule == "no_excl" and called and not complete:
					fail("THEY DREW AN EXCLUSION. TWO MEN ON THEIR CENTER SHOULD STOP THAT: TRY AGAIN.")
			"end":
				if mode == "defend" and not complete and not failed:
					var out := String(e.outcome)
					if not called:
						fail("THE POSSESSION ENDED BEFORE YOU CALLED THE %s. TAP CALL DROP EARLY." % DefenseFormation.NAMES[f])
					elif out in ["goal", "penalty"]:
						fail("THEY SCORED. THE %s WAS ON: TRY AGAIN, AND TAP YOUR GOAL AS THEY SHOOT." % DefenseFormation.NAMES[f])
					elif rule == "shots" and not _shot:
						pass   # (no shot this time: the next possession is theirs to shoot)
					else:
						stops += 1
						complete = stops >= need
				elif mode == "call" and called:
					complete = true

	func rep_over(_flow: DrillFlow) -> bool:
		return true

	func tick(flow: DrillFlow, dt: float) -> void:
		super(flow, dt)
		var p := flow.play
		if p == null or p.over or complete:
			return
		if mode == "watch" and not called and DefenseFormation.active(p):
			called = flow.select_formation(f)
		if mode == "watch" and passes >= 5:
			complete = true
		if mode == "swaps" and swaps >= need and _after < 0.0:
			_after = 2.5   # (a moment to see the last swap, then on)
		if _after >= 0.0:
			_after += dt
			if _after > 4.0:
				complete = true

	func marks(flow: DrillFlow) -> Array:
		var out: Array = []
		var p := flow.play
		if p == null:
			return out
		var key := LessonDrills.key_men(f)
		for d in p.defenders:
			if d.out:
				continue
			# no words: rings and arrows only (the picture says who goes where)
			var col: Color = LessonDrills.GOLD if LessonDrills.d_name(d) in key else LessonDrills.CYAN
			out.append({"k": "ring", "s": d, "col": col})
			if mode == "explain":
				continue
			if d.fspot != Vector2.INF and d.pos.distance_to(d.fspot) > 0.7:
				out.append({"k": "arrow", "from": d.pos, "to": d.fspot, "col": col})
			elif d.duty == DefenseFormation.Duty.SPLIT:
				# sitting in the split: a fork of arrows out to the two men he's between
				for m in [by_tag(p.attackers, d.dtag), by_tag(p.attackers, "3")]:
					if m != null and not m.out:
						out.append({"k": "arrow", "from": d.pos, "to": d.pos.lerp(m.pos, 0.45), "col": col})
		var c := by_tag(p.attackers, "C")
		if c != null:
			out.append({"k": "ring", "s": c, "col": LessonDrills.RED})
		return out

## The defenders a drop is about (lit gold): who drops, splits, pistons or sits behind.
static func key_men(f: int) -> Array:
	match f:
		DefenseFormation.F.M_DROP:
			return ["X2", "X3", "X4", "X6"]
		DefenseFormation.F.THREE_FOUR:
			return ["X3", "X4", "X6"]
		DefenseFormation.F.FOUR_FIVE:
			return ["X4", "X5", "X6"]
		DefenseFormation.F.FIVE_DROP:
			return ["X5", "X6"]
	return []

# ============================================================== THE HUD (no play)
## The match HUD lesson's scene: your attack set up, held still (the screen's HUD is what's taught).
class Still extends Drill:
	var side := MatchFlow.Phase.ATTACK

	func _init() -> void:
		id = "still"
		passing = false

	func phase() -> int:
		return side

	func start(flow: DrillFlow) -> void:
		if side == MatchFlow.Phase.DEFENSE:
			var p := flow.defend()
			p.shot_clock = Play.SHOT_CLOCK
		else:
			var p := flow.attack()
			p.shot_clock = Play.SHOT_CLOCK

	func their_throw(_flow: DrillFlow, _dt: float) -> bool:
		return true
