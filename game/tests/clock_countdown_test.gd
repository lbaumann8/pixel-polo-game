extends RefCounted
## The clocks' final seconds out loud (ClockCountdown): the shot clock's and the game clock's
## countdown beeps and buzzers, their priorities, pausing, resets, SIM, and a real match driven
## end to end (every buzzer once, nothing in the breaks, nothing while paused, the rules untouched).
##   godot --headless --path game -- --test clock_countdown

const DT := 1.0 / 60.0

var r
var beeps_all := 0

func run(runner) -> void:
	r = runner
	print("clock countdown")
	Store.reset_for_tests()
	_shot_clock()
	_quarter_clock()
	_overlap()
	_pause_and_resume()
	_resets()
	_jumps_and_rate()
	_sim_policy()
	_visuals()
	_big_countdown()
	for sd in [23, 5, 77, 140]:
		await _match(sd)
	# (a match can have every quarter run out in a transition's 10 s jump, never live: across them all)
	r.check(beeps_all > 0, "the quarters' final seconds counted down out loud (%d beeps over the matches)" % beeps_all)
	Game.goto("title")
	await r.get_tree().process_frame

# ------------------------------------------------------------------ helpers
## Runs a clock down from `shot0` / `game0` (INF: no shot clock) at the match's pace, real 60 fps,
## for `secs` real seconds: the cues made, each with its real ms.
func _run(cd: ClockCountdown, play: Object, shot0: float, game0: float, secs: float, t0 := 0, fast := false) -> Array:
	var out := []
	var shot := shot0
	var game := game0
	var n := int(ceilf(secs / DT))
	for i in n:
		var g_before := game
		var step := DT * MatchState.CLOCK_SPEED
		game = maxf(0.0, game - step)
		if not is_inf(shot):
			shot = maxf(0.0, shot - step)
		var ms := t0 + int(roundf((i + 1) * DT * 1000.0))
		var c := cd.update(play, shot, game, game < g_before, ms, fast)
		if c != "":
			out.append([c, ms])
	return out

func _names(cues: Array) -> Array:
	return cues.map(func(c): return String(c[0]))

# ------------------------------------------------------------------ the shot clock
func _shot_clock() -> void:
	var cd := ClockCountdown.new()
	var p := RefCounted.new()
	var cues := _run(cd, p, 8.0, 100.0, 8.0)
	var B := ClockCountdown.SHOT_BEEP
	r.check(_names(cues) == [B, B, B, ClockCountdown.SHOT_BUZZER],
		"the shot clock: a beep at 3, 2, 1 and the buzzer at 0 (%s)" % str(_names(cues)))
	var gaps_ok := true
	for i in range(1, cues.size()):
		var gap := int(cues[i][1]) - int(cues[i - 1][1])
		gaps_ok = gaps_ok and absf(gap - 800.0) < 40.0   # (one clock second is 0.8 real s at CLOCK_SPEED)
	r.check(gaps_ok, "...one a displayed second, evenly spaced")
	r.check(ClockCountdown.cue_sound(B)[0] == "count_beep" and ClockCountdown.cue_sound(ClockCountdown.SHOT_BUZZER)[0] == "shot_buzzer",
		"...the countdown pip and the shot clock's buzzer")
	var more := _run(cd, p, 0.0, 100.0, 2.0)
	r.check(more.is_empty(), "the buzzer sounds once: a clock sitting at 0 never buzzes again")

# ------------------------------------------------------------------ the quarter
func _quarter_clock() -> void:
	var cd := ClockCountdown.new()
	var cues := _run(cd, RefCounted.new(), INF, 7.0, 8.0)
	var Q := ClockCountdown.QUARTER_BEEP
	r.check(_names(cues) == [Q, Q, Q, ClockCountdown.QUARTER_BUZZER],
		"the quarter: a beep at 3, 2, 1 and its own buzzer at 0 (%s)" % str(_names(cues)))
	r.check(ClockCountdown.cue_sound(ClockCountdown.QUARTER_BUZZER)[0] == "quarter_buzzer", "...the deeper quarter buzzer")
	for n in ClockCountdown.SOUNDS:
		r.check(n in Sfx.SFX_NAMES and ResourceLoader.exists(Sfx.AUDIO_DIR + n + ".wav"), "the sound %s is in the project" % n)
	var sb: AudioStream = load(Sfx.AUDIO_DIR + "shot_buzzer.wav")
	var qb: AudioStream = load(Sfx.AUDIO_DIR + "quarter_buzzer.wav")
	var bp: AudioStream = load(Sfx.AUDIO_DIR + "count_beep.wav")
	r.check_between(bp.get_length(), 0.1, 0.2, "the beep is short (0.1-0.2 s)")
	r.check_between(sb.get_length(), 0.5, 0.8, "the shot clock buzzer: 0.5-0.8 s")
	r.check_between(qb.get_length(), 1.0, 1.5, "the quarter buzzer: 1-1.5 s, longer than the shot clock's")

