class_name RecruitPacks
extends RefCounted
## RECRUIT PACKS: another way to sign recruits with coins (PackData holds every number).
##
## A pack recruit IS a market recruit: made by the market's own dice (Recruiting.roll_profile)
## and generator (Recruiting.make), with the market's price on him for reference, and signed the
## way the market signs: he goes straight into Career.incoming (INCOMING RECRUITS), yours outright,
## joining as a freshman after the season. Nothing more to pay, no other inventory.
##   - each pack recruit is one of the season's signings (Recruiting.SIGN_MAX): a pack needs as
##     many free signings as it holds recruits, and the market's rules all still hold
##   - the roster cap is the market's: an over-cap projected roster is warned about before the
##     purchase and cut by hand after the season (roster_cuts), never by the pack
##   - no packs while the market is closed (roster cuts)
##
## THE PURCHASE (buy) is one step, all or nothing, before any animation: the recruits are made
## first, then the coins come off (Wallet: the dynasty's own first, then the shared ones, whose
## debit stays open until the career's save commits it), then the recruits are signed and the
## opening is recorded (Career.pack_opens). The caller saves the career at once (purchase()). If
## the game stops before that save, neither the coins nor the recruits reach the disk, and the
## shared coins come back on the next load (CoinVault.reconcile): never charged without the
## recruits, never the recruits without the charge. The animation only shows what's recorded.
##
## FAIR DICE: the odds are exactly PackData's, the same for everyone, every time: nothing about
## spending, earlier packs, recent results or how the taps are made changes them. A pack's dice are
## seeded from the career's id and its pack count (Career.pack_seq) only, so reloading an older
## save can't re-roll a pack that save already bought (the same pack number rolls the same
## upgrades and recruits). Every STAR UPGRADE is decided in buy(): the taps reveal, never roll.

## Why `c` can't buy pack `id` now ("" if it can). `coins` false: everything but the price.
static func buy_block(c: Career, id: String, coins: bool = true) -> String:
	var pk := PackData.pack(id)
	if pk.is_empty():
		return "That pack isn't available."
	if c == null:
		return "Start or continue a dynasty to open packs."
	if c.phase == "cuts":
		return "Packs reopen with the new season."
	var need := int(pk.count)
	if Recruiting.slots_left(c) < need:
		return "Needs %d free signing%s (you have %d of %d left)." % [need, "" if need == 1 else "s",
			Recruiting.slots_left(c), Recruiting.SIGN_MAX]
	if coins and not Wallet.can_afford_yellow(c, int(pk.price)):
		return "Needs %s (you have %s)." % [CreditCoin.tag(int(pk.price)), CreditCoin.tag(c.wallet())]
	return ""

## What buying pack `id` would do to next season's roster: {projected, cap, over} after it.
static func roster_after(c: Career, id: String) -> Dictionary:
	var n := int(PackData.pack(id).get("count", 0))
	return {"projected": Recruiting.projected(c, n), "cap": c.roster_max(), "over": Recruiting.over_by(c, n)}

