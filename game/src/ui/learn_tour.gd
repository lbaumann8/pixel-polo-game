class_name LearnTour
extends Control
## LEARN WP's UI WALKTHROUGHS (LEARN THE MENUS): a guided tour of the real screens, one per lesson,
## each step pointing at the real control. It lives on Game.overlay, so it rides along as the
## screens change underneath it, and runs on LearnWP's practice career inside Game's sandbox:
## everything you press is real, nothing is saved, nothing is bought (Game.begin_sandbox).
##
## A STEP (STEPS[lesson]): `screen` it belongs on; `target` what's lit (_rects: a node name, "Pre*"
## the first visible node so named, "Pre*+" all of them, "a|b" both, or a special); `mode`:
##   intro  a centred box, nothing lit, NEXT
##   next   the target lit, look only (a lid over the hole takes the tap), NEXT
##   pass   the target lit and live: tap and explore it, then NEXT
##   click  live: the step is done when the tap opens `to` (the real button)
##   do     live: the step is done when `watch` changes (a pick on Training, a pin, a drop chosen)
##   final  the last box: FINISH completes the lesson (LearnWP.finish)
## `optional`: the target isn't on every screen (a game with no challenge): the box then stands alone.
## `open` [screen, params]: where the tour takes you when the step starts somewhere else (and
## where RESUME goes). The rest of the screen is dimmed and takes no taps, so you can't wander off;
## if you do get elsewhere (the phone's back), the tour shrinks to a TUTORIAL PAUSED bar: RESUME
## or EXIT. EXIT (any time) leaves the lesson unfinished. A dialog over the screens hides the tour
## until it closes.

const NODE_NAME := "LearnTour"
const DIM := Color(0.0, 0.02, 0.1, 0.55)
const BOX_W := 196.0
const GAP := 20.0
const ARROW_PX := 2.0
const EDGE := 4.0
const HOLE_PAD := 2.0

