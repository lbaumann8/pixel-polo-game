extends "res://src/match/match_screen.gd"
## A LEARN WP gameplay lesson on screen (Lesson's script, LessonDrills' drills): each step a
## DrillFlow played by MatchScreen itself, so the pool, the bodies, the aim guide, the shooting
## stick, CALL DROP, the banners and every touch are exactly a match's. On top of it the lesson's
## own layer (TutorialOverlay's job, drawn here on the match canvas):
##   - the lesson bar where the scoreboard is: LESSON - STEP n OF N - its stage, the instruction,
##     and MENU (RESUME, RESTART TUTORIAL, EXIT TUTORIAL)
##   - the step's card, low (or high, clear of the control it's about): an explanation and NEXT, a
##     finished demo's WATCH AGAIN / NEXT, a failed try's TRY AGAIN; the pool held still behind it
##   - teaching marks on the water (rings, arrows, passing lanes, targets, goal zones) and a pulsing
##     gold frame on the control a step is about (the stick, CALL DROP, the goal)
## A practice step moves on by itself once its drill is complete (NICE!); the last one completes the
## lesson (LearnWP.finish). Leaving early records nothing. The match HUD lesson (ui_hud) draws the
## match's real HUD instead of the bar and lights its parts one at a time. Nothing here touches a
## career, the match stats or the settings.

const BAR_H := 30.0
const CARD_W := 372.0
const BTN_H := 22.0
const MENU_W := 44.0
const DONE_HOLD := 1.3        # s of NICE! before the next step
const SETTLE := 2.4           # s an explanation's fresh scene is run (silently) before it's held
const TOUCH_SLOP := 3.0
const SKIP_HOLD := 1.0        # s a demo's HOLD TO SKIP is held down before the demo is skipped
const NAVY := Color("0b1d5c")
const YELLOW := Color("ffd23f")
const GREEN := Color("7fe35f")

var lesson_id := ""
var steps: Array = []
var si := 0
var step: Dictionary = {}
var drill: Drill
var teams: Array = []
var card := {}                # the card up (the play held): {kind, title, lines, buttons: [[label, Callable, primary]]}
var done_t := -1.0
var finishing := false
var _settling := false
var card_high := -1           # the card's side, chosen once when it comes up: 1 high, 0 low, -1 not yet
var dev := false              # DEV's drop previews (params "dev"): finishing or exiting goes back to DEV, nothing recorded
var _skip_touch := -1         # the finger (or mouse) holding HOLD TO SKIP down, -1: nobody
var _skip_t := 0.0            # s HOLD TO SKIP has been held

func setup(params: Dictionary) -> void:
	lesson_id = String(params.get("id", "pass"))
	dev = bool(params.get("dev", false))
	steps = Lesson.steps(lesson_id)
	pool = Pools.get_def(Pools.DEFAULT_ID)
	crowd = 0.25
	bot_rng.seed = 99
	_new_teams()
	_start_step(int(params.get("step", 0)))

func _new_teams() -> void:
	teams = [League.make_team(0), League.make_team(3)]

func lesson_title() -> String:
	return LearnWP.title(lesson_id)

# ------------------------------------------------------------------ steps
func _start_step(i: int) -> void:
	si = clampi(i, 0, steps.size() - 1)
	step = steps[si]
	card = {}
	done_t = -1.0
	_skip_cancel()
	if step.has("make"):
		drill = (step.make as Callable).call()
		_new_flow(drill)
		if String(step.t) == "info":
			_settle()
	elif flow == null:
		drill = LessonDrills.Still.new()
		_new_flow(drill)
	match String(step.t):
		"info":
			var buttons: Array = []
			if si > 0 and String(steps[si - 1].t) == "demo" and not step.has("make"):
				buttons.append(["WATCH AGAIN", func(): _start_step(si - 1), false])
			buttons.append(["NEXT", _advance, true])
			_show_card("info", String(step.title), String(step.text), buttons)
		"demo", "do":
			aim.cancel()

func _new_flow(d: Drill) -> void:
	level = d.level
	flow = DrillFlow.new(d, teams[0], teams[1], randi())
	flow.start_rep()
	end_timer = -1.0
	last_play = null
	last_phase = -1
	banner.clear()
	aim.cancel()
	roll_note = {}
	dive_note = ""
	goal_show = GoalShow.new()
	goal_show.drill = true   # (no "1ST GOAL TODAY" / "TAKES THE LEAD!" in a lesson)

