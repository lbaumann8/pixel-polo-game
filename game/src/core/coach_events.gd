class_name CoachEvents
extends RefCounted
## COACHING EVENTS. After the POSTGAME REVIEW, maybe (CHANCE) one coaching situation from the game
## just played. Every one is a quick two-choice decision, and every one belongs to one of three
## kinds, each with one clear purpose (CATEGORY_WEIGHT: their target shares among the events that
## fit, never forced):
##   PLAYER DEVELOPMENT    (dev, 65%)      XP and HEATING UP for one player. Never Polo Points.
##       A  SAFE        a smaller reward, GUARANTEED, paid at once
##       B  CHALLENGE   his own stat target in the NEXT game (OBJECTIVES: goals, assists, steals,
##                      blocks, saves, or a combined total of two), its difficulty from
##                      his own expected line (expected_line: position, ratings, this and last
##                      season's production, whether he'll start); bigger rewards by that
##                      difficulty (TIER_REWARD), only if he makes it. Missed: no bonus.
##   COACHING DILEMMA      (dilemma, 25%)  SPEND Polo Points to protect a player, or ACCEPT a real
##                      consequence. Never a reward: no XP, no HEATING UP, no Polo Points earned.
##                      Each one comes from something that really happened: a BAD grade that costs
##                      a player HEATING UP or his Hot Star (PROTECT YOUR STAR, A ROUGH NIGHT), the
##                      exclusions he committed (PRACTICE DISCIPLINE), a draining win before a
##                      training week (THE COST OF VICTORY: the week's injury risk).
##   PROGRAM OPPORTUNITY   (program, 10%)  Polo Points for the program, from team results only
##                      (win, win by N, hold them to N). Never XP or HEATING UP.
## What an answer pays or costs is offer() (the cards read it) and apply() / award_game pay or take
## exactly that, once. Whatever rides on the next game is saved (Career.coach_pending) and settled
## once, by that game (award_game, called by Career._award_game_xp, played or simmed); what it came
## to is saved too (Career.coach_results) for the postgame to show once.
## SAVES FROM BEFORE: a challenge already riding on a game, made under earlier rules (XP
## multipliers, Polo Points beside XP...), settles exactly as it was offered (migrate_pending); an
## unanswered event saved by an older version is retired on load (migrate_event: nothing was
## promised yet, and its old rewards don't exist any more).
##
## THE TEAM LEADER: the game has no named captain, so THE CAPTAIN'S SPEECH goes to the team's
## leader: the senior (else the oldest class) with the most career games.

const CHANCE := 0.6           # a game is followed by an event this often (when one fits)
const LOG_MAX := 12           # games remembered (Career.event_log), for no-repeats and cooldowns
const RESULTS_MAX := 40       # settled consequences kept (the newest)
## The version of the events this file makes (saved as ev.v): an unanswered event without it was
## made by an older build (migrate_event retires it).
const VERSION := 2

## How often each kind of event comes, among the kinds with an event that fits this game. A kind
## with nothing that fits is simply left out (its share goes to the others, by these weights).
const CATEGORY_WEIGHT := {"dev": 65.0, "dilemma": 25.0, "program": 10.0}
const CATEGORY_NAMES := {"dev": "PLAYER DEVELOPMENT", "dilemma": "COACHING DILEMMA", "program": "PROGRAM OPPORTUNITY"}

## The scenarios: id, cat, weight (within its category), cooldown (games before it can come back),
## headline, subject ("player": his portrait; "team": the logo), stories (one or two short
## sentences ending in the question, {vars} from the game's own numbers), and two choices
## {label, text}. The four with a rare SPECIAL CHALLENGE (SPECIAL) also have a special_story.
const EVENTS := [
	# ---- PLAYER DEVELOPMENT: A safe XP / HEATING UP, B his own challenge
	{"id": "star_in_making", "cat": "dev", "weight": 1.0, "cooldown": 3, "headline": "A STAR IN THE MAKING", "subject": "player",
		"stories": [
			"{Cls} {name} broke out with {line}. Do you praise the breakout, or challenge him to do it again?",
			"Nobody expected {line} from a {cls}. {name} has the locker room talking. Praise him, or push him?"],
		"special_story": "{name} is turning heads after {line}. The staff think he's ready for a much bigger test.",
		"choices": [
			{"label": "PRAISE HIM", "text": "Recognize him in front of the team."},
			{"label": "CHALLENGE HIM", "text": "Make him prove it again."}]},
	{"id": "captains_speech", "cat": "dev", "weight": 1.0, "cooldown": 4, "headline": "THE CAPTAIN'S SPEECH", "subject": "player",
		"stories": [
			"{name} rallied the team in the {score} win. How do you build on his leadership?",
			"{name} held the team together in the {score} win. Recognize the leader, or ask him to lead by example?"],
		"choices": [
			{"label": "PRAISE {NAME}", "text": "Recognize the leader."},
			{"label": "CHALLENGE {NAME}", "text": "Lead by example next game."}]},
	{"id": "keeper_confidence", "cat": "dev", "weight": 1.0, "cooldown": 3, "headline": "A GOALKEEPER'S CONFIDENCE", "subject": "player",
		"stories": [
			"{name} was a wall: {saves} saves. Build him up, or set him a target?",
			"{saves} saves, and {name} is feeling it. Reward him, or ask for another big night?"],
		"special_story": "{name} made {saves} saves, and the staff believe there's even more in him. One huge night could define his season.",
		"choices": [
			{"label": "BUILD CONFIDENCE", "text": "Tell him he was the difference."},
			{"label": "SAVES CHALLENGE", "text": "Do it again next game."}]},
	{"id": "defensive_masterclass", "cat": "dev", "weight": 1.0, "cooldown": 3, "headline": "DEFENSIVE MASTERCLASS", "subject": "player",
		"stories": [
			"{name} set the tone at the defensive end: {line}. Reward him, or raise the bar?",
			"They held {opp_goals}, and {name} led the way: {line}. Game ball, or another challenge?"],
		"special_story": "{name} owned the defensive end: {line}. The staff see a defensive legend in the making.",
		"choices": [
			{"label": "GIVE HIM THE GAME BALL", "text": "Reward the effort."},
			{"label": "DEFENSIVE CHALLENGE", "text": "Do it again next game."}]},
	{"id": "learning_experience", "cat": "dev", "weight": 0.7, "cooldown": 4, "headline": "THE LEARNING EXPERIENCE", "subject": "player",
		"stories": [
			"{name} is struggling ({form}), and the {score} loss stung. Reassure him, or challenge him to answer it himself?",
			"After the {score} loss, {name} sat alone at the end of the bench ({form}). Reassure him, or set him a target?"],
		"choices": [
			{"label": "ENCOURAGE HIM", "text": "Reassure him. Keep working."},
			{"label": "DEMAND A RESPONSE", "text": "Answer it with his own game."}]},
	{"id": "prove_me_wrong", "cat": "dev", "weight": 0.35, "cooldown": 10, "headline": "PROVE ME WRONG", "subject": "player",
		"stories": [
			"Backup {pos} {name} is tired of waiting. He asks for one start to prove he belongs. Keep developing him, or give him the start?",
			"{name} knocks on your office door: he wants to start. Starting him means {displaced} sits. Do you take the gamble?"],
		"choices": [
			{"label": "KEEP HIM DEVELOPING", "text": "His chance will come."},
			{"label": "GIVE HIM THE START", "text": "He starts, with a target to hit."}]},
	# ---- COACHING DILEMMAS: A spend Polo Points to protect him, B accept the consequence
	{"id": "protect_your_star", "cat": "dilemma", "weight": 1.2, "cooldown": 2, "headline": "PROTECT YOUR STAR", "subject": "player",
		"stories": [
			"{name} had a rough night. His confidence is shaken, and his momentum is slipping. How will you respond?",
			"{name} was graded BAD after the {score} game, and it's costing him his momentum. Stand behind him, or hold him accountable?"],
		"choices": [
			{"label": "DEFEND HIM", "text": "Back him publicly. His momentum holds."},
			{"label": "HOLD HIM ACCOUNTABLE", "text": "Keep your Polo Points. He takes the hit."}]},
	{"id": "rough_night", "cat": "dilemma", "weight": 1.0, "cooldown": 3, "headline": "A ROUGH NIGHT", "subject": "player",
		"stories": [
			"It wasn't {name}'s night. {rough} The setback is costing him HEATING UP. Spend time on him, or let him learn from it?",
			"{name} will want this one back. {rough} Do you invest in getting him right, or let the setback stand?"],
		"choices": [
			{"label": "EXTRA ONE-ON-ONE", "text": "Invest in him. The setback is erased."},
			{"label": "LET HIM LEARN", "text": "No special treatment. The setback stands."}]},
	{"id": "practice_discipline", "cat": "dilemma", "weight": 0.8, "cooldown": 6, "headline": "PRACTICE DISCIPLINE", "subject": "player",
		"stories": [
			"{name} committed {excl} exclusions in the {score} game, and the staff say it's the same habits they see in practice. How do you respond?",
			"{excl} exclusions from {name} last game. The assistants want it addressed. Quietly, or in front of everyone?"],
		"choices": [
			{"label": "PRIVATE INTERVENTION", "text": "Address it one on one. He keeps his spot."},
			{"label": "SET AN EXAMPLE", "text": "He sits out the next game."}]},
	{"id": "cost_of_victory", "cat": "dilemma", "weight": 0.8, "cooldown": 4, "headline": "THE COST OF VICTORY", "subject": "team",
		"stories": [
			"A {score} win, but it took everything. {heavy} are exhausted, and a full week of practice is next. Pay for extra recovery, or push through it?",
			"{score}. Nobody left the pool fresh, least of all {heavy}. Invest in their recovery, or train as normal?"],
		"choices": [
			{"label": "EXTRA RECOVERY", "text": "Trainers, ice baths and a lighter load."},
			{"label": "PUSH THROUGH IT", "text": "Full practice for everyone."}]},
	# ---- PROGRAM OPPORTUNITIES: Polo Points from team results
	{"id": "recruiting_ripple", "cat": "program", "weight": 1.0, "cooldown": 4, "headline": "RECRUITING RIPPLE", "subject": "team",
		"stories": [
			"{feat} Recruits are calling about the program. Cash in the buzz now, or keep winning to make it bigger?",
			"{feat} High school coaches are asking about you. Take the goodwill now, or bet on the next win?"],
		"choices": [
			{"label": "CAPITALIZE ON MOMENTUM", "text": "Cash in the buzz now."},
			{"label": "KEEP IT ROLLING", "text": "Win again to grow the buzz."}]},
	{"id": "big_rivalry", "cat": "program", "weight": 1.0, "cooldown": 4, "headline": "THE BIG RIVALRY", "subject": "team",
		"stories": [
			"Next up: {opp}. {why} The whole program is watching. Keep things steady, or make a statement?",
			"{opp} are next. {why} Business as usual, or go all in?"],
		"special_story": "Next up: {opp}. {why} A big enough win here would be remembered for years.",
		"choices": [
			{"label": "PLAY IT SAFE", "text": "Same preparation as any week."},
			{"label": "MAKE A STATEMENT", "text": "Go all in on the result."}]},
	{"id": "trap_game", "cat": "program", "weight": 0.6, "cooldown": 5, "headline": "THE TRAP GAME", "subject": "team",
		"stories": [
			"{opp} are next, and on paper it's a mismatch: you're the clear favorite. Trap games are where programs slip. Stay humble, or demand dominance?",
			"Everyone expects you to beat {opp}. The question is by how much. Keep it quiet, or set the bar high?"],
		"choices": [
			{"label": "STAY HUMBLE", "text": "Respect the opponent. Quiet confidence."},
			{"label": "DEMAND DOMINANCE", "text": "Win, and win big."}]},
	{"id": "lockdown", "cat": "program", "weight": 0.6, "cooldown": 5, "headline": "LOCKDOWN REPUTATION", "subject": "team",
		"stories": [
			"You held {last_opp} to {ga}. Coaches around the conference are talking about your defense. Take the credit now, or prove it again against {opp}?",
			"{ga} goals allowed. Your defense is getting a name for itself. Bank the reputation, or back it up against {opp}?"],
		"choices": [
			{"label": "TAKE THE CREDIT", "text": "Let the reputation speak."},
			{"label": "PROVE IT AGAIN", "text": "Shut them down next game."}]},
]

# ------------------------------------------------------------------ the rewards and costs
## PLAYER DEVELOPMENT, A (paid at once): XP (Development.award_xp, never past his potential) and
## HEATING UP in percentage points of his HOT STAR bar (hot_parts_for).
const DEV_SAFE := {
	"star_in_making": {"xp": 40, "hot": 10}, "captains_speech": {"xp": 40, "hot": 5},
	"keeper_confidence": {"xp": 30, "hot": 10}, "defensive_masterclass": {"xp": 35, "hot": 5},
	"learning_experience": {"xp": 40, "hot": 0}, "prove_me_wrong": {"xp": 30, "hot": 0},
}
## B, his challenge, paid only when it's made, by its difficulty (objective_tier: how likely he is
## to make it); the rare SPECIAL: SPECIAL_REWARD. PROVE ME WRONG adds PMW_BONUS: starting a backup
## is a gamble for the whole team, and the reward says so.
const TIER_REWARD := {
	"easy": {"xp": 60, "hot": 10},
	"medium": {"xp": 80, "hot": 15},
	"hard": {"xp": 100, "hot": 20},
}
const SPECIAL_REWARD := {"xp": 150, "hot": 25}
const PMW_BONUS := {"xp": 20, "hot": 5}
## PROGRAM OPPORTUNITIES: Polo Points only. A guaranteed (PROGRAM_SAFE), B on its team result
## (PROGRAM_REWARD; THE BIG RIVALRY's rare special: PROGRAM_SPECIAL).
const PROGRAM_SAFE := {"recruiting_ripple": 3, "big_rivalry": 2, "trap_game": 2, "lockdown": 2}
const PROGRAM_REWARD := {"recruiting_ripple": 7, "big_rivalry": 8, "trap_game": 7, "lockdown": 6}
const PROGRAM_SPECIAL := 12
## COACHING DILEMMAS: what A (the protection) costs, in Polo Points. B costs nothing and takes the
## consequence. A can't be picked without the Polo Points (never a negative balance).
const DILEMMA_COST := {"protect_your_star": 5, "rough_night": 3, "practice_discipline": 3, "cost_of_victory": 3}
## THE COST OF VICTORY: PUSH THROUGH IT multiplies each tired player's training-injury chance this
## week (Development.injury_risk) by this; EXTRA RECOVERY takes it away for them (any injury the
## week's practice gives them is caught and healed: Career.train_week, recovery_week).
const PUSH_RISK_MULT := 2.0
## PRACTICE DISCIPLINE: the exclusions (penalty fouls included) one game must show to bring it.
const DISCIPLINE_EXCL := 3   # (three: fouled out of the game, the rules' own line)

## THE RARE SPECIAL CHALLENGE: when one of these four is drawn, a 1 in 20 chance (rolled once, when
## the event is made, and saved with it) that its risky choice is the special one: a much harder
## target for SPECIAL_REWARD (THE BIG RIVALRY's: a big win for PROGRAM_SPECIAL Polo Points).
const SPECIAL_CHANCE := 0.05
const SPECIAL := {"star_in_making": "PROVE HE'S ELITE", "keeper_confidence": "ULTIMATE SAVES TEST",
	"defensive_masterclass": "DEFENSIVE LEGEND", "big_rivalry": "LEGENDARY STATEMENT"}
const SPECIAL_TEXT := ""   # (its gold SPECIAL CHALLENGE mark says it)
const SPECIAL_MARGIN := 5   # LEGENDARY STATEMENT: win by this many or more

## OLDER RULES, kept only so a challenge saved under them (Career.coach_pending from an older save)
## settles exactly as it was offered, and for the CPU coaches below (HOT, COLD_RECOVERY). No answer
## offered now uses any of these.
const XP := {"star_praise": 80, "leader": 90, "team_win": 30, "keeper": 50,
	"rough_encourage": 60, "rough_ok": 160, "def_star": 90, "rivalry_calm": 40, "learn": 60, "private": 40, "recovery": 30,
	"cost_ok": 120, "pmw_safe": 25}
const COINS := {"ripple_now": 20, "ripple_cost": 15, "ripple_win": 50, "private": 15, "recovery": 15}
const HOT := {"star_praise": 0.3, "keeper": 0.9, "chal_win": 0.6, "loss": 0.3}
## The CPU coaches' HOT STAR help (cpu_coach) builds to one GOOD grade's worth at most, as it always
## has. (Your own coaching rewards have no such limit since the overhaul: a +20% is a +20%.)
const HOT_BONUS_MAX := 1.0
const COLD_RECOVERY := 2
const MULT_2X := 2.0
const MULT_3X := 3.0
const PMW_WIN := 1.5
const PMW_LOSS := 0.75
const FAIL_MULT := {"star_in_making": 0.75, "captains_speech": 0.75, "keeper_confidence": 0.5,
	"rough_night": 0.5, "defensive_masterclass": 0.75, "big_rivalry": 0.5, "learning_experience": 0.75, "cost_of_victory": 0.75}
const FAIL_HOT := ["star_in_making", "keeper_confidence"]
## The Polo-Points-beside-XP build's challenge rewards (a pending challenge it saved pays these).
const LEGACY_TIER := {"easy": {"xp": 60, "hot": 10, "pp": 2}, "medium": {"xp": 80, "hot": 10, "pp": 3}, "hard": {"xp": 100, "hot": 20, "pp": 4}}
const LEGACY_SPECIAL := {"xp": 150, "hot": 20, "pp": 6}
const LEGACY_TEAM := {"recruiting_ripple": {"xp": 0, "hot": 0, "pp": 5}, "practice_discipline": {"xp": 0, "hot": 0, "pp": 5},
	"big_rivalry": {"xp": 0, "hot": 0, "pp": 6}}
const TEAM_EVENTS := ["recruiting_ripple", "practice_discipline", "big_rivalry"]   # (the older builds' team challenges)

