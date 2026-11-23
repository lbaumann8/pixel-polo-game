extends RefCounted
## THE PAUSE MENU'S CHALLENGE: a career match paused with a coaching challenge riding on it shows
## that challenge and where it stands (ChallengeArt.live_card, CoachEvents.live_progress).
##   godot --headless --path game -- --test pause_challenge
##   godot --path game --resolution 1440x810 -- --test pause_challenge_png <dir>

var r
var ce

func run(runner, out: String = "") -> void:
	r = runner
	ce = load("res://tests/coaching_events_test.gd").new()
	ce.r = runner
	ce.pg = load("res://tests/postgame_test.gd").new()
	print("pause menu challenge")
	Store.reset_for_tests()
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	var tree: SceneTree = runner.get_tree()
	# 1: a goals + assists challenge, counted live
	var c: Career = ce._career(931)
	c.queue.clear()
	var p: PoloPlayer = ce._dev(c)
	if p == null or c.team().starters().find(p) <= 0:
		p = c.team().starters()[3]
	CoachEvents.apply(c, ce._ev(c, "star_in_making", p, {}), 1)
	var e: Dictionary = c.coach_pending[0]
	r.check(e.has("stat"), "1: the challenge has a stat target")
	var ms = await _open(c, tree)
	var st: MatchState = ms.flow.state
	r.check(int(CoachEvents.live_progress(st, c.team(), e).have) == 0, "2: nothing yet at the start")
	st.goal_by[0].append(p)
	st.assist_by[0].append(p)
	var other: PoloPlayer = c.team().starters()[1] if c.team().starters()[1] != p else c.team().starters()[2]
	st.goal_by[0].append(other)   # (someone else's goal: not his)
	var have := int(CoachEvents.live_progress(st, c.team(), e).have)
	var want := 2 if String(e.stat) == "ga" else (1 if String(e.stat) == "g" else 0)
	r.check(have == want, "3: his line so far counts (%s: %d, want %d)" % [e.stat, have, want])
	ms._pause()
	await tree.create_timer(0.3).timeout
	var card := _card()
	r.check(card != null, "4: the pause menu shows the challenge")
	if card != null:
		r.check(card.get_child_count() == 1, "5: one row for one challenge")
		r.check(card.get_index() == 1 and card.get_parent().get_child(0).name == "Popup", "6: under the popup, outside it")
	if out != "":
		await _shot(runner, out, "1_star_challenge")
	_close()
	# 7: a win-only team challenge: the score as it stands
	c = ce._career(932)
	c.queue.clear()
	c.coach_pending = [{"k": "team", "need": "win", "xp": 10, "label": "WIN THE NEXT GAME", "title": "THE TEAM TALK", "pid": -1, "eid": 1}]
	ms = await _open(c, tree)
	ms.flow.state.score = [2, 1]
	ms._pause()
	await tree.create_timer(0.3).timeout
	r.check(_card() != null, "7: a win-only challenge shows too")
	if out != "":
		await _shot(runner, out, "2_team_challenge")
	_close()
	# 8: nothing riding on it: no card
	c = ce._career(933)
	c.queue.clear()
	c.coach_pending = []
	ms = await _open(c, tree)
	ms._pause()
	await tree.create_timer(0.3).timeout
	r.check(_card() == null, "8: no challenge, no card")
	_close()
	Game.career = null
	Game.goto("title")
	await tree.process_frame

func _open(c: Career, tree: SceneTree):
	Game.career = c
	var cfg := {"us": c.team(), "them": c.opponent(), "seed": 45, "career": true, "home": c.is_home()}
	Game.match_cfg = cfg
	Game.goto("match", cfg)
	await tree.create_timer(0.3).timeout
	return Game.current_screen

func _card() -> Node:
	if Game.overlay.get_child_count() == 0:
		return null
	return Game.overlay.get_child(Game.overlay.get_child_count() - 1).find_child("PauseChallenges", true, false)

func _close() -> void:
	for ch in Game.overlay.get_children():
		ch.queue_free()

static func _shot(runner: Node, out: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	runner.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