## An explanation's scene, run a moment without a sound so everyone's swum to where he plays,
## then held still behind the card. Nobody of theirs throws (their_throw is held while it runs).
func _settle() -> void:
	_settling = true
	# (the play alone: nobody's brain throws, MatchFlow's attack and keeper don't run)
	for _i in int(SETTLE * 30.0):
		if flow.play == null or flow.play.over:
			break
		flow.play.step(1.0 / 30.0)
		flow.play.events.clear()
	flow.events.clear()
	drill.settled(flow as DrillFlow)
	_settling = false
	view.snap_to(view.attack_frame(flow.play) if flow.phase == MatchFlow.Phase.ATTACK else PoolView.attack_focus(flow.play.ball.pos))

func _advance() -> void:
	Sfx.play("click")
	if si + 1 >= steps.size():
		_finish()
	else:
		_start_step(si + 1)

func _finish() -> void:
	if finishing:
		return
	finishing = true
	card = {}
	if dev:
		Game.goto("dev_settings")
		return
	LearnWP.finish(lesson_id)

func _show_card(kind: String, title: String, text: String, buttons_: Array) -> void:
	card = {"kind": kind, "title": title, "text": text, "buttons": buttons_}
	card_high = -1
	aim.cancel()
	calls.open = false
	if kind != "info" or si > 0:
		Sfx.play("card")

func _retry() -> void:
	Sfx.play("back")
	_start_step(si)

## RESTART TUTORIAL: the lesson from its first step, everyone fresh (a rolled man back, too).
func _restart_lesson() -> void:
	Sfx.play("back")
	_new_teams()
	_start_step(0)

func _exit_lesson() -> void:
	if finishing:
		return
	finishing = true
	if dev:
		Game.goto("dev_settings")
		return
	LearnWP.leave(lesson_id)

# ------------------------------------------------------------------ loop
func _process(dt: float) -> void:
	if paused or finishing:
		return
	if _skip_touch >= 0:
		if not _skip_ok():
			_skip_cancel()
		else:
			_skip_t += dt
			if _skip_t >= SKIP_HOLD:
				_skip_cancel()
				_advance()
				return
	if not card.is_empty():
		_held(dt)
		return
	super._process(dt)
	if flow.phase in [MatchFlow.Phase.ATTACK, MatchFlow.Phase.DEFENSE]:
		drill.tick(flow, dt)
	if drill.failed:
		Sfx.play("miss")
		_show_card("fail", "TRY AGAIN", drill.fail_text, [["EXIT", _exit_lesson, false], ["TRY AGAIN", _retry, true]])
		return
	if not drill.complete:
		return
	if done_t < 0.0:
		done_t = 0.0
		aim.cancel()
		if String(step.t) == "do":
			Sfx.play("good")
	done_t += dt
	var settled: bool = (flow as DrillFlow).finished or end_timer < 0.0
	if done_t < DONE_HOLD or not settled:
		return
	if String(step.t) == "demo":
		_show_card("demo", "DEMONSTRATION OVER", "Watch it again, or move on and try it yourself.",
			[["WATCH AGAIN", _retry, false], ["NEXT", _advance, true]])
	elif si + 1 >= steps.size():
		_finish()
	else:
		_start_step(si + 1)

## Behind a card: nothing moves, the scene stands as it was (the stick and HUD still drawn).
func _held(dt: float) -> void:
	t += dt
	view.fit(get_viewport_rect().size)
	view.push = view.base_xform() * mcam.xform()
	_zoom_detail()
	if flow.phase != last_phase or flow.play != last_play:
		_enter_phase()
		banner.clear()
	stick.layout(get_viewport_rect().size, _insets())
	stick.step(dt, _stick_ready(flow.play), false)
	banner.step(dt)
	canvas.queue_redraw()

func _handle_events() -> void:
	var evs := flow.events.duplicate()
	super._handle_events()
	for e in evs:
		var k := String(e.k) + (":" + String(e.outcome) if e.has("outcome") else "")
		drill.seen[k] = int(drill.seen.get(k, 0)) + 1
		drill.on_event(flow, e)

## A ball nobody got to isn't a whole possession's banner here: a quick fresh rep.
func _on_play_end(e: Dictionary) -> void:
	if String(e.outcome) in ["shotclock", "buzzer"]:
		end_timer = 0.6
		return
	super._on_play_end(e)
	if String(e.outcome) in ["turnover", "steal"]:
		end_timer = minf(end_timer, 1.0)

