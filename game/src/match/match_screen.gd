extends Control
## The match: shows MatchFlow's phases, runs both teams' attacks in real time and reads touches.

const US_CAP := Color("f2f2e9")
const SLOWMO := 0.6            # the pool slows a little while you aim
const END_HOLD := 1.5          # seconds the result banner stays up
const SO_END_HOLD := 2.2       # ...after the kick that settles a shootout (SHOOTOUT WON! / LOST)

var flow: MatchFlow
var view := PoolView.new_scaled()   # (THE ONE CAMERA: the whole world layer zooms as one)
var mcam := ManUpCam.new()   # the 6 on 5 push in and its impact shake (the world layer only)
var pfx := PenaltyFx.new()   # every penalty's camera: the creep in and tremor, the shot's jolt (PenaltyFx)
var aim := AimGuide.new()
const PassFx := preload("res://src/match/pass_fx.gd")
var passfx := PassFx.new()     # passing, felt: the release ripple, trail, lock ring, the catch's pop (PassFx)
## Passing on a touchscreen: a tap on the water passes the moment the finger comes down (nothing
## else on the water is a gesture, so there's nothing to wait for). A tap while your pass is still
## in the air, this close to its catch, is held and thrown the moment he has it (PASS_BUFFER), once;
## a second tap straight after a pass is never a second pass (PASS_DEBOUNCE).
const PASS_BUFFER := 0.3
const PASS_DEBOUNCE := 0.1
var pass_held := {}            # the held tap: {mate: Swimmer or null, spot: pool metres or null, t}
var last_throw_t := -99.0      # (the screen's clock) when your last tap threw a pass
var stick := ShotStick.new()   # the shooting stick on the left: the only way you shoot (AimGuide.stick_at)
var calls := CallStrip.new()   # DRIVE▾, your play call
var fbar := FormationBar.new() # your defence's CALL DROP button, bottom right while they attack
var halftime := HalftimePanel.new()   # the halftime break's MID-GAME ADJUSTMENT
var sprint: Sprint = null
var canvas: Control
var t := 0.0
var excite := 0.0
var paused := false
var autoplay := false          # tests: the bot plays your attacks
var bot_rng := RandomNumberGenerator.new()
var bot_think := 0.0

var last_phase := -1
var last_play: Play = null
var end_timer := -1.0          # counting down after a possession ends
var sprint_end := -1.0
## THE SPRINT'S WIDE LOOK: each quarter's swim-off opens on the whole venue (ArenaArt's wide shot,
## the framing of the pregame reveal and the shop's FULL ARENA view: the roof, the stands, the pool
## and the near side; your POOL ARENA at home, the other school's pool away), held while the teams
## line up, then pushed in (ArenaArt.reveal_view) to land exactly on the game's own close camera at
## the whistle: taps only count from the whistle, so nothing you play is ever framed wide. The
## game's camera never reaches past the pool's edges otherwise, so this is where a match shows its
## venue. Not straight after the pregame ARENA REVEAL (it has just shown the whole arena and came
## down onto the sprint's camera). Reduce Motion: held, then cut in at the whistle.
const SPRINT_WIDE_HOLD := 0.6   # s on the wide look before the push in
var sprint_wide_t := -1.0       # s into this sprint's wide look (-1: none: the close camera)
var sprint_wide_len := 0.0      # s from the line-up to the whistle (the sprint's countdown)
var just_revealed := false      # the pregame ARENA REVEAL just played (the first sprint skips its wide look)
## The shootout (ShootoutBoard): its line-up card, and each kick's intro (the ball dead for
## kick_hold more seconds; kick_now: MatchFlow.kick_info as it began).
var so_card: ShootoutBoard.Lineup = null
var kick_hold := 0.0
var kick_t0 := 0.0
var kick_now := {}
var break_t0 := 0.0                   # t when the quarter break came up (its scoreboard's drop-in)
var banner := EventBanner.new()   # every gameplay callout (FOUL!, WIDE!...), one at a time
var goal_show := GoalShow.new()   # a goal's moment: GOAL!, the scorer, the board going up (GoalShow)
var bar_show := BarHit.new()      # ...in off the frame first: BAR-IN! / BAR-DOWN! (BarHit)
var countdown := ClockCountdown.new()   # the shot clock's and game clock's final seconds, out loud (ClockCountdown)
## ...and the real-time clock it spaces its sounds and flashes by (tests, whose frames run far
## faster than real time, hand it the match's own)
var countdown_ms: Callable = func() -> int: return Time.get_ticks_msec()
var pause_rect := Rect2()
var buttons: Array = []        # final-card buttons: [Rect2, label, Callable]
var results: ResultsPanel = null   # the full-time panel
var pool: PoolDef              # the venue: the home team's pool
var crowd := 0.8               # how full the stands are
var career := false            # a career game: the result goes back to Game.career
var handed_over := false       # the result has gone to the career
var level := Difficulty.BASELINE   # difficulty this match is played at (Difficulty): fixed at the start, never moved during it
var duel_skill := 0.7          # autoplay: how good the bot keeper is
var dive_note := ""            # TOO EARLY / TOO LATE under the GOAL banner (your mistimed dive)
var dive_note_t := 0.0
var roll_note := {}            # the last roll-out's notice (Hud.roll_note), from roll_note_t
var roll_note_t := -100.0
var intro: PregameIntro = null # the pregame entrance (PregameIntro): the match waits, untouched, until it's done
var intros_done := 0           # (tests: the hand-over happens once)
var bot_sprint_t := 0.0        # autoplay: seconds since the sprint's whistle
var goal_fx := GoalFx.new()    # the equipped Goal Celebration, at the goal (GoalFx)
var broadcast := BroadcastFx.new()   # the Broadcast Presentation level's graphics
var stand_style := {}          # the Crowd Atmosphere level (CrowdArt.style; {}: the plain crowd)
var crowd_seed := 0            # the stands' seating for this match (CrowdArt.style's seed)
var arena := {}               # the POOL ARENA level (ArenaArt.style; {}: the pool as ever: away, neutral, Level 0)

## LIVE SIM (the pause menu's SIM): the rest of the match plays itself, both teams on the computer's
## brain (MatchFlow.sim_us, OffenseAI; your keeper on KeeperDuel.bot at your keeper's own read),
## watched fast-forwarded like a TV broadcast. Nothing about the match changes but who decides for
## you and how fast it's shown: every frame is cut into fixed SIM_STEP steps of the ordinary match
## (_frame), so the players, the ball, the clocks and every rule run exactly as in play, just more
## of them a second. A shot (its wind-up and flight), the whistle after a possession and above all
## a goal's show ease the speed down so you can see them; then it spins back up.
## SIM_PACE scales every SIM playback speed below (and shortens the break card to match): how
## fast the broadcast is shown, never what happens in it.
const SIM_PACE := 1.2
const SIM_SPEED := 16.0 * SIM_PACE     # x normal: ordinary play...
const SIM_SPEED_MIN := 4.0 * SIM_PACE  # ...never backed off below this on a device that can't keep up
const SIM_SHOT := 5.0 * SIM_PACE       # ...a shot winding up or in the air
const SIM_HOLD := 5.0 * SIM_PACE       # ...the whistle's moment after a possession (SAVE!, STEAL!, the sprint's result)
const SIM_GOAL := 1.8 * SIM_PACE       # ...a goal's show (GoalShow.total, ~2.6 s): about 1.2 s on the screen
const SIM_BREAK := 1.2 / SIM_PACE      # real seconds a quarter break's card stays up before play carries on
const SIM_STEP := 1.0 / 60.0   # the fixed step SIM frames are cut into (a normal 60 Hz frame)
const SIM_MAX_STEPS := 20      # steps one frame may run at most (>= SIM_SPEED at 60 fps): the rest is dropped, never owed
const SIM_BUDGET_MS := 9.0     # ...and the time it may spend on them before the speed backs off
const SIM_EASE_DOWN := 60.0    # 1/s: into a slowdown (near at once: the shot mustn't race past)
const SIM_EASE_UP := 12.0      # 1/s: back up to speed (a tape spinning up, ~0.3 s)
const SIM_CAM := 3.0 * SIM_PACE  # the camera follows at most this much faster than in play: steady
const SIM_IN := 0.35           # s: the switch-on, a TV coming on
var sim := false
var sim_rate := 1.0            # x normal right now (eased towards _sim_target)
var sim_cap := SIM_SPEED       # the most this device manages (backs off, recovers)
var sim_acc := 0.0             # match seconds owed to the fixed steps
var sim_t := 0.0               # real seconds in SIM (the indicator's blink)
var sim_in := 0.0              # the switch-on, 1 -> 0
var sim_break_t := 0.0         # real seconds the break card's been up
var sim_return := false        # RETURN TO GAME: control comes back at the next safe moment (_sim_safe)
var sim_keeper := 0.5          # your keeper's dive timing on the bot (KeeperDuel.bot), from his own Lunge Speed
var sim_sprint := 0.0          # your sprinter as the computer swims theirs (MatchFlow.sprint_speed_of)
var sim_rect := Rect2()        # the PAUSE control
var jump_rect := Rect2()       # JUMP IN, bottom right: RETURN TO GAME in one tap
var jump_down := 0.0           # real s JUMP IN shows pressed before it hands over (a click you can see)
var jump_hand := false         # the pointing-hand cursor is up (over JUMP IN)
const JUMP_PRESS := 0.09
var sim_steps := 0             # (tests and the speed report) fixed steps run...
var sim_real := 0.0            # ...over this many real seconds
var sim_runs := 0              # (tests) times SIM has been switched on
var sim_at_start := false      # START IN SIM (the game preview): SIM switches on at kickoff, once the intro is over
# SIM TO END (the career pause menu): the rest of the match worked out at once from the teams'
# ratings (SimFinish: no frames played, no loading screen), from exactly where it was, then full
# time as ever
var sim_ends := 0              # times SIM TO END has run (once a match)
var sim_end_ms := -1.0         # (tests, the speed report) real ms it took, confirm to full time
var neutral_site := false      # a neutral pool: no home edge in SIM TO END's numbers
var exit_to := "title"         # where a non-career match leaves to (DEV's SHOOTOUT TESTING: back to DEV)
# DEV's MAN-DOWN DEFENSE TEST (match_cfg "man_down_test"): it opens on their attack, and every one of
# their possessions has one of your perimeter defenders excluded MD_TEST_AFTER s in (ManDownZone)
var md_test := false
var md_done: Play = null       # (the possession that's had its exclusion)
const MD_TEST_AFTER := 4.0
# DEV's MOTION PREVIEWS (match_cfg "fx_test": "penalty", "man_up" or "shootout", "reduce_motion":
# true / false): a 5 m penalty to open on, or a 6 on 5 drawn in every one of your possessions
# (FX_EXCL_AFTER s in), with Reduce Motion forced on or off for this match only (Game.motion_override)
var fx_test := ""
var fx_done: Play = null
# PLAYING SHORT's hazard screen (_short_notice): the one up now
var short_card: ShortNotice = null
var short_notice_on := false   # (tests: show it even in test mode)
const FX_EXCL_AFTER := 2.5

