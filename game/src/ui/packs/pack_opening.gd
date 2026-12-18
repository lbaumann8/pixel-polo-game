class_name PackOpening
extends Control
## THE PACK OPENING (recruit packs): the full-screen show of a pack that's
## ALREADY BOUGHT, SIGNED AND SAVED (RecruitPacks.purchase). It reads the recorded opening and
## only shows it: nothing here makes, changes or pays for a recruit, and every STAR UPGRADE was
## rolled at the purchase, so tapping fast, skipping, closing the game half way or watching it
## again can't change what's in the pack.
##   1 ENTER    the room dims, the pack flies in, turns square, lands with a bounce and floats
##   2 OPEN     swipe across the top strip (it peels with the finger), or tap / Space: a shake,
##              the strip tears off, wrapper bits fly, light comes out of the pack
##   3 RISE     the cards slide up out of the pack, which drops away; the first card comes to the
##              middle, the rest wait face down on the left
##   4 UPGRADE  the card floats face down under its row of five stars (StarUpgradeAnimator: one gold
##              star, four empty) with four taps (UpgradeHud's pips). Each tap (click, touch,
##              Space): the card squashes, a light runs through it, then the next recorded result:
##              a climb (the stars' own animation for that star: TWO to FIVE, each bigger in kind,
##              FIVE the signature) or not (the card gives, the stars dip, a soft tock, the pip
##              goes out). The card never changes colour: the stars carry it. When the taps are
##              used (or five stars is reached) the card turns over: his portrait, name, rating
##              and attributes. Then the next card, and the revealed ones line up on the right.
##   5 SUMMARY  the cards in a row, where they went (INCOMING RECRUITS), and what to do next
## REVEAL NOW shows the current card's result at once, REVEAL ALL every card's, SKIP goes straight
## to the summary: all show the same recorded results. A tap during a tap's animation is kept (one)
## and played straight after, so fast tapping is responsive but never skips a result. Reduce
## motion: no shakes, particles, rings, rays or float; the same steps and sounds, shorter.
## Signals: `action(name)` from the summary's buttons (view, team, again, store); `tapped(i)` when a
## tap of card i has been shown (the caller records it: RecruitPacks.mark_tap); `shown(i)` when
## card i is face up (RecruitPacks.mark_shown); `done` at the summary.

signal action(name: String)
signal tapped(i: int)
signal shown(i: int)
signal done

## Each rating's reveal when the card turns: its length (s, full motion), lift, particles, sound.
const REVEALS := {
	1: {"dur": 0.6, "lift": 3, "parts": 10, "sound": "rv_common"},
	2: {"dur": 0.9, "lift": 5, "parts": 16, "sound": "rv_uncommon"},
	3: {"dur": 1.3, "lift": 6, "parts": 24, "sound": "rv_rare"},
	4: {"dur": 1.8, "lift": 7, "parts": 32, "sound": "rv_epic"},
	5: {"dur": 2.4, "lift": 8, "parts": 44, "sound": "rv_legendary"},
}
const AUDIO := "res://assets/audio/%s.wav"
const SWIPE_MIN := 28.0          # px of horizontal travel that tears the strip
const CARD_GAP := 10.0
const AUTO_NEXT := 2.2           # s a revealed card stays in the middle before the next (or a tap)

var career: Career
var opening: Dictionary
var pack_id := "rookie"
var players: Array = []
var ratings: Array = []          # each card's final rating (recorded)
var steps: Array = []            # each card's recorded upgrade results
var taps: Array = []             # taps shown per card (resumes there)
var cards: Array = []            # RecruitCard
var revealed: Array = []         # bool per card
var stage := ""
var motion := true
var active := -1                 # the card in the middle

var fx_back: PackFx
var fx_front: PackFx
var hud: UpgradeHud
var stars_fx: StarUpgradeAnimator
var pack: PackView
var hint: Label
var skip_btn: Button
var now_btn: Button
var all_btn: Button
var summary: Control
var _gen := 0                    # bumped by SKIP: every running step checks it and stops
var _busy := false
var _queued := 0                 # taps made during a tap's animation (at most one is kept)
var _waiting_next := false       # a revealed card in the middle: a tap moves on
var _drag_from := Vector2.INF
var _float_t := 0.0
var _pack_home := Vector2.ZERO
var _sfx: Array = []

func start(c: Career, o: Dictionary) -> void:
	career = c
	opening = RecruitPacks.normalize(o)
	pack_id = String(o.get("pack", "rookie"))
	players = RecruitPacks.open_players(o)
	ratings = (o.get("cards", []) as Array).map(func(cd): return int(cd.stars))
	steps = (o.get("cards", []) as Array).map(func(cd): return (cd.steps as Array).duplicate())
	taps = (o.get("taps", []) as Array).duplicate()
	revealed = (o.get("shown", []) as Array).map(func(x): return bool(x))
	motion = not Game.reduce_motion()
	_build()
	_enter()