# ------------------------------------------------------------------ input
func _input(event: InputEvent) -> void:
	if paused or finishing:
		return
	if event is InputEventScreenTouch and _skip_ok():
		if event.pressed and _skip_touch < 0 and _skip_rect(get_viewport_rect().size).grow(TOUCH_SLOP).has_point(event.position):
			_skip_touch = event.index
			_skip_t = 0.0
			get_viewport().set_input_as_handled()
			return
		if not event.pressed and event.index == _skip_touch:
			_skip_cancel()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventScreenTouch and event.pressed:
		for h in buttons_now(get_viewport_rect().size):
			if (h[0] as Rect2).grow(TOUCH_SLOP).has_point(event.position):
				Sfx.play("click")
				aim.cancel()
				(h[2] as Callable).call()
				get_viewport().set_input_as_handled()
				return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and not card.is_empty():
			for b in card.buttons:
				if b[2]:
					(b[1] as Callable).call()
					get_viewport().set_input_as_handled()
					return
		if event.keycode == KEY_ESCAPE:
			_pause()
			get_viewport().set_input_as_handled()
			return
	var held := not card.is_empty() or drill.demo or done_t >= 0.0
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if held or (event is InputEventScreenTouch and event.pressed and lesson_id != "ui_hud" and event.position.y < _bar_h()):
			get_viewport().set_input_as_handled()
			return
	elif held:
		return
	super._input(event)

## HOLD TO SKIP: a demo (its drill playing itself, no card up) can be skipped by holding the
## bottom-left button down for SKIP_HOLD seconds; letting go early does nothing. It goes on to the
## next step exactly as the card's NEXT would.
func _skip_ok() -> bool:
	return card.is_empty() and String(step.get("t", "")) == "demo"

func _skip_cancel() -> void:
	_skip_touch = -1
	_skip_t = 0.0

func _skip_rect(size: Vector2) -> Rect2:
	var ins := _insets()
	return Rect2(ins.x + 8, size.y - BTN_H - 6 - _lift(3.0), 104, BTN_H)

func _draw_skip(ci: Control, size: Vector2) -> void:
	var r := _skip_rect(size)
	_button(ci, r, "HOLD TO SKIP", false)
	var frac := clampf(_skip_t / SKIP_HOLD, 0.0, 1.0) if _skip_touch >= 0 else 0.0
	if frac > 0.0:
		ci.draw_rect(Rect2(r.position.x, r.end.y - 3, r.size.x * frac, 3), YELLOW)

func _press(pos: Vector2, index: int) -> void:
	if flow.phase == MatchFlow.Phase.DEFENSE:
		if flow.can_dive() and not drill.dives:
			return
		if not flow.can_dive() and not drill.calls:
			return
	var was := _dive_now()
	super._press(pos, index)
	var now := _dive_now()
	if flow.phase == MatchFlow.Phase.DEFENSE and now != null and now != was:
		drill.dived(now.side)

func _dive_now() -> KeeperDive:
	if flow.duel != null:
		return flow.duel.anim
	return flow.keeper_anim

func _tap_to_pass(p: Play, pos: Vector2) -> void:
	if not drill.passing:
		return
	var had := p.holder
	super._tap_to_pass(p, pos)
	if had != null and p.holder == null and p.ball.state == Ball.State.PASS:
		drill.thrown(flow)

func _pull_to_shoot(p: Play) -> void:
	if not drill.shooting:
		return
	var k := aim.power_t(p.holder)
	var could := p.can_throw()
	super._pull_to_shoot(p)
	if could and not p.can_throw():
		drill.shot(flow, k)

func _stick_ready(p: Play) -> bool:
	return super._stick_ready(p) and (drill.shooting or lesson_id == "ui_hud")

## A demo works the stick itself (Drill.demo_knob): the knob pulled back on screen and the aim
## dots out from the shooter, exactly as your own pull shows them. The drill throws the shot.
func _stick_aim(p: Play) -> void:
	if not drill.demo or not drill.shooting:
		super._stick_aim(p)
		return
	var k = drill.demo_knob(flow)
	if k == null or p == null or p.holder == null or p.over:
		if aim.stick:
			aim.cancel()
		return
	if not aim.active:
		aim.begin(-1, stick.rest, true)
	stick.knob = ShotStick.clamp_knob(k)
	aim.stick_at(p.holder, ShotStick.target(p.holder.pos, stick.knob))

func on_back() -> void:
	_pause()

