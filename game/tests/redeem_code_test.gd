extends RefCounted
## godot --headless --path game -- --test redeem_code
## godot --path game --resolution 1440x810 -- --test redeem_code_png <out.png>

const CODE := "EXAMPLECODE"
## A catalog of every kind of reward and state, for the rules EXAMPLECODE doesn't use.
const CODES := {
	"COINSONLY": {"coins": 500},
	"POINTSONLY": {"points": 75},
	"PLUSONLY": {"plus": true},
	"COMBO": {"coins": 100, "points": 20, "plus": true},
	"OFF": {"coins": 500, "active": false},
	"NOTHING": {"active": true},
	"OLD": {"coins": 500, "expires": "2020-01-31"},
	"LATER": {"coins": 5, "expires": "2999-12-31"},
	"BADDATE": {"coins": 5, "expires": "soon"},
}

var r
var bought: Array = []

func run(runner) -> void:
	r = runner
	print("redeem codes")
	var old_test_mode := Game.test_mode
	var watch := func(id: String, _ok: bool, _m: String): bought.append(id)
	Store.purchase_finished.connect(watch)
	Game.test_mode = false   # Game.data_dir still points to the isolated --test folder.
	_first_code()
	_config()
	_owner_and_store()
	_failed_save()
	_old_save()
	Game.test_mode = old_test_mode
	await _shop()
	r.check(bought.filter(func(id): return id != "restore").is_empty(), "no redemption ever went through a purchase")
	Store.purchase_finished.disconnect(watch)
	Store.reset_for_tests()
	SafeFile.remove_all(Store.SAVE_PATH)
	Game.career = null
	Game.goto("title")
	await r.get_tree().process_frame

func _fresh() -> void:
	Store.reset_for_tests()
	SafeFile.remove_all(Store.SAVE_PATH)

## The app closed and opened again: nothing but what's on disk.
func _reopen() -> void:
	Store.reset_for_tests()
	Store._load()

func _first_code() -> void:
	_fresh()
	r.check(Store.redeem_code("   ").status == "empty" and Store.redeem_code("NOTACODE").status == "invalid"
		and Store.vault == 0 and not Store.pro, "empty and invalid codes award nothing")
	var out := Store.redeem_code("  derekTheGoat ")
	r.check(out.status == "ok" and out.new_plus and int(out.coins) == 10000 and int(out.bonus) == Store.PRO_COINS,
		"EXAMPLECODE, any case, spaces around it: Pixel Polo+ and 10,000 coins")
	r.check(Store.pro and Store.owns(Store.PRO_ID) and Store.pro_coins and Store.vault == 10000 + Store.PRO_COINS
		and int(out.reward) == Store.vault, "both at once, with the coins a Pixel Polo+ purchase gives: %d" % Store.vault)
	for _tap in 10:
		Store.redeem_code(CODE)
	r.check(Store.redeem_code(CODE).status == "redeemed" and Store.vault == 10200, "repeated redemptions never pay twice")
	_reopen()
	r.check(Store.pro and Store.pro_code and Store.vault == 10200 and Store.redeemed_codes == [CODE]
		and Store.redeem_code(CODE).status == "redeemed", "coins, Pixel Polo+ and the used code survive closing the game")

func _config() -> void:
	_fresh()
	var a := Store.redeem_code("CoinsOnly", CODES)
	r.check(a.status == "ok" and Store.vault == 500 and not Store.pro, "a coins code")
	var b := Store.redeem_code("pointsonly", CODES)
	r.check(b.status == "ok" and int(b.points) == 75 and Store.vault == 575, "a Polo Points code")
	var c := Store.redeem_code("plusonly", CODES)
	r.check(c.status == "ok" and Store.pro and Store.vault == 775 and Store.redeem_code("PLUSONLY", CODES).status == "redeemed",
		"a Pixel Polo+ code, once")
	var d := Store.redeem_code("combo", CODES)
	r.check(d.status == "ok" and not d.new_plus and int(d.bonus) == 0 and Store.vault == 895, "rewards combine; Pixel Polo+'s own coins are paid once only")
	r.check(Store.redeem_code("OFF", CODES).status == "invalid" and Store.redeem_code("NOTHING", CODES).status == "invalid", "inactive and empty codes are invalid")
	r.check(Store.redeem_code("OLD", CODES).status == "expired" and Store.redeem_code("BADDATE", CODES).status == "expired" and Store.vault == 895, "expired codes pay nothing")
	r.check(Store.redeem_code("LATER", CODES).status == "ok", "a code before its date works")
	var day := {"X": {"coins": 1, "expires": "2027-06-30"}}
	var end := int(Time.get_unix_time_from_datetime_string("2027-06-30T23:59:59"))
	r.check(PromoCodes.lookup("x", end, day).status == "ok" and PromoCodes.lookup("x", end + 1, day).status == "expired", "it works through the whole of its last day")
	for k in PromoCodes.CODES:
		r.check(k == PromoCodes.normalize(k), "%s can be typed" % k)
	r.check(RedeemShow.lines(d) == [["plus", "PIXEL POLO+ ALREADY ACTIVE"], ["coin", "+100 COINS"], ["coin", "+20 POLO POINTS"]], "the popup lists each reward")