# ------------------------------------------------------------------ both at once
func _overlap() -> void:
	var Q := ClockCountdown.QUARTER_BEEP
	# the same moment: the quarter's countdown and buzzer only
	var cd := ClockCountdown.new()
	var cues := _run(cd, RefCounted.new(), 7.0, 7.0, 8.0)
	r.check(_names(cues) == [Q, Q, Q, ClockCountdown.QUARTER_BUZZER],
		"both clocks together: one beep a second, the quarter buzzer, no shot buzzer (%s)" % str(_names(cues)))
	# the quarter ends first: the shot clock never sounds
	cd = ClockCountdown.new()
	cues = _run(cd, RefCounted.new(), 7.5, 7.0, 8.0)
	r.check(not ClockCountdown.SHOT_BUZZER in _names(cues) and not ClockCountdown.SHOT_BEEP in _names(cues),
		"the quarter ends before the shot clock: no shot clock beeps, no shot clock buzzer (%s)" % str(_names(cues)))
	r.check(_names(cues).count(ClockCountdown.QUARTER_BUZZER) == 1, "...the quarter buzzer once")
	# offset by a fraction: still never two beeps in one second
	cd = ClockCountdown.new()
	cues = _run(cd, RefCounted.new(), 6.8, 7.1, 8.0)
	var beeps := cues.filter(func(c): return String(c[0]) in [Q, ClockCountdown.SHOT_BEEP])
	var spaced := true
	for i in range(1, beeps.size()):
		spaced = spaced and int(beeps[i][1]) - int(beeps[i - 1][1]) >= 500
	r.check(spaced and beeps.size() <= 3, "clocks a fraction apart: one beep a second at most (%d beeps)" % beeps.size())
	r.check(_names(cues).count(ClockCountdown.QUARTER_BUZZER) == 1 and _names(cues).count(ClockCountdown.SHOT_BUZZER) <= 1,
		"...each buzzer at most once")
	# the shot clock's own final three while the game clock has plenty left
	cd = ClockCountdown.new()
	cues = _run(cd, RefCounted.new(), 6.0, 9.0, 4.0)
	r.check(_names(cues).slice(0, 2) == [ClockCountdown.SHOT_BEEP, ClockCountdown.SHOT_BEEP],
		"the shot clock beeps while the game clock is above its final three")
	# a buzzer outranks a beep on the same frame
	cd = ClockCountdown.new()
	var p := RefCounted.new()
	cd.update(p, 0.5, 3.4, true, 0)
	r.check(cd.update(p, 0.0, 2.9, true, 1000) == ClockCountdown.SHOT_BUZZER, "a buzzer outranks a beep on the same frame")
	r.check(cd.update(p, 0.0, 2.0, true, 2000) == ClockCountdown.QUARTER_BEEP, "...and the quarter's countdown carries on")

# ------------------------------------------------------------------ pausing
func _pause_and_resume() -> void:
	var cd := ClockCountdown.new()
	var p := RefCounted.new()
	var before := _run(cd, p, 3.2, 100.0, 1.0)   # 3 and 2 heard (down to 1.95)
	r.check(_names(before).size() == 2, "before the pause: 3 and 2 (%s)" % str(_names(before)))
	# paused at 2: the screen calls neither update nor step; the clocks hold, and so does the 2
	var held := [cd.big_s, cd.big_left, cd.big_age]
	r.check(cd.big_s == 2, "paused at 2: the big 2 is up (%d)" % cd.big_s)
	r.check(cd.update(p, 1.95, 100.0, false, 60000) == "", "resuming: nothing replayed")
	r.check(cd.big_s == held[0] and absf(cd.big_left - float(held[1])) < 0.0001 and cd.big_age == held[2], "...the 2 exactly where it was")
	var after := _run(cd, p, 1.95, 100.0, 3.0, 60000)
	r.check(_names(after) == [ClockCountdown.SHOT_BEEP, ClockCountdown.SHOT_BUZZER],
		"...then 1 and the buzzer, nothing twice (%s)" % str(_names(after)))
	r.check(cd.shown == ["3", "2", "1", "BUZZER"], "...and on the pool: 3, 2, 1, BUZZER!, each once (%s)" % str(cd.shown))
	# a clock that steps down without running (a transition's jump) is silent
	cd = ClockCountdown.new()
	cd.update(p, INF, 12.0, true, 0)
	r.check(cd.update(p, INF, 2.0, false, 100) == "", "the transition's 10 s jump: no beep")
	r.check(cd.update(p, INF, 0.0, false, 200) == "", "...nor a buzzer (the clock didn't run out in play)")