func setup(params: Dictionary) -> void:
	var cfg: Dictionary = params if not params.is_empty() else Game.match_cfg
	if cfg.has("reduce_motion"):
		Game.motion_override = bool(cfg.reduce_motion)   # (before anything below reads it)
	fx_test = String(cfg.get("fx_test", ""))
	short_notice_on = bool(cfg.get("short_notice", false))
	autoplay = cfg.get("autoplay", false)
	sim_at_start = bool(cfg.get("start_sim", false))
	career =cfg.get("career", false) and Game.career != null
	level = float(cfg.get("level", Difficulty.level_for(career)))
	flow = MatchFlow.new(cfg.us, cfg.them, int(cfg.get("seed", randi())), float(cfg.get("minutes", MatchState.QUARTER_MIN)), level)
	flow.home = cfg.get("home", true)
	flow.so_breaks = true   # (the shootout's matchup card after every pair: ShootoutBoard.Lineup)
	neutral_site = bool(cfg.get("neutral", false))
	exit_to = String(cfg.get("exit", "title"))
	if bool(cfg.get("shootout", false)):
		_jump_to_shootout()
	match fx_test:
		"penalty":
			flow._start_attack(Play.Kind.PENALTY)   # (straight onto your 5 m penalty)
		"man_up":
			flow._start_attack(Play.Kind.HALF_COURT)   # (no sprint: straight onto your attack)
	md_test = bool(cfg.get("man_down_test", false))
	if md_test:
		flow._start_defense(Play.Kind.HALF_COURT)   # (no sprint: straight onto their attack)
	# DEV's PLAYING SHORT tests (match_cfg "short_test": "them" or "us"): that team starts the game
	# with four rolled, so it's 6 on 5 for good on one end and 5 on 6 on the other
	match String(cfg.get("short_test", "")):
		"them":
			flow.play_short(1)
			flow._start_attack(Play.Kind.HALF_COURT)   # (no sprint: straight onto your permanent 6 on 5)
		"us":
			flow.play_short(0)
			flow._start_defense(Play.Kind.HALF_COURT)   # (no sprint: straight onto their permanent 6 on 5)
	bot_rng.seed = 99
	pool = Pools.get_def(String(cfg.get("pool", Pools.DEFAULT_ID)))
	if career:
		var c := Game.career
		crowd = 0.3 + ((c.team().prestige if cfg.get("home", true) else flow.them.prestige) / 100.0) * 0.7   # (the stands: the home school's following)
		flow.set_gameplan(c.gameplan)   # Coaching's drop: this match's copy (the halftime decision never goes back)
		crowd = CrowdArt.attendance(crowd, int(cfg.get("importance", 0)))   # (a bigger game, a fuller pool: for everyone, whatever they own)
	elif cfg.has("drop"):
		flow.set_gameplan(int(cfg.drop))
	if autoplay:
		flow.auto_keeper = duel_skill
	# the pregame entrance: a match you play (never a bot's, a test's unless asked, or the tutorial,
	# which has its own setup); the game's designation from the schedule
	var home_side: PoloTeam = flow.us if bool(cfg.get("home", true)) else flow.them
	crowd_seed = randi()   # (who sits where: fixed for the whole match)
	stand_style = CrowdArt.style(CrowdArt.level_for(Store.looks.worn("crowd")), home_side, flow.them if home_side == flow.us else flow.us, bool(cfg.get("neutral", false)), crowd, HotFire.calm(),
		int(cfg.get("importance", 0)), crowd_seed)
	# your home pool's POOL ARENA: only when you're the home side and it isn't a neutral site (an away
	# game is the other school's pool, drawn as ever); a career's own records for the title banners
	arena = ArenaArt.for_match(ArenaArt.level_for(Store.looks.worn_arena()), home_side, bool(cfg.get("home", true)), bool(cfg.get("neutral", false)),
		Game.career if career else null, HotFire.calm())
	broadcast = BroadcastFx.new(Store.looks.worn("broadcast"), HotFire.calm())
	if bool(cfg.get("intro", not autoplay and not Game.test_mode)):
		intro = PregameIntro.new(flow.us, flow.them, bool(cfg.get("home", true)), String(cfg.get("stage", "")),
			String(cfg.get("venue", "")), pool)
		intro.crowd = crowd
		intro.style = stand_style
		intro.arena = arena
		# THE ARENA REVEAL: home games (your pool, at any arena level), unless Settings turns it off
		intro.arena_reveal = bool(cfg.get("home", true)) and not bool(cfg.get("neutral", false)) and bool(Game.settings.get("arena_reveal", true))
		intro.set_level(Store.looks.worn("pregame"))
		intro.paint_body = func(ci: CanvasItem, v: PoolView, sw: Swimmer): PoolArt.draw_body(ci, v, sw, _cap(sw), _trim(sw), _design(sw))

func _ready() -> void:
	canvas = UI.canvas(0, 0, _draw_all)
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(canvas)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Sfx.music("race")
	Sfx.crowd(0.35)

# ------------------------------------------------------------------ loop
func _process(dt: float) -> void:
	if paused:
		return
	# the countdown's slam and BUZZER!'s hold run on real time (the clocks, not this, say which
	# number is up), so SIM's speed and the aim's slow motion never stretch them; paused, they hold
	var jolt := countdown.step(dt)
	if jolt > 0.0:
		view.shake = maxf(view.shake, jolt)
	if sim_at_start and intro == null:
		sim_at_start = false   # START IN SIM: the same match from 0:00, the broadcast from the first whistle
		_start_sim()
	if sim:
		_sim_process(dt)
		return
	_frame(dt)

## One frame of the match, `dt` seconds of its time: the real frame in play, one SIM_STEP in SIM.
func _frame(dt: float) -> void:
	if intro != null:
		_tick_intro(dt)
		return
	t += dt
	excite = maxf(0.0, excite - dt * 0.5)
	passfx.step(dt)
	view.fit(get_viewport_rect().size)
	_zoom_detail()
	if flow.phase != last_phase or flow.play != last_play:
		_enter_phase()
	match flow.phase:
		MatchFlow.Phase.SPRINT:
			_tick_sprint(dt)
		MatchFlow.Phase.ATTACK:
			_tick_attack(dt)
		MatchFlow.Phase.DEFENSE:
			_tick_defense(dt)
		MatchFlow.Phase.BREAK:
			_tick_lineup(dt)
	stick.layout(get_viewport_rect().size, _insets())
	stick.step(dt, _stick_ready(flow.play), aim.stick)
	banner.step(dt)
	goal_show.step(dt, view)
	goal_fx.tick(view)
	broadcast.step(dt)
	bar_show.step(dt)
	if results != null and flow.phase == MatchFlow.Phase.FINAL:
		results.step(dt)
	_tick_man_up_cam(dt * _cam_rate())
	canvas.queue_redraw()

# ------------------------------------------------------------------ the 6 on 5 camera
## Is it 6 on 5 (either way) on the water right now?
## (PLAYING SHORT's permanent 6 on 5 isn't: no push in, no shake, Play.perm_on; an exclusion on
## top of it is.)
func _man_up_on() -> bool:
	var p := flow.play
	return p != null and flow.phase in [MatchFlow.Phase.ATTACK, MatchFlow.Phase.DEFENSE] and p.man_up > 0.0 and not p.over 		and not p.perm_on()

## The push in (ManUpCam): about the 4-2 while it's on, then wherever it was as it eases out.
func _tick_man_up_cam(dt: float) -> void:
	var on := _man_up_on()
	if on:
		mcam.pivot = view.zoom_xform() * _man_up_pivot(flow.play)   # (pivots are over the camera's zoom: PoolView.cine)
	mcam.step(dt, on)
	# a penalty (in a game or a shootout kick): PenaltyFx, about the goal end of the shot
	var pp := flow.play
	var pen := not sim and pp != null and flow.phase in [MatchFlow.Phase.ATTACK, MatchFlow.Phase.DEFENSE] 		and pp.kind == Play.Kind.PENALTY and not pp.over
	if pen:
		pfx.pivot = view.zoom_xform() * view.to_screen(pp.ball.pos.lerp(Vector2(Geo.GOAL_X, Geo.GOAL_Y), 0.7))
	pfx.step(dt, pen, pen and pp.ball.state == Ball.State.HELD, kick_hold <= 0.0)
	view.push = view.base_xform() * mcam.xform() * pfx.xform()   # (the tall-screen zoom first: PoolView.base; the camera's zoom under them all: PoolView.cine)

## The screen point of the middle of the attack's 4-2 (and so of its goal's side of the pool),
## kept inside the pool's part of the screen.
func _man_up_pivot(p: Play) -> Vector2:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for a in p.attackers:
		if not a.out:
			lo = lo.min(a.pos)
			hi = hi.max(a.pos)
	if lo.x == INF:
		var ds0 := view.draw_size()
		return Vector2(ds0.x * 0.5, (ds0.y + view.pool_top()) * 0.5)
	var s := view.to_screen((lo + hi) * 0.5)
	var ds := view.draw_size()
	return Vector2(clampf(s.x, 0.0, ds.x), clampf(s.y, view.pool_top(), ds.y))

# ------------------------------------------------------------------ after a goal's show
## The goal's show is over: `then` (the goal's counted there, as it always was).
func _after_show(then: Callable) -> void:
	_end_goal_show()
	then.call()

## The pregame entrance's frame: only it moves (no clock, no shot clock, no play); its end hands
## the match over, once.
func _tick_intro(dt: float) -> void:
	view.fit(get_viewport_rect().size)
	_zoom_detail()
	if intro.end_view == null:
		# the camera the game opens on (the sprint's): the reveal comes down onto it
		var ev := PoolView.new()
		ev.fit(get_viewport_rect().size)
		ev.snap_to(Sprint.new(flow.us, flow.them, 0.0).focus())
		intro.end_view = ev
	intro.step(dt)
	if intro.done:
		_end_intro()
	canvas.queue_redraw()

func _end_intro() -> void:
	if intro == null:
		return
	just_revealed = intro.arena_extra() > 0.0
	intro = null
	intros_done += 1
	Sfx.crowd(0.35)

func _enter_phase() -> void:
	last_phase = flow.phase
	last_play = flow.play
	if flow.play != null:
		flow.play.keeper.cheer_style = ""   # (a keeper's celebration ends with the stoppage)
	aim.cancel()
	calls.open = false
	pass_held = {}
	passfx.clear()
	kick_hold = 0.0
	kick_now = {}
	end_timer = -1.0
	banner.clear()
	_end_goal_show()
	bar_show.clear()
	if flow.play != null:
		flow.play.bar_fx = true
		flow.play.bar_mode = BarHit.mode_for(bool(Game.settings.get("dev_mode", false)) and not autoplay)
	view.mirror = flow.phase == MatchFlow.Phase.DEFENSE   # they attack your goal, on the left
	view.wide(false)   # (a test may have pulled the camera back to the whole pool)
	match flow.phase:
		MatchFlow.Phase.SPRINT:
			sprint = Sprint.new(flow.us, flow.them, flow.their_sprint_speed())
			sprint_end = -1.0
			if sim:
				sim_sprint = MatchFlow.sprint_speed_of(flow.us, bot_rng)
			sprint_wide_t = -1.0 if just_revealed else 0.0
			just_revealed = false
			sprint_wide_len = sprint.countdown
			view.snap_to(sprint.focus())
			if sprint_wide_t >= 0.0:
				ArenaArt.reveal_view(view, 0.0, _sprint_close_cam(), PoolView.PLAY_ZOOM)
		MatchFlow.Phase.ATTACK:
			view.snap_to(view.attack_frame(flow.play))
			match flow.play.kind:
				Play.Kind.COUNTER:
					banner.show(_break_text("BREAK!", flow.play), EventBanner.YELLOW)
				Play.Kind.PENALTY:
					Sfx.play("whistle")
			_start_kick()
		MatchFlow.Phase.DEFENSE:
			view.snap_to(PoolView.attack_focus(flow.play.ball.pos))
			match flow.play.kind:
				Play.Kind.COUNTER:
					banner.show(_break_text("GET BACK!", flow.play), EventBanner.RED)
				Play.Kind.PENALTY:
					Sfx.play("whistle")
			_start_kick()
		MatchFlow.Phase.BREAK:
			if flow.shootout_break():
				so_card = _new_card()   # a pair done: its results, then the next pair up
			elif flow.state.is_last_quarter():
				flow.break_done()   # no card after the 4th: the results come straight up, or the shootout's line-up
				if flow.shootout_intro():
					so_card = ShootoutBoard.Lineup.new()   # (its show plays its own sounds: _tick_lineup)
					Sfx.crowd(0.35)
			else:
				break_t0 = t
				Sfx.play("bell")
		MatchFlow.Phase.FINAL:
			if sim:
				_end_sim()   # full time: the results and everything after at their own pace
			Sfx.crowd(0.0)
			results = ResultsPanel.new().setup(flow.state,
				Game.career.records_after(flow.state.winner() == 0) if career and Game.career != null else {})
			if not autoplay:
				# (a completed game: the only time DYNAMIC moves)
				Difficulty.after_game(career, flow.state.score[0], flow.state.score[1], flow.us, flow.them)
			var won := flow.state.winner() == 0
			Sfx.music("victory" if won else "")
			Sfx.play("cheer" if won else "miss")

