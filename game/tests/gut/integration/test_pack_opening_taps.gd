extends GutTest
## THE PACK OPENING's taps (src/ui/packs/pack_opening.gd), driven for real (Reduce motion, so it's
## quick): every tap shows the next recorded result in order, fast tapping never skips or repeats
## one, SKIP and REVEAL ALL show exactly the recorded ratings, and a resumed opening starts at the
## tap it stopped on. Nothing is saved (a sandbox career).

var op: PackOpening
var career: Career
var log_taps: Array = []
var log_shown: Array = []

func before_each() -> void:
	Game.motion_override = true
	log_taps = []
	log_shown = []

func after_each() -> void:
	if is_instance_valid(op):
		op.queue_free()
	Game.motion_override = false

func _open(steps_codes: Array, taps: Array = []) -> void:
	career = PackShot.demo_career(9)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var cards: Array = []
	for code in steps_codes:
		var st: Array = []
		for ch in String(code):
			st.append(ch == "1")
		var p := RecruitPacks.make_recruit(rng, RecruitPacks.final_stars(st), {})
		cards.append({"pid": 0, "stars": RecruitPacks.final_stars(st), "steps": st, "p": p.to_dict()})
	var o := {"id": "t", "pack": "pro", "cards": cards, "taps": taps if not taps.is_empty() else cards.map(func(_x): return 0),
		"shown": cards.map(func(_x): return false), "done": false}
	op = PackOpening.new()
	add_child_autofree(op)
	op.tapped.connect(func(i): log_taps.append([i, int(op.taps[i]), RecruitPacks.stars_after(op.steps[i], int(op.taps[i]))]))
	op.shown.connect(func(i): log_shown.append([i, op.cards[i].stars]))
	op.start(career, o)

func _until(stages: Array, limit: float = 8.0) -> void:
	var t := 0.0
	while not op.stage in stages and t < limit:
		await wait_frames(1)
		t += get_process_delta_time()

func _open_pack() -> void:
	await _until(["open"])
	op._tear(false)
	await _until(["focus"])

func test_fast_tapping_shows_every_result_once_in_order() -> void:
	_open(["1011", "0101"])
	await _open_pack()
	var guard := 0
	while op.stage != "summary" and guard < 600:
		guard += 1
		for k in 10:
			op._press()   # ten presses a frame, through every animation and card change
		await wait_frames(1)
	assert_eq(op.stage, "summary")
	assert_eq(log_taps, [[0, 1, 2], [0, 2, 2], [0, 3, 3], [0, 4, 4], [1, 1, 1], [1, 2, 2], [1, 3, 2], [1, 4, 3]],
		"four taps a card, each the next recorded result")
	assert_eq(log_shown, [[0, 4], [1, 3]], "each card turns once, at its recorded rating")

func test_five_stars_ends_the_taps_early() -> void:
	_open(["1111"])
	await _open_pack()
	var guard := 0
	while op.stage != "summary" and guard < 900:
		guard += 1
		op._press()
		await wait_frames(1)
	assert_eq(log_taps.size(), 4)
	assert_eq(log_shown, [[0, 5]])

func test_skip_and_reveal_all_show_the_recorded_ratings() -> void:
	_open(["0000", "1100", "1110"])
	await _open_pack()
	op._press()
	op._skip()
	await _until(["summary"])
	assert_eq(op.cards.map(func(cd): return cd.stars), [1, 3, 4])
	assert_eq(log_shown.map(func(x): return x[0]), [0, 1, 2])
	assert_eq(op.taps, [4, 4, 4], "every tap counted as shown")
	op.queue_free()
	log_shown = []
	_open(["0000", "1100", "1110"])
	await _open_pack()
	op._reveal_all()
	await _until(["summary"], 20.0)
	assert_eq(log_shown, [[0, 1], [1, 3], [2, 4]])

func test_a_resumed_opening_starts_at_its_tap() -> void:
	_open(["1101", "0001"], [2, 0])
	await _open_pack()
	assert_eq(op.cards[0].stars, 3, "two taps already shown: three stars")
	assert_eq(op.hud.taps_left, 2)
	op._press()
	await _until(["focus", "reveal"])
	assert_eq(log_taps[0], [0, 3, 3], "the third recorded result next")

func test_one_click_is_one_tap() -> void:
	# the project emulates touch from the mouse: one click arrives as a ScreenTouch AND a MouseButton
	# (and a phone's touch as both too); together they're a single tap
	_open(["1111"])
	await _open_pack()
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = op.size / 2.0
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = op.size / 2.0
	op._gui_input(touch)
	op._gui_input(click)
	op._card_input(touch, 0)
	await _until(["focus", "reveal"])
	await wait_frames(2)
	assert_eq(log_taps.size(), 1, "one click, one tap")
	assert_eq(op.hud.taps_left, 3)