# ------------------------------------------------------------------ resets
func _resets() -> void:
	var cd := ClockCountdown.new()
	var p := RefCounted.new()
	_run(cd, p, 5.5, 100.0, 1.0)
	r.check(cd.update(p, 20.0, 99.0, true, 5000) == "", "the shot clock topped up to 20 (a rebound): silent")
	var again := _run(cd, p, 20.0, 99.0, 17.0, 6000)
	r.check(_names(again).count(ClockCountdown.SHOT_BEEP) == 3 and _names(again)[-1] == ClockCountdown.SHOT_BUZZER,
		"...and the countdown runs again from 3: three beeps and the buzzer (%s)" % str(_names(again)))
	var q := RefCounted.new()
	r.check(cd.update(q, 20.0, 80.0, true, 40000) == "", "a new possession: armed silently")
	r.check(cd.update(q, 30.0, 80.0, true, 40100) == "", "...a fresh 30: silent")
	# the next quarter
	cd = ClockCountdown.new()
	_run(cd, p, INF, 2.0, 3.0)
	r.check(cd.update(p, INF, 120.0, false, 90000) == "", "a new quarter (0:00 to 2:00): silent")
	var q2 := _run(cd, p, INF, 6.0, 8.0, 100000)
	r.check(_names(q2).count(ClockCountdown.QUARTER_BUZZER) == 1 and _names(q2).count(ClockCountdown.QUARTER_BEEP) == 3,
		"...and the next quarter's countdown and buzzer come round again")

# ------------------------------------------------------------------ jumps and rate
func _jumps_and_rate() -> void:
	var cd := ClockCountdown.new()
	var p := RefCounted.new()
	cd.update(p, 6.2, 100.0, true, 0)
	r.check(cd.update(p, 2.4, 100.0, true, 1000) == ClockCountdown.SHOT_BEEP, "a long frame skipping 5 and 4 to 3: one beep, for the second it lands on")
	r.check(cd.update(p, 2.1, 100.0, true, 1100) == "", "...never the skipped ones after")
	r.check(cd.update(p, 1.9, 100.0, true, 1150) == "", "two beeps closer than MIN_GAP_MS: the second is dropped")
	r.check(cd.update(p, 0.0, 100.0, true, 1200) == ClockCountdown.SHOT_BUZZER, "...a buzzer never is")

# ------------------------------------------------------------------ SIM
func _sim_policy() -> void:
	var cd := ClockCountdown.new()
	var cues := _run(cd, RefCounted.new(), 7.0, 100.0, 7.0, 0, true)
	r.check(_names(cues) == [ClockCountdown.SHOT_BUZZER], "SIM: no beeps (they'd rattle at speed), the buzzer once (%s)" % str(_names(cues)))
	cd = ClockCountdown.new()
	cues = _run(cd, RefCounted.new(), INF, 7.0, 7.0, 0, true)
	r.check(_names(cues) == [ClockCountdown.QUARTER_BUZZER], "SIM: the quarter buzzer once")

# ------------------------------------------------------------------ the boards
func _visuals() -> void:
	var cd := ClockCountdown.new()
	var p := RefCounted.new()
	_run(cd, p, 0.3, 100.0, 0.5)
	var at := cd.shot_zero_ms
	r.check(cd.flash_age(false, at + 100) >= 0.0 and cd.flash_age(false, at + int(ClockCountdown.FLASH * 1000.0) + 50) < 0.0,
		"the shot clock's display flashes briefly once it runs out")
	r.check(cd.flash_age(true, at + 100) < 0.0, "...the game clock's doesn't")
	r.check(ClockCountdown.clock_col(30.0, UI.TEXT) == UI.TEXT and ClockCountdown.clock_col(4.5, UI.TEXT) == UI.TEXT, "the game clock above its final three: as ever")
	r.check(ClockCountdown.clock_col(2.999, UI.TEXT).is_equal_approx(Color.WHITE.lerp(ClockCountdown.CLOCK_HOT, 0.001 / ClockCountdown.PULSE)), "a new second in the final three pops in white...")
	r.check(ClockCountdown.clock_col(2.5, UI.TEXT).is_equal_approx(ClockCountdown.CLOCK_HOT), "...and settles to yellow")
	r.check(ClockCountdown.clock_col(0.0, UI.TEXT) == UI.TEXT, "0:00 once the flash is over: as ever")

