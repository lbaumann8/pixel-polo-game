extends RefCounted
## LEARN WP: the title's button, the hub, the reward rules, every gameplay lesson played start to
## finish by a bot that only uses the game's own actions (a tap's pass, the stick's shot, a dive,
## CALL DROP), every UI walkthrough taken with real clicks through its highlight, and the sandbox
## (nothing of a walkthrough's practice career reaches the player's career, coins or settings).
##   godot --headless --path game -- --test learn_wp [lesson ids...]
##   godot --path game --resolution 960x540 -- --test learn_wp_png <dir>

var r
var tree: SceneTree
var only: Array = []
const FRAME := 1.0 / 30.0
const LESSON_LIMIT := 900.0   # s of play a lesson may take the bot (retries included)

func run(runner, ids: Array = []) -> void:
	r = runner
	tree = r.get_tree()
	only = ids
	print("learn wp")
	var kept := _keep()
	await _title()
	await _hub()
	_rewards()
	_registry()
	for l in LearnWP.LESSONS:
		if not only.is_empty() and not String(l.id) in only:
			continue
		if String(l.kind) == "play":
			await _play_lesson(String(l.id))
		else:
			await _walk(String(l.id))
	await _shot_blocker()
	await _demos_always_work()
	await _skip_demo()
	await _leave_early()
	await _injury_offer()
	_restore(kept)
	Game.history.clear()
	Game.goto("title", {}, false)
	await _frames(2)

func _keep() -> Dictionary:
	return {"done": Store.learn_done.duplicate(), "claimed": Store.learn_paid, "bank": Store.bank.to_dict(),
		"career": Game.career, "settings": Game.settings.duplicate(true)}

func _restore(k: Dictionary) -> void:
	Store.learn_done = k.done
	Store.learn_paid = int(k.claimed)
	Store.bank = CoinVault.from_dict(k.bank)
	Game.career = k.career
	Game.settings = k.settings

func _frames(n: int = 3) -> void:
	for _i in n:
		await tree.process_frame

# ------------------------------------------------------------------ the main menu
func _title() -> void:
	var kept_career = Game.career
	Game.career = null
	Game.history.clear()
	Game.goto("title", {}, false)
	await _frames(4)
	var scr := Game.current_screen
	var cont := scr.find_child("Continue", true, false) as Button
	var nc := scr.find_child("NewCareer", true, false) as Button
	var lw := scr.find_child("LearnWP", true, false) as Button
	r.check(cont != null and nc != null and lw != null, "T1: CONTINUE, NEW CAREER and LEARN WP on the title")
	if lw == null or nc == null or cont == null:
		Game.career = kept_career
		return
	var a := nc.get_global_rect()
	var b := lw.get_global_rect()
	r.check(lw.get_parent() == nc.get_parent() and lw.get_index() == nc.get_index() + 1, "T2: LEARN WP is the button right under NEW CAREER")
	r.check(is_equal_approx(a.size.x, b.size.x) and is_equal_approx(a.size.y, b.size.y), "T3: the same size as NEW CAREER (%s vs %s)" % [b.size, a.size])
	r.check(absf(a.position.x - b.position.x) < 0.5 and b.position.y > a.end.y and b.position.y - a.end.y < 10.0, "T4: aligned under it, evenly spaced")
	var gap1 := a.position.y - cont.get_global_rect().end.y
	var gap2 := b.position.y - a.end.y
	r.check(absf(gap1 - gap2) < 0.5, "T5: the same gap as CONTINUE to NEW CAREER")
	var vs := scr.get_viewport_rect().size
	r.check(b.end.y <= vs.y and not lw.disabled, "T6: fully on screen and pressable with no career")
	lw.pressed.emit()
	await _frames(4)
	r.check(Game.current_name == "learn_wp", "T7: LEARN WP opens the hub, no save needed")
	Game.career = kept_career

