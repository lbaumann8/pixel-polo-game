class_name PackData
extends RefCounted
## RECRUIT PACKS: every number the packs use, in one place (RecruitPacks reads them; nothing else
## hardcodes a price, an odd or a threshold). A new pack is one more entry in PACKS.
##
## STAR UPGRADES: a pack recruit's card comes out of the pack at ONE STAR and gets TAPS chances to
## climb a star (never to drop one), up to five. Every chance is rolled when the pack is bought
## (RecruitPacks.buy), before a coin moves; the taps only show the recorded results in order.
##
## THE RATING IS HIS OWN STARS: the star rating a card ends on is the recruit's CURRENT stars in
## whole stars (Pixel Polo's one star scale, PoloPlayer.stars, the gold of every star bar): a
## 3-star pack recruit is a 3.0 or 3.5-star player (STAR_BANDS). Nothing is added to the player for
## it: he's made by the recruiting market's own dice and generator inside that band.
##
## Balancing: tests/gut/measure/measure_pack_economy.gd simulates it (market value of each band,
## each pack's expected value against its price); RecruitPacks.final_odds gives each pack's exact
## final-rating distribution, which the store discloses and the tests check by simulation.

## A card's start, its chances and its ceiling.
const START_STARS := 1
const MAX_STARS := 5
const TAPS := 4

## The CURRENT stars each whole-star rating stands for: [lowest, highest] (inclusive, halves).
## 1-4 are the market's own range (it makes 1.5 to 4.5); a FIVE-STAR is a 5.0 recruit, which the
## market never offers: the packs' one exclusive.
const STAR_BANDS := {
	1: [1.5, 1.5],
	2: [2.0, 2.5],
	3: [3.0, 3.5],
	4: [4.0, 4.5],
	5: [5.0, 5.0],
}

## THE LOOK IS THE SAME AT EVERY RATING: no colour per star rating (no silver / green / blue /
## purple / gold cards). Every filled star is the game's gold (UI.GOLD); what a rating is worth is
## told by how its stars arrive (StarUpgradeAnimator) and by the card's own star row.

## The packs, in store order. `up`: the chance (percent) that a tap climbs from 1, 2, 3, 4 stars to
## the next. `count`: recruits in the pack; each one is one of the season's signings
## (Recruiting.SIGN_MAX), so a pack never holds more than that. `art`: the wrapper's look.
const PACKS := [
	{"id": "rookie", "name": "ROOKIE PACK", "price": 40, "count": 1, "art": "rookie",
		"blurb": "One recruit. Mostly solid prospects, now and then a real find.",
		"up": [65.0, 35.0, 15.0, 5.0]},
	{"id": "pro", "name": "PRO PACK", "price": 100, "count": 2, "art": "pro",
		"blurb": "Two recruits with better upgrade chances.",
		"up": [80.0, 55.0, 25.0, 10.0]},
	{"id": "elite", "name": "ELITE PACK", "price": 180, "count": 3, "art": "elite",
		"blurb": "Three recruits. The first tap always lands: two stars or better.",
		"up": [100.0, 80.0, 50.0, 20.0]},
]

## How many finished pack openings a career keeps (the newest), for the summary's history.
const HISTORY_KEEP := 12
## How many recent purchase request ids a career remembers, so a repeated tap is one purchase.
const REQUESTS_KEEP := 24

static func pack(id: String) -> Dictionary:
	for p in PACKS:
		if String(p.id) == id:
			return p
	return {}

## The chance (0..1) that pack `id` climbs from `stars` to the next star (0 at MAX_STARS).
static func up_chance(id: String, stars: int) -> float:
	var up: Array = pack(id).get("up", [])
	if stars < START_STARS or stars >= MAX_STARS or stars - 1 >= up.size():
		return 0.0
	return float(up[stars - 1]) / 100.0

## The whole-star rating of CURRENT stars `cur` (STAR_BANDS; below the lowest band is 1).
static func rating_of(cur: float) -> int:
	for s in range(MAX_STARS, 0, -1):
		if cur >= float(STAR_BANDS[s][0]) - 0.001:
			return s
	return 1