## BUYS pack `id`: {ok, why, open (the recorded opening), repeat (true when `req` was already
## bought: the same opening back, nothing charged again)}. `req`: the purchase's request id (the
## UI makes one per press of BUY), so a double tap or a retry is still one purchase. Doesn't save:
## purchase() does.
## Every card's four STAR UPGRADE chances are rolled here (roll_steps), then the recruit for the
## rating they end on is made (make_recruit): the opening holds both, and the taps only show them.
static func buy(c: Career, id: String, req: String = "") -> Dictionary:
	if c != null and req != "":
		for o in c.pack_opens:
			if String(o.get("req", "")) == req:
				return {"ok": true, "why": "", "open": o, "repeat": true}
		if req in c.pack_reqs:
			return {"ok": false, "why": "That purchase was already made.", "open": {}, "repeat": true}
	var block := buy_block(c, id)
	if block != "":
		return {"ok": false, "why": block, "open": {}, "repeat": false}
	var pk := PackData.pack(id)
	# 1. the upgrades and the recruits, made before anything is paid (nothing here can fail half way)
	var rng := pack_rng(c, id)
	var used := {}
	for r in c.market + c.incoming:
		used[(r.p as PoloPlayer).last] = true
	var cards: Array = []
	for i in int(pk.count):
		var steps := roll_steps(rng, id)
		var stars := final_stars(steps)
		var p := make_recruit(rng, stars, used)
		used[p.last] = true
		cards.append({"p": p, "stars": stars, "steps": steps})
	# 2. the coins: all or nothing
	if not c.spend_credits(int(pk.price), "PACK " + String(pk.name)):
		return {"ok": false, "why": "Not enough coins.", "open": {}, "repeat": false}
	# 3. signed, and the opening recorded
	c.pack_seq += 1
	var open := {"id": "pk%d" % c.pack_seq, "pack": id, "req": req, "t": int(Time.get_unix_time_from_system()),
		"price": int(pk.price), "cards": [], "taps": [], "shown": [], "done": false}
	for cd in cards:
		var p: PoloPlayer = cd.p
		p.id = c.new_id()
		c.incoming.append({"p": p, "price": Recruiting.price_of(p), "legacy": false, "pack": id, "rating": cd.stars})
		(open.cards as Array).append({"pid": p.id, "stars": cd.stars, "steps": cd.steps, "p": p.to_dict()})
		(open.taps as Array).append(0)
		(open.shown as Array).append(false)
	c.pack_opens.append(open)
	if req != "":
		c.pack_reqs.append(req)
		if c.pack_reqs.size() > PackData.REQUESTS_KEEP:
			c.pack_reqs = c.pack_reqs.slice(c.pack_reqs.size() - PackData.REQUESTS_KEEP)
	_prune(c)
	c.add_news("%s: %s join%s next season" % [String(pk.name), ", ".join(cards.map(func(cd): return (cd.p as PoloPlayer).short_name())),
		"s" if cards.size() == 1 else ""])
	return {"ok": true, "why": "", "open": open, "repeat": false}

## buy(), then the career saved at once (the real career only; tests and Developer Mode's sandbox
## careers never write). {ok, why, open, repeat, saved}.
static func purchase(c: Career, id: String, req: String = "") -> Dictionary:
	var out := buy(c, id, req)
	out["saved"] = false
	if bool(out.ok) and not bool(out.repeat) and c == Game.career:
		out.saved = Game.save_career()
	return out

## A request id for one press of BUY.
static func new_request() -> String:
	return "rq-%x-%x" % [int(Time.get_unix_time_from_system()), Time.get_ticks_usec() & 0xffffffff]

## Pack `id`'s dice for career `c`'s next pack: its id and pack count only.
static func pack_rng(c: Career, id: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["recruit_pack", c.uid, c.pack_seq, id])
	return rng

# ------------------------------------------------------------------ star upgrades
## A card's TAPS upgrade chances for pack `id`: true where that tap climbs a star. Each tap rolls at
## the card's stars at that moment (PackData.up_chance); once it's at MAX_STARS the rest are false
## (rolled as nothing: the show ends there).
static func roll_steps(rng: RandomNumberGenerator, id: String) -> Array:
	var out: Array = []
	var s := PackData.START_STARS
	for k in PackData.TAPS:
		var hit := false
		if s < PackData.MAX_STARS:
			hit = rng.randf() < PackData.up_chance(id, s)
		if hit:
			s += 1
		out.append(hit)
	return out

## The stars after the first `n` of `steps` (all of them: n = -1).
static func stars_after(steps: Array, n: int = -1) -> int:
	var s := PackData.START_STARS
	var upto := steps.size() if n < 0 else mini(n, steps.size())
	for k in upto:
		if bool(steps[k]):
			s += 1
	return mini(s, PackData.MAX_STARS)

static func final_stars(steps: Array) -> int:
	return stars_after(steps)