# ------------------------------------------------------------------ the hub
func _hub() -> void:
	LearnWP.selected = "pass"
	Game.goto("learn_wp", {}, false)
	await _frames(5)
	var scr := Game.current_screen
	r.check(scr.find_child("RewardBanner", true, false) != null, "H1: the reward banner is there")
	r.check(scr.find_child("Cat_wp", true, false) != null and scr.find_child("Cat_ui", true, false) != null, "H2: both categories")
	var lessons := scr.find_child("Lessons", true, false)
	r.check(lessons != null and lessons.get_child_count() == LearnWP.in_category(LearnWP.WP).size(), "H3: LEARN WATER POLO lists its lessons")
	r.check(scr.find_child("Lesson_pass", true, false) is Button, "H4: every lesson is a tile to tap")
	(scr.find_child("Cat_ui", true, false) as Button).pressed.emit()
	await _frames(3)
	lessons = scr.find_child("Lessons", true, false)
	var n_ui := 0
	for ch in lessons.get_children():
		if not ch.is_queued_for_deletion():
			n_ui += 1
	r.check(n_ui == LearnWP.in_category(LearnWP.UI_CAT).size() and LearnWP.category == LearnWP.UI_CAT, "H5: LEARN THE UI lists its lessons")
	r.check(float(scr.get("fit_scale")) >= 0.99, "H6: the hub fits the screen as drawn (fit %.2f)" % float(scr.get("fit_scale")))
	var page: ScrollContainer = scr.get("_page")
	r.check(page != null and page.get_v_scroll_bar().max_value <= page.size.y + 1.0, "H7: the page itself never scrolls")
	var lp := scr.find_child("LessonPanel", true, false) as Control
	var vs := scr.get_viewport_rect().size
	r.check(lp != null and lp.get_global_rect().end.y <= vs.y - 1.0, "H8: the lesson panel ends on screen (%s in %s, page %s, body min %s)" % [
		lp.get_global_rect() if lp != null else Rect2(), vs, page.size if page != null else Vector2(), scr.body.get_combined_minimum_size()])
	(scr.find_child("Cat_wp", true, false) as Button).pressed.emit()
	await _frames(2)

# ------------------------------------------------------------------ rewards
func _rewards() -> void:
	var kept := _keep()
	Store.learn_done = []
	Store.learn_paid = 0
	Store.bank = CoinVault.new()
	var ids := LearnWP.ids()
	r.check(LearnWP.unlocked("pass") and not LearnWP.unlocked("shoot") and LearnWP.locked_by("keeper") == "shoot"
		and LearnWP.unlocked("ui_roster"), "L1: HOW TO PLAY unlocks in order (the menus don't)")
	var res := LearnProgress.complete(String(ids[0]))
	r.check(LearnWP.unlocked("shoot") and not LearnWP.unlocked("keeper"), "L2: finishing a lesson unlocks the next one")
	r.check(int(res.paid) == 2 and Store.bank.balance == 2 and int(res.earned) == 2, "R1: the 1st lesson pays exactly 2 Polo Points")
	var paid := 0
	for i in range(1, 5):
		paid += int(LearnProgress.complete(String(ids[i])).paid)
	r.check(paid == 8 and Store.bank.balance == 10, "R2: every lesson pays 2 (5 lessons = 10)")
	var again := LearnProgress.complete(String(ids[4]))
	r.check(not bool(again.first) and int(again.paid) == 0 and Store.bank.balance == 10 and LearnProgress.count() == 5, "R3: a replay changes nothing")
	for _k in 3:
		LearnProgress.complete(String(ids[2]))
	r.check(Store.bank.balance == 10 and Store.learn_paid == 10, "R4: repeated completions can't pay again")
	for i in range(5, 10):
		LearnProgress.complete(String(ids[i]))
	r.check(Store.bank.balance == 20 and Store.learn_paid == 20, "R5: 10 lessons = 20")
	# a payment already made can't be made again, even with the paid total put back (the txn id)
	Store.learn_paid = 18
	LearnProgress.complete(String(ids[0]))
	r.check(Store.bank.balance == 20 and Store.learn_paid == 20, "R6: the same payment's credit is never taken twice")
	# an old +5-per-5 save (1 milestone = 5 paid, 9 done): the next lesson pays the difference
	Store.learn_paid = 5
	Store.learn_done = ids.slice(0, 9)
	Store.bank = CoinVault.new()   # (an old save has no learnwp2_ payments)
	var bank_before := Store.bank.balance
	res = LearnProgress.complete(String(ids[9]))
	r.check(int(res.paid) == 15 and Store.bank.balance == bank_before + 15 and Store.learn_paid == 20, "R6b: an old save is topped up to 2 a lesson (paid %d)" % int(res.paid))
	r.check(LearnProgress.potential() == LearnWP.LESSONS.size() * 2 and LearnProgress.left() == (LearnWP.LESSONS.size() - 10) * 2, "R6c: worth 2 a lesson in all")
	r.check(not LearnProgress.complete("no_such_lesson").first and LearnProgress.count() == 10, "R7: an unknown id never counts")
	r.check(LearnProgress.total() == LearnWP.LESSONS.size(), "R8: the total is the real lesson count (%d)" % LearnProgress.total())
	# account-wide: kept with the shared Polo Points, never in a career
	var src := FileAccess.get_file_as_string("res://src/autoload/store.gd")
	r.check(src.contains("\"learn_done\", learn_done") and src.contains("cf.get_value(\"s\", \"learn_done\""), "R9: saved and loaded with the store's record")
	r.check(not FileAccess.get_file_as_string("res://src/core/career.gd").contains("learn_done"), "R10: never in a career save")
	_restore(kept)