## A counter's callout with its numbers: "3 ON 2 BREAK!", "GET BACK! 2 ON 1".
static func _break_text(word: String, p: Play) -> String:
	var n := p.break_n
	if n.x <= 0:
		return "COUNTERATTACK!" if word == "BREAK!" else word
	var nums := "%d ON %d" % [n.x, n.y]
	return "%s %s" % [nums, word] if word == "BREAK!" else "%s %s" % [word, nums]

func _tick_sprint(dt: float) -> void:
	var was := sprint.whistled
	if sim and sprint.started() and not sprint.done:
		# SIM: your sprinter swims as theirs does (his speed, no taps): the boost that gives it
		sprint.boost = clampf(sim_sprint - Sprint.BASE_SPEED, 0.0, Sprint.MAX_BOOST) + dt * Sprint.BOOST_DECAY
	sprint.step(dt)
	if not _sprint_wide_step(dt):
		view.follow(sprint.focus(), dt * _cam_rate())
	if sprint.whistled and not was:
		Sfx.play("whistle")
	# (the bot's tapping keeps its own time from the sprint's start: a presentation before it, or a
	# frame's real length, must not be able to change who wins it)
	bot_sprint_t = bot_sprint_t + dt if sprint.started() else 0.0
	if autoplay and not sim and sprint.started() and int(bot_sprint_t * 12.0) % 2 == 0:
		sprint.tap()
	if sprint.done and sprint_end < 0.0:
		sprint_end = 1.0
		banner.show("YOUR BALL!" if sprint.we_won else "THEIR BALL!", EventBanner.YELLOW if sprint.we_won else EventBanner.WHITE)
		Sfx.play("good" if sprint.we_won else "miss")
	if sprint_end >= 0.0:
		sprint_end -= dt
		if sprint_end < 0.0:
			flow.sprint_done(sprint.we_won)

## The sprint's wide look (sprint_wide_t), one frame: held SPRINT_WIDE_HOLD, then pushed in to
## land on the close camera exactly at the whistle; Reduce Motion holds it and cuts at the whistle.
## False once it's over (the camera follows the sprint as ever).
func _sprint_wide_step(dt: float) -> bool:
	if sprint_wide_t < 0.0:
		return false
	sprint_wide_t += dt
	var k := 0.0
	if sprint.started():
		k = 1.0
	elif not Game.reduce_motion():
		k = clampf((sprint_wide_t - SPRINT_WIDE_HOLD) / maxf(0.1, sprint_wide_len - SPRINT_WIDE_HOLD), 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)   # (eased in and out)
	ArenaArt.reveal_view(view, k, _sprint_close_cam(), PoolView.PLAY_ZOOM)
	if k >= 1.0:
		sprint_wide_t = -1.0
	return true

## The sprint's close camera: where the game's own camera (PLAY_ZOOM) frames the line-up.
func _sprint_close_cam() -> Vector2:
	var ev := PoolView.new()
	ev.width = view.width
	ev.height = view.height
	ev.base = view.base
	ev.mirror = view.mirror
	ev.snap_to(sprint.focus())
	return ev.cam

func _tick_attack(dt: float) -> void:
	var p := flow.play
	if _kick_holding(dt):
		aim.cancel()
		_follow(view.attack_frame(p), dt)
		return
	var scale := SLOWMO if ((aim.active and aim.stick and p.can_throw()) or calls.open) else 1.0
	if sim:
		pass   # (the computer's brain plays it: MatchFlow.sim_us)
	elif autoplay:
		_bot(dt)
	else:
		_stick_aim(p)
		p.raise_ball(aim.active and aim.stick and aim.long_enough() and p.can_throw() and p.shooting_pull(aim.target(p.holder)))
	var g0 := flow.state.clock
	flow.tick_attack(dt * scale * goal_show.time_scale() * bar_show.play_scale())
	_countdown(p, g0)
	_fx_test_exclusion(p)
	_handle_events()
	_throw_held(p)   # (he's just caught it: the tap you made as it came in goes now, this frame)
	_follow(view.attack_frame(p), dt)
	if end_timer >= 0.0:
		end_timer -= dt
		if end_timer < 0.0:
			_after_show(flow.attack_done)   # (the show ends before the goal's counted: the board mustn't show it twice)

## Their attack: the AI defends and you keep goal when they shoot. Autoplay: the bot keeper.
func _tick_defense(dt: float) -> void:
	var p := flow.play
	if _kick_holding(dt):
		_follow(PoolView.attack_focus(p.ball.pos), dt)
		return
	var g0 := flow.state.clock
	flow.tick_defense(dt * goal_show.time_scale() * bar_show.play_scale())
	_countdown(p, g0)
	_md_test_exclusion(p)
	_handle_events()
	# (6 on 5: the whole 4-2 framed, as on your own power play, so the push in keeps all of it)
	var framed := _man_up_on() or (p.perm_on() and not p.over)   # (the permanent one framed the same, just no push in)
	_follow(view.attack_frame(p) if framed else PoolView.attack_focus(p.ball.pos), dt)
	if end_timer >= 0.0:
		end_timer -= dt
		if end_timer < 0.0:
			_after_show(flow.defense_done)

## The final seconds out loud (ClockCountdown): after a frame of either attack, `g0` the game clock
## before it. Only the frame's live play counts as the clock running (a transition's 10 s come off
## in attack_done / defense_done, never here: no beeps for a jump); a penalty shows no shot clock.
## SIM keeps the buzzers and drops the beeps.
func _countdown(p: Play, g0: float) -> void:
	if p == null:
		return
	var shot := INF if p.kind == Play.Kind.PENALTY else p.shot_clock
	ClockCountdown.sound(countdown.update(p, shot, flow.state.clock, flow.state.clock < g0, int(countdown_ms.call()), sim))

## MAN-DOWN DEFENSE TEST: once their attack is set up (MD_TEST_AFTER s in, the ball in hand), the
## whistle on one of your perimeter men (on 2, 3 or 4: never the post men's guards, so you see
## those two stay on 5 and 1 as the zone forms). Once a possession.
func _md_test_exclusion(p: Play) -> void:
	if not md_test or p == null or p == md_done or p.over or p.kind == Play.Kind.PENALTY:
		return
	if p.man_up > 0.0 or p.excluded != null:
		md_done = p
		return
	if p.elapsed < MD_TEST_AFTER or p.holder == null or p.ball.state != Ball.State.HELD:
		return
	var pick: Array[Swimmer] = []
	for d in p.defenders:
		if not d.out and not d.keeper and d.mark != null and d.mark.tag in ["2", "3", "4"]:
			pick.append(d)
	if pick.is_empty():
		return
	md_done = p
	var d: Swimmer = pick[randi() % pick.size()]
	p._exclusion(d, d.mark)

## DEV's 6 ON 5 motion preview: once your attack is set up (FX_EXCL_AFTER s in, the ball in your
## hand), one of their field players is excluded, so the power play's push in plays. Once a possession.
func _fx_test_exclusion(p: Play) -> void:
	if fx_test != "man_up" or p == null or p == fx_done or p.over or p.kind == Play.Kind.PENALTY:
		return
	if p.man_up > 0.0 or p.excluded != null:
		fx_done = p
		return
	if p.elapsed < FX_EXCL_AFTER or p.holder == null or p.ball.state != Ball.State.HELD:
		return
	var pick: Array[Swimmer] = []
	for d in p.defenders:
		if not d.out and not d.keeper:
			pick.append(d)
	if pick.is_empty():
		return
	fx_done = p
	var d: Swimmer = pick[randi() % pick.size()]
	p._exclusion(d, d.mark)

## The camera on `focus`, or on the goal while a goal's being celebrated (GoalShow).
func _follow(focus: Vector2, dt: float) -> void:
	if goal_show.active():
		view.zoom_to = goal_show.zoom()
		focus = goal_show.focus()
	view.follow(focus, dt * _cam_rate())

## The camera's share of a frame's match time: all of it in play; in SIM never more than SIM_CAM
## times a real frame, so the fast-forward is watched from a steady camera.
func _cam_rate() -> float:
	return 1.0 if not sim else minf(1.0, SIM_CAM / maxf(sim_rate, 1.0))

func _bot(dt: float) -> void:
	bot_think -= dt
	if bot_think > 0.0:
		return
	bot_think = PlayBot.THINK_EVERY
	var d := PlayBot.think(flow.play, bot_rng)
	if not d.is_empty():
		flow.play.throw(d.target, d.power)

# ------------------------------------------------------------------ the shootout
## DEV's SHOOTOUT TESTING (match_cfg "shootout"): straight to full time, level, so the whole
## shootout plays: the line-up show, every kick live, the result. An exhibition: nothing counted.
func _jump_to_shootout() -> void:
	var st := flow.state
	var level_at := 4 + randi() % 6
	st.quarter = MatchState.QUARTERS
	st.clock = 0.0
	st.score = [level_at, level_at]
	flow.play = null
	flow.phase = MatchFlow.Phase.BREAK   # (the next frame's _enter_phase: the shootout's line-up)

## The shootout's line-up show (ShootoutBoard.Lineup) while it's up, its sounds on its beats;
## yours to start, a bot's run starts it after a moment (SIM's break timer does in SIM).
func _tick_lineup(dt: float) -> void:
	if not flow.shootout_break() or so_card == null:
		return
	for cue: String in so_card.step(dt):
		match cue:
			"slam":
				Sfx.play("bang", 0.85)
				Sfx.play("whistle", 0.9, -4.0)
				Sfx.crowd(0.9)
			"deal":
				Sfx.play("card", 1.0, -6.0)
			"coin":
				Sfx.play("click", 1.4, -4.0)
			"land":
				Sfx.play("coins", 1.0, -6.0)
			"ready":
				Sfx.play("confirm", 1.0, -8.0)
			"stamp_in":
				Sfx.play("good", 1.1)
				_vibrate(20)
			"stamp_out":
				Sfx.play("miss", 0.9)
				_vibrate(30)
			"whoosh":
				Sfx.play("splash", 1.5, -8.0)
	if autoplay and not sim and so_card.age > (0.6 if so_card.rnd == 0 else so_card.done_at()):
		_start_shootout()

## The matchup card for the break the shootout's in: the line-up (no kicks yet), or a round card
## with the pair just taken (their results).
func _new_card() -> ShootoutBoard.Lineup:
	var k := flow.rounds_done()
	if k == 0:
		return ShootoutBoard.Lineup.new()
	return ShootoutBoard.Lineup.new(k, [bool(flow.state.kicks[0][k - 1]), bool(flow.state.kicks[1][k - 1])])

## START SHOOTOUT / CONTINUE: the next kick.
func _start_shootout() -> void:
	if not flow.shootout_break():
		return
	so_card = null
	Sfx.play("whistle")
	flow.break_done()

## A shootout kick is set (ATTACK or DEFENSE has just come up): the ball dead a moment for its
## intro (ShootoutBoard.kick_intro: the round, whose kick, the stakes). Taps skip it.
func _start_kick() -> void:
	if not flow.in_shootout() or flow.play == null or not flow.play.shootout:
		return
	kick_now = flow.kick_info()
	kick_t0 = t
	kick_hold = ShootoutBoard.KICK_INTRO * (0.3 if autoplay else 1.0)
	if bool(kick_now.win) or bool(kick_now.lose):
		Sfx.crowd(0.75)
		Sfx.play("gasp", 1.0, -4.0)

## The kick intro's frame: true while it's still holding the ball dead.
func _kick_holding(dt: float) -> bool:
	if kick_hold <= 0.0 or flow.play == null or flow.play.over:
		kick_hold = 0.0   # (a kick that's already over is never held)
		return false
	kick_hold -= dt
	return kick_hold > 0.0

