extends Node
## Store: in-app purchases. Pixel Polo + (one-time unlock) and Polo Points packs.
## Ported from Retro Swim with the same product ids, so its App Store setup steps carry over.
##
## Backends (picked at startup):
##   * StoreKit 2 on iOS          - the maintained OpenIAP "godot-iap" plugin (backend_openiap.gd,
##                                   autoload GodotIapPlugin), or the private godot-storekit2 build
##                                   from Retro Swim (class GodotStoreKit2) if that's installed
##   * Google Play Billing        - GodotGooglePlayBilling plugin (JNI singleton)
##   * Test store everywhere else - the editor, the web (itch.io) build and desktop builds: no
##     but a phone                    money, purchases free and clearly labelled (TEST STORE)
## A phone build without its plugin has no store: buttons say so instead of handing out free coins.
##
## ONE CURRENCY: POLO POINTS (PP; once Yellow Coins: same balance, same save keys) (Wallet has the rules). What's bought here is `bank`, a CoinVault in
## user://store.cfg (never in a career save): shared by every career, spent once, never lost to a
## new career, a deleted one or RESET. Blue Coins are gone: EconomyMigration converted them, once
## per account (`econ_v`); `ledger` is their old vault, kept for the Coin Exchange's history.
## Every purchase is credited once (its store transaction id: seen()).
##
## Prices shown in the UI come from the store (localized) once it answers; until then the
## USD list price below is shown. Product IDs must match App Store Connect / Play Console
## (see docs/SPEC.md, section 4).

signal products_updated
signal state_changed
signal purchase_finished(product_id: String, ok: bool, message: String)
signal spin_claimed(result: Dictionary)   # a LUCKY SPIN paid: {txn, seg, pp}

const SAVE_PATH := "user://store.cfg"

const PRO_ID := "pro_unlock"
const TEAMS_ID := "all_teams_unlock"
## One-time unlocks the store keeps track of (the rest are consumables): owned for good, restored
## on a new device, never bought twice.
const NON_CONSUMABLES := ["pro_unlock", "all_teams_unlock"]
const STARTER_ID := "starter_pack"
const PLAYOFF_ID := "playoff_bundle"
## The four Polo Points packs on sale. (Their ids stay blue_*: a product id can't change once it's
## on the App Store and Play Console. The Polo Points Economy update set what they give:
## 60 / 180 / 350 / 800 PP at the same four prices. A consumable's amount is the game's to decide,
## so the products themselves didn't change; only their store listings' text must (docs/SPEC.md, 4).)
## The older products stay in PRODUCTS only so a purchase still pending on the store's side
## arrives; nothing sells them.
const PACK_IDS := ["blue_100", "blue_350", "blue_650", "blue_1400"]

## The catalog. "credits" packs are consumables; PRO is a non-consumable. The starter pack is a
## consumable the game only offers once; the playoff bundle is only on sale around the playoffs.
const PRODUCTS := {
	"pro_unlock": {"type": "pro", "title": "PIXEL POLO +", "usd": 7.99},
	"all_teams_unlock": {"type": "teams", "title": "ALL 30 TEAMS", "usd": 2.99},
	"blue_100": {"type": "pack", "title": "STARTER PACK", "credits": 60, "usd": 1.99},
	"blue_350": {"type": "pack", "title": "GAMEDAY PACK", "credits": 180, "usd": 5.99},
	"blue_650": {"type": "pack", "title": "ALL-STAR PACK", "credits": 350, "usd": 9.99},
	"blue_1400": {"type": "pack", "title": "LEGENDARY PACK", "credits": 800, "usd": 19.99},
	"credits_100": {"type": "pack", "title": "HANDFUL", "credits": 100, "usd": 0.99},
	"credits_250": {"type": "pack", "title": "BALL BAG", "credits": 250, "usd": 1.99},
	"credits_700": {"type": "pack", "title": "CAP RACK", "credits": 700, "usd": 4.99, "badge": "COACH'S PICK"},
	"credits_1600": {"type": "pack", "title": "POOL DECK", "credits": 1600, "usd": 9.99},
	"credits_3600": {"type": "pack", "title": "GRANDSTAND", "credits": 3600, "usd": 19.99},
	"credits_6500": {"type": "pack", "title": "DYNASTY VAULT", "credits": 6500, "usd": 29.99, "badge": "BEST VALUE"},
	"starter_pack": {"type": "starter", "title": "STARTER PACK", "credits": 600, "usd": 1.99},
	"playoff_bundle": {"type": "playoff", "title": "PLAYOFF BUNDLE", "credits": 900, "usd": 4.99},
}
## What PIXEL POLO + gives (the shop's card and wherever a PRO feature is locked).
const PRO_COINS := 200                # once per legitimate purchase: pro_coins (500 before the Polo Points Economy update)
const PRO_PERKS := [
	"200 Polo Points",
	"Player Name & Number Customization",
]
const GOLD_CAP := "ffcf3f"