const STEPS := {
	"ui_menu": [
		{"screen": "title", "mode": "intro", "target": "", "title": "THE MAIN MENU", "open": ["title", {}],
			"text": "Every session starts here. Let's look at each button."},
		{"screen": "title", "mode": "next", "target": "Continue", "title": "CONTINUE",
			"text": "Jumps straight back into the dynasty you played last. It's grayed out until you've started one."},
		{"screen": "title", "mode": "next", "target": "NewCareer", "title": "NEW CAREER",
			"text": "Opens your five career slots. Pick an empty one to start a new dynasty at the school of your choice."},
		{"screen": "title", "mode": "next", "target": "LearnWP", "title": "HOW TO PLAY",
			"text": "The academy you're in now: gameplay lessons and screen walkthroughs. Every one you finish earns 2 Polo Points."},
		{"screen": "title", "mode": "next", "target": "Gear", "title": "SETTINGS",
			"text": "Difficulty, sound, language and more live behind the gear. There's a SETTINGS lesson too."},
		{"screen": "title", "mode": "click", "to": "howto", "target": "Help", "title": "GAME GUIDE",
			"text": "The ? opens the Game Guide: every control and rule in writing.", "hint": "TAP THE ? BUTTON"},
		{"screen": "howto", "mode": "pass", "target": "Tab_CONTROLS|Tab_GAMEPLAY|Tab_DYNASTY", "title": "THREE TABS",
			"text": "CONTROLS, GAMEPLAY and DYNASTY. Try them: handy whenever you forget how something works."},
		{"screen": "howto", "mode": "next", "target": "Tutorial", "title": "LEARN WP, ANY TIME",
			"text": "This button brings you back to LEARN WP. So does the title screen's LEARN WP."},
		{"screen": "howto", "mode": "final", "target": "", "title": "MAIN MENU MASTERED!",
			"text": "You know where everything starts. On to your first dynasty!"},
	],
	"ui_hub": [
		{"screen": "hub", "mode": "intro", "target": "", "title": "YOUR HOME SCREEN", "open": ["hub", {}],
			"text": "Every week of your season runs from here. This is a practice career: press anything you like, nothing is saved."},
		{"screen": "hub", "mode": "next", "target": "standings", "title": "CONFERENCE STANDINGS",
			"text": "Your conference table: every team's record. The top teams reach the conference tournament."},
		{"screen": "hub", "mode": "next", "target": "schedule", "title": "SEASON TIMELINE",
			"text": "Your next weeks: opponents, results and tournaments. Tap it any time for the whole schedule."},
		{"screen": "hub", "mode": "next", "target": "TeamCard", "title": "YOUR TEAM CARD",
			"text": "Your school and its ratings. It's also the door to your Dynasty Hub."},
		{"screen": "hub", "mode": "next", "target": "Nav_*+", "title": "YOUR PROGRAM",
			"text": "ROSTER, TRAINING and COACHING: your players, this week's practice, and your gameplan and recruiting."},
		{"screen": "hub", "mode": "next", "target": "PlayButton", "title": "PLAY",
			"text": "Opens the preview of this week's game. With no game this week it says SIM WEEK and moves the season on."},
		{"screen": "hub", "mode": "next", "target": "Awards", "title": "AWARDS & TOP 20",
			"text": "Up top: the National Top 20 poll (with your rank) and the conference awards."},
		{"screen": "hub", "mode": "next", "target": "YellowChip|ShopButton", "title": "YOUR POLO POINTS",
			"text": "Top right: your Polo Points (tap them for your balance and everything you've earned) and the SHOP."},
		{"screen": "hub", "mode": "click", "to": "more", "target": "hub_door", "title": "DYNASTY HUB", "open": ["hub", {}],
			"text": "Your team card opens the Dynasty Hub: your program's history and everything beyond this week.", "hint": "TAP THE TEAM CARD"},
		{"screen": "more", "mode": "next", "target": "Card_program", "title": "PROGRAM",
			"text": "Your program at a glance: home pool, ratings, rankings and your record as head coach."},
		{"screen": "more", "mode": "next", "target": "Card_news|Card_team_trophies|Card_records", "title": "HISTORY",
			"text": "League News has scores and headlines, the Trophy Case your titles, the Record Book records, awards and champions."},
		{"screen": "more", "mode": "next", "target": "Card_store|Card_visual_shop", "title": "POLO POINTS",
			"text": "The Polo Points Shop, and Visual Upgrades: celebrations, crowds, scoreboards and more to spend them on."},
		{"screen": "more", "mode": "next", "target": "Card_settings|Card_recruiting", "title": "SETTINGS & RECRUITING",
			"text": "Settings, and Recruiting: also in COACHING on the home screen."},
		{"screen": "more", "mode": "final", "target": "", "title": "YOUR PROGRAM'S HOME!",
			"text": "Check the table, set your plan, then PLAY. Your Dynasty Hub keeps everything beyond this week."},
	],
	"ui_roster": [
		{"screen": "roster", "mode": "next", "target": "Board", "title": "YOUR ROSTER", "open": ["roster", {}],
			"text": "THIS IS YOUR ROSTER! HERE YOU CAN VIEW EVERY PLAYER ON YOUR TEAM."},
		{"screen": "roster", "mode": "next", "target": "rcard", "title": "A PLAYER CARD",
			"text": "Each card: his portrait, name, position, stars and the XP bar along the bottom."},
		{"screen": "roster", "mode": "next", "target": "Spot_*+", "title": "THE STARTING SEVEN",
			"text": "Your starters in their places in the pool, goalie at the back. Drag one card onto another to swap them."},
		{"screen": "roster", "mode": "click", "to": "player", "target": "rcard", "title": "OPEN A PLAYER",
			"text": "Tap a player to open his profile.", "hint": "TAP THE PLAYER CARD"},
		{"screen": "player", "mode": "next", "target": "Card", "title": "HIS PLAYER CARD", "open": ["player", {"starter": true}],
			"text": "Left: his card. Portrait, name, hometown, position, cap number, year and age."},
		{"screen": "player", "mode": "next", "target": "Stars_*+", "title": "CURRENT & POTENTIAL",
			"text": "CURRENT OVERALL in gold stars, POTENTIAL in hollow ones: how far he can grow."},
		{"screen": "player", "mode": "pass", "target": "Card", "title": "FLIP THE CARD",
			"text": "Tap his card to flip it: the back has more about him. Try it, then NEXT."},
		{"screen": "player", "mode": "next", "target": "Boxes_*+", "title": "ATTRIBUTES",
			"text": "Every attribute, a box a point. A gold-edged box is room he can still grow into."},
		{"screen": "player", "mode": "next", "target": "XpLine", "title": "XP & UPGRADES",
			"text": "His XP towards the next level. A level brings an upgrade token: you spend it here before the next game."},
		{"screen": "player", "mode": "next", "target": "Accolades|Tab_*+", "title": "STATS & ACCOLADES",
			"text": "His statistics and the honors he's won. Tap any player in the game to see his."},
		{"screen": "player", "mode": "final", "target": "", "title": "ROSTER READY!",
			"text": "Set your best seven, then visit TRAINING to keep them improving."},
	],
	"ui_training": [
		{"screen": "training", "mode": "intro", "target": "", "title": "WEEKLY TRAINING", "open": ["training", {}],
			"text": "Each week you set one practice plan for the whole team. It runs when the week ends."},
		{"screen": "training", "mode": "do", "watch": "career:focus", "target": "t_focus", "tap": "t_focus_other", "title": "PICK A FOCUS",
			"text": "The focus boosts the XP your players earn in next week's games: Balanced, Shooting, Passing, Swimming, Strength, Defense or Recovery. Pick a different one.",
			"hint": "TAP A NEW FOCUS"},
		{"screen": "training", "mode": "pass", "target": "t_intensity", "title": "INTENSITY",
			"text": "Harder practice earns more XP, but the risk of injuries goes up with it. Try the levels."},
		{"screen": "training", "mode": "next", "target": "t_recovery", "title": "RECOVERY",
			"text": "RECOVERY heals every injury but gives no XP. Use it when your best players are hurt."},
		{"screen": "training", "mode": "next", "target": "t_summary", "title": "WHAT IT GIVES",
			"text": "XP becomes levels, and each level an upgrade box on an attribute. Every player earns training XP, hurt or not; an injured player can't be hurt again until he heals."},
		{"screen": "training", "mode": "final", "target": "", "title": "PRACTICE PLANNED!",
			"text": "A good plan every week adds up over a season."},
	],
	"ui_recruit": [
		{"screen": "recruiting", "mode": "next", "target": "Cards", "title": "THE RECRUITING MARKET", "open": ["recruiting", {"tab": "MARKET"}],
			"text": "Eight prospects on your market. Gold stars are what he is now, hollow stars his potential, and the footer his price."},
		{"screen": "recruiting", "mode": "next", "target": "Signed", "title": "SIGNING",
			"text": "Recruits cost Polo Points: better ones cost more. Sign up to 4 a season. They join next season as freshmen."},
		{"screen": "recruiting", "mode": "next", "target": "Refresh", "title": "NEW PROSPECTS",
			"text": "REFRESH RECRUITS brings in new ones. The first refresh each season is free, and new recruits arrive free every 2 games."},
		{"screen": "recruiting", "mode": "next", "target": "Projection|ProjectedCount", "title": "NEXT YEAR'S ROSTER",
			"text": "Your projected roster against the cap of 10. Sign too many and you'll make cuts after the season."},
		{"screen": "recruiting", "mode": "click", "to": "player", "target": "Card_*", "title": "OPEN A PROSPECT", "open": ["recruiting", {"tab": "MARKET"}],
			"text": "A tap on a card never signs anyone: it opens his full profile.", "hint": "TAP A RECRUIT"},
		{"screen": "player", "mode": "next", "target": "Stars_*+", "title": "HIS POTENTIAL",
			"text": "His current stars, and the hollow ones: the player he can become with you."},
		{"screen": "player", "mode": "next", "target": "Boxes_*+", "title": "HIS ATTRIBUTES",
			"text": "Every attribute he'd bring. Compare them with the players he'd replace."},
		{"screen": "player", "mode": "next", "target": "TeamNeed|Why", "title": "TEAM NEED",
			"text": "How well he fits what your roster needs next season."},
		{"screen": "player", "mode": "next", "target": "Price|Sign", "title": "PRICE & SIGN",
			"text": "His price in Polo Points, and SIGN RECRUIT. Nothing is spent until you press it (it's off in this practice)."},
		{"screen": "player", "mode": "do", "watch": "career:pins", "target": "Pin", "title": "PIN HIM",
			"text": "Not ready to sign? PIN keeps him on your market through every refresh, up to 4 at a time. It's free. Try it!", "hint": "TAP PIN"},
		{"screen": "recruiting", "mode": "pass", "target": "Tab_MARKET|Tab_INCOMING", "title": "MARKET & INCOMING", "open": ["recruiting", {"tab": "MARKET"}],
			"text": "INCOMING lists who you've signed. Have a look, then NEXT."},
		{"screen": "recruiting", "mode": "final", "target": "", "title": "RECRUITER READY!",
			"text": "Watch the market all season, pin the ones you like, and sign the best when the price is right."},
	],
	"ui_coaching": [
		{"screen": "coaching", "mode": "next", "target": "DefensePanel", "title": "PICK YOUR DEFENSE", "open": ["coaching", {}],
			"text": "Your gameplan: the drop your team will use in games. Every possession starts in PRESS; CALL DROP switches to this."},
		{"screen": "coaching", "mode": "do", "watch": "career:gameplan", "target": "Drop_*+", "title": "CHOOSE A DROP",
			"text": "M-DROP, 4-5, 5 or 3-4. Pick a different one: it's your drop until you change it.", "hint": "TAP A DROP"},
		{"screen": "coaching", "mode": "next", "target": "DropText|Playbook", "title": "THE PLAYBOOK",
			"text": "What the drop does, and its diagram: who drops, who splits, who presses. HOW TO PLAY has a lesson on each."},
		{"screen": "coaching", "mode": "click", "to": "scout", "target": "ScoutOpponent", "title": "SCOUT OPPONENT", "open": ["coaching", {}],
			"text": "Before each game, find out who you're facing.", "hint": "TAP SCOUT OPPONENT"},
		{"screen": "scout", "mode": "next", "target": "Board", "title": "THEIR SEVEN",
			"text": "Their starting seven in their places, as your roster shows yours. Look for their best shooters and their center."},
		{"screen": "scout", "mode": "next", "target": "ScoutReport|ScoutTeam", "title": "THE REPORT",
			"text": "Their ratings and what to expect. Strong center? A drop protects the middle. Great shooters? PRESS them."},
		{"screen": "scout", "mode": "pass", "target": "rcard", "title": "ANY PLAYER",
			"text": "Tap a card to read one of their players (his current ratings only: his potential is their secret). Then NEXT."},
		{"screen": "scout", "mode": "final", "target": "", "title": "GAMEPLAN SET!",
			"text": "Scout them, pick your drop, then play. In games, tap CALL DROP when their center gets position."},
	],
}

