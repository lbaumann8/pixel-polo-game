extends RefCounted
## The home screen's top right (hub.gd): [POLO +] [balance] [SHOP], no season or week; the
## schedule's badge WEEK n/N; tapping the balance opens POLO POINTS (VAULT BALANCE, TOTAL POINTS
## EARNED: Wallet.earned_total, Career.pp_earned), SHOP opens the shop.
##   godot --headless --path game -- --test polo_points

var r

func _frames(n: int) -> void:
	for _i in n:
		await r.get_tree().process_frame

func _node(n: String) -> Node:
	return Game.current_screen.find_child(n, true, false) if Game.current_screen != null else null

func _popup() -> Node:
	return Game.overlay.find_child("PointsPopup", true, false)

func _amount(fig: String) -> String:
	var p := _popup()
	var f: Node = p.find_child(fig, true, false) if p != null else null
	var a: Label = f.find_child("Amount", true, false) if f != null else null
	return a.text if a != null else ""

func _clear_overlay() -> void:
	for ch in Game.overlay.get_children():
		ch.queue_free()

func run(runner) -> void:
	r = runner
	print("polo points")
	Store.reset_for_tests()
	_counter()
	await _screen()
	Store.reset_for_tests()

## The lifetime count: earned by playing only, never lowered, saved, and an older save rebuilt
## from what it can prove (never from its balance).
func _counter() -> void:
	var c := Career.new_game("WAGN", "Sam", "Rivera", 31)
	r.check(c.pp_earned == CreditRewards.SEASON_START and Wallet.earned_total(c) == c.pp_earned, "a new dynasty has earned its first season's +15 (%d)" % c.pp_earned)
	var e0 := Wallet.earned_total(c)
	var v0 := Wallet.yellow(c)
	# the example: 5,000 earned, 10,000 bought, 3,000 spent
	c.add_credits(5000, "TEST WIN")
	Store.bank.credit(10000, "test-pack", "TEST PACK", "purchased")
	Store.bank.credit(500, "test-pro", "PIXEL POLO +", "entitlement")
	r.check(Wallet.spend_yellow(c, 3000, "TEST SPEND").ok, "the spend goes through")
	r.check(Wallet.yellow(c) - v0 == 12500, "vault: earned + bought - spent (%d)" % (Wallet.yellow(c) - v0))
	r.check(Wallet.earned_total(c) - e0 == 5000, "earned: 5,000 (bought and Pixel Polo +'s grant left out, the spend not taken off) (%d)" % (Wallet.earned_total(c) - e0))
	# a spend from the shared points too: still nothing off
	Wallet.spend_yellow(c, Wallet.yellow(c) - 10, "TEST SPEND ALL BUT 10")
	r.check(Wallet.yellow(c) == 10 and Wallet.earned_total(c) - e0 == 5000, "spending nearly everything leaves the earned count alone")
	# free rewards in the shared vault count; the game's own season grant and coaching coins count
	Store.bank.credit(40, "test-learn", "LEARN WP REWARD", "tutorial")
	Store.bank.credit(15, "test-spin", "LUCKY SPIN", "ad_reward")
	c.add_credits(CreditRewards.SEASON_START, "NEW SEASON", false)
	r.check(Wallet.earned_total(c) - e0 == 5000 + 40 + 15 + CreditRewards.SEASON_START, "LEARN WP, the Lucky Spin and a season start count as earned")
	# never twice: a reward claimed again pays nothing and counts nothing
	var before := c.pp_earned
	CreditRewards.season_start(c)
	CreditRewards.season_start(c)
	r.check(c.pp_earned - before <= CreditRewards.SEASON_START, "a claimed reward counts once")
	# saved
	var d: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	r.check(d.has("pp_earned") and Career.from_dict(d).pp_earned == c.pp_earned, "the count is saved and loaded (%d)" % c.pp_earned)
	# an older save: no count, a big balance; rebuilt from its earned coins and season starts only
	d.erase("pp_earned")
	d.credits = 99999
	var starts := (d.cr_claims as Array).filter(func(x): return String(x).ends_with(":start")).size()
	var old := Career.from_dict(d)
	r.check(old.pp_earned == int(d.cv_earned) + starts * CreditRewards.SEASON_START, "an older save: its earned coins and season starts (%d)" % old.pp_earned)
	r.check(old.pp_earned < old.credits, "...never its balance")

