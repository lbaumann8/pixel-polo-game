extends GutTest
## MatchState: score, clock, quarters and the winner (src/core/match_state.gd).

var ms: MatchState

func before_each() -> void:
	ms = MatchState.new()


func test_new_match_is_scoreless_first_quarter_full_clock() -> void:
	assert_eq(ms.score, [0, 0])
	assert_eq(ms.quarter, 1)
	assert_eq(ms.clock, MatchState.QUARTER_MIN * 60.0)
	assert_true(ms.tied())
	assert_eq(ms.winner(), -1, "level score: no winner yet")


func test_goals_change_score_and_winner() -> void:
	ms.add_goal(0, null)
	ms.add_goal(0, null)
	ms.add_goal(1, null)
	assert_eq(ms.score, [2, 1])
	assert_false(ms.tied())
	assert_eq(ms.winner(), 0)
	assert_eq(ms.scorers[0].get("?", 0), 2, "unattributed goals are tallied under '?'")


func test_shootout_breaks_a_tie_without_changing_the_score() -> void:
	ms.add_goal(0, null)
	ms.add_goal(1, null)
	ms.in_shootout = true
	ms.shootout = [3, 4]
	assert_eq(ms.score, [1, 1])
	assert_eq(ms.winner(), 1)


func test_clock_runs_faster_than_real_time_and_never_goes_negative() -> void:
	var start := ms.clock
	ms.run(10.0)
	assert_almost_eq(ms.clock, start - 10.0 * MatchState.CLOCK_SPEED, 0.001)
	ms.tick(10_000.0)
	assert_eq(ms.clock, 0.0)
	assert_true(ms.quarter_over())


func test_transition_takes_turnover_time_but_not_past_zero() -> void:
	assert_eq(ms.transition(), MatchState.TURNOVER_TIME)
	ms.clock = 4.0
	assert_eq(ms.transition(), 4.0, "only what's left on the clock")
	assert_eq(ms.clock, 0.0)


func test_quarters_advance_and_reset_the_clock() -> void:
	for q in range(1, MatchState.QUARTERS):
		ms.tick(9999.0)
		ms.next_quarter()
		assert_eq(ms.quarter, q + 1)
		assert_eq(ms.clock, ms.quarter_len)
	assert_true(ms.is_last_quarter())


func test_clock_text_rounds_up_partial_seconds() -> void:
	ms.clock = 61.2
	assert_eq(ms.clock_text(), "1:02")
	ms.clock = 0.0
	assert_eq(ms.clock_text(), "0:00")


func test_quarter_length_settings_are_validated() -> void:
	assert_eq(MatchState.valid_quarter_min(4), 4)
	assert_eq(MatchState.valid_quarter_min(9), int(MatchState.QUARTER_MIN), "out of range falls back to 2")
	assert_eq(MatchState.valid_quarter_min("junk"), int(MatchState.QUARTER_MIN))
	assert_eq(MatchState.next_quarter_min(5), 2, "the button cycles 2 -> 3 -> 4 -> 5 -> 2")


func test_once_counts_an_event_a_single_time() -> void:
	assert_true(ms.once("play7:goal"))
	assert_false(ms.once("play7:goal"), "a replayed frame must not double count")