static var _practice := {}   # the practice career, made once a session (LearnWP.practice_career), as a save

var lesson_id := ""
var steps: Array = []
var step := 0
var t := 0.0
var shown_step := -1
var shown_paused := false
var hole := Rect2()
var has_hole := false
var parts_now: Array = []
var box_side := ""
var blockers: Array = []
var lid: ColorRect
var deco: Control
var box: PanelContainer
var pill: PanelContainer
var _place_key := ""
var _watch_start: Variant = null
var _opened := -1
var _finishing := false

# ------------------------------------------------------------------ in and out
## Starts lesson `id`'s walkthrough: the practice career in the sandbox (the main menu's needs none),
## then the first step's screen.
static func start(id: String) -> LearnTour:
	stop()
	if not STEPS.has(id):
		return null
	if id != "ui_menu":
		Game.begin_sandbox(practice())
	var tour := LearnTour.new()
	tour.name = NODE_NAME
	tour.lesson_id = id
	tour.steps = STEPS[id]
	Game.overlay.add_child(tour)
	tour._go(0)
	return tour

## The practice career, fresh for each lesson (built once a session, then copied from its save).
static func practice() -> Career:
	if _practice.is_empty():
		_practice = LearnWP.practice_career().to_dict()
	var c := Career.from_dict(_practice.duplicate(true))
	c.sandbox = true
	c.hot_tutorial_seen = true
	LearnWP.tidy(c)
	return c