var pro := false
var all_teams := false                # ALL 30 TEAMS owned: every school open on the Road to Glory (Progression.is_unlocked)
var pro_coins := false                # PRO's coins have been paid (or never will be): never again
var econ_v := 0                       # EconomyMigration's version on this account
var bank := CoinVault.new()           # the shared POLO POINTS: bought, converted, refunded, granted
var ledger := CoinVault.new()         # the retired Blue Coin vault: the old exchange's history, no balance
var looks := VisualUpgrades.new()     # the visual upgrades owned (account-wide)
## LUCKY SPIN (LuckySpin): one allowance per account, in this file, never in a career save. Always
## the real one: 2 spins, then the 6-hour timer, paid into the real shared Polo Points.
var spin := LuckySpin.new()
var test_force := -1                  # automated tests only (Game.test_mode): the next spins' slice
var _spin_rng := RandomNumberGenerator.new()
## The shared coins' balance (bank.balance), for reading; Wallet spends it.
var vault: int:
	get:
		return bank.balance
	set(v):
		bank.balance = maxi(0, v)
var starter_bought := false
var starter_offered := false
var playoff_offered := ""             # season label the playoff popup was last shown in
var gold_cap := false
var caps_owned: Array = []            # (the old Cap Shop: records only, nothing reads them)
var cap_selected := "classic"
var receipts: Array = []              # [{"id","credits","t"}], newest last, capped
var _pending: Array = []              # product ids waiting on approval (Ask to Buy / pending)
var _prices := {}                     # product id -> localized price string from the store
var _inflight := ""                   # product id the player is buying right now
var _backend = null
var backend_name := "none"            # storekit | openiap | play | test | none
## After RESET GAME (reset_all): the store's own word that one-time unlocks are owned (its startup
## sync, a re-announced transaction) is set aside, so the reset really leaves the game without
## them; RESTORE PURCHASES (or buying again) brings them back, as on a new device.
var hold_owned := false
## LEARN WP (LearnProgress): the lessons finished, by id, and the +5 Polo Points milestones paid.
## Kept here, in the one file the shared Polo Points live in, so a lesson's completion and its
## reward are written together (never one without the other), belong to no career (a new or deleted
## dynasty can't earn them again) and survive RESET EVERYTHING (reset_all keeps them).
var learn_done: Array = []
var learn_paid := 0   # (Polo Points paid from finished lessons, LearnProgress)

## A store transaction already credited.
func seen(txn: String) -> bool:
	return bank.seen(txn) or ledger.seen(txn)

## Buys a visual upgrade's next tier with Polo Points: the coins and the unlock in one go, and
## both files written at once, so reloading can't keep the one without the other. "" or why not.
func buy_tier(id: String, c: Career = Game.career) -> String:
	if Game.sandbox:
		return "NOT IN A TUTORIAL"   # (LEARN WP's practice career: nothing account-wide changes)
	var why := looks.buy_tier(id, c)
	if why == "":
		vault_changed()
		Game.save_career()
	return why

## Buys a Goal Celebration (any one, in any order: VisualUpgrades.buy_celeb), saved as buy_tier.
func buy_celeb(n: int, c: Career = Game.career) -> String:
	if Game.sandbox:
		return "NOT IN A TUTORIAL"
	var why := looks.buy_celeb(n, c)
	if why == "":
		vault_changed()
		Game.save_career()
	return why

