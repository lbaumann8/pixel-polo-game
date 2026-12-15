class_name PromoCodes
extends RefCounted
## THE REDEEM CODES: the one place a code is added, changed or switched off. Store.redeem_code pays
## whatever an entry says; nothing else knows any code by name.
##
## To add one, add a line to CODES. The key is the code in CAPITALS (players may type it any way).
##   "coins"    Coins to give
##   "points"   Polo Points to give. (The game has one currency: both go into the same shared
##              balance. They're separate so the popup can call the reward by either name.)
##   "plus"     true: PIXEL POLO + for good, with everything a purchase of it gives
##   "expires"  the last moment it works, UTC: "2027-06-30" (that whole day) or "2027-06-30T18:00:00"
##   "active"   false: switched off (it reads as an invalid code)
## Every field is optional and they combine freely. Never reuse a retired code's name: whoever
## redeemed it once can't redeem it again.
##
## The codes ship inside the game and the device checks them: someone who unpacks the build can read
## them. Single-use or secret codes would need a server.

const CODES := {
	# (the live codes are kept out of the public repository: this is a switched-off example)
	"EXAMPLECODE": {"plus": true, "coins": 10000, "active": false},
	# (the placeholder codes from before the real ones: off)
	"WELCOME": {"coins": 500, "active": false},
	"POLO100": {"coins": 100, "active": false},
	"CHAMPION": {"coins": 1000, "active": false},
}

static func normalize(code: String) -> String:
	return code.strip_edges().to_upper()

## What `code` is at `now` (unix seconds): {status, coins, points, plus}. status is "ok", "invalid"
## (unknown, switched off, or giving nothing) or "expired".
static func lookup(code: String, now: int, codes: Dictionary = CODES) -> Dictionary:
	var out := {"status": "invalid", "coins": 0, "points": 0, "plus": false}
	var d: Dictionary = codes.get(normalize(code), {})
	if d.is_empty() or not bool(d.get("active", true)):
		return out
	out.coins = maxi(0, int(d.get("coins", 0)))
	out.points = maxi(0, int(d.get("points", 0)))
	out.plus = bool(d.get("plus", false))
	if out.coins + out.points <= 0 and not out.plus:
		return out
	out.status = "expired" if _expired(String(d.get("expires", "")), now) else "ok"
	return out

static func _expired(until: String, now: int) -> bool:
	if until == "":
		return false
	var end := until if "T" in until else until + "T23:59:59"
	return now > int(Time.get_unix_time_from_datetime_string(end))   # (a date it can't read is 0: expired)