static func current() -> LearnTour:
	if Game.overlay == null:
		return null
	var n := Game.overlay.get_node_or_null(NODE_NAME)
	return n as LearnTour if n != null and not n.is_queued_for_deletion() else null

static func stop() -> void:
	var cur := current()
	if cur != null:
		cur._finishing = true
		cur.get_parent().remove_child(cur)
		cur.queue_free()

# ------------------------------------------------------------------ the overlay
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UI.theme
	for i in 4:
		var r := ColorRect.new()
		r.color = DIM
		r.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(r)
		blockers.append(r)
	lid = ColorRect.new()
	lid.color = Color(0, 0, 0, 0)
	lid.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(lid)
	deco = Control.new()
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deco.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	deco.draw.connect(_draw_deco)
	add_child(deco)
	_hide_all()

func _process(dt: float) -> void:
	t += dt
	if _finishing:
		return
	var s: Dictionary = steps[step]
	var changing := Game.is_changing_screen()
	if not changing and String(s.mode) == "click" and Game.current_name == String(s.get("to", "")):
		_go(step + 1)
		s = steps[step]
	if not changing and String(s.mode) == "do" and Game.current_name == String(s.screen) and _watch_start != null \
			and _watch_value(String(s.get("watch", ""))) != _watch_start:
		Sfx.play("good")
		_go(step + 1)
		s = steps[step]
	if changing or _dialog_up() or Game.current_screen == null:
		_hide_all()
		return
	var paused := Game.current_name != String(s.screen)
	if step != shown_step or paused != shown_paused or (paused and pill == null) or (not paused and box == null):
		_build(paused)
	if paused:
		return
	if String(s.mode) == "do" and _watch_start == null:
		_watch_start = _watch_value(String(s.get("watch", "")))
	_layout(s)

func _dialog_up() -> bool:
	for ch in Game.overlay.get_children():
		if ch == self or not ch is Control:
			continue
		var cc := ch as Control
		if cc.visible and cc.mouse_filter == Control.MOUSE_FILTER_STOP and not cc.is_queued_for_deletion():
			return true
	return false