# ------------------------------------------------------------------ the scene
func _build() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	fx_back = PackFx.new()
	fx_back.motion = motion
	add_child(fx_back)
	for i in players.size():
		var cd := RecruitCard.new().setup(players[i], RecruitPacks.stars_after(steps[i], int(taps[i])), career.team() if career != null else null)
		cd.animated = motion
		cd.visible = false
		cd.gui_input.connect(_card_input.bind(i))
		cards.append(cd)
		add_child(cd)
	pack = PackView.new().setup(PackData.pack(pack_id).get("art", "rookie"))
	add_child(pack)
	stars_fx = StarUpgradeAnimator.new()
	stars_fx.name = "Stars"
	stars_fx.motion = motion
	stars_fx.z_index = 3
	stars_fx.visible = false
	add_child(stars_fx)
	stars_fx.attach_back(self, fx_back.get_index() + 1)   # (its veil and ripples: under the cards)
	stars_fx.back.visible = false
	hud = UpgradeHud.new()
	hud.motion = motion
	hud.z_index = 3   # (over the card in the middle, which lifts as it turns)
	hud.visible = false
	add_child(hud)
	fx_front = PackFx.new()
	fx_front.front = true
	fx_front.motion = motion
	fx_front.bubbles = true
	add_child(fx_front)
	hint = UI.label("", 8, UI.TEXT, "caps")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(hint)
	skip_btn = UI.button("SKIP", _skip, "normal", 44, 16)
	add_child(skip_btn)
	now_btn = UI.button("REVEAL NOW", _reveal_now, "normal", 76, 18)
	now_btn.visible = false
	add_child(now_btn)
	all_btn = UI.button("REVEAL ALL", _reveal_all, "primary", 76, 18)
	all_btn.visible = false
	add_child(all_btn)
	_layout()
	get_viewport().size_changed.connect(_layout)

func _sz() -> Vector2:
	return get_viewport_rect().size

func _layout() -> void:
	var sz := _sz()
	var ins := UI.safe_insets(sz)
	skip_btn.position = Vector2(sz.x - ins.z - 50, maxf(4.0, ins.y + 2))
	hint.size = Vector2(sz.x, 10)
	# under the card (a tall phone: near it, never at the far edge), never off the screen
	var by := minf(sz.y - maxf(ins.w, 4.0) - 22, _focus_pos().y + RecruitCard.SIZE.y + 48)
	var shown_btns := [now_btn, all_btn].filter(func(b): return b.visible)
	var total := 0.0
	for b in shown_btns:
		b.reset_size()
		total += b.size.x
	total += 6.0 * maxf(0.0, shown_btns.size() - 1)
	var x := roundf((sz.x - total) / 2.0)
	for b in shown_btns:
		b.position = Vector2(x, by)
		x += b.size.x + 6.0
	hint.position = Vector2(0, (by - 12) if not shown_btns.is_empty() else (sz.y - maxf(ins.w, 4.0) - 16))
	_pack_home = Vector2(roundf((sz.x - PackView.SIZE.x) / 2.0), roundf(sz.y / 2.0 - PackView.SIZE.y / 2.0) - 4)
	if stage in ["focus", "tap", "reveal"] and active >= 0 and not _busy:
		cards[active].position = _focus_pos()
	_place_hud()
	for i in cards.size():
		if stage in ["focus", "tap", "reveal"] and i != active and not _busy:
			cards[i].position = _side_pos(i)

## Where the card being upgraded sits: the middle, a little low (the stars go over it).
func _focus_pos() -> Vector2:
	var sz := _sz()
	return Vector2(roundf((sz.x - RecruitCard.SIZE.x) / 2.0), roundf((sz.y - RecruitCard.SIZE.y) / 2.0) + 2)

## Where card i waits (face down, left, stacked) or rests once revealed (right, overlapping).
func _side_pos(i: int) -> Vector2:
	var f := _focus_pos()
	if revealed[i]:
		var k := 0
		for j in i:
			if revealed[j]:
				k += 1
		return Vector2(f.x + RecruitCard.SIZE.x + 34 + k * 12, f.y + 4 + k * 3)
	var w := 0
	for j in range(i + 1, cards.size()):
		if not revealed[j] and j != active:
			w += 1
	return Vector2(f.x - RecruitCard.SIZE.x - 34 - w * 4, f.y + 4 + w * 3)

