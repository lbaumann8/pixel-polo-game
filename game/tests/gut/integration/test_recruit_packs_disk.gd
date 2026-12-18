extends GutTest
## RECRUIT PACKS on disk: a purchase saved and loaded back, an opening interrupted by closing the
## game, and a purchase whose save never happened (the shared coins come back). Writes real files,
## so it first switches the game into its own test sandbox (Game._enter_test_sandbox: a temp
## folder; from then on any write into the player's save folder is refused), and skips (pending)
## if that didn't happen.

const SLOT := 5

func before_all() -> void:
	if not Game.test_sandboxed:
		Game._enter_test_sandbox()
	Store.SAVE_PATH = Game.data_dir + "store.cfg"   # (Store took its path at start-up: the sandbox's now)

func _sandboxed() -> bool:
	if not Game.test_sandboxed:
		pending("the test sandbox could not be entered")
		return false
	return true

func before_each() -> void:
	if not Game.test_sandboxed:
		return
	Store.reset_for_tests()
	Game.sandbox_vault = null
	Game.test_mode = false   # (real saves, but into the sandbox's own folder: Game.save_dir)
	Game.slot = SLOT
	Game.career = Career.new_game("CULA", "A", "B", 64)
	Game.career.queue.clear()
	Game.career.credits = 300

func after_each() -> void:
	if not Game.test_sandboxed:
		return
	Game.career = null
	Game.test_mode = true
	Store.reset_for_tests()

func test_save_dir_is_the_sandbox() -> void:
	if not _sandboxed():
		return
	assert_false(ProjectSettings.globalize_path(Game.save_dir).begins_with(Game.real_user_dir + "/"), "never the player's folder")

func test_a_purchase_is_on_disk_before_it_is_shown() -> void:
	if not _sandboxed():
		return
	var c := Game.career
	var out := RecruitPacks.purchase(c, "elite", "disk-1")
	assert_true(out.ok and out.saved, "bought and saved: %s" % out.why)
	var names := (out.open.cards as Array).map(func(cd): return String(cd.p.last))
	# the game closes now, mid-animation: nothing in memory survives
	Game.career = null
	assert_true(Game.load_career(SLOT))
	var back := Game.career
	assert_eq(back.credits, 300 - int(PackData.pack("elite").price), "charged exactly once")
	var p := RecruitPacks.pending(back)
	assert_false(p.is_empty(), "the opening is offered again")
	assert_eq(RecruitPacks.open_players(p).map(func(pl): return pl.last), names, "with the same recruits")
	assert_eq(back.incoming.filter(func(r): return r.get("pack", "") == "elite").size(), 3, "already signed")
	# finishing it is saved too, and nothing is granted twice
	RecruitPacks.finish(back, String(p.id))
	assert_true(Game.save_career())
	Game.career = null
	assert_true(Game.load_career(SLOT))
	assert_true(RecruitPacks.pending(Game.career).is_empty())
	assert_eq(Game.career.incoming.filter(func(r): return r.has("pack")).size(), 3)

func test_shared_coins_spent_on_a_pack_that_never_saved_come_back() -> void:
	if not _sandboxed():
		return
	var c := Game.career
	c.credits = 0
	Store.bank.credit(100, "disk-store-1")
	assert_true(Game.save_career())   # the save before the purchase
	var out := RecruitPacks.buy(c, "rookie", "disk-2")   # bought, then the game stops: no save
	assert_true(out.ok)
	assert_eq(Store.bank.balance, 100 - int(PackData.pack("rookie").price))
	Game.career = null
	assert_true(Game.load_career(SLOT))
	assert_eq(Store.bank.balance, 100, "every shared coin back")
	assert_true(Game.career.pack_opens.is_empty(), "and no recruits: neither one without the other")

func test_a_saved_purchase_commits_the_shared_coins() -> void:
	if not _sandboxed():
		return
	var c := Game.career
	c.credits = 0
	Store.bank.credit(100, "disk-store-2")
	var out := RecruitPacks.purchase(c, "rookie", "disk-3")
	assert_true(out.ok and out.saved)
	assert_eq(Store.bank.open.size(), 0, "final once the save is on disk")
	Game.career = null
	assert_true(Game.load_career(SLOT))
	assert_eq(Store.bank.balance, 100 - int(PackData.pack("rookie").price), "no refund of a saved purchase")
	assert_eq(Game.career.pack_opens.size(), 1)

func test_zz_nothing_tried_to_write_the_players_saves() -> void:
	if not _sandboxed():
		return
	assert_eq(Game.blocked_writes, [], "no write into the player's save folder was even attempted")