func _hide_all() -> void:
	for b in blockers:
		(b as Control).visible = false
	if lid != null:
		lid.visible = false
	if deco != null:
		deco.visible = false
	for n in [box, pill]:
		if is_instance_valid(n):
			(n as Control).visible = false
	shown_step = -1

# ------------------------------------------------------------------ steps
func _go(i: int) -> void:
	step = clampi(i, 0, steps.size() - 1)
	shown_step = -1
	_place_key = ""
	_watch_start = null
	var s: Dictionary = steps[step]
	if s.has("open") and Game.current_name != String(s.screen) and _opened != step:
		_opened = step
		_open(s)

## Takes you to step `s`'s screen (`open`): the practice game behind a postgame, a starter's page.
func _open(s: Dictionary) -> void:
	var o: Array = s.get("open", [String(s.screen), {}])
	var scr := String(o[0])
	var params: Dictionary = (o[1] as Dictionary).duplicate()
	var c := Game.career
	if bool(params.get("practice_game", false)):
		params.erase("practice_game")
		if c != null and c.last_summary.is_empty():
			if not c.has_game():
				_to_game_week(c)
			if c.has_game():
				c.last_summary = c.sim_my_game()
	if bool(params.get("starter", false)):
		params.erase("starter")
		if c != null:
			var ps: Array = c.team().starters()
			if ps.size() > 1:
				params["id"] = (ps[1] as PoloPlayer).id
	if scr == "matchup" and c != null and not c.has_game():
		_to_game_week(c)
	Game.history = ["title"] if scr in ["title", "careers"] else (["title", "hub"] if scr != "hub" else ["title"])
	Game.goto(scr, params, false)

## The practice career on to a week with a game of its own.
static func _to_game_week(c: Career) -> void:
	var guard := 6
	while not c.has_game() and guard > 0 and c.phase == "season":
		guard -= 1
		if c.game_done_this_week():
			c.close_postgame()
		else:
			c.sim_week_without_me()
			c.end_week()
	LearnWP.tidy(c)

func _next() -> void:
	Sfx.play("click")
	_go(step + 1)

func _back() -> void:
	if _back_to() >= 0:
		Sfx.play("back")
		_go(_back_to())

func _back_to() -> int:
	if step <= 0:
		return -1
	var prev: Dictionary = steps[step - 1]
	if String(prev.screen) != String(steps[step].screen) or not String(prev.mode) in ["next", "intro", "pass"]:
		return -1
	return step - 1

func _exit() -> void:
	if _finishing:
		return
	_finishing = true
	Sfx.play("back")
	LearnWP.leave(lesson_id)

## SKIP from the dynasty (LearnWP.return_to: it goes straight back there), else EXIT.
func _exit_label() -> String:
	return "SKIP" if LearnWP.return_to != "" else "EXIT"

func _complete() -> void:
	if _finishing:
		return
	_finishing = true
	Sfx.play("confirm")
	LearnWP.finish(lesson_id)

func _resume() -> void:
	Sfx.play("click")
	# back to the last step with an `open`, at or before this one, and on from there
	var i := step
	while i > 0 and not (steps[i] as Dictionary).has("open"):
		i -= 1
	if not (steps[i] as Dictionary).has("open"):
		Game.goto(String(steps[step].screen), {}, false)
		return
	_opened = -1
	step = i
	_go(i)
	if Game.current_name == String(steps[i].screen):
		_open(steps[i])

## What a `do` step watches, read fresh: it moves on when this changes.
func _watch_value(w: String) -> Variant:
	var c := Game.career
	var scr := Game.current_screen
	match w:
		"screen:pick":
			return scr.get("pick") if scr != null else null
		"career:focus":
			return str(c.training) if c != null else ""
		"career:gameplan":
			return c.gameplan if c != null else -1
		"career:pins":
			if c == null:
				return 0
			var n := 0
			for r in c.market:
				if bool((r as Dictionary).get("pin", false)):
					n += 1
			return n
	return null

