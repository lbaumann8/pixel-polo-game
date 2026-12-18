extends GutTest
## CoinVault: the shared Yellow Coin wallet (src/core/coin_vault.gd). Pure object: never touches Store.bank.

var v: CoinVault

func before_each() -> void:
	v = CoinVault.new()


func test_credit_is_idempotent_per_transaction() -> void:
	assert_true(v.credit(100, "txn-1"))
	assert_false(v.credit(100, "txn-1"), "the same store transaction can't be credited twice")
	assert_eq(v.balance, 100)
	assert_eq(v.sources.get("purchased"), 100)


func test_non_positive_credit_is_rejected() -> void:
	assert_false(v.credit(0, "a"))
	assert_false(v.credit(-5, "b"))
	assert_eq(v.balance, 0)


func test_debit_needs_enough_coins_and_never_goes_negative() -> void:
	v.credit(50, "t")
	assert_eq(v.debit(60, "career-a", "PACK"), "", "not enough: nothing taken")
	assert_eq(v.balance, 50)
	var id := v.debit(20, "career-a", "PACK")
	assert_ne(id, "")
	assert_eq(v.balance, 30)


func test_unsaved_debits_are_refunded_on_reconcile() -> void:
	v.credit(100, "t")
	v.debit(30, "career-a", "PACK")
	v.debit(10, "career-b", "PACK")
	assert_eq(v.reconcile("career-a"), 30)
	assert_eq(v.balance, 90, "100 - 30 - 10 + 30 refunded")
	assert_eq(v.open.size(), 1, "career-b's debit is still open")


func test_committed_debits_are_final() -> void:
	v.credit(100, "t")
	v.debit(30, "career-a", "PACK")
	assert_eq(v.commit("career-a"), 1)
	assert_eq(v.reconcile("career-a"), 0)
	assert_eq(v.balance, 70)


func test_save_round_trip_preserves_wallet() -> void:
	v.credit(80, "t1")
	v.debit(25, "career-a", "PACK")
	var back := CoinVault.from_dict(v.to_dict())
	assert_eq(back.balance, 55)
	assert_true(back.seen("t1"))
	assert_eq(back.open.size(), 1)


func test_corrupt_save_clamps_balance_and_drops_bad_debits() -> void:
	var back := CoinVault.from_dict({"balance": -40, "open": [{"n": 0}, "junk", {"id": "x", "n": 5, "uid": "c"}]})
	assert_eq(back.balance, 0)
	assert_eq(back.open.size(), 1)