## Equips an owned Goal Celebration (saved at once).
func equip_celeb(n: int) -> void:
	if Game.sandbox:
		return
	if looks.equip_celeb(n):
		vault_changed()

func equip_level(id: String, lv: int) -> void:
	if Game.sandbox:
		return
	if looks.equip(id, lv):
		vault_changed()

## What PIXEL POLO + gives, as the screens list it.
func pro_perks() -> Array:
	return PRO_PERKS.duplicate()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_spin_rng.randomize()
	_load()
	var phone := OS.get_name() == "iOS" or OS.get_name() == "Android"
	if ClassDB.class_exists("GodotStoreKit2"):
		_backend = load("res://src/store/backend_storekit.gd").new(self)
		backend_name = "storekit"
	elif phone and load("res://src/store/backend_openiap.gd").plugin_present(get_tree()):
		# the maintained OpenIAP plugin (godot-iap): StoreKit 2 on iOS, Play Billing on Android
		_backend = load("res://src/store/backend_openiap.gd").new(self)
		backend_name = "openiap"
	elif Engine.has_singleton("GodotGooglePlayBilling"):
		_backend = load("res://src/store/backend_play.gd").new(self)
		backend_name = "play"
	elif not phone:
		# (no real payment system: the editor, the web build, desktop) purchases are free, labelled
		_backend = load("res://src/store/backend_test.gd").new(self)
		backend_name = "test"
	if _backend != null:
		_backend.start(PRODUCTS.keys())
	Ads.reward_earned.connect(_on_ad_reward)

## A rewarded ad's reward, wherever the player is: the spin is claimed and paid here at once (the
## wheel, open or opened later, shows it: LuckySpin.pending).
func _on_ad_reward(txn: String) -> void:
	if not Ads.spins_need_ad():
		return   # (the editor's test ads never pay spins: without real ads the wheel is free)
	var out := claim_spin(txn)
	if not out.is_empty():
		spin_claimed.emit(out)

## A LUCKY SPIN with no ad, where there's no real ad network (the editor, web, desktop, a phone
## without AdMob): the same allowance and timer, the same real Polo Points. {} when none is left.
func free_spin() -> Dictionary:
	if Ads.spins_need_ad():
		return {}
	var out := claim_spin("free-%d-%d" % [spin_now(), Time.get_ticks_usec()])
	if not out.is_empty():
		spin_claimed.emit(out)
	return out

# ------------------------------------------------------------------ queries
func available() -> bool:
	return _backend != null and _backend.ready()

func is_test_store() -> bool:
	return backend_name == "test"

func product(id: String) -> Dictionary:
	return PRODUCTS.get(id, {})

## Does the player own one-time unlock `id` (as last verified by the store)?
func owns(id: String) -> bool:
	match id:
		PRO_ID:
			return pro
		TEAMS_ID:
			return all_teams
	return false

func credits_of(id: String) -> int:
	return int(product(id).get("credits", 0))

func price(id: String) -> String:
	if _prices.has(id):
		return _prices[id]
	return "$%.2f" % float(product(id).get("usd", 0.0))

# ------------------------------------------------------------------ actions
func buy(id: String) -> void:
	if not PRODUCTS.has(id):
		return
	if Game.sandbox:
		# (LEARN WP's walkthroughs never buy anything for real)
		purchase_finished.emit.call_deferred(id, false, "Purchases are off during tutorials.")
		return
	# refusals are announced on the next frame so a caller can await purchase_finished after buy()
	if not available():
		purchase_finished.emit.call_deferred(id, false, "The store isn't available right now.")
		return
	if id in NON_CONSUMABLES and owns(id):
		purchase_finished.emit.call_deferred(id, true, "You already own %s." % product(id).get("title", id))
		return
	if id == STARTER_ID and starter_bought:
		purchase_finished.emit.call_deferred(id, false, "The starter pack is a one-time offer.")
		return
	if _inflight != "":
		return
	_inflight = id
	_backend.buy(id)

func restore() -> void:
	if hold_owned:
		hold_owned = false   # (you asked for them back: the reset's hold is over)
		_save()
	if not available():
		purchase_finished.emit.call_deferred("restore", false, "The store isn't available right now.")
		return
	_backend.restore()

