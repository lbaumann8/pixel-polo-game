class_name LearnWP
extends RefCounted
## LEARN WP: the learning academy (the title screen's LEARN WP, the learn_wp hub screen). One list
## of every lesson, in two categories, and the way in and out of each:
##
##   HOW TO PLAY       gameplay lessons, played on the real match engine (LessonScreen, Lesson,
##                     LessonDrills): passing, counters, shooting, goalkeeping, exclusions, 6 on 5
##                     and the four defensive drops.
##   LEARN THE MENUS   guided walkthroughs of the real screens (LearnTour), run on a throwaway
##                     practice career inside Game's sandbox (nothing saved, nothing bought), plus
##                     the match HUD (a LessonScreen lesson).
##
## Ids are permanent: LearnProgress keeps finished lessons by id (Store.learn_done), so an id is
## never renamed or reused. HOW TO PLAY's lessons unlock in order (IN_ORDER, enforced by the hub);
## the menu walkthroughs can be played in any order. Any lesson replays as often as you like; only the
## first finish of each pays LearnProgress's +2 Polo Points. (2026-11-18 the 25 menu walkthroughs
## were merged into 15, each keeping its first lesson's id; the retired ids ui_dynasty, ui_player,
## ui_prospect, ui_scout, ui_standings, ui_postgame, ui_records, ui_awards, ui_facilities and
## ui_visual are never reused, and old saves' finishes of them simply no longer count. 2026-11-22: the
## GAME DAY (ui_pregame) and SEASON REVIEW (ui_season) walkthroughs were removed, then NEWS, RECORDS & AWARDS (ui_news), PROGRAM &
## FACILITIES (ui_program), SHOP & UPGRADES (ui_shop), SETTINGS (ui_settings) and SCHOOL
## SELECTION (ui_school); also never reused.)

const WP := "wp"
const UI_CAT := "ui"
const CATEGORIES := [WP, UI_CAT]
const CAT_NAMES := {WP: "HOW TO PLAY", UI_CAT: "LEARN THE MENUS"}
const CAT_LINES := {WP: "PLAY IT IN THE POOL: CONTROLS, RULES AND DEFENSES", UI_CAT: "EVERY SCREEN OF YOUR DYNASTY, STEP BY STEP"}

