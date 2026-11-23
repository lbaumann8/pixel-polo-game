class_name Lesson
extends RefCounted
## A LEARN WP gameplay lesson's script (LessonScreen plays it): its steps in order, each one
##   info  an explanation card over a scene held still (NEXT when you're ready)
##   demo  the drill plays itself, marks and arrows on the water (then WATCH AGAIN or NEXT)
##   do    you play it: it moves on by itself once you've done what it asks; a fail is TRY AGAIN
##         (that step only)
## and the stage it belongs to (INTRODUCTION, DEMONSTRATION, GUIDED PRACTICE, CHALLENGE). A step's
## `make` builds its drill fresh each time it starts; an info step with `keep` explains over the
## scene the last step left on the water. `legend` adds a small key to a card ("power": the shot
## dots' colours); `hud` lists the match HUD parts an info card lights (the HUD lesson).
##
## Every word here describes the game as it plays (Play, DefenseFormation, ManDownZone, MatchFlow):
## when a mechanic changes, its lesson changes with it.

const INTRO := "INTRODUCTION"
const DEMO := "DEMONSTRATION"
const GUIDED := "GUIDED PRACTICE"
const CHALLENGE := "CHALLENGE"

## A drill of class `cls` with `props` set on it, made fresh every time it's called.
static func mk(cls, props: Dictionary = {}) -> Callable:
	return func() -> Drill:
		var d: Drill = cls.new()
		for k in props:
			d.set(k, props[k])
		return d

static func info(stage: String, part: String, title: String, text: String, make: Variant = null, extra: Dictionary = {}) -> Dictionary:
	var s := {"t": "info", "stage": stage, "part": part, "title": title, "text": text}
	if make is Callable:
		s["make"] = make
	else:
		s["keep"] = true
	s.merge(extra)
	return s

static func demo(part: String, title: String, text: String, make: Callable) -> Dictionary:
	return {"t": "demo", "stage": DEMO, "part": part, "title": title, "text": text, "make": make}

static func task(stage: String, part: String, title: String, make: Callable) -> Dictionary:
	return {"t": "do", "stage": stage, "part": part, "title": title, "make": make}

static func steps(id: String) -> Array:
	match id:
		"pass":
			return _passing()
		"counter":
			return _counter()
		"shoot":
			return _shooting()
		"keeper":
			return _keeper()
		"excl":
			return _exclusions()
		"six_five":
			return _six_five()
		"m_drop":
			return _drop(DefenseFormation.F.M_DROP)
		"drop_34":
			return _drop(DefenseFormation.F.THREE_FOUR)
		"drop_45":
			return _drop(DefenseFormation.F.FOUR_FIVE)
		"drop_5":
			return _drop(DefenseFormation.F.FIVE_DROP)
		"ui_hud":
			return _hud()
	return []

