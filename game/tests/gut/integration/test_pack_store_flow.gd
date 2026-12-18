extends GutTest
## RECRUIT PACKS through the real screens: the Polo Points Shop's RECRUIT PACKS tab (PackShop), BUY,
## the opening screen (pack_open: PackOpening on the career), SKIP to the summary, and each summary
## button's way out. Screens are built under a stand-in screen root, saves are off (Game.test_mode)
## and Reduce motion is on, so it is quick; the files themselves are test_recruit_packs_disk's job.

var root: Control
var layer: CanvasLayer
var _rm = null

func before_all() -> void:
	if not Game.test_sandboxed:
		Game._enter_test_sandbox()
	Store.SAVE_PATH = Game.data_dir + "store.cfg"

func before_each() -> void:
	Store.reset_for_tests()
	Game.sandbox_vault = null
	Game.test_mode = true
	_rm = Game.settings.get("reduce_motion", false)
	Game.settings["reduce_motion"] = true   # (Game.goto clears motion_override; the setting stays)
	root = Control.new()
	root.size = Vector2(480, 270)
	add_child(root)
	Game.screen_root = root
	layer = CanvasLayer.new()
	add_child(layer)
	Game.overlay = layer
	Game.current_screen = null
	Game.current_name = "hub"
	Game.history.clear()
	Game.career = Career.new_game("CULA", "A", "B", 64)
	Game.career.queue.clear()
	Game.career.credits = 300

func after_each() -> void:
	Game.current_screen = null
	Game.current_name = ""
	Game.history.clear()
	Game.career = null
	Game.settings["reduce_motion"] = _rm
	root.queue_free()
	layer.queue_free()
	Game.overlay = null
	Game.screen_root = null
	Store.reset_for_tests()

func _frames(n: int = 3) -> void:
	for i in n:
		await get_tree().process_frame

func _shop() -> PackShop:
	return Game.current_screen.find_child("PackShop", true, false) as PackShop

func _goto_packs(pick: String = "") -> PackShop:
	Game.goto("store", {"tab": "PACKS", "pack": pick})
	await _frames()
	return _shop()

func test_tab_shows_the_three_packs_with_odds() -> void:
	var shop: PackShop = await _goto_packs()
	assert_not_null(shop, "the RECRUIT PACKS tab shows the pack shop")
	if shop == null:
		return
	for pk in PackData.PACKS:
		assert_true(shop.views.has(String(pk.id)), "pack on the shelf: " + String(pk.id))
	assert_not_null(Game.current_screen.find_child("Tab_POINTS", true, false), "a tab back to the Polo Points shop")
	assert_false(shop.buy_btn.disabled, "300 coins buys the default pack")

func test_points_tab_is_the_old_shop() -> void:
	Game.goto("store", {"tab": "POINTS"})
	await _frames()
	assert_null(_shop(), "no pack shop on the POLO POINTS tab")
	assert_not_null(Game.current_screen.find_child("CoinPacks", true, false), "the coin packs are still there")

func test_no_career_has_no_tabs() -> void:
	Game.career = null
	Game.goto("store", {"tab": "PACKS"})
	await _frames()
	assert_null(Game.current_screen.find_child("Tabs", true, false), "no tabs from the title screen")
	assert_null(_shop(), "and no packs")

func test_buy_open_skip_and_back_to_the_store() -> void:
	var c := Game.career
	var shop: PackShop = await _goto_packs("rookie")
	assert_eq(shop.chosen, "rookie")
	var before := c.wallet()
	var inc := c.incoming.size()
	shop._buy(RecruitPacks.new_request())
	await _frames()
	assert_eq(c.wallet(), before - int(PackData.pack("rookie").price), "the price is paid once")
	assert_eq(c.incoming.size(), inc + 1, "one recruit signed before the opening shows")
	assert_eq(Game.current_name, "pack_open", "the opening screen")
	var op := Game.current_screen.find_child("Opening", true, false) as PackOpening
	assert_not_null(op, "the opening is playing")
	if op == null:
		return
	var o: Dictionary = c.pack_opens.back()
	assert_false(bool(o.done), "not finished before the summary")
	Game.current_screen.on_back()   # Back before the summary: SKIP
	await _frames(5)
	assert_eq(op.stage, "summary", "Back skipped to the summary")
	assert_true(bool(o.done), "finished at the summary")
	assert_true(RecruitPacks.pending(c).is_empty(), "nothing left unopened")
	op.action.emit("again")
	await _frames()
	assert_eq(Game.current_name, "store", "OPEN ANOTHER: back in the shop")
	assert_eq(_shop().chosen, "rookie", "on the same pack")
	assert_false("pack_open" in Game.history, "the opening isn't in the history")
	assert_eq(Game.history.back(), "hub", "Back from the shop is the hub")