func _registry() -> void:
	var seen := {}
	var ok := true
	for l in LearnWP.LESSONS:
		if seen.has(l.id):
			ok = false
		seen[l.id] = true
		if String(l.kind) == "play" and Lesson.steps(String(l.id)).is_empty():
			ok = false
		if String(l.kind) == "tour" and not LearnTour.STEPS.has(String(l.id)):
			ok = false
	r.check(ok, "L1: every lesson has a unique id and its steps")
	r.check(LearnWP.in_category(LearnWP.WP).size() == 10, "L2: ten LEARN WATER POLO lessons")

# ------------------------------------------------------------------ the gameplay lessons, bot played
func _play_lesson(id: String) -> void:
	var kept := _keep()
	Game.goto("lesson", {"id": id}, false)
	await _frames(2)
	var scr = Game.current_screen
	var steps_n: int = (scr.steps as Array).size()
	var reached := {}
	var tries := 0
	var t := 0.0
	var act := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	while Game.current_name == "lesson" and t < LESSON_LIMIT:
		scr = Game.current_screen
		reached[int(scr.si)] = true
		if not (scr.card as Dictionary).is_empty():
			if String(scr.card.kind) == "fail":
				tries += 1
			for b in scr.card.buttons:
				if b[2]:
					(b[1] as Callable).call()
					break
			continue
		act -= FRAME
		if act <= 0.0:
			act = 0.35
			_act(scr, rng)
		scr._process(FRAME)
		t += FRAME
	r.check(Game.current_name == "learn_done", "P-%s: played to the end (%d steps, %.0f s, %d retries)" % [id, steps_n, t, tries])
	r.check(reached.size() == steps_n, "P-%s: every step reached (%d / %d)" % [id, reached.size(), steps_n])
	r.check(LearnProgress.done(id), "P-%s: recorded complete" % id)
	r.check(Game.career == kept.career, "P-%s: the career untouched" % id)
	_restore(kept)

## One look by the bot: what a player would do now, through the game's own calls.
func _act(scr, rng: RandomNumberGenerator) -> void:
	var d: Drill = scr.drill
	var f: DrillFlow = scr.flow
	var p: Play = f.play
	if d.demo or p == null or p.over:
		return
	if f.phase == MatchFlow.Phase.DEFENSE:
		f.auto_keeper = 1.0   # (a perfect dive: what's tested is that the step counts it)
		if d is LessonDrills.Saves or d is LessonDrills.Drop or d is LessonDrills.ManDown:
			if f.opp_plan.get("shot", false) and d.has_method("dived"):
				d.dived(int(d.get("zone")) if d is LessonDrills.Saves else 0)
		if d is LessonDrills.Drop and not d.called and DefenseFormation.active(p):
			f.select_formation(d.f)   # (what CALL DROP does)
		return
	var h := LessonDrills.our_holder(p)
	if h == null or not p.can_throw():
		return
	if d is LessonDrills.Passes:
		var mates := p.attackers.filter(func(a): return a != h and not a.out)
		mates.sort_custom(func(a, b): return (p.pass_risk(a.pos, a) == null) and not (p.pass_risk(b.pos, b) == null))
		var tt := String(d.get("target_tag"))
		var m: Swimmer = mates[0] if not mates.is_empty() else null
		if not (tt in ["", "*"]):
			m = Drill.by_tag(p.attackers, tt)
		elif int(d.get("mates")) > 1:
			for x in mates:
				if not (d.get("got") as Dictionary).has(x.tag) and p.pass_risk(x.pos, x) == null:
					m = x
					break
		if m != null and p.pass_to(m):
			d.thrown(f)
	elif d is LessonDrills.LeadPasses:
		if p.carry:
			var runners := p.attackers.filter(func(a): return a != h and a.vel.length() > 0.8)
			if not runners.is_empty():
				var m: Swimmer = runners[rng.randi() % runners.size()]
				if p.pass_at(p.lead_point(m) + m.vel.normalized() * 1.2):
					d.thrown(f)
	elif d is LessonDrills.Break:
		if h.pos.x > 22.5 or not p.carry:
			_shoot(scr, p, h, 0.7)
		else:
			var ahead := p.attackers.filter(func(a): return a != h and a.pos.x > h.pos.x + 1.0)
			if not ahead.is_empty():
				var m: Swimmer = ahead[0]
				if p.pass_at(p.lead_point(m) + m.vel.normalized() * 1.0):
					d.thrown(f)
	elif d is LessonDrills.Shots:
		var mode := String(d.get("mode"))
		if mode == "corner":
			var y := Geo.GOAL_Y - 1.15 if int(d.get("cross")) < 1 else Geo.GOAL_Y + 1.15
			_fire(scr, p, Vector2(Geo.GOAL_X, y), 0.7)
		else:
			_shoot(scr, p, h, 0.55 if mode == "control" else 0.7)
	elif d is LessonDrills.CentreFeed:
		var c := Drill.by_tag(p.attackers, "C")
		if c != null and h != c and p.center_entry(h.pos, c) == "open":
			if p.pass_to(c):
				d.thrown(f)
		elif h == c:
			pass   # (he holds it: the whistle comes or it doesn't)
		else:
			var arc: Array = p.attackers.filter(func(a): return a != h and a.tag != "C")
			if not arc.is_empty() and p.pass_to(arc[rng.randi() % arc.size()]):
				d.thrown(f)
	elif d is LessonDrills.ManUp:
		var mode2 := String(d.get("mode"))
		if mode2 != "pass" and p.openness(h) > 1.3 and Geo.range_to_goal(h.pos) < 8.0 and _clear_y(p, h, 0.7) != INF:
			_shoot(scr, p, h, 0.7)
		else:
			var best: Swimmer = null
			for a in p.attackers:
				if a != h and not a.out and (best == null or p.openness(a) > p.openness(best)) and p.pass_risk(a.pos, a) == null:
					best = a
			if best != null and p.pass_to(best):
				d.thrown(f)