# ------------------------------------------------------------------ PASSING
static func _passing() -> Array:
	var D := LessonDrills.Passes
	var two := ["3", "4"]
	return [
		info(INTRO, "PART 1: BASIC PASSING", "PASSING",
			"Passing moves the ball faster than anyone can swim. Tap a teammate and the ball goes straight to him, wherever he is.",
			mk(D, {"keep": two, "target_tag": "*"})),
		demo("PART 1: BASIC PASSING", "WATCH A PASS",
			"A tap on a teammate sends the ball to him. The gold ring shows who it's going to.",
			mk(D, {"keep": two, "route": ["4", "3", "4"], "need": 3, "demo": true})),
		task(GUIDED, "PART 1: BASIC PASSING", "YOUR TURN",
			mk(D, {"keep": two, "need": 3, "target_tag": "*", "text": "TAP YOUR TEAMMATE (RINGED GOLD) TO PASS HIM THE BALL"})),
		info(INTRO, "PART 2: PASSING OPTIONS", "MORE OPTIONS",
			"With all six in the water, any teammate can get it. Tap a player to hit him, or tap open water to pass to that spot.",
			mk(D, {})),
		task(GUIDED, "PART 2: PASSING OPTIONS", "SPREAD IT AROUND",
			mk(D, {"need": 4, "mates": 3, "text": "PASS TO THREE DIFFERENT TEAMMATES"})),
		info(INTRO, "PART 3: PASSING LANES", "WATCH THE LANES",
			"Now the defense is in. A defender near the line of a pass can tip it or pick it off. GREEN lanes are open; RED lanes with an X run through a defender.",
			mk(D, {"defenders": true, "lanes": true})),
		info(INTRO, "PART 3: PASSING LANES", "DON'T HOLD IT",
			"Defenders press the man with the ball, and a ball held too long can be stripped. Look, pick a green lane, pass.", null),
		task(GUIDED, "PART 3: PASSING LANES", "PASS THROUGH OPEN LANES",
			mk(D, {"defenders": true, "lanes": true, "need": 2, "text": "PASS ONLY ALONG A GREEN LANE"})),
		info(CHALLENGE, "PART 4: FINAL CHALLENGE", "FINAL CHALLENGE",
			"Three passes in a row against the full defense, without losing the ball. A pick-off means TRY AGAIN.",
			mk(D, {"defenders": true, "lanes": true})),
		task(CHALLENGE, "PART 4: FINAL CHALLENGE", "THREE CLEAN PASSES",
			mk(D, {"defenders": true, "lanes": true, "need": 3, "clean": true, "text": "THREE PASSES IN A ROW, NO TURNOVERS!"})),
	]

# ------------------------------------------------------------------ COUNTERATTACK
static func _counter() -> Array:
	var L := LessonDrills.LeadPasses
	var B := LessonDrills.Break
	return [
		info(INTRO, "PART 1: THE COUNTERATTACK", "COUNTERATTACK",
			"The moment your team wins the ball (a save, a steal, a missed shot) everyone turns and races for the other goal. Beat the defense there and it's an easy chance.",
			mk(L, {})),
		demo("PART 1: THE COUNTERATTACK", "WATCH A BREAK",
			"The ball goes forward ahead of the swimmers, and the man left free shoots before the defense gets back.",
			mk(B, {"backs": 1, "demo": true})),
		info(INTRO, "PART 2: STARTING THE BREAK", "GO, GO, GO!",
			"When you win the ball the game calls BREAK! with the numbers, like 3 ON 2. The green arrows show your swimmers racing up their lanes.",
			mk(L, {})),
		info(INTRO, "PART 3: ADVANCING THE BALL", "LEAD YOUR SWIMMER",
			"Don't pass to where a swimmer is: pass to where he'll be. Tap the water 2-3 meters in front of him and he swims onto it without slowing down.", null),
		demo("PART 3: ADVANCING THE BALL", "WATCH LEAD PASSES",
			"Each pass lands just ahead of a swimmer, so the break never slows.",
			mk(L, {"demo": true, "need": 3})),
		task(GUIDED, "PART 3: ADVANCING THE BALL", "LEAD PASSES",
			mk(L, {"guide": true, "need": 2})),
		info(INTRO, "PART 3: ADVANCING THE BALL", "KEEP IT GOING FORWARD",
			"On THEIR counter they can't pass backward until all their swimmers are past halfway. Your breaks have no such rule, but every ball backward lets the defense catch up.",
			mk(L, {})),
		task(GUIDED, "PART 3: ADVANCING THE BALL", "NO MORE GOLD SPOTS",
			mk(L, {"need": 3})),
		info(INTRO, "PART 4: FINISHING THE BREAK", "FINISH IT",
			"Near the goal, pull the shooting stick back and shoot before the defense recovers. Their goalie is on his own: aim for a corner.",
			mk(B, {"backs": 0})),
		task(GUIDED, "PART 4: FINISHING THE BREAK", "SCORE ON THE BREAK",
			mk(B, {"backs": 0})),
		info(CHALLENGE, "PART 5: FINAL CHALLENGE", "FINAL CHALLENGE",
			"A real break: two of theirs are swimming back. Move it forward and score before the break is over.",
			mk(B, {"backs": 2})),
		task(CHALLENGE, "PART 5: FINAL CHALLENGE", "SCORE ON A 3 ON 2",
			mk(B, {"backs": 2})),
	]