func test_view_recruits_goes_to_incoming() -> void:
	var c := Game.career
	var shop: PackShop = await _goto_packs("pro")
	shop._buy(RecruitPacks.new_request())
	await _frames()
	var op := Game.current_screen.find_child("Opening", true, false) as PackOpening
	op._skip()
	await _frames(5)
	op.action.emit("view")
	await _frames()
	assert_eq(Game.current_name, "recruiting", "VIEW RECRUITS: the recruiting screen")
	assert_false("pack_open" in Game.history, "the opening isn't in the history")
	var packed := c.incoming.filter(func(r): return String(r.get("pack", "")) == "pro")
	assert_eq(packed.size(), int(PackData.pack("pro").count), "the pro pack's recruits are in INCOMING")

func test_a_pack_left_unopened_shows_in_the_shop() -> void:
	var c := Game.career
	var out := RecruitPacks.buy(c, "rookie", RecruitPacks.new_request())
	assert_true(bool(out.ok))
	await _goto_packs()
	var strip := Game.current_screen.find_child("Pending", true, false)
	assert_not_null(strip, "UNOPENED pack strip")
	var b := Game.current_screen.find_child("OpenPending", true, false) as Button
	b.pressed.emit()
	await _frames()
	assert_eq(Game.current_name, "pack_open")
	var op := Game.current_screen.find_child("Opening", true, false) as PackOpening
	assert_eq(op.opening.get("id"), out.open.id, "the unopened pack opens")

func test_cannot_buy_without_the_coins() -> void:
	Game.career.credits = 0
	var shop: PackShop = await _goto_packs("elite")
	assert_true(shop.buy_btn.disabled, "BUY disabled")
	assert_not_null(shop.find_child("Why", true, false), "and it says why")
	var n := Game.career.incoming.size()
	shop._buy(RecruitPacks.new_request())
	assert_eq(Game.career.incoming.size(), n, "no recruit without the coins")
	assert_eq(Game.career.wallet(), 0, "never below zero")

func test_double_press_buys_once() -> void:
	var c := Game.career
	var shop: PackShop = await _goto_packs("rookie")
	var before := c.wallet()
	var req := RecruitPacks.new_request()
	shop._buy(req)
	shop._buy(req)
	await _frames()
	assert_eq(c.wallet(), before - int(PackData.pack("rookie").price), "paid once")
	assert_eq(c.pack_opens.size(), 1, "one opening")

func test_a_double_click_on_buy_does_not_confirm() -> void:
	var c := Game.career
	var shop: PackShop = await _goto_packs("rookie")
	var before := c.wallet()
	shop._ask()
	var ok: Button = null
	for b in layer.find_children("*", "Button", true, false):
		if String((b as Button).text).begins_with("BUY AND OPEN"):
			ok = b
	assert_not_null(ok, "the confirm dialog")
	if ok == null:
		return
	assert_true(ok.disabled, "BUY AND OPEN is asleep as the dialog opens")
	await get_tree().create_timer(0.45).timeout
	assert_false(ok.disabled, "and wakes a moment later")
	assert_eq(c.wallet(), before, "nothing bought until it's pressed")
	ok.pressed.emit()
	await _frames()
	assert_eq(c.wallet(), before - int(PackData.pack("rookie").price), "pressed: bought")
	assert_eq(Game.current_name, "pack_open")