# ------------------------------------------------------------------ the box
func _build(paused: bool) -> void:
	for n in [box, pill]:
		if is_instance_valid(n):
			n.queue_free()
	box = null
	pill = null
	shown_step = step
	shown_paused = paused
	_place_key = ""
	var s: Dictionary = steps[step]
	if paused:
		_hide_all()
		shown_step = step
		_build_pill()
		return
	box = PanelContainer.new()
	box.name = "TourBox"
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	var final := String(s.mode) == "final"
	box.add_theme_stylebox_override("panel", UI.popup_box("good" if final else "info"))
	box.custom_minimum_size = Vector2(BOX_W, 0)
	var inner := BOX_W - 2.0 * UI.POPUP_PAD_H
	var v := UI.vbox(4)
	box.add_child(v)
	var head := UI.hbox(4)
	v.add_child(head)
	var title := UI.label(String(s.title), 16, UI.GOOD if final else UI.GOLD, "big")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# (a title that fits beside STEP n/m stays one line; a longer LANGUAGE's wraps instead of being
	# cut, given its width up front so the box has its real height from the first frame)
	var room := inner - UI.text_width("STEP %d/%d" % [step + 1, steps.size()], 8, "caps") - 4.0
	if UI.text_width(String(s.title), 16, "big") > room:
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.custom_minimum_size.x = room
	else:
		title.clip_text = true
	head.add_child(title)
	var count := UI.label("STEP %d/%d" % [step + 1, steps.size()], 8, UI.DIM, "caps")
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(count)
	var body := UI.label(String(s.text), 8, UI.TEXT, "body")
	body.name = "TourText"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(inner, 0)
	v.add_child(body)
	if String(s.mode) in ["click", "do"]:
		var hint := UI.label(String(s.get("hint", "TAP THE HIGHLIGHTED PART")), 8, UI.GOLD, "caps")
		hint.name = "TourHint"
		v.add_child(hint)
	var row := UI.hbox(4)
	v.add_child(row)
	var ex := UI.button(_exit_label(), _exit, "ghost", 0, 18)
	ex.name = "TourExit"
	row.add_child(ex)
	row.add_child(UI.spacer(0, 0, true))
	if _back_to() >= 0:
		var back := UI.button("BACK", _back, "normal", 40, 18)
		back.name = "TourBack"
		row.add_child(back)
	if String(s.mode) in ["next", "intro", "pass"]:
		var nx := UI.button("NEXT", _next, "primary", 48, 18)
		nx.name = "TourNext"
		row.add_child(nx)
	elif final:
		var fin := UI.button("FINISH", _complete, "primary", 64, 18)
		fin.name = "TourFinish"
		row.add_child(fin)
	add_child(box)
	box.visible = true
	if final:
		Sfx.play("levelup")

func _build_pill() -> void:
	pill = PanelContainer.new()
	pill.name = "TourPaused"
	pill.mouse_filter = Control.MOUSE_FILTER_STOP
	pill.add_theme_stylebox_override("panel", UI.popup_box("info", UI.POPUP_FILL, 6, 3))
	var h := UI.hbox(6)
	pill.add_child(h)
	var l := UI.label("TUTORIAL PAUSED", 8, UI.GOLD, "caps")
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	var res := UI.button("RESUME", _resume, "primary", 0, 18)
	res.name = "TourResume"
	h.add_child(res)
	var ex := UI.button(_exit_label(), _exit, "ghost", 0, 18)
	ex.name = "TourExit"
	h.add_child(ex)
	add_child(pill)
	pill.reset_size()
	var vs := get_viewport_rect().size
	pill.position = Vector2(floorf((vs.x - pill.get_combined_minimum_size().x) * 0.5), 26.0)

# ------------------------------------------------------------------ layout, every frame
func _layout(s: Dictionary) -> void:
	var vs := get_viewport_rect().size
	var rects := _rects(String(s.target))
	has_hole = not rects.is_empty() and String(s.mode) != "final"
	parts_now = rects
	if has_hole:
		var u: Rect2 = rects[0]
		for r in rects:
			u = u.merge(r)
		hole = u.grow(HOLE_PAD).intersection(Rect2(Vector2.ZERO, vs))
		hole = Rect2(hole.position.floor(), hole.size.ceil())
		has_hole = hole.size.x > 2.0 and hole.size.y > 2.0
	var h := hole if has_hole else Rect2(vs * 0.5, Vector2.ZERO)
	var parts := [Rect2(0, 0, vs.x, h.position.y), Rect2(0, h.end.y, vs.x, vs.y - h.end.y),
		Rect2(0, h.position.y, h.position.x, h.size.y), Rect2(h.end.x, h.position.y, vs.x - h.end.x, h.size.y)]
	if not has_hole:
		parts = [Rect2(Vector2.ZERO, vs), Rect2(), Rect2(), Rect2()]
	for i in 4:
		var b: ColorRect = blockers[i]
		var r: Rect2 = parts[i]
		b.position = r.position
		b.size = r.size
		b.visible = r.size.x > 0.0 and r.size.y > 0.0
	var passes := String(s.mode) in ["click", "do", "pass"]
	lid.visible = has_hole and not passes
	if lid.visible:
		lid.position = hole.position
		lid.size = hole.size
	deco.visible = has_hole
	deco.queue_redraw()
	if box == null:
		return
	box.visible = true
	var bs := box.get_combined_minimum_size()
	var key := "%s|%s|%s|%s" % [str(hole) if has_hole else "-", str(bs), str(vs), step]
	if key != _place_key:
		_place_key = key
		box.size = bs
		box.position = _place(bs, vs)

