extends SceneTree
## Aseprite-style sprite-sheet JSON (frames + meta.frameTags) -> Godot SpriteFrames (.tres).
## Works with sheets from Aseprite (--format json-array), SpriteKiln, LibreSprite and tools/art/*.py.
##
##   godot --headless --path game -s ../tools/godot/sheet_to_spriteframes.gd -- res://path/sheet.json [res://out.tres]
##
## One animation per frame tag (all frames as "default" if there are no tags). FPS comes from the
## tag's first frame duration; per-frame durations become relative frame durations. Loops unless the
## tag name starts with "shoot", "hit", "die" or "once_" (one-shot clips).

const ONE_SHOT := ["shoot", "hit", "die", "once_"]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("usage: -- res://sheet.json [res://out.tres]")
		quit(2)
		return
	var json_path: String = args[0]
	var out_path: String = args[1] if args.size() > 1 else json_path.get_basename() + "_frames.tres"
	var data = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	if data == null:
		printerr("cannot read ", json_path)
		quit(1)
		return
	var frames: Array = data["frames"] if data["frames"] is Array else (data["frames"] as Dictionary).values()
	var image_path: String = json_path.get_base_dir().path_join(String(data["meta"]["image"]))
	var tex: Texture2D = load(image_path)
	if tex == null:
		printerr("cannot load ", image_path, " (run an --import first)")
		quit(1)
		return
	var tags: Array = data["meta"].get("frameTags", [])
	if tags.is_empty():
		tags = [{"name": "default", "from": 0, "to": frames.size() - 1}]
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for tag in tags:
		var anim := String(tag["name"])
		var from := int(tag["from"])
		var to := int(tag["to"])
		var base_ms := float(frames[from].get("duration", 100))
		sf.add_animation(anim)
		sf.set_animation_speed(anim, 1000.0 / base_ms)
		sf.set_animation_loop(anim, not ONE_SHOT.any(func(p): return anim.begins_with(p)))
		for i in range(from, to + 1):
			var r: Dictionary = frames[i]["frame"]
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(r["x"], r["y"], r["w"], r["h"])
			sf.add_frame(anim, at, float(frames[i].get("duration", base_ms)) / base_ms)
	var err := ResourceSaver.save(sf, out_path)
	print("%s: %d animations -> %s (%s)" % [json_path, sf.get_animation_names().size(), out_path, error_string(err)])
	quit(0 if err == OK else 1)
