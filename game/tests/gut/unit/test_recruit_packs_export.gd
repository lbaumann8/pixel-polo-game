extends GutTest
## RECRUIT PACKS ship: every script, scene, shader, image and sound the packs use lives outside the
## folders the export presets leave out (sandbox/, tests/, addons/), nothing shipped refers to
## sandbox/, and every sound the opening asks for exists.

const SHIP_DIRS := ["res://src", "res://assets"]

func _files(dir: String, out: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_files(dir.path_join(d), out)

func test_nothing_shipped_refers_to_the_sandbox() -> void:
	var files: Array = []
	for d in SHIP_DIRS:
		_files(d, files)
	var bad: Array = []
	for f in files:
		if not (String(f).ends_with(".gd") or String(f).ends_with(".tscn") or String(f).ends_with(".tres") or String(f).ends_with(".gdshader")):
			continue
		var t := FileAccess.get_file_as_string(f)
		if t.contains("res://sandbox/"):
			bad.append(f)
	assert_eq(bad, [], "no shipped file loads from sandbox/")

func test_pack_classes_and_assets_are_in_shipped_folders() -> void:
	for cls in ["PackOpening", "PackView", "PackFx", "RecruitCard", "StarUpgradeAnimator", "UpgradeHud", "PackShop", "RecruitPacks", "PackData"]:
		var path := ""
		for g in ProjectSettings.get_global_class_list():
			if String(g["class"]) == cls:
				path = String(g.path)
		assert_true(path.begins_with("res://src/"), "%s ships (%s)" % [cls, path])
	for pk in PackData.PACKS:
		assert_true(ResourceLoader.exists("res://assets/packs/pack_%s.png" % String(pk.art)), "wrapper art: " + String(pk.art))
	for f in ["card_back", "star_fx"]:
		assert_true(ResourceLoader.exists("res://assets/packs/%s.png" % f), "art: " + f)
	assert_true(ResourceLoader.exists("res://src/ui/screens/pack_open.gd"), "the opening screen")

func test_every_pack_sound_exists() -> void:
	var names := ["pk_select", "pk_buy", "pk_coins", "pk_enter", "pk_rustle", "pk_tear", "pk_rise", "pk_flip", "pk_summary",
		"rv_common", "rv_uncommon", "rv_rare", "rv_epic", "rv_legendary",
		"st_appear", "st_tap", "st_soft", "st_one", "st_up2", "st_up3", "st_up4", "st_up5"]
	for n in names:
		assert_true(ResourceLoader.exists("res://assets/audio/%s.wav" % n), "sound: " + n)
	for n in ["pk_select", "pk_buy", "pk_coins"]:
		assert_true(n in Sfx.SFX_NAMES, "the shop's sounds are registered with Sfx: " + n)