## Where card i of n sits in the summary's row.
func _fan_pos(i: int, n: int) -> Vector2:
	var sz := _sz()
	var total := n * RecruitCard.SIZE.x + (n - 1) * CARD_GAP
	return Vector2(roundf((sz.x - total) / 2.0 + i * (RecruitCard.SIZE.x + CARD_GAP)), roundf(sz.y / 2.0 - RecruitCard.SIZE.y / 2.0) - 4)

func _place_hud() -> void:
	var f := _focus_pos()
	stars_fx.row_center = Vector2(f.x + RecruitCard.SIZE.x / 2.0, f.y - 20)
	stars_fx.card_rect = Rect2(f, RecruitCard.SIZE)
	hud.pip_top = Vector2(f.x + RecruitCard.SIZE.x / 2.0, f.y + RecruitCard.SIZE.y + 6)

func _show_stars(v: bool) -> void:
	stars_fx.visible = v
	stars_fx.back.visible = v

func _process(delta: float) -> void:
	_float_t += delta
	if stage == "open" and pack != null and not _busy and motion:
		pack.position.y = _pack_home.y + roundf(sin(_float_t * 2.4) * 2.0)
		_pack_shadow()
	# the face-down card floats a pixel or two while it waits for taps
	if active >= 0 and active < cards.size():
		var cd: RecruitCard = cards[active]
		cd.bob = roundi(sin(_float_t * 2.2) * 1.5) if motion and stage in ["focus", "tap"] and not cd.face_up() else 0
	_card_shadows()
	# the room hushes for the big climbs: the buttons and words step back (never off: SKIP works)
	var a := 1.0 - 0.75 * stars_fx.hush
	for c in [hint, now_btn, all_btn, hud, skip_btn]:
		c.modulate.a = a

func _pack_shadow() -> void:
	if pack == null or not pack.visible:
		return
	var lift := _pack_home.y - pack.position.y
	var w := 52.0 - lift * 2.0
	fx_back.shadows = [Rect2(roundf(pack.position.x + (PackView.SIZE.x - w) / 2.0), _pack_home.y + PackView.SIZE.y + 4, w, 3)]

func _card_shadows() -> void:
	if stage in ["rise", "focus", "tap", "reveal", "summary"]:
		var s: Array = []
		for cd in cards:
			if cd.visible:
				var r := Rect2(cd.position + Vector2(3, 3), RecruitCard.SIZE * cd.scale.y)
				r.size.x = RecruitCard.SIZE.x * cd.scale.x
				r.position.x += RecruitCard.SIZE.x * (1.0 - cd.scale.x) / 2.0
				s.append(r)
		fx_back.shadows = s

# ------------------------------------------------------------------ sound
func _snd(n: String) -> void:
	if not Sfx.sfx_on or not ResourceLoader.exists(AUDIO % n):
		return
	var p: AudioStreamPlayer = null
	for q in _sfx:
		if not q.playing:
			p = q
			break
	if p == null:
		p = AudioStreamPlayer.new()
		p.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
		add_child(p)
		_sfx.append(p)
	p.stream = load(AUDIO % n)
	p.play()

func _wait(s: float, gen: int) -> bool:
	if s > 0.0:
		await get_tree().create_timer(s).timeout
	return gen == _gen and is_inside_tree()

func _tw() -> Tween:
	return create_tween().set_parallel(true)