## Who each event is about and when it's drawn, in words (what when() checks), for the Developer
## Mode panel (coach_lab). [who, rule]. Every event also needs its man on your roster, not
## suspended, with nothing else riding on him, and never last game's event or one inside its
## cooldown. Every player challenge also needs a target he can realistically make (objectives).
const ELIGIBILITY := {
	"star_in_making": ["FIELD PLAYER OR GOALKEEPER, FRESHMAN OR SOPHOMORE", "A young player's big game: 3+ goals, or 2+ goals in 4+ goals and assists; a young keeper's 9+ saves graded GOOD. Needs a next game."],
	"captains_speech": ["THE TEAM LEADER (NO NAMED CAPTAIN)", "A win by 3+ that the team leader played in, and a next game. The leader: the senior (else the oldest class) with the most career games."],
	"keeper_confidence": ["GOALKEEPER", "The keeper graded GOOD with 5+ saves (or 8+ saves at 60%+), and a next game he starts."],
	"defensive_masterclass": ["FIELD PLAYER (THE KEEPER IF NO FIELD PLAYER QUALIFIES)", "A win, or no more goals allowed than your season's average: the field player with the most steals + blocks (2+), else the keeper graded GOOD. Needs a next game."],
	"learning_experience": ["ANY PLAYER IN A SLUMP", "A loss, and a player who played with more BAD games than GOOD in his recent games. Needs a next game."],
	"prove_me_wrong": ["A BACKUP WHO CAN LEGALLY START", "A bench player (not suspended or injured) who can legally start in his natural place, a target he can make as a starter, and nothing else riding on the next game for anyone."],
	"protect_your_star": ["A STARTER WITH REAL MOMENTUM", "Graded BAD this game while it costs him a Hot Star, HOT momentum, or 50%%+ HEATING UP (PlayerForm's own grade and bar). Costs %d Polo Points to protect." % DILEMMA_COST.protect_your_star],
	"rough_night": ["A STARTER WITH SOME HEATING UP", "Graded BAD this game, and it costs him some HEATING UP (under 50%%): never a player with nothing at risk. Costs %d Polo Points to protect." % DILEMMA_COST.rough_night],
	"practice_discipline": ["FIELD STARTER (NEVER THE KEEPER)", "%d+ exclusions committed in this game (penalty fouls count), a next game, and a legal seven without him or the Polo Points for the private word." % DISCIPLINE_EXCL],
	"cost_of_victory": ["THE THREE WHO WORKED HARDEST", "A win by 1 or 2 (a shootout too), a next game, and a training week with injury risk ahead (not RECOVERY)."],
	"recruiting_ripple": ["THE TEAM (NO PLAYER)", "A win by 5+, or a third straight win or more, and a next game."],
	"big_rivalry": ["THE TEAM (NO PLAYER)", "The next opponent is big: a playoff game, a top-two team in your conference, or a top-20 ranked team."],
	"trap_game": ["THE TEAM (NO PLAYER)", "You're the clear favorite next game (expected to win by 3+), and it isn't a big game."],
	"lockdown": ["THE TEAM (NO PLAYER)", "A win allowing 6 or fewer goals, or 3+ under your season's average against, and a next game."],
}

## The last game's review (Postgame), as roll() saw it: kept in memory for the Developer Mode
## panel to test an event's real conditions on. Never saved.
static var last_review := {}
## The decisions made this session (newest last, at most DECISIONS_MAX), for the Developer Mode
## panel's history. Never saved.
const DECISIONS_MAX := 20
static var decisions: Array = []

static func scenario(id: String) -> Dictionary:
	for ev in EVENTS:
		if ev.id == id:
			return ev
	return {}

## An event's kind: "dev", "dilemma" or "program" ("" for none).
static func category(ev: Dictionary) -> String:
	return String(scenario(String(ev.get("id", ""))).get("cat", ""))

static func is_dilemma(ev: Dictionary) -> bool:
	return category(ev) == "dilemma"

static func is_program(ev: Dictionary) -> bool:
	return category(ev) == "program"

## A scenario's two choices.
static func choices_of(ev: Dictionary) -> Array:
	return ev.choices

## The two choices this event offers: its scenario's, the risky one renamed when it rolled the
## special variant (only one version of it is ever offered).
static func choices_for(ev: Dictionary) -> Array:
	var chs: Array = scenario(String(ev.get("id", ""))).get("choices", []).duplicate(true)
	if is_special(ev) and chs.size() > 1:
		chs[1] = {"label": SPECIAL[String(ev.id)], "text": SPECIAL_TEXT}
	var nm := String(ev.get("vars", {}).get("name", ""))
	for ch in chs:
		ch["label"] = String(ch.label).replace("{NAME}", nm if nm != "" else "HIM")
		ch["text"] = String(ch.text).replace("{NAME}", nm.capitalize() if nm != "" else "He")
	return chs

## This event is the rare special one (only ever one of SPECIAL's four).
static func is_special(ev: Dictionary) -> bool:
	return bool(ev.get("special", false)) and SPECIAL.has(String(ev.get("id", "")))

## Is answer B of `ev` a team challenge (a result, no one player's line)? Every PROGRAM
## OPPORTUNITY's is, special or not.
static func is_team(ev: Dictionary) -> bool:
	return is_program(ev)

## "2X", "3X", "0.75X", "0.5X", "1.5X" (an older save's multipliers).
static func mx(m: float) -> String:
	return ("%dX" % roundi(m)) if is_equal_approx(m, roundf(m)) else ("%sX" % str(snappedf(m, 0.01)))

# ------------------------------------------------------------------ HEATING UP in percentage points
## HEATING UP percentage points -> parts of a GOOD grade on a NORMAL player's bar (the bar is his
## run over PlayerForm.HOT_AT). Older saves' pending challenges were saved in these parts.
static func hot_parts(pct: int) -> float:
	return float(pct) / 100.0 * PlayerForm.HOT_AT

## How many GOOD grades `p`'s HOT STAR bar spans right now (PlayerForm.momentum: towards his 1st Hot
## Star, HOT_AT; HOT towards his 2nd, VERY_HOT_AT; a HOT star cooling down, or VERY HOT, the hold
## bar's few points). A percentage point of HEATING UP is one hundredth of this, so a +20% moves the
## bar he sees by exactly 20 points (until it's full: then the Hot Star rules take over).
static func bar_span(p: PoloPlayer) -> float:
	if p == null:
		return float(PlayerForm.HOT_AT)
	var run := PlayerForm.progress_of(p)
	match clampi(p.heat, 0, 2):
		0: return float(PlayerForm.HOT_AT)
		1: return float(PlayerForm.VERY_HOT_AT) if run >= PlayerForm.HOT_AT else float(PlayerForm.HOT_AT - PlayerForm.HOT_HOLD + 1)
	return float(PlayerForm.FORM_GAMES - PlayerForm.VERY_HOT_HOLD + 1)

## `pct` percentage points of `p`'s bar, in parts of a GOOD grade (what heat_bonus counts in).
static func hot_parts_for(p: PoloPlayer, pct: int) -> float:
	return float(pct) / 100.0 * bar_span(p)

## His HOT STAR bar as the player page shows it, a whole percentage (0..100).
static func bar_pct(p: PoloPlayer) -> int:
	return roundi(clampf(float(PlayerForm.momentum(p).bar), 0.0, 1.0) * 100.0) if p != null else 0

# ------------------------------------------------------------------ what an answer carries
## The rewards and costs answer `i` of `ev` carries, as offered: {xp, hot (percentage points), pp
## (earned), cost (Polo Points it takes)}. Only ever one kind: XP and HEATING UP (development),
## a cost (a dilemma's protection), or Polo Points earned (a program opportunity).
static func rewards(c: Career, ev: Dictionary, i: int) -> Dictionary:
	var id := String(ev.get("id", ""))
	var out := {"xp": 0, "hot": 0, "pp": 0, "cost": 0}
	match category(ev):
		"dev":
			var rw: Dictionary = DEV_SAFE.get(id, {"xp": 30, "hot": 0})
			if i == 1:
				rw = SPECIAL_REWARD if is_special(ev) else TIER_REWARD.get(String(challenge(c, ev).get("tier", "medium")), TIER_REWARD.medium)
			out.xp = int(rw.xp)
			out.hot = int(rw.hot)
			if i == 1 and id == "prove_me_wrong":
				out.xp += int(PMW_BONUS.xp)
				out.hot += int(PMW_BONUS.hot)
		"dilemma":
			if i == 0:
				out.cost = int(DILEMMA_COST.get(id, 3))
		"program":
			if i == 0:
				out.pp = int(PROGRAM_SAFE.get(id, 2))
			else:
				out.pp = PROGRAM_SPECIAL if is_special(ev) else int(PROGRAM_REWARD.get(id, 5))
	return out

## Polo Points answer `i` of `ev` pays (on success, for B). Only a program opportunity pays any.
static func polo(ev: Dictionary, i: int, c: Career = null) -> int:
	if c == null:
		c = Game.career
	return int(rewards(c, ev, i).pp) if c != null else 0

## Polo Points answer `i` of `ev` costs (a dilemma's protection; 0 for everything else).
static func cost_of(ev: Dictionary, i: int) -> int:
	return int(DILEMMA_COST.get(String(ev.get("id", "")), 0)) if is_dilemma(ev) and i == 0 else 0

## A challenge an older save left riding on the next game, offered under earlier rules: converted
## so it settles like every other one, paying what it was offered. Its condition stays as it was;
## an old multiplier challenge's success pays a medium challenge of that build (XP, HEATING UP and
## the Polo Points it promised); a miss, no bonus. RECRUITING RIPPLE's old investment is kept.
## Run on load (Career.from_dict) and before a game settles. Returns how many it converted.
static func migrate_pending(c: Career) -> int:
	var n := 0
	for e in c.coach_pending:
		combined_target(e)   # (a retired AND target: its one combined total, at any version)
		if int(e.get("v", 0)) >= VERSION:
			continue   # (made now: nothing to convert)
		if e.has("pp") and not e.has("rxp"):
			# made by the Polo-Points-only build: a player's challenge gets its XP and HEATING UP back
			var ev0 := String(e.get("event", ""))
			var team0: bool = String(e.k) in ["susp", "result"] and not e.has("stat") or (ev0 in TEAM_EVENTS and not e.has("stat"))
			var rw0: Dictionary = {"xp": 0, "hot": 0} if team0 else (LEGACY_SPECIAL if bool(e.get("special", false)) else LEGACY_TIER.medium)
			e["rxp"] = int(rw0.xp)
			e["rhot"] = hot_parts(int(rw0.hot))
			e["reward"] = reward_short(int(rw0.xp), int(rw0.hot), int(e.pp))
			n += 1
			continue
		if e.has("pp") or String(e.get("k", "")) == "invest":
			continue
		var ev_id := String(e.get("event", ""))
		var team: bool = String(e.k) in ["team", "susp"] or (ev_id in TEAM_EVENTS and not e.has("stat"))
		var rw: Dictionary = LEGACY_TEAM.get(ev_id, {"xp": 0, "hot": 0, "pp": 5}) if team \
			else (LEGACY_SPECIAL if bool(e.get("special", false)) else LEGACY_TIER.medium)
		e["pp"] = int(rw.pp)
		e["rxp"] = int(rw.xp)
		e["rhot"] = hot_parts(int(rw.hot))
		for k in ["mult", "fail_mult", "xp", "hot_gain", "hot_loss", "pp_cap"]:
			e.erase(k)
		match String(e.k):
			"team", "susp", "pmw":
				e["need"] = "win"
		if String(e.k) == "team":
			e["k"] = "result"
		e["reward"] = reward_short(int(rw.xp), int(rw.hot), int(rw.pp))
		e["migrated"] = true
		n += 1
	return n

## An unanswered event an older build saved (no ev.v): retired. Nothing was decided or promised,
## and its old rewards (Polo Points beside XP, the free PP of the old dilemmas) no longer exist.
## Returns true if one was retired. (Run on load: Career.from_dict.)
static func migrate_event(c: Career) -> bool:
	if c.pending_event.get("target", {}) is Dictionary:
		combined_target(c.pending_event.get("target", {}))   # (a retired AND target: its combined total)
	if c.pending_event.is_empty() or int(c.pending_event.get("v", 0)) >= VERSION:
		return false
	c.pending_event = {}
	return true

## A reward in a few words, for one line: "+80 XP, +15% HEATING UP" / "+7{coin}" / "-5{coin}".
static func reward_short(xp: int, hot: int, pp: int, max_pp: int = 0, cost: int = 0) -> String:
	var parts := PackedStringArray()
	if xp > 0:
		parts.append("+%d XP%s" % [xp, (" (MAX XP: +%d{coin})" % max_pp) if max_pp > 0 else ""])
	elif max_pp > 0:
		parts.append("MAX XP (+%d{coin})" % max_pp)
	if hot > 0:
		parts.append("+%d%% HEATING UP" % hot)
	if pp > 0:
		parts.append("+%d{coin}" % pp)
	if cost > 0:
		parts.append("-%d{coin}" % cost)
	return ", ".join(parts) if not parts.is_empty() else "NO BONUS"

# ------------------------------------------------------------------ drawing one
## After the review: maybe one event (CHANCE); a kind by CATEGORY_WEIGHT among the kinds with an
## event that fits (a kind with none is left out, so the draw never forces one); then an event of
## that kind by weight (not last game's, not inside its cooldown, its subject real and eligible:
## when()). Logged either way, so it's never drawn again for this game. Returns the event ({} for
## none): {id, v, pid?, vars, story, pids, field, year, week, target? / team_goal? / grade?, ...}.
static func roll(c: Career, rv: Dictionary) -> Dictionary:
	last_review = rv
	var ev := {}
	if c.rng.randf() < CHANCE:
		var by_cat := eligible(c, rv)
		var cat: Variant = _weighted(c, by_cat.keys(), func(k): return float(CATEGORY_WEIGHT.get(k, 1.0)))
		if cat != null:
			var it: Array = _weighted(c, by_cat[cat], func(x): return float(x[0].weight))
			ev = it[1]
			ev["id"] = String(it[0].id)
			var stories: Array = it[0].stories
			ev["story"] = c.rng.randi() % stories.size()
			ev["special"] = roll_special(c, String(ev.id))
	if not ev.is_empty():
		finish_event(c, ev, rv)
	c.event_log.append(String(ev.get("id", "")))
	while c.event_log.size() > LOG_MAX:
		c.event_log.pop_front()
	return ev

## Every event that fits this game now, by kind: {cat: [[scenario, context], ...]}.
static func eligible(c: Career, rv: Dictionary) -> Dictionary:
	var by_cat := {}
	for sc in EVENTS:
		if not _allowed(c, String(sc.id), int(sc.cooldown)):
			continue
		var ctx := when(String(sc.id), c, rv)
		if ctx.is_empty():
			continue
		if not by_cat.has(sc.cat):
			by_cat[sc.cat] = []
		(by_cat[sc.cat] as Array).append([sc, ctx])
	return by_cat

## What every event carries once it's drawn (roll, and Developer Mode's builder): who played, when,
## the version, and what its risky answer is, decided once and saved with it: a player's
## objective (target), a team's result (team_goal).
static func finish_event(c: Career, ev: Dictionary, rv: Dictionary) -> void:
	ev["v"] = VERSION
	ev["pids"] = (rv.get("players", []) as Array).map(func(pl): return int(pl.pid))
	ev["field"] = (rv.get("players", []) as Array).filter(func(pl): return not pl.gk).map(func(pl): return int(pl.pid))
	ev["year"] = c.year
	ev["week"] = c.week
	match category(ev):
		"dev":
			if not ev.has("target") or (ev.target as Dictionary).is_empty():
				ev["target"] = challenge(c, ev)
		"program":
			if not ev.has("team_goal") or (ev.team_goal as Dictionary).is_empty():
				ev["team_goal"] = team_goal(c, ev)

## The 1-in-20 SPECIAL CHALLENGE roll, once, when one of SPECIAL's four is made (its own die, so
## the career's draws stay as they were): false for every other event.
static func roll_special(c: Career, id: String) -> bool:
	if not SPECIAL.has(id):
		return false
	var die := RandomNumberGenerator.new()
	die.seed = hash([c.rng.seed, c.rng.state, c.year, c.week, id, "special"])
	return die.randf() < SPECIAL_CHANCE

## One of `items` by `weight` (c.rng); null when there's nothing.
static func _weighted(c: Career, items: Array, weight: Callable):
	var total := 0.0
	for x in items:
		total += weight.call(x)
	if items.is_empty() or total <= 0.0:
		return null
	var pick := c.rng.randf() * total
	for x in items:
		pick -= weight.call(x)
		if pick <= 0.0:
			return x
	return items.back()

## Not the last game's event, and not within its cooldown (games since it last came).
static func _allowed(c: Career, id: String, cooldown: int) -> bool:
	var seen: Array = c.event_log
	for i in range(seen.size() - 1, -1, -1):
		if String(seen[i]) == id:
			return seen.size() - i > maxi(1, cooldown)
	return true

## Scenario `id`'s check on this game: its context ({pid?, vars, ...}), or {} when it isn't true
## (or its subject isn't real, on your roster and free to take it on).
static func when(id: String, c: Career, rv: Dictionary) -> Dictionary:
	match id:
		"star_in_making": return _when_star(c, rv)
		"captains_speech": return _when_speech(c, rv)
		"keeper_confidence": return _when_keeper(c, rv)
		"defensive_masterclass": return _when_defense(c, rv)
		"learning_experience": return _when_learning(c, rv)
		"prove_me_wrong": return _when_pmw(c, rv)
		"protect_your_star": return _when_protect(c, rv, true)
		"rough_night": return _when_protect(c, rv, false)
		"practice_discipline": return _when_discipline(c, rv)
		"cost_of_victory": return _when_cost(c, rv)
		"recruiting_ripple": return _when_ripple(c, rv)
		"big_rivalry": return _when_rivalry(c, rv)
		"trap_game": return _when_trap(c, rv)
		"lockdown": return _when_lockdown(c, rv)
	return {}

# ------------------------------------------------------------------ the conditions
## His number as the game recorded it. (An older review in memory could mark a stat as estimated:
## never counted. Every review built now is the game's own record, played or simmed.)
static func _real(rv: Dictionary, pl: Dictionary, k: String) -> int:
	if k in (rv.get("estimated", []) as Array):
		return 0
	return int(pl.get(k, 0))

## Someone who can carry an event: on your roster now, not suspended.
static func _ok(c: Career, pid: int) -> PoloPlayer:
	var p := c.team().find_id(pid)
	return p if p != null and not p.is_suspended() else null

## Your next game is drawn (something can ride on it).
static func _next_game(c: Career) -> bool:
	return c.next_game().has("opp")

## Nobody has something riding on the next game already (one decision at a time per player).
static func _free(c: Career, pid: int) -> bool:
	return not c.coach_pending.any(func(e): return int(e.get("pid", -1)) == pid or int(e.get("rep", -1)) == pid)

## This game's grade for player `pid` (PlayerForm.grade_team, as the review kept it: Career puts
## grade_info's rows in it): {pid, gr, heat0, heat1, form} or {}.
static func _grade(rv: Dictionary, pid: int) -> Dictionary:
	for g in rv.get("grades", []):
		if int(g.get("pid", -1)) == pid:
			return g
	return {}