## The shootout's settled by the kick just taken (a save or a miss: a goal has its own show).
func _shootout_over_banner(outcome: String) -> void:
	if not flow.in_shootout() or outcome == "goal":
		return
	var info := kick_now
	if info.is_empty():
		return
	if bool(info.lose):
		var won := int(info.side) == 1
		banner.show("SHOOTOUT WON!" if won else "SHOOTOUT LOST", EventBanner.YELLOW if won else EventBanner.RED)
		end_timer = SO_END_HOLD
		if won:
			Sfx.play("cheer")
			excite = 1.0

# ------------------------------------------------------------------ events
func _handle_events() -> void:
	var defending := flow.phase == MatchFlow.Phase.DEFENSE
	for e in flow.events:
		match String(e.k):
			"pass":
				_pass_thrown()
			"catch":
				_pass_caught(e)
			"drive":
				if not defending:
					banner.show("DRIVE %s!" % CallStrip.LABELS.get(e.side, ""), EventBanner.YELLOW)
			"windup":
				if defending:   # (SIM: your own shooter winds up on the same brain)
					banner.show("HE'S SHOOTING!", EventBanner.RED)
			"ball_down":
				if not sim:
					Sfx.play("splash", 1.6, -12.0)
			"shot":
				if not sim and flow.play != null and flow.play.kind == Play.Kind.PENALTY:
					pfx.shot()   # the penalty's jolt, punch and flash
					Sfx.play("bang", 1.25, -6.0)
					_vibrate(35)
				if float(e.get("catch_shoot", 0.0)) > 0.0:
					Sfx.play("splash", 0.9, 2.5)   # a catch and shoot: a touch heavier
					_vibrate(22)
				else:
					Sfx.play("splash")
					_vibrate(15)
			"save":
				Sfx.play("gasp")
			"rebound":
				Sfx.play("turn")
				_rebound(String(e.text))
			"block":
				Sfx.play("turn")
				_vibrate(20)
				banner.event("block")
			"foul":
				Sfx.play("whistle", 1.15, -5.0)
				banner.event("foul")
			"tip":
				Sfx.play("turn")
				_vibrate(12)
				banner.show("TIPPED!")
			"exclusion":
				Sfx.play("whistle")
				banner.event("exclusion")
				mcam.push()   # the camera pushes in on the power play, with its impact shake
			"even":
				banner.show("6 ON 6")
			"perm_short":
				banner.show("6 ON 5")   # (a rolled man's place nobody can fill: man down for good)
			"foul_trouble":
				if int(e.side) == 0:
					banner.show("FOUL TROUBLE!", EventBanner.YELLOW)
			"rolled":
				_rolled(e)
			"net":
				_net_hit(not defending)
			"end":
				pfx.result(String(e.get("outcome", "")))
				_on_play_end(e)
	flow.events.clear()

## A player ROLLED (three exclusions): the notice, with his replacement when he's yours.
func _rolled(e: Dictionary) -> void:
	var p: PoloPlayer = e.p
	var mine := int(e.side) == 0
	var who := "%s  -  %s" % [p.short_name().to_upper(), p.pos_long().to_upper()]
	var lines: Array = [who, "3 EXCLUSIONS"]
	if mine:
		var sub: PoloPlayer = e.get("sub")
		lines.append("OUT FOR THE REMAINDER OF THE GAME")
		lines.append("REPLACEMENT: %s" % (sub.short_name().to_upper() if sub != null else "NONE: PLAYING SHORT"))
	roll_note = {"title": "PLAYER ROLLED!" if mine else "OPPONENT ROLLED!", "lines": lines}
	roll_note_t = t
	banner.show("ROLLED!", EventBanner.RED)
	Sfx.play("whistle")
	_short_notice(int(e.side))

## PLAYING SHORT's hazard screen (ShortNotice): every time a roll leaves side `side` (0 yours)
## unable to make seven (its fourth rolled, from ten: one short now, seven a moment ago), the match
## stops under it until RESUME: red MAN DOWN! for you, green MAN UP! when it's your opponent. In
## SIM too (it stops the SIM steps); never in a bot's match or a test's (unless it asks:
## match_cfg "short_notice").
func _short_notice(side: int) -> void:
	if autoplay or (Game.test_mode and not short_notice_on):
		return
	var team: PoloTeam = flow.us if side == 0 else flow.them
	if team.roster.filter(func(q: PoloPlayer): return q.is_available()).size() != PoloTeam.STARTERS - 1:
		return
	if short_card != null and is_instance_valid(short_card):
		return
	paused = true
	ClockCountdown.silence()
	aim.cancel()
	calls.open = false
	short_card = ShortNotice.play(Game.overlay if Game.overlay != null else self, Colleges.short_name(team), side == 0, func():
		short_card = null
		paused = false)

func _on_play_end(e: Dictionary) -> void:
	var r := flow.play.result
	end_timer = END_HOLD
	if flow.phase == MatchFlow.Phase.DEFENSE:
		_defense_end(String(e.outcome), r)
		_shootout_over_banner(String(e.outcome))
		return
	_attack_end(e, r)
	_shootout_over_banner(String(e.outcome))

func _attack_end(e: Dictionary, r: Dictionary) -> void:
	match String(e.outcome):
		"goal":
			_play_goal(0, r)
			end_timer = goal_show.total()
		"save":
			banner.event("save")
			broadcast.save(flow.play.keeper.player, flow.them, int(flow.state.saves[1]))
		"miss":
			banner.show("WIDE!")
			Sfx.play("miss")
		"steal", "turnover":
			if _is_steal(String(e.outcome), r):
				banner.event("steal")
			else:
				banner.event("turnover")
			Sfx.play("error")
		"shotclock":
			countdown.ensure_buzzer("shot")   # BUZZER! (it came with the buzzer: ClockCountdown)
		"penalty":
			banner.event("penalty")
			Sfx.play("whistle")
		"buzzer":
			countdown.ensure_buzzer("quarter")   # BUZZER! (it came with the quarter's buzzer: ClockCountdown)

## Their possession is over: the banner, from your side of it.
func _defense_end(outcome: String, r: Dictionary) -> void:
	match outcome:
		"goal":
			_dive_note(flow.last_timing)
			Sfx.play("miss")
			_play_goal(1, r)
			end_timer = goal_show.total()
		"save":
			banner.event("save")
			broadcast.save(flow.play.keeper.player, flow.us, int(flow.state.saves[0]))
			Sfx.play("cheer")
			Sfx.play("perfect")
			_vibrate(30)
			excite = 0.8
		"miss":
			banner.show("WIDE!")
			Sfx.play("good")
		"steal":
			if _is_steal(outcome, r):
				banner.event("steal")
			else:
				banner.event("turnover")
			Sfx.play("cheer")
			_vibrate(25)
			excite = 0.6
		"turnover":
			banner.event("turnover")
			Sfx.play("good")
		"shotclock":
			countdown.ensure_buzzer("shot")   # BUZZER! (it came with the buzzer: ClockCountdown)
		"penalty":
			banner.event("penalty")
			Sfx.play("whistle")
		"buzzer":
			countdown.ensure_buzzer("quarter")   # BUZZER! (it came with the quarter's buzzer: ClockCountdown)

## The callout under the scoreboard and the big countdown share one spot, so only one of them is
## ever up, the bigger moment winning: a goal (its show, BAR-DOWN!) or PENALTY! over everything;
## BUZZER! over every other callout; the named callouts (STEAL!, SAVE!, FOUL!...) over a number;
## a number over the plain ones (DRIVE LEFT!, HE'S SHOOTING!: stale by the time it's gone).
## Numbers only in live play, never in SIM (a flicker at its speed). `under`: Scoreboard.below.
func _draw_callouts(ci: Control, size: Vector2, under: float) -> void:
	var big_show := goal_show.active() or bar_show.active() or int(banner.cur.get("prio", 0)) >= 5
	var named := not banner.is_empty() and int(banner.cur.get("prio", 0)) > 0
	var p := flow.play
	var live := flow.phase in [MatchFlow.Phase.ATTACK, MatchFlow.Phase.DEFENSE] and p != null and not p.over
	var buzzer := not big_show
	var numbers := live and not sim and not big_show and not named
	var top := under   # (big_y keeps it under Hud.CALLOUT_TOP too: the man-up pill's room)
	if not ((countdown.buzzer_up() and buzzer) or (countdown.big_s > 0 and numbers)):
		banner.draw(ci, size)
	countdown.draw_big(ci, size, top, numbers, buzzer)

## A goal in play, `side` 0 yours, 1 theirs (the play's "end"): the goal show, with the
## scorer and his teammates from the play and the keeper he beat. It isn't counted here:
## attack_done / defense_done do that, once, when the show's over.
func _play_goal(side: int, r: Dictionary) -> void:
	var p := flow.play
	var who: PoloPlayer = r.get("scorer")
	var pre := 0.0
	if p.ball.bar_on() and p.ball.in_net():
		bar_show.start(p.ball, view)   # off the frame: BAR-IN! / BAR-DOWN! first, then the show
		pre = BarHit.PRE
	_start_goal(side, who, Vector2(Geo.GOAL_X, p.ball.pos.y), flow.kick_wins(side), pre)
	var hero: Swimmer = p.ball.shooter
	if hero == null or hero.player != who:
		hero = null
		for s in p.bodies():
			if s.player == who and not s.keeper:
				hero = s
	goal_show.cast(hero, [] if p.shootout else p.attackers, p.keeper)
	_celebrate()

## Any goal: the banner makes way and the show starts (GoalShow). `decides`: the shootout kick
## that wins it (either side's).
func _start_goal(side: int, who: PoloPlayer, at: Vector2, decides: bool = false, pre: float = 0.0) -> void:
	banner.clear()
	var team := flow.us if side == 0 else flow.them
	var col := _us_cap() if side == 0 else flow.them.cap_against(_us_cap())
	goal_show.start(side, who, flow.state, Colleges.short_name(team).to_upper(), col, at, decides, pre)
	goal_fx.start(GoalFx.equipped(), goal_show, team.c1, team.c2, HotFire.calm())
	var sc: Array = flow.state.score.duplicate()
	sc[side] = int(sc[side]) + 1
	broadcast.goal(who, team, goal_show.goals_today, (flow.state.shot_by[side] as Array).count(who), "%d-%d" % [int(sc[0]), int(sc[1])])
	excite = maxf(excite, 1.0) if side == 0 else excite

## The ball's in play and something's being controlled: broadcast graphics stay off the screen.
func _live() -> bool:
	if goal_show.active():
		return false
	return flow.phase in [MatchFlow.Phase.ATTACK, MatchFlow.Phase.DEFENSE] and flow.play != null and not flow.play.over

## This goal's celebration: the free poses and every enabled pack (Celebrations: art only).
func _celebrate() -> void:
	Celebrations.apply(goal_show, Celebrations.pick(int(flow.state.score[0]) + int(flow.state.score[1])))

func _home_team() -> PoloTeam:
	return flow.us if flow.home else flow.them

## The show's over (or skipped, or the phase moved on): the bodies and the camera back to normal.
func _end_goal_show() -> void:
	goal_fx.clear()
	bar_show.clear()
	if not goal_show.active():
		return
	goal_show.clear()
	view.zoom_to = PoolView.PLAY_ZOOM
	view.zoom = PoolView.PLAY_ZOOM

## A tap during a goal's show, once the ball's in: straight on to what's next (the goal's counted
## then, once, as it always is).
func _skip_goal() -> bool:
	if not goal_show.can_skip():
		return false
	if end_timer <= 0.0:
		return false
	end_timer = 0.0
	Sfx.play("click")
	return true

## The phone's buzz for a moment in play (never in SIM: it's a broadcast you're watching).
func _vibrate(ms: int) -> void:
	if not sim:
		Game.vibrate(ms)

## A loose ball off the keeper or the woodwork: a parry is a save.
func _rebound(text: String) -> void:
	if text == "PARRIED!":
		banner.event("save")
	else:
		banner.show(text)