# ------------------------------------------------------------------ SHOOTING
static func _shooting() -> Array:
	var S := LessonDrills.Shots
	var gy := Geo.GOAL_Y
	return [
		info(INTRO, "PART 1: BASIC SHOOTING", "SHOOTING",
			"The shooting stick, bottom left, is the only way to shoot. Put your finger on it, pull back, aim, and let go to fire.",
			mk(S, {"keeper": false}), {"hud": ["stick"]}),
		demo("PART 1: BASIC SHOOTING", "WATCH A SHOT",
			"Pull back and dots show the shot's path to the goal. Let go and it's away.",
			mk(S, {"keeper": false, "demo": true, "demo_aims": [[gy - 0.8, 0.7], [gy + 0.6, 0.6]]})),
		task(GUIDED, "PART 1: BASIC SHOOTING", "TAKE A SHOT",
			mk(S, {"mode": "any", "keeper": false})),
		info(INTRO, "PART 2: SHOT POWER", "SHOT POWER",
			"The further you pull back, the harder the shot, and the dots change color. A full pull is the fastest shot but the least accurate.",
			mk(S, {"keeper": true}), {"legend": "power"}),
		info(INTRO, "PART 3: AIMING", "PICK YOUR CORNER",
			"It's a slingshot: pull the stick UP to aim LOW (the bottom of the goal on screen) and DOWN to aim HIGH (the top). Corners are the hardest saves.", null),
		demo("PART 3: AIMING", "WATCH THE CORNERS",
			"One across into the far corner, one inside the near post.",
			mk(S, {"keeper": true, "demo": true, "demo_aims": [[gy - 1.1, 0.8], [gy + 1.1, 0.7]]})),
		task(GUIDED, "PART 3: AIMING", "HIT THE GOLD ZONES",
			mk(S, {"mode": "corner", "keeper": true})),
		info(INTRO, "PART 4: SHOT BLOCKERS", "WATCH FOR THE RED X",
			"Field defenders get an arm up on shots by themselves. If your aim runs into a raised arm, a RED X appears: that shot will be blocked. Move your aim until the X is gone.",
			mk(S, {"mode": "clear", "blocker": true, "keeper": true})),
		task(GUIDED, "PART 4: SHOT BLOCKERS", "SHOOT AROUND HIM",
			mk(S, {"mode": "clear", "blocker": true, "keeper": true})),
		info(CHALLENGE, "PART 5: FINAL CHALLENGE", "FINAL CHALLENGE",
			"A shot blocker and a goalie. Find a lane without the red X, pick a corner, and score.",
			mk(S, {"mode": "goal", "blocker": true, "keeper": true})),
		task(CHALLENGE, "PART 5: FINAL CHALLENGE", "SCORE!",
			mk(S, {"mode": "goal", "blocker": true, "keeper": true})),
	]

# ------------------------------------------------------------------ GOALKEEPING
static func _keeper() -> Array:
	var K := LessonDrills.Saves
	return [
		info(INTRO, "PART 1: GOALKEEPER BASICS", "YOU'RE THE GOALIE",
			"When they attack, you're in goal. Your goalie tracks the ball by himself, staying between it and the goal. The dive is yours: tap the top, middle or bottom of your goal.",
			mk(K, {})),
		demo("PART 1: GOALKEEPER BASICS", "WATCH SOME SAVES",
			"He shuffles across with the ball, then dives the moment the shot is thrown.",
			mk(K, {"demo": true})),
		info(INTRO, "PART 1: GOALKEEPER BASICS", "TIMING",
			"He's only at full stretch for a moment. Tap too early and he's falling back; too late and the ball's past him. Tap as the shooter's arm comes through.", null),
		task(GUIDED, "PART 2: LEFT-SIDE BLOCKS", "DIVE LEFT",
			mk(K, {"zones": [KeeperDive.LEFT], "need": 2, "guide": true})),
		task(GUIDED, "PART 3: RIGHT-SIDE BLOCKS", "DIVE RIGHT",
			mk(K, {"zones": [KeeperDive.RIGHT], "need": 2, "guide": true})),
		info(INTRO, "PART 4: READING SHOTS", "READ THE SHOOTER",
			"Now he can shoot anywhere. Watch his arm and the ball, then tap that third of the goal. A shot at the middle: tap the middle to block it.",
			mk(K, {})),
		task(GUIDED, "PART 4: READING SHOTS", "ONE SAVE EACH WAY",
			mk(K, {"each": true, "need": 3})),
		info(CHALLENGE, "PART 5: FINAL CHALLENGE", "FINAL CHALLENGE",
			"Five shots, anywhere in the goal. Save at least three.", mk(K, {})),
		task(CHALLENGE, "PART 5: FINAL CHALLENGE", "SAVE 3 OF 5",
			mk(K, {"limit": 5, "need": 3})),
	]