## The review's copy of a game's grades (PlayerForm.grade_team's rows), small and saveable: who,
## the grade, his heat before and after it, and his form after it (so a dilemma made from it can
## check nothing has moved since).
static func grade_info(rows: Array) -> Array:
	var out: Array = []
	for row in rows:
		var p: PoloPlayer = row.get("p")
		if p == null:
			continue
		out.append({"pid": p.id, "gr": int(row.get("grade", 0)), "heat0": PlayerForm.level_of(String(row.get("before", PlayerForm.NORMAL))),
			"heat1": p.heat, "form": p.form.duplicate()})
	return out

## A freshman's (or a sophomore's) outstanding game: 3+ goals, or 2+ goals in 4+ goals and
## assists; a young keeper's 9+ saves graded GOOD. And a target he can make next game.
static func _when_star(c: Career, rv: Dictionary) -> Dictionary:
	if not _next_game(c):
		return {}
	var best := {}
	var best_v := 0.0
	for pl in rv.players:
		if int(pl.year) > 2 or _ok(c, int(pl.pid)) == null or not _free(c, int(pl.pid)):
			continue
		var v := 0.0
		if pl.gk:
			if int(pl.sv) >= 9 and int(_grade(rv, int(pl.pid)).get("gr", 0)) == PlayerForm.GOOD:
				v = int(pl.sv) * 0.4
		elif int(pl.g) >= 3 or (int(pl.g) >= 2 and int(pl.g) + int(pl.a) >= 4):
			v = int(pl.g) * 2.0 + int(pl.a) + (1.0 if int(pl.year) == 1 else 0.0)
		if v > best_v and _can_challenge(c, int(pl.pid), "star_in_making"):
			best = pl
			best_v = v
	if best.is_empty():
		return {}
	return {"pid": int(best.pid), "vars": _vars(c, best, rv)}

## The team's leader: the oldest class's man with the most career games (then the best).
static func leader(c: Career) -> PoloPlayer:
	var best: PoloPlayer = null
	for p in c.team().roster:
		if p.is_suspended():
			continue
		if best == null or [p.year, p.totals.get("gp", 0), p.overall()] > [best.year, best.totals.get("gp", 0), best.overall()]:
			best = p
	return best

## A win by 3+ that the leader played in, and a next game for his challenge (the audit's fix:
## it once came with no game left to settle it).
static func _when_speech(c: Career, rv: Dictionary) -> Dictionary:
	var g: Array = rv.team.g
	var lead := leader(c)
	if not _next_game(c) or not rv.get("won", false) or int(g[0]) - int(g[1]) < 3 or lead == null or not _free(c, lead.id):
		return {}
	var pl: Dictionary = _pl(rv, lead.id)
	if pl.is_empty() or not _can_challenge(c, lead.id, "captains_speech"):
		return {}
	return {"pid": lead.id, "vars": _vars(c, pl, rv)}

## The keeper graded GOOD with 5+ saves (his game measured against what was expected of him:
## PlayerForm's grade), or 8+ saves at 60%+; a next game he starts, with a save target he can make.
static func _when_keeper(c: Career, rv: Dictionary) -> Dictionary:
	var k := Postgame.keeper(rv)
	if k.is_empty() or not _next_game(c) or _ok(c, int(k.pid)) == null or not _free(c, int(k.pid)):
		return {}
	var good := int(_grade(rv, int(k.pid)).get("gr", 0)) == PlayerForm.GOOD and int(k.sv) >= 5
	if not good and not (int(k.sv) >= 8 and Postgame.save_pct(k) >= 0.6):
		return {}
	if not _can_challenge(c, int(k.pid), "keeper_confidence"):
		return {}
	return {"pid": int(k.pid), "vars": _vars(c, k, rv)}

## Your season's average goals for and against so far: [for, against, games] ([0, 0, 0] none yet).
static func season_goals(c: Career) -> Array:
	var gf := 0
	var ga := 0
	var n := 0
	for it in Schedule.team_games(c.schedule, c.school):
		var g: Dictionary = it[1]
		if g.r == null or not g.r is Dictionary or (g.r.get("s", []) as Array).size() < 2:
			continue
		var home: bool = g.h == c.school
		gf += int(g.r.s[0 if home else 1])
		ga += int(g.r.s[1 if home else 0])
		n += 1
	return [float(gf) / maxf(1, n), float(ga) / maxf(1, n), n]

## A win, or no more goals allowed than your season's average: the field player with the most
## steals + blocks (2 or more: his own, recorded), else the keeper graded GOOD (allowing 2+ under
## the average). Needs a next game and a defensive target he can make.
static func _when_defense(c: Career, rv: Dictionary) -> Dictionary:
	if not _next_game(c):
		return {}
	var ga := int(rv.team.g[1])
	var sg := season_goals(c)
	var avg: float = float(sg[1]) if int(sg[2]) >= 2 else 10.0
	if not rv.get("won", false) and float(ga) > avg:
		return {}
	var best := {}
	var best_v := 0
	for pl in rv.players:
		if pl.gk or _ok(c, int(pl.pid)) == null or not _free(c, int(pl.pid)):
			continue
		var d := _real(rv, pl, "st") + _real(rv, pl, "bl")
		if d >= 2 and d > best_v and _can_challenge(c, int(pl.pid), "defensive_masterclass"):
			best = pl
			best_v = d
	if best.is_empty():
		var k := Postgame.keeper(rv)
		if not k.is_empty() and float(ga) <= avg - 2.0 and int(_grade(rv, int(k.pid)).get("gr", 0)) == PlayerForm.GOOD \
				and _ok(c, int(k.pid)) != null and _free(c, int(k.pid)) and _can_challenge(c, int(k.pid), "defensive_masterclass"):
			best = k
	if best.is_empty():
		return {}
	var vars := _vars(c, best, rv)
	vars["opp_goals"] = "them to %d" % ga
	return {"pid": int(best.pid), "vars": vars}

## A loss, and a player who played with more BAD grades than GOOD in his recent games.
static func _when_learning(c: Career, rv: Dictionary) -> Dictionary:
	if rv.get("won", false) or not _next_game(c):
		return {}
	var pick := {}
	var low := 0
	for pl in rv.players:
		var p := _ok(c, int(pl.pid))
		if p == null or not _free(c, p.id):
			continue
		var run := PlayerForm.run_score(p.form)
		if run < low and _can_challenge(c, p.id, "learning_experience"):
			pick = pl
			low = run
	if pick.is_empty():
		return {}
	var p := c.team().find_id(int(pick.pid))
	var vars := _vars(c, pick, rv)
	var bad := p.form.filter(func(x): return int(x) == PlayerForm.BAD).size()
	vars["form"] = "%d BAD game%s in his last %d games" % [bad, "" if bad == 1 else "s", p.form.size()]
	return {"pid": p.id, "vars": vars}

## A real backup (on the bench, not suspended or hurt) who can legally start in your next game,
## with a target he can make AS A STARTER (that's what he'll be: the audit's fix, his difficulty
## once came from his bench role), and nothing else riding on it.
static func _when_pmw(c: Career, rv: Dictionary) -> Dictionary:
	if not _next_game(c) or not c.coach_pending.is_empty():
		return {}
	var t := c.team()
	var starters := t.starters()
	var cands: Array = []
	for p in t.roster:
		if p in starters or p.is_suspended() or p.is_injured():
			continue
		var pr := promotion(t, p)
		if not pr.is_empty() and _can_challenge(c, p.id, "prove_me_wrong", true):
			cands.append([p, pr])
	if cands.is_empty():
		return {}
	cands.sort_custom(func(a, b): return (a[0] as PoloPlayer).overall() > (b[0] as PoloPlayer).overall())
	var it: Array = cands[c.rng.randi() % mini(3, cands.size())]
	var p: PoloPlayer = it[0]
	var vars := _vars(c, _pl(rv, p.id), rv, p)
	vars["pos"] = p.pos_long().to_lower()
	vars["displaced"] = (t.find_id(int(it[1].displaced)) as PoloPlayer).short_name().to_upper()
	return {"pid": p.id, "vars": vars, "place": int(it[1].place), "displaced": int(it[1].displaced), "starting": true}

## PROTECT YOUR STAR (`star` true) and A ROUGH NIGHT: a starter graded BAD in this game whose grade
## really costs him (risk(): the same grade forgiven against the grade as it stands, both read off
## PlayerForm's own bar). PROTECT YOUR STAR: it costs him a Hot Star, HOT momentum, or a bar that
## stood at 50%+; A ROUGH NIGHT: a smaller bar (but never nothing at risk). The one with the most at
## stake; the grade's state saved with the event (grade) so it can only ever be applied to it.
static func _when_protect(c: Career, rv: Dictionary, star: bool) -> Dictionary:
	var best := {}
	var best_v := 0.0
	for g in rv.get("grades", []):
		if int(g.get("gr", 0)) != PlayerForm.BAD:
			continue
		var p := _ok(c, int(g.pid))
		if p == null or not _free(c, p.id) or p.form != (g.get("form", []) as Array) or p.heat != int(g.get("heat1", -1)):
			continue
		var rk := risk(c, p, g)
		if not bool(rk.ok):
			continue
		var big := bool(rk.star) or int(rk.keep_heat) > 0 or int(rk.keep_pct) >= 50
		if big != star:
			continue
		var v := float(rk.loss) + (100.0 if bool(rk.star) else 0.0) + float(rk.keep_pct) * 0.1
		if v > best_v:
			best_v = v
			var pl := _pl(rv, p.id)
			var vars := _vars(c, pl, rv, p)
			vars["rough"] = _rough_words(pl)
			best = {"pid": p.id, "vars": vars, "grade": g.duplicate(true)}
	return best

## A rough game in words, from his own line: "He took 6 shots and didn't score." / "He let in 11."
static func _rough_words(pl: Dictionary) -> String:
	if pl.is_empty():
		return "The grade says it all."
	if pl.get("gk", false):
		return "He made %d saves but let in %d." % [int(pl.get("sv", 0)), int(pl.get("ga", 0))]
	if int(pl.get("sh", 0)) >= 3 and int(pl.get("g", 0)) == 0:
		return "He took %d shots and didn't score." % int(pl.sh)
	if int(pl.get("g", 0)) == 0 and int(pl.get("a", 0)) == 0:
		return "No goals, no assists, and the grade to match."
	return "The staff graded his game BAD."

## A field starter who committed DISCIPLINE_EXCL+ exclusions in this game (the box score's own
## count, penalty fouls included), with your next game to answer it in. One of the two answers must
## be possible: a legal seven without him (SET AN EXAMPLE) or the Polo Points for the private word.
static func _when_discipline(c: Career, rv: Dictionary) -> Dictionary:
	if not _next_game(c):
		return {}
	var t := c.team()
	var pick := {}
	for pl in rv.players:
		if pl.gk or int(pl.get("ex", 0)) < DISCIPLINE_EXCL:
			continue
		var p := _ok(c, int(pl.pid))
		if p == null or not _free(c, p.id) or not p in t.starters():
			continue
		if suspension_ok(t, p) == null and c.wallet() < int(DILEMMA_COST.practice_discipline):
			continue
		if pick.is_empty() or int(pl.ex) > int(pick.ex):
			pick = pl
	if pick.is_empty():
		return {}
	var vars := _vars(c, pick, rv)
	vars["excl"] = str(int(pick.ex))
	return {"pid": int(pick.pid), "vars": vars}

## A win by one or two (a shootout too) with a training week ahead that carries injury risk (not
## RECOVERY, not knocked out); the three who did the most work (heavy).
static func _when_cost(c: Career, rv: Dictionary) -> Dictionary:
	var g: Array = rv.team.g
	if not rv.get("won", false) or int(g[0]) - int(g[1]) > 2 or not _next_game(c) or Training.injury_chance(c) <= 0.0 or c.is_eliminated():
		return {}
	var load: Array = rv.players.filter(func(pl): return _ok(c, int(pl.pid)) != null and not c.team().find_id(int(pl.pid)).is_injured())
	load.sort_custom(func(a, b): return _work(rv, a) > _work(rv, b))
	var heavy: Array = load.slice(0, 3)
	if heavy.size() < 2:
		return {}
	var vars := _vars(c, heavy[0], rv)
	vars["heavy"] = ", ".join(heavy.map(func(pl): return String(pl.name).to_upper()))
	return {"pid": int(heavy[0].pid), "vars": vars, "heavy": heavy.map(func(pl): return int(pl.pid))}

static func _work(rv: Dictionary, pl: Dictionary) -> float:
	if pl.gk:
		return float(pl.sv) * 0.5
	return float(pl.g) + float(pl.a) + _real(rv, pl, "st") + _real(rv, pl, "bl") + float(pl.get("sh", 0)) * 0.25

## A real accomplishment: a win by 5+, or the third straight win or more.
static func _when_ripple(c: Career, rv: Dictionary) -> Dictionary:
	if not rv.get("won", false):
		return {}
	var g: Array = rv.team.g
	var streak := int(rv.get("streak", 0))
	var feat := ""
	if streak >= 3:
		feat = "%d straight wins, the latest %d-%d." % [streak, int(g[0]), int(g[1])]
	elif int(g[0]) - int(g[1]) >= 5:
		feat = "A %d-%d win, and nobody saw it coming that big." % [int(g[0]), int(g[1])]
	if feat == "" or not _next_game(c):
		return {}
	return {"vars": {"feat": feat}, "streak": streak}

## Is the next game a big one? A playoff game, a top-two team in your conference, or a top-20 team.
static func big_game(c: Career) -> bool:
	var ng := c.next_game()
	if not ng.has("opp"):
		return false
	var opp := String(ng.opp)
	if Schedule.is_playoff(c.cur()):
		return true
	if (c.teams[opp] as PoloTeam).conf == c.team().conf and c.conf_rank(opp) <= 2:
		return true
	var rank := Poll.rank_in(Poll.latest(c), opp)
	return rank > 0 and rank <= 20

## Your next opponent is a big one: a playoff game, a top-two team in your conference, or a
## ranked team (the poll). What makes it big is saved with it (why, kind), for its objective.
static func _when_rivalry(c: Career, rv: Dictionary) -> Dictionary:
	var ng := c.next_game()
	if not ng.has("opp"):
		return {}
	var opp := String(ng.opp)
	var why := ""
	var kind := ""
	var nr: Dictionary = c.schedule[c.week] if c.week < c.schedule.size() else {}
	for w in range(c.week, c.schedule.size()):
		if c.my_games(c.schedule[w]).any(func(g): return g.r == null):
			nr = c.schedule[w]
			break
	var rank := Poll.rank_in(Poll.latest(c), opp)
	if Schedule.is_playoff(nr):
		why = "It's the playoffs: lose and the season's over."
		kind = "playoff"
	elif (c.teams[opp] as PoloTeam).conf == c.team().conf and c.conf_rank(opp) <= 2:
		why = "They're %s in the conference standings." % ["", "first", "second"][c.conf_rank(opp)]
		kind = "conf"
	elif rank > 0 and rank <= 20:
		why = "They're ranked #%d in the country." % rank
		kind = "ranked"
	if why == "":
		return {}
	return {"vars": {"opp": _opp_name(c, opp), "why": why}, "opp": opp, "kind": kind, "rank": rank}

## The next game's expected goals, [yours, theirs] (the scoring engine's own pregame numbers), or [] with no next game.
static func next_xg(c: Career) -> Array:
	var ng := c.next_game()
	if not ng.has("opp") or not c.teams.has(String(ng.opp)):
		return []
	return GameSim.pregame_expected(c.team(), c.teams[String(ng.opp)], bool(ng.get("home", true)), bool(ng.get("neutral", false)))

## You're the clear favorite in your next game (expected to win it by 3 or more), and it isn't
## already a big game (that's THE BIG RIVALRY's).
static func _when_trap(c: Career, rv: Dictionary) -> Dictionary:
	var xg := next_xg(c)
	if xg.is_empty() or float(xg[0]) - float(xg[1]) < 3.0 or big_game(c):
		return {}
	var opp := String(c.next_game().opp)
	return {"vars": {"opp": _opp_name(c, opp)}, "opp": opp}

## A win allowing 6 or fewer, or 3+ under your season's average against; a next game to back it up.
static func _when_lockdown(c: Career, rv: Dictionary) -> Dictionary:
	if not rv.get("won", false) or not _next_game(c):
		return {}
	var ga := int(rv.team.g[1])
	var sg := season_goals(c)
	if ga > 6 and not (int(sg[2]) >= 3 and float(ga) <= float(sg[1]) - 3.0):
		return {}
	var opp := String(c.next_game().opp)
	var last := String(rv.get("opp", ""))
	return {"vars": {"opp": _opp_name(c, opp), "ga": str(ga), "last_opp": _opp_name(c, last) if c.teams.has(last) else "them"}, "opp": opp}

static func _opp_name(c: Career, id: String) -> String:
	return Colleges.display_name((c.teams[id] as PoloTeam).name).to_upper() if c.teams.has(id) else "YOUR NEXT OPPONENT"

## Where `p` (a backup) could start: the lineup place he's most natural in, legally (the place's
## position rules, two lefties at most), the weakest man there going to the bench.
## {place, displaced} or {}.
static func promotion(t: PoloTeam, p: PoloPlayer) -> Dictionary:
	var seven: Array = t.starters()
	if seven.size() < PoloTeam.STARTERS or p in seven:
		return {}
	var best := {}
	var best_key := []
	for i in PoloTeam.STARTERS:
		if not PoloTeam.fits(p, i):
			continue
		var trial := seven.duplicate()
		trial[i] = p
		if not PoloTeam.legal(trial) or trial.filter(func(q: PoloPlayer): return q.is_lefty()).size() > 2:
			continue
		var key := [PoloTeam.fit_rank(p, i), (seven[i] as PoloPlayer).overall()]
		if best.is_empty() or key < best_key:
			best = {"place": i, "displaced": (seven[i] as PoloPlayer).id}
			best_key = key
	return best

## Suspending `p` leaves a legal seven with a keeper in goal: the man who'd take his place
## (null if it doesn't). Changes nothing.
static func suspension_ok(t: PoloTeam, p: PoloPlayer) -> PoloPlayer:
	var before := t.starters()
	var i := before.find(p)
	p.susp += 1
	var after := t.starters()
	p.susp -= 1
	if after.size() < PoloTeam.STARTERS or not PoloTeam.legal(after) or not after[0].is_keeper():
		return null
	if i >= 0 and after[i] != p:
		return after[i]
	for q in after:
		if not q in before:
			return q
	return null

static func _pl(rv: Dictionary, pid: int) -> Dictionary:
	for pl in rv.get("players", []):
		if int(pl.pid) == pid:
			return pl
	return {}

