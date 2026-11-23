extends BaseScreen
## TUTORIAL COMPLETE! (LearnWP.finish): a lesson's success conditions were met and it's recorded
## (LearnProgress.complete ran before this screen opened, and any reward was paid and saved with
## it: this screen only shows what happened, so nothing here can pay twice).
##
##   one card            TUTORIAL COMPLETE!, a big green tick popping in, the lesson's name and what
##                       it taught, then the reward: +2 with the coin bobbing after it (gold
##                       sparks and the coins sound), or on a replay that it was already earned;
##                       TOTAL COMPLETED x / N and POLO POINTS EARNED n / N; REPLAY (the same
##                       lesson again) and NEXT (back to the LEARN WP menu)
##   the wallet          (a paid lesson) your POLO POINTS wallet in the top-right corner, showing
##                       the balance before the reward; one coin per point flies in an arc from the
##                       +2 into it, each landing ticks the number up by one (bounce, flash, sparks),
##                       then a "+2" floats up off it. Reduced motion / tests: the final balance at once.
##   the last tutorial   then the team unlock show (LearnProgress.show_glory: Tier 2's schools open)
##
## DEV preview (Developer Tools' PREVIEW TUTORIAL REWARD): params {"preview": true, "wallet_from": n}
## shows a made-up first finish; nothing is recorded or paid (the result is only drawn), REPLAY plays
## the animation again, NEXT goes back to the Developer screen.

var id := ""
var res := {}
var home := false   # started from the dynasty (LearnWP.offer_training_tour): NEXT goes back there, no REPLAY
var t := 0.0
var reward_on := false
var leaving := false
var art: Control
var buttons_box: HBoxContainer
var sparks: Array = []
var rng := RandomNumberGenerator.new()
var preview := false
# the wallet animation: the balance before the reward, the coins in flight, the landings so far
var wallet_from := 0
var motion := true          # (Juice.enabled; the PNG harness forces it on)
var landed := 0
var wallet_hit := -10.0      # t of the last landing (the bounce and flash)
var coin_src := Vector2.ZERO # where the flying coins leave from (the +2's coin, set when drawn)
const FLY_START := 0.9       # the first coin leaves
const FLY_GAP := 0.22        # between coins
const FLY_TIME := 0.55       # one coin's flight

func setup(params: Dictionary) -> void:
	id = String(params.get("id", ""))
	res = params.get("result", {})
	reward_on = int(res.get("paid", 0)) > 0
	home = bool(params.get("home", false))
	preview = bool(params.get("preview", false))
	var paid := int(res.get("paid", 0))
	wallet_from = int(params.get("wallet_from", Wallet.yellow(Game.career) - paid))
	motion = Juice.enabled()
	landed = 0 if motion else paid

func _ready() -> void:
	build("LEARN WP", false)
	rng.seed = 11
	art = UI.canvas(0, 0, _draw_art)
	art.name = "DoneArt"
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	buttons_box = UI.hbox(6)
	buttons_box.name = "DoneButtons"
	add_child(buttons_box)
	_build_buttons()
	if reward_on:
		Sfx.play("levelup")
		Sfx.play("coins")
		_burst(40)
	else:
		Sfx.play("perfect")
		_burst(16)
	Sfx.music("menu")
	# the last tutorial: the Road to Glory's RISING PROGRAMS break out of their padlocks over the card
	if not preview:
		LearnProgress.show_glory.call_deferred()

func _build_buttons() -> void:
	for ch in buttons_box.get_children():
		ch.queue_free()
	var list: Array = []
	if preview:
		list.append(["REPLAY", _replay_anim, "normal", "Replay"])
	elif not home:
		list.append(["REPLAY", func(): _go(id), "normal", "Replay"])
	list.append(["NEXT", _to_hub, "primary", "ToHub"])   # (back to the LEARN WP menu)
	for b in list:
		var w := maxi(96, int(UI.text_width(String(b[0]), 8, "caps")) + 24)
		var btn := Deck.button(String(b[0]), b[1], String(b[2]), w, 26)
		btn.name = String(b[3])
		buttons_box.add_child(btn)
	_place_buttons.call_deferred()