## Every lesson, in each category's order. kind: "play" (LessonScreen) or "tour" (LearnTour).
## learned: the completion card's line.
const LESSONS := [
	# ---- HOW TO PLAY
	{"id": "pass", "cat": WP, "kind": "play", "title": "PASSING",
		"desc": "Tap a teammate to pass. Find the open man, read the passing lanes and keep the ball away from defenders.",
		"learned": "YOU'VE LEARNED HOW TO MOVE THE BALL AND FIND OPEN TEAMMATES!"},
	{"id": "shoot", "cat": WP, "kind": "play", "title": "SHOOTING",
		"desc": "Pull the shooting stick back, aim and let go. Learn shot power, picking corners and beating shot blockers.",
		"learned": "YOU'VE LEARNED HOW TO AIM, POWER AND FINISH YOUR SHOTS!"},
	{"id": "keeper", "cat": WP, "kind": "play", "title": "GOALKEEPER BLOCKING",
		"desc": "Their shots are yours to stop. Read the shooter and tap the right side of your goal at the right moment.",
		"learned": "YOU'VE LEARNED HOW TO READ SHOTS AND MAKE SAVES IN GOAL!"},
	{"id": "counter", "cat": WP, "kind": "play", "title": "COUNTERATTACK",
		"desc": "Win the ball and go! Lead your swimmers into open water and finish the break before the defense gets back.",
		"learned": "YOU'VE LEARNED HOW TO RUN AND FINISH A COUNTERATTACK!"},
	{"id": "excl", "cat": WP, "kind": "play", "title": "EXCLUSIONS",
		"desc": "Fouls, exclusions and penalties: what each one is, how your center draws them and why three exclusions put a player out.",
		"learned": "YOU'VE LEARNED HOW EXCLUSIONS HAPPEN AND HOW TO DRAW THEM!"},
	{"id": "six_five", "cat": WP, "kind": "play", "title": "6-ON-5",
		"desc": "The power play. Move the ball around the 4-2 to find the open shot, then defend one a man down.",
		"learned": "YOU'VE LEARNED HOW TO ATTACK AND DEFEND A 6-ON-5!"},
	{"id": "m_drop", "cat": WP, "kind": "play", "title": "M-DROP",
		"desc": "X3 collapses onto the center while X2 and X4 split the lanes. Learn when to call it and where it leaks.",
		"learned": "YOU'VE LEARNED HOW THE M-DROP PROTECTS THE CENTER!"},
	{"id": "drop_34", "cat": WP, "kind": "play", "title": "3-4 DROP",
		"desc": "Two pistons, X3 and X4, take turns dropping onto the center while both wings stay pressed.",
		"learned": "YOU'VE LEARNED HOW THE 3-4 DROP'S PISTONS WORK!"},
	{"id": "drop_45", "cat": WP, "kind": "play", "title": "4-5 DROP",
		"desc": "X4 and X5 both collapse: one fronts the center, the other helps beside him. The left side gives way.",
		"learned": "YOU'VE LEARNED HOW THE 4-5 DROP COLLAPSES ON THE CENTER!"},
	{"id": "drop_5", "cat": WP, "kind": "play", "title": "5 DROP",
		"desc": "X5 fronts the center and the whole perimeter sags in around him. Strong inside, but it gives up outside looks.",
		"learned": "YOU'VE LEARNED HOW THE 5 DROP SAGS IN TO PROTECT THE CENTER!"},
	# ---- LEARN THE MENUS
	{"id": "ui_menu", "cat": UI_CAT, "kind": "tour", "title": "MAIN MENU",
		"desc": "Continue your dynasty, start a new one, find the Game Guide and Settings, and come back here to learn.",
		"learned": "YOU KNOW YOUR WAY AROUND THE MAIN MENU!"},
	{"id": "ui_hud", "cat": UI_CAT, "kind": "play", "title": "MATCH HUD & CONTROLS",
		"desc": "The scoreboard, shot clock, shooting stick, DRIVE, CALL DROP, PAUSE and SIM: everything on screen in a game.",
		"learned": "YOU CAN READ EVERY PART OF THE MATCH SCREEN!"},
	{"id": "ui_hub", "cat": UI_CAT, "kind": "tour", "title": "HOME SCREEN & DYNASTY HUB",
		"desc": "Your season's home (standings, schedule, team card and every part of your program) and the Dynasty Hub's eight doors behind your team card.",
		"learned": "YOU KNOW YOUR WAY AROUND YOUR HOME SCREEN AND DYNASTY HUB!"},
	{"id": "ui_roster", "cat": UI_CAT, "kind": "tour", "title": "ROSTER & PLAYERS",
		"desc": "Your starting seven and bench as player cards, then everything about one player: stars and potential, attributes, XP, upgrades and stats.",
		"learned": "YOU'VE LEARNED HOW TO READ YOUR ROSTER AND YOUR PLAYERS!"},
	{"id": "ui_training", "cat": UI_CAT, "kind": "tour", "title": "TRAINING",
		"desc": "Pick this week's focus and intensity: how practice earns XP, how injuries risk rises and how recovery heals.",
		"learned": "YOU'VE LEARNED HOW TRAINING DEVELOPS YOUR PLAYERS!"},
	{"id": "ui_recruit", "cat": UI_CAT, "kind": "tour", "title": "RECRUITING",
		"desc": "The recruiting market: prices, signing up to four a season, refreshes, your projected roster, and scouting and pinning a prospect.",
		"learned": "YOU'VE LEARNED HOW TO SCOUT, PIN AND RECRUIT FUTURE STARS!"},
	{"id": "ui_coaching", "cat": UI_CAT, "kind": "tour", "title": "COACHING & SCOUTING",
		"desc": "Choose your defensive drop and read its playbook, then scout your next opponent's roster and ratings before the game.",
		"learned": "YOU'VE LEARNED HOW TO SCOUT AND SET YOUR GAMEPLAN!"},
]

## The lesson the hub had selected (kept while you're in a lesson and back).
static var selected := "pass"
static var category := WP
const TRAINING_TOUR := "ui_training"
static var return_to := ""        # a walkthrough started from the dynasty (offer_training_tour): the screen it goes back to
static var return_history: Array = []   # ...and the screen history to put back with it

static func ids() -> Array:
	return LESSONS.map(func(l): return String(l.id))

static func lesson(id: String) -> Dictionary:
	for l in LESSONS:
		if String(l.id) == id:
			return l
	return {}

static func in_category(cat: String) -> Array:
	return LESSONS.filter(func(l): return String(l.cat) == cat)

## IN THIS TUTORIAL (the hub): a lesson's parts, short. A gameplay lesson's PART names, a
## walkthrough's step titles (not its welcome or its last box), each once, at most eight.
static func outline(id: String) -> Array:
	var out: Array = []
	var l := lesson(id)
	if String(l.get("kind", "")) == "play":
		for st in Lesson.steps(id):
			var p := String(st.get("part", ""))
			var colon := p.find(": ")
			if colon >= 0:
				p = p.substr(colon + 2)
			if p != "" and not p in out:
				out.append(p)
	else:
		for st in LearnTour.STEPS.get(id, []):
			if String(st.mode) in ["intro", "final"]:
				continue
			var tt := String(st.title)
			if not tt in out:
				out.append(tt)
	return out.slice(0, 8)

## Categories taken in order: each lesson stays locked until the one before it is done.
const IN_ORDER := [WP]

## Can lesson `id` be started from the hub? A done lesson always can (replays); in an IN_ORDER
## category a lesson opens once the lesson before it is done.
static func unlocked(id: String) -> bool:
	return locked_by(id) == ""

## The lesson that must be finished before `id` opens ("" when `id` is open).
static func locked_by(id: String) -> String:
	var l := lesson(id)
	if l.is_empty() or LearnProgress.done(id) or not String(l.cat) in IN_ORDER:
		return ""
	var list := in_category(String(l.cat))
	for i in list.size():
		if String(list[i].id) == id:
			if i == 0:
				return ""
			var prev := String(list[i - 1].id)
			return "" if LearnProgress.done(prev) else prev
	return ""