# ------------------------------------------------------------------ 1 ENTER
func _enter() -> void:
	stage = "enter"
	var gen := _gen
	var sz := _sz()
	pack.position = Vector2(-90, sz.y * 0.15) if motion else _pack_home
	pack.rotation = -0.35 if motion else 0.0
	hint.text = ""
	_snd("pk_enter")
	var t := _tw()
	t.tween_property(fx_back, "dim", 1.0, 0.35 if motion else 0.15)
	if motion:
		t.tween_property(pack, "position", _pack_home + Vector2(0, -10), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_property(pack, "rotation", 0.06, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await t.finished
		if gen != _gen:
			return
		# the landing: down onto its spot, squash, rebound, settle
		var b := create_tween()
		b.tween_property(pack, "position", _pack_home, 0.1).set_ease(Tween.EASE_IN)
		b.parallel().tween_property(pack, "rotation", 0.0, 0.1)
		b.tween_property(pack, "scale", Vector2(1.08, 0.92), 0.05)
		b.tween_property(pack, "scale", Vector2(0.96, 1.04), 0.07)
		b.tween_property(pack, "scale", Vector2.ONE, 0.08)
		await b.finished
	else:
		await t.finished
	if gen != _gen:
		return
	stage = "open"
	hint.text = "SWIPE ACROSS THE TOP TO OPEN  -  OR TAP"
	_pack_shadow()


# ------------------------------------------------------------------ 2 OPEN (and the keys)
func _input(e: InputEvent) -> void:
	if stage == "open" and not _busy:
		if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_SPACE, KEY_ENTER]:
			_tear(true)
			get_viewport().set_input_as_handled()
		# (mouse events only: the project emulates touch from the mouse, so a click also arrives as a
		# ScreenTouch, and a phone's touches arrive as mouse events: either half alone is one press)
		var press: bool = e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT
		if press:
			var at: Vector2 = e.position
			var local := at - pack.position
			if e.pressed:
				_drag_from = at if pack.strip_rect().has_point(local) or Rect2(Vector2.ZERO, PackView.SIZE).has_point(local) else Vector2.INF
			elif _drag_from != Vector2.INF:
				var travel := at.x - _drag_from.x
				if absf(travel) >= SWIPE_MIN or pack.peel > 0.35:
					_tear(false)
				elif absf(travel) < 6.0:
					_tear(true)      # a tap: shake, then tear
				else:
					var back := create_tween()
					back.tween_property(pack, "peel", 0.0, 0.12)
				_drag_from = Vector2.INF
			get_viewport().set_input_as_handled()
		elif e is InputEventMouseMotion and _drag_from != Vector2.INF:
			var travel: float = e.position.x - _drag_from.x
			pack.peel = clampf(travel / (PackView.SIZE.x * 1.1), 0.0, 0.6)
			if pack.peel > 0.05 and int(pack.peel * 20) % 4 == 0:
				_snd("pk_rustle")
	elif stage in ["focus", "tap", "reveal"] and e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_SPACE, KEY_ENTER]:
		_press()
		get_viewport().set_input_as_handled()

## Tears the strip off (`shake` first: a tap). The light comes out, then the cards rise.
func _tear(shake: bool) -> void:
	if _busy or stage != "open":
		return
	_busy = true
	stage = "tear"
	hint.text = ""
	var gen := _gen
	pack.position.y = _pack_home.y
	if shake and motion:
		_snd("pk_rustle")
		for k in 6:
			pack.position.x = _pack_home.x + (1 if k % 2 == 0 else -1) * (1 + int(k < 4))
			if not await _wait(0.04, gen):
				return
		pack.position.x = _pack_home.x
	_snd("pk_tear")
	var t := create_tween()
	t.tween_property(pack, "peel", 1.0, 0.18 if motion else 0.05)
	await t.finished
	if gen != _gen:
		return
	pack.open = true
	var mouth := pack.position + Vector2(PackView.SIZE.x / 2.0, PackView.TEAR_Y)
	fx_front.burst(mouth, 18, [UI.ACCENT, UI.DECK, UI.GOLD, Color.WHITE], 80.0, -PI / 2, PI * 0.9, 160.0, 0.6)
	if motion:
		var f := _tw()
		f.tween_property(pack, "strip_off", Vector2(70, -60), 0.35).set_ease(Tween.EASE_OUT)
		f.tween_property(pack, "strip_turn", 1.2, 0.35)
		f.tween_method(func(v: float): pack.queue_redraw(), 0.0, 1.0, 0.35)
		# the pack jumps a little as it opens
		var j := create_tween()
		j.tween_property(pack, "position:y", _pack_home.y - 4, 0.08)
		j.tween_property(pack, "position:y", _pack_home.y, 0.12).set_trans(Tween.TRANS_BACK)
	pack.strip_gone = not motion
	fx_back.beam = {"at": mouth, "w": 44.0, "h": 0.0}
	var bt := create_tween()
	bt.tween_method(func(h: float): fx_back.beam["h"] = roundf(h), 0.0, 70.0, 0.3 if motion else 0.1)
	if not await _wait(0.4 if motion else 0.15, gen):
		return
	pack.strip_gone = true
	pack.queue_redraw()
	_rise()