## The vault moved (Wallet.spend took from it): saved at once, so it never depends on a career save.
func vault_changed() -> void:
	_save()
	state_changed.emit()

## A career's save is on disk (Game.save_career): what it spent from the vault is final.
func commit_career(uid: String) -> void:
	if uid != "" and bank.commit(uid) > 0:
		_save()

## A career is loaded or deleted (Game): vault coins it spent on something its save never got are
## refunded ("*": every career, RESET EVERYTHING). Returns the coins refunded.
func reconcile_career(uid: String) -> int:
	if uid == "":
		return 0
	var back := bank.reconcile(uid)
	if back > 0:
		_save()
		state_changed.emit()
	return back

# ------------------------------------------------------------------ backend callbacks
func _on_price(id: String, localized: String) -> void:
	if localized != "":
		_prices[id] = localized
		products_updated.emit()

func _on_owned(id: String) -> void:
	## a non-consumable the store says the player owns (startup sync / restore)
	if hold_owned:
		return   # (reset: only RESTORE PURCHASES brings it back)
	if id in NON_CONSUMABLES and not owns(id):
		_grant(id, "restored")

## A completed purchase. token = store transaction token when there is one (Play), used to
## never grant the same purchase twice.
func _on_purchased(id: String, token: String = "") -> void:
	if seen(token):
		_finish_inflight(id, false, "")   # already credited: no second toast
		return
	if id in NON_CONSUMABLES and owns(id):
		_finish_inflight(id, true, "")
		return
	if hold_owned and id in NON_CONSUMABLES and id != _inflight:
		return   # (reset: a transaction the store re-announces doesn't bring it back; buying it does)
	var consumable: bool = not id in NON_CONSUMABLES
	if consumable and token == "" and id != _inflight and not id in _pending:
		# StoreKit re-announces transactions it has already delivered; only credit consumables
		# the player is buying right now or that were waiting on approval.
		return
	_pending.erase(id)
	_grant(id, "purchase", token)
	_finish_inflight(id, true, "")

func _on_pending(id: String) -> void:
	if not id in _pending:
		_pending.append(id)
	_save()
	_finish_inflight(id, false, "Purchase pending: it will arrive once it's approved.")

func _on_failed(id: String, message: String, canceled: bool) -> void:
	_finish_inflight(id, false, "" if canceled else message)

func _on_revoked(id: String) -> void:
	if id == PRO_ID and pro:
		pro = false
	elif id == TEAMS_ID and all_teams:
		all_teams = false   # (refunded: back to the schools earned on the Road to Glory)
	else:
		return
	_save()
	state_changed.emit()

func _on_restore_done(message: String) -> void:
	var owned := NON_CONSUMABLES.filter(func(id): return owns(id)).map(func(id): return String(product(id).title))
	purchase_finished.emit("restore", message == "", message if message != "" else (("Restored: %s." % ", ".join(owned)) if not owned.is_empty() else "Nothing to restore."))

## Every outcome is announced (listeners filter by product id); the in-flight lock only clears
## for the purchase the player started.
func _finish_inflight(id: String, ok: bool = true, message: String = "") -> void:
	if _inflight == id:
		_inflight = ""
	purchase_finished.emit(id, ok, message)

# ------------------------------------------------------------------ granting
func _grant(id: String, why: String, token: String = "") -> void:
	var p := product(id)
	match p.get("type", ""):
		"pro":
			pro = true
			# the coins come with a real purchase, once: a restore, a re-announced transaction or
			# another device's sync never pays them, and it's never asked again after one
			if why == "purchase" and not pro_coins:
				bank.credit(PRO_COINS, "pro-coins", "PIXEL POLO +", "entitlement")
			pro_coins = true
		"teams":
			all_teams = true   # (only who you can pick: no achievement, no roster, no rating changes)
		"pack", "starter", "playoff":
			if not bank.credit(int(p.credits), token, String(p.get("title", id))):
				return   # (that transaction was already credited)
			if p.type == "starter":
				starter_bought = true
				gold_cap = true
				cap_selected = "gold"   # the starter pack's gold trim goes straight on
			if p.type == "playoff":
				_apply_playoff()
	receipts.append({"id": id, "credits": int(p.get("credits", 0)), "why": why, "txn": token, "t": int(Time.get_unix_time_from_system())})
	if receipts.size() > 50:
		receipts = receipts.slice(receipts.size() - 50)
	_save()
	Sfx.play("coins")
	if id != _inflight and why == "purchase":
		# arrived in the background (an approved Ask to Buy, a purchase made on another device)
		Game.toast("%s arrived: %s" % [p.get("title", id), CreditCoin.tag(int(p.get("credits", 0)), true)] if p.has("credits") else "%s unlocked" % p.get("title", id), UI.GOLD)
	state_changed.emit()