func _place_buttons() -> void:
	if not is_instance_valid(buttons_box):
		return
	var vs := get_viewport_rect().size
	var ins := safe_insets()
	var bs := buttons_box.get_combined_minimum_size()
	buttons_box.position = Vector2(roundf((vs.x - bs.x) * 0.5), vs.y - bs.y - 10 - ins.w)
	buttons_box.size = bs

func _go(next: String) -> void:
	if leaving:
		return
	leaving = true
	LearnWP.start(next)

## (the DEV preview's REPLAY: the whole card and wallet animation again, nothing paid)
func _replay_anim() -> void:
	t = 0.0
	landed = 0 if motion else int(res.get("paid", 0))
	wallet_hit = -10.0
	sparks.clear()
	Sfx.play("levelup")
	Sfx.play("coins")
	_burst(40)

func _to_hub() -> void:
	if leaving:
		return
	leaving = true
	Sfx.play("back")
	if preview:
		Game.goto("dev_settings", {}, false)
		return
	if home:
		LearnWP.return_home()
		return
	Game.history = ["title"]
	Game.goto("learn_wp", {}, false)

func on_back() -> void:
	_to_hub()

func _process(dt: float) -> void:
	t += dt
	for s in sparks:
		s.p += s.v * dt
		s.v.y += 60.0 * dt
		s.life -= dt
	sparks = sparks.filter(func(s): return s.life > 0.0)
	if reward_on and t < 2.5 and Juice.enabled() and rng.randf() < dt * 6.0:
		_burst(2)
	# a coin reaching the wallet: the number ticks up one, the wallet bounces and sparks
	var paid := int(res.get("paid", 0))
	while landed < paid and t >= _land_t(landed):
		landed += 1
		wallet_hit = t
		Sfx.play("score_tick", 1.0 + 0.08 * landed)
		if landed == paid:
			Sfx.play("coins", 1.15, -3.0)
		_wallet_burst(10 if landed < paid else 22)
	art.queue_redraw()

func _land_t(i: int) -> float:
	return FLY_START + i * FLY_GAP + FLY_TIME

func _wallet_burst(n: int) -> void:
	var c0 := _wallet_rect(get_viewport_rect().size).get_center()
	for _i in n:
		var a := rng.randf_range(0.0, TAU)
		var sp := rng.randf_range(30.0, 90.0)
		sparks.append({"p": c0, "v": Vector2(cos(a), sin(a)) * sp, "life": rng.randf_range(0.4, 0.9),
			"c": UI.GOLD if rng.randf() < 0.75 else Color.WHITE})

func _burst(n: int) -> void:
	var vs := get_viewport_rect().size
	for _i in n:
		var a := rng.randf_range(-PI * 0.95, -PI * 0.05)
		var sp := rng.randf_range(40.0, 120.0)
		sparks.append({"p": Vector2(vs.x * 0.5 + rng.randf_range(-30, 30), vs.y * 0.42), "v": Vector2(cos(a), sin(a)) * sp,
			"life": rng.randf_range(0.6, 1.4), "c": UI.GOLD if rng.randf() < 0.7 else Color.WHITE})

# ------------------------------------------------------------------ drawing
func _draw_art(ci: Control) -> void:
	var vs := ci.get_viewport_rect().size
	var ins := safe_insets()
	var pw := minf(340.0, vs.x - 16.0 - ins.x - ins.z)
	var top := 28.0 + ins.y
	var ph := vs.y - top - 46.0 - ins.w
	var r := Rect2(roundf((vs.x - pw) * 0.5), top, pw, ph)
	ci.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.01, 0.03, 0.12, 0.35))
	Deck.popup(ci, r, "good", Deck.NAVY)
	_draw_done(ci, r)
	if int(res.get("paid", 0)) > 0:
		_draw_wallet(ci, vs)
	for s in sparks:
		var a := clampf(float(s.life), 0.0, 1.0)
		ci.draw_rect(Rect2((s.p as Vector2).round(), Vector2(2, 2)), Color(s.c, a))

func _pop(k: float) -> float:
	if not Juice.enabled():
		return 1.0
	var u := clampf(k, 0.0, 1.0)
	return 1.0 + 0.25 * sin(u * PI) * (1.0 - u) if u < 1.0 else 1.0