static func title(id: String) -> String:
	return String(lesson(id).get("title", id))

## The lesson after `id`: the next in its category, then the first one not done anywhere. "" none.
static func next_of(id: String) -> String:
	var l := lesson(id)
	if l.is_empty():
		return ""
	var list := in_category(String(l.cat))
	for i in list.size():
		if String(list[i].id) == id and i + 1 < list.size():
			return String(list[i + 1].id)
	for m in LESSONS:
		if not LearnProgress.done(String(m.id)) and String(m.id) != id:
			return String(m.id)
	return ""

# ------------------------------------------------------------------ in and out
## Starts lesson `id`: a gameplay lesson's pool, or a walkthrough on the real screens.
static func start(id: String) -> void:
	var l := lesson(id)
	if l.is_empty():
		return
	selected = id
	category = String(l.cat)
	if String(l.kind) == "play":
		Game.goto("lesson", {"id": id}, false)
	else:
		LearnTour.start(id)

## The lesson's success conditions are met: the walkthrough and its practice career are gone,
## the completion is recorded (and any reward paid, in the same save), then the completion screen.
static func finish(id: String) -> void:
	LearnTour.stop()
	Game.end_sandbox()
	var res := LearnProgress.complete(id)
	Sfx.crowd(0.0)
	if return_to != "":
		# (started from the dynasty: the completion card's NEXT goes back there, via return_home)
		Game.goto("learn_done", {"id": id, "result": res, "home": true}, false)
		return
	Game.history = ["title"]
	Game.goto("learn_done", {"id": id, "result": res}, false)

## Out of a lesson before it's done: nothing is recorded, back to the hub on that lesson
## (or, started from the dynasty, back there: TUTORIAL SKIPPED).
static func leave(id: String) -> void:
	LearnTour.stop()
	Game.end_sandbox()
	Sfx.crowd(0.0)
	if return_to != "":
		Game.toast("TUTORIAL SKIPPED")
		return_home()
		return
	selected = id if id != "" else selected
	Game.history = ["title"]
	Game.goto("learn_wp", {}, false)

# ------------------------------------------------------------------ from the dynasty
## THE FIRST TAP ON INJURY ACTIVE: ADJUST PRACTICE? (hub): once per player (Game.settings.injury_tour),
## the TRAINING walkthrough (ui_training) plays before Training opens. SKIP leaves it at once; FINISH
## completes it like any lesson (LearnProgress: +2 Polo Points, once ever), and either way you land on
## your own dynasty's Training. Not offered if that lesson is already done. True: the walkthrough began.
static func offer_training_tour() -> bool:
	if bool(Game.settings.get("injury_tour", false)) or Game.sandbox or Game.career == null:
		return false
	Game.settings.injury_tour = true
	if not Game.test_mode:
		Game.save_settings()   # (before the sandbox: end_sandbox puts these settings back)
	if LearnProgress.done(TRAINING_TOUR) or not LearnTour.STEPS.has(TRAINING_TOUR):
		return false
	Game.save_career()
	return_to = "training"
	return_history = Game.history.duplicate()
	if Game.current_name != "" and (return_history.is_empty() or return_history.back() != Game.current_name):
		return_history.append(Game.current_name)
	start(TRAINING_TOUR)
	return true

## Out of a dynasty-started walkthrough (the sandbox already ended): to its screen, with the
## screen history it left (Back from Training is the hub again).
static func return_home() -> void:
	var to := return_to if return_to != "" else "hub"
	Game.history = return_history.duplicate()
	return_to = ""
	return_history = []
	Game.goto(to, {}, false)

# ------------------------------------------------------------------ the practice career
## A throwaway dynasty for the UI walkthroughs (Game.begin_sandbox): a fixed school and seed, a
## couple of weeks already played so the screens have results, news, standings and awards to show,
## every upgrade spent (no screen is forced open), nothing queued. Never saved.
const PRACTICE_SCHOOL := "CULA"
const PRACTICE_SEED := 20260
const PRACTICE_WEEKS := 2

static func practice_career() -> Career:
	var keep := Difficulty.new_career_pick
	var c := Career.new_game(PRACTICE_SCHOOL, "Pat", "Learner", PRACTICE_SEED)
	Difficulty.new_career_pick = keep   # (the New Career screen's pick stays as it was)
	c.sandbox = true
	c.queue.clear()
	var weeks := 0
	var guard := 40
	while weeks < PRACTICE_WEEKS and guard > 0 and c.phase == "season":
		guard -= 1
		if c.has_game():
			c.sim_my_game()
			c.close_postgame()
			weeks += 1
		else:
			c.sim_week_without_me()
			c.end_week()
	tidy(c)
	return c

## Nothing waiting in the practice career: upgrades spent, the queue and postgame cleared.
static func tidy(c: Career) -> void:
	for p in c.upgrades_due():
		Development.ai_spend(p)
	c.queue.clear()
