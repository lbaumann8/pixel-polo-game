extends CPUParticles2D
## A water splash in whole pixels: square particles (no texture), the game's water colours.
## CPUParticles2D on purpose: identical on web, mobile and desktop under GL Compatibility.

func _init() -> void:
	one_shot = true
	emitting = false
	amount = 40
	lifetime = 0.9
	explosiveness = 0.95
	direction = Vector2(0, -1)
	spread = 55.0
	gravity = Vector2(0, 320)
	initial_velocity_min = 60.0
	initial_velocity_max = 130.0
	scale_amount_min = 2.0
	scale_amount_max = 3.0
	emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	emission_rect_extents = Vector2(5, 1)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	g.colors = PackedColorArray([Color("ffffff"), Color("8fd0f5"), Color("1688ff"), Color("1688ff", 0.0)])
	color_ramp = g

## Fire one burst (call again to restart it).
func burst() -> void:
	restart()
	emitting = true