## A real steal, the way the box score counts it (MatchState.is_steal).
func _is_steal(outcome: String, r: Dictionary) -> bool:
	return MatchState.is_steal(outcome, r)


# ------------------------------------------------------------------ input
func _input(event: InputEvent) -> void:
	if paused:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8 \
			and bool(Game.settings.get("dev_mode", false)):
		cycle_board()   # (Developer Mode: the next scoreboard tier; the match never notices)
		get_viewport().set_input_as_handled()
		return
	if sim:
		# SIM: nothing reaches the match; the PAUSE control (or Esc) stops the broadcast
		if event is InputEventScreenTouch and event.pressed and jump_rect.has_point(event.position):
			if jump_down <= 0.0:
				Sfx.play("click")
				jump_down = JUMP_PRESS   # (pressed in for a moment, then _process hands over)
				canvas.queue_redraw()
		elif event is InputEventScreenTouch and event.pressed and (sim_rect.has_point(event.position) or pause_rect.has_point(event.position)):
			_sim_pause()
		elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			_sim_pause()
		get_viewport().set_input_as_handled()
		return
	if intro != null:
		# any tap, click, key or controller button skips the entrance (the match then starts, once)
		if (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed():
			intro.skip()
			_end_intro()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		var pos: Vector2 = event.position
		if event.pressed:
			if pause_rect.has_point(pos) and flow.phase != MatchFlow.Phase.FINAL:
				_pause()
			elif goal_show.active():
				_skip_goal()   # (a tap during a goal never passes, shoots or dives)
			elif flow.phase == MatchFlow.Phase.ATTACK and not aim.active \
					and calls.press(pos, flow.play) != "":
				pass   # (the call strip took it)
			else:
				_press(pos, event.index)
		elif aim.active and event.index == aim.index:
			if event.canceled:
				aim.cancel()   # (the system took the finger: nothing thrown, nothing passed)
			else:
				if aim.stick:
					stick.drag(pos)
					_stick_aim(flow.play)   # (the shot goes where the knob was let go, from where he is now)
				_release()
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and aim.active and event.index == aim.index:
		if aim.stick:
			stick.drag(event.position)
		else:
			aim.now = event.position
		get_viewport().set_input_as_handled()

func _press(pos: Vector2, index: int) -> void:
	if kick_hold > 0.0 and flow.phase in [MatchFlow.Phase.ATTACK, MatchFlow.Phase.DEFENSE]:
		kick_hold = 0.0   # (a shootout kick's intro: a tap gets on with it, and does nothing else)
		return
	match flow.phase:
		MatchFlow.Phase.SPRINT:
			if sprint and sprint.started() and not sprint.done:
				sprint.tap()
				Sfx.play("stroke", 1.0 + randf() * 0.2, -4.0)
		MatchFlow.Phase.ATTACK:
			# Only a touch that comes down on the shooting stick (while it's up) can shoot: it's the
			# stick's from here on, wherever the finger goes, and the throw happens on release once
			# we have the ball. Anywhere else it's a tap to pass and nothing more: a pull on the
			# water, a player, the deck never shoots (_release), and never becomes the stick's.
			if aim.active or flow.play.over:
				return
			if stick.hit(pos) and _stick_ready(flow.play):
				aim.begin(index, pos, true)
				stick.take(pos)
			else:
				_touch_pass(flow.play, pos)   # (on the way down: no waiting for the finger to lift)
		MatchFlow.Phase.DEFENSE:
			# you're the keeper: as he winds up or once he's shot, a tap is your dive: the goal
			# opening blocks the middle, the top left jumps LEFT, the bottom right jumps RIGHT
			# (KeeperDive.zone_at; he tracks the ball by himself until then, and never dives for you).
			# Otherwise a tap on CALL DROP, bottom right, calls your drop (FormationBar).
			if flow.can_dive():
				flow.dive_side(_dive_zone(pos))
				Sfx.play("splash", 1.3, -6.0)
			else:
				fbar.press(pos, flow)
		MatchFlow.Phase.BREAK:
			if flow.shootout_break():
				if so_card == null:
					so_card = _new_card()
				match so_card.tap(pos):
					"start":
						_start_shootout()
					"skip":
						Sfx.play("click")
				return
			if halftime.tap(pos, flow):
				return   # the adjustment: Q3 waits while it's open
			Sfx.play("click")
			flow.break_done()
		MatchFlow.Phase.FINAL:
			if results != null and not results.ready():
				return
			for b in buttons:
				if (b[0] as Rect2).has_point(pos):
					Sfx.play("click")
					(b[2] as Callable).call()

func _release() -> void:
	var p := flow.play
	if p == null or flow.phase != MatchFlow.Phase.ATTACK:
		aim.cancel()
		return
	if aim.stick:
		if aim.long_enough() and p.can_throw():
			_pull_to_shoot(p)
		elif stick.travel < AimGuide.TAP_SLOP and AimGuide.tap_mate(view, p, aim.start) != null:
			_tap_to_pass(p, aim.start)   # (a tap on a teammate swimming under the stick: his pass)
	elif aim.is_tap():
		_tap_to_pass(p, aim.start)
	aim.cancel()

## The shooting stick is up while you've the ball to shoot with (Play.can_throw) or your pass is on
## its way to one of yours (catch and shoot: the throw goes on release, once he has it). Down,
## it's nothing: a touch there is a touch on the water.
func _stick_ready(p: Play) -> bool:
	return p != null and flow.phase == MatchFlow.Phase.ATTACK and not p.over and not autoplay and not sim \
		and (p.can_throw() or (p.ball.state == Ball.State.PASS and p.ball.receiver != null and p.attackers.has(p.ball.receiver)))

## The stick's knob, as a slingshot pull from wherever the shooter is now (AimGuide.stick_at).
## The play's over (a steal, a whistle): the stick lets go and nothing's thrown.
func _stick_aim(p: Play) -> void:
	if not aim.stick:
		return
	if p == null or p.over or flow.phase != MatchFlow.Phase.ATTACK:
		aim.cancel()
	elif p.holder != null and p.holder.side == Swimmer.Side.US:
		aim.stick_at(p.holder, ShotStick.target(p.holder.pos, stick.knob))

## A tap on a teammate passes to him; anywhere else in the pool, to that spot. Off the water, it
## does nothing.
func _tap_to_pass(p: Play, pos: Vector2) -> void:
	var mate := AimGuide.tap_mate(view, p, pos)
	var spot = AimGuide.tap_spot(view, pos)
	if mate != null and p.pass_to(mate):
		spot = p.ball.to
	elif spot == null or not p.pass_at(spot):
		return
	aim.show_mark(spot, t)

## A touch on the water: a pass, now, if you've the ball to pass with; your pass still in the air,
## it's held for the catch (PASS_BUFFER). One touch is one pass at most, never two.
func _touch_pass(p: Play, pos: Vector2) -> void:
	if p.can_throw():
		var mate := AimGuide.tap_mate(view, p, pos)
		var spot = AimGuide.tap_spot(view, pos)
		var had := p.holder
		_tap_to_pass(p, pos)
		if p.holder != had:
			last_throw_t = t
			pass_held = {}
			if mate == null and spot != null:
				passfx.tapped(spot, true)
		return
	if not _can_hold(p) or t - last_throw_t < PASS_DEBOUNCE:
		return
	if p.ball.state == Ball.State.PASS and (1.0 - p.ball.t) * p.ball.dur > PASS_BUFFER:
		return   # (too early to be meant for the catch: dropped now, not shown held and then lost)
	var mate := AimGuide.tap_mate(view, p, pos)
	if mate != null and mate == p.ball.receiver:
		return   # (a tap on the man it's going to: there's nothing more to throw)
	var spot = AimGuide.tap_spot(view, pos) if mate == null else null
	if mate == null and spot == null:
		return
	pass_held = {"mate": mate, "spot": spot, "t": t}   # (the latest tap wins: still only one pass)
	passfx.tapped(spot if spot != null else mate.pos, false, mate)   # (it's taken: you see it under your thumb)

## Your own pass is in the air to one of yours (or just down beside him, his to gather: Play.soft_land):
## a tap now can be held for his catch.
func _can_hold(p: Play) -> bool:
	if p == null or p.over or p.ball.receiver == null or not p.attackers.has(p.ball.receiver):
		return false
	if p.ball.state == Ball.State.LOOSE:
		return p.soft_land
	return p.ball.state == Ball.State.PASS and p.ball.passer != null and p.ball.passer.side == Swimmer.Side.US

## The held tap (_touch_pass), the moment he has the ball: thrown as the tap it was, at the same
## teammate (wherever he's got to) or the same spot. Gone if it's held too long, the ball's picked
## off or knocked loose, or the whistle goes.
func _throw_held(p: Play) -> void:
	if pass_held.is_empty():
		return
	var live := p.ball.state == Ball.State.PASS or p.can_throw() or (p.ball.state == Ball.State.LOOSE and p.soft_land)
	if t - float(pass_held.t) > PASS_BUFFER or p.over or not live:
		pass_held = {}
		return
	if not p.can_throw():
		return   # (still in the air)
	var held := pass_held
	pass_held = {}
	var mate: Swimmer = held.mate
	var at: Vector2
	if mate != null:
		if mate == p.holder or mate.out:
			return
		at = view.cine * (view.to_screen(mate.pos) + Vector2(0, PoolArt.ps(-5)))   # (where a tap on him is now: AimGuide.tap_mate)
	else:
		at = view.cine * view.to_screen(held.spot)
	var had := p.holder
	_tap_to_pass(p, at)
	if p.holder != had:
		last_throw_t = t

## A pass just left the hand (either side's): the ripple off it, the ring snapping onto your man,
## the release and a soft swish in the air (a long ball a touch lower and louder).
func _pass_thrown() -> void:
	var p := flow.play
	if p == null or p.ball.state != Ball.State.PASS:
		if not sim:
			Sfx.play("stroke", 1.3, -6.0)
		return
	var ours := p.ball.passer != null and p.ball.passer.side == Swimmer.Side.US
	passfx.released(p.ball, ours and flow.phase == MatchFlow.Phase.ATTACK and not sim)
	if sim:
		return   # (SIM: the small sounds would chatter at speed)
	var dist := p.ball.from.distance_to(p.ball.to)
	Sfx.play("stroke", clampf(1.42 - dist * 0.015, 1.15, 1.4), -6.0)
	Sfx.play("swish", clampf(1.15 - dist * 0.012, 0.85, 1.1), -9.0 if PassFx.is_long(p.ball) else -14.0)

## A catch: off a pass, his catch's ripple and pop, and a touch that climbs a little with each
## catch in a run (PassFx.chain): passing rhythm you can hear. A ball picked up off the water
## is just the touch.
func _pass_caught(e: Dictionary) -> void:
	var p := flow.play
	var s: Swimmer = null
	if p != null:
		for a in p.attackers:   # (the catcher by his spot: he may already have let a catch and shoot go)
			if a.tag == String(e.get("tag", "")):
				s = a
	if not (bool(e.get("pass", false)) or bool(e.get("gather", false))) or s == null:
		if not sim:
			Sfx.play("touch", 1.1, -8.0)
		return
	var run := passfx.caught(s)
	if sim:
		return
	Sfx.play("touch", 1.1 + 0.035 * mini(run - 1, 4), -8.0)
	if passfx.last_long:
		Sfx.play("splash", 1.7, -15.0)   # (a long ball comes in with a little more water)
		if s.side == Swimmer.Side.US:
			view.shake = maxf(view.shake, PassFx.LONG_BUMP)   # (a one-pixel thump; none under Reduce Motion)
	if run >= 3:
		Sfx.play("score_tick", 1.0 + 0.05 * mini(run - 3, 4), -18.0)
	if s.side == Swimmer.Side.US:
		_vibrate(6)

## A pull that lands in the goal shoots; a pull aimed anywhere else throws nothing.
func _pull_to_shoot(p: Play) -> void:
	p.shoot_at(aim.target(p.holder), aim.power(p.holder))

func _pause() -> void:
	paused = true
	ClockCountdown.silence()
	aim.cancel()
	calls.open = false
	var opts: Array = [
		["RESUME", func(): paused = false, "primary"],
		["SIM", _start_sim],
		_quit_button(),
	]
	if bool(Game.settings.get("dev_mode", false)):   # Developer Mode: the scoreboard's tiers, on the spot
		opts.insert(1, ["BOARD %d" % Scoreboard.tier(), func():
			cycle_board()
			_pause.call_deferred()])
		if not stand_style.is_empty():   # ...and the Crowd Atmosphere levels
			opts.insert(2, ["CROWD %d" % int(stand_style.lv), func():
				cycle_crowd()
				_pause.call_deferred()])
	_add_challenges(PauseMenu.open("PAUSED", _pause_info(), opts))

## A career game's pause menus: each coaching challenge riding on it and where it stands (ChallengeArt),
## on its own under the popup (the two centred together).
func _add_challenges(layer: Control) -> void:
	if not career or Game.career == null or layer == null:
		return
	var card := ChallengeArt.live_card(Game.career, flow.state)
	if card == null:
		return
	var center: Control = layer.get_child(1)
	var pop: Control = center.get_child(0)
	var col := UI.vbox(10)
	col.name = "PauseColumn"
	center.remove_child(pop)
	col.add_child(pop)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(card)
	center.add_child(col)

## Developer Mode: the next scoreboard tier for the rest of the session (Scoreboard.override,
## never saved). Only the drawing changes: the match, its clocks and its score carry on as they were.
func cycle_board() -> void:
	if not bool(Game.settings.get("dev_mode", false)):
		return
	Scoreboard.override = Scoreboard.tier() % Scoreboard.TOP + 1
	Game.toast("SCOREBOARD: TIER %d %s" % [Scoreboard.override, Scoreboard.NAMES[Scoreboard.override - 1]], UI.GOLD)

## Developer Mode: the next Crowd Atmosphere level in this match (CrowdArt.override, never saved,
## nothing owned). The same seats for the same level: only the stands' picture changes. The
## entrance shares the dict, so it follows.
func cycle_crowd() -> void:
	if not bool(Game.settings.get("dev_mode", false)) or stand_style.is_empty():
		return
	CrowdArt.override = int(stand_style.lv) % CrowdArt.TOP + 1
	var st := CrowdArt.style(CrowdArt.override, stand_style.home, stand_style.away, bool(stand_style.neutral), crowd, bool(stand_style.calm),
		1 if bool(stand_style.big) else 0, crowd_seed)
	stand_style.merge(st, true)
	Game.toast("CROWD: LEVEL %d %s" % [CrowdArt.override, CrowdArt.NAMES[CrowdArt.override - 1]], UI.GOLD)

## The pause menu's mini scoreboard: both sides, the score, the quarter and the clock.
func _pause_info() -> Dictionary:
	var st: MatchState = flow.state
	return {"us": flow.us, "them": flow.them, "score": st.score, "q": st.quarter, "clock": st.clock_text(),
		"shoot": st.in_shootout, "so": st.shootout}

func _score_line() -> String:
	return "%s %d - %d %s" % [Colleges.short_name(flow.us), flow.state.score[0], flow.state.score[1], Colleges.short_name(flow.them)]

## The pause menu's last button: SIM TO END in a career, QUIT MATCH otherwise.
func _quit_button() -> Array:
	if career:
		return ["SIM TO END", _sim_to_end, "danger"]
	return ["QUIT MATCH", func():
		Sfx.crowd(0.0)
		Game.goto(exit_to)]

## Career: SIM TO END asks first (the match stays paused, untouched, while it's up).
func _sim_to_end() -> void:
	paused = true
	Game.dialog("SIM TO END?", "Are you sure you want to simulate the rest of this game? You will not be able to return to gameplay once the simulation begins.", [
		["CANCEL", _sim_to_end_cancel, "primary"],
		["SIM TO END", _sim_to_end_now, "danger"]], "danger")

## CANCEL: back to the pause menu it came from, nothing changed.
func _sim_to_end_cancel() -> void:
	if sim_ends > 0:
		return
	paused = false   # (only so the menu can open again: no frame runs in between)
	if sim:
		_sim_pause()
	else:
		_pause()

## SIM TO END confirmed: the rest of the match worked out at once (SimFinish: the scoring engine's
## numbers for the time left, from exactly where the match is: score, clocks, possession, fouls,
## exclusions, the box score, nothing reset), then the final whistle in the same call: the
## full-time panel and the career's postgame, as a played game. No frames of play, no loading
## screen, no win celebration in between. Once.
func _sim_to_end_now() -> void:
	if sim_ends > 0 or handed_over:
		return
	if flow.phase == MatchFlow.Phase.FINAL:
		paused = false   # (already over: the result stands)
		return
	var t0 := Time.get_ticks_usec()
	sim_ends += 1
	if sim:
		_end_sim()
	_settle_for_sim_end()
	aim.cancel()
	calls.open = false
	halftime.open = false
	SimFinish.run(flow, neutral_site, flow.rng.randi())
	paused = false
	_frame(0.0)   # full time: _enter_phase puts the results up
	sim_end_ms = (Time.get_ticks_usec() - t0) / 1000.0
	canvas.queue_redraw()

## Before SIM TO END: whatever has already happened is counted, the way the next frames would
## have (a goal under its show, a possession's end held for its banner, their penalty's
## result): the box score and score SimFinish carries on from are the whole of the match so far.
## A possession still live is cut where it is (what it did stands; the rest is SimFinish's).
func _settle_for_sim_end() -> void:
	_end_goal_show()
	so_card = null
	kick_hold = 0.0
	if flow.play != null and (end_timer >= 0.0 or flow.play.over):
		end_timer = -1.0
		if flow.phase == MatchFlow.Phase.ATTACK:
			flow.attack_done()
		elif flow.phase == MatchFlow.Phase.DEFENSE:
			flow.defense_done()

## Career: hand the box score to the career and show the game summary (once).
func _to_career() -> void:
	if handed_over:
		return
	handed_over = true
	Sfx.crowd(0.0)
	var c := Game.career
	c.last_summary = c.finish_my_game(flow.state.box(flow.us, flow.them))
	Game.save_career()
	Game.goto("game_summary")

# ------------------------------------------------------------------ LIVE SIM
## A real frame of SIM: the match on at sim_rate, in fixed SIM_STEP steps (the speed eased
## towards _sim_target; never more than SIM_MAX_STEPS or SIM_BUDGET_MS a frame, and a device that
## can't keep up backs the speed off by itself), then what SIM does by itself between steps.
func _sim_process(dt: float) -> void:
	dt = minf(dt, 0.1)   # (a hitch is never paid back as a burst)
	sim_t += dt
	sim_real += dt
	sim_in = maxf(0.0, sim_in - dt / SIM_IN)
	var target := _sim_target()
	var k := SIM_EASE_DOWN if target < sim_rate else SIM_EASE_UP
	sim_rate = lerpf(sim_rate, target, 1.0 - exp(-k * dt))
	if absf(sim_rate - target) < 0.05:
		sim_rate = target
	sim_acc += dt * sim_rate
	var t0 := Time.get_ticks_usec()
	var n := 0
	while sim and not paused and sim_acc >= SIM_STEP and n < SIM_MAX_STEPS:
		_frame(SIM_STEP)
		sim_acc -= SIM_STEP
		n += 1
		sim_steps += 1
		if (Time.get_ticks_usec() - t0) > SIM_BUDGET_MS * 1500.0:
			break   # (well over budget: the frame goes out now)
	sim_acc = minf(sim_acc, SIM_STEP)   # (what didn't fit is dropped, not owed)
	if sim and flow.phase == MatchFlow.Phase.FINAL:
		_frame(0.0)   # full time in the last step: SIM ends now, not a frame later (_enter_phase)
	if n >= 4:
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		if ms > SIM_BUDGET_MS:
			sim_cap = maxf(SIM_SPEED_MIN, sim_cap - 0.5)
		elif ms < SIM_BUDGET_MS * 0.4:
			sim_cap = minf(SIM_SPEED, sim_cap + dt)
	if not sim:
		return
	# JUMP IN pressed: a moment showing pressed in, then control comes back (RETURN TO GAME)
	if jump_down > 0.0:
		jump_down -= dt
		if jump_down <= 0.0:
			jump_down = 0.0
			_sim_return_now()
			if not sim:
				return
	# a quarter break: its card for a moment, then on (the halftime adjustment stays yours to make
	# only when you're playing)
	if flow.phase == MatchFlow.Phase.BREAK:
		sim_break_t += dt
		halftime.open = false
		if sim_break_t >= SIM_BREAK and not sim_return:
			sim_break_t = 0.0
			flow.break_done()
	else:
		sim_break_t = 0.0
	if sim_return and _sim_safe():
		_end_sim()
	canvas.queue_redraw()

## How fast SIM wants to run now (x normal): a goal's show slowly enough to see it, a shot and the
## whistle after a possession a little slower, everything else flat out. RETURN TO GAME on its way:
## normal speed until it hands over.
func _sim_target() -> float:
	if sim_return:
		return 1.0
	if goal_show.active():
		return SIM_GOAL
	var top := sim_cap
	match flow.phase:
		MatchFlow.Phase.ATTACK, MatchFlow.Phase.DEFENSE:
			var p := flow.play
			if p != null:
				if p.ball.state == Ball.State.SHOT or flow.duel != null or bool(flow.opp_plan.get("shot", false)):
					return minf(SIM_SHOT, top)
				if p.over or end_timer >= 0.0 or kick_hold > 0.0:
					return minf(SIM_HOLD, top)
		MatchFlow.Phase.SPRINT:
			if sprint_end >= 0.0:
				return minf(SIM_HOLD, top)
		MatchFlow.Phase.BREAK:
			return 1.0
	return top

## The pause menu's SIM: from exactly where the match is, the computer takes your side and the
## broadcast starts. The score, the clocks, the possession, everybody's place: all as they were.
func _start_sim() -> void:
	paused = false
	if flow.phase == MatchFlow.Phase.FINAL or sim:
		return
	sim = true
	sim_runs += 1
	sim_return = false
	sim_rate = 1.0   # (from normal speed: the tape spins up)
	sim_acc = 0.0
	sim_in = 1.0
	sim_t = 0.0
	sim_break_t = 0.0
	aim.cancel()
	calls.open = false
	halftime.open = false
	flow.set_sim(true)
	sim_keeper = _sim_keeper_skill()
	flow.auto_keeper = sim_keeper
	sim_sprint = MatchFlow.sprint_speed_of(flow.us, bot_rng)
	Sfx.play("card", 1.3, -6.0)

## The pointing hand over JUMP IN (the match canvas takes no mouse itself, so it's set by hand).
func _jump_cursor(on: bool) -> void:
	if on != jump_hand:
		jump_hand = on
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if on else Input.CURSOR_ARROW)

