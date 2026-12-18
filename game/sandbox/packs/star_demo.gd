extends Control
## Sandbox: the star upgrade alone, laid out as the pack opening lays it out (the room dimmed, the
## card face down in the middle, the row of stars over it, the pips under it), for review and
## recordings. Nothing is bought or saved: it only plays the StarUpgradeAnimator. Run:
##   godot --path game res://sandbox/packs/star_demo.tscn -- [options]
##     --level N        the climb to N stars alone (2-5), from N - 1, after a short beat
##     --intro          the first star appearing
##     --fail S         a tap that doesn't climb, at S stars
##     --idle S         S stars at rest (their idle)
##     --steps 1011     a whole card: the intro, then each tap (1 climbs, 0 doesn't), --gap s apart
##     --reduced        Reduce motion
##     --hold s         stay this long after the last one, then quit (default 1.2)
## Record frame-exact with:  --write-movie out/frame.png --fixed-fps 30 (tools/record.sh does it).

var fx: PackFx
var card: RecruitCard
var hud: UpgradeHud
var anim: StarUpgradeAnimator

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if "--reduced" in a:
		Game.motion_override = true
	var motion := not Game.reduce_motion()
	theme = UI.theme
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	fx = PackFx.new()
	fx.dim = 1.0
	fx.motion = motion
	add_child(fx)
	var c := PackShot.demo_career()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var p := RecruitPacks.make_recruit(rng, 3, {})
	card = RecruitCard.new().setup(p, 1, c.team())
	card.animated = motion
	card.flip = 0.0
	var sz := get_viewport_rect().size
	var f := Vector2(roundf((sz.x - RecruitCard.SIZE.x) / 2.0), roundf((sz.y - RecruitCard.SIZE.y) / 2.0) + 2)
	card.position = f
	add_child(card)
	fx.shadows = [Rect2(f + Vector2(3, 3), RecruitCard.SIZE)]
	anim = StarUpgradeAnimator.new()
	anim.motion = motion
	anim.row_center = Vector2(f.x + RecruitCard.SIZE.x / 2.0, f.y - 20)
	anim.card_rect = Rect2(f, RecruitCard.SIZE)
	anim.card = card
	add_child(anim)
	anim.attach_back(self, fx.get_index() + 1)
	hud = UpgradeHud.new()
	hud.motion = motion
	hud.pip_top = Vector2(f.x + RecruitCard.SIZE.x / 2.0, f.y + RecruitCard.SIZE.y + 6)
	add_child(hud)
	_run(a)

func _process(_d: float) -> void:
	# (as PackOpening does: the room's words step back while a big climb plays)
	hud.modulate.a = 1.0 - 0.75 * anim.hush

func _sleep(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _run(a: PackedStringArray) -> void:
	var hold := float(PackShot.arg("--hold", "1.2"))
	var gap := float(PackShot.arg("--gap", "0.5"))
	if "--intro" in a:
		anim.set_rating(0)
		hud.set_state(1, 4)
		await _sleep(0.3)
		anim.play_intro()
		await anim.finished
	elif PackShot.arg("--level") != "":
		var n := int(PackShot.arg("--level"))
		anim.set_rating(n - 1)
		hud.taps_left = 4 - (n - 2)
		hud.set_state(n - 1, hud.taps_left)
		await _sleep(0.4)
		_press()
		await _sleep(0.12)
		hud.set_state(n, hud.taps_left - 1)
		anim.play_upgrade(n)
		await anim.finished
	elif PackShot.arg("--fail") != "":
		var s := int(PackShot.arg("--fail"))
		anim.set_rating(s)
		hud.set_state(s, 3)
		await _sleep(0.4)
		_press()
		await _sleep(0.12)
		hud.set_state(s, 2)
		anim.play_attempt()
		await anim.finished
	elif PackShot.arg("--idle") != "":
		anim.set_rating(int(PackShot.arg("--idle")))
		hud.set_state(int(PackShot.arg("--idle")), 0)
	elif PackShot.arg("--steps") != "":
		var code := PackShot.arg("--steps")
		var s := 1
		var left := 4
		anim.set_rating(0)
		hud.set_state(1, left)
		await _sleep(0.3)
		anim.play_intro()
		await anim.finished
		for ch in code:
			await _sleep(gap)
			_press()
			await _sleep(0.12)
			left -= 1
			if ch == "1" and s < 5:
				s += 1
				hud.set_state(s, left)
				anim.play_upgrade(s)
			else:
				hud.set_state(s, left)
				anim.play_attempt()
			await anim.finished
			if s >= 5:
				break
	await _sleep(hold)
	get_tree().quit()

## The tap's press, as PackOpening plays it: a squash and a light band through the card.
func _press() -> void:
	if not anim.motion:
		return
	var sq := create_tween()
	sq.tween_property(card, "scale", Vector2(1.06, 0.9), 0.04)
	sq.tween_property(card, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var pl := create_tween()
	pl.tween_property(card, "pulse", 1.0, 0.16).from(0.0)
	pl.tween_callback(func(): card.pulse = -1.0)
	var p := AudioStreamPlayer.new()
	add_child(p)
	if Sfx.sfx_on:
		p.stream = load("res://assets/audio/st_tap.wav")
		p.play()
