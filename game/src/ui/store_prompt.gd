class_name StorePrompt
extends RefCounted
## Store prompts shown in the flow of play:
##   need()        - a coin cost: do it if the coins are there, else say so, with the way to the
##                   Polo Points Shop.
##   pro_locked()  - a PRO feature was tapped: show PRO and unlock it on the spot.
##   buy_then()    - buy a product and run a callback when it lands.
## Plus value helpers used by the store screen (what a pack buys, the next upgrade).

static var _waiters: Array = []

## Runs `action` if the Polo Points cover `cost`, otherwise says how many it's short.
static func need(c: Career, cost: int, what: String, action: Callable) -> void:
	if Wallet.can_afford_yellow(c, cost):
		action.call()
		return
	var short := cost - c.wallet()
	Game.dialog("NOT ENOUGH POLO POINTS", "%s costs %s and you have %s: %s short.\n\nPolo Points come from games, the season's start, achievements and coaching events, or the Polo Points Shop (its LUCKY SPIN is free with an ad)." % [
		what, CreditCoin.tag(cost), CreditCoin.tag(c.wallet()), CreditCoin.tag(short)], [
		["POLO POINTS SHOP", func(): Game.goto("store"), "primary"],
		["OK", Callable(), "ghost"]])

static func pro_locked(feature: String = "") -> void:
	var lead := ("%s is part of PIXEL POLO +, a" % feature) if feature != "" else "PIXEL POLO + is a"
	var body := "%s one-time %s unlock. Yours forever, on every career:\n\n- %s" % [lead, Store.price(Store.PRO_ID), "\n- ".join(Store.pro_perks())]
	Game.dialog("PIXEL POLO +", body, [
		["UNLOCK  %s" % Store.price(Store.PRO_ID), func(): buy_then(Store.PRO_ID, func(): Game.toast("PIXEL POLO + unlocked! Thanks, Coach.", UI.GOLD)), "primary"],
		["NOT NOW", Callable(), "ghost"]])

## Buys `id`; on success runs `on_ok`. Failures and pending purchases are toasted.
static func buy_then(id: String, on_ok: Callable = Callable()) -> void:
	if not Store.available():
		Game.toast("Store unavailable right now", UI.BAD)
		return
	var w := Waiter.new()
	w.id = id
	w.on_ok = on_ok
	_waiters.append(w)
	Store.purchase_finished.connect(w.done)
	Game.toast("Opening the %s..." % ("TEST STORE" if Store.is_test_store() else "store"), UI.ACCENT)
	Store.buy(id)

class Waiter extends RefCounted:
	var id := ""
	var on_ok: Callable
	func done(pid: String, ok: bool, message: String) -> void:
		if pid != id:
			return
		Store.purchase_finished.disconnect(done)
		StorePrompt._waiters.erase(self)
		if ok:
			var p := Store.product(id)
			if p.has("credits"):
				Game.toast("%s Polo Points" % CreditCoin.tag(int(p.credits), true), UI.GOLD)
			elif message != "":
				Game.toast(message, UI.GOLD)   # (a restore: what came back)
			if on_ok.is_valid():
				on_ok.call()
		elif message != "":
			Game.toast(message, UI.WARN)