## The lesson's menu: RESUME, RESTART TUTORIAL, EXIT TUTORIAL (exiting records nothing).
func _pause() -> void:
	if paused or finishing:
		return
	paused = true
	aim.cancel()
	calls.open = false
	Game.dialog("PAUSED", "%s - STEP %d OF %d" % [lesson_title(), si + 1, steps.size()], [
		["RESUME", func(): paused = false, "primary"],
		["RESTART TUTORIAL", func():
			paused = false
			_restart_lesson()],
		["EXIT TUTORIAL", func():
			paused = false
			_exit_lesson()],
	])

# ------------------------------------------------------------------ layout
func _bar_h() -> float:
	return BAR_H + _drop(3.0)

func _menu_rect(size: Vector2) -> Rect2:
	var ins := _insets()
	return Rect2(size.x - ins.y - 3 - MENU_W, 4 + _drop(3.0), MENU_W, 20)

## The control the step is about, on screen (Rect2() for none).
func focus_rects(size: Vector2) -> Array:
	var keys: Array = (step.get("hud", []) as Array).duplicate()
	if card.is_empty() and drill != null and drill.focus() != "":
		keys.append(drill.focus())
	var out: Array = []
	var ins := _insets()
	for k in keys:
		match String(k):
			"stick":
				out.append(stick.area())
			"drop":
				if not fbar.rects.is_empty():
					out.append(fbar.rects[0])
			"drive":
				if calls.button.size.x > 0.0:
					out.append(calls.button)
			"pause":
				if pause_rect.size.x > 0.0:
					out.append(pause_rect)
			"board":
				out.append(Rect2(size.x * 0.5 - 120, 0, 240, PoolView.HUD_H + _drop(3.0)))
			"shotclock":
				out.append(Rect2(size.x * 0.5 - 20, PoolView.HUD_H + _drop(3.0) - 2, 40, 14))
			"holder":
				var hp := _tag_holder(flow.play) if flow.play != null else null
				if hp != null:
					var tg := Hud.tag_parts(hp)
					out.append(Rect2(Vector2(ins.x + 3, size.y - 15 - _lift(3.0)), tg.size))
			"goal":
				out.append(_goal_rect())
			"banner":
				out.append(Rect2(size.x * 0.5 - 100, size.y * 0.5 - 40, 200, 44))
	return out.filter(func(r): return (r as Rect2).size.x > 0.0)

## Your goal mouth on screen (defending), the whole tap area round it.
func _goal_rect() -> Rect2:
	var a := view.cine * view.to_screen(Vector2(Geo.GOAL_X, Geo.GOAL_Y - Geo.GOAL_HALF - 0.6), KeeperDive.BALL_Z)
	var b := view.cine * view.to_screen(Vector2(Geo.GOAL_X, Geo.GOAL_Y + Geo.GOAL_HALF + 0.6), KeeperDive.BALL_Z)
	var x := minf(a.x, b.x)
	return Rect2(x - 14, minf(a.y, b.y), 28, absf(b.y - a.y))

func _card_lines(w: float) -> Array:
	return HalftimePanel.wrap_text(String(card.get("text", "")), w)

func _card_h(w: float) -> float:
	var legend := String(step.get("legend", "")) != "" and String(card.get("kind", "")) == "info"
	var part := _part_rows(w)
	return 30.0 + _card_lines(w - 20).size() * 10.0 + (14.0 if legend else 0.0) + (part.size() * 10.0 + 4.0 if part.size() > 0 else 0.0) + BTN_H + 12.0

## The info card's PART label never gets cut off: it sits beside the buttons when it fits there
## on one line (returns []), else it's wrapped across the card in rows of its own above them.
func _part_rows(w: float) -> Array:
	if String(card.get("kind", "")) != "info":
		return []
	var part := Loc.t(String(step.get("part", "")))
	if part == "":
		return []
	var beside := w - 24 - (card.get("buttons", []) as Array).size() * 102.0
	if UI.text_width(part, 8, "caps") <= beside:
		return []
	var out: Array = []
	var line := ""
	for word: String in Loc.units(part):
		var trial := word if line == "" else line + Loc.gap() + word
		if UI.text_width(trial, 8, "caps") > w - 20 and line != "":
			out.append(line)
			line = word
		else:
			line = trial
	if line != "":
		out.append(line)
	return out

## Where the card goes, chosen once when it comes up: wide along the bottom (or the top), or
## narrower in a corner, whichever hides least: never the control the step is about if it can
## help it, then the man with the ball, then anybody else.
var _card_at := Rect2()
var _card_vs := Vector2.ZERO

