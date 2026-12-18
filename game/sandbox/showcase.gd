extends Node2D
## Toolchain showcase (dev only): the demo athlete and its animations, a collectible card with the
## rarity glow, a splash burst, a motion trail and every shader in sandbox/shaders/ on the game's
## 480x270 canvas. Keys: C toggles the CRT screen. Exits by itself after `--quit-after` if given.

const SH := "res://sandbox/shaders/%s.gdshader"
var frames: SpriteFrames = preload("res://sandbox/athlete/athlete_frames.tres")
var t := 0.0
var flash_mat: ShaderMaterial
var dissolve_mat: ShaderMaterial
var splash: CPUParticles2D
var runner: AnimatedSprite2D
var crt: ColorRect
var font: Font

func _ready() -> void:
	font = load("res://assets/fonts/Tiny5-Regular.ttf")
	_rect(Rect2(0, 0, 480, 270), _mat("water_surface"))
	var stripes := _rect(Rect2(170, 0, 140, 270), _mat("animated_bg", {"stripe": 10.0, "speed": 12.0}))
	stripes.modulate.a = 0.9
	_label("PIXEL POLO TOOLCHAIN SANDBOX", Vector2(6, 10))

	# athletes: plain idle, highlighted, outlined shooter, hit flash, dissolve
	_athlete(Vector2(40, 60), "idle", null, "IDLE")
	_athlete(Vector2(100, 60), "idle", _mat("character_highlight"), "HIGHLIGHT")
	_athlete(Vector2(40, 130), "shoot", _mat("pixel_outline", {"diagonals": false}), "OUTLINE")
	flash_mat = _mat("hit_flash")
	_athlete(Vector2(100, 130), "idle", flash_mat, "HIT FLASH")
	dissolve_mat = _mat("dissolve")
	_athlete(Vector2(40, 200), "idle", dissolve_mat, "DISSOLVE")

	# the card, rendered to a texture with its rarity glow
	SandboxPlayerCard.make_glowing(self, Vector2(192, 50), func(c: SandboxPlayerCard):
		c.portrait = frames.get_frame_texture("idle", 0)
		c.rarity = "legendary")
	_label("COLLECTIBLE CARD", Vector2(196, 200))

	# splash burst and a sprinting swimmer with a motion trail
	splash = preload("res://sandbox/fx/splash_burst.tscn").instantiate()
	splash.position = Vector2(390, 120)
	add_child(splash)
	_label("SPLASH FX", Vector2(366, 140))
	runner = AnimatedSprite2D.new()
	runner.sprite_frames = frames
	runner.play("idle")
	runner.scale = Vector2(2, 2)
	add_child(runner)
	runner.add_child(SandboxMotionTrail.new())
	_label("MOTION TRAIL", Vector2(360, 250))

	# arena light over everything but the labels; optional CRT on top
	var light := _rect(Rect2(0, 0, 480, 270), _mat("env_light"))
	light.z_index = 5
	crt = _rect(Rect2(0, 0, 480, 270), _mat("crt_screen", {"line_px": 2.0}))
	crt.z_index = 10
	crt.visible = "--crt" in OS.get_cmdline_user_args()

func _process(delta: float) -> void:
	t += delta
	flash_mat.set_shader_parameter("flash", maxf(0.0, 1.0 - fposmod(t, 1.0) * 6.0))
	dissolve_mat.set_shader_parameter("progress", clampf(fposmod(t * 0.4, 1.4) - 0.2, 0.0, 1.0))
	if fposmod(t, 1.2) < delta:
		splash.burst()
	runner.position = Vector2(330 + 110 * sin(t * 1.6) * 0.5 + 25, 215)
	runner.flip_h = cos(t * 1.6) < 0.0

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_C:
		crt.visible = not crt.visible

func _athlete(at: Vector2, anim: String, mat: Material, label: String) -> void:
	var a := AnimatedSprite2D.new()
	a.sprite_frames = frames
	a.play(anim)
	a.position = at
	a.scale = Vector2(2, 2)
	a.material = mat
	if anim == "shoot":
		a.animation_finished.connect(func(): a.play("shoot"))
	add_child(a)
	_label(label, at + Vector2(-24, 30))

func _mat(name: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SH % name)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

func _rect(r: Rect2, mat: Material) -> ColorRect:
	var c := ColorRect.new()
	c.position = r.position
	c.size = r.size
	c.material = mat
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c

func _label(text: String, at: Vector2) -> void:
	var l := Label.new()
	l.text = text
	l.position = at - Vector2(0, 8)
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_outline_color", Color("06103a"))
	l.add_theme_constant_override("outline_size", 2)
	l.z_index = 20
	add_child(l)