## Everyone healthy.
func _apply_playoff() -> void:
	var c = Game.career
	if c == null:
		return
	for p in c.team().roster:
		Development.heal(p)
	c.add_news("PLAYOFF BUNDLE: ice baths, physio, a pep rally. The whole team is fit and fired up.")
	Game.save_career()

# ------------------------------------------------------------------ LUCKY SPIN
func spin_state() -> LuckySpin:
	return spin

## The clock the allowance runs on: the real one.
func spin_now() -> int:
	return int(Time.get_unix_time_from_system())

## A rewarded ad finished with its reward (Ads.reward_earned): one spin, decided and credited here,
## saved in the same write, before the wheel moves, so a crash mid-animation can neither lose it nor
## pay it twice (the next shop visit shows it: LuckySpin.pending). {} when nothing is paid.
## `seg` forces a slice: automated tests only (Game.test_mode).
func claim_spin(txn: String, seg: int = -1) -> Dictionary:
	if Game.sandbox:
		return {}
	var forced := seg if seg >= 0 else test_force
	var out := spin.claim(txn, spin_now(), _spin_rng, forced if Game.test_mode else -1)
	if out.is_empty():
		return out
	if not bank.credit(int(out.pp), "spin:" + txn, "LUCKY SPIN", "ad_reward"):
		return {}
	receipts.append({"id": "lucky_spin", "credits": int(out.pp), "why": "ad" if txn.begins_with("ad-") else "free", "txn": txn, "t": spin_now()})
	if receipts.size() > 50:
		receipts = receipts.slice(receipts.size() - 50)
	_save()
	return out

## The wheel has shown its result: the header's balance may move now.
func spin_shown() -> void:
	if spin.pending.is_empty():
		return
	spin.pending = {}
	_save()
	state_changed.emit()

# ------------------------------------------------------------------ persistence
func _load() -> void:
	var cf := ConfigFile.new()
	if SafeFile.load_config(cf, SAVE_PATH) != OK:   # (damaged: its previous good copy)
		return
	pro = cf.get_value("s", "pro", false)
	all_teams = cf.get_value("s", "all_teams", false)
	bank = CoinVault.from_dict({"balance": int(cf.get_value("s", "vault", 0)), "credited": cf.get_value("s", "tokens", []),
		"open": cf.get_value("s", "open_txns", []), "sources": cf.get_value("s", "sources", {})})
	ledger = CoinVault.from_dict({"balance": int(cf.get_value("s", "blue", 0)), "credited": cf.get_value("s", "blue_tokens", []),
		"exchanges": cf.get_value("s", "exchanges", []), "exchanged": cf.get_value("s", "exchanged", {})})
	looks = VisualUpgrades.from_dict(cf.get_value("s", "looks", {}))
	pro_coins = cf.get_value("s", "pro_coins", false)
	econ_v = cf.get_value("s", "econ_v", 0)
	starter_bought = cf.get_value("s", "starter_bought", false)
	starter_offered = cf.get_value("s", "starter_offered", false)
	playoff_offered = cf.get_value("s", "playoff_offered", "")
	gold_cap = cf.get_value("s", "gold_cap", false)
	caps_owned = cf.get_value("s", "caps_owned", [])
	cap_selected = cf.get_value("s", "cap_selected", "classic")
	receipts = cf.get_value("s", "receipts", [])
	_pending = cf.get_value("s", "pending", [])
	hold_owned = cf.get_value("s", "hold_owned", false)
	spin = LuckySpin.from_dict(cf.get_value("s", "spin", {}))
	learn_done = cf.get_value("s", "learn_done", [])
	# (an older save paid +5 per milestone: learn_claimed milestones)
	learn_paid = int(cf.get_value("s", "learn_paid", int(cf.get_value("s", "learn_claimed", 0)) * 5))
	migrate_economy()

