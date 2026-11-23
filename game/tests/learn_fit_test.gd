extends RefCounted
## LEARN WP fit survey: the academy's own screens in each language, so nothing a language makes
## longer runs off the screen, out of its box or down to an unreadable size. Covers the hub, the
## completion card, every gameplay lesson's pool, and every walkthrough step (its box and the real
## screen behind it).
##   godot --path game --resolution 960x540 -- --test learn_fit <ids|all> [png dir] [screens,always,saved]
## Window only (layout). English runs first as the baseline: a problem English has too isn't the
## language's, so only the new ones are reported (English's own are counted). Checks:
##   Controls (the screen's and the tour box's): past the screen's sides, text wider than its button
##     or unwrapped label, a wrapped label with lines cut off, the tour box off the screen
##   canvas text (UI.text / Deck.text, through UI.draw_probe): past the screen's sides, past the
##     Control that drew it, or shrunk by UI.fit_size to 5 px or under 60% of its size
## PNGs of the screens with problems go to `out` when it's given. Tests otherwise run in English,
## so this sets each language itself.

const PLAY_IDS := ["pass", "shoot", "keeper", "counter", "excl", "six_five", "m_drop", "drop_34", "drop_45", "drop_5"]

static func survey(runner, which: String, out: String = "", save: String = "") -> void:
	var tree: SceneTree = runner.get_tree()
	var kept: Dictionary = Game.settings.duplicate(true)
	Store.reset_for_tests()
	var c := Career.new_game("SJCU", "A", "B", 701)
	c.queue.clear()
	Game.career = c
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	var ids: Array = Loc.ids() if which == "all" else Array(which.split(",", false))
	ids.erase("en-US")
	ids.push_front("en-US")   # (the baseline)
	var base := {}
	var problems: Array = []
	var checked := 0
	for id in ids:
		Loc.apply(id, false)
		var st := {"runner": runner, "id": id, "out": out, "base": base, "problems": problems, "save": Array(save.split(",", false))}
		# the hub and the completion card
		UI.draw_probe = []
		Game.goto("learn_wp", {}, false)
		await _settle(tree)
		await _scan(st, "hub")
		UI.draw_probe = []
		Game.goto("learn_done", {"id": "pass", "result": {"first": true, "paid": 2, "count": 1, "total": LearnProgress.total(), "earned": 2}}, false)
		await _settle(tree)
		await _scan(st, "done")
		UI.draw_probe = []
		Game.goto("learn_done", {"id": "drop_45", "result": {"first": false, "paid": 0, "count": 18, "total": LearnProgress.total(), "earned": 36}}, false)
		await _settle(tree)
		await _scan(st, "done_replay")
		checked += 3
		# every gameplay lesson's pool
		for lid in PLAY_IDS:
			UI.draw_probe = []
			Game.goto("lesson", {"id": lid}, false)
			await _settle(tree)
			await _scan(st, "lesson_" + lid)
			checked += 1
		# every walkthrough, step by step
		for l in LearnWP.in_category(LearnWP.UI_CAT):
			if String(l.kind) != "tour":
				continue
			var tid := String(l.id)
			UI.draw_probe = []
			var tour := LearnTour.start(tid)
			if tour == null:
				continue
			for i in tour.steps.size():
				if i > 0:
					UI.draw_probe = []
				tour._go(i)
				await _settle(tree)
				await _scan(st, "%s_%d" % [tid, i], tour)
				checked += 1
			LearnTour.stop()
			if Game.sandbox:
				Game.end_sandbox()
	UI.draw_probe = null
	for p in problems:
		print("  FIT: " + p)
	print("  learn fit: %d problem(s) in %d language(s) besides English, %d screens checked; English's own (not counted): %d" \
		% [problems.size(), ids.size() - 1, checked, base.size()])
	if not base.is_empty():
		for k in base.keys():
			print("  EN: " + String(base[k]))
	LearnTour.stop()
	if Game.sandbox:
		Game.end_sandbox()
	Loc.apply("en-US", false)
	# (the player's own settings back, on disk too: a screen visited mid-survey may have saved them
	# with the language being checked)
	Game.settings = kept
	Game.save_settings()
	Loc.apply(Loc.startup_language(), false)
	Game.career = null

static func _settle(tree: SceneTree) -> void:
	for _i in 10:
		await tree.process_frame