func _exit_tree() -> void:
	_jump_cursor(false)
	ClockCountdown.silence()   # (a buzzer never rings on into the menus)
	Attributes.scouted.clear()   # (the secret scouted-drop boost never outlives the match)

## SIM off (RETURN TO GAME once it's safe, or full time): your side's yours again, at normal
## speed, the HUD and controls back, from wherever the match got to.
func _end_sim() -> void:
	_jump_cursor(false)
	jump_down = 0.0
	if not sim:
		return
	sim = false
	sim_return = false
	sim_rate = 1.0
	sim_acc = 0.0
	flow.set_sim(false)
	flow.auto_keeper = duel_skill if autoplay else -1.0
	aim.cancel()

## Your keeper's dive timing on the bot: his own Lunge Speed (his reactions, Hot / Cold and all),
## about the tests' even 0.5 for an average keeper. His saves are still his attributes' (KeeperDuel).
func _sim_keeper_skill() -> float:
	return clampf(0.35 + 0.3 * Attributes.keeper_skill(flow.us.keeper(), "lun"), 0.3, 0.7)

## Can control come back now? Only with the ball live and nothing in the air or being settled:
## never during a goal's show, a whistle's hold, a shot or its wind-up, a penalty's duel, or a
## sprint already under way. A break (the shootout's line-up too) and the sprint's countdown are fine.
func _sim_safe() -> bool:
	if goal_show.active() or end_timer >= 0.0:
		return false
	match flow.phase:
		MatchFlow.Phase.ATTACK, MatchFlow.Phase.DEFENSE:
			var p := flow.play
			return p != null and not p.over and flow.duel == null and p.ball.state != Ball.State.SHOT \
				and not bool(flow.opp_plan.get("shot", false)) and flow.keeper_anim == null
		MatchFlow.Phase.SPRINT:
			return sprint != null and not sprint.started()
		MatchFlow.Phase.BREAK, MatchFlow.Phase.FINAL:
			return true
	return false