## The home screen.
func _screen() -> void:
	Store.reset_for_tests()
	Store.pro = true   # (POLO + on the bar: the widest it gets)
	var c := Career.new_game("WAGN", "Sam", "Rivera", 31)
	c.queue.clear()
	c.add_credits(20442, "TEST")
	Game.career = c
	Game.goto("hub")
	await _frames(4)
	_clear_overlay()   # (a first career's tour, if it opened)
	await _frames(1)
	var scr = Game.current_screen
	# 1: the top right
	var shop: Button = _node("ShopButton")
	var plus: Control = _node("PoloPlus")
	# (the stock header, hidden on this screen, keeps a chip of its own: the bar's is the one)
	var bar: Control = shop.get_parent() if shop != null else null
	var chip: Button = bar.get_node_or_null("YellowChip") if bar != null else null
	r.check(chip != null and shop != null and plus != null and plus.get_parent() == bar, "1: POLO +, the balance and SHOP on the bar")
	if chip == null or shop == null or plus == null:
		return
	r.check(not (scr.header_right as Control).is_visible_in_tree(), "1: the stock header (its season and week chip) is hidden")
	var order: Array = bar.get_children().map(func(n): return n)
	r.check(order.find(plus) < order.find(chip) and order.find(chip) < order.find(shop) and order.find(shop) == order.size() - 1, "1: in that order, SHOP last")
	var texts := ""
	for l in bar.find_children("*", "Label", true, false):
		texts += (l as Label).text + " "
	for b in bar.find_children("*", "Button", true, false):
		texts += (b as Button).text + " "
	r.check(not texts.contains(c.season_years()) and not texts.contains(c.week_text()) and bar.find_children("*", "SeasonBox", true, false).is_empty(), "1: no season or week on the bar (%s)" % texts.strip_edges())
	var pr := (plus as Control).get_global_rect()
	var cr := chip.get_global_rect()
	var sr := shop.get_global_rect()
	r.check(pr.end.x <= cr.position.x and cr.end.x <= sr.position.x, "1: side by side, nothing overlapping")
	r.check(is_equal_approx(cr.position.y, sr.position.y) and is_equal_approx(cr.size.y, sr.size.y) and is_equal_approx(pr.size.y, sr.size.y), "1: one height, lined up")
	r.check(sr.end.x <= scr.get_viewport_rect().size.x - 3.0 and bar.get_combined_minimum_size().x <= bar.size.x + 0.5, "1: it all fits the page (%s of %s)" % [bar.get_combined_minimum_size().x, bar.size.x])
	var gear_r: Rect2 = (bar.get_child(0) as Control).get_global_rect()
	r.check(shop.icon != null and shop.text == "" and is_equal_approx(sr.size.x, gear_r.size.x), "3: the shop is its cart alone, the gear's size (no SHOP word)")
	# 2: the schedule's badge
	var total := Schedule.team_games(c.schedule, c.school).size()
	var badge: Control = _node("SeasonProgress")
	var bl: Label = badge.find_children("*", "Label", true, false)[0] if badge != null else null
	r.check(bl != null and bl.text == "WEEK 1/%d" % total, "2: SEASON SCHEDULE  WEEK 1/%d (%s)" % [total, bl.text if bl else "-"])
	r.check(bl != null and bl.get_minimum_size().x <= badge.size.x, "2: the badge holds its text")
	# 4-5: the balance opens POLO POINTS
	chip.pressed.emit()
	await _frames(2)
	r.check(Game.current_name == "hub" and _popup() != null, "4: the balance opens the POLO POINTS popup, not the shop")
	r.check(_amount("VaultBalance") == Loc.num(Wallet.yellow(c)) and chip.text == str(Wallet.yellow(c)), "4: VAULT BALANCE is the bar's number (%s / %s)" % [_amount("VaultBalance"), chip.text])
	r.check(_amount("PointsEarned") == Loc.num(Wallet.earned_total(c)), "4: TOTAL POINTS EARNED (%s)" % _amount("PointsEarned"))
	var pop: Control = _popup().find_child("Popup", true, false)
	r.check(pop != null and pop.size.x <= 200.0 and pop.size.y < scr.get_viewport_rect().size.y, "5: small (%s)" % str(pop.size if pop else Vector2.ZERO))
	r.check((_popup() as Control).mouse_filter == Control.MOUSE_FILTER_STOP, "5: taps stop at the popup")
	var btns: Array = _popup().find_children("*", "Button", true, false)
	r.check(btns.size() == 1 and String((btns[0] as Button).text) == "CLOSE", "5: just CLOSE: nothing to buy")
	chip.pressed.emit()
	await _frames(1)
	r.check(Game.overlay.find_children("PointsPopup", "", true, false).size() == 1, "5: one popup, never two")
	# CLOSE
	(btns[0] as Button).pressed.emit()
	await _frames(2)
	r.check(_popup() == null and Game.current_name == "hub", "5: CLOSE closes it")
	# Escape / a controller's back
	chip.pressed.emit()
	await _frames(2)
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	r.get_tree().root.push_input(ev)
	await _frames(2)
	r.check(_popup() == null and Game.current_name == "hub", "5: Escape / back closes it, the home screen stays")
	# the device's back: the popup first
	chip.pressed.emit()
	await _frames(2)
	scr.on_back()
	await _frames(2)
	r.check(_popup() == null and Game.current_name == "hub", "5: the device's back closes the popup first")
	# 3: SHOP
	shop.pressed.emit()
	await _frames(3)
	r.check(Game.current_name == "store", "3: SHOP opens the Polo Points Shop")
	Game.career = null

## The home screen's top bar and the POLO POINTS popup, as pictures.
##   godot --path game --resolution 1440x810 -- --test polo_points_png <dir>
static func shots(runner, out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	Store.reset_for_tests()
	Store.pro = true
	var c := Career.new_game("WAGN", "Sam", "Rivera", 31)
	c.queue.clear()
	c.add_credits(20442, "TEST")
	Game.career = c
	Game.settings.tour_seen = true
	Game.goto("hub")
	await runner.get_tree().create_timer(0.8).timeout
	for ch in Game.overlay.get_children():
		ch.queue_free()
	await runner.get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	runner.get_viewport().get_texture().get_image().save_png(out.path_join("pp_hub.png"))
	Game.current_screen.open_points()
	await runner.get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	runner.get_viewport().get_texture().get_image().save_png(out.path_join("pp_popup.png"))
	Game.career = null
	Store.reset_for_tests()