## A shot at the open side of the goal (no red X), as the stick would throw it.
func _shoot(scr, p: Play, h: Swimmer, power: float) -> void:
	var y := _clear_y(p, h, power)
	if y == INF:
		y = Geo.GOAL_Y + (1.1 if p.keeper.pos.y < Geo.GOAL_Y else -1.1)
	_fire(scr, p, Vector2(Geo.GOAL_X, y), power)

func _clear_y(p: Play, _h: Swimmer, power: float) -> float:
	var best := INF
	var far := -1.0
	for off in [-1.15, 1.15, -0.8, 0.8, -0.4, 0.4]:
		var y := Geo.GOAL_Y + float(off)
		if not p.sure_block(y, power).is_empty():
			continue
		var gap := absf(y - p.keeper.pos.y) if p.keeper_in else 1.0
		if gap > far:
			far = gap
			best = y
	return best

func _fire(scr, p: Play, at: Vector2, power: float) -> void:
	var k := clampf((power - AimGuide.SHOT_BASE) / (1.0 - AimGuide.SHOT_BASE), 0.0, 1.0)
	if p.shoot_at(at, power) == "shot":
		scr.drill.shot(scr.flow, k)

# ------------------------------------------------------------------ the UI walkthroughs, real clicks
func _walk(id: String) -> void:
	var kept := _keep()
	Game.history = ["title"]
	Game.goto("learn_wp", {}, false)
	await _frames(2)
	LearnWP.start(id)
	await _frames(6)
	var guard := 0
	var missing: Array = []
	var off_screen: Array = []
	r.check(id == "ui_menu" or Game.sandbox, "U-%s: runs in the sandbox" % id)
	var practice := Game.career
	while LearnTour.current() != null and guard < 80:
		guard += 1
		var tour := LearnTour.current()
		var s: Dictionary = tour.steps[tour.step]
		var at := tour.step
		await _frames(3)
		if Game.current_name != String(s.screen):
			off_screen.append("%d:%s(on %s)" % [at, String(s.screen), Game.current_name])
			tour._resume()
			await _frames(6)
			if Game.current_name != String(s.screen):
				break
			continue
		var mode := String(s.mode)
		if String(s.target) != "" and mode != "final" and tour._rects(String(s.target)).is_empty() and not String(s.target).begins_with("Lock") and not bool(s.get("optional", false)):
			missing.append("%d:%s" % [at, String(s.target)])
		match mode:
			"next", "intro", "pass":
				tour._next()
			"final":
				tour._complete()
			"click":
				# (tap it as a player would: a postgame reveals a part a tap, then moves on)
				for _k in 16:
					await _click(tour._rects(String(s.target)))
					await _frames(4)
					if LearnTour.current() == null or LearnTour.current().step != at:
						break
				if LearnTour.current() != null and LearnTour.current().step == at:
					missing.append("%d:click->%s didn't open it" % [at, String(s.get("to", ""))])
					LearnTour.current()._go(at + 1)
					if s.has("to"):
						Game.goto(String(s.to), {}, false)
			"do":
				await _do(String(s.get("watch", "")))
				await _frames(4)
				if LearnTour.current() != null and LearnTour.current().step == at:
					missing.append("%d:do %s didn't register" % [at, String(s.get("watch", ""))])
					LearnTour.current()._go(at + 1)
		await _frames(2)
	r.check(missing.is_empty(), "U-%s: every highlight found and every tap worked %s" % [id, str(missing) if not missing.is_empty() else ""])
	r.check(off_screen.is_empty(), "U-%s: every step on its screen %s" % [id, str(off_screen) if not off_screen.is_empty() else ""])
	r.check(Game.current_name == "learn_done" and LearnProgress.done(id), "U-%s: completed (now on %s)" % [id, Game.current_name])
	r.check(not Game.sandbox and Game.career == kept.career and Game.career != practice or id == "ui_menu", "U-%s: the sandbox is gone, the real career back" % id)
	r.check(Store.bank.to_dict() == kept.bank or Store.learn_paid != int(kept.claimed), "U-%s: no Polo Points spent or bought" % id)
	r.check(Game.settings == kept.settings, "U-%s: the settings untouched" % id)
	_restore(kept)