## What's on screen now, against the English baseline. Saves a PNG of a screen with a new problem.
static func _scan(st: Dictionary, name: String, tour: LearnTour = null) -> void:
	var id := String(st.id)
	var scr := Game.current_screen
	var found := {}   # signature -> message (one per screen)
	if scr == null:
		found["%s|no screen" % name] = "no screen"
	else:
		var vs: Rect2 = scr.get_viewport_rect()
		var roots: Array = [scr]
		if tour != null and is_instance_valid(tour.box) and tour.box.is_visible_in_tree():
			roots.append(tour.box)
			var g := tour.box.get_global_rect()
			if g.position.x < vs.position.x - 1.0 or g.end.x > vs.end.x + 1.0 or g.position.y < vs.position.y - 1.0 or g.end.y > vs.end.y + 1.0:
				found["%s|box off screen" % name] = "tour box off the screen (%s)" % str(g)
		for root in roots:
			for n in (root as Node).find_children("*", "Control", true, false):
				_control(n as Control, vs, name, found)
		# (each string's LAST draw on its canvas: a screen still settling draws a frame or two first)
		var last := {}
		for e in (UI.draw_probe if UI.draw_probe != null else []):
			last["%d|%s" % [(e.ci as Object).get_instance_id() if is_instance_valid(e.ci) else 0, e.s]] = e
		for e in last.values():
			# (only what this screen or the tour drew: a screen on its way out still draws a frame or two)
			var ci = e.ci
			if not is_instance_valid(ci) or not (ci == scr or scr.is_ancestor_of(ci) or (tour != null and tour.is_ancestor_of(ci))):
				continue
			_canvas(e, name, found)
	var fresh := 0
	for sig in found:
		if id == "en-US":
			st.base[sig] = "%s: %s" % [name, found[sig]]
		elif not st.base.has(sig):
			st.problems.append("%s/%s: %s" % [id, name, found[sig]])
			fresh += 1
	if String(st.out) != "" and (fresh > 0 or name in st.save):
		await RenderingServer.frame_post_draw
		st.runner.get_viewport().get_texture().get_image().save_png(String(st.out).path_join("%s_%s.png" % [id, name]))

static func _control(ct: Control, vs: Rect2, name: String, found: Dictionary) -> void:
	if not ct.is_visible_in_tree() or not (ct is Button or ct is Label or ct is PanelContainer):
		return
	var g := ct.get_global_rect()
	if g.size.x > 0.0 and (g.position.x < vs.position.x - 1.0 or g.end.x > vs.end.x + 1.0) and not _in_hscroll(ct):
		found["%s|side|%s" % [name, ct.name]] = "%s past the side (%.0f..%.0f of %.0f)" % [ct.name, g.position.x, g.end.x, vs.size.x]
	var unwrapped := ct is Button or (ct is Label and (ct as Label).autowrap_mode == TextServer.AUTOWRAP_OFF and not (ct as Label).clip_text)
	if unwrapped and ct.size.x > 0.0 and ct.get_minimum_size().x > ct.size.x + 1.0:
		found["%s|wide|%s" % [name, ct.name]] = "%s text wider than its box (%.0f > %.0f) %s" % [ct.name, ct.get_minimum_size().x, ct.size.x, _txt(ct)]
	if ct is Label and (ct as Label).get_line_count() > (ct as Label).get_visible_line_count():
		found["%s|cut|%s" % [name, ct.name]] = "%s text cut short (%d of %d lines) %s" % [ct.name, (ct as Label).get_visible_line_count(), (ct as Label).get_line_count(), _txt(ct)]

static func _canvas(e: Dictionary, name: String, found: Dictionary) -> void:
	var g: Rect2 = e.rect
	var vp: Rect2 = e.vp
	if g.size.x <= 0.0:
		return
	var who := String(e.name)
	var s := String(e.s).substr(0, 40)
	if g.position.x < vp.position.x - 1.0 or g.end.x > vp.end.x + 1.0:
		found["%s|cside|%s" % [name, who]] = "canvas text past the side in %s (%.0f..%.0f) \"%s\"" % [who, g.position.x, g.end.x, s]
	var o: Rect2 = e.owner
	if o.size.x > 0.0 and o.size.x < vp.size.x - 2.0 and (g.position.x < o.position.x - 2.0 or g.end.x > o.end.x + 2.0):
		found["%s|cbox|%s" % [name, who]] = "canvas text past its box %s (%.0f..%.0f, box %.0f..%.0f) \"%s\"" % [who, g.position.x, g.end.x, o.position.x, o.end.x, s]
	var sz := int(e.size)
	var nom := int(e.nominal)
	if sz < nom and (sz <= 5 or float(sz) < float(nom) * 0.6):
		found["%s|shrunk|%s" % [name, who]] = "canvas text shrunk to %d of %d px in %s \"%s\"" % [sz, nom, who, s]

static func _txt(ct: Control) -> String:
	var t := ""
	if ct is Label:
		t = (ct as Label).text
	elif ct is Button:
		t = (ct as Button).text
	return "\"%s\"" % Loc.t(t).substr(0, 40)

static func _in_hscroll(c: Control) -> bool:
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer and (p as ScrollContainer).horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
			return true
		p = p.get_parent()
	return false