func _card_rect(size: Vector2) -> Rect2:
	if card_high >= 0 and _card_vs == size:
		return _card_at
	_card_vs = size
	var ins := _insets()
	var room := size.x - 16 - ins.x - ins.y
	var wide := minf(CARD_W, room)
	var narrow := minf(250.0, room)
	var top := _bar_h() + 6
	var cands: Array = []
	var hw := _card_h(wide)
	cands.append(Rect2(roundf((size.x - wide) * 0.5), size.y - hw - 6 - _lift(3.0), wide, hw))
	cands.append(Rect2(roundf((size.x - wide) * 0.5), top, wide, hw))
	if String(card.get("kind", "")) == "info" and String(step.get("legend", "")) == "":
		var hn := _card_h(narrow)
		var lx := ins.x + 8
		var rx := size.x - ins.y - 8 - narrow
		for c in [Vector2(lx, size.y - hn - 6 - _lift(3.0)), Vector2(rx, size.y - hn - 6 - _lift(3.0)), Vector2(lx, top), Vector2(rx, top)]:
			cands.append(Rect2(c, Vector2(narrow, hn)))
	var best := Rect2()
	var best_n := INF
	for i in cands.size():
		var r: Rect2 = cands[i]
		var n := 0.1 * i   # (ties: the first, the wide card along the bottom)
		for f in focus_rects(size):
			if r.grow(4).intersects(f):
				n += 100.0
		if flow != null and flow.play != null:
			for sw in flow.play.bodies():
				if r.grow(8).has_point(view.cine * view.to_screen(sw.pos)):
					n += 10.0 if sw == flow.play.holder else 3.0
		if n < best_n:
			best_n = n
			best = r
	_card_at = best
	card_high = 1
	return best

## What's tappable right now: [Rect2, label, Callable, primary]. MENU always; the card's buttons.
func buttons_now(size: Vector2) -> Array:
	var out: Array = []
	if lesson_id != "ui_hud":
		out.append([_menu_rect(size), "MENU", _pause, false])
	elif pause_rect.size.x > 0.0:
		out.append([pause_rect, "", _pause, false])   # (the match's own PAUSE is this lesson's menu: drawn by the HUD)
	if not card.is_empty():
		var r := _card_rect(size)
		var list: Array = card.buttons
		var bw := 96.0
		var x := r.end.x - 10 - bw * list.size() - 6 * (list.size() - 1)
		for b in list:
			out.append([Rect2(x, r.end.y - BTN_H - 8, bw, BTN_H), b[0], b[1], b[2]])
			x += bw + 6
	return out

# ------------------------------------------------------------------ drawing
func _draw_hud(ci: Control, size: Vector2) -> void:
	_draw_marks(ci)
	if lesson_id == "ui_hud":
		super._draw_hud(ci, size)
	else:
		_draw_lesson_hud(ci, size)
	_draw_focus(ci, size)
	if _skip_ok():
		_draw_skip(ci, size)
	if done_t >= 0.0 and card.is_empty() and String(step.t) == "do":
		var last := si + 1 >= steps.size()
		Hud.callout(ci, size, "CHALLENGE COMPLETE!" if last else "NICE!", EventBanner.YELLOW, done_t, DONE_HOLD + 0.4 - done_t)
	if not card.is_empty():
		_draw_card(ci, size)
	for b in buttons_now(size):
		if String(b[1]) != "":
			_button(ci, b[0], b[1], b[3])