# ------------------------------------------------------------------ EXCLUSIONS
static func _exclusions() -> Array:
	var C := LessonDrills.CentreFeed
	return [
		info(INTRO, "PART 1: WHAT IS AN EXCLUSION?", "EXCLUSIONS",
			"A major foul sends the defender out to the re-entry box for 20 seconds. His team plays a man down: 6 ON 5.",
			mk(C, {})),
		demo("PART 1: WHAT IS AN EXCLUSION?", "WATCH ONE HAPPEN",
			"The ball goes into the center from his open side, his beaten guard hangs on to him, and the whistle goes: EXCLUSION.",
			mk(C, {"demo": true})),
		info(INTRO, "PART 2: HOW EXCLUSIONS HAPPEN", "THREE KINDS OF FOUL",
			"ORDINARY FOUL: play stops for a free throw (inside 6 m it must be a pass); commit as many as you like. EXCLUSION: the defender out for 20 s. PENALTY: fouled from behind on a clear chance inside 5 m: a free shot.",
			mk(C, {})),
		info(INTRO, "PART 2: HOW EXCLUSIONS HAPPEN", "THE CENTER DRAWS THEM",
			"Most exclusions come at 2 m. Your center, his guard behind him, catches a ball from his open side and is held. A man caught in the goalie box with his man behind him can draw one too.", null),
		info(INTRO, "PART 3: THREE EXCLUSIONS", "THREE EXCLUSIONS AND OUT",
			"Ordinary fouls never count against a player: there's no limit. Exclusions do, and a penalty foul counts as an exclusion too. Two is FOUL TROUBLE; three and he's ROLLED: out for the rest of the game.", null),
		demo("PART 3: THREE EXCLUSIONS", "WATCH A PLAYER ROLL OUT",
			"Your 2 m defender is already on two exclusions. He fouls their center again and again: no count. Then his third exclusion brings the game's ROLLED notice with his replacement.",
			mk(LessonDrills.ExclusionsOut, {})),
		info(INTRO, "PART 3: THREE EXCLUSIONS", "THE REPLACEMENT",
			"A rolled player's place goes to the next starter on your bench automatically, when the rules let him in. Run out of subs and you play short.", null),
		info(INTRO, "PART 4: THE POWER PLAY", "6 ON 5",
			"After an exclusion the attack sets up in a 4-2 and the 20-second clock starts on the first pass. The excluded man waits in the box, then swims back in.",
			mk(LessonDrills.ManUp, {"mode": "watch"})),
		info(CHALLENGE, "PART 5: FINAL CHALLENGE", "FINAL CHALLENGE",
			"Draw an exclusion. Pass around the arc until your center is ringed GREEN, then tap him to feed him. If he isn't excluded, keep trying.",
			mk(C, {})),
		task(CHALLENGE, "PART 5: FINAL CHALLENGE", "DRAW AN EXCLUSION",
			mk(C, {})),
	]