func _place(bs: Vector2, vs: Vector2) -> Vector2:
	var lo := Vector2(EDGE, EDGE)
	var hi := (vs - bs - Vector2(EDGE, EDGE)).max(lo)
	if not has_hole:
		box_side = ""
		return ((vs - bs) * 0.5).floor()
	var c := hole.get_center()
	var tries := [["below", Vector2(c.x - bs.x * 0.5, hole.end.y + GAP)], ["above", Vector2(c.x - bs.x * 0.5, hole.position.y - GAP - bs.y)],
		["right", Vector2(hole.end.x + GAP, c.y - bs.y * 0.5)], ["left", Vector2(hole.position.x - GAP - bs.x, c.y - bs.y * 0.5)]]
	var keep := hole.grow(GAP - 3.0)
	for tr in tries:
		var p: Vector2 = (tr[1] as Vector2).clamp(lo, hi).floor()
		if not Rect2(p, bs).intersects(keep):
			box_side = String(tr[0])
			return p
	var best := lo
	var best_score := INF
	var y := lo.y
	while y <= hi.y:
		var x := lo.x
		while x <= hi.x:
			var r := Rect2(Vector2(x, y), bs)
			var cover := 0.0
			for pr in parts_now:
				cover += r.intersection((pr as Rect2).grow(3.0)).get_area()
			var score := cover * 1000.0 + r.get_center().distance_to(c)
			if score < best_score:
				best_score = score
				best = Vector2(x, y)
			x += 6.0
		y += 6.0
	box_side = "over"
	return best.floor()

const ARROW := ["..ooo..", "..o#o..", "ooo#ooo", "o#####o", ".o###o.", "..o#o..", "...o..."]

func _draw_deco() -> void:
	if not has_hole:
		return
	var pulse := 0.75 + 0.25 * sin(t * 5.0) if Juice.enabled() else 1.0
	var col := Color(UI.GOLD, pulse)
	var f := hole.grow(2.0)
	for r in [Rect2(f.position, Vector2(f.size.x, 2)), Rect2(f.position.x, f.end.y - 2, f.size.x, 2),
			Rect2(f.position, Vector2(2, f.size.y)), Rect2(f.end.x - 2, f.position.y, 2, f.size.y)]:
		deco.draw_rect(r, col)
	# a tap mark on a step you press through
	var s: Dictionary = steps[step]
	if String(s.mode) in ["click", "do"]:
		var k := fposmod(t * 1.4, 1.0)
		# (on the part to press when the step names one, else the highlight's middle)
		var tap := _rects(String(s.get("tap", "")))
		var cc := ((tap[0] as Rect2).get_center() if not tap.is_empty() else hole.get_center()).round()
		var rr := int(3.0 + 7.0 * k) if Juice.enabled() else 5
		PoolArt.draw_ellipse_ring(deco, cc, rr, rr, Color(UI.GOLD, 1.0 - k), 1)
		deco.draw_rect(Rect2(cc - Vector2(1, 1), Vector2(3, 3)), UI.GOLD)
	var bob := roundf(absf(sin(t * 6.0)) * 2.0) if Juice.enabled() else 0.0
	var side := box_side
	if side == "over" and box != null and hole.encloses(box.get_rect()):
		return
	if side == "over" and box != null:
		# (a box squeezed against the highlight: point from the side it mostly sits on)
		var bc := box.get_rect().get_center()
		if bc.x > hole.end.x:
			side = "right"
		elif bc.x < hole.position.x:
			side = "left"
	if side in ["", "over"]:
		side = "above" if hole.position.y > 18.0 else "below"
	var span := ARROW.size() * ARROW_PX
	var bx := clampf(box.get_rect().get_center().x if box != null else hole.get_center().x, hole.position.x + 8.0, maxf(hole.position.x + 8.0, hole.end.x - 8.0))
	var by := clampf(box.get_rect().get_center().y if box != null else hole.get_center().y, hole.position.y + 7.0, maxf(hole.position.y + 7.0, hole.end.y - 7.0))
	match side:
		"below":
			_arrow(Vector2(floorf(bx - span * 0.5), f.end.y + 1 + bob), "up")
		"above":
			_arrow(Vector2(floorf(bx - span * 0.5), f.position.y - 1 - span - bob), "down")
		"right":
			_arrow(Vector2(f.end.x + 1 + bob, floorf(by - span * 0.5)), "left")
		"left":
			_arrow(Vector2(f.position.x - 1 - span - bob, floorf(by - span * 0.5)), "right")