## A real click (press and release) at the middle of the first rect.
func _click(rects: Array) -> void:
	if rects.is_empty():
		return
	var at: Vector2 = (rects[0] as Rect2).get_center()
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = at
		e.global_position = at
		tree.root.push_input(e, true)   # (in the viewport's own 480 x 270 coordinates)
		await tree.process_frame

func _node_rect(n: Node) -> Array:
	return [(n as Control).get_global_rect()] if n is Control else []

## What each `do` step asks for, done with a real click on the right control.
func _do(watch: String) -> void:
	var scr := Game.current_screen
	match watch:
		"screen:pick":
			var pick := String(scr.get("pick"))
			for n in scr.find_children("Card_*", "Control", true, false):
				if not n.name.ends_with(pick) and (n as Control).is_visible_in_tree() and (n as Control).get_global_rect().intersects(scr.get_viewport_rect()):
					var lock := n.find_child("Lock", true, false)
					if lock == null or not (lock as Control).visible:
						await _click(_node_rect(n))
						return
		"career:focus":
			var panels := scr.find_child("Panels", true, false)
			if panels != null:
				var cur := String(Game.career.training.get("focus", ""))
				var cur_name := String(Training.FOCI.get(cur, {}).get("name", ""))
				for b in panels.get_child(0).find_children("*", "Button", true, false):
					if (b as Button).text != cur_name and (b as Button).text != "" and not (b as Button).disabled:
						await _click(_node_rect(b))
						return
		"career:gameplan":
			for f in DefenseFormation.DROPS:
				if f != Game.career.gameplan:
					await _click(_node_rect(scr.find_child("Drop_%d" % f, true, false)))
					return
		"career:pins":
			await _click(_node_rect(scr.find_child("Pin", true, false)))

# ------------------------------------------------------------------ the shooting lesson's blocker
## Steps 8-11: the blocker's arm is up (the game's own red X for a shot through it) and he never
## fouls or strips the shooter, however long he holds the ball.
func _shot_blocker() -> void:
	var kept := _keep()
	Game.goto("lesson", {"id": "shoot"}, false)
	await _frames(2)
	var scr = Game.current_screen
	for i in [7, 8, 9, 10]:
		scr._start_step(i)
		var p: Play = scr.flow.play
		r.check(not is_nan(p.blocked_aim(0.7)) and not p.sure_block(p.blocked_aim(0.7), 0.7).is_empty(), "B-%d: his arm is up: a shot through it shows the red X" % (i + 1))
		if String(scr.step.t) == "do":
			var whistles := 0
			for _f in int(20.0 / FRAME):
				for e in scr.flow.events:
					if String(e.k) in ["foul", "exclusion", "penalty", "end"]:
						whistles += 1
				scr._process(FRAME)
			r.check(whistles == 0 and p.holder == p.attackers[0] and not is_nan(p.blocked_aim(0.7)), "B-%d: 20 s holding it: no foul, no steal, still blocking" % (i + 1))
	scr.call("_exit_lesson")
	await _frames(3)
	_restore(kept)

# ------------------------------------------------------------------ demos never need a rewatch
## Every demo whose point is an outcome shows it, every time: [lesson, step title, what must happen].
const DEMO_CASES := [["excl", "WATCH ONE HAPPEN", "exclusion"], ["counter", "WATCH A BREAK", "goal"],
	["shoot", "WATCH A SHOT", "goals:2"], ["shoot", "WATCH THE CORNERS", "goals:2"], ["keeper", "WATCH SOME SAVES", "saves:3"],
	["six_five", "WATCH YOUR ZONE", "no_goal"], ["six_five", "WATCH THE BALL GO ROUND", "no_goal"], ["counter", "WATCH LEAD PASSES", "done"],
	["pass", "WATCH A PASS", "done"], ["m_drop", "WATCH THE M-DROP", "done"], ["excl", "WATCH A PLAYER ROLL OUT", "rolled"]]