# ------------------------------------------------------------------ 6 ON 5
static func _six_five() -> Array:
	var U := LessonDrills.ManUp
	var M := LessonDrills.ManDown
	return [
		info(INTRO, "PART 1: THE FORMATION", "THE 4-2",
			"One of theirs is excluded: six attackers on five. Your team sets up in a 4-2: four on the 2 m line (1, 2, 3, 6) and two out at 5 m (4, 5).",
			mk(U, {"mode": "watch"})),
		info(INTRO, "PART 1: THE FORMATION", "WHY PASSING WINS",
			"Five defenders can't mark six men, so they play a zone: each covers a lane between two attackers. Every pass makes them shift, and somebody is always left open.", null),
		demo("PART 2: BALL MOVEMENT", "WATCH THE BALL GO ROUND",
			"Quick passes around the 4-2. Watch the five defenders shift with every one.",
			mk(U, {"mode": "watch", "demo": true})),
		task(GUIDED, "PART 2: BALL MOVEMENT", "MOVE IT AROUND",
			mk(U, {"mode": "pass", "need": 3})),
		info(INTRO, "PART 3: SHOOTING CHANCES", "THE OPEN SHOT",
			"A GREEN ring marks a man open in range. The defender stepping out to the ball gets an arm up in his lane: if your aim shows a RED X, it's blocked. Shoot from the open man, away from the arm.",
			mk(U, {"mode": "clear"})),
		task(GUIDED, "PART 3: SHOOTING CHANCES", "A CLEAN SHOT",
			mk(U, {"mode": "clear", "need": 1})),
		info(INTRO, "PART 4: DEFENDING A MAN DOWN", "NOW THEY HAVE SIX",
			"When you're a man down your five play the man-down zone by themselves: packed into the middle, a lane each, the man on the ball stepping out to him. You're the goalie.",
			mk(M, {"demo": true})),
		demo("PART 4: DEFENDING A MAN DOWN", "WATCH YOUR ZONE",
			"Their ball goes round the 4-2 and your five shift with every pass, the man on the ball stepping out to him.",
			mk(M, {"demo": true, "demo_keeper": 1.0})),
		info(CHALLENGE, "PART 5: FINAL CHALLENGE", "FINAL CHALLENGE",
			"Two scenarios. First, OFFENSE: score on your power play before the 20 seconds run out. Then DEFENSE: stop theirs.",
			mk(U, {"mode": "score"})),
		task(CHALLENGE, "PART 5: OFFENSE", "SCORE ON THE 6 ON 5",
			mk(U, {"mode": "score"})),
		task(CHALLENGE, "PART 5: DEFENSE", "STOP THEIR 6 ON 5",
			mk(M, {"mode": "stop"})),
	]

# ------------------------------------------------------------------ THE DROPS
## What each drop's lesson says: [formation, who moves, strengths, weaknesses, when to call it].
const DROP_WORDS := {
	DefenseFormation.F.M_DROP: [
		"In the M-DROP, X3 (the man on their point) leaves him and drops in front of their center. X2 and X4 split the lanes between their men and the point, and X6 sits behind the center.",
		"Both wings stay pressed hard: X1 and X5 play their men tight and deny the ball, never sagging off to help.",
		"STRONG: the center is fronted and guarded from behind, so entries into 2 m are cut off. When the point gets the ball, the quicker of X2 and X4 closes out on him.",
		"WEAK: the point and the two flats between the wings and the point can get open looks while X2 and X4 split. Move the ball quickly against it.",
		"CALL IT when their center is strong and their outside shooters aren't. Every possession starts in PRESS: tap CALL DROP and it's on for the rest of theirs.",
	],
	DefenseFormation.F.THREE_FOUR: [
		"The 3-4 DROP uses two PISTONS, X3 and X4. One drops in front of their center; the other stays out on his man, sagging toward the middle. X6 sits behind the center.",
		"Both wings stay pressed hard, as in PRESS: X1 and X5 play their men tight.",
		"STRONG: when the ball goes to a piston's man, that piston comes out to him with an arm up, and the OTHER piston drops in. The middle is never left empty.",
		"WEAK: while the pistons swap, the man the out-piston left (point or left flat) can get a quick look, and the swaps take time against fast passing.",
		"CALL IT against a strong center when their best shooters are on the wings, which stay pressed.",
	],
	DefenseFormation.F.FOUR_FIVE: [
		"In the 4-5 DROP, X4 and X5 are the two pistons. One fronts their center, the other sags beside him on his man's side. X6 sits behind the center.",
		"The wings aren't pressed in the 4-5: everyone plays the job the formation gives them, so the right side (X1, X2) and the point hold the perimeter.",
		"STRONG: two men collapse on the center, so 2 m is crowded and entries from the left side are cut off. When a piston's man gets the ball, he comes out with an arm up and the other piston drops in.",
		"WEAK: the left side (A4, A5) is where the shots come from when the pistons are both in. It differs from the M-DROP (one dropper, pressed wings) and 3-4 (pistons in the middle).",
		"CALL IT against a dominant center when their left side isn't dangerous.",
	],
	DefenseFormation.F.FIVE_DROP: [
		"In the 5 DROP, X5 (the left wing's man) drops off to front their center, and X6 sits behind the center.",
		"The rest of the perimeter (X1 to X4) sags in toward the dropper, staying a little closer to the most dangerous shooters.",
		"STRONG: the most help inside of any drop. When A5 (the man X5 left) gets the ball in a good spot, X4 may jump across to him.",
		"WEAK: everyone sags, so outside shots are more open than in any other formation, and A5 is free when X4 doesn't jump. A team with good shooters will punish it.",
		"CALL IT when their center is their only real threat and their shooters are weak.",
	],
}