## SIM's own pause: carry on watching, take your team back, or the usual way out.
func _sim_pause() -> void:
	if paused or not sim:
		return
	paused = true
	ClockCountdown.silence()
	var info := _pause_info()
	info["no_clock"] = true   # (SIM PAUSED's board: the crests and the score only; the HUD keeps its clock)
	_add_challenges(PauseMenu.open("SIM PAUSED", info, [
		["CONTINUE SIM", func(): paused = false, "primary"],
		["RETURN TO GAME", _sim_return_now],
		_quit_button(),
	], true))

## RETURN TO GAME: control back now if it's safe, otherwise at the next safe moment (normal speed
## until then: _sim_target).
func _sim_return_now() -> void:
	paused = false
	if not sim:
		return
	sim_return = true
	if _sim_safe():
		_end_sim()

## The speed SIM has managed so far: match seconds a real second (tests, the report).
func sim_speed() -> float:
	return sim_steps * SIM_STEP / sim_real if sim_real > 0.0 else 0.0

## The broadcast look, over everything and kept faint: a dark edge, light scanlines, the tag in
## the corner (SIM, ▶▶ at speed / ▶ slowed down, the speed) with the PAUSE control beside it, and
## the TV coming on at the start.
func _draw_sim(ci: Control, size: Vector2) -> void:
	# the screen edge, a few pixels darker
	for i in 6:
		ci.draw_rect(Rect2(i, i, size.x - 2 * i, size.y - 2 * i), Color(0.0, 0.02, 0.08, 0.16 * (1.0 - i / 6.0)), false, 1.0)
	# scanlines: one dark row in three
	var y := 1.0
	var line := Color(0.0, 0.0, 0.05, 0.045)
	while y < size.y:
		ci.draw_rect(Rect2(0, y, size.x, 1), line)
		y += 3.0
	var ins := _insets()
	# the tag, bottom left (where your man's tag is in play): SIM and the fast-forward arrows (they
	# chase at speed; one, still, slowed down)
	var fast := sim_rate >= SIM_HOLD - 0.01 and not sim_return
	var word := "RETURNING" if sim_return else "SIM"
	var tw := UI.text_width(word, 8, "caps")
	var tag := Rect2(ins.x + 4, size.y - 17 - _lift(4.0), tw + (UI.text_width("%dX" % roundi(sim_rate), 8, "caps") + 28 if fast else 21), 13)
	ci.draw_rect(tag, Color(Hud.PANEL_BG, 0.9))
	ci.draw_rect(tag, Color(UI.BORDER, 0.85), false, 1.0)
	var dot := Color(UI.BAD, 1.0 if int(sim_t * 2.0) % 2 == 0 else 0.45)   # (the broadcast light)
	ci.draw_rect(Rect2(tag.position + Vector2(4, 5), Vector2(3, 3)), dot)
	UI.text(ci, tag.position + Vector2(10, 10), word, 8, UI.TEXT, "caps")
	var ax := tag.position.x + 12 + tw
	var ay := tag.position.y + 3
	var arrows := 2 if fast else 1
	for i in arrows:
		var lit := not fast or int(sim_t * 8.0) % 2 == i
		var c := Color(UI.GOLD, 1.0 if lit else 0.5)
		var x0 := ax + i * 5
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x0, ay), Vector2(x0 + 5, ay + 3.5), Vector2(x0, ay + 7)]), c)
	if fast:
		UI.text(ci, Vector2(ax + 12, tag.position.y + 10), "%dX" % roundi(sim_rate), 8, UI.DIM, "caps")
	# PAUSE, where the pause button always is (the same chunky little panel)
	if flow.phase != MatchFlow.Phase.FINAL:
		var pw := UI.text_width("PAUSE", 8, "caps") + 10
		sim_rect = Rect2(size.x - ins.y - 4 - pw, 3 + _drop(3.0), pw, 19)
		ci.draw_rect(sim_rect, UI.PANEL)
		ci.draw_rect(sim_rect, UI.BORDER, false, 1.0)
		UI.text(ci, sim_rect.position + Vector2(5, 13), "PAUSE", 8, UI.TEXT, "caps")
	# JUMP IN, bottom right (opposite the tag): your team back from this very moment. Gone once
	# it's been pressed (the tag reads RETURNING until control is safely handed over).
	jump_rect = Rect2()
	if flow.phase != MatchFlow.Phase.FINAL and not sim_return:
		var tw2 := UI.text_width("JUMP IN", 8, "caps")
		var jw := tw2 + 26   # (room for the chevron)
		jump_rect = Rect2(size.x - ins.y - 7 - jw, size.y - 28 - _lift(7.0), jw, 21)
		var hover := jump_rect.has_point(ci.get_local_mouse_position())
		_jump_cursor(hover)
		# a soft pulse around it (it's the one thing on the broadcast you can press)
		var pulse := 0.5 + 0.5 * sin(sim_t * 4.0)
		if jump_down <= 0.0:
			for i in 2:
				var g := jump_rect.grow(2 + i)
				ci.draw_rect(g, Color(UI.GOLD, (0.45 - 0.2 * i) * (0.35 + 0.65 * pulse)), false, 1.0)
		var mode := "down" if jump_down > 0.0 else ("hover" if hover else "normal")
		var face := Deck.button_face(ci, jump_rect, UI.GOLD, UI.INK, mode)
		var tx := face.position.x + 7
		UI.text(ci, Vector2(tx, face.position.y + 14), "JUMP IN", 8, UI.INK, "caps")
		# the chevron, nudging right on hover (PLAY GAME's >)
		var cx := tx + tw2 + 5 + (1.0 if hover else 0.0)
		var cy := face.position.y + 6
		ci.draw_colored_polygon(PackedVector2Array([Vector2(cx, cy), Vector2(cx + 5, cy + 4.5), Vector2(cx, cy + 9)]), UI.INK)
	else:
		_jump_cursor(false)
	# the TV coming on: a bright line that opens into the picture
	if sim_in > 0.0:
		var u := 1.0 - sim_in
		var open := size.y * u * u
		var top := (size.y - open) * 0.5
		var cover := Color(0.0, 0.02, 0.06, 0.85 * sim_in)
		ci.draw_rect(Rect2(0, 0, size.x, top), cover)
		ci.draw_rect(Rect2(0, top + open, size.x, size.y - top - open), cover)
		ci.draw_rect(Rect2(0, top - 1, size.x, 1), Color(1, 1, 1, 0.7 * sim_in))
		ci.draw_rect(Rect2(0, top + open, size.x, 1), Color(1, 1, 1, 0.7 * sim_in))

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if not paused and flow.phase in [MatchFlow.Phase.ATTACK, MatchFlow.Phase.DEFENSE] and not autoplay:
			if sim:
				_sim_pause()
			else:
				_pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and not paused and not Game.dialog_open():
		if flow.phase == MatchFlow.Phase.FINAL:
			# the game is over: Back means "continue", never "forfeit"
			if career:
				_to_career()
			else:
				Game.goto(exit_to)
		elif sim:
			_sim_pause()
		else:
			_pause()

# ------------------------------------------------------------------ drawing
func _draw_all(ci: Control) -> void:
	var size := ci.get_viewport_rect().size
	if intro != null:
		intro.draw(ci, size)
		return
	if not stand_style.is_empty():
		stand_style["close"] = flow.state.quarter >= 4 and absi(int(flow.state.score[0]) - int(flow.state.score[1])) <= 1
	# the world layer, through the 6 on 5 push in (ManUpCam: one transform, the identity at rest);
	# the HUD after it is drawn straight
	ci.draw_set_transform_matrix(view.cine)
	PoolArt.draw_pool(ci, view, t, view.draw_size(), excite, pool, crowd, _net(), stand_style, arena)
	goal_fx.draw_world(ci, view)   # (the celebration's poppers, rockets and ripples: under the swimmers)
	var bodies: Array[Swimmer] = []
	if flow.phase == MatchFlow.Phase.SPRINT and sprint:
		bodies = sprint.bodies()
	elif flow.play != null:
		bodies = flow.play.bodies()
	bodies.sort_custom(func(a: Swimmer, b: Swimmer): return a.pos.y < b.pos.y)
	var p: Play = flow.play if flow.phase == MatchFlow.Phase.ATTACK else null
	var dp: Play = flow.play if flow.phase == MatchFlow.Phase.DEFENSE else null
	if dp != null:
		DefenseView.draw_under(ci, view, dp, t)
	if p != null and p.can_throw() and not sim:
		for a in p.attackers:
			if a != p.holder and (p.openness(a) > 1.8 and Geo.range_to_goal(a.pos) < 9.0 \
					or p.center_entry(p.holder.pos, a) == "open"):   # (the centre, his guard on the other side)
				PoolArt.draw_ring(ci, view, a, UI.GOOD)
	if p != null and p.ball.state == Ball.State.PASS and p.ball.receiver != null:
		PoolArt.draw_ring(ci, view, p.ball.receiver, UI.GOLD)
	passfx.draw_under(ci, view)
	var lp: Play = p if p != null else dp   # either side's catch and shoot shows
	var glow := lp.catch_glow() if lp != null else 0.0
	if glow > 0.0:
		PoolArt.draw_catch_ring(ci, view, lp.holder, glow)
	for s in bodies:
		HotFire.draw_under(ci, view, s, t)   # (a VERY HOT man's spark ring, under him: HotFire)
		PoolArt.draw_body(ci, view, s, _cap(s), _trim(s), _design(s))
		HotFire.draw_over(ci, view, s, t)
	goal_show.draw_world(ci, view)
	passfx.draw_over(ci, view)
	if lp != null:
		PoolArt.draw_release_ring(ci, view, lp.release_by, lp.release_t)
	if flow.phase == MatchFlow.Phase.SPRINT and sprint:
		if not sprint.done:
			PoolArt.draw_ball(ci, view, _sprint_ball())
	elif flow.play != null:
		PoolArt.draw_shot_power(ci, view, flow.play.ball)
		PoolArt.draw_shot_fx(ci, view, flow.play.ball)
		HotFire.draw_ball_fire(ci, view, flow.play.ball, t, flow.play.holder)
		PassFx.draw_trail(ci, view, flow.play.ball)
		PoolArt.draw_ball(ci, view, flow.play.ball, t)
		PoolArt.draw_net_splash(ci, view, flow.play.ball)
		bar_show.draw_world(ci, view)
		if glow > 0.0:
			PoolArt.draw_catch_glow(ci, view, flow.play.ball, glow)
	if p != null:
		if p.holder != null and p.holder.side == Swimmer.Side.US and not p.over and not sim:
			PoolArt.draw_holder_marker(ci, view, p.holder, t)
		aim.draw(ci, view, p, t)
	if dp != null:
		DefenseView.draw_over(ci, view, dp, flow.duel, t)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	pfx.draw(ci, size, view.push * pfx.pivot, t)   # (a penalty's bars, vignette, speed lines, flash: under the HUD)
	goal_fx.draw(ci, size, view)   # (the celebration over the goal: over everything, the HUD aside)
	_draw_hud(ci, size)
	if sim:
		_draw_sim(ci, size)