const DEMO_RUNS := 8

func _demos_always_work() -> void:
	var kept := _keep()
	for cs in DEMO_CASES:
		if not only.is_empty() and not String(cs[0]) in only and not "demos" in only:
			continue
		Game.goto("lesson", {"id": String(cs[0])}, false)
		await _frames(2)
		var scr = Game.current_screen
		var at := -1
		for i in (scr.steps as Array).size():
			if String(scr.steps[i].title) == String(cs[1]):
				at = i
		var good := 0
		var notes: Array = []
		for run in DEMO_RUNS:
			scr._start_step(at)
			var t := 0.0
			while (scr.card as Dictionary).is_empty() and t < 60.0:
				scr._process(FRAME)
				t += FRAME
			var sn: Dictionary = scr.drill.seen
			var ev := {"exclusion": int(sn.get("exclusion", 0)), "goal": int(sn.get("end:goal", 0)), "save": int(sn.get("save", 0))}
			var done: bool = String(scr.card.get("kind", "")) == "demo"
			var want := String(cs[2])
			var ok := done
			match want:
				"exclusion":
					ok = done and ev.exclusion >= 1
				"goal":
					ok = done and ev.goal >= 1
				"goals:2":
					ok = done and ev.goal >= 2
				"saves:3":
					ok = done and ev.save >= 3 and ev.goal == 0
				"no_goal":
					ok = done and ev.goal == 0
				"rolled":
					# fouls never count, exclusions do: he starts on two, rolled on the third, the fouls uncounted
					var who: PoloPlayer = scr.drill.who_player
					ok = done and int(sn.get("rolled", 0)) == 1 and ev.exclusion == 1 and int(sn.get("foul", 0)) >= 2 						and scr.flow.state.pf_of(who) == 3 and who.rolled
			if ok:
				good += 1
			else:
				notes.append("%s %.0fs %s %s" % [str(ev), t, "done" if done else "no end", str(sn)])
		r.check(good == DEMO_RUNS, "D-%s %s: shows it every time (%d / %d) %s" % [cs[0], cs[1], good, DEMO_RUNS, str(notes.slice(0, 3)) if not notes.is_empty() else ""])
		scr.call("_exit_lesson")
		await _frames(3)
	_restore(kept)

# ------------------------------------------------------------------ leaving early
## HOLD TO SKIP on a demo: a short hold (let go early) does nothing; holding the bottom-left
## button for the full SKIP_HOLD moves on to the next step, like the card's NEXT.
func _skip_demo() -> void:
	if not only.is_empty() and not "skip" in only:
		return
	var kept := _keep()
	var cs = DEMO_CASES[0]
	Game.goto("lesson", {"id": String(cs[0])}, false)
	await _frames(2)
	var scr = Game.current_screen
	var at := -1
	for i in (scr.steps as Array).size():
		if String(scr.steps[i].title) == String(cs[1]):
			at = i
	scr._start_step(at)
	var at_r: Rect2 = scr._skip_rect(scr.get_viewport_rect().size)
	var press := InputEventScreenTouch.new()
	press.index = 0
	press.pressed = true
	press.position = at_r.get_center()
	var release := InputEventScreenTouch.new()
	release.index = 0
	release.pressed = false
	release.position = at_r.get_center()
	scr._input(press)
	for _i in 10:
		scr._process(FRAME)
	scr._input(release)
	for _i in 10:
		scr._process(FRAME)
	r.check(scr.si == at, "SK1: a short hold of HOLD TO SKIP does nothing (step %d)" % scr.si)
	scr._input(press)
	for _i in int(ceil((scr.SKIP_HOLD + 0.2) / FRAME)):
		if Game.current_name != "lesson":
			break
		scr._process(FRAME)
	r.check(scr.si == at + 1, "SK2: holding HOLD TO SKIP through SKIP_HOLD moves on to the next step (step %d, was %d)" % [scr.si, at])
	scr._skip_cancel()
	_restore(kept)