# ------------------------------------------------------------------ the big countdown on the pool
## Runs like _run, also stepping real time as the screen does; checks every frame that the number
## up is the clock's own displayed second (no drift). Returns false on any mismatch.
func _run_big(cd: ClockCountdown, play: Object, shot0: float, game0: float, secs: float, fast := false) -> bool:
	var shot := shot0
	var game := game0
	var ok := true
	for i in int(ceilf(secs / DT)):
		var g_before := game
		var step := DT * MatchState.CLOCK_SPEED
		game = maxf(0.0, game - step)
		if not is_inf(shot):
			shot = maxf(0.0, shot - step)
		cd.update(play, shot, game, game < g_before, i * 17, fast)
		cd.step(DT)
		if cd.big_s > 0:
			var own := game if cd.big_kind == "quarter" else shot
			ok = ok and cd.big_s == ceili(own) and cd.big_left <= 1.0 and absf(cd.big_left - (own - float(cd.big_s - 1))) < 0.001
	return ok

func _big_countdown() -> void:
	var p := RefCounted.new()
	# 1. the shot clock
	var cd := ClockCountdown.new()
	r.check(_run_big(cd, p, 6.0, 100.0, 7.0), "the big number is always the shot clock's own displayed second")
	r.check(cd.shown == ["3", "2", "1", "BUZZER"] and cd.cues[-1] == ClockCountdown.SHOT_BUZZER, "the shot clock: 3, 2, 1, BUZZER! on the pool, each once (%s)" % str(cd.shown))
	# 2. the quarter
	cd = ClockCountdown.new()
	r.check(_run_big(cd, p, INF, 5.0, 5.0), "...the game clock's too")
	r.check(cd.shown == ["3", "2", "1", "BUZZER"] and cd.cues[-1] == ClockCountdown.QUARTER_BUZZER, "the quarter: 3, 2, 1, BUZZER! (%s)" % str(cd.shown))
	# 6. both at once: one countdown, one BUZZER!, the quarter's
	cd = ClockCountdown.new()
	_run_big(cd, p, 5.0, 5.0, 5.0)
	r.check(cd.shown == ["3", "2", "1", "BUZZER"] and cd.cues[-1] == ClockCountdown.QUARTER_BUZZER and cd.cues.count(ClockCountdown.SHOT_BUZZER) == 0,
		"both clocks at once: one countdown and the quarter's BUZZER! only (%s, %s)" % [str(cd.shown), str(cd.cues)])
	cd = ClockCountdown.new()
	_run_big(cd, p, 4.5, 3.6, 5.0)
	r.check(cd.shown == ["3", "2", "1", "BUZZER"] and cd.cues == [ClockCountdown.QUARTER_BEEP, ClockCountdown.QUARTER_BEEP, ClockCountdown.QUARTER_BEEP, ClockCountdown.QUARTER_BUZZER], "the quarter ending first: its countdown only (%s)" % str(cd.shown))
	# 3. the shot clock reset mid-countdown: the number goes at once, nothing more comes
	cd = ClockCountdown.new()
	_run_big(cd, p, 3.5, 100.0, 1.0)   # (down to 2.5: the 3 is up)
	r.check(cd.big_s == 3, "mid-countdown: the 3 is up (%d)" % cd.big_s)
	cd.update(p, 20.0, 99.0, true, 5000)
	r.check(cd.big_s == -1 and not cd.big_up(), "the shot clock reset to 20 (a rebound): the number is gone at once")
	r.check(cd.shown == ["3"], "...and nothing else slammed in (%s)" % str(cd.shown))
	# 5. a goal mid-countdown: a new possession, the number gone
	cd = ClockCountdown.new()
	_run_big(cd, p, 2.5, 100.0, 0.5)
	r.check(cd.big_s == 2, "the 2 is up")
	cd.update(RefCounted.new(), 30.0, 98.0, false, 9000)
	r.check(cd.big_s == -1, "a goal (the next possession): the number is gone")
	# 7. SIM: no numbers, BUZZER! once
	cd = ClockCountdown.new()
	_run_big(cd, p, 5.0, 100.0, 7.0, true)
	r.check(cd.shown == ["BUZZER"], "SIM: no numbers (a flicker at speed), BUZZER! once (%s)" % str(cd.shown))
	# the slam: from 1.5x down hard, a little bounce, settled at size
	r.check(is_equal_approx(ClockCountdown.slam(0.0, ClockCountdown.SLAM_FROM), 1.5), "a number starts at 150%")
	r.check(is_equal_approx(ClockCountdown.slam(ClockCountdown.SLAM_IN, 1.5), ClockCountdown.UNDER), "...hits just under size")
	var peak := 0.0
	for i in 40:
		peak = maxf(peak, ClockCountdown.slam(ClockCountdown.SLAM_IN + i * 0.0025, 1.5))
	r.check(peak > 1.0 and peak <= ClockCountdown.OVER + 0.001, "...bounces just over (%.3f)" % peak)
	r.check(ClockCountdown.slam(ClockCountdown.SLAM_SETTLE, 1.5) == 1.0 and ClockCountdown.SLAM_SETTLE < 0.2, "...and settles at 100%, fast")
	# the impact's jolt: once per number, BUZZER!'s bigger
	cd = ClockCountdown.new()
	cd.update(p, 3.05, 100.0, true, 0)
	cd.update(p, 2.98, 100.0, true, 1000)
	var jolts := []
	for i in 30:
		var j := cd.step(DT)
		if j > 0.0:
			jolts.append(j)
	r.check(jolts == [ClockCountdown.JOLT], "a number's impact jolts the pool once (%s)" % str(jolts))
	cd.update(p, 0.0, 100.0, true, 3000)
	jolts = []
	var up_at := -1.0
	for i in 90:
		var j := cd.step(DT)
		if j > 0.0:
			jolts.append(j)
		if cd.buzzer_up():
			up_at = (i + 1) * DT
	r.check(jolts == [ClockCountdown.BUZZ_JOLT] and ClockCountdown.BUZZ_JOLT > ClockCountdown.JOLT, "BUZZER!'s impact: once, harder (%s)" % str(jolts))
	r.check(up_at > ClockCountdown.SLAM_SETTLE + 0.7 and up_at < 1.2, "BUZZER! holds ~0.7 s after landing, then it's gone (%.2f s)" % up_at)
	# each number fades out before the next lands
	r.check(clampf(0.001 / ClockCountdown.FADE, 0.0, 1.0) < 0.01, "a number is all but faded as its clock second runs out")
	r.check(ClockCountdown.big_y(Hud.CALLOUT_TOP) - roundf(ClockCountdown.BUZZ_FS * ClockCountdown.BUZZ_FROM * 0.55) * 0.5 >= Hud.CALLOUT_TOP,
		"even BUZZER!'s biggest start clears the scoreboard")