func _arrow(at: Vector2, dir: String) -> void:
	var n := ARROW.size()
	for yy in n:
		var row: String = ARROW[yy]
		for xx in row.length():
			var ch := row[xx]
			if ch == ".":
				continue
			var p := Vector2(xx, yy)
			match dir:
				"up":
					p = Vector2(xx, n - 1 - yy)
				"left":
					p = Vector2(n - 1 - yy, xx)
				"right":
					p = Vector2(yy, xx)
			deco.draw_rect(Rect2(at + p * ARROW_PX, Vector2(ARROW_PX, ARROW_PX)), UI.GOLD if ch == "#" else UI.INK)

# ------------------------------------------------------------------ what a step points at
## The target's rects on screen, read from the live screen every frame (screens rebuild their
## nodes). Empty: no hole (the box is centred).
func _rects(target: String) -> Array:
	var scr := Game.current_screen
	if scr == null or target == "":
		return []
	var out: Array = []
	for part in target.split("|"):
		out += _rects_one(scr, String(part))
	return out

func _rects_one(scr: Control, target: String) -> Array:
	match target:
		"standings":
			var door := _find("HubDoor")
			return [] if door == null else _rect_of(door.get_parent().get_child(0))
		"schedule":
			var path := _find("SeasonPath")
			return [] if path == null else _rect_of(path.get_parent().get_parent())
		"hub_door":
			return _rect_of(_find("HubDoor")) + _rect_of(_find("HubTabFace"))
		"back":
			var hl = scr.get("header_left")
			if hl is Node:
				for ch in (hl as Node).get_children():
					if ch is BaseButton and (ch as Control).visible:
						return _rect_of(ch)
			return []
		"@status":
			var hr = scr.get("header_right")
			return _rect_of(hr) if hr is Control else []
		"body":
			var bd = scr.get("body")
			if bd is Control:
				var r := (bd as Control).get_global_rect().intersection(Rect2(Vector2.ZERO, get_viewport_rect().size))
				return [r] if r.size.x > 0.0 and r.size.y > 0.0 else []
			return []
		"rcard":
			for k in ["Spot_cf", "Spot_pt", "Spot_lw", "Spot_lf", "Spot_rw", "Spot_rf"]:
				var n := _find(k)
				if n != null and n is BaseButton:
					return _rect_of(n)
			return []
		"t_focus", "t_intensity":
			var panels := _find("Panels")
			if panels == null or panels.get_child_count() < 2:
				return []
			return _rect_of(panels.get_child(0 if target == "t_focus" else 1))
		"t_recovery":
			var panels := _find("Panels")
			if panels == null:
				return []
			for b in panels.find_children("*", "Button", true, false):
				if (b as Button).text == Training.FOCI.recovery.name:
					return _rect_of(b)
			return []
		"t_focus_other":
			# (a focus you haven't picked, for PICK A FOCUS's tap mark)
			var panels := _find("Panels")
			if panels == null or panels.get_child_count() == 0 or Game.career == null:
				return []
			var cur: String = Training.FOCI[Game.career.training.focus].name
			for b in panels.get_child(0).find_children("*", "Button", true, false):
				if (b as Button).text != cur:
					return _rect_of(b)
			return []
		"t_summary":
			var sm := _find("Summary")
			return [] if sm == null or sm.get_child_count() == 0 else _rect_of(sm.get_child(0))
	if target.ends_with("*+"):
		var out: Array = []
		for n in _find_prefix(target.trim_suffix("*+"), true):
			out += _rect_of(n)
		return out
	if target.ends_with("*"):
		var list := _find_prefix(target.trim_suffix("*"), false)
		return [] if list.is_empty() else _rect_of(list[0])
	return _rect_of(_find(target))

## The first VISIBLE node named `nm` (a screen can keep a hidden one of the same name: the home
## screen's stock header has its own Polo Points chip).
func _find(nm: String) -> Control:
	for n in Game.current_screen.find_children(nm, "Control", true, false):
		if (n as Control).is_visible_in_tree():
			return n
	return null

func _find_prefix(pre: String, all: bool) -> Array:
	var out: Array = []
	var vs := Rect2(Vector2.ZERO, get_viewport_rect().size)
	for n in Game.current_screen.find_children(pre + "*", "Control", true, false):
		var c := n as Control
		if c.is_visible_in_tree() and c.get_global_rect().intersects(vs) and c.get_global_rect().size.x > 0.0:
			out.append(c)
			if not all:
				break
	return out

func _rect_of(n: Node) -> Array:
	if n == null or not n is Control or not (n as Control).is_visible_in_tree():
		return []
	var r := (n as Control).get_global_rect().intersection(Rect2(Vector2.ZERO, get_viewport_rect().size))
	return [r] if r.size.x > 0.0 and r.size.y > 0.0 else []