## A story's numbers, all from the game's record: his name, class, his line.
static func _vars(c: Career, pl: Dictionary, rv: Dictionary, p: PoloPlayer = null) -> Dictionary:
	if p == null:
		p = c.team().find_id(int(pl.get("pid", 0)))
	var g: Array = rv.get("team", {}).get("g", [0, 0])
	var out := {"name": p.short_name().to_upper() if p != null else "", "cls": ["", "freshman", "sophomore", "junior", "senior"][clampi(p.year if p != null else 1, 0, 4)],
		"score": "%d-%d" % [int(g[0]), int(g[1])]}
	out["Cls"] = String(out.cls).capitalize()
	if not pl.is_empty():
		out["line"] = game_line(pl, rv)
		out["saves"] = str(int(pl.get("sv", 0)))
		out["save_pct"] = str(roundi(Postgame.save_pct(pl) * 100.0)) if pl.get("gk", false) else "0"
	return out

## A player's game in words: "12 saves", "2 goals and 4 assists", "3 steals and 2 blocks" (only
## what the game recorded).
static func game_line(pl: Dictionary, rv: Dictionary = {}) -> String:
	if pl.get("gk", false):
		return "%d saves" % int(pl.sv)
	var parts := PackedStringArray()
	for k in [["g", "goal"], ["a", "assist"], ["st", "steal"], ["bl", "block"]]:
		var n := _real(rv, pl, k[0])
		if n > 0:
			parts.append("%d %s%s" % [n, k[1], "" if n == 1 else "s"])
	if parts.is_empty():
		return "a quiet line"
	if parts.size() == 1:
		return parts[0]
	return ", ".join(parts.slice(0, parts.size() - 1)) + " and " + parts[parts.size() - 1]

# ------------------------------------------------------------------ the dilemmas' stakes
## What a BAD grade is costing `p` right now, read off PlayerForm's own bar: his state as it is
## (the grade applied, as the game applied it) against the same game with that one grade forgiven
## (NORMAL instead of BAD: the protection, forgive()). `g`: the grade's saved state (grade_info /
## the event's "grade"). Nothing changes. {ok (it costs him something, and the protection is
## possible), keep_pct, now_pct, keep_label, now_label, keep_st, now_st, keep_heat, now_heat,
## star (the grade cost him a Hot Star he'd keep), loss (percentage points of the bar)}.
static func risk(c: Career, p: PoloPlayer, g: Dictionary) -> Dictionary:
	var out := {"ok": false, "keep_pct": 0, "now_pct": 0, "keep_label": "", "now_label": "", "keep_st": "", "now_st": "",
		"keep_heat": 0, "now_heat": 0, "star": false, "loss": 0}
	if p == null or p.form.is_empty() or int(p.form.back()) != PlayerForm.BAD:
		return out
	var m1 := PlayerForm.momentum(p)
	out.now_pct = bar_pct(p)
	out.now_label = String(m1.bar_label)
	out.now_st = String(m1.status)
	out.now_heat = p.heat
	var keep: Dictionary = _with_forgiven(c, p, g, func():
		return {"pct": bar_pct(p), "m": PlayerForm.momentum(p), "heat": p.heat, "prog": PlayerForm.progress_of(p)})
	out.keep_pct = int(keep.pct)
	out.keep_label = String(keep.m.bar_label)
	out.keep_st = String(keep.m.status)
	out.keep_heat = int(keep.heat)
	out.star = int(keep.heat) > p.heat
	if out.star:
		out.loss = int(keep.pct)
	else:
		out.loss = maxi(0, int(keep.pct) - int(out.now_pct))
	# (the bar can read the same while the run under it still fell: a HOT player's hold bar)
	var moved: bool = float(keep.prog) > PlayerForm.progress_of(p) + 0.0001
	out.ok = bool(out.star) or (int(out.loss) > 0 and moved)
	return out

## Runs `f` with `p`'s last grade forgiven (NORMAL instead of BAD) and the Hot Star that grade
## cost him given back if it would have stayed (forgive's rule), then puts him back exactly as he
## was. Returns what `f` returns.
static func _with_forgiven(c: Career, p: PoloPlayer, g: Dictionary, f: Callable) -> Variant:
	var form := p.form.duplicate()
	var heat := p.heat
	var hb := p.heat_bonus
	_forgive_grade(c, p, g)
	var out: Variant = f.call()
	p.form = form
	p.heat = heat
	p.heat_bonus = hb
	return out

## THE PROTECTION: his last grade, the BAD one, forgiven (NORMAL instead), so the setback the game
## gave him is never applied at all (no penalty taken and then handed back: the grade itself is
## what moves his bar, and it's that grade that changes). The Hot Star that grade cooled him out
## of comes back too, if a NORMAL game would have kept it (PlayerForm.target_heat with his heat
## before the game) and his team still has a free HOT SLOT for it. Nothing else of his moves.
static func _forgive_grade(c: Career, p: PoloPlayer, g: Dictionary) -> void:
	if p.form.is_empty() or int(p.form.back()) != PlayerForm.BAD:
		return
	p.form[p.form.size() - 1] = 0
	var h0 := int(g.get("heat0", p.heat))
	if h0 > p.heat and PlayerForm.target_heat(p.form, h0, p.heat_bonus) >= h0:
		var t := c.team()
		if p.heat > 0 or PlayerForm.hot_count(t) < PlayerForm.HOT_SLOTS:
			p.heat = h0

## A HEATING UP dilemma's player as the protection would keep him (his card_snap with the BAD grade
## forgiven), read without changing him: the progression card's "before" for both answers (DEFEND
## HIM: held there; HOLD HIM ACCOUNTABLE: dropping from there to where he is). {} otherwise.
static func kept_snap(c: Career, ev: Dictionary) -> Dictionary:
	if not String(ev.get("id", "")) in ["protect_your_star", "rough_night"]:
		return {}
	var p := c.team().find_id(int(ev.get("pid", -1)))
	if not bool(risk(c, p, ev.get("grade", {})).ok):
		return {}
	return _with_forgiven(c, p, ev.get("grade", {}), func(): return card_snap(p))

## HOLD HIM ACCOUNTABLE's card start (MOMENTUM SLIPPED): where the protection would have kept his
## bar, read on the bar he really has now (his heat as it is, the BAD grade forgiven). kept_snap
## reads it at the heat the protection would also have given back, and a Hot Star's hold bar is
## a different scale from the progress bar under it (VERY HOT's MOMENTUM 50% is more than HOT's
## 2ND HOT STAR PROGRESS 75%): the card would have animated a loss forward. Same bar, same scale:
## the start is never below where he is now, so a setback only ever drains. Its status and stars
## are still the kept ones (what he had). {} when there's nothing at risk.
static func setback_snap(c: Career, ev: Dictionary) -> Dictionary:
	var kept := kept_snap(c, ev)
	if kept.is_empty():
		return {}
	var p := c.team().find_id(int(ev.get("pid", -1)))
	var heat_now := p.heat
	var same: Dictionary = _with_forgiven(c, p, ev.get("grade", {}), func():
		p.heat = heat_now   # (the bar he's on now; _with_forgiven puts everything back after)
		return card_snap(p))
	var now := card_snap(p)
	var out := kept.duplicate()
	for k in ["bar", "bl", "next", "hb"]:
		out[k] = same[k]
	out["bar"] = maxf(float(same.bar), float(now.bar))
	return out

## The dilemma's stakes in two lines for the story panel: "CURRENT HEATING UP: 80%", "AT RISK:
## -33%" (or his Hot Star). [] for a dilemma that isn't about HEATING UP.
static func risk_lines(c: Career, ev: Dictionary) -> Array:
	if not String(ev.get("id", "")) in ["protect_your_star", "rough_night"]:
		return []
	var p := c.team().find_id(int(ev.get("pid", -1)))
	var rk := risk(c, p, ev.get("grade", {}))
	if not bool(rk.ok):
		return [["NOTHING AT RISK ANY MORE", "info"]]
	if bool(rk.star):
		return [["CURRENT: %s (%s)" % [_heat_words(int(rk.keep_heat)), String(rk.keep_st)], "info"], ["AT RISK: HIS HOT STAR", "bad"]]
	return [["CURRENT %s: %d%%" % [_bar_words(String(rk.keep_label)), int(rk.keep_pct)], "info"], ["AT RISK: -%d%%" % int(rk.loss), "bad"]]

## "HEATING UP" for the 1st Hot Star's bar (HOT STAR PROGRESS), else the bar's own label.
static func _bar_words(label: String) -> String:
	return "HEATING UP" if label == "HOT STAR PROGRESS" else label

static func _heat_words(h: int) -> String:
	return ["NO HOT STAR", "1 HOT STAR", "2 HOT STARS"][clampi(h, 0, 2)]

# ------------------------------------------------------------------ the player challenges
## THE PLAYER CHALLENGE OBJECTIVES: [stat, n, name]. Every stat is one the game records for each
## player in every game, played or simmed (goals, assists, steals, blocks, a keeper's saves), all
## of them HIS: a combined total adds his own two numbers (ga: goals + assists >= n; stbl: steals +
## blocks >= n), any mix counting (2 goals, a goal and an assist, or 2 assists all make GA 2). Every
## challenge is ONE number against ONE target: one bar, one condition. (The old two-stat AND
## targets, and_ga / and_stbl, are retired: a save's are converted to combined ones, combined_target.)
## A keeper's are total saves, never a save percentage.
const OBJECTIVES := {
	"g1": ["g", 1, "SCORING CHALLENGE"], "g2": ["g", 2, "SCORING CHALLENGE"], "g3": ["g", 3, "SCORING CHALLENGE"],
	"a1": ["a", 1, "PLAYMAKER CHALLENGE"], "a2": ["a", 2, "PLAYMAKER CHALLENGE"], "a3": ["a", 3, "PLAYMAKER CHALLENGE"],
	"ga2": ["ga", 2, "ALL-AROUND PERFORMANCE"], "ga3": ["ga", 3, "OFFENSIVE CONTRIBUTION"], "ga4": ["ga", 4, "COMPLETE ATTACKER"],
	"st1": ["st", 1, "STEAL CHALLENGE"], "st2": ["st", 2, "STEAL CHALLENGE"],
	"bl1": ["bl", 1, "BLOCK CHALLENGE"], "bl2": ["bl", 2, "BLOCK CHALLENGE"],
	"stbl2": ["stbl", 2, "DEFENSIVE IMPACT"], "stbl3": ["stbl", 3, "DEFENSIVE MASTERCLASS"], "stbl4": ["stbl", 4, "COMPLETE DEFENDER"],
	"sv4": ["sv", 4, "GOALKEEPER CHALLENGE"], "sv6": ["sv", 6, "GOALKEEPER CHALLENGE"], "sv8": ["sv", 8, "GOALKEEPER CHALLENGE"],
	"sv10": ["sv", 10, "GOALKEEPER CHALLENGE"],
}
## The objectives by family, and which families each event's challenge can come from (a keeper's
## is always "keeper").
const FAMILIES := {"score": ["g1", "g2", "g3"], "pass": ["a1", "a2", "a3"], "combo": ["ga2", "ga3", "ga4"],
	"steal": ["st1", "st2"], "block": ["bl1", "bl2"], "defcombo": ["stbl2", "stbl3", "stbl4"], "keeper": ["sv4", "sv6", "sv8", "sv10"]}
const EVENT_FAMILIES := {
	"star_in_making": ["score", "pass", "combo"],
	"captains_speech": ["score", "pass", "combo", "steal", "defcombo"],
	"keeper_confidence": ["keeper"],
	"defensive_masterclass": ["steal", "block", "defcombo"],
	"learning_experience": ["score", "pass", "combo", "steal", "block", "defcombo"],
	"prove_me_wrong": ["score", "pass", "combo", "steal", "defcombo"],
}
## A family's weight in the draw (so the combined totals don't crowd out the rest).
const FAMILY_WEIGHT := {"score": 1.0, "pass": 1.0, "combo": 0.8, "steal": 1.0, "block": 0.8, "defcombo": 1.0, "keeper": 1.0}
## THE DIFFICULTY: how likely he is to make it (objective_p, from his own expected line), as a
## tier: easy at TIER_P.easy+, medium at .medium+, hard at .hard+. Anything likelier than P_MAX is
## no challenge; anything under TIER_P.hard is no fair one (never offered).
const TIER_P := {"easy": 0.55, "medium": 0.33, "hard": 0.15}
const P_MAX := 0.88
## Each event's taste in difficulty (a breakout is pushed, a slump eased back in).
const EVENT_TIERS := {
	"star_in_making": {"easy": 0.5, "medium": 1.0, "hard": 1.5}, "captains_speech": {"easy": 1.0, "medium": 1.5, "hard": 1.0},
	"keeper_confidence": {"easy": 1.0, "medium": 1.5, "hard": 1.0}, "defensive_masterclass": {"easy": 1.0, "medium": 1.5, "hard": 1.0},
	"learning_experience": {"easy": 2.0, "medium": 1.0, "hard": 0.3}, "prove_me_wrong": {"easy": 1.0, "medium": 1.5, "hard": 1.0},
}
## THE SPECIAL CHALLENGE's target: past every normal one he could be set, at about SPECIAL_P (a
## real long shot, never an impossible one), in its event's stat: goals (A STAR IN THE MAKING),
## steals + blocks (DEFENSIVE LEGEND), saves (a keeper's, any of them).
const SPECIAL_P := 0.10
const SPECIAL_STAT := {"star_in_making": "g", "defensive_masterclass": "stbl", "keeper_confidence": "sv"}

## His expected line for one game, {g, a, st, bl, sv}: what the challenge's difficulty is judged
## against. A blend of this season's numbers (and half of last season's), per game played, with
## what his ratings and position say a player in his place on your seven should record (prior),
## so a backup's 0.5 goals a game and a star's 3 are each judged as what they are; then his
## playing time: a starter all of it, a man on the bench (unless `starting`: PROVE ME WRONG's
## backup, who will start) only BENCH_SHARE of it.
const PRIOR_GAMES := 3.0
const BENCH_SHARE := 0.2
## The prior: a seven's numbers in one game (the scoring engine's, measured over simulated
## seasons: --test coach_overhaul_measure), shared out by the ratings that make them.
const TEAM_ASSIST_SHARE := 0.53   # assists per goal
const TEAM_STEALS := 2.6
const TEAM_BLOCKS := 1.45
const KEEPER_SAVES := 4.0

static func expected_line(c: Career, p: PoloPlayer, starting: bool = false) -> Dictionary:
	var out := {"g": 0.0, "a": 0.0, "st": 0.0, "bl": 0.0, "sv": 0.0}
	if p == null:
		return out
	var t := c.team()
	var seven: Array = t.starters()
	var field: Array = seven.filter(func(q: PoloPlayer): return not q.is_keeper() and q != p)
	var xg := next_xg(c)
	var goals: float = float(xg[0]) if not xg.is_empty() else 10.0
	var prior := {"g": 0.0, "a": 0.0, "st": 0.0, "bl": 0.0, "sv": 0.0}
	if p.is_keeper():
		prior.sv = KEEPER_SAVES
	else:
		var share := func(w: Callable) -> float:
			var mine := maxf(0.0, float(w.call(p)))
			var total := mine
			for q in field:
				total += maxf(0.0, float(w.call(q)))
			return mine / total if total > 0.0 else 1.0 / 6.0
		prior.g = goals * float(share.call(func(q): return PlayerForm.shot_weight(q)))
		prior.a = goals * TEAM_ASSIST_SHARE * float(share.call(func(q): return float(q.passing)))
		prior.st = TEAM_STEALS * float(share.call(func(q): return PlayerForm.block_weight(q)))
		prior.bl = TEAM_BLOCKS * float(share.call(func(q): return PlayerForm.block_weight(q)))
	var gp := float(p.stats.get("gp", 0))
	var last: Dictionary = (p.seasons.back() as Dictionary).get("stats", {}) if not p.seasons.is_empty() else {}
	gp += 0.5 * float(last.get("gp", 0))
	var role := 1.0 if starting or p in seven else BENCH_SHARE
	for k in out:
		var have := float(p.stats.get(k, 0)) + 0.5 * float(last.get(k, 0))
		out[k] = (have + float(prior[k]) * PRIOR_GAMES) / (gp + PRIOR_GAMES) * role
	return out

## P(X >= n) for a Poisson count with mean `lam`.
static func p_at_least(lam: float, n: int) -> float:
	if n <= 0:
		return 1.0
	lam = maxf(0.0, lam)
	var term := exp(-lam)
	var below := term
	for k in range(1, n):
		term *= lam / k
		below += term
	return clampf(1.0 - below, 0.0, 1.0)

## How likely his expected line `lam` makes objective `stat` >= `n`: a combined total's two
## numbers added.
static func objective_p(lam: Dictionary, stat: String, n: int) -> float:
	match stat:
		"ga": return p_at_least(float(lam.g) + float(lam.a), n)
		"stbl": return p_at_least(float(lam.st) + float(lam.bl), n)
	return p_at_least(float(lam.get(stat, 0.0)), n)

static func objective_tier(pr: float) -> String:
	if pr >= float(TIER_P.easy):
		return "easy"
	if pr >= float(TIER_P.medium):
		return "medium"
	return "hard"

## Every fair objective event `id` could set player `p`: [[objective id, probability, tier, family], ...].
static func objectives_for(c: Career, p: PoloPlayer, id: String, starting: bool = false) -> Array:
	var out: Array = []
	if p == null:
		return out
	var lam := expected_line(c, p, starting)
	var fams: Array = ["keeper"] if p.is_keeper() else (EVENT_FAMILIES.get(id, ["score", "combo"]) as Array).filter(func(f): return f != "keeper")
	for f in fams:
		for oid in FAMILIES[f]:
			var o: Array = OBJECTIVES[oid]
			var pr := objective_p(lam, String(o[0]), int(o[1]))
			if pr >= float(TIER_P.hard) and pr <= P_MAX:
				out.append([oid, pr, objective_tier(pr), f])
	return out

## Can `pid` be set a fair challenge for event `id` (a special one needs nothing more: its target
## is set from the same line)?
static func _can_challenge(c: Career, pid: int, id: String, starting: bool = false) -> bool:
	return not objectives_for(c, c.team().find_id(pid), id, starting).is_empty()

