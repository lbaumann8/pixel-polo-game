extends GutTest
## Dev tooling must never leak into shipped builds. The agent bridge is switched on only through
## the git-ignored game/override.cfg (tools/agent_bridge.sh); if the editor ever writes it into
## project.godot, exported games would try to load an excluded script at boot.

func _text(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func test_project_godot_has_no_dev_only_autoloads_or_plugins() -> void:
	var t := _text("res://project.godot")
	assert_false(t.contains("agent_bridge"), "project.godot must not reference addons/agent_bridge (use tools/agent_bridge.sh)")
	assert_false(t.contains("addons/gut"), "project.godot must not enable GUT (run it with -s addons/gut/gut_cmdln.gd)")


func test_every_export_preset_excludes_dev_folders() -> void:
	var ex := ConfigFile.new()
	assert_eq(ex.load("res://export_presets.cfg"), OK)
	for sec in ex.get_sections():
		if not ex.has_section_key(sec, "platform"):
			continue
		var excl := (String(ex.get_value(sec, "exclude_filter", "")).split(",") as Array).map(func(x): return String(x).strip_edges())
		var name := String(ex.get_value(sec, "name"))
		assert_true(excl.has("tests/*"), "%s excludes tests/*" % name)
		assert_true(excl.has("sandbox/*"), "%s excludes sandbox/*" % name)
		var all_addons := excl.has("addons/*")
		assert_true(all_addons or (excl.has("addons/gut/*") and excl.has("addons/agent_bridge/*")), "%s excludes GUT and the agent bridge" % name)