func _leave_early() -> void:
	var kept := _keep()
	# a gameplay lesson exited from its menu: nothing recorded
	Store.learn_done = []
	Game.goto("lesson", {"id": "shoot"}, false)
	await _frames(2)
	Game.current_screen.call("_exit_lesson")
	await _frames(3)
	r.check(Game.current_name == "learn_wp" and not LearnProgress.done("shoot"), "X1: EXIT TUTORIAL records nothing")
	# a walkthrough exited: the sandbox ends, nothing recorded
	LearnWP.start("ui_roster")
	await _frames(6)
	r.check(Game.sandbox, "X2: a walkthrough runs in the sandbox")
	var tour := LearnTour.current()
	if tour != null:
		tour._exit()
	await _frames(4)
	r.check(not Game.sandbox and Game.career == kept.career and Game.current_name == "learn_wp" and not LearnProgress.done("ui_roster"), "X3: EXIT ends it, nothing recorded, the real career back")
	# RESTART TUTORIAL: back to step 1
	Game.goto("lesson", {"id": "pass"}, false)
	await _frames(2)
	var scr = Game.current_screen
	scr._advance()
	scr._advance()
	scr._restart_lesson()
	r.check(int(scr.si) == 0, "X4: RESTART TUTORIAL goes back to its first step")
	scr.call("_exit_lesson")
	await _frames(3)
	_restore(kept)