func _draw_done(ci: Control, r: Rect2) -> void:
	var l := LearnWP.lesson(id)
	UI.text(ci, Vector2(r.position.x, r.position.y + 24), "TUTORIAL COMPLETE!", 20, UI.GOOD, "big", HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	# the big tick: drawn in 4 px pixels, popping in
	var k := _pop(t / 0.5)
	var px := maxi(1, int(roundf(4.0 * k)))
	var tick_w := 7 * px
	var at := Vector2(roundf(r.get_center().x - tick_w * 0.5), r.position.y + 34)
	ci.draw_rect(Rect2(at - Vector2(4, 4), Vector2(tick_w + 8, tick_w + 8)), Color(UI.GOOD, 0.18))
	ci.draw_rect(Rect2(at - Vector2(4, 4), Vector2(tick_w + 8, tick_w + 8)), UI.GOOD, false, 1.0)
	_tick(ci, at, UI.GOOD, px)
	var y := r.position.y + 34 + 28 + 14
	UI.text(ci, Vector2(r.position.x, y), "%s TUTORIAL COMPLETE!" % String(l.get("title", "")), 8, UI.GOLD, "caps", HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	y += 12
	for line in HalftimePanel.wrap_text(String(l.get("learned", "")), r.size.x - 24):
		UI.text(ci, Vector2(r.position.x, y), String(line), 8, UI.TEXT, "body", HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		y += 10
	y += 6
	# the reward: +2 POLO POINTS with the coin bobbing in, or (a replay) already earned
	var paid := int(res.get("paid", 0))
	if paid > 0:
		# "+2" then the coin
		var amt := "+%d" % paid
		var aw := UI.text_width(amt, 16, "big")
		var grow := 2.0 * _pop(t / 0.6)
		var cx := roundf(r.get_center().x - (aw + 26) * 0.5)
		var coin_x := cx + aw + 6
		var bob := roundf(sin(t * 3.0) * 1.5) if Juice.enabled() else 0.0
		coin_src = Vector2(coin_x + 8, y + 7 + bob)
		UI.text(ci, Vector2(cx, y + 12), amt, 16, UI.GOLD, "big")
		ci.draw_set_transform(Vector2(coin_x, y - 1 + bob), 0.0, Vector2(grow, grow))
		CreditCoin.draw(ci, Vector2.ZERO, 16)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		UI.text(ci, Vector2(r.position.x, y + 10), "REPLAY: ITS +%d POLO POINTS WERE ALREADY EARNED" % LearnProgress.PER, 8, UI.DIM, "caps", HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	y += 26
	var count := int(res.get("count", LearnProgress.count()))
	var total := int(res.get("total", LearnProgress.total()))
	var earned := int(res.get("earned", LearnProgress.earned()))
	var pot := total * LearnProgress.PER
	var line := "TOTAL COMPLETED: %d / %d    POLO POINTS EARNED: %d / %d" % [count, total, earned, pot]
	if count >= total:
		line = "EVERY TUTORIAL COMPLETE! %d POLO POINTS EARNED" % earned
	UI.text(ci, Vector2(r.position.x, y), line, 8, UI.TEXT, "caps", HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	y += 4
	var bw := r.size.x - 60.0
	var bar := Rect2(roundf(r.get_center().x - bw * 0.5), y, bw, 5)
	ci.draw_rect(bar, UI.INK)
	ci.draw_rect(Rect2(bar.position, Vector2(roundf(bw * clampf(float(earned) / maxf(1.0, pot), 0.0, 1.0)), 5)), UI.GOLD)
	ci.draw_rect(bar, Color(UI.GOLD, 0.6), false, 1.0)

# ------------------------------------------------------------------ the wallet
const WALLET_W := 56.0   # (just the balance and its coin)
const WALLET_H := 22.0

## The POLO POINTS wallet (balance + coin, no label): the top-right corner, where the balance chip sits on other screens.
func _wallet_rect(vs: Vector2) -> Rect2:
	var ins := safe_insets()
	return Rect2(roundf(vs.x - ins.z - 6.0 - WALLET_W), roundf(3.0 + ins.y), WALLET_W, WALLET_H)

func _draw_wallet(ci: Control, vs: Vector2) -> void:
	var paid := int(res.get("paid", 0))
	var wr := _wallet_rect(vs)
	# slides down into place as the card opens
	if motion and t < 0.45:
		var u := clampf(t / 0.45, 0.0, 1.0)
		wr.position.y = roundf(wr.position.y - (1.0 - u) * (1.0 - u) * 30.0)
	# the bounce of the last landing
	var hit := clampf(1.0 - (t - wallet_hit) / 0.3, 0.0, 1.0) if motion else 0.0
	var sc := 1.0 + 0.18 * hit * hit
	var grown := Rect2(wr.get_center() - wr.size * sc * 0.5, wr.size * sc)
	grown = Rect2(grown.position.round(), grown.size.round())
	var done := landed >= paid
	var border := UI.GOLD if done or hit > 0.0 else Color(UI.GOLD, 0.55)
	# a gold glow once every coin is in
	if done and motion:
		var g := clampf(1.0 - (t - _land_t(paid - 1)) / 1.2, 0.0, 1.0)
		if g > 0.0:
			ci.draw_rect(grown.grow(3), Color(UI.GOLD, 0.25 * g))
	Deck.frame(ci, grown, Deck.NAVY, border, true, UI.BEVEL_RAISED)
	if hit > 0.0:
		ci.draw_rect(grown.grow(-1), Color(1, 1, 1, 0.35 * hit))
	var col := UI.GOLD if hit > 0.0 else UI.TEXT
	CreditCoin.draw_amount(ci, grown.end.x - 4, grown.get_center().y, str(wallet_from + landed), 8, col, "caps", 16, 2)
	# the coins in flight: an arc up and over from the +2 into the wallet, shrinking as they go
	if motion:
		var dst := Vector2(wr.end.x - 9.0, wr.get_center().y)   # (the wallet's coin)
		for i in range(landed, paid):
			var u := (t - FLY_START - i * FLY_GAP) / FLY_TIME
			if u < 0.0 or u >= 1.0:
				continue
			var e := u * u * (3.0 - 2.0 * u)   # (smoothstep: eases out of the +2 and into the wallet)
			var ctrl := Vector2(lerpf(coin_src.x, dst.x, 0.85), coin_src.y - 24.0)   # (out to the right, then up in)
			for k in 5:   # (a short trail behind it)
				var tp := _arc(coin_src, ctrl, dst, maxf(0.0, e - 0.06 * (k + 1)))
				ci.draw_rect(Rect2(tp.round() - Vector2.ONE, Vector2(2, 2)), Color(UI.GOLD, 0.7 - 0.12 * k))
			var p := _arc(coin_src, ctrl, dst, e)
			var s := lerpf(2.0, 1.0, e)
			ci.draw_set_transform((p - Vector2(8, 8) * s).round(), 0.0, Vector2(s, s))
			CreditCoin.draw(ci, Vector2.ZERO, 16)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# then "+2" floats up beside the wallet and fades
	var after := t - _land_t(paid - 1) if motion else 0.0
	if done and after < 1.4:
		var a := clampf(1.4 - after, 0.0, 1.0) if motion else 1.0
		var fy := wr.position.y + 15.0 - (after * 6.0 if motion else 0.0)
		UI.text(ci, Vector2(wr.position.x - 40.0, roundf(fy)), "+%d" % paid, 8, Color(UI.GOOD, a), "caps", HORIZONTAL_ALIGNMENT_RIGHT, 36.0)

static func _arc(a: Vector2, c: Vector2, b: Vector2, u: float) -> Vector2:
	return a.lerp(c, u).lerp(c.lerp(b, u), u)

static func _tick(ci: CanvasItem, at: Vector2, col: Color, px: int) -> void:
	var pts := [[6, 1], [5, 2], [4, 3], [3, 4], [2, 5], [1, 4], [0, 3], [6, 0], [5, 1], [4, 2], [3, 3], [2, 4], [1, 3]]
	for p in pts:
		ci.draw_rect(Rect2(at + Vector2(p[0] + 1, p[1] + 1) * px, Vector2(px, px)), UI.INK)
	for p in pts:
		ci.draw_rect(Rect2(at + Vector2(p[0], p[1]) * px, Vector2(px, px)), col)