## The lesson's own HUD: the bar, the stick, CALL DROP, the 6 on 5 clock, the banners.
func _draw_lesson_hud(ci: Control, size: Vector2) -> void:
	var bar := _bar_h()
	ci.draw_rect(Rect2(0, 0, size.x, bar), Color(0.02, 0.04, 0.1, 0.9))
	ci.draw_rect(Rect2(0, bar - 1, size.x, 1), UI.GOLD)
	var ins := _insets()
	var x0 := ins.x + 6
	var w := _menu_rect(size).position.x - 6 - x0
	var head := "%s - STEP %d OF %d - %s" % [lesson_title(), si + 1, steps.size(), String(step.get("stage", ""))]
	UI.text(ci, Vector2(x0, 11 + _drop(3.0)), head, 8, UI.GOLD, "caps", HORIZONTAL_ALIGNMENT_LEFT, w)
	var line := String(step.get("part", ""))
	if card.is_empty() and String(step.t) == "do":
		line = drill.instruction()
	elif card.is_empty() and String(step.t) == "demo":
		line = "WATCH: " + String(step.title)
	UI.text(ci, Vector2(x0, 23 + _drop(3.0)), line, 8, UI.TEXT, "body", HORIZONTAL_ALIGNMENT_LEFT, w)
	# the progress pill under the bar while you're playing
	var p := flow.play
	var under := bar + 2.0
	if p != null and p.man_up > 0.0 and not p.over:
		Hud.man_up(ci, size.x, p.man_up, flow.phase == MatchFlow.Phase.DEFENSE, under)
		under += 16.0
	if card.is_empty() and String(step.t) != "info" and drill.progress() != "":
		var pr := drill.progress()
		var pw := UI.text_width(pr, 8, "caps") + 14
		var r := Rect2(roundf((size.x - pw) * 0.5), under, pw, 13)
		ci.draw_rect(r, Color(0.02, 0.04, 0.1, 0.82))
		ci.draw_rect(r, Color(UI.GOLD, 0.6), false, 1.0)
		UI.text(ci, Vector2(r.position.x, r.position.y + 10), pr, 8, UI.TEXT, "caps", HORIZONTAL_ALIGNMENT_CENTER, pw)
	if flow.phase == MatchFlow.Phase.ATTACK and p != null and drill.shooting and card.is_empty():
		stick.draw(ci, aim.stick)
	# a demonstration's caption along the bottom: what it's showing, while it plays
	if card.is_empty() and String(step.t) == "demo":
		var cw := minf(CARD_W, size.x - 16 - ins.x - ins.y)
		var lines := HalftimePanel.wrap_text(String(step.text), cw - 16)
		var chh := 8.0 + lines.size() * 10.0
		var cr := Rect2(roundf((size.x - cw) * 0.5), _skip_rect(size).position.y - 4 - chh, cw, chh)   # (above HOLD TO SKIP)
		ci.draw_rect(cr, Color(0.02, 0.04, 0.1, 0.78))
		ci.draw_rect(Rect2(cr.position, Vector2(3, cr.size.y)), UI.GOLD)
		for i in lines.size():
			UI.text(ci, Vector2(cr.position.x + 10, cr.position.y + 11 + i * 10), String(lines[i]), 8, UI.TEXT, "body")
	if flow.phase == MatchFlow.Phase.DEFENSE and p != null and drill.calls and not p.shootout:
		fbar.layout(size, ins, ins.x + 3, _lift(FormationBar.MARGIN))
		fbar.draw(ci, flow, t)
	else:
		fbar.rects.clear()
	banner.draw(ci, size)
	goal_show.draw(ci, size)
	Hud.dive_note(ci, size, dive_note, t - dive_note_t, goal_show.note_y() if goal_show.active() else -1.0)
	Hud.roll_note(ci, size, roll_note, t - roll_note_t)