# ------------------------------------------------------------------ 3 RISE
func _rise() -> void:
	stage = "rise"
	var gen := _gen
	var n := cards.size()
	_snd("pk_rise")
	var mouth := pack.position + Vector2(PackView.SIZE.x / 2.0, PackView.TEAR_Y)
	# the cards start inside the pack (under its body: drawn before it), then come up out of it
	for i in n:
		var cd: RecruitCard = cards[i]
		cd.visible = true
		cd.flip = 1.0 if revealed[i] else 0.0
		cd.reveal = 1.0
		cd.position = Vector2(mouth.x - RecruitCard.SIZE.x / 2.0, mouth.y + 6)
		cd.rotation = 0.0
	var up := _tw()
	for i in n:
		var cd: RecruitCard = cards[i]
		up.tween_property(cd, "position:y", mouth.y - RecruitCard.SIZE.y - 18 - i * 4, 0.35 if motion else 0.1).set_delay(i * 0.08 if motion else 0.0).set_ease(Tween.EASE_OUT)
		if motion:
			up.tween_property(cd, "rotation", (i - (n - 1) / 2.0) * 0.06, 0.35).set_delay(i * 0.08)
	up.tween_property(pack, "position:y", _sz().y + 20, 0.45 if motion else 0.1).set_delay(0.25 if motion else 0.0).set_ease(Tween.EASE_IN)
	up.tween_method(func(h: float): if not fx_back.beam.is_empty(): fx_back.beam["h"] = roundf(h), 70.0, 0.0, 0.3)
	await up.finished
	if gen != _gen:
		return
	pack.visible = false
	fx_back.beam = {}
	_busy = false
	if revealed.all(func(x): return x):
		_summary()
		return
	_next_card(true)

# ------------------------------------------------------------------ 4 UPGRADE
func _card_input(e: InputEvent, i: int) -> void:
	var tap: bool = e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT   # (one per click or touch: see _input)
	if tap and i == active:
		_press()
		accept_event()

## Anywhere on the screen during the upgrade counts as a tap on the card (a big target on a phone).
func _gui_input(e: InputEvent) -> void:
	var tap: bool = e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT   # (one per click or touch: see _input)
	if tap and stage in ["focus", "tap", "reveal"]:
		_press()
		accept_event()

## One press: a tap of the card (kept for later if a tap is still playing: one at most), or, with a
## revealed card in the middle, on to the next.
func _press() -> void:
	if _waiting_next:
		_waiting_next = false
		_advance()
		return
	if stage == "focus" and not _busy:
		_tap()
	elif stage == "tap" and _busy:
		_queued = 1

func _taps_left(i: int) -> int:
	return PackData.TAPS - int(taps[i])

