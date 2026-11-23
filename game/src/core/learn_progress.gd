class_name LearnProgress
extends RefCounted
## LEARN WP's progress and its reward: EVERY UNIQUE LESSON FINISHED = +2 POLO POINTS.
##
##   - A lesson counts once, by its permanent id (Store.learn_done). Replays never add to it.
##   - Both categories count towards the same total.
##   - Account-wide: kept in user://store.cfg with the shared Polo Points (Store.bank), never in a
##     career save, so no new, loaded or deleted dynasty can earn it again; RESET EVERYTHING keeps it.
##   - Paid by amount owed: Store.learn_paid is the Polo Points already paid from lessons, and a
##     completion pays whatever count() x PER is still owed (normally exactly PER). Each payment is
##     a credit with its own transaction id ("learnwp2_<owed total>", which CoinVault.credit takes
##     once), so a double tap, a reload or an animation replay can never pay twice. The completion,
##     the paid total and the coins are written in ONE Store save.
##   - Only lessons that exist count (LearnWP.ids): the total's denominator is the real lesson count.
##   - (Before 2026-11-18 it paid +5 every five lessons; Store loads those saves as 5 per milestone
##     paid, and the next completion pays the difference up to 2 a lesson.)

const PER := 2
const TXN := "learnwp2_%d"

static func done(id: String) -> bool:
	return id in Store.learn_done

## Unique lessons finished (of the ones in the game now).
static func count() -> int:
	var n := 0
	for id in LearnWP.ids():
		if done(id):
			n += 1
	return n

static func total() -> int:
	return LearnWP.ids().size()

## Polo Points earned from lessons so far.
static func earned() -> int:
	return Store.learn_paid

## Polo Points every lesson together is worth.
static func potential() -> int:
	return total() * PER

## Polo Points still to earn (the lessons not finished yet).
static func left() -> int:
	return (total() - count()) * PER

## THE ROAD TO GLORY'S TIER 2: every tutorial finished opens the RISING PROGRAMS (Progression's
## "tutorials" achievement). Awards it once every lesson in the game is done (never in a practice
## sandbox) and saves the profile. Returns the new achievements (Progression.award), [] if none.
static func check_glory() -> Array:
	if Game.sandbox or total() == 0 or count() < total():
		return []
	var got := Game.progression().award([GLORY_ID])
	if not got.is_empty():
		Game.save_progress()
	return got

## check_glory, then the unlock show (TeamUnlock) if it opened any school. `done` runs when the
## show closes. True: the show began.
static func show_glory(done: Callable = Callable()) -> bool:
	var got := check_glory()
	if got.is_empty() or int(got[0].count) <= 0 or Game.overlay == null:
		return false
	Game.achievement_dialog({"type": "achievement", "id": got[0].id, "title": got[0].title, "count": got[0].count}, done)
	return true

## The schools the "tutorials" achievement opens (shown as the hub's reward).
static func glory_teams() -> int:
	return Game.progression().schools_in_tier(int(Progression.achievement(GLORY_ID).get("tier", 2))).size()

static func glory_earned() -> bool:
	return GLORY_ID in Game.progression().done

const GLORY_ID := "tutorials"

## Lesson `id`'s success conditions are met. Records it (the first time only), pays what's now
## owed, and saves both at once. {first, paid, count, total, earned}.
static func complete(id: String) -> Dictionary:
	var first := not done(id) and id in LearnWP.ids()
	if first:
		Store.learn_done.append(id)
	var paid := 0
	var owed := count() * PER
	if Store.learn_paid < owed:
		var due := owed - Store.learn_paid
		Store.learn_paid = owed
		if Store.bank.credit(due, TXN % owed, "LEARN WP REWARD", "tutorial"):
			paid = due
	if first or paid > 0:
		Store.vault_changed()   # (one write: the lesson, the paid total and the coins together)
	return {"first": first, "paid": paid, "count": count(), "total": total(), "earned": earned()}