## How many taps the show needs for `steps`: all TAPS, or fewer when MAX_STARS comes first.
static func taps_needed(steps: Array) -> int:
	var s := PackData.START_STARS
	for k in steps.size():
		if bool(steps[k]):
			s += 1
		if s >= PackData.MAX_STARS:
			return k + 1
	return steps.size()

## Pack `id`'s exact chance of ending on each rating: [P(1), .., P(MAX_STARS)], from the same
## four-tap rule roll_steps uses (a distribution over the taps, no sampling).
static func final_odds(id: String) -> Array:
	var dist: Array = []
	dist.resize(PackData.MAX_STARS + 1)
	dist.fill(0.0)
	dist[PackData.START_STARS] = 1.0
	for k in PackData.TAPS:
		var nxt: Array = []
		nxt.resize(PackData.MAX_STARS + 1)
		nxt.fill(0.0)
		for s in range(1, PackData.MAX_STARS + 1):
			var p := PackData.up_chance(id, s)
			nxt[s] += float(dist[s]) * (1.0 - p)
			if s < PackData.MAX_STARS:
				nxt[s + 1] += float(dist[s]) * p
		dist = nxt
	return dist.slice(1)

## True when his potential is well above his current stars: HIGH CEILING on his card.
const CEILING_GAP := 1.5

static func high_ceiling(p: PoloPlayer) -> bool:
	return p.pot_stars - p.stars >= CEILING_GAP - 0.001

## A recruit whose CURRENT stars are in rating `stars`' band (PackData.STAR_BANDS): the market's
## dice (Recruiting.roll_profile) rolled until his stars land in the band, then made by the
## market's generator and checked on the finished player. Within a band he's exactly as likely to
## be any prospect as the market would make him. A FIVE-STAR (5.0, never on the market) is the
## market's generator at five stars, with a growth class from the market's dice.
const MAKE_TRIES := 4000

static func make_recruit(rng: RandomNumberGenerator, stars: int, used: Dictionary) -> PoloPlayer:
	var band: Array = PackData.STAR_BANDS[clampi(stars, 1, PackData.MAX_STARS)]
	var lo := float(band[0])
	var hi := float(band[1])
	var best: PoloPlayer = null
	for _i in MAKE_TRIES:
		var prof := Recruiting.roll_profile(rng)
		var cur := float(prof[0])
		var pot := float(prof[1])
		if lo > 4.5:
			cur = lo
			pot = maxf(pot, lo)
		elif cur < lo - 0.001 or cur > hi + 0.001:
			continue
		var p := Recruiting.make(rng, cur, pot, String(prof[2]), used)
		if p.stars >= lo - 0.001 and p.stars <= hi + 0.001:
			return p
		best = p
	push_error("RecruitPacks: no %d-star prospect in %d tries" % [stars, MAKE_TRIES])
	return best if best != null else Recruiting.make(rng, lo, lo, "normal", used)

# ------------------------------------------------------------------ openings
## The oldest opening not yet finished ({} when none): a pack bought but not fully shown (the game
## closed during the animation) is offered again, with the same recruits, already signed.
static func pending(c: Career) -> Dictionary:
	if c == null:
		return {}
	for o in c.pack_opens:
		if not bool(o.get("done", false)):
			return o
	return {}

static func find_open(c: Career, open_id: String) -> Dictionary:
	for o in c.pack_opens:
		if String(o.id) == open_id:
			return o
	return {}

## Card `i` of opening `open_id` has been turned over (display only: he's signed either way).
static func mark_shown(c: Career, open_id: String, i: int) -> void:
	var o := find_open(c, open_id)
	if o.is_empty() or i < 0 or i >= (o.shown as Array).size():
		return
	o.shown[i] = true