## The next-game target for a player's challenge: {stat, n, label ("SCORE 2 GOALS"), name
## ("SCORING CHALLENGE"), tier, obj, p (how likely he was judged to make it)}; {} for a team one or
## when nothing fair fits. Decided once when the event is made (saved in ev.target) and saved with
## the challenge; for an event made without one, worked out the same way every time: a fair
## objective (objectives_for) drawn by its event's taste in difficulty and its family's weight, not
## the one his last challenge used when there's another (so they rotate).
static func challenge(c: Career, ev: Dictionary) -> Dictionary:
	if category(ev) != "dev":
		return {}
	if ev.get("target", {}) is Dictionary and not (ev.get("target", {}) as Dictionary).is_empty():
		return combined_target((ev.target as Dictionary).duplicate())
	var id := String(ev.get("id", ""))
	var p := c.team().find_id(int(ev.get("pid", 0)))
	if p == null:
		return {}
	var starting := bool(ev.get("starting", false)) or id == "prove_me_wrong"
	var opts := objectives_for(c, p, id, starting)
	if opts.is_empty():
		return {}
	var seed := absi(hash([int(ev.get("year", c.year)), int(ev.get("week", c.week)), p.id, id]))
	if is_special(ev):
		return _special_target(c, p, id, opts, starting)
	var last := ""
	for r in c.coach_results:
		if int(r.get("pid", -1)) == p.id and r.has("obj"):
			last = String(r.obj)
	var tastes: Dictionary = EVENT_TIERS.get(id, {"easy": 1.0, "medium": 1.0, "hard": 1.0})
	var w := func(o: Array) -> float:
		return float(tastes.get(String(o[2]), 1.0)) * float(FAMILY_WEIGHT.get(String(o[3]), 1.0)) * (0.15 if String(o[0]) == last and opts.size() > 1 else 1.0)
	var total := 0.0
	for o in opts:
		total += w.call(o)
	var die := RandomNumberGenerator.new()
	die.seed = seed
	var pick := die.randf() * total
	var chosen: Array = opts.back()
	for o in opts:
		pick -= w.call(o)
		if pick <= 0.0:
			chosen = o
			break
	var ob: Array = OBJECTIVES[String(chosen[0])]
	return _target(String(ob[0]), int(ob[1]), String(chosen[2]), false, String(chosen[0]), float(chosen[1]))

## THE SPECIAL CHALLENGE's target: in its event's stat (SPECIAL_STAT: a keeper's are saves), the
## smallest number past every normal objective he could be set where his chance is about
## SPECIAL_P or less.
static func _special_target(c: Career, p: PoloPlayer, id: String, opts: Array, starting: bool) -> Dictionary:
	var stat: String = "sv" if p.is_keeper() else String(SPECIAL_STAT.get(id, "g"))
	var lam := expected_line(c, p, starting)
	var floor_n := 1
	for o in opts:
		var ob: Array = OBJECTIVES[String(o[0])]
		if String(ob[0]) == stat or (stat == "stbl" and String(ob[0]) in ["st", "bl"]):
			floor_n = maxi(floor_n, int(ob[1]) + 1)
	var n := maxi(floor_n, 2)
	while n < 30 and objective_p(lam, stat, n) > SPECIAL_P:
		n += 1
	return _target(stat, n, "special", true, "special_%s" % stat, objective_p(lam, stat, n))

## A target in words: SCORE 2 GOALS, RECORD 1 ASSIST, RECORD 2 GOALS + ASSISTS, RECORD 4 STEALS +
## BLOCKS, MAKE 6 SAVES.
static func target_label(stat: String, n: int) -> String:
	var s := func(w: String) -> String: return w if n == 1 else w + "S"
	match stat:
		"g": return "SCORE %d %s" % [n, s.call("GOAL")]
		"a": return "RECORD %d %s" % [n, s.call("ASSIST")]
		"st": return "RECORD %d %s" % [n, s.call("STEAL")]
		"bl": return "RECORD %d %s" % [n, s.call("BLOCK")]
		"sv": return "MAKE %d %s" % [n, s.call("SAVE")]
		"ga", "and_ga": return "RECORD %d GOALS + ASSISTS" % n
		"stbl", "and_stbl": return "RECORD %d STEALS + BLOCKS" % n
	return "%d %s" % [n, stat.to_upper()]

static func _target(stat: String, n: int, tier: String, special: bool, obj: String = "", pr: float = -1.0) -> Dictionary:
	var name := "SPECIAL CHALLENGE" if special else ""
	if not special:
		for k in OBJECTIVES:
			if String(OBJECTIVES[k][0]) == stat and int(OBJECTIVES[k][1]) == n:
				name = String(OBJECTIVES[k][2])
		if name == "":
			name = "COACHING CHALLENGE"
	var out := {"stat": stat, "n": n, "label": target_label(stat, n), "name": name, "tier": tier, "obj": obj if obj != "" else "%s%d" % [stat, n]}
	if pr >= 0.0:
		out["p"] = snappedf(pr, 0.001)
	return out

## A challenge riding on the next game (a Career.coach_pending entry), as the confirmation screen
## and every challenge panel show it: {name (STEAL CHALLENGE / TEAM CHALLENGE), objective (FORTER
## - MAKE 4 SAVES / WIN BY 3 OR MORE), stat, n (its bar: "" and 1 for a team result), rows (its
## rewards as reward_rows: what it pays if it's made), miss (IF FAILED), effects (what it changes
## in the lineup)}. Read only, from what was saved: the same numbers award_game will pay.
static func pending_view(c: Career, e: Dictionary) -> Dictionary:
	var pid := int(e.get("pid", -1))
	var stat := String(e.get("stat", ""))
	var out := {"name": String(e.get("name", "")), "objective": String(e.get("label", "")), "stat": stat,
		"n": int(e.get("n", 1)) if stat != "" else 1, "rows": [], "miss": "NO BONUS", "effects": []}
	if String(out.name) == "":
		out.name = "TEAM CHALLENGE" if bool(e.get("team_ch", false)) else "COACHING CHALLENGE"
	if stat != "" and pid >= 0 and not bool(e.get("team_ch", false)):
		out.objective = "%s - %s" % [_name(c, pid), target_label(stat, int(e.n))]
	var max_pp := int(e.get("max_pp", 0))
	var p := c.team().find_id(pid)
	var xp := int(e.get("rxp", 0))
	if p != null and xp > 0 and max_pp <= 0:
		xp = mini(xp, maxi(0, Development.xp_room(p)))
	out.rows = reward_rows(xp if max_pp <= 0 else 0, int(e.get("rpct", 0)), int(e.get("pp", 0)) - max_pp, max_pp)
	if String(e.get("k", "")) == "pmw" and e.has("displaced"):
		out.effects = [["%s STARTS NEXT GAME" % _name(c, pid), "info"], ["%s MOVES TO THE BENCH" % _name(c, int(e.displaced)), "info"]]
	return out

## A retired two-stat AND target (and_ga: N goals AND N assists; and_stbl: N steals AND N
## blocks) as the ONE combined total that replaced it: goals + assists (steals + blocks) >= 2N,
## any mix. Anything else is returned as it was. `t` is changed in place and returned (a saved
## target, or a Career.coach_pending entry: its label follows).
static func combined_target(t: Dictionary) -> Dictionary:
	var stat := String(t.get("stat", ""))
	if not stat in ["and_ga", "and_stbl"]:
		return t
	var n := int(t.get("n", 1)) * 2
	t["stat"] = stat.substr(4)
	t["n"] = n
	t["label"] = target_label(String(t.stat), n)
	if t.has("obj"):
		t["obj"] = "%s%d" % [String(t.stat), n]
	return t

## A PROGRAM OPPORTUNITY's team result for answer B: {need ("win" | "margin" | "hold"), n, label}.
## Decided once when the event is made (saved in ev.team_goal).
##   RECRUITING RIPPLE   win the next game (on a streak: MAKE IT N STRAIGHT)
##   THE BIG RIVALRY     win it (WIN AND ADVANCE / BEAT #N / WIN THE CONFERENCE SHOWDOWN); the rare
##                       special: win by SPECIAL_MARGIN+
##   THE TRAP GAME       win by 3+
##   LOCKDOWN            hold them to your season's usual goals against less 2 (never under 4, never
##                       over 7)
static func team_goal(c: Career, ev: Dictionary) -> Dictionary:
	if ev.get("team_goal", {}) is Dictionary and not (ev.get("team_goal", {}) as Dictionary).is_empty():
		return (ev.team_goal as Dictionary).duplicate()
	var id := String(ev.get("id", ""))
	var opp := _opp_name(c, String(ev.get("opp", c.next_game().get("opp", ""))))
	match id:
		"recruiting_ripple":
			var streak := int(ev.get("streak", 0))
			return {"need": "win", "n": 0, "label": "WIN NEXT GAME: MAKE IT %d STRAIGHT" % (streak + 1) if streak >= 2 else "WIN NEXT GAME"}
		"big_rivalry":
			if is_special(ev):
				return {"need": "margin", "n": SPECIAL_MARGIN, "label": "BEAT %s BY %d OR MORE" % [opp, SPECIAL_MARGIN]}
			match String(ev.get("kind", "")):
				"playoff": return {"need": "win", "n": 0, "label": "WIN AND ADVANCE"}
				"ranked": return {"need": "win", "n": 0, "label": "BEAT #%d %s" % [int(ev.get("rank", 0)), opp]}
				"conf": return {"need": "win", "n": 0, "label": "WIN THE CONFERENCE SHOWDOWN"}
			return {"need": "win", "n": 0, "label": "BEAT %s" % opp}
		"trap_game":
			return {"need": "margin", "n": 3, "label": "WIN BY 3 OR MORE"}
		"lockdown":
			var sg := season_goals(c)
			var base: float = float(sg[1]) if int(sg[2]) >= 3 else 9.0
			var n := clampi(roundi(base) - 2, 4, 7)
			return {"need": "hold", "n": n, "label": "HOLD %s TO %d OR FEWER" % [opp, n]}
	return {"need": "win", "n": 0, "label": "WIN NEXT GAME"}

## Was a team result met? `score` [yours, theirs].
static func team_met(need: String, n: int, won: bool, score: Array) -> bool:
	var d := int(score[0]) - int(score[1]) if score.size() >= 2 else 0
	match need:
		"lose": return not won
		"margin": return won and d >= n
		"hold": return score.size() >= 2 and int(score[1]) <= n
	return won

# ------------------------------------------------------------------ the stakes
## What answer `i` offers, as its card shows it (and exactly what apply() and award_game pay or take):
##   head     "GUARANTEED", B's objective ("SCORE 3 GOALS NEXT GAME", "WIN BY 3 OR MORE"), or a
##            dilemma's "SPEND 5 POLO POINTS" / "KEEP YOUR POLO POINTS"
##   stat, n  B's player target ("" for a team result); name: its challenge's name; tier
##   team     B is the team's (a result) rather than one player's line
##   xp, hot, pp, cost   its rewards as they'll really be paid (XP he can use, HEATING UP in
##            percentage points of his bar, Polo Points earned) or the Polo Points it takes
##   xp_offer the XP the answer carries before his potential's cap (xp is what fits under it now)
##   rows     the rewards and costs in words, [[text, kind]]: "+80 XP" xp, "+15% HEATING UP" hot,
##            "+7 POLO POINTS" pp, "-5 POLO POINTS" cost, "PRESERVE 80% HEATING UP" keep,
##            "-33% HEATING UP" loss, notes "info" (a cap: "ONLY 30 XP FITS UNDER HIS POTENTIAL")
##   miss     B's "FAILURE: NO BONUS" ("" for A and for dilemmas)
##   effects  what the answer changes in the game itself: [[text, "bad" | "info"]]
static func offer(c: Career, ev: Dictionary, i: int) -> Dictionary:
	var id := String(ev.get("id", ""))
	var pid := int(ev.get("pid", 0))
	var who := _name(c, pid)
	var p := c.team().find_id(pid)
	var rw := rewards(c, ev, i)
	var out := {"head": "GUARANTEED", "stat": "", "n": 1, "name": "", "team": false, "miss": "", "effects": [], "tier": "",
		"xp": 0, "xp_offer": 0, "hot": 0, "pp": int(rw.pp), "max_pp": 0, "cost": int(rw.cost), "rows": [], "reward": "", "cat": category(ev)}
	var rows: Array = out.rows
	var fx: Array = out.effects
	match category(ev):
		"dev":
			if i == 1:
				out.miss = "FAILURE: NO BONUS"
				var ch := challenge(c, ev)
				out.stat = String(ch.get("stat", ""))
				out.n = int(ch.get("n", 1))
				out.name = String(ch.get("name", ""))
				out.tier = String(ch.get("tier", ""))
				out.head = "%s NEXT GAME" % String(ch.get("label", ""))
			out.xp_offer = int(rw.xp)
			out.hot = int(rw.hot)
			var room := Development.xp_room(p) if p != null else 0
			out.xp = mini(int(rw.xp), room)
			if p != null and room <= 0 and int(rw.xp) > 0:
				# MAX XP: the XP he can't use is paid as Polo Points (once, when it's earned)
				out.max_pp = MAX_XP_PP
				out.pp = int(out.pp) + MAX_XP_PP
				rows.append([max_xp_words(MAX_XP_PP), "max"])
			elif p != null and room <= 0:
				rows.append(["NO XP: FULLY DEVELOPED", "info"])
			elif int(out.xp) > 0:
				rows.append(["+%d XP" % int(out.xp), "xp"])
			if int(out.hot) > 0:
				rows.append(["+%d%% HEATING UP" % int(out.hot), "hot"])
			if p != null and room > 0 and room < int(rw.xp):
				rows.append(["%d XP OFFERED: ONLY %d FITS UNDER HIS POTENTIAL" % [int(rw.xp), room], "info"])
			if id == "prove_me_wrong" and i == 1:
				fx.append(["%s STARTS NEXT GAME" % who, "info"])
				fx.append(["%s MOVES TO THE BENCH" % _name(c, int(ev.get("displaced", 0))), "info"])
		"program":
			rows.append([pp_words(int(rw.pp)), "pp"])
			if i == 1:
				out.miss = "FAILURE: NO BONUS"
				out.team = true
				var tg := team_goal(c, ev)
				out.head = String(tg.label)
				out.name = "SPECIAL CHALLENGE" if is_special(ev) else "TEAM CHALLENGE"
		"dilemma":
			out.head = ("SPEND %d POLO POINT%s" % [int(rw.cost), "" if int(rw.cost) == 1 else "S"]) if i == 0 else "KEEP YOUR POLO POINTS"
			rows.append(["-%d POLO POINT%s" % [int(rw.cost), "" if int(rw.cost) == 1 else "S"], "cost"] if i == 0 else ["0 POLO POINTS", "info"])
			rows.append_array(_dilemma_rows(c, ev, i))
	out.reward = reward_short(int(out.xp), int(out.hot), int(out.pp) - int(out.max_pp), int(out.max_pp), int(out.cost))
	if category(ev) == "dilemma" and i == 1:
		out.reward = "NO COST"
	return out

## A dilemma answer's consequence in words: what the protection keeps (A) or what is taken (B).
static func _dilemma_rows(c: Career, ev: Dictionary, i: int) -> Array:
	var id := String(ev.get("id", ""))
	var p := c.team().find_id(int(ev.get("pid", -1)))
	var who := _name(c, int(ev.get("pid", -1)))
	match id:
		"protect_your_star", "rough_night":
			var rk := risk(c, p, ev.get("grade", {}))
			if not bool(rk.ok):
				return [["NOTHING LEFT AT RISK", "info"]]
			if bool(rk.star):
				return [["KEEPS HIS HOT STAR", "keep"]] if i == 0 else [["LOSES HIS HOT STAR", "loss"], ["%s %d%%" % [_bar_words(String(rk.now_label)), int(rk.now_pct)], "info"]]
			if i == 0:
				return [["PRESERVE %d%% %s" % [int(rk.keep_pct), _bar_words(String(rk.keep_label))], "keep"]]
			return [["-%d%% %s" % [int(rk.loss), _bar_words(String(rk.now_label))], "loss"], ["%d%% -> %d%%" % [int(rk.keep_pct), int(rk.now_pct)], "info"]]
		"practice_discipline":
			if i == 0:
				return [["%s KEEPS HIS SPOT" % who, "keep"]]
			var rep := suspension_ok(c.team(), p) if p != null else null
			return [["%s OUT NEXT GAME" % who, "loss"], ["%s STARTS IN HIS PLACE" % (rep.short_name().to_upper() if rep != null else "A REPLACEMENT"), "info"]]
		"cost_of_victory":
			var names := ", ".join(_players(c, ev.get("heavy", [])).map(func(q: PoloPlayer): return q.short_name().to_upper()))
			var risk_now := Training.injury_chance(c)
			if i == 0:
				return [["NO TRAINING INJURIES THIS WEEK: %s" % names, "keep"]]
			return [["%s INJURY RISK THIS WEEK (%d%% -> %d%%)" % [mx(PUSH_RISK_MULT), roundi(risk_now * 100.0), roundi(minf(1.0, risk_now * PUSH_RISK_MULT) * 100.0)], "loss"], [names, "info"]]
	return []

## The rewards in words, one each: [["+80 XP", "xp"], ["+10% HEATING UP", "hot"], ["+3 POLO POINTS", "pp"]].
## (`max_pp`: an older save's MAX XP Polo Points, shown only for a result that has them.)
static func reward_rows(xp: int, hot: int, pp: int, max_pp: int = 0) -> Array:
	var out: Array = []
	if xp > 0:
		out.append(["+%d XP" % xp, "xp"])
	if max_pp > 0:
		out.append([max_xp_words(max_pp), "max"])
	if hot > 0:
		out.append(["+%d%% HEATING UP" % hot, "hot"])
	if pp > 0:
		out.append([pp_words(pp), "pp"])
	return out

## "MAX XP (+3 POLO POINTS)": a fully developed man's XP reward, paid as Polo Points.
static func max_xp_words(pp: int) -> String:
	return "MAX XP (%s)" % pp_words(pp)

## "+5 POLO POINTS" ("+1 POLO POINT").
static func pp_words(n: int) -> String:
	return "+%d POLO POINT%s" % [n, "" if n == 1 else "S"]

## What a choice will do, in words, before it's made: [[text, "good" | "bad" | "info"], ...].
static func stakes(c: Career, ev: Dictionary, i: int) -> Array:
	var o := offer(c, ev, i)
	var out: Array = []
	var words := func(rows: Array) -> String: return ", ".join(rows.map(func(r): return String(r[0])))
	if is_dilemma(ev):
		out.append([String(o.head), "info"])
		for rw in o.rows:
			out.append([String(rw[0]), "bad" if String(rw[1]) in ["cost", "loss"] else ("good" if String(rw[1]) == "keep" else "info")])
	elif i == 0:
		out.append(["GUARANTEED: %s" % words.call(o.rows), "good"])
	else:
		out.append([String(o.head), "info"])
		out.append(["SUCCESS: %s" % words.call(o.rows), "good"])
		out.append([String(o.miss), "info"])
	out.append_array(o.effects)
	return out

## Percentage points of a NORMAL player's HOT STAR bar `amount` (parts of a GOOD grade) is.
static func _pp(amount: float) -> int:
	return roundi(amount / PlayerForm.HOT_AT * 100.0)

