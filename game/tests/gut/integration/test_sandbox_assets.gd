extends GutTest
## The toolchain's generated assets load and behave in Godot (sandbox only, nothing shipped).

func test_athlete_spriteframes_have_idle_and_shoot() -> void:
	var sf: SpriteFrames = load("res://sandbox/athlete/athlete_frames.tres")
	assert_not_null(sf)
	assert_true(sf.has_animation("idle") and sf.has_animation("shoot"))
	assert_eq(sf.get_frame_count("idle"), 4)
	assert_eq(sf.get_frame_count("shoot"), 4)
	assert_true(sf.get_animation_loop("idle"), "idle loops")
	assert_false(sf.get_animation_loop("shoot"), "a shot plays once")
	assert_eq(sf.get_frame_texture("idle", 0).get_size(), Vector2(24, 24))


func test_athlete_sheet_imports_pixel_perfect() -> void:
	var img := (load("res://sandbox/athlete/athlete_sheet.png") as Texture2D).get_image()
	assert_eq(img.get_size(), Vector2i(192, 24))
	img.decompress()
	var partial := 0
	for y in img.get_height():
		for x in img.get_width():
			var a := img.get_pixel(x, y).a
			if a > 0.0 and a < 1.0:
				partial += 1
	assert_eq(partial, 0, "no half-transparent pixels (crisp edges)")


func test_generated_sfx_match_the_house_format() -> void:
	for path in ["res://sandbox/audio/pack_open.wav", "res://sandbox/audio/rare_reveal.wav"]:
		var s: AudioStreamWAV = load(path)
		assert_not_null(s, path)
		assert_eq(s.mix_rate, 22050, path)
		assert_false(s.stereo, path + " is mono")
		assert_between(s.get_length(), 0.1, 1.5, path + " is a short effect")


func test_card_and_fx_instantiate() -> void:
	var card := SandboxPlayerCard.new()
	card.rarity = "legendary"
	add_child_autofree(card)
	assert_eq(card.glow_strength(), 1.0)
	assert_eq(Vector2i(card.size), SandboxPlayerCard.SIZE)
	var splash: CPUParticles2D = autofree(load("res://sandbox/fx/splash_burst.tscn").instantiate())
	add_child(splash)
	splash.burst()
	assert_true(splash.emitting)


func test_every_library_shader_compiles() -> void:
	for f in DirAccess.get_files_at("res://sandbox/shaders"):
		if f.ends_with(".gdshader"):
			var sh: Shader = load("res://sandbox/shaders/" + f)
			assert_not_null(sh, f)
			assert_gt(sh.get_shader_uniform_list().size(), 0, f + " exposes its uniforms")