## A goal's ball in the net, for drawing the net give (PoolArt.draw_pool).
func _net() -> Dictionary:
	var b: Ball = flow.play.ball if flow.play != null else null
	if b == null or not b.in_net():
		return {}
	var out := {"x": b.net_line, "y": b.pos.y, "t": b.net_t}
	if b.bar_t >= 0.0:
		out["in_t"] = b.bar_t           # off the frame: the net snaps where it came in, too
		out["in_y"] = (b.bar.at as Vector3).y
	return out

## The ball hit the back of the net: a thump, and a tap of the phone for your goals.
func _net_hit(ours: bool) -> void:
	Sfx.play("splash", 0.7, 1.5)
	Sfx.play("touch", 0.8, -3.0 if ours else -9.0)
	view.shake = maxf(view.shake, 0.6)   # a jolt as the net takes it
	if ours:
		_vibrate(25)

func _sprint_ball() -> Ball:
	var b := Ball.new()
	b.pos = sprint.ball
	b.z = 0.0
	return b

## Is this swimmer on your team? In a Play, Side.US is whoever attacks, so while you defend
## it's the other way round.
func _ours(s: Swimmer) -> bool:
	var flipped := flow.phase == MatchFlow.Phase.DEFENSE and flow.play != null and flow.play.defending
	return (s.side == Swimmer.Side.US) != flipped

func _cap(s: Swimmer) -> Color:
	if s.keeper:
		return PoolArt.CAP_KEEPER
	return _us_cap() if _ours(s) else flow.them.cap_against(_us_cap())

func _trim(s: Swimmer) -> Color:
	if _ours(s):
		return Caps.trim_color(Caps.selected(), flow.us.c1)
	return flow.them.trim_against(_us_cap())

## Your caps' colour (white, or your design's); theirs is picked to stand out from it.
func _us_cap() -> Color:
	return Caps.base_color(Caps.selected(), US_CAP)

## Your team wears your cap design (keepers stay in red).
func _design(s: Swimmer) -> String:
	return Caps.selected() if (_ours(s) and not s.keeper) else ""

## The bottom-left tag's man: Play.holder's player, whichever side he's on (their man on the
## ball while you defend, a keeper only once he has it). While nobody has it (a pass, a shot, a
## loose ball) the last man to hold it this possession stays up; a new possession starts clean.
## `_tag_room`: the widest tag this possession could show (its attackers, its keeper), so CALL
## DROP keeps one place while the ball moves.
var _tag_play: Play = null
var _tag_player: PoloPlayer = null
var _tag_room := 0.0

func _tag_holder(p: Play) -> PoloPlayer:
	if p != _tag_play:
		_tag_play = p
		_tag_player = null
		_tag_room = 0.0
		for s in p.attackers:
			_tag_room = maxf(_tag_room, Hud.tag_parts(s.player).size.x)
		if p.keeper != null:
			_tag_room = maxf(_tag_room, Hud.tag_parts(p.keeper.player).size.x)
	if p.holder != null:
		_tag_player = p.holder.player
	return _tag_player

func _draw_hud(ci: Control, size: Vector2) -> void:
	var ins := _insets()
	var tier := Scoreboard.tier()   # (read every frame: Developer Mode can switch it mid-match)
	var board := Hud.scoreboard(ci, size.x, flow.state, flow.us, flow.them, _us_cap(), flow.them.cap_against(_us_cap()),
		flow.them.trim_against(_us_cap()), goal_show.board_fx(), tier, countdown.flash_age(true, int(countdown_ms.call())))
	var under := Scoreboard.below(board)
	pause_rect = Rect2(size.x - ins.y - 24, 3 + _drop(3.0), 20, 19)
	sim_rect = Rect2()
	jump_rect = Rect2()
	if flow.phase != MatchFlow.Phase.FINAL and not sim:
		Hud.pause_button(ci, pause_rect)
	var p: Play = flow.play if flow.phase == MatchFlow.Phase.ATTACK else null
	if p != null:
		calls.layout(stick.area())
		if not sim:
			calls.draw(ci, view, p, t)
		if p.kind != Play.Kind.PENALTY:
			var sc := Scoreboard.shot_clock(ci, tier, board, minf(p.shot_clock, flow.state.clock), countdown.flash_age(false, int(countdown_ms.call())))   # (never more than the game clock has left)
			if p.formation_locked or p.ai_drop >= 0:   # (their defence: PRESS, or its drop once called)
				Hud.formation_tag(ci, Vector2(sc.end.x + 1.0, maxf(under, sc.end.y + 2.0)), DefenseFormation.NAMES[p.formation])
		if p.man_up > 0.0 and not p.over and not p.perm_on():   # (playing short: no man-up clock)
			Hud.man_up(ci, size.x, p.man_up, false, under)
		var hp := _tag_holder(p)
		if hp != null and not sim:
			Hud.holder_tag(ci, Vector2(ins.x + 3, size.y - 15 - _lift(3.0)), hp)
		if not sim:
			stick.draw(ci, aim.stick)
	var dp: Play = flow.play if flow.phase == MatchFlow.Phase.DEFENSE else null
	if dp != null:
		if dp.kind != Play.Kind.PENALTY:
			Scoreboard.shot_clock(ci, tier, board, minf(dp.shot_clock, flow.state.clock), countdown.flash_age(false, int(countdown_ms.call())))
		if dp.man_up > 0.0 and not dp.over and not dp.perm_on():
			Hud.man_up(ci, size.x, dp.man_up, true, under)
		if not sim:   # (the holder's tag and CALL DROP are controls: SIM plays them)
			var dh := _tag_holder(dp)
			if dh != null:
				Hud.holder_tag(ci, Vector2(ins.x + 3, size.y - 15 - _lift(3.0)), dh)
			if not dp.shootout:   # (a shootout kick: no defence to call)
				fbar.layout(size, ins, ins.x + 3 + _tag_room + 4, _lift(FormationBar.MARGIN))
				fbar.draw(ci, flow, t)
	if flow.phase == MatchFlow.Phase.SPRINT and sprint:
		_draw_sprint_hud(ci, size, under)
	if flow.in_shootout() and not flow.shootout_break():
		_draw_kicks(ci, size)
	_draw_callouts(ci, size, under)
	bar_show.draw(ci, size, view)
	goal_show.draw(ci, size)
	broadcast.board_sweep(ci, board, goal_show)
	broadcast.draw(ci, size, _live(), flow.state)
	Hud.dive_note(ci, size, dive_note, t - dive_note_t, goal_show.note_y() if goal_show.active() else -1.0)
	Hud.roll_note(ci, size, roll_note, t - roll_note_t)
	match flow.phase:
		MatchFlow.Phase.BREAK:
			_draw_break(ci, size)
		MatchFlow.Phase.FINAL:
			_draw_final(ci, size)

func _draw_sprint_hud(ci: Control, size: Vector2, under: float = 25.0) -> void:
	if not sprint.started():
		var n := int(ceilf(sprint.countdown / 0.6))
		Hud.banner(ci, size, str(clampi(n, 1, 3)), UI.TEXT, 1.0, "GET READY TO TAP")
		if career and flow.state.quarter == 1:
			_venue_pill(ci, size, maxf(30.0, under + 2.0))
	elif not sprint.done:
		var pulse := 1.0 if int(t * 8.0) % 2 == 0 else 0.8
		Hud.banner(ci, size, "TAP TAP TAP!", Color(UI.GOLD, pulse), 1.0, "WIN THE SPRINT FOR THE BALL")
		UI.draw_bar(ci, Rect2(size.x / 2 - 40, size.y - 14 - _lift(10.0), 80, 4), sprint.boost / Sprint.MAX_BOOST, UI.GOOD)

## The shootout's kicks: the tracker, bottom centre, and the kick's intro while it holds the ball
## dead.
func _draw_kicks(ci: Control, size: Vector2) -> void:
	var now := {}
	if flow.play != null and not flow.play.over:
		var side := flow.kick_side()
		now = {"side": side, "n": int(flow.state.kicks_taken()[side])}
	ShootoutBoard.tracker(ci, size, flow.state, _so_names(), _so_cols(), now, t, _lift(4.0))
	if kick_hold > 0.0:
		ShootoutBoard.kick_intro(ci, size, kick_now, t - kick_t0)

func _so_names() -> Array:
	return [Scoreboard.abbr(flow.us), Scoreboard.abbr(flow.them)]

func _so_cols() -> Array:
	return [_us_cap(), flow.them.cap_against(_us_cap())]

func _draw_break(ci: Control, size: Vector2) -> void:
	if flow.shootout_break():
		if so_card == null:
			so_card = _new_card()
		so_card.draw(ci, size, flow, [Colleges.short_name(flow.us).to_upper(), Colleges.short_name(flow.them).to_upper()],
			_so_cols(), t, not sim and not autoplay)
		return
	if not flow.state.is_last_quarter():
		var card := Hud.break_card(ci, size, flow.state.quarter, flow.state.score, flow.us, flow.them, "TAP TO CONTINUE", t - break_t0)
		broadcast.comparison(ci, size, card, flow.state)
		if flow.at_halftime() and not sim:
			halftime.draw_button(ci, size, card, flow)
			halftime.draw(ci, size, flow)

## Full time: the pool darkens (the scoreboard stays readable) under the results panel.
func _draw_final(ci: Control, size: Vector2) -> void:
	if results == null:
		return
	ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
	Hud.scoreboard(ci, size.x, flow.state, flow.us, flow.them, _us_cap(), flow.them.cap_against(_us_cap()), flow.them.trim_against(_us_cap()))
	var actions: Array = [["CONTINUE >", _to_career]]
	if not career:
		actions = [["REMATCH", _rematch], ["CONTINUE >", func(): Game.goto(exit_to)]]
	buttons = results.draw(ci, size, flow.state, flow.us, flow.them, actions)

func _rematch() -> void:
	Game.match_cfg["seed"] = randi()
	Game.goto("match", Game.match_cfg)

## A tall screen's zoom (PoolView.base) is drawn at the display's own pixels (DETAIL MODE), so
## the pool's pixel art scales evenly instead of doubling every few pixels in the 480-wide frame.
var _zoom_hires := false

func _zoom_detail() -> void:
	var on := view.base > 1.0
	if on != _zoom_hires:
		_zoom_hires = on
		Game.set_detail(on)

## The safe area's sides (the notch / Dynamic Island): left, right, in screen pixels.
func _insets() -> Vector2:
	var i := UI.safe_insets(get_viewport_rect().size)
	return Vector2(i.x, i.z)

## How far a thing `gap` px off the top edge comes down to clear the safe area's top (an iPad's
## windowed app; 0 on a phone held sideways).
func _drop(gap: float) -> float:
	return maxf(0.0, UI.safe_insets(get_viewport_rect().size).y - gap)

## How far a thing `gap` px off the bottom edge goes up to clear the home indicator (0 when
## the device has none, or it's already clear).
func _lift(gap: float) -> float:
	return maxf(0.0, UI.safe_insets(get_viewport_rect().size).w - gap)

## Career games open with where you're playing: the home team's own pool (its name, the Home
## Waters update), or a neutral site.
func _venue_pill(ci: Control, size: Vector2, y: float = 30.0) -> void:
	var named := String(Game.match_cfg.get("venue", pool.name))
	if named == "":
		Hud.pill(ci, size, "NEUTRAL SITE", UI.ACCENT, y)
		return
	Hud.pill(ci, size, ("HOME  -  " if Game.match_cfg.get("home", true) else "AWAY  -  ") + named.to_upper(), UI.ACCENT, y)

# ------------------------------------------------------------------ your keeper
## A goal past a dive the right way: why it went in, "early" or "late" (KeeperDuel.timing).
func _dive_note(timing: String) -> void:
	dive_note = {"early": "TOO EARLY", "late": "TOO LATE"}.get(timing, "")
	dive_note_t = t

## A tap (mouse or finger, anywhere): CENTRE inside your goal opening, LEFT the top left of the
## screen, RIGHT the bottom right (KeeperDive.zone_at), as you see it.
func _dive_zone(pos: Vector2) -> int:
	return KeeperDive.zone_at(view, pos)