## How much of `amount` (HOT STAR PROGRESS) `p` would really get now. Your coaching has no limit
## of its own (all of it goes on his bar; the Hot Star rules decide what a full bar means); `cap`,
## the CPU coaches' HOT_BONUS_MAX, limits a coaching boost to that much in all.
static func hot_room(p: PoloPlayer, amount: float, cap: float = -1.0) -> float:
	if p == null or cap < 0.0:
		return maxf(0.0, amount)
	var h0 := maxf(p.heat_bonus, -maxf(0.0, float(PlayerForm.run_score(p.form))))   # (PlayerForm.normalize_bonus)
	return maxf(0.0, minf(cap, h0 + amount) - h0)

## Why a choice can't be made now ("" when it can): a lineup change that can't legally happen, the
## Polo Points a protection costs, a dilemma whose moment has passed.
static func blocked(c: Career, ev: Dictionary, i: int) -> String:
	var id := String(ev.get("id", ""))
	var p := c.team().find_id(int(ev.get("pid", 0)))
	if [id, i] == ["prove_me_wrong", 1] and (p == null or promotion(c.team(), p).is_empty()):
		return "HE CAN'T LEGALLY START NOW"
	if [id, i] == ["practice_discipline", 1] and (p == null or suspension_ok(c.team(), p) == null):
		return "NO LEGAL LINEUP WITHOUT HIM"
	if is_dilemma(ev) and i == 0:
		if id in ["protect_your_star", "rough_night"] and not bool(risk(c, p, ev.get("grade", {})).ok):
			return "NOTHING LEFT TO PROTECT"
		var cost := cost_of(ev, 0)
		if c.wallet() < cost:
			return "NEEDS %d POLO POINTS (YOU HAVE %d)" % [cost, c.wallet()]
	return ""

static func _name(c: Career, pid: int) -> String:
	var p := c.team().find_id(pid)
	return p.short_name().to_upper() if p != null else "HIM"

## "+3 POLO POINTS{coin}" ("+1 POLO POINT{coin}").
static func pp_text(n: int) -> String:
	return "+%d POLO POINT%s{coin}" % [n, "" if n == 1 else "S"]

## One player's `xp` reward as a choice shows it: "+90 XP" (an older build showed a fully
## developed man's MAX XP Polo Points here: coaching never converts XP to Polo Points now).
static func xp_text(c: Career, pid: int, xp: int, kind: String = "now") -> String:
	var p := c.team().find_id(pid)
	if xp_maxed(p):
		return "NO XP: FULLY DEVELOPED"
	return "+%d XP" % mini(xp, Development.xp_room(p)) if p != null else "+%d XP" % xp

## The cap's line: "6 POLO POINTS{coin} MAX IN ALL".
static func cap_text() -> String:
	return "%d POLO POINTS{coin} MAX IN ALL" % MAX_XP_CAP

# ------------------------------------------------------------------ applying a choice
## Applies choice `i` of event `ev` once (the caller clears the pending event and saves).
##   dev      A: its XP and HEATING UP now, exactly offer()'s. B: nothing paid now; its objective
##            and rewards saved to ride on the next game (Career.coach_pending); PROVE ME WRONG's
##            backup into the lineup now.
##   dilemma  A: its Polo Points spent (all or nothing), then the protection (the BAD grade
##            forgiven / he keeps his spot / the tired men's injuries this week caught). B: the
##            consequence (the grade stands as the game gave it: nothing more is taken; he's
##            benched; the tired men train at PUSH_RISK_MULT their risk).
##   program  A: its Polo Points now. B: its team result saved to ride on the next game.
## Returns lines: [[text, kind], ...] ([] when it can't be made: blocked()).
static func apply(c: Career, ev: Dictionary, i: int) -> Array:
	if blocked(c, ev, i) != "":
		return []
	var t := c.team()
	var pid := int(ev.get("pid", 0))
	var p := t.find_id(pid)
	var out: Array = []
	var id := String(ev.id)
	var head := String(scenario(id).get("headline", ""))
	var o := offer(c, ev, i)
	match category(ev):
		"dev":
			if i == 0:
				out.append_array(pay(c, t, p, int(o.xp_offer), hot_parts_for(p, int(o.hot)), 0, "now", int(o.max_pp)).lines)
				return out
			var ch := challenge(c, ev)
			# (MAX XP: his Polo Points ride on it as its pp, paid by award_game only if he makes it)
			var rw := {"pp": int(o.max_pp), "max_pp": int(o.max_pp), "rxp": int(o.xp_offer), "rpct": int(o.hot),
				"reward": reward_short(int(o.xp_offer) if int(o.max_pp) <= 0 else 0, int(o.hot), 0, int(o.max_pp)), "name": String(o.name),
				"stat": String(ch.stat), "n": int(ch.n), "tier": String(ch.get("tier", "")), "obj": String(ch.get("obj", "")),
				"label": "%s %s" % [_name(c, pid), String(ch.label)]}
			if id == "prove_me_wrong":
				out.append_array(_promote(c, ev, head, rw))
			else:
				out.append(_pend(c, ev, head, _with(rw, {"k": "chal"})))
		"program":
			if i == 0:
				out.append_array(pay(c, t, null, 0, 0.0, int(o.pp)).lines)
				return out
			var tg := team_goal(c, ev)
			out.append(_pend(c, ev, head, {"k": "result", "need": String(tg.need), "gn": int(tg.n), "label": String(tg.label), "pp": int(o.pp),
				"rxp": 0, "rpct": 0, "reward": reward_short(0, 0, int(o.pp)), "name": String(o.name), "team_ch": true, "pid": -1}))
		"dilemma":
			if i == 0:
				var cost := cost_of(ev, 0)
				if not c.spend_credits(cost, "COACHING DILEMMA"):
					return []
				out.append(["-%d{coin} SPENT" % cost, "bad"])
			out.append_array(_dilemma_apply(c, ev, i))
	return out

## A dilemma's answer, past its cost: the protection (A) or the consequence (B).
static func _dilemma_apply(c: Career, ev: Dictionary, i: int) -> Array:
	var t := c.team()
	var id := String(ev.id)
	var pid := int(ev.get("pid", -1))
	var p := t.find_id(pid)
	var who := _name(c, pid)
	match id:
		"protect_your_star", "rough_night":
			var rk := risk(c, p, ev.get("grade", {}))
			if i == 1:
				if bool(rk.star):
					return [["%s LOSES HIS HOT STAR" % who, "bad"]]
				return [["%s: -%d%% %s (%d%% -> %d%%)" % [who, int(rk.loss), _bar_words(String(rk.now_label)), int(rk.keep_pct), int(rk.now_pct)], "bad"]]
			_forgive_grade(c, p, ev.get("grade", {}))
			if bool(rk.star):
				return [["%s KEEPS HIS HOT STAR" % who, "good"]]
			return [["%s'S %s PRESERVED AT %d%%" % [who, _bar_words(String(rk.keep_label)), bar_pct(p)], "good"]]
		"practice_discipline":
			if i == 0:
				return [["%s KEEPS HIS SPOT: ADDRESSED IN PRIVATE" % who, "good"]]
			var rep := suspension_ok(t, p)
			p.susp = 1
			return [["%s OUT NEXT GAME" % who, "bad"], ["%s STARTS IN HIS PLACE" % (rep.short_name().to_upper() if rep != null else "A REPLACEMENT"), "info"]]
		"cost_of_victory":
			var ids: Array = (ev.get("heavy", []) as Array).map(func(x): return int(x))
			c.coach_recovery = {"pids": ids, "mode": "rest" if i == 0 else "push", "made": [c.year, c.week]}
			var names := ", ".join(_players(c, ids).map(func(q: PoloPlayer): return q.short_name().to_upper()))
			if i == 0:
				return [["EXTRA RECOVERY THIS WEEK: %s" % names, "good"]]
			return [["%s INJURY RISK THIS WEEK: %s" % [mx(PUSH_RISK_MULT), names], "bad"]]
	return []

## THE COST OF VICTORY, settled by the week's training (Career.train_week, right after its injury
## rolls; `report` its report, changed here): EXTRA RECOVERY heals any training injury the tired
## men just took (it was caught); PUSH THROUGH IT rolls each one who wasn't hurt again at
## PUSH_RISK_MULT - 1 more of the week's risk. Once: the decision is cleared. Returns news lines.
static func recovery_week(c: Career, report: Dictionary, rng: RandomNumberGenerator) -> Array:
	var rc: Dictionary = c.coach_recovery
	if rc.is_empty():
		return []
	c.coach_recovery = {}
	var out: Array = []
	var risk_now := Training.injury_chance(c)
	for id in rc.get("pids", []):
		var p := c.team().find_id(int(id))
		if p == null:
			continue
		var hurt := (report.get("hurt", []) as Array).has(p.id)
		if String(rc.mode) == "rest":
			if hurt:
				Development.heal(p)
				(report.hurt as Array).erase(p.id)
				out.append("%s: the extra recovery caught a training knock in time" % p.short_name())
		elif not hurt and not p.is_injured() and risk_now > 0.0 and rng.randf() < minf(1.0, risk_now * (PUSH_RISK_MULT - 1.0)):
			Development.injure(p, rng)
			(report.hurt as Array).append(p.id)
			out.append("%s pushed through it and picked up a %s injury" % [p.short_name(), Development.injury_text(p).to_lower()])
	return out