func _owner_and_store() -> void:
	_fresh()
	Store._grant(Store.PRO_ID, "purchase", "real-txn")
	r.check(Store.vault == 200, "a paying owner")
	var out := Store.redeem_code(CODE)
	r.check(out.status == "ok" and not out.new_plus and Store.pro and Store.vault == 10200, "an owner still gets the 10,000, and no second bonus")
	Store._on_revoked(Store.PRO_ID)
	r.check(Store.pro, "a refunded purchase doesn't take the code's Pixel Polo+ away")
	Store.reset_all()
	r.check(not Store.pro and Store.vault == 0 and Store.redeem_code(CODE).status == "redeemed", "RESET EVERYTHING: gone, and the code stays used")
	_reopen()
	Store.restore()
	r.check(Store.pro and Store.vault == 0, "RESTORE PURCHASES brings the code's Pixel Polo+ back, without coins")
	_reopen()
	r.check(Store.pro, "...for good")
	_fresh()
	Store.restore()
	r.check(not Store.pro, "RESTORE PURCHASES gives nothing to someone who never had it")

func _failed_save() -> void:
	_fresh()
	var path := Store.SAVE_PATH
	Store.SAVE_PATH = Game.data_dir + "no_such_folder/store.cfg"
	var out := Store.redeem_code(CODE)
	r.check(out.status == "save_failed" and not Store.pro and not Store.pro_code and not Store.pro_coins and Store.vault == 0
		and Store.redeemed_codes.is_empty() and Store.receipts.is_empty(), "a save that fails gives nothing and doesn't use the code up")
	Store.SAVE_PATH = path
	r.check(Store.redeem_code(CODE).status == "ok" and Store.vault == 10200, "...so trying again works")

func _old_save() -> void:
	_fresh()
	var old := ConfigFile.new()
	old.set_value("s", "vault", 42)
	old.set_value("s", "econ_v", EconomyMigration.VERSION)
	SafeFile.save_config(old, Store.SAVE_PATH)
	_reopen()
	r.check(Store.vault == 42 and Store.redeemed_codes.is_empty() and not Store.pro, "a save from before redeem codes loads as it was")

func _frames(n: int = 3) -> void:
	for _i in n:
		await r.get_tree().process_frame

func _find(name: String) -> Node:
	return Game.current_screen.find_child(name, true, false)

func _popups() -> Array:
	return Game.overlay.get_children().filter(func(n): return n is RedeemShow and not n.is_queued_for_deletion())

func _shop() -> void:
	Store.reset_for_tests()
	Game.career = Career.new_game("HURST", "A", "B", 77)
	var start := Wallet.yellow(Game.career)
	r.check(DevRecruits.numbers_locked(), "without Pixel Polo+ the cap numbers are locked")
	Game.goto("store")
	await _frames()
	var input := _find("CodeInput") as LineEdit
	var button := _find("RedeemButton") as Button
	r.check(input.custom_minimum_size.y >= 28 and button.custom_minimum_size.y >= 28 and input.virtual_keyboard_enabled,
		"the shop shows a touch-sized code field and redeem button")
	button.pressed.emit()
	r.check((_find("RedeemStatus") as Label).text == "Please enter a redeem code.", "empty input's message")
	input.text = "BADCODE"
	button.pressed.emit()
	r.check((_find("RedeemStatus") as Label).text == "Invalid redeem code." and _popups().is_empty(), "an invalid code's message")
	r.check(_find("BuyPro") != null, "Pixel Polo+ is for sale")
	input.text = " derekthegoat "
	input.text_submitted.emit(input.text)
	for _tap in 5:
		button.pressed.emit()   # (rapid presses on the button that was there)
	r.check(Wallet.yellow(Game.career) == start + 10200 and _popups().size() == 1, "Return redeems; rapid presses pay once, one popup")
	await _frames()
	var show: RedeemShow = _popups()[0]
	var texts := show.find_children("*", "Label", true, false).map(func(l): return l.text)
	r.check("CODE REDEEMED!" in texts and "PIXEL POLO+ UNLOCKED" in texts and "+10,000 COINS" in texts, "the popup: %s" % str(texts))
	r.check(_find("BuyPro") == null and _find("ProCard") != null, "the shop shows Pixel Polo+ active at once")
	var chip := _find("YellowChip") as Button
	r.check(chip.text == CreditCoin.text(start + 10200), "the balance on screen is the new one at once: %s" % chip.text)
	r.check(not DevRecruits.numbers_locked(), "cap numbers unlocked")
	(show.find_child("RedeemContinue", true, false) as Button).pressed.emit()
	await _frames()
	r.check(_popups().is_empty(), "CONTINUE closes it")
	(_find("CodeInput") as LineEdit).text = CODE
	(_find("RedeemButton") as Button).pressed.emit()
	r.check((_find("RedeemStatus") as Label).text == "You have already redeemed this code." and Wallet.yellow(Game.career) == start + 10200,
		"a used code's message, and no coins")
	Game.goto("hub")
	await _frames()
	r.check(Game.current_name == "hub" and Store.pro, "the home screen comes up with Pixel Polo+")
	Game.goto("player", {"id": Game.career.team().roster[0].id})
	await _frames()
	var eb := _find("EditPlayer") as Button
	r.check(eb != null and eb.tooltip_text == "EDIT PLAYER", "player name and number customization is open")

func shot(runner, path: String) -> void:
	r = runner
	Store.reset_for_tests()
	Game.career = Career.new_game("HURST", "A", "B", 77)
	Game.goto("store")
	await _frames()
	var base := path.get_basename()
	for st in [["EXAMPLECODE", "_popup"], ["EXAMPLECODE", "_used"]]:
		Game.current_screen._scroll_to_code()
		await _frames()
		Game.current_screen._code_edit.text = st[0]
		PointsReward.force_motion = true
		Game.current_screen._redeem()
		await runner.get_tree().create_timer(1.1).timeout
		runner.get_viewport().get_texture().get_image().save_png(base + st[1] + ".png")
		await runner.get_tree().create_timer(2.0).timeout
		for p in _popups():
			p.close()
		await _frames()
		runner.get_viewport().get_texture().get_image().save_png(base + st[1] + "_after.png")
	PointsReward.force_motion = false
