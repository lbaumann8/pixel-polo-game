class_name SandboxMotionTrail
extends Node2D
## Afterimages behind a moving Sprite2D / AnimatedSprite2D parent: every `every` frames a flat
## silhouette copy (ghost_trail.gdshader) is left behind and fades in 3 stepped levels.

@export var every := 3
@export var lifetime := 0.25
@export var min_speed := 40.0     # px/s: slower than this leaves no trail
const SHADER := preload("res://sandbox/shaders/ghost_trail.gdshader")
var _n := 0
var _last := Vector2.ZERO

func _ready() -> void:
	top_level = true
	_last = get_parent().global_position

func _process(delta: float) -> void:
	var src := get_parent() as Node2D
	var speed := src.global_position.distance_to(_last) / maxf(delta, 0.0001)
	_last = src.global_position
	_n += 1
	if _n % every != 0 or speed < min_speed:
		return
	var g := Sprite2D.new()
	if src is AnimatedSprite2D:
		var a := src as AnimatedSprite2D
		g.texture = a.sprite_frames.get_frame_texture(a.animation, a.frame)
	elif src is Sprite2D:
		g.texture = (src as Sprite2D).texture
	else:
		return
	g.global_position = src.global_position
	g.scale = src.scale
	g.flip_h = src.get("flip_h") == true
	g.z_index = src.z_index - 1
	var m := ShaderMaterial.new()
	m.shader = SHADER
	g.material = m
	add_child(g)
	var tw := g.create_tween()
	tw.tween_method(func(v: float): m.set_shader_parameter("life", v), 1.0, 0.0, lifetime)
	tw.tween_callback(g.queue_free)