## The M-DROP is the first drop you learn (IN_ORDER), so its lesson teaches PRESS and CALL DROP
## too. The three after it don't repeat that: each opens on what's new next to the drop before it,
## lights its own idea (the pistons swapping, two men on the center, everyone sagging) and ends on
## its own challenge.
static func _drop(f: int) -> Array:
	match f:
		DefenseFormation.F.THREE_FOUR:
			return _drop_34()
		DefenseFormation.F.FOUR_FIVE:
			return _drop_45()
		DefenseFormation.F.FIVE_DROP:
			return _drop_5()
	return _drop_first(f)

static func _drop_34() -> Array:
	var D := LessonDrills.Drop
	var f := DefenseFormation.F.THREE_FOUR
	var nm: String = DefenseFormation.NAMES[f]
	var w: Array = DROP_WORDS[f]
	return [
		info(INTRO, "PART 1: WHAT'S NEW", nm,
			"The M-DROP sent one man in for the whole possession. The 3-4 keeps the wings pressed the same way, but the man in the middle changes with every pass.",
			mk(D, {"f": f, "mode": "explain"})),
		info(INTRO, "PART 1: WHAT'S NEW", "WHO MOVES", String(w[0]), null),
		demo("PART 2: THE PISTONS", "WATCH THE %s" % nm,
			"Follow the two gold pistons. Each time the ball reaches one's man, he comes out to him and the other one drops in.",
			mk(D, {"f": f, "mode": "watch", "demo": true, "demo_keeper": 0.9})),
		task(GUIDED, "PART 2: THE PISTONS", "COUNT THE SWAPS",
			mk(D, {"f": f, "mode": "swaps", "need": 2})),
		info(INTRO, "PART 3: STRENGTHS & WEAKNESSES", "WHAT IT STOPS", String(w[2]), null),
		info(INTRO, "PART 3: STRENGTHS & WEAKNESSES", "WHERE IT HURTS", String(w[3]), null),
		info(CHALLENGE, "PART 4: FINAL CHALLENGE", "FINAL CHALLENGE",
			String(w[4]) + "  " + "Now hold them twice in a row. A goal on either one starts it over.",
			mk(D, {"f": f, "mode": "defend", "need": 2})),
		task(CHALLENGE, "PART 4: FINAL CHALLENGE", "TWO STOPS IN A ROW",
			mk(D, {"f": f, "mode": "defend", "need": 2})),
	]

