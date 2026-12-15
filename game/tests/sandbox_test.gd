extends RefCounted
## THE TEST SANDBOX (Game._enter_test_sandbox, Game.write_allowed): a --test run's files are in its
## own temp folder, and every way the game writes is refused inside the player's save folder.
## The refusals are proved on a DECOY save folder (made inside the sandbox, standing in for the real
## one), never by aiming a write at the player's real files; for the real folder only the guard's
## decision is asked (write_allowed), which writes nothing.
##   godot --headless --path game -- --test sandbox

var r

func run(runner) -> void:
	r = runner
	print("test sandbox")
	var real := ProjectSettings.globalize_path("user://").simplify_path()
	var mine := ProjectSettings.globalize_path(Game.data_dir).simplify_path()
	r.check(Game.test_sandboxed and Game.real_user_dir == real, "the run knows it's sandboxed, and where the real saves are")
	r.check(not mine.begins_with(real) and Game.save_dir == Game.data_dir, "careers, settings and the store default to the sandbox (%s)" % mine)
	r.check(ProjectSettings.globalize_path(Store.SAVE_PATH).begins_with(mine) and ProjectSettings.globalize_path(Game.settings_path()).begins_with(mine), "store.cfg and settings.cfg are the sandbox's")
	# the guard's decision about the real folder (a question only: nothing is written)
	var before := Game.blocked_writes.size()
	var refused_real := ["user://career_slot1.json", "user://settings.cfg", "user://store.cfg", "user://slots.cfg", "user://career_slot1_backup.json", "user://sub/x.json"] \
		.all(func(p): return not Game.write_allowed(p))
	r.check(refused_real and Game.write_allowed(Game.data_dir + "x.json"), "the guard refuses every real save path, allows the sandbox's")
	Game.blocked_writes.resize(before)
	await _decoy()

## The worst case, on a decoy: the guard believes a folder inside the sandbox is the player's, a test
## aims the game straight at it with saving on, and every write is refused, the decoy untouched.
func _decoy() -> void:
	var decoy := Game.data_dir + "decoy_real_saves/"
	DirAccess.make_dir_recursive_absolute(decoy)
	var files := {"career_slot1.json": "{\"decoy\": 1}", "settings.cfg": "[s]\ndecoy=1\n", "store.cfg": "[s]\ndecoy=1\n", "slots.cfg": "[slots]\n"}
	for f in files:
		var h := FileAccess.open(decoy + f, FileAccess.WRITE)
		h.store_string(files[f])
		h.close()
	var saved := [Game.real_user_dir, Game.save_dir, Game.data_dir, Game.test_mode, Game.career, Game.slot]
	var before := Game.blocked_writes.size()
	Game.real_user_dir = ProjectSettings.globalize_path(decoy).simplify_path()
	Game.save_dir = decoy
	Game.data_dir = decoy
	Game.test_mode = false
	var ok := true
	ok = ok and not SafeFile.write_text(decoy + "career_slot1.json", "{}")
	var cf := ConfigFile.new()
	cf.set_value("s", "x", 1)
	ok = ok and not SafeFile.save_config(cf, decoy + "slots.cfg")
	Game.save_settings()
	Game.career = Career.new_game("WAGN", "A", "B", 5)
	Game.slot = 1
	Game.save_career()
	Game.delete_slot(1)
	Game.real_user_dir = saved[0]
	Game.save_dir = saved[1]
	Game.data_dir = saved[2]
	Game.test_mode = saved[3]
	Game.career = saved[4]
	Game.slot = saved[5]
	var tries := Game.blocked_writes.size() - before
	Game.blocked_writes.resize(before)   # (refused on purpose: the run's own audit is for accidents)
	r.check(ok and tries >= 5, "writes, a settings save, a career save and a slot delete at the 'real' folder: all refused (%d)" % tries)
	var same := true
	for f in files:
		same = same and FileAccess.file_exists(decoy + f) and FileAccess.get_file_as_string(decoy + f) == files[f]
	var extra := Array(DirAccess.get_files_at(decoy)).filter(func(f): return not files.has(f))
	r.check(same and extra.is_empty(), "...every file in it exactly as it was, nothing new beside them %s" % str(extra))