# ------------------------------------------------------------------ the injury banner's first tap
## INJURY ACTIVE: ADJUST PRACTICE? tapped for the first time: the TRAINING walkthrough plays (SKIP
## or FINISH), +2 Polo Points if finished, and either way you land on your own Training.
func _injury_offer() -> void:
	var kept := _keep()
	var c := Career.new_game("CULA", "Injury", "Tester", 4242)
	for p in c.team().roster:
		Development.ai_spend(p)
	Game.career = c
	Store.learn_done = []
	Store.learn_paid = 0
	Store.bank = CoinVault.new()
	var hub_at := func() -> Control:
		Game.history = ["title"]
		Game.goto("hub", {}, false)
		await _frames(4)
		# (a new dynasty's welcome popups: the banner is only tappable once they're closed)
		for n in Game.overlay.get_children():
			if n is Control and n.name != LearnTour.NODE_NAME and (n as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
				n.queue_free()
		await _frames(2)
		return Game.current_screen if Game.current_name == "hub" else null
	# 1: the first tap, skipped
	Game.settings.injury_tour = false
	var hub: Control = await hub_at.call()
	r.check(hub != null, "I0: the dynasty's hub is open")
	if hub == null:
		_restore(kept)
		return
	hub.call("_injury_tapped")
	await _frames(6)
	var tour := LearnTour.current()
	r.check(tour != null and tour.lesson_id == LearnWP.TRAINING_TOUR and Game.sandbox and Game.current_name == "training", "I1: the first tap plays the TRAINING walkthrough")
	r.check(bool(Game.settings.injury_tour), "I2: it's offered once (the flag is set)")
	var skip := tour.find_child("TourExit", true, false) as Button if tour != null else null
	r.check(skip != null and skip.text == "SKIP", "I3: it can be skipped (%s)" % (skip.text if skip != null else "no button"))
	if tour != null:
		tour._exit()
	await _frames(4)
	r.check(not Game.sandbox and Game.career == c and Game.current_name == "training", "I4: SKIP: straight to your own Training")
	r.check(not LearnProgress.done(LearnWP.TRAINING_TOUR) and Store.bank.balance == 0, "I5: SKIP: nothing recorded, no Polo Points")
	r.check(Game.history.size() > 0 and Game.history.back() == "hub", "I6: Back from Training is the hub (%s)" % str(Game.history))
	r.check(c.injury_seen == "%d:%d" % [c.year, c.week], "I7: the banner is answered for the week")
	# 2: a later tap: Training directly
	hub = await hub_at.call()
	hub.call("_injury_tapped")
	await _frames(4)
	r.check(LearnTour.current() == null and not Game.sandbox and Game.current_name == "training", "I8: after the first time it just opens Training")
	# 3: the first tap, finished
	Game.settings.injury_tour = false
	hub = await hub_at.call()
	hub.call("_injury_tapped")
	await _frames(6)
	tour = LearnTour.current()
	if tour != null:
		tour._go(tour.steps.size() - 1)
		await _frames(3)
		tour._complete()
	await _frames(4)
	r.check(Game.current_name == "learn_done" and LearnProgress.done(LearnWP.TRAINING_TOUR), "I9: FINISH completes the lesson")
	r.check(Store.bank.balance == 2 and Store.learn_paid == 2, "I10: and pays 2 Polo Points (%d)" % Store.bank.balance)
	var scr := Game.current_screen
	r.check(scr.find_child("Replay", true, false) == null and scr.find_child("ToHub", true, false) != null, "I11: no REPLAY from the dynasty, just NEXT")
	scr.call("_to_hub")
	await _frames(4)
	r.check(Game.current_name == "training" and Game.career == c and not Game.sandbox and Game.history.back() == "hub", "I12: NEXT: back to your own Training")
	# 4: the lesson already done in LEARN WP: never offered, Training directly
	Game.settings.injury_tour = false
	hub = await hub_at.call()
	hub.call("_injury_tapped")
	await _frames(4)
	r.check(LearnTour.current() == null and Game.current_name == "training" and bool(Game.settings.injury_tour) and Store.bank.balance == 2, "I13: already learned: Training, no replay, no more Polo Points")
	_restore(kept)

# ------------------------------------------------------------------ pictures
func run_png(runner, dir: String) -> void:
	r = runner
	tree = r.get_tree()
	DirAccess.make_dir_recursive_absolute(dir)
	var kept := _keep()
	Store.learn_done = ["pass", "shoot", "ui_menu"]
	Game.career = null
	Game.goto("title", {}, false)
	await _snap(dir, "1_title", 40)
	Store.learn_done = []
	Game.goto("title", {}, false)
	await _snap(dir, "1b_title_new_player", 40)
	Store.learn_done = ["pass", "shoot", "ui_menu"]
	LearnWP.selected = "m_drop"
	Game.goto("learn_wp", {}, false)
	await _snap(dir, "2_hub", 40)
	LearnWP.selected = "ui_roster"
	LearnWP.category = LearnWP.UI_CAT
	Game.goto("learn_wp", {}, false)
	await _snap(dir, "2b_hub_ui", 30)
	Game.goto("lesson", {"id": "pass"}, false)
	await _snap(dir, "3_lesson_info", 20)
	var scr = Game.current_screen
	scr._advance()
	await _snap(dir, "3b_lesson_demo", 50)
	Game.goto("lesson", {"id": "m_drop"}, false)
	await _frames(2)
	scr = Game.current_screen
	for _i in 3:
		scr._advance()
	await _snap(dir, "3c_drop_demo", 140)
	Game.goto("lesson", {"id": "m_drop"}, false)
	await _frames(2)
	scr = Game.current_screen
	for _i in 5:
		scr._advance()
	await _snap(dir, "3c3_drop_part_label", 20)   # (a long PART label: wrapped, never cut off)
	Game.goto("lesson", {"id": "shoot"}, false)
	await _frames(2)
	scr = Game.current_screen
	# the WATCH A SHOT demo: its hand on the stick, pulled back, the aim dots out to the goal
	scr._start_step(1)
	for _i in 240:
		await _frames(1)
		if scr.stick.knob.length() > ShotStick.REACH * 0.5:
			break
	await _snap(dir, "3c2_shot_demo_pull", 4)
	scr._start_step(3)
	await _snap(dir, "3d_power_card", 20)
	scr._start_step(4)
	await _snap(dir, "3e_shot_practice", 30)
	for i in [8, 9, 10]:
		scr._start_step(i)
		await _snap(dir, "3g_blocker_step%d" % (i + 1), 30)
	# step 10, aiming straight through his arm: the aim guide's red X
	var bp: Play = scr.flow.play
	scr.aim.begin(0, Vector2.ZERO, true)
	scr.aim.stick_live = true
	scr.aim.stick_at(bp.holder, Vector2(Geo.GOAL_X, bp.blocked_aim(0.7)))
	scr._start_step(9)
	scr.aim.begin(0, Vector2.ZERO, true)
	scr.aim.stick_live = true
	scr.aim.stick_at(scr.flow.play.holder, Vector2(Geo.GOAL_X, scr.flow.play.blocked_aim(0.7)))
	await _snap(dir, "3h_blocker_aiming", 2)
	scr.aim.cancel()
	Game.goto("lesson", {"id": "keeper"}, false)
	await _frames(2)
	# the goalie's three tap zones lit one by one (BLOCK, JUMP LEFT, JUMP RIGHT), then the practice
	for k in [[3, "3f_keeper_guided"], [4, "3f2_keeper_left"], [5, "3f3_keeper_right"], [6, "3f4_keeper_practice"]]:
		Game.current_screen._start_step(int(k[0]))
		await _snap(dir, String(k[1]), 60)
	LearnWP.start("ui_roster")
	await _snap(dir, "4_tour_roster", 20)
	LearnTour.current()._next()
	await _snap(dir, "4b_tour_card", 20)
	LearnTour.current()._exit()
	await _frames(4)
	Game.goto("learn_done", {"id": "pass", "result": {"first": false, "paid": 0, "count": 4, "total": LearnProgress.total(), "earned": 8}}, false)
	await _snap(dir, "5_done", 40)
	Game.goto("learn_done", {"id": "excl", "result": {"first": true, "paid": 2, "count": 5, "total": LearnProgress.total(), "earned": 10}}, false)
	await _snap(dir, "6_reward", 50)
	_restore(kept)

func _snap(dir: String, name: String, frames: int) -> void:
	await _frames(frames)
	tree.root.get_texture().get_image().save_png(dir.path_join(name + ".png"))