## The card after the current one comes to the middle (`first`: straight out of the pack).
func _next_card(first: bool = false) -> void:
	var i := revealed.find(false)
	if i < 0:
		_summary()
		return
	active = i
	var gen := _gen
	var cd: RecruitCard = cards[i]
	cd.stars = RecruitPacks.stars_after(steps[i], int(taps[i]))
	cd.glow = 0
	cd.z_index = 2
	var mv := _tw()
	var d := 0.35 if motion else 0.08
	mv.tween_property(cd, "position", _focus_pos(), d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	mv.tween_property(cd, "rotation", 0.0, d)
	for j in cards.size():
		if j != i:
			cards[j].z_index = 0
			mv.tween_property(cards[j], "position", _side_pos(j), d).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			mv.tween_property(cards[j], "rotation", 0.0, d)
	_snd("st_appear")
	await mv.finished
	if gen != _gen:
		return
	# a card whose taps were all shown before the game closed goes straight to its turn
	_place_hud()
	stars_fx.card = cd
	stars_fx.set_rating(cd.stars)
	_show_stars(true)
	if int(taps[i]) >= RecruitPacks.taps_needed(steps[i]):
		hud.maxed = cd.stars >= PackData.MAX_STARS
		hud.set_state(cd.stars, _taps_left(i))
		hud.visible = true
		_final_reveal(i)
		return
	stage = "focus"
	if int(taps[i]) == 0:
		stars_fx.play_intro()   # (his first star appears; a resumed card just shows where it is)
	hud.maxed = false
	hud.show_pips = true
	hud.taps_left = _taps_left(i)
	hud.set_state(cd.stars, _taps_left(i))
	hud.visible = true
	hint.text = "TAP TO UPGRADE"
	_show_buttons()

func _show_buttons() -> void:
	var left := revealed.count(false)
	now_btn.visible = stage in ["focus", "tap"]
	all_btn.visible = left > 1 and stage in ["focus", "tap", "reveal"]
	_layout()

## The gold halo round a revealed card at `s` stars: none to two, a touch for the best (the
## card's colour is the same at every rating).
func _glow_for(s: int) -> int:
	return [0, 0, 0, 0, 1, 2][clampi(s, 0, 5)]

## One tap of the card in the middle: the press (squash, knock, light through it), then the next
## recorded result.
func _tap() -> void:
	var i := active
	if i < 0 or int(taps[i]) >= RecruitPacks.taps_needed(steps[i]):
		return
	_busy = true
	stage = "tap"
	hint.text = ""
	var gen := _gen
	var cd: RecruitCard = cards[i]
	var k := int(taps[i])
	var hit := bool(steps[i][k])
	_snd("st_tap")
	# 1-3 the press: squash, back with a little overshoot, a light band through the card
	if motion:
		var sq := create_tween()
		sq.tween_property(cd, "scale", Vector2(1.06, 0.9), 0.04)
		sq.tween_property(cd, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var pl := create_tween()
		pl.tween_property(cd, "pulse", 1.0, 0.16).from(0.0)
		pl.tween_callback(func(): cd.pulse = -1.0)
	if not await _wait(0.12 if motion else 0.04, gen):
		return
	# 4 the recorded result
	taps[i] = k + 1
	tapped.emit(i)
	var s := RecruitPacks.stars_after(steps[i], k + 1)
	if hit:
		# a climb: the stars' own sequence for this star (the card stays as it is)
		cd.stars = s
		hud.maxed = s >= PackData.MAX_STARS
		hud.set_state(s, _taps_left(i))
		if s >= PackData.MAX_STARS:
			now_btn.visible = false
			_layout()
		stars_fx.play_upgrade(s)
		await stars_fx.finished
		if gen != _gen or not is_inside_tree():
			return
		if s >= PackData.MAX_STARS:
			_busy = false
			_queued = 0
			_final_reveal(i, false, true)
			return
	else:
		# no climb: the card gives, the stars dip, a soft tock, the pip goes out; straight back
		hud.set_state(s, _taps_left(i))
		stars_fx.play_attempt()
		if not await _wait(0.16 if motion else 0.08, gen):
			return
	_busy = false
	if int(taps[i]) >= RecruitPacks.taps_needed(steps[i]):
		_queued = 0
		_final_reveal(i)
		return
	stage = "focus"
	hint.text = "TAP TO UPGRADE"
	if _queued > 0:
		_queued = 0
		_tap()

# ------------------------------------------------------------------ the turn
## Card i turns over to show who he is: a pause, the flip, his rating's reveal, his details coming in.
## `quick`: REVEAL NOW / ALL. `after_five`: straight after FIVE_STAR (its light stays).
func _final_reveal(i: int, quick: bool = false, after_five: bool = false) -> void:
	if revealed[i]:
		return
	_busy = true
	stage = "reveal"
	hint.text = ""
	now_btn.visible = false
	_layout()
	var gen := _gen
	var cd: RecruitCard = cards[i]
	var s: int = ratings[i]
	cd.stars = s
	cd.glow = _glow_for(s)
	hud.maxed = s >= PackData.MAX_STARS
	hud.set_state(s, _taps_left(i))
	var spec: Dictionary = REVEALS[s]
	var home := _focus_pos()
	var full := motion and not quick
	cd.reveal = 0.0
	cd.bob = 0
	# anticipation: a breath, the card lifting (higher, and with a wobble, the more stars)
	if full and not after_five:
		if not await _wait(0.3, gen):
			return
		if s == 4:
			_snd("rv_epic")   # (its swell leads into the turn)
		for k in 4:
			cd.rotation = (0.04 if k % 2 == 0 else -0.04) if s >= 3 else 0.0
			cd.position = home + Vector2(0, -roundf(float(spec.lift) * (k + 1) / 4.0))
			if not await _wait(0.06 if s < 4 else 0.1, gen):
				return
		cd.rotation = 0.0
	# the flip
	_snd("pk_flip")
	if full:
		var f := create_tween()
		f.tween_property(cd, "flip", 1.0, 0.16 if s < 3 else 0.22)
		await f.finished
		if gen != _gen:
			return
	else:
		cd.flip = 1.0
	if after_five:
		_snd("rv_common")   # (the fanfare has just played: a light ding as he turns)
	elif s != 4 or not full:
		_snd(String(spec.sound))
	revealed[i] = true
	taps[i] = RecruitPacks.taps_needed(steps[i])
	shown.emit(i)
	# the payoff, by rating
	var centre := cd.position + RecruitCard.SIZE / 2.0
	var cols := [UI.GOLD, Color.WHITE, UI.WATER_SHINE]
	fx_front.burst(centre, int(spec.parts) / (2 if quick else 1), cols, 60.0 + s * 16.0, -PI / 2, TAU if s < 3 else PI * 1.4, 80.0, 0.5 + s * 0.1)
	if s >= 3:
		fx_back.ring(centre, cols[0], 60.0 + s * 20.0, 0.5 + s * 0.1)
	if s >= 4 and full:
		_nudge(gen, 1)
	if s >= 5 and not after_five:
		var ray := {"at": centre, "col": UI.GOLD, "col2": UI.BRONZE, "k": 0.55, "spin": 0.25, "keep": true}
		fx_back.rays.append(ray)
	var pulses: int = [0, 0, 1, 2, 2, 3][s]
	for k in pulses:
		cd.lit = 1.0
		if not await _wait(0.08 if full else 0.04, gen):
			return
		cd.lit = 0.0
		if not await _wait(0.08 if full else 0.04, gen):
			return
	var rv := create_tween()
	rv.tween_property(cd, "reveal", 1.0, minf(maxf(0.25, float(spec.dur) - 0.5), 0.9) if full else 0.2)
	rv.parallel().tween_property(cd, "position", home, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await rv.finished
	if gen != _gen:
		return
	# settle: the room back to its dim, tint away; a five-star keeps a slow glow behind him
	var back := _tw()
	back.tween_property(fx_back, "tint_k", 0.0, 0.3)
	back.tween_property(fx_back, "dim", 1.0, 0.3)
	for r in fx_back.rays:
		if r.get("keep", false):
			back.tween_method(func(v: float): r["k"] = v, float(r.k), 0.42, 0.4)
	hud.show_pips = false
	_busy = false
	if quick:
		return
	if revealed.all(func(x): return x):
		if not await _wait(1.4 if motion else 0.4, gen):
			return
		_summary()
		return
	# the next card: on a tap, or by itself after a moment
	hint.text = "TAP FOR THE NEXT RECRUIT"
	_waiting_next = true
	_show_buttons()
	var at := _gen
	await get_tree().create_timer(AUTO_NEXT).timeout
	if at == _gen and _waiting_next and active == i:
		_waiting_next = false
		_advance()

## The revealed card in the middle goes to the right; the next one comes in.
func _advance() -> void:
	if stage == "summary":
		return
	hud.visible = false
	_show_stars(false)
	fx_back.rays = []
	for cd in cards:
		cd.z_index = 0
	_next_card()

## The scene jolts a pixel or two: restrained, a few frames, never a flash. The effects and the
## cards move, never this control itself (a full-screen anchored control moved off its origin
## stops drawing its children on the Compatibility renderer: found in testing).
func _nudge(gen: int, px: int) -> void:
	var was := Vector2.ZERO
	for k in 5:
		var off := Vector2((px if k % 2 == 0 else -px), 0) if k < 4 else Vector2.ZERO
		var d := off - was
		for cd in cards:
			cd.position += d
		fx_back.shake = off
		fx_front.shake = off
		was = off
		if k < 4 and not await _wait(0.04, gen):
			break
	for cd in cards:
		cd.position -= was
	fx_back.shake = Vector2.ZERO
	fx_front.shake = Vector2.ZERO

# ------------------------------------------------------------------ REVEAL NOW / ALL, SKIP
## The card in the middle shows its result at once: its remaining taps played as one (marked
## shown, the meter set to the recorded rating), then it turns.
func _reveal_now() -> void:
	if stage not in ["focus", "tap"] or active < 0:
		return
	var i := active
	_gen += 1   # (stops the tap that's playing: its result is the record's either way)
	_queued = 0
	stars_fx.finish_now()
	_finish_taps(i)
	_busy = false
	_final_reveal(i)

func _finish_taps(i: int) -> void:
	while int(taps[i]) < RecruitPacks.taps_needed(steps[i]):
		taps[i] = int(taps[i]) + 1
		tapped.emit(i)
	var s: int = ratings[i]
	var cd: RecruitCard = cards[i]
	cd.stars = s
	cd.scale = Vector2.ONE
	cd.pulse = -1.0
	cd.position = _focus_pos()
	cd.jolt = Vector2.ZERO
	hud.maxed = s >= PackData.MAX_STARS
	hud.set_state(s, _taps_left(i))
	stars_fx.card = cd
	stars_fx.set_rating(s)
	fx_back.rays = fx_back.rays.filter(func(r): return r.get("keep", false))
	fx_back.dim = 1.0

## Every card left shows its result, one after another, quickly; then the summary.
func _reveal_all() -> void:
	if stage == "summary":
		return
	_gen += 1
	var gen := _gen
	_queued = 0
	_waiting_next = false
	all_btn.visible = false
	now_btn.visible = false
	_layout()
	for i in cards.size():
		if revealed[i]:
			continue
		active = i
		var cd: RecruitCard = cards[i]
		cd.z_index = 2
		var mv := _tw()
		mv.tween_property(cd, "position", _focus_pos(), 0.16 if motion else 0.04)
		for j in cards.size():
			if j != i:
				cards[j].z_index = 0
				mv.tween_property(cards[j], "position", _side_pos(j), 0.16 if motion else 0.04)
		await mv.finished
		if gen != _gen:
			return
		_place_hud()
		hud.show_pips = true
		hud.visible = true
		_show_stars(true)
		_finish_taps(i)
		await _final_reveal(i, true)
		if gen != _gen:
			return
		if not await _wait(0.35 if motion else 0.1, gen):
			return
	_summary()

func _skip() -> void:
	if stage == "summary":
		return
	_gen += 1
	_busy = false
	_queued = 0
	_waiting_next = false
	stars_fx.finish_now()
	_show_stars(false)
	for i in cards.size():
		while int(taps[i]) < RecruitPacks.taps_needed(steps[i]):
			taps[i] = int(taps[i]) + 1
			tapped.emit(i)
		cards[i].stars = ratings[i]
		if not revealed[i]:
			revealed[i] = true
			shown.emit(i)
	pack.visible = false
	hud.visible = false
	fx_back.beam = {}
	fx_back.rays = []
	fx_back.tint_k = 0.0
	fx_back.dim = 1.0
	fx_back.shake = Vector2.ZERO
	fx_front.shake = Vector2.ZERO
	_summary()

# ------------------------------------------------------------------ 5 SUMMARY
func _summary() -> void:
	if stage == "summary":
		return
	stage = "summary"
	active = -1
	hint.text = ""
	all_btn.visible = false
	now_btn.visible = false
	skip_btn.visible = false
	hud.visible = false
	_show_stars(false)
	var n := cards.size()
	_snd("pk_summary")
	var top := 8.0 + UI.safe_insets(_sz()).y
	var t: Tween = _tw() if motion else null
	for i in n:
		var cd: RecruitCard = cards[i]
		cd.visible = true
		cd.flip = 1.0
		cd.reveal = 1.0
		cd.rotation = 0.0
		cd.scale = Vector2.ONE
		cd.pulse = -1.0
		cd.bob = 0
		cd.z_index = 0
		cd.stars = ratings[i]
		cd.glow = _glow_for(ratings[i])
		cd.jolt = Vector2.ZERO
		var to := Vector2(_fan_pos(i, n).x, top)
		if motion:
			t.tween_property(cd, "position", to, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		else:
			cd.position = to
	# a five-star keeps its gold light behind it in the row
	fx_back.rays = []
	for i in n:
		if int(ratings[i]) >= 5:
			var at := Vector2(_fan_pos(i, n).x, top) + RecruitCard.SIZE / 2.0
			fx_back.rays.append({"at": at, "col": UI.GOLD, "col2": UI.BRONZE, "k": 0.42, "spin": 0.25, "keep": true})
	if motion:
		await t.finished
	_summary_panel(top + RecruitCard.SIZE.y + 8)
	done.emit()

func _summary_panel(y: float) -> void:
	var sz := _sz()
	var n := cards.size()
	summary = PanelContainer.new()
	summary.add_theme_stylebox_override("panel", UI.chunky(Deck.NAVY, UI.GOLD, false, false, 6, 4))
	var w := minf(sz.x - 16, 440)
	summary.position = Vector2(roundf((sz.x - w) / 2.0), y)
	summary.custom_minimum_size = Vector2(w, 0)
	var v := UI.vbox(3)
	summary.add_child(v)
	var head := UI.label("%d RECRUIT%s SIGNED!" % [n, "" if n == 1 else "S"], 8, UI.GOLD, "caps")
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	var names: Array = []
	for i in n:
		var p: PoloPlayer = players[i]
		names.append("%s %d-STAR" % [p.last.to_upper(), int(ratings[i])])
	var proj := Recruiting.projected(career) if career != null else 0
	var cap := career.roster_max() if career != null else 10
	var over := Recruiting.over_by(career) if career != null else 0
	var lines := "   -   ".join(names)
	lines += "\nThey're yours: in INCOMING RECRUITS now, joining your roster as freshmen next season. Nothing more to pay."
	lines += "\nSIGNINGS: %d / %d   -   PROJECTED ROSTER: %d / %d%s" % [Recruiting.signed_count(career), Recruiting.SIGN_MAX, proj, cap,
		("   -   %d TO CUT AFTER THE SEASON" % over) if over > 0 else ""]
	var body := UI.label(lines, 8, UI.TEXT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.custom_minimum_size = Vector2(w - 16, 0)
	v.add_child(body)
	var row := UI.hbox(4)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for b in [["VIEW RECRUITS", "view", "primary"], ["MANAGE TEAM", "team", "normal"], ["OPEN ANOTHER", "again", "normal"], ["BACK TO STORE", "store", "normal"]]:
		var nm: String = b[1]
		row.add_child(UI.button(String(b[0]), func(): action.emit(nm), String(b[2]), 0, 18))
	v.add_child(row)
	add_child(summary)
