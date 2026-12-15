class_name Drill
extends RefCounted
## One step of a LEARN WP gameplay lesson, played on the match engine (DrillFlow, LessonScreen):
## it decides who's in the water for each rep, what (if anything) it does by itself, and counts
## what you get right. Everything else (passing, swimming, shooting, the keepers, the defensive
## AI, fouls and exclusions) is the real game's. The lessons' drills are LessonDrills' classes.
##
## A drill is played one of three ways (LessonScreen):
##   demo   it plays itself (demo = true): the screen takes no game input; `complete` ends the demo
##   do     you play it: `complete` when you've done what it asks; `failed` (+ fail_text) offers a
##          retry of this step only
##   frozen an explanation's scene: set up, held still behind the lesson's card

var id := ""
var level := Difficulty.BASELINE   # the difficulty the drill is played at (EASY: the game as first tuned)
var passing := true        # a tap passes
var shooting := false      # the shooting stick shoots
var calls := false         # CALL DROP is on the screen (your defence)
var dives := true          # your taps in goal dive (your defence)
var demo := false          # it plays itself
var demo_keeper := -1.0    # a demo's keeper: the bot at this skill (MatchFlow.auto_keeper); -1: you
var complete := false
var failed := false
var fail_text := ""
var reset_in := -1.0       # seconds to a fresh rep the drill has asked for (-1: none)
var rng := RandomNumberGenerator.new()
var seen := {}             # every event of the drill's, counted ("exclusion", "end:goal"...): the tests read it

# ------------------------------------------------------------------ what a lesson fills in
## The line at the top of the screen.
func instruction() -> String:
	return ""

## The counts under it ("PASSES: 3 / 5").
func progress() -> String:
	return ""

## Which side of the ball you're on: MatchFlow.Phase.ATTACK or DEFENSE.
func phase() -> int:
	return MatchFlow.Phase.ATTACK

## Set up a rep: flow.attack() or flow.defend(), then strip() it to the drill.
func start(_flow: DrillFlow) -> void:
	pass

## The play's events (Play.events), after the screen has seen them.
func on_event(_flow: DrillFlow, _e: Dictionary) -> void:
	pass

## A pass you just threw (the ball's left the hand, the receiver as he was at the release).
func thrown(_flow: DrillFlow) -> void:
	pass

## A shot you just released: `power_k` is the pull's strength 0..1 (AimGuide.power_t: white under a
## third, yellow under two thirds, red-orange above).
func shot(_flow: DrillFlow, _power_k: float) -> void:
	pass

## You tapped to dive (your keeper drills): KeeperDive.LEFT, CENTRE or RIGHT.
func dived(_side: int) -> void:
	pass

## Their man on the ball (your defence): true if the drill threw or is holding it, false to leave
## it to MatchFlow's attack (its brain, as in a match).
func their_throw(_flow: DrillFlow, _dt: float) -> bool:
	return false

## A rep's possession is over (its banner shown): true to start the next rep (the default), false
## when the drill has carried on itself.
func rep_over(_flow: DrillFlow) -> bool:
	return true

## Every frame of play. Lessons call super() for the asked-for reset.
func tick(flow: DrillFlow, dt: float) -> void:
	if reset_in >= 0.0:
		reset_in -= dt
		if reset_in < 0.0:
			flow.start_rep()

## The teaching marks over the pool, every frame (LessonScreen draws them): a list of
##   {k: "ring", s: Swimmer, col, label?}          a circle round a swimmer (and a word over him)
##   {k: "arrow", from: Vector2, to: Vector2, col} an arrow on the water (pool metres)
##   {k: "lane", from, to, ok: bool}               a passing lane: green open, red with an X: risky
##   {k: "spot", at: Vector2, col, label?}         a pulsing target on the water
##   {k: "goal", side: KeeperDive side, col, label?}  one of your keeper's tap zones (KeeperDive.zone_rects)
##   {k: "aim", y0: float, y1: float, col, label?} a stretch of the goal line to shoot at
func marks(_flow: DrillFlow) -> Array:
	return []

## The scene's been run a moment to settle (LessonScreen, before an explanation's card): a drill
## that poses someone (a blocker's arm up) puts him back in his pose.
func settled(_flow: DrillFlow) -> void:
	pass

## A demo's hand on the shooting stick: the knob (ShotStick px from rest) it's pulled back to this
## frame, or null (no hand on it: the knob springs back). LessonScreen shows it on the real stick.
func demo_knob(_flow: DrillFlow) -> Variant:
	return null

## Which control the step is about, lit on the screen: "stick", "drop", "goal" or "".
func focus() -> String:
	return ""

# ------------------------------------------------------------------ helpers
## A fresh rep in `secs` (the progress is kept).
func reset_after(secs: float) -> void:
	if reset_in < 0.0:
		reset_in = secs

## The step failed: the screen offers TRY AGAIN (this step only, nothing before it).
func fail(text: String) -> void:
	if not complete:
		failed = true
		fail_text = text

## Strips a possession down to the drill: only the attackers tagged in `keep`, none of the
## defenders, the keeper in his goal or out of the water. The ball goes to `holder_tag` (or the
## first man left).
static func strip(p: Play, keep: Array, keeper_in: bool, holder_tag: String = "") -> Swimmer:
	return strip_to(p, keep, [], keeper_in, holder_tag)

## The same, keeping the defenders guarding the tags in `keep_def` (their Swimmer.dtag).
static func strip_to(p: Play, keep: Array, keep_def: Array, keeper_in: bool, holder_tag: String = "") -> Swimmer:
	for a in p.attackers.duplicate():
		if not a.tag in keep:
			p.attackers.erase(a)
	for d in p.defenders.duplicate():
		if not d.dtag in keep_def:
			p.defenders.erase(d)
	p.keeper_in = keeper_in
	p.shot_clock = INF     # no shot clock in a drill
	var h: Swimmer = p.attackers[0]
	for a in p.attackers:
		if a.tag == holder_tag:
			h = a
	p.give_ball(h)
	return h

## Puts `s` at `at`, settled there: it's his spot, and he's not swimming anywhere.
static func place(s: Swimmer, at: Vector2) -> void:
	s.pos = at
	s.home = at
	s.target = at
	s.vel = Vector2.ZERO
	s.facing = 1.0

static func by_tag(list: Array, tag: String) -> Swimmer:
	for s in list:
		if (s as Swimmer).tag == tag:
			return s
	return null