# ------------------------------------------------------------------ a real match
## A bot's match, end to end: every possession's end watched against the cues made with it.
func _match(seed_v: int) -> void:
	print("  match, seed %d" % seed_v)
	Game.match_cfg = {"us": League.make_team(2, 1), "them": League.make_team(3, 1), "seed": seed_v, "minutes": 1.0, "autoplay": true}
	Game.goto("match", Game.match_cfg)
	await r.get_tree().process_frame
	var ms = Game.current_screen
	var cd: ClockCountdown = ms.countdown
	var real := [0]   # (real time as it would pass at 60 fps: the frames here run far faster)
	ms.countdown_ms = func() -> int: return real[0]
	var seen_play: Play = null
	var buzz_outcomes := {"shotclock": 0, "buzzer": 0}
	var unmatched := []
	var break_cues := 0
	var quarters := 0
	var last_q: int = ms.flow.state.quarter
	var paused_ok := true
	var sim_beeps := 0
	var frames := 0
	var cur_play: Play = null
	var play_cues := []
	var q_cues := []
	var late_buzzer := 0
	while ms.flow.phase != MatchFlow.Phase.FINAL and frames < 60 * 60 * 20:
		var n_before := cd.cues.size()
		var phase_before: int = ms.flow.phase
		real[0] += 17
		ms._process(DT)
		frames += 1
		var made := cd.cues.slice(n_before)
		if phase_before == MatchFlow.Phase.BREAK and not made.is_empty():
			break_cues += made.size()
		if ms.sim:
			sim_beeps += made.filter(func(c): return c in [ClockCountdown.SHOT_BEEP, ClockCountdown.QUARTER_BEEP]).size()
		var p: Play = ms.flow.play
		if p != cur_play:
			cur_play = p
			play_cues = []
		play_cues.append_array(made)
		q_cues.append_array(made)
		if p != null and p.over and p != seen_play:
			seen_play = p
			var o := String(p.result.get("outcome", ""))
			if o in buzz_outcomes:
				buzz_outcomes[o] += 1
				# the buzzer sounded as the clock hit 0: this frame, or earlier with a shot in the air
				# (the play ends once it lands; the buzzer isn't sounded twice)
				var ok := q_cues.has(ClockCountdown.QUARTER_BUZZER) if o == "buzzer" \
					else (play_cues.has(ClockCountdown.SHOT_BUZZER) or play_cues.has(ClockCountdown.QUARTER_BUZZER))
				if not ok:
					unmatched.append(o)
				if o == "buzzer" and not made.has(ClockCountdown.QUARTER_BUZZER):
					late_buzzer += 1
		if ms.flow.phase == MatchFlow.Phase.BREAK and not ms.sim and ms.so_card == null:
			for _i in 30:   # (the card up a moment, as you'd look at it...)
				real[0] += 17
				ms._process(DT)
				frames += 1
			break_cues += cd.cues.size() - n_before - made.size()
			if ms.flow.phase == MatchFlow.Phase.BREAK:
				ms.flow.break_done()   # (...then the tap you'd give it)
		if ms.flow.state.quarter != last_q:
			last_q = ms.flow.state.quarter
			quarters += 1
			r.check(q_cues.count(ClockCountdown.QUARTER_BUZZER) <= 1, "Q%d: its buzzer at most once" % (last_q - 1))
			q_cues = []
		# once, mid-match: pause for a while, nothing sounds; resume, nothing replayed
		if frames == 900:
			var n0 := cd.cues.size()
			ms._pause()
			for _i in 120:
				real[0] += 17
				ms._process(DT)
			paused_ok = cd.cues.size() == n0
			ms.paused = false
			await _clear_overlay()
		# the third quarter in SIM
		if quarters == 2 and not ms.sim and ms.flow.phase == MatchFlow.Phase.SPRINT:
			ms._start_sim()
		if quarters == 3 and ms.sim:
			ms._end_sim()
	var names: Array = cd.cues
	r.check(ms.flow.phase == MatchFlow.Phase.FINAL, "a bot's match with the countdown plays to full time (phase %d, Q%d, %d frames)" % [ms.flow.phase, ms.flow.state.quarter, frames])
	r.check(unmatched.is_empty(), "every BUZZER! and SHOT CLOCK! came with its buzzer, right then (%d buzzer, %d shot clock; missed %s)" % [buzz_outcomes.buzzer, buzz_outcomes.shotclock, str(unmatched)])
	print("    (BUZZER! after a shot in the air at 0:00: %d)" % late_buzzer)
	r.check(names.count(ClockCountdown.QUARTER_BUZZER) <= MatchState.QUARTERS, "a quarter buzzer at most once a quarter (%d)" % names.count(ClockCountdown.QUARTER_BUZZER))
	r.check(break_cues == 0, "nothing sounds in the quarter breaks")
	r.check(paused_ok, "paused: no countdown sound")
	r.check(sim_beeps == 0, "SIM: no beeps")
	r.check(cd.shown.count("BUZZER") == names.count(ClockCountdown.QUARTER_BUZZER) + names.count(ClockCountdown.SHOT_BUZZER),
		"a BUZZER! on the pool for every buzzer heard (%d)" % cd.shown.count("BUZZER"))
	print("    cues: %s; outcomes %s" % [str(_tally(names)), str(buzz_outcomes)])
	beeps_all += names.count(ClockCountdown.QUARTER_BEEP)

func _tally(names: Array) -> Dictionary:
	var out := {}
	for n in names:
		out[n] = int(out.get(n, 0)) + 1
	return out

func _clear_overlay() -> void:
	if Game.overlay == null:
		return
	for c in Game.overlay.get_children():
		c.queue_free()
	await r.get_tree().process_frame