static func _drop_45() -> Array:
	var D := LessonDrills.Drop
	var f := DefenseFormation.F.FOUR_FIVE
	var nm: String = DefenseFormation.NAMES[f]
	var w: Array = DROP_WORDS[f]
	return [
		info(INTRO, "PART 1: WHAT'S NEW", nm,
			"Pistons again, but on the left side, and this time the second piston doesn't stay out on his man. He sags in beside the center too, so their center has two men on him.",
			mk(D, {"f": f, "mode": "explain"})),
		info(INTRO, "PART 1: WHAT'S NEW", "WHO MOVES", String(w[0]), null),
		info(INTRO, "PART 1: WHAT'S NEW", "THE OTHERS", String(w[1]), null),
		demo("PART 2: TWO ON THE CENTER", "WATCH THE %s" % nm,
			"Keep your eye on 2 m: two defenders crowd their center. Then look for the open water. It's on the left side.",
			mk(D, {"f": f, "mode": "watch", "demo": true, "demo_keeper": 0.9})),
		info(INTRO, "PART 3: STRENGTHS & WEAKNESSES", "WHERE IT HURTS", String(w[3]), null),
		info(INTRO, "PART 3: STRENGTHS & WEAKNESSES", "WHAT IT STOPS", String(w[2]), null),
		info(CHALLENGE, "PART 4: FINAL CHALLENGE", "FINAL CHALLENGE",
			String(w[4]) + "  " + "Shut out their center: no goal, and no exclusion drawn at 2 m.",
			mk(D, {"f": f, "mode": "defend", "rule": "no_excl"})),
		task(CHALLENGE, "PART 4: FINAL CHALLENGE", "LOCK DOWN 2 M",
			mk(D, {"f": f, "mode": "defend", "rule": "no_excl"})),
	]

static func _drop_5() -> Array:
	var D := LessonDrills.Drop
	var f := DefenseFormation.F.FIVE_DROP
	var nm: String = DefenseFormation.NAMES[f]
	var w: Array = DROP_WORDS[f]
	return [
		info(INTRO, "PART 1: WHAT'S NEW", nm,
			"No pistons and no pressed wings: one man drops and everybody else leans in after him. The center is buried, and the shots move outside, to you.",
			mk(D, {"f": f, "mode": "explain"})),
		info(INTRO, "PART 1: WHAT'S NEW", "WHO MOVES", String(w[0]), null),
		info(INTRO, "PART 1: WHAT'S NEW", "THE OTHERS", String(w[1]), null),
		demo("PART 2: THE BIG SAG", "WATCH THE %s" % nm,
			"See how far every defender sits off his man, and how much room the shooters on the arc have.",
			mk(D, {"f": f, "mode": "watch", "demo": true, "demo_keeper": 0.9})),
		info(INTRO, "PART 3: STRENGTHS & WEAKNESSES", "WHERE IT HURTS", String(w[3]), null),
		info(INTRO, "PART 3: STRENGTHS & WEAKNESSES", "WHAT IT STOPS", String(w[2]), null),
		info(CHALLENGE, "PART 4: FINAL CHALLENGE", "FINAL CHALLENGE",
			String(w[4]) + "  " + "They'll shoot from outside. Stop the shot: save it, or make them miss.",
			mk(D, {"f": f, "mode": "defend", "rule": "shots"})),
		task(CHALLENGE, "PART 4: FINAL CHALLENGE", "STOP THEIR SHOOTERS",
			mk(D, {"f": f, "mode": "defend", "rule": "shots"})),
	]

