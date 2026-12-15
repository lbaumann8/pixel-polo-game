class_name Wallet
extends RefCounted
## THE COIN SERVICE: every coin the game grants or spends goes through here. There is ONE currency,
## YELLOW COINS, and one balance the player sees: yellow(). Behind it, kept apart only for the books:
##
##   DYNASTY  Career.credits: given and earned in a dynasty, saved with it, gone with it.
##   SHARED   Store.bank: coins that belong to no dynasty, in every career, never lost to a new or
##            a deleted one: bought in the Polo Points Shop, converted from retired Blue Coins,
##            refunds for retired items, Pixel Polo +'s grant (CoinVault.sources says which).
##
## Spending takes the dynasty's own first, then the shared ones, journaled against the career until
## its save commits them (CoinVault.debit), so nothing is paid twice or for nothing. The vault
## arguments default to the real one; Developer Mode passes sandboxes.
##
## The old Coin Exchange is gone, but an older save can still be behind what it took: the record of
## it lives on in Store.ledger, and reconcile_exchanges takes those coins off when that save loads.

const YELLOW := "yellow"
## The retired Blue Coin's value in Yellow Coins: the exchange's rate, what every balance,
## price and refund converted at (EconomyMigration).
const RATE := 5

## The last spend or grant, for Developer Mode: {k, cur, n, earned, legacy, what}.
static var last := {}

static func legacy_vault(v: CoinVault = null) -> CoinVault:
	if v == null and Game.sandbox_vault != null:
		return Game.sandbox_vault   # (LEARN WP's practice career: never the real shared Polo Points)
	return v if v != null else Store.bank

## The dynasty's own Yellow Coins.
static func dynasty_yellow(c: Career) -> int:
	return c.credits if c != null else 0

## The shared Yellow Coins.
static func legacy_yellow(v: CoinVault = null) -> int:
	return legacy_vault(v).balance

## Every Yellow Coin this dynasty can spend: the one balance the game shows.
static func yellow(c: Career, v: CoinVault = null) -> int:
	return dynasty_yellow(c) + legacy_yellow(v)

## The shared vault's kinds that were earned, not bought: LEARN WP's rewards and the Lucky Spin
## (CoinVault.sources). Purchases, Pixel Polo +'s grant, converted Blue Coins and refunds aren't.
const EARNED_KINDS := ["tutorial", "ad_reward"]

## Every Polo Point earned by playing, ever: this dynasty's (Career.pp_earned) and the shared
## vault's earned kinds. Spending never lowers it; bought points never raise it.
static func earned_total(c: Career, v: CoinVault = null) -> int:
	var n := c.pp_earned if c != null else 0
	var src: Dictionary = legacy_vault(v).sources
	for k in EARNED_KINDS:
		n += int(src.get(k, 0))
	return n

static func can_afford_yellow(c: Career, n: int, v: CoinVault = null) -> bool:
	return n >= 0 and n <= yellow(c, v)

## Coins in (CreditRewards and Coaching Events, through Career.add_credits): the dynasty's own.
## `convertible` is an old save's book-keeping for reconcile_exchanges.
static func grant_yellow(c: Career, n: int, why: String, convertible: bool = true) -> int:
	if c == null or n <= 0:
		return 0
	c.credits += n
	c.pp_earned += n   # (the lifetime count: every grant here is earned by playing)
	if convertible:
		c.convertible = mini(c.convertible, c.credits - n) + n
		c.cv_earned += n
	(c.season.get("credit_log", []) as Array).append([why, n])
	last = {"k": "grant", "cur": YELLOW, "n": n, "earned": n, "legacy": 0, "what": why}
	note_earned(c, n)
	return n

# ------------------------------------------------------------------ the earning animation's queue
## Coins earned by playing that haven't been shown flying into the balance yet (PointsReward):
## [career uid, n], this session only. Only a record for the picture: the coins are already in
## the balance (and saved with it) before they're listed here, so nothing here can pay, delay or
## take anything. Never saved: a reward the app closed before showing is simply not animated.
static var unshown: Array = []

## Lists `n` earned coins of dynasty `c` to be shown (grant_yellow). Not a practice career's.
static func note_earned(c: Career, n: int) -> void:
	if c == null or n <= 0 or Game.sandbox:
		return
	unshown.append([c.uid, n])

## The coins of `c` still to be shown.
static func unshown_for(c: Career) -> int:
	if c == null:
		return 0
	var n := 0
	for u in unshown:
		if String(u[0]) == c.uid:
			n += int(u[1])
	return n

## Takes up to `n` of `c`'s coins off the list (they're being shown now, or were shown some other
## way). Returns how many it took.
static func take_unshown(c: Career, n: int) -> int:
	if c == null or n <= 0:
		return 0
	var took := 0
	for u in unshown:
		if took >= n or String(u[0]) != c.uid:
			continue
		var k := mini(int(u[1]), n - took)
		u[1] = int(u[1]) - k
		took += k
	unshown = unshown.filter(func(u): return int(u[1]) > 0)
	return took

## Spends `n`: the dynasty's own first, then shared ones (journaled against the career until its
## save: CoinVault.debit). All or nothing. {ok, earned, legacy, txn}.
static func spend_yellow(c: Career, n: int, what: String = "SPEND", v: CoinVault = null) -> Dictionary:
	var lv := legacy_vault(v)
	if n <= 0 or n > yellow(c, lv):
		return {"ok": false, "earned": 0, "legacy": 0, "txn": ""}
	var from_earned := mini(n, dynasty_yellow(c))
	var from_legacy := n - from_earned
	var txn := ""
	if from_legacy > 0:
		txn = lv.debit(from_legacy, c.uid if c != null else "", what)
		if txn == "":
			return {"ok": false, "earned": 0, "legacy": 0, "txn": ""}
	if c != null:
		c.credits -= from_earned
		c.convertible = mini(c.convertible, c.credits)
	if lv == Store.bank and from_legacy > 0:
		Store.vault_changed()
	last = {"k": "spend", "cur": YELLOW, "n": n, "earned": from_earned, "legacy": from_legacy, "what": what, "txn": txn}
	return {"ok": true, "earned": from_earned, "legacy": from_legacy, "txn": txn}

## A dynasty just loaded: if its save is behind the old exchange's ledger (a save from before an
## exchange, or the game stopped before it saved), the coins it already exchanged come off, as far
## as the coins it earned go (never its others). Returns the coins taken.
static func reconcile_exchanges(c: Career, v: CoinVault = null) -> int:
	if c == null:
		return 0
	var total := (v if v != null else Store.ledger).exchanged_by(c.uid)
	var take := mini(maxi(0, total - c.cv_out), clampi(c.convertible, 0, c.credits))
	c.cv_out = total
	if take > 0:
		c.credits -= take
		c.convertible = clampi(c.convertible - take, 0, c.credits)
	return take