## EconomyMigration on this account; saved in the one write that marks it done.
func migrate_economy() -> Dictionary:
	var s := {"v": econ_v, "bank": bank, "old": ledger, "looks": looks, "pro": pro, "pro_coins": pro_coins}
	var out := EconomyMigration.run(s)
	if bool(out.ran):
		econ_v = int(s.v)
		pro_coins = bool(s.pro_coins)
		_save()
	return out

func _save() -> void:
	if Game.test_mode:
		return
	var cf := ConfigFile.new()
	cf.set_value("s", "pro", pro)
	cf.set_value("s", "pro_coins", pro_coins)
	cf.set_value("s", "econ_v", econ_v)
	cf.set_value("s", "sources", bank.sources)
	cf.set_value("s", "all_teams", all_teams)
	cf.set_value("s", "vault", bank.balance)
	cf.set_value("s", "open_txns", bank.open)
	cf.set_value("s", "blue", ledger.balance)
	cf.set_value("s", "blue_tokens", ledger.credited)
	cf.set_value("s", "exchanges", ledger.exchanges)
	cf.set_value("s", "exchanged", ledger.exchanged)
	cf.set_value("s", "looks", looks.to_dict())
	cf.set_value("s", "starter_bought", starter_bought)
	cf.set_value("s", "starter_offered", starter_offered)
	cf.set_value("s", "playoff_offered", playoff_offered)
	cf.set_value("s", "gold_cap", gold_cap)
	cf.set_value("s", "caps_owned", caps_owned)
	cf.set_value("s", "cap_selected", cap_selected)
	cf.set_value("s", "receipts", receipts)
	cf.set_value("s", "tokens", bank.credited)
	cf.set_value("s", "pending", _pending)
	cf.set_value("s", "hold_owned", hold_owned)
	cf.set_value("s", "spin", spin.to_dict())
	cf.set_value("s", "learn_done", learn_done)
	cf.set_value("s", "learn_paid", learn_paid)
	# write, verify, rename (SafeFile): purchased Polo Points and unlocks are never left half-written
	SafeFile.save_config(cf, SAVE_PATH)

## RESET EVERYTHING (DEV screen): PRO, ALL 30 TEAMS, the starter / playoff offers, the purchased
## Polo Points and every visual upgrade are gone from the game; one-time unlocks stay away until
## RESTORE PURCHASES (or buying again) asks for them (hold_owned). Consumable coins can't be
## restored by any store, so they're gone for good. Kept: the list of store transactions already
## credited (so a re-announced purchase can't pay its coins again), the receipts, the old
## exchange's history, that PRO's coins have been paid, and the LUCKY SPIN allowance (a reset
## never hands out spins).
func reset_all() -> void:
	var kept_txns := bank.credited
	var kept_ledger := ledger
	var kept_receipts := receipts
	var kept_coins := pro_coins
	var kept_v := econ_v
	var kept_spin := spin
	var kept_learn := learn_done
	var kept_paid := learn_paid
	reset_for_tests()
	bank.credited = kept_txns
	ledger = kept_ledger
	receipts = kept_receipts
	pro_coins = kept_coins
	econ_v = kept_v
	spin = kept_spin
	learn_done = kept_learn   # (LEARN WP's rewards are paid once per account, reset or not)
	learn_paid = kept_paid
	hold_owned = true
	_save()
	state_changed.emit()

## Test harness: forget everything (never called by the game).
func reset_for_tests() -> void:
	pro = false
	all_teams = false
	pro_coins = false
	econ_v = EconomyMigration.VERSION
	bank = CoinVault.new()
	ledger = CoinVault.new()
	looks = VisualUpgrades.new()
	starter_bought = false
	starter_offered = false
	playoff_offered = ""
	gold_cap = false
	caps_owned = []
	cap_selected = "classic"
	receipts = []
	_pending = []
	_inflight = ""
	hold_owned = false
	spin = LuckySpin.new()
	test_force = -1
	learn_done = []
	learn_paid = 0