static func _with(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate()
	out.merge(b, true)
	return out

## Pays a coaching reward, once, here: `xp` to `p` (Development.award_xp: never past his potential,
## the upgrades it reaches; what doesn't fit is simply not his, and the line says so), `hot`
## HEATING UP parts to him (_hot: all of it on his bar, a Hot Star if it fills it), `pp` Polo
## Points to the career. `max_pp`: MAX XP, the Polo Points a fully developed man is paid in place
## of the XP he can't use (only when he still can't use any). What was really paid: {xp, hot
## (percentage points of his bar), pp, max_pp, cap (XP the potential cap kept from him), unlock (a
## Hot Star it unlocked), lines}. (`kind` is kept for older callers.)
static func pay(c: Career, t: PoloTeam, p: PoloPlayer, xp: int, hot: float, pp: int, kind: String = "now", max_pp: int = 0) -> Dictionary:
	var out := {"xp": 0, "hot": 0, "pp": 0, "max_pp": 0, "cap": 0, "unlock": false, "lines": []}
	var lines: Array = out.lines
	if p != null and xp > 0:
		var room := Development.xp_room(p)
		if room <= 0 and max_pp > 0:
			# MAX XP: a fully developed man's XP reward, paid as the Polo Points the choice showed
			# (offer's max_pp: MAX_XP_PP), once, here
			c.add_credits(max_pp, "MAX XP")
			out.max_pp = max_pp
			out.cap = xp
			lines.append(["%s{coin}" % max_xp_words(max_pp), "good"])
		elif room <= 0:
			lines.append(["%s IS FULLY DEVELOPED: NO XP" % p.short_name().to_upper(), "info"])
			out.cap = xp
		else:
			var x0 := _xp_of(p)
			var tokens := Development.award_xp(p, xp)
			out.xp = _xp_of(p) - x0
			out.cap = maxi(0, xp - int(out.xp))
			if int(out.xp) > 0:
				lines.append(["+%d XP FOR %s%s" % [int(out.xp), p.short_name().to_upper(), " (POTENTIAL CAP)" if int(out.cap) > 0 else ""], "good"])
			if tokens > 0:
				lines.append(["%d NEW ATTRIBUTE UPGRADE%s!" % [tokens, "" if tokens == 1 else "S"], "good"])
	if p != null and hot > 0.0:
		var heat0 := p.heat
		var bar0 := bar_pct(p)
		var ln := _hot(p, hot, t)
		out.unlock = p.heat > heat0
		out.hot = (100 - bar0) if bool(out.unlock) else maxi(0, bar_pct(p) - bar0)
		if String(ln[0]) != "":
			lines.append([String(ln[0]), String(ln[1])])
	if pp > 0:
		c.add_credits(pp, "COACHING EVENT")
		out.pp = pp
		lines.append(["%s{coin}" % pp_words(pp), "good"])
	return out

## Records what rides on the next game. Returns its line.
static func _pend(c: Career, ev: Dictionary, head: String, e: Dictionary) -> Array:
	c.coach_seq += 1
	e["v"] = VERSION
	e["eid"] = c.coach_seq
	e["event"] = String(ev.id)
	e["title"] = head
	if not e.has("pid"):
		e["pid"] = int(ev.get("pid", -1))
	e["team"] = c.school
	e["made"] = [c.year, c.week]
	e["games"] = 0
	e["special"] = is_special(ev)   # (the variant, saved: it can't become the other one)
	if bool(ev.get("dev", false)):
		e["dev"] = true   # (made by Developer Mode's TRIGGER EVENT: settles exactly as any other)
	c.coach_pending.append(e)
	return ["NEXT GAME: %s - %s" % [String(e.label), String(e.reward)], "info"]

## PROVE ME WRONG's promotion: the backup into his place for the next game, the man there to the
## bench, the lineup as it was kept to put back after.
static func _promote(c: Career, ev: Dictionary, head: String, rw: Dictionary) -> Array:
	var t := c.team()
	var p := t.find_id(int(ev.pid))
	var pr := promotion(t, p)
	var had := t.has_lineup()
	if not had:
		t.lineup = default_lineup(t)
	var was := t.lineup.duplicate()
	var place := int(pr.place)
	var displaced := int(pr.displaced)
	# (the seven as they stand: put the backup where the displaced man's place is)
	var seven := t.starters()
	for i in PoloTeam.STARTERS:
		t.lineup[i] = seven[i].id
	var from := t.lineup.find(p.id)
	t.lineup[place] = p.id
	if from >= 0:
		t.lineup[from] = displaced
	else:
		var open := -1
		for j in range(PoloTeam.STARTERS, t.lineup.size()):
			if t.find_id(int(t.lineup[j])) == null:
				open = j
				break
		if open >= 0:
			t.lineup[open] = displaced
	var out: Array = [["%s STARTS NEXT GAME; %s TO THE BENCH" % [p.short_name().to_upper(), _name(c, displaced)], "info"]]
	out.append(_pend(c, ev, head, _with(rw, {"k": "pmw", "place": place, "displaced": displaced, "was": was, "had": had, "set": t.lineup.duplicate()})))
	return out

## Your seven and bench as the team would pick them (no lineup set yet).
static func default_lineup(t: PoloTeam) -> Array:
	var out: Array = t.starters().map(func(q: PoloPlayer): return q.id)
	var bench: Array = t.roster.filter(func(q: PoloPlayer): return not out.has(q.id))
	bench.sort_custom(func(a: PoloPlayer, b: PoloPlayer): return a.overall() > b.overall())
	for j in PoloTeam.LINEUP_SPOTS.size() - PoloTeam.STARTERS:
		out.append((bench[j] as PoloPlayer).id if j < bench.size() else -1)
	return out

## The player PROVE ME WRONG has starting (nobody may move him before the game), or -1.
static func locked(c: Career) -> int:
	for e in c.coach_pending:
		if String(e.k) == "pmw":
			return int(e.pid)
	return -1

static func _players(c: Career, ids: Array) -> Array:
	var out: Array = []
	for id in ids:
		var p := c.team().find_id(int(id))
		if p != null:
			out.append(p)
	return out

## Event XP now, as lines (an older save's challenge: `kind`, `cap`: give_xp's).
static func _xp_now(c: Career, players: Array, xp: int, kind: String = "now", cap: int = MAX_XP_CAP) -> Array:
	return give_xp(players.filter(func(p): return p != null), xp, c, kind, cap).map(func(s): return [s, "good"])

## +`amount` (part of a GOOD grade) of HOT STAR PROGRESS, all of it on his bar (`cap`: the CPU
## coaches' limit, hot_room). Exactly what it adds is on his bar (PlayerForm.progress), saved with
## him. If it fills his bar, the Hot Star is his at once (PlayerForm.settle_heat: the one unlock
## rule; `t`, his team, for its HOT SLOTS), and the line says so.
static func _hot(p: PoloPlayer, amount: float, t: PoloTeam = null, cap: float = -1.0) -> Array:
	if p == null:
		return ["", "info"]
	PlayerForm.normalize_bonus(p)   # (so all of it shows on his bar: never lost to an old slump)
	var before := bar_pct(p)
	var heat0 := p.heat
	var add := hot_room(p, amount, cap)
	if add <= 0.0:
		return ["(%s'S COACHING HEATING UP IS ALREADY AT ITS LIMIT)" % p.short_name().to_upper(), "info"]
	p.heat_bonus += add
	var was := p.form_state()
	var line := ""
	if PlayerForm.settle_heat(p, t) > 0:
		line = "+%d%% HEATING UP FOR %s: HOT STAR UNLOCKED, %s!" % [100 - before, p.short_name().to_upper(), PlayerForm.FORM_NAMES.get(p.form_state(), "HOT")]
	else:
		line = "+%d%% HEATING UP FOR %s" % [maxi(0, bar_pct(p) - before), p.short_name().to_upper()]
		if was == PlayerForm.NORMAL and heat0 == 0 and PlayerForm.target_heat(p.form, p.heat, p.heat_bonus) > 0:
			line += " (BAR FULL: HIS TEAM'S HOT SPOTS ARE TAKEN)"
	return [line, "good"]

# ------------------------------------------------------------------ the CPU's coaching
## CPU schools' coaches: the HOT STAR help your coaching events give your players, given to
## theirs at the same rate, so a CPU seven heats up like yours (the grades themselves were
## always the same rule for everyone). After each CPU team's graded game, at most one of:
##   A STAR IN THE MAKING     a freshman's or sophomore's 3+ goals (or 2+ in 4+ goals and
##                            assists), a young keeper's 12+ saves at 60%+: +HOT.star_praise
##   A GOALKEEPER'S CONFIDENCE the keeper's 10+ saves at 60%+: +HOT.keeper
##   A ROUGH NIGHT            4+ shots and no goal, a keeper's 9+ against under 40%: his last
##                            COLD_RECOVERY BAD grades forgiven
## (the conditions your own events used before the overhaul; the CPU coaches keep them, and their
## HOT_BONUS_MAX limit, so the league's Hot Stars come as they always have), each taken CPU_DRAW of the times it fits: how often your own
## draw (CHANCE, the categories, the cooldowns) lands on it when it fits, measured over simulated
## seasons (--test cpu_coach_measure), with the coach always picking the answer that helps.
## Its own die (seeded from the game), so the career's draws stay as they were.
const CPU_DRAW := {"star_in_making": 0.20, "keeper_confidence": 0.20, "rough_night": 0.14}
## Measurement only (tests): false leaves the CPU's coaches out. Always true in the game.
static var cpu_coaching := true

## `t` (a CPU school) after a graded game: `lines` {id: stat line}, `assists` the players credited
## with an assist (one entry each). Returns {"id", "p"} for what was given, {} for nothing.
static func cpu_coach(c: Career, t: PoloTeam, lines: Dictionary, assists: Array = []) -> Dictionary:
	if t == null or t.id == c.school or not cpu_coaching:
		return {}
	var seven := t.starters()
	if seven.is_empty():
		return {}
	var star: PoloPlayer = null
	var star_v := 0.0
	var rough: PoloPlayer = null
	var rough_v := 0.0
	var keeper: PoloPlayer = null
	for p: PoloPlayer in seven:
		if not lines.has(p.id):
			continue
		var ln: Dictionary = lines[p.id]
		var g := int(ln.get("g", 0))
		var sv := int(ln.get("sv", 0))
		var ga := int(ln.get("ga", 0))
		var pct := Postgame.save_pct(ln)
		var sv_v := 0.0
		var rv_v := 0.0
		if p.is_keeper() or bool(ln.get("gk", false)):
			if sv >= 12 and pct >= 0.6:
				sv_v = sv * 0.4
			if sv >= 10 and pct >= 0.6:
				keeper = p
			if ga >= 9 and pct < 0.4:
				rv_v = float(ga)
		else:
			var a := assists.count(p)
			if g >= 3 or (g >= 2 and g + a >= 4):
				sv_v = g * 2.0 + a + (1.0 if p.year == 1 else 0.0)
			if int(ln.get("sh", 0)) >= 4 and g == 0:
				rv_v = float(ln.get("sh", 0))
		if p.year <= 2 and sv_v > star_v:
			star = p
			star_v = sv_v
		if rv_v > rough_v:
			rough = p
			rough_v = rv_v
	var fits := {"star_in_making": star, "keeper_confidence": keeper, "rough_night": rough}
	var die := RandomNumberGenerator.new()
	die.seed = hash([c.rng.seed, c.year, c.week, t.id, lines.keys(), lines.values(), "cpu_coach"])
	var roll := die.randf()
	for id in ["star_in_making", "keeper_confidence", "rough_night"]:
		var p: PoloPlayer = fits[id]
		if p == null:
			continue
		roll -= float(CPU_DRAW[id])
		if roll >= 0.0:
			continue
		match id:
			"star_in_making": _hot(p, HOT.star_praise, t, HOT_BONUS_MAX)
			"keeper_confidence": _hot(p, HOT.keeper, t, HOT_BONUS_MAX)
			"rough_night": _forgive(p, COLD_RECOVERY)
		return {"id": id, "p": p}
	return {}

## COLD recovery: his most recent `n` BAD grades forgiven (NORMAL), his heat as it was.
static func _forgive(p: PoloPlayer, n: int = 1) -> Array:
	if p == null:
		return ["", "info"]
	var done := 0
	for k in range(p.form.size() - 1, -1, -1):
		if done >= n:
			break
		if int(p.form[k]) == PlayerForm.BAD:
			p.form[k] = 0
			done += 1
	if done == 0:
		return ["(%s HAD NO BAD GAME TO FORGIVE)" % p.short_name().to_upper(), "info"]
	return ["COLD RECOVERY: %s'S LAST %s FORGIVEN" % [p.short_name().to_upper(), "BAD GAME" if done == 1 else "%d BAD GAMES" % done], "good"]

## A failed challenge's -`amount` of HOT STAR PROGRESS: only what he has (his run of grades and
## any boost, never below none), so the bar drops but a grade earned in the water stays his.
static func hot_loss(p: PoloPlayer, amount: float) -> Array:
	if p == null:
		return ["", "info"]
	PlayerForm.normalize_bonus(p)
	var have := PlayerForm.progress_of(p)
	var lost := minf(amount, have)
	if lost <= 0.0:
		return ["(%s HAD NO HOT STAR PROGRESS TO LOSE)" % p.short_name().to_upper(), "info"]
	p.heat_bonus -= lost
	return ["-%d%% HOT STAR PROGRESS FOR %s" % [_pp(lost), p.short_name().to_upper()], "bad"]

## MAX XP -> POLO POINTS: every number of it is here. A fully developed player (no XP room left:
## Development.xp_room 0) is paid Polo Points instead of a coaching XP reward, by the reward's size
## and kind; a player who can still use XP gets his XP, never points (past his limit it's dropped,
## as always). The decision screen shows exactly this before you confirm (stakes_art, stakes).
##   "now"   a GUARANTEED answer's XP, paid at once: 1-3
##   "chal"  a CHALLENGE's XP, paid only when it's made (a miss pays nothing): 3-5
## Each tier: [at least this much XP, points], biggest first.
const MAX_XP_TIERS := {
	"now": [[80, 3], [40, 2], [1, 1]],
	"chal": [[80, 5], [40, 4], [1, 3]],
}
## One reward's Polo Points, all its players together (a team reward: the first maxed players in
## order get theirs until it's spent). Shown on the choice whenever it could bite.
const MAX_XP_CAP := 6
## MAX XP (+3 POLO POINTS): a fully developed man's coaching XP reward, which he can't use, paid
## as this many Polo Points instead: shown on the choice (offer: "max"), paid once when it's earned
## (pay: a GUARANTEED answer at once, a challenge only when the game settles it made).
const MAX_XP_PP := 3

## Every Polo Point MAX XP has paid each player (by id) this session. Only a running count for the
## progression card (card_snap / card_pair: what one decision converted is the difference); never
## saved, never paid from.
static var converted := {}

## Polo Points a fully developed player gets for an `xp` coaching reward of `kind` ("now" or
## "chal": MAX_XP_TIERS); nothing for none or a penalty.
static func max_xp_points(xp: int, kind: String = "now") -> int:
	if xp <= 0:
		return 0
	for tier in MAX_XP_TIERS.get(kind, MAX_XP_TIERS.now):
		if xp >= int(tier[0]):
			return int(tier[1])
	return 0

## True when coaching XP would do him no good (he's paid Polo Points instead).
static func xp_maxed(p: PoloPlayer) -> bool:
	return p != null and Development.xp_room(p) <= 0

## What an `xp` reward of `kind` pays each of `players`, in order, before it's paid: one
## {"p", "pp"} each (pp 0: he takes the XP), the cap (`cap`, all of them together) already
## applied. give_xp pays exactly this and the previews read it, so the two always agree.
static func max_xp_plan(players: Array, xp: int, kind: String = "now", cap: int = MAX_XP_CAP) -> Array:
	var out: Array = []
	var left := cap
	for p: PoloPlayer in players:
		var pts := 0
		if xp_maxed(p):
			pts = mini(max_xp_points(xp, kind), maxi(0, left))
			left -= pts
		out.append({"p": p, "pp": pts})
	return out

## Event XP: exactly `xp` each (no class multiplier), never past his potential. Lines to show.
## With the career `c`: a fully developed man is paid Polo Points instead (max_xp_plan: `kind`'s
## tier, `cap` for the whole reward; Career.add_credits, once, here). Only a positive award converts.
static func give_xp(players: Array, xp: int, c: Career = null, kind: String = "now", cap: int = MAX_XP_CAP) -> Array:
	var out: Array = []
	var got := 0
	var maxed: Array = []
	var partial: Array = []   # [name, XP he could use]
	var tokens := 0
	var points := 0
	for row in max_xp_plan(players, xp, kind, cap):
		var p: PoloPlayer = row.p
		var room := Development.xp_room(p)
		var pts := int(row.pp) if c != null else 0
		if pts > 0:
			c.add_credits(pts, "MAX XP")
			converted[p.id] = int(converted.get(p.id, 0)) + pts
			points += pts
		if room <= 0:
			maxed.append(p.short_name())
			continue
		var spare := maxi(0, xp - room)
		tokens += Development.award_xp(p, xp)
		if spare > 0:
			partial.append([p.short_name(), room])
		else:
			got += 1
	if players.size() == 1 and got == 1:
		out.append("%s +%d XP." % [players[0].short_name(), xp])
	elif got > 0:
		out.append("+%d XP to %d player%s." % [xp, got, "" if got == 1 else "s"])
	for pr in partial:
		out.append("%s +%d XP (MAX XP)." % [pr[0], pr[1]])
	if tokens > 0:
		out.append("%d NEW ATTRIBUTE UPGRADE%s!" % [tokens, "" if tokens == 1 else "S"])
	if not maxed.is_empty():
		out.append("%s: fully developed, %s" % [", ".join(maxed), "MAX XP!" if c != null else "no XP."])
	if points > 0:
		out.append("+%d{coin}: MAX XP CONVERTED TO POLO POINTS" % points)
	return out

## Resets his HEATING UP (the temporary form: his streak of grades and his heat), nothing else.
## True if he had any.
static func cool(p: PoloPlayer) -> bool:
	var had := p.heat > 0 or not p.form.is_empty()
	p.heat = 0
	p.form = []
	return had

# ------------------------------------------------------------------ settling the next game
## Your team's game XP for one finished game, with whatever coaching decisions ride on it
## settled from its real result and stat lines (`lines`: {id: line}, `won`). A decision made now
## (it has "pp") settles "ok" (its condition met: its Polo Points paid, once, here), "fail" (no
## bonus, nothing taken) or "void" (PROVE ME WRONG's backup never started); its lineup change is
## undone (the benched man back, the lineup put back). What follows is the OLD RULES', for a
## challenge an older save left riding on this game. Each settles "ok"
## (made), "fail" (missed: its failure multiplier, if it has one, on a player who played),
## "even" (normal game XP: THE LEARNING EXPERIENCE won, a LEGENDARY LEADER's win without his
## target) or "void". Each player gets ONE multiplier on his positive game XP, never two: PROVE
## ME WRONG's for everyone who played when it's on; else the biggest bonus he made (2X, 3X);
## else his failure penalty (0.75X, 0.5X). Then event XP and credits paid, HOT STAR PROGRESS
## won or lost, a promoted backup's bar reset on a loss, the suspensions served, the lineup put back.
## Each consequence once: it's removed from Career.coach_pending and its result saved
## (Career.coach_results). Returns Development.award_game's.
static func award_game(c: Career, t: PoloTeam, lines: Dictionary, won: bool, focus: String = "", score: Array = []) -> Dictionary:
	migrate_pending(c)   # (an older save's challenge: today's rewards, like every other)
	var sc := score if score.size() >= 2 else _score_of(t, lines)   # (the result: [yours, theirs])
	var settled: Array = []   # [e, outcome ("ok" | "fail" | "even" | "void"), note]
	var keep: Array = []
	var mults := {}
	var pmw = null
	for e in c.coach_pending:
		var pid := int(e.get("pid", -1))
		var played := lines.has(pid)
		match String(e.k):
			"chal":
				if not played:
					settled.append([e, "fail", "%s DIDN'T PLAY" % _name(c, pid)])
					continue
				var have := _stat(lines[pid], String(e.stat))
				settled.append([e, "ok" if have >= int(e.n) else "fail", "%s: %d OF %d" % [_name(c, pid), have, int(e.n)]])
			"result":
				var ok: bool = team_met(String(e.get("need", "win")), int(e.get("gn", 0)), won, sc)
				var note := ("WON" if won else "LOST") + ("" if played or pid < 0 else " (%s DIDN'T PLAY)" % _name(c, pid))
				if sc.size() >= 2:
					note = "%s %d-%d" % ["WON" if won else "LOST", int(sc[0]), int(sc[1])]
					if String(e.get("need", "")) == "hold":
						note += ": ALLOWED %d (TARGET %d OR FEWER)" % [int(sc[1]), int(e.get("gn", 0))]
					elif String(e.get("need", "")) == "margin":
						note += ": BY %d (TARGET %d OR MORE)" % [int(sc[0]) - int(sc[1]), int(e.get("gn", 0))]
				if not ok and e.has("stat") and played:
					note = "LOST, %s: %d OF %d" % [_name(c, pid), _stat(lines[pid], String(e.stat)), int(e.n)]
				if ok and e.has("stat"):
					# the LEGENDARY LEADER: the win AND his own target
					var have := _stat(lines.get(pid, {}), String(e.stat))
					note = "WON, %s: %d OF %d" % [_name(c, pid), have, int(e.n)]
					if have < int(e.n):
						settled.append([e, "fail" if e.has("pp") else "even", note])
						continue
				settled.append([e, "ok" if ok else "fail", note])
			"learn":
				if won:
					settled.append([e, "even", "WON: NORMAL GAME XP"])
				elif not played:
					settled.append([e, "fail", "LOST (%s DIDN'T PLAY)" % _name(c, pid)])
				else:
					var have := _stat(lines[pid], String(e.stat))
					settled.append([e, "ok" if have >= int(e.n) else "fail", "LOST, %s: %d OF %d" % [_name(c, pid), have, int(e.n)]])
			"team":
				settled.append([e, "ok" if won else "fail", "WON" if won else "LOST"])
			"invest":
				settled.append([e, "ok" if won else "fail", "WON" if won else "LOST"])
			"susp":
				if e.has("pp"):
					settled.append([e, "ok" if won else "fail", "WON" if won else "LOST"])
					continue
				var rep := int(e.get("rep", -1))
				settled.append([e, "ok" if lines.has(rep) else "fail", "%s %s" % [_name(c, rep), "PLAYED" if lines.has(rep) else "DIDN'T PLAY"]])
			"pmw":
				# he must really have started: in his place in the lineup, and in the water
				var started := played and t.lineup.size() > int(e.place) and int(t.lineup[int(e.place)]) == pid
				if not started:
					settled.append([e, "void", "%s DIDN'T START: NO BONUS" % _name(c, pid)])
				elif e.has("stat"):
					# PROVE ME WRONG now: he starts, and his own line does it
					var have := _stat(lines[pid], String(e.stat))
					settled.append([e, "ok" if have >= int(e.n) else "fail", "%s: %d OF %d" % [_name(c, pid), have, int(e.n)]])
				else:
					if not e.has("pp"):
						pmw = e   # (an old save's wager: its multipliers)
					settled.append([e, "ok" if won else "fail", "WON" if won else "LOST"])
	# the multipliers: PROVE ME WRONG's first, for everyone who played; else one each
	if pmw != null:
		for id in lines:
			mults[int(id)] = (MULT_2X if int(id) == int(pmw.pid) else PMW_WIN) if won else PMW_LOSS
	var cands := {}   # id: [multipliers he's due]
	for s in settled:
		var e: Dictionary = s[0]
		if String(e.k) == "pmw":
			continue
		var m := 0.0
		if s[1] == "ok" and e.has("mult"):
			m = float(e.mult)
		elif s[1] == "fail" and e.has("fail_mult"):
			m = float(e.fail_mult)
		if m <= 0.0:
			continue
		var who: Array = lines.keys() if String(e.k) == "team" else [int(e.get("rep", -1)) if String(e.k) == "susp" else int(e.pid)]
		who = who.filter(func(id): return lines.has(int(id)))
		if who.is_empty():
			continue
		if pmw != null:
			s[2] = String(s[2]) + " (PROVE ME WRONG'S MULTIPLIER APPLIED INSTEAD)"
			continue
		for id in who:
			if not cands.has(int(id)):
				cands[int(id)] = []
			(cands[int(id)] as Array).append(m)
	for id in cands:
		var ms: Array = cands[id]
		var ups: Array = ms.filter(func(m): return m > 1.0)
		mults[id] = ups.max() if not ups.is_empty() else ms.min()
	# the progression card's starting point (ProgressCard, card_pair): each man whose statistical
	# challenge was decided, as he was before this game's XP. A record only.
	var snaps := {}
	for s in settled:
		var e: Dictionary = s[0]
		var q := t.find_id(int(e.get("pid", -1)))
		if e.has("stat") and not e.has("pp") and String(e.k) in ["chal", "result", "learn"] and String(s[1]) in ["ok", "fail"] \
				and q != null and lines.has(q.id) and not snaps.has(q.id):
			snaps[q.id] = card_snap(q)
	var got := Development.award_game(t, lines, won, mults, focus)
	# then what's paid after the game's XP
	for s in settled:
		var e: Dictionary = s[0]
		var res := {"eid": int(e.eid), "event": String(e.event), "title": String(e.title), "k": String(e.k), "pid": int(e.pid),
			"outcome": String(s[1]), "note": String(s[2]), "label": String(e.label), "lines": [], "shown": false, "year": c.year, "week": c.week,
			"special": bool(e.get("special", false))}
		var ln: Array = res.lines
		var ok: bool = s[1] == "ok"
		var who := int(e.pid)
		var xp0 := _xp_of(t.find_id(who))
		var cv0 := int(converted.get(who, 0))   # (the MAX XP Polo Points paid him so far: what this pays is the change)
		if e.has("stat") and lines.has(who) and not (String(e.k) == "learn" and won):
			# a statistical objective really attempted (the CHALLENGE RESULT popup's): his own line from
			# this game, the target, and each condition as it was decided
			var mine: Dictionary = lines[who]
			res["stat"] = String(e.stat)
			res["n"] = int(e.n)
			res["have"] = _stat(mine, String(e.stat))
			res["line"] = {"g": int(mine.get("g", 0)), "a": int(mine.get("a", 0)), "sv": int(mine.get("sv", 0)),
				"st": int(mine.get("st", 0)), "bl": int(mine.get("bl", 0))}
			res["won"] = won
			if String(e.k) in ["result", "learn"]:
				res["cond"] = "lose" if String(e.k) == "learn" else String(e.get("need", "win"))
		if e.has("pp"):
			# a decision made now: its rewards, once, or no bonus; nothing ever taken
			res["pp"] = int(e.pp)
			res["v"] = int(e.get("v", 0))
			if e.has("obj"):
				res["obj"] = String(e.obj)
			if e.has("need"):
				res["need"] = String(e.need)
				res["gn"] = int(e.get("gn", 0))
			res["rxp"] = int(e.get("rxp", 0))
			res["rhot"] = float(e.get("rhot", 0.0))
			res["name"] = String(e.get("name", ""))
			res["won"] = won
			if sc.size() >= 2:
				res["score"] = [int(sc[0]), int(sc[1])]
			if bool(e.get("team_ch", false)) or not e.has("stat"):
				res["team_ch"] = bool(e.get("team_ch", false)) or String(e.k) in ["result", "susp", "invest"]
			if bool(res.get("team_ch", false)):
				# the team's result, for its popup: a 1-game bar, won or not
				res["have"] = 1 if won else 0
				res["n"] = 1
			if String(s[1]) == "even":
				res["outcome"] = "fail"   # (an older save's middle outcome: no bonus)
			if ok:
				var hp: PoloPlayer = t.find_id(who) if not bool(res.get("team_ch", false)) else null
				# his progression card: him just before the rewards and just after (the game's own XP
				# and grade already in), so it animates only what the challenge paid: the XP, the
				# HEATING UP bar filling to wherever it lands (100%: his Hot Star, the unlock after)
				var snap := card_snap(hp)
				# (HEATING UP: a challenge made now carries percentage points of his bar, read against
				# his bar as it is now; an older one, the parts it was saved with)
				var hot := hot_parts_for(hp, int(e.rpct)) if e.has("rpct") else float(e.get("rhot", 0.0))
				var mpp := int(e.get("max_pp", 0))   # (MAX XP's Polo Points: paid as such, only if he's still fully developed)
				var paid := pay(c, t, hp, int(e.get("rxp", 0)), hot, int(e.pp) - mpp, "chal", mpp)
				ln.append_array(paid.lines)
				res["paid"] = {"xp": int(paid.xp), "hot": int(paid.hot), "pp": int(paid.pp), "max_pp": int(paid.max_pp), "cap": int(paid.cap)}
				if bool(paid.unlock):
					res["hot"] = true
				var cdp := card_pair(hp, snap)
				if not cdp.is_empty():
					res["card"] = cdp
			else:
				ln.append(["NO BONUS", "info"])
				res["paid"] = {"xp": 0, "hot": 0, "pp": 0}
			match String(e.k):
				"susp":
					ln.append(["%s IS BACK FOR THE NEXT GAME" % _name(c, int(e.pid)), "info"])
				"pmw":
					_restore(t, e)
			if res.has("stat"):
				res["applied"] = {"kind": "pp", "pp": int(e.pp)} if ok else {"kind": "none"}

			c.coach_results.append(res)
			continue
		match String(e.k):
			"chal", "result", "learn":
				if ok and e.has("xp"):
					var p := t.find_id(who)
					ln.append_array(_xp_now(c, [p] if p != null else [], int(e.xp), "chal", int(e.get("pp_cap", MAX_XP_CAP))))
				elif ok and e.has("mult"):
					ln.append(_mult_line(c, got, who, float(e.mult), "good"))
				elif s[1] == "fail" and e.has("fail_mult"):
					ln.append(_mult_line(c, got, who, float(e.fail_mult), "bad"))
				else:
					ln.append(["NORMAL GAME XP APPLIED", "info"])
				if s[1] == "fail" and e.has("hot_loss") and lines.has(who):
					ln.append(hot_loss(t.find_id(who), float(e.hot_loss)))
				elif ok and lines.has(who) and (e.has("hot_gain") or e.has("hot_loss")):
					# made it: the HOT STAR PROGRESS it risked, won instead (a challenge saved before the
					# reward existed has only its hot_loss: the same amount). Once: the consequence is
					# settled here and leaves coach_pending.
					var hp := t.find_id(who)
					var h0 := PlayerForm.progress_of(hp)
					var heat0 := hp.heat if hp != null else 0
					ln.append(_hot(hp, float(e.get("hot_gain", e.get("hot_loss", 0.0))), t))
					if hp != null and (PlayerForm.progress_of(hp) > h0 + 0.0001 or hp.heat > heat0):
						res["hot"] = true   # (HOT STAR PROGRESS really paid: the result's burning star)
			"team":
				if ok:
					ln.append_array(_xp_now(c, _players(c, lines.keys()), int(e.xp), "chal", int(e.get("pp_cap", MAX_XP_CAP))))
				else:
					var base := 0
					var xp := 0
					for id in got:
						base += int(got[id].get("base", got[id].xp))
						xp += int(got[id].xp)
					ln.append(["TEAM PENALTY: %s GAME XP (%d -> %d)" % [mx(float(e.fail_mult)), base, xp], "bad"])
			"invest":
				if ok:
					c.add_credits(int(e.coins), "COACHING EVENT")
					ln.append(["+%d{coin}" % int(e.coins), "good"])
				else:
					ln.append(["THE %d{coin} ARE GONE" % COINS.ripple_cost, "bad"])
			"susp":
				var g: Dictionary = got.get(int(e.rep), {})
				if ok and g.has("mult"):
					ln.append(["%s 2X GAME XP: %d -> %d XP" % [_name(c, int(e.rep)), int(g.base), int(g.xp)], "good"])
				elif ok:
					ln.append(["%s PLAYED" % _name(c, int(e.rep)), "info"])
				ln.append(["%s SERVED HIS SUSPENSION" % _name(c, int(e.pid)), "info"])
			"pmw":
				if s[1] == "void":
					ln.append(["NO BONUS, NO PENALTY", "info"])
				else:
					res["team_mult"] = PMW_WIN if ok else PMW_LOSS
					var team_xp := 0
					var team_base := 0
					for id in got:
						if int(id) != int(e.pid):
							team_xp += int(got[id].xp)
							team_base += int(got[id].get("base", got[id].xp))
					var mine: Dictionary = got.get(int(e.pid), {"xp": 0, "base": 0})
					res["team_xp"] = [team_base, team_xp]
					res["his_xp"] = [int(mine.get("base", mine.xp)), int(mine.xp)]
					if ok:
						ln.append(["TEAM BONUS: +50%% GAME XP (%d -> %d)" % [team_base, team_xp], "good"])
						ln.append(["%s BONUS: 2X GAME XP (%d -> %d)" % [_name(c, int(e.pid)), int(res.his_xp[0]), int(res.his_xp[1])], "good"])
					else:
						ln.append(["TEAM PENALTY: 0.75X GAME XP (%d -> %d)" % [team_base, team_xp], "bad"])
						ln.append(["%s: 0.75X GAME XP (%d -> %d)" % [_name(c, int(e.pid)), int(res.his_xp[0]), int(res.his_xp[1])], "bad"])
						var p := t.find_id(int(e.pid))
						var lost := 0
						if p != null:
							lost = p.xp
							p.xp = 0   # (only the bar: his levels, tokens and attributes stay)
						res["lost"] = lost
						res["need"] = Development.xp_needed(p) if p != null else 0
						ln.append(["%s'S XP BAR RESET: %d XP LOST (0 / %d)" % [_name(c, int(e.pid)), lost, int(res.need)], "bad"])
				_restore(t, e)
		if res.has("stat"):
			res["applied"] = _applied(c, t, got, e, String(s[1]), who, xp0)
			var pp := int(converted.get(who, 0)) - cv0
			if pp > 0:
				res.applied["pp"] = pp   # (fully developed: his XP reward paid as Polo Points)
			if snaps.has(who):
				var cd := card_pair(t.find_id(who), snaps[who], true)
				if not cd.is_empty():
					res["card"] = cd   # (what the progression card shows: saved with the result, shown once with it)
		c.coach_results.append(res)
	c.coach_pending = keep
	while c.coach_results.size() > RESULTS_MAX:
		c.coach_results.pop_front()
	# benchings served: one game off each (this game was it: he's back for the next)
	for p in t.roster:
		if p.susp > 0:
			p.susp -= 1
	return got

## What a multiplier came to for player `pid`: "3X GAME XP ACTIVATED: HEGEDUS 40 -> 120 XP", a
## penalty's "0.75X GAME XP: ...", or why it didn't (he didn't play, another applied instead).
static func _mult_line(c: Career, got: Dictionary, pid: int, m: float, kind: String) -> Array:
	var g: Dictionary = got.get(pid, {})
	if not got.has(pid):
		return ["%s DIDN'T PLAY: NO GAME XP%s" % [_name(c, pid), " TO MULTIPLY" if kind == "good" else ", NO PENALTY"], "info"]
	if g.has("mult") and is_equal_approx(float(g.mult), m):
		if kind == "good":
			return ["%s GAME XP ACTIVATED: %s %d -> %d XP" % [mx(m), _name(c, pid), int(g.base), int(g.xp)], "good"]
		return ["%s GAME XP: %s %d -> %d XP" % [mx(m), _name(c, pid), int(g.base), int(g.xp)], "bad"]
	if g.has("mult"):
		return ["%s'S GAME XP (%s APPLIED): %d -> %d" % [_name(c, pid), mx(float(g.mult)), int(g.base), int(g.xp)], "info"]
	return ["NORMAL GAME XP APPLIED", "info"]

## A player's development XP in all (levels included); 0 for nobody.
static func _xp_of(p: PoloPlayer) -> int:
	if p == null:
		return 0
	var out := p.xp
	for n in Development.level_index(p):
		out += Development.xp_required(n)
	return out

## What a settled statistical challenge really did to his XP (read after it's paid): {kind: "xp",
## xp} for fixed XP (0 if he's fully developed), {kind: "mult", mult, base, xp, intended} for the
## one game multiplier he got (another may have applied instead: one a game), {kind: "none"}.
static func _applied(c: Career, t: PoloTeam, got: Dictionary, e: Dictionary, outcome: String, who: int, xp0: int) -> Dictionary:
	if outcome == "ok" and e.has("xp"):
		return {"kind": "xp", "xp": _xp_of(t.find_id(who)) - xp0}
	var meant := float(e.get("mult", 0.0)) if outcome == "ok" else (float(e.get("fail_mult", 0.0)) if outcome == "fail" else 0.0)
	var g: Dictionary = got.get(who, {})
	if meant > 0.0 and g.has("mult"):
		return {"kind": "mult", "mult": float(g.mult), "base": int(g.get("base", g.xp)), "xp": int(g.xp), "intended": meant}
	return {"kind": "none"}

## The settled results the CHALLENGE RESULT popup (ChallengeShow) is for, not yet shown: a
## statistical objective really attempted (his line recorded). Never PROVE ME WRONG, wagers,
## team or win-only results, suspensions, instant rewards, or a challenge he never got to try.
static func popups(c: Career) -> Array:
	return unshown(c).filter(func(r): return is_stat_result(r))

## A result the CHALLENGE COMPLETE / FAILED popup shows: a player's stat target he really attempted
## (his line recorded), or a team challenge (the team's result: its logo, the score).
static func is_stat_result(r: Dictionary) -> bool:
	if not String(r.get("outcome", "")) in ["ok", "fail", "even"]:
		return false
	if bool(r.get("team_ch", false)) and r.has("pp"):
		return true
	return r.has("stat") and r.has("have") and String(r.get("k", "")) in ["chal", "learn", "result", "pmw"]

## A live match's line so far for one of ours (side 0), as award_game will read it at the end
## (MatchState.box: steals include the keeper's claims, saves are the keeper's): {g, a, sv, st, bl}.
static func live_line(st: MatchState, us: PoloTeam, pid: int) -> Dictionary:
	var n := func(list: Array) -> int: return list.filter(func(p): return p != null and int(p.id) == pid).size()
	var kp := us.keeper()
	return {"g": n.call(st.goal_by[0]), "a": n.call(st.assist_by[0]), "st": n.call(st.steal_by[0]) + n.call(st.keeper_steal_by[0]),
		"bl": n.call(st.block_by[0]), "sv": int(st.saves[0]) if kp != null and kp.id == pid else 0}

## Where a pending challenge stands mid-match: {have, n} for a stat target ({} without one). One
## number against one target, always (a combined total: his two numbers added).
static func live_progress(st: MatchState, us: PoloTeam, e: Dictionary) -> Dictionary:
	if not e.has("stat"):
		return {}
	var ln := live_line(st, us, int(e.get("pid", -1)))
	return {"have": _stat(ln, String(e.stat)), "n": int(e.n)}

## His number for a target: one stat, or a combined total (his own two added: any mix counts).
## (Pending AND targets are converted on load, combined_target; should one reach here it counts
## the same way.)
static func _stat(line: Dictionary, stat: String) -> int:
	match stat:
		"ga", "and_ga": return int(line.get("g", 0)) + int(line.get("a", 0))
		"stbl", "and_stbl": return int(line.get("st", 0)) + int(line.get("bl", 0))
	return int(line.get(stat, 0))

## A game's score from your players' lines, [yours, theirs] (your goals, your keeper's goals
## against): for a settlement handed no score (the Developer Mode lab's).
static func _score_of(t: PoloTeam, lines: Dictionary) -> Array:
	var ours := 0
	var theirs := 0
	for id in lines:
		var ln: Dictionary = lines[id]
		ours += int(ln.get("g", 0))
		if bool(ln.get("gk", false)) or ln.has("sv"):
			theirs = maxi(theirs, int(ln.get("ga", 0)))
	return [ours, theirs]

## After PROVE ME WRONG's game: the lineup as it was, if you haven't changed it since; else
## just the two put back where they were (if they're still in those places); else as you left it.
static func _restore(t: PoloTeam, e: Dictionary) -> void:
	if t.lineup == (e.get("set", []) as Array):
		t.lineup = (e.was as Array).duplicate() if bool(e.get("had", true)) else []
		return
	var place := int(e.place)
	var at := t.lineup.find(int(e.displaced))
	if place < t.lineup.size() and int(t.lineup[place]) == int(e.pid) and at >= PoloTeam.STARTERS:
		t.lineup[at] = int(e.pid)
		t.lineup[place] = int(e.displaced)
		t.sync_lineup()

## Everything still riding on a game that won't come (the season's over): undone without a
## reward or a penalty, the lineup put back, saved as void.
static func void_all(c: Career, why: String) -> void:
	for e in c.coach_pending:
		if String(e.k) == "pmw" and c.teams.has(String(e.team)):
			_restore(c.teams[String(e.team)], e)
		c.coach_results.append({"eid": int(e.eid), "event": String(e.event), "title": String(e.title), "k": String(e.k), "pid": int(e.pid),
			"outcome": "void", "note": why, "label": String(e.label), "lines": [["NO BONUS, NO PENALTY", "info"]], "shown": true, "year": c.year, "week": c.week})
	c.coach_pending = []

# ------------------------------------------------------------------ the progression card's numbers
## A player's development and HOT STAR PROGRESS as the coaching progression card (ProgressCard)
## shows them. Read only: {l: his development level (Development.level_index: never shown, it only
## says which requirement his XP is against), x: XP towards his next upgrade, tok: upgrades held,
## max: fully developed, hb: coaching HOT STAR PROGRESS (heat_bonus), and PlayerForm.momentum's
## bar (0..1), bl (its label), next (its next milestone) and st (his status), cv (the MAX XP Polo
## Points paid him this session: converted)}. {} for nobody.
static func card_snap(p: PoloPlayer) -> Dictionary:
	if p == null:
		return {}
	var m := PlayerForm.momentum(p)
	return {"l": Development.level_index(p), "x": p.xp, "tok": p.tokens, "heat": p.heat,
		"max": Development.is_maxed(p) or p.tokens >= Development.boxes_left(p),
		"hb": p.heat_bonus, "bar": float(m.bar), "bl": String(m.bar_label), "next": String(m.next), "st": String(m.status),
		"cv": int(converted.get(p.id, 0))}

## The card's {before, after} for `p` now, `before` being his card_snap from before the change; {}
## when nothing it shows moved. "pp": the Polo Points MAX XP paid him for XP he couldn't use (only
## when there were any); "only_pp" when that's all there is (MaxXpNotice instead of the card). A Hot Star unlocked by it adds "unlock": [heat before, heat now]. `isolate_hot` (a challenge settled with its game): the HOT STAR bar
## before is his bar now with only the coaching progress put back, so the game's own grade (which
## moves his run too) isn't counted as the coaching's. Nothing is changed (heat_bonus is put back).
static func card_pair(p: PoloPlayer, before: Dictionary, isolate_hot: bool = false) -> Dictionary:
	if p == null or before.is_empty():
		return {}
	var after := card_snap(p)
	var b := before.duplicate()
	if isolate_hot:
		var hb := p.heat_bonus
		var heat := p.heat
		p.heat_bonus = float(before.hb)
		p.heat = int(before.get("heat", p.heat))   # (a star the coaching itself unlocked: read from before it)
		var m := PlayerForm.momentum(p)
		p.heat_bonus = hb
		p.heat = heat
		b["bar"] = float(m.bar)
		b["bl"] = String(m.bar_label)
		b["next"] = String(m.next)
		b["st"] = String(m.status)
	var xp_moved := int(b.l) != int(after.l) or int(b.x) != int(after.x)
	var hot_moved := not is_equal_approx(float(b.bar), float(after.bar)) or not is_equal_approx(float(b.hb), float(after.hb)) \
		or int(b.get("heat", 0)) != int(after.heat)
	var pp := maxi(0, int(after.get("cv", 0)) - int(b.get("cv", 0)))
	if not xp_moved and not hot_moved and pp <= 0:
		return {}
	var out := {"before": b, "after": after}
	if pp > 0:
		out["pp"] = pp
		if not xp_moved and not hot_moved:
			out["only_pp"] = true   # (nothing on his card moved: the small MAX XP notice, no card)
	if int(after.heat) > int(b.get("heat", 0)):
		# a Hot Star unlocked (PlayerForm.settle_heat): the card's bar fills to exactly 100% on the
		# star it was heading for, and "unlock" says which (the cinematic, ProgressCard.unlock, follows)
		var shown := after.duplicate()
		for k in ["bl", "next", "st"]:
			shown[k] = b[k]
		shown["bar"] = 1.0
		out["after"] = shown
		out["unlock"] = [int(b.get("heat", 0)), int(after.heat)]
	return out

## Every player's development XP in all, levels included (to tell what a decision paid).
static func xp_sum(t: PoloTeam) -> int:
	var out := 0
	for p in t.roster:
		out += p.xp
		for n in Development.level_index(p):
			out += Development.xp_required(n)
	return out

## Remembers a decision just applied (the session's history, never saved): what was picked, and
## what it changed now (`before`: {wallet, xp, susp} from just before apply()).
static func note_decision(c: Career, ev: Dictionary, i: int, lines: Array, before: Dictionary) -> void:
	var p := c.team().find_id(int(ev.get("pid", -1)))
	var chs := choices_for(ev)
	decisions.append({"event": String(ev.get("id", "")), "title": String(scenario(String(ev.get("id", ""))).get("headline", "")),
		"pid": int(ev.get("pid", -1)), "name": p.short_name().to_upper() if p != null else "THE TEAM",
		"choice": String(chs[i].label) if i < chs.size() else "", "special": is_special(ev), "dev": bool(ev.get("dev", false)),
		"xp": xp_sum(c.team()) - int(before.get("xp", 0)), "credits": c.wallet() - int(before.get("wallet", 0)),
		"susp": (p.susp - int(before.get("susp", 0))) if p != null else 0,
		"lines": lines.filter(func(l): return String(l[0]) != ""), "when": "%s %s" % [c.season_label(), c.calendar_text()]})
	while decisions.size() > DECISIONS_MAX:
		decisions.pop_front()

## The settled consequences the postgame hasn't shown yet.
static func unshown(c: Career) -> Array:
	return c.coach_results.filter(func(r): return not bool(r.get("shown", false)))

## Marks every settled consequence shown (the postgame's showed them once).
static func mark_shown(c: Career) -> void:
	for r in c.coach_results:
		r["shown"] = true