static func _drop_first(f: int) -> Array:
	var D := LessonDrills.Drop
	var nm: String = DefenseFormation.NAMES[f]
	var w: Array = DROP_WORDS[f]
	var how := String(w[0])
	return [
		info(INTRO, "PART 1: THE FORMATION", nm,
			"Every possession you defend starts in PRESS: each of your six on his man. X1 to X5 guard the arc (1 the right wing round to 5 the left wing), X6 their center.",
			mk(D, {"f": f, "mode": "explain"})),
		info(INTRO, "PART 1: THE FORMATION", "WHO MOVES", how, null),
		info(INTRO, "PART 1: THE FORMATION", "THE OTHERS", String(w[1]), null),
		demo("PART 2: THE DROP IN ACTION", "WATCH THE %s" % nm,
			"The drop is called for you and their ball goes round the arc. Gold rings are the men the drop is about; arrows show where each one is going.",
			mk(D, {"f": f, "mode": "watch", "demo": true, "demo_keeper": 0.9})),
		info(INTRO, "PART 3: STRENGTHS & WEAKNESSES", "WHAT IT STOPS", String(w[2]), null),
		info(INTRO, "PART 3: STRENGTHS & WEAKNESSES", "WHERE IT HURTS", String(w[3]), null),
		info(INTRO, "PART 3: STRENGTHS & WEAKNESSES", "WHEN TO CALL IT", String(w[4]), null),
		info(GUIDED, "PART 4: CALL THE DROP", "CALL DROP",
			"In a game your drop is the one picked in COACHING. CALL DROP, bottom right, switches from PRESS to it, once each possession. Their man waits for your call this time.",
			mk(D, {"f": f, "mode": "call"}), {"hud": ["drop"]}),
		task(GUIDED, "PART 4: CALL THE DROP", "CALL THE %s" % nm,
			mk(D, {"f": f, "mode": "call"})),
		info(CHALLENGE, "PART 5: FINAL CHALLENGE", "FINAL CHALLENGE",
			"A real possession. Call the %s, then stop them scoring: tap your goal when they shoot." % nm,
			mk(D, {"f": f, "mode": "defend"})),
		task(CHALLENGE, "PART 5: FINAL CHALLENGE", "DEFEND WITH THE %s" % nm,
			mk(D, {"f": f, "mode": "defend"})),
	]

# ------------------------------------------------------------------ THE MATCH HUD (LEARN THE UI)
static func _hud() -> Array:
	var A := mk(LessonDrills.Still, {})
	var F := mk(LessonDrills.Still, {"side": MatchFlow.Phase.DEFENSE})
	return [
		info(INTRO, "ON ATTACK", "THE MATCH SCREEN",
			"This is a game on your attack, held still so we can look around. Everything here is what you'll see in every match.", A),
		info(INTRO, "ON ATTACK", "SCOREBOARD", "Across the top: both teams, the score, the quarter and the game clock.", null, {"hud": ["board"]}),
		info(INTRO, "ON ATTACK", "SHOT CLOCK", "Under the clock: the 30-second shot clock. Shoot before it runs out; the last five count down in red.", null, {"hud": ["shotclock"]}),
		info(INTRO, "ON ATTACK", "THE BALL CARRIER", "The marker and the tag at the bottom left show who has the ball: his name and position.", null, {"hud": ["holder"]}),
		info(INTRO, "ON ATTACK", "SHOOTING STICK", "Bottom left: the shooting stick. Pull it back, aim and let go to shoot. Tap anywhere in the water to pass.", null, {"hud": ["stick"]}),
		info(INTRO, "ON ATTACK", "DRIVE", "Above the stick: DRIVE. Pick LEFT, MIDDLE or RIGHT and that player swims hard at the goal. Hit him in stride.", null, {"hud": ["drive"]}),
		info(INTRO, "ON ATTACK", "PAUSE", "Top right: PAUSE. It also has SIM, which plays the game for you on fast-forward, and JUMP IN to take back control.", null, {"hud": ["pause"]}),
		info(INTRO, "ON DEFENSE", "ON DEFENSE", "When they attack, the screen flips: your goal is on the left and you're the goalie. Tap the top, middle or bottom of your goal as they shoot.", F, {"hud": ["goal"]}),
		info(INTRO, "ON DEFENSE", "CALL DROP", "Bottom right: CALL DROP switches your defense from PRESS to the drop picked in COACHING, once each possession.", null, {"hud": ["drop"]}),
		info(INTRO, "ON DEFENSE", "BANNERS", "Big calls flash in the middle: FOUL!, EXCLUSION!, SAVE!, BLOCKED!, GOAL!. A 6 ON 5 shows its own 20-second clock at the top.", null, {"hud": ["banner"]}),
	]
