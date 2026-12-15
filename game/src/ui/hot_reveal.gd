class_name HotReveal
extends Control
## The postgame HOT STAR reveal: after the final score, each of your players who EARNED a Hot Star
## in that game (his HEAT went up: PlayerForm.grade_team's rows) gets the Hot Star unlock, one at a
## time: his own roster card, its HOT STAR bar heating to 100%, the eruption, the flip back and the
## flaming star slammed onto his star bar (ProgressCard.unlock: the game's one unlock animation,
## the full one for a 1st Hot Star, a shorter one for a 2nd). Each card waits for CONTINUE, then the
## next comes up; after the last, `finished`. Nobody heated up: nothing plays (heaters() is empty
## and the summary goes straight on).
## Only showing: the stars were given (and the career saved) by the game's grade before this opens;
## it never grades, saves or changes a player, and each real milestone plays once (the summary is
## shown once a game). A tap skips the card under way to its finished state; skip() ends it all.

signal finished

const WORDS := {PlayerForm.HOT: "HEATING UP!", PlayerForm.VERY_HOT: "ON FIRE!"}
const YELLOW := Color("ffd83d")

var items: Array = []         # [{p, from, to, bar}] (heaters())
var team: PoloTeam            # whose caps the players wear
var running := false
var index := 0                # the next item to show
var card: ProgressCard        # the unlock up now
var motion: Variant = null    # null: as Settings say (ProgressCard: Juice); true / false to force it

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

# ------------------------------------------------------------------ who
## The players whose HEAT went up in the game these rows grade (PlayerForm.grade_team: "before"
## and "after" are his form either side of it), keeper first as the rows are: [{p, from, to, bar}],
## `bar` his HOT STAR PROGRESS before the game (the row's bar_before; a run one game short of it
## for rows from before it was kept). The same or cooler (HOT stays HOT, VERY HOT drops to HOT,
## HOT to NORMAL) isn't shown.
static func heaters(rows: Array) -> Array:
	var out: Array = []
	for r in rows:
		var from := String(r.get("before", PlayerForm.NORMAL))
		var to := String(r.get("after", PlayerForm.NORMAL))
		if PlayerForm.level_of(to) > PlayerForm.level_of(from):
			var at := PlayerForm.HOT_AT if PlayerForm.level_of(from) == 0 else PlayerForm.VERY_HOT_AT
			out.append({"p": r.p, "from": from, "to": to, "bar": float(r.get("bar_before", float(at - 1) / float(at)))})
	return out

## The red stars earned, one level at a time: NORMAL to VERY HOT is two.
static func steps_of(from: String, to: String) -> Array:
	var out: Array = []
	for lv in range(PlayerForm.level_of(from), PlayerForm.level_of(to)):
		out.append([PlayerForm.state_of(lv), PlayerForm.state_of(lv + 1)])
	return out

static func word_for(state: String) -> String:
	return String(WORDS.get(state, ""))

# ------------------------------------------------------------------ playing
## Starts the reveal for `list` (heaters()), wearing `team_`'s caps. Returns false (and plays
## nothing) when the list is empty. `with_motion` null: as Settings say.
func start(list: Array, team_: PoloTeam, with_motion: Variant = null) -> bool:
	items = list
	team = team_
	motion = with_motion
	index = 0
	running = not items.is_empty()
	if running:
		_next()
	return running

## The next player's unlock, or the end.
func _next() -> void:
	card = null
	if not running:
		return
	if index >= items.size() or not is_inside_tree():
		_finish()
		return
	var it: Dictionary = items[index]
	index += 1
	var count := "%d / %d" % [index, items.size()] if items.size() > 1 else ""
	card = ProgressCard.unlock(it.p, team, String(it.from), String(it.to), float(it.bar), _next, motion, count)

## Ends it all at once (whatever card is up goes, the rest aren't shown): the stars are already his.
func skip() -> void:
	if not running:
		return
	if is_instance_valid(card):
		card.dismiss()
	card = null
	_finish()

func _finish() -> void:
	if not running:
		return
	running = false
	finished.emit()

func _exit_tree() -> void:
	# (the summary went first: nothing left over the next screen)
	if is_instance_valid(card):
		card.dismiss()
	card = null
	running = false