## The drill's teaching marks, on the water (through the camera, as the swimmers are drawn).
func _draw_marks(ci: Control) -> void:
	if drill == null or flow.play == null:
		return
	var ms := drill.marks(flow as DrillFlow)
	if ms.is_empty():
		return
	var pulse := 0.7 + 0.3 * sin(t * 6.0) if Juice.enabled() else 1.0
	var labels: Array = []
	ci.draw_set_transform_matrix(view.cine)
	for m in ms:
		if bool(m.get("idle", false)) and aim.active:
			continue   # (while you aim, the aim guide's own red X says it)
		var col: Color = m.get("col", UI.GOLD)
		match String(m.k):
			"ring":
				var s: Swimmer = m.s
				PoolArt.draw_ellipse_ring(ci, view.to_screen(s.pos) + Vector2(0, PoolArt.ps(3)), PoolArt.ps(13), PoolArt.ps(5), Color(col, pulse), 2)
				if m.has("label"):
					labels.append([view.to_screen(s.pos) + Vector2(0, PoolArt.ps(-22)), String(m.label), col])
			"label":
				var s2: Swimmer = m.s
				labels.append([view.to_screen(s2.pos) + Vector2(0, -20), String(m.text), col])
			"arrow":
				_arrow(ci, view.to_screen(m.from), view.to_screen(m.to), Color(col, 0.9))
			"lane":
				var a := view.to_screen(m.from)
				var b := view.to_screen(m.to)
				var ok := bool(m.ok)
				_dashes(ci, a, b, Color(GREEN if ok else Color("ff5a4a"), 0.85))
				if not ok:
					var mid := a.lerp(b, 0.5).round()
					AimGuide.blocked_x(ci, mid)
			"block":
				var a2 := view.to_screen(m.from, 0.9)
				var b2 := view.to_screen(m.at, 0.9)
				_dashes(ci, a2, b2, Color("ff5a4a", 0.85))
				AimGuide.blocked_x(ci, b2.round())
				if m.has("label"):
					labels.append([b2 + Vector2(0, -16), String(m.label), Color("ff5a4a")])
			"spot":
				var c := view.to_screen(m.at)
				var r := 5.0 + 2.0 * pulse
				PoolArt.draw_ellipse_ring(ci, c, int(r) + 2, int(r * 0.5) + 1, Color(col, 0.95), 2)
				PoolArt.draw_dot(ci, c.round(), col, 1)
				if m.has("label"):
					labels.append([c + Vector2(0, -12), String(m.label), col])
			"goal":
				# the whole tap zone, exactly as KeeperDive.zone_at reads it: the goal opening, or
				# the top left / bottom right of the screen; the label in the corner it's named for
				var side := int(m.side)
				var zrs := _zone_rects(side)
				ci.draw_set_transform_matrix(Transform2D.IDENTITY)
				for zr: Rect2 in zrs:
					ci.draw_rect(zr, Color(col, 0.16 * pulse + 0.08))
					ci.draw_rect(zr, Color(col, pulse), false, 2.0)
				if not zrs.is_empty():
					var z0: Rect2 = zrs[0]
					var tw := UI.text_width(String(m.get("label", "")), 8, "caps") + 6
					var at := Vector2(z0.end.x + tw * 0.5 + 6, z0.get_center().y - 4)   # CENTRE: beside the goal
					if side == KeeperDive.LEFT:
						at = Vector2(z0.position.x + tw * 0.5 + 8, z0.position.y + 12)
					elif side == KeeperDive.RIGHT:
						at = Vector2(z0.end.x - tw * 0.5 - 8, z0.end.y - 14)
					labels.append([at, String(m.get("label", "")), col, true])
				ci.draw_set_transform_matrix(view.cine)
			"aim":
				var p0 := view.to_screen(Vector2(Geo.GOAL_X, float(m.y0)), 0.5)
				var p1 := view.to_screen(Vector2(Geo.GOAL_X, float(m.y1)), 0.5)
				var rr := Rect2(Vector2(minf(p0.x, p1.x) - 3, minf(p0.y, p1.y)), Vector2(6, absf(p1.y - p0.y)))
				ci.draw_rect(rr, Color(col, 0.35 * pulse + 0.15))
				ci.draw_rect(rr.grow(1), Color(col, pulse), false, 1.0)
				if m.has("label"):
					labels.append([Vector2(rr.position.x - 30, rr.get_center().y - 8), String(m.label), col])
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	for l in labels:
		var at: Vector2 = l[0] if l.size() > 3 else view.cine * (l[0] as Vector2)
		var txt: String = l[1]
		if txt == "":
			continue
		var tw := UI.text_width(txt, 8, "caps") + 6
		var r := Rect2(roundf(at.x - tw * 0.5), roundf(at.y - 6), tw, 11)
		ci.draw_rect(r, Color(0.02, 0.04, 0.1, 0.8))
		UI.text(ci, Vector2(r.position.x, r.position.y + 9), txt, 8, l[2], "caps", HORIZONTAL_ALIGNMENT_CENTER, tw)

## One of your keeper's tap zones on the screen (KeeperDive.zone_rects: what a tap there does),
## below the lesson's bar (a tap up there never reaches the game), inset a pixel so the outlines
## of LEFT and RIGHT never touch.
func _zone_rects(side: int) -> Array:
	var out: Array = []
	var size := get_viewport_rect().size
	var room := Rect2(0.0, _bar_h(), size.x, size.y - _bar_h())
	for r: Rect2 in KeeperDive.zone_rects(view).get(side, []):
		var s := Rect2(view.cine * r.position, view.cine.basis_xform(r.size)).abs().intersection(room).grow(-1.0)
		if s.size.x > 2.0 and s.size.y > 2.0:
			out.append(s)
	return out

func _arrow(ci: CanvasItem, a: Vector2, b: Vector2, col: Color) -> void:
	if a.distance_to(b) < 4.0:
		return
	var d := (b - a).normalized()
	ci.draw_line(a, b - d * 3.0, Color(0.02, 0.04, 0.1, 0.7), 4.0)
	ci.draw_line(a, b - d * 3.0, col, 2.0)
	var n := Vector2(-d.y, d.x)
	ci.draw_colored_polygon(PackedVector2Array([b + d * 2.0, b - d * 5.0 + n * 4.0, b - d * 5.0 - n * 4.0]), col)

