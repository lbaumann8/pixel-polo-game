extends RefCounted
## DEV's MOTION PREVIEWS (dev_settings._motion_preview): 5M PENALTY / 6 ON 5 / SHOOTOUT, each with
## FULL or REDUCED MOTION, on the real match screen. Full motion: the camera shakes; reduced: the
## push ins and creeps still play, but the camera never moves off its frame. The real Reduce Motion
## setting is never touched, and the override ends with the match.
##   godot --headless --path game -- --test motion_preview

var r   # the test runner

const DT := 1.0 / 60.0

func run(runner) -> void:
	r = runner
	print("motion previews")
	Store.reset_for_tests()
	var was_rm: bool = Game.settings.get("reduce_motion", false)
	var was_dev: bool = Game.settings.get("dev_mode", false)
	# the buttons, and what they start
	Game.settings.dev_mode = true
	DevGate.try_unlock("8008")
	for b in [["FxPenalty", "penalty", false], ["FxPenalty", "penalty", true], ["FxManUp", "man_up", false],
			["FxManUp", "man_up", true], ["FxShootout", "shootout", false], ["FxShootout", "shootout", true]]:
		Game.goto("dev_settings")
		for i in 3:
			await r.get_tree().process_frame
		var sw: Button = Game.current_screen.find_child("FxMotion", true, false)
		r.check(sw != null, "Developer Tools has the MOTION switch")
		if sw == null:
			continue
		if (sw.text == "MOTION: REDUCED") != bool(b[2]):
			sw.pressed.emit()
			await r.get_tree().process_frame
			sw = Game.current_screen.find_child("FxMotion", true, false)
		r.check(sw.text == ("MOTION: REDUCED" if b[2] else "MOTION: FULL"), "the switch reads %s" % sw.text)
		var btn: Button = Game.current_screen.find_child(String(b[0]), true, false)
		r.check(btn != null, "%s is on Developer Tools" % b[0])
		if btn == null:
			continue
		btn.pressed.emit()
		await r.get_tree().process_frame
		var ms = Game.current_screen
		r.check(Game.current_name == "match" and ms.fx_test == b[1] and Game.reduce_motion() == b[2]
			and bool(Game.settings.get("reduce_motion", false)) == was_rm,
			"%s: a %s match, Reduce Motion %s for it only" % [b[0], b[1], "on" if b[2] else "off"])
		if b[1] == "penalty":
			r.check(ms.flow.play != null and ms.flow.play.kind == Play.Kind.PENALTY, "%s: opens on your 5 m penalty" % b[0])
		if b[1] == "shootout":
			r.check(ms.flow.state.is_last_quarter() and ms.flow.phase == MatchFlow.Phase.BREAK, "%s: opens at a level full time" % b[0])
	Game.goto("title")
	await r.get_tree().process_frame
	r.check(Game.motion_override == null, "leaving the match ends the override")
	# the camera, played out (autoplay: the bots shoot and keep)
	for what in ["penalty", "man_up", "shootout"]:
		for reduced in [false, true]:
			var m := await _measure(what, reduced)
			var tag := "%s, %s motion" % [what, "reduced" if reduced else "full"]
			print("    %s: pens %d, 6 on 5 pushes %d, max shake %.1f px, max zoom %.2f" % [tag, m.pens, m.pushes, m.shake, m.zoom])
			if what == "man_up":
				r.check(m.pushes > 0, "%s: the 6 on 5 push in plays" % tag)
			else:
				r.check(m.pens > 0, "%s: a penalty's camera plays" % tag)
			r.check(m.zoom > 1.05, "%s: the camera still pushes in" % tag)
			if reduced:
				r.check(m.shake == 0.0, "%s: no shake at all (%.1f px)" % [tag, m.shake])
			else:
				r.check(m.shake >= 2.0, "%s: it shakes (%.1f px)" % [tag, m.shake])
	Game.goto("title")
	await r.get_tree().process_frame
	Game.settings.reduce_motion = was_rm
	Game.settings.dev_mode = was_dev
	DevGate.lock()
	load("res://src/ui/screens/dev_settings.gd").motion_reduced = false

## Plays a preview match a while (or the shootout to its end) and returns the biggest camera shake
## seen (the penalty camera's, the 6 on 5 camera's and the pool's jolt), and the biggest zoom.
func _measure(what: String, reduced: bool) -> Dictionary:
	var cfg := {"us": League.make_team(2, 1), "them": League.make_team(3, 1), "seed": 23, "minutes": 2.0, "career": false,
		"home": true, "intro": false, "autoplay": what != "penalty", "exit": "dev_settings", "fx_test": what, "reduce_motion": reduced}
	if what == "shootout":
		cfg["shootout"] = true
	Game.match_cfg = cfg
	Game.goto("match", cfg)
	await r.get_tree().process_frame
	var ms = Game.current_screen
	var f: MatchFlow = ms.flow
	var out := {"pens": 0, "pushes": 0, "shake": 0.0, "zoom": 1.0}
	var was_pen := false
	var was_push := false
	var probe := Vector2(200.0, 100.0)
	var frames := 9000 if what == "shootout" else 2400
	# (the penalty: you aiming a while, as a person would, before the bot lets fly: the creep and tremor)
	for i in frames:
		if i == 90 and what == "penalty":
			ms.autoplay = true
			f.auto_keeper = ms.duel_skill
		ms._process(DT)
		if f.phase == MatchFlow.Phase.FINAL:
			break
		var pen: bool = ms.pfx.active()
		if pen and not was_pen:
			out.pens += 1
		was_pen = pen
		var push: bool = ms.mcam.phase == ManUpCam.Phase.IN
		if push and not was_push:
			out.pushes += 1
		was_push = push
		var jolt: Vector2 = ms.view.to_screen(probe)
		var still_shake: float = ms.view.shake
		ms.view.shake = 0.0
		jolt -= ms.view.to_screen(probe)
		ms.view.shake = still_shake
		out.shake = maxf(out.shake, maxf(ms.pfx.offset.length(), maxf(ms.mcam.offset.length(), jolt.length())))
		out.zoom = maxf(out.zoom, maxf(ms.pfx.scale, ms.mcam.scale))
	return out