## One more tap of card `i` has been shown (display only: its result was decided at the purchase).
## Kept in the opening so a show stopped half way resumes at the same tap. Returns the taps shown.
static func mark_tap(c: Career, open_id: String, i: int) -> int:
	var o := find_open(c, open_id)
	if o.is_empty() or i < 0 or i >= (o.taps as Array).size():
		return 0
	var need := taps_needed(o.cards[i].steps)
	o.taps[i] = mini(int(o.taps[i]) + 1, need)
	return int(o.taps[i])

## An opening as a save holds it, made whole: its taps and shown flags, one per card, and every
## card's steps and rating (an opening from before star upgrades: his rating from his own stars,
## its steps the climbs to it). Used by Career.from_dict.
static func normalize(o: Dictionary) -> Dictionary:
	var cards: Array = o.get("cards", [])
	for cd in cards:
		if not (cd as Dictionary).has("steps"):
			var r := PackData.rating_of(float((cd.p as Dictionary).get("stars", 1.5)))
			var steps: Array = []
			for k in PackData.TAPS:
				steps.append(k < r - PackData.START_STARS)
			cd["steps"] = steps
		cd["steps"] = (cd.steps as Array).map(func(x): return bool(x))
		cd["stars"] = final_stars(cd.steps)
	var n := cards.size()
	var shown: Array = (o.get("shown", []) as Array).map(func(x): return bool(x))
	var taps: Array = (o.get("taps", []) as Array).map(func(x): return maxi(0, int(x)))
	shown.resize(n)
	taps.resize(n)
	for i in n:
		shown[i] = bool(shown[i]) if shown[i] != null else false
		taps[i] = mini(int(taps[i]) if taps[i] != null else 0, taps_needed(cards[i].steps))
		if shown[i]:
			taps[i] = taps_needed(cards[i].steps)
	o["shown"] = shown
	o["taps"] = taps
	o["done"] = bool(o.get("done", false))
	return o

## The opening is finished (its summary was shown).
static func finish(c: Career, open_id: String) -> void:
	var o := find_open(c, open_id)
	if o.is_empty():
		return
	for i in (o.shown as Array).size():
		o.shown[i] = true
	o.done = true
	_prune(c)

## The players of an opening, as they were when the pack was opened (his card shows him so even if
## he's been cut since).
static func open_players(o: Dictionary) -> Array:
	return (o.get("cards", []) as Array).map(func(cd): return PoloPlayer.from_dict(cd.p))

static func _prune(c: Career) -> void:
	var done := c.pack_opens.filter(func(o): return bool(o.get("done", false)))
	var extra := done.size() - PackData.HISTORY_KEEP
	if extra <= 0:
		return
	var drop := done.slice(0, extra)
	c.pack_opens = c.pack_opens.filter(func(o): return not o in drop)

# ------------------------------------------------------------------ disclosure
## Pack `id`'s upgrade chances as lines for the store: [["1 > 2 STARS", "80%"], ...].
static func upgrade_lines(id: String) -> Array:
	var out: Array = []
	for s in range(PackData.START_STARS, PackData.MAX_STARS):
		out.append(["%d > %d STARS" % [s, s + 1], pct(PackData.up_chance(id, s) * 100.0)])
	return out

## Pack `id`'s chance of each final rating, exact (final_odds): [["5 STARS", "0.1%"], ...], best first.
static func final_lines(id: String) -> Array:
	var d := final_odds(id)
	var out: Array = []
	for s in range(PackData.MAX_STARS, 0, -1):
		out.append(["%d STAR%s" % [s, "" if s == 1 else "S"], pct(float(d[s - 1]) * 100.0)])
	return out

## A percentage for the odds table: whole when it is whole, else one decimal (two under 1%).
static func pct(x: float) -> String:
	if absf(x - roundf(x)) < 0.005:
		return "%d%%" % roundi(x)
	if x < 1.0:
		return "%.2f%%" % x
	return "%.1f%%" % x

## The lowest rating pack `id` can end on (its first upgrade always landing: 2).
static func minimum(id: String) -> int:
	var d := final_odds(id)
	for s in d.size():
		if float(d[s]) > 1e-9:
			return s + 1
	return 1