func _dashes(ci: CanvasItem, a: Vector2, b: Vector2, col: Color) -> void:
	var len := a.distance_to(b)
	var d := (b - a) / maxf(len, 0.001)
	var off := fposmod(t * 12.0, 8.0)
	var u := off
	while u < len - 2.0:
		ci.draw_line(a + d * u, a + d * minf(u + 4.0, len), col, 2.0)
		u += 8.0

## The step's control, framed in pulsing gold (with an arrow to it) so you know where to look.
func _draw_focus(ci: Control, size: Vector2) -> void:
	var pulse := 0.65 + 0.35 * sin(t * 5.0) if Juice.enabled() else 1.0
	for r in focus_rects(size):
		var f := (r as Rect2).grow(3)
		for e in [Rect2(f.position, Vector2(f.size.x, 2)), Rect2(f.position.x, f.end.y - 2, f.size.x, 2),
				Rect2(f.position, Vector2(2, f.size.y)), Rect2(f.end.x - 2, f.position.y, 2, f.size.y)]:
			ci.draw_rect(e, Color(UI.GOLD, pulse))
		var bob := roundf(absf(sin(t * 6.0)) * 3.0) if Juice.enabled() else 0.0
		var tip := Vector2(f.get_center().x, f.position.y - 3 - bob)
		var down := true
		if tip.y < _bar_h() + 12:
			tip = Vector2(f.get_center().x, f.end.y + 3 + bob)
			down = false
		var s := -1.0 if down else 1.0
		ci.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-6, 7 * s), tip + Vector2(6, 7 * s)]), UI.INK)
		ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -1 * s), tip + Vector2(-4, 5 * s), tip + Vector2(4, 5 * s)]), UI.GOLD)

func _draw_card(ci: Control, size: Vector2) -> void:
	var r := _card_rect(size)
	if String(card.kind) != "info":
		ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.04, 0.1, 0.35))
	var kind := "reward" if String(card.kind) != "fail" else "warn"
	Deck.popup(ci, r, kind, NAVY)
	var tw := r.size.x - 20
	var title_col: Color = UI.GOLD if String(card.kind) != "fail" else UI.WARN
	var big := UI.text_width(String(card.title), 16, "big") <= tw
	UI.text(ci, r.position + Vector2(10, 20), String(card.title), 16 if big else 8, title_col, "big" if big else "caps", HORIZONTAL_ALIGNMENT_LEFT, tw)
	var y := r.position.y + 33
	for l in _card_lines(tw):
		UI.text(ci, Vector2(r.position.x + 10, y), String(l), 8, UI.TEXT, "body")
		y += 10
	if String(step.get("legend", "")) == "power" and String(card.kind) == "info":
		var x := r.position.x + 10
		for pair in [[AimGuide.DOT_SOFT, "WHITE: SOFT"], [AimGuide.DOT_MID, "YELLOW: MEDIUM"], [AimGuide.DOT_FULL, "RED-ORANGE: FULL POWER"]]:
			PoolArt.draw_dot(ci, Vector2(x + 2, y + 1), pair[0], 2)
			UI.text(ci, Vector2(x + 8, y + 4), String(pair[1]), 8, pair[0], "caps")
			x += 14 + UI.text_width(String(pair[1]), 8, "caps") + 10
		y += 14
	if String(card.kind) == "info":
		var rows := _part_rows(r.size.x)
		if rows.is_empty():
			UI.text(ci, Vector2(r.position.x + 10, r.end.y - 14), String(step.get("part", "")), 8, UI.DIM, "caps")
		else:
			var py := r.end.y - BTN_H - 12 - (rows.size() - 1) * 10.0
			for l in rows:
				UI.text(ci, Vector2(r.position.x + 10, py), String(l), 8, UI.DIM, "caps")
				py += 10

## A button in the match HUD's style: yellow for the way on, navy otherwise.
func _button(ci: CanvasItem, r: Rect2, label: String, primary: bool) -> void:
	Deck.frame(ci, r, YELLOW if primary else NAVY, UI.INK if primary else UI.BORDER, false, UI.BEVEL_RAISED)
	UI.text(ci, Vector2(r.position.x, r.position.y + roundf(r.size.y / 2.0) + 4), label, 8, NAVY if primary else UI.TEXT, "caps", HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
