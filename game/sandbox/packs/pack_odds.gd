class_name PackOdds
extends Control
## THE PACKS' ODDS, as the store shows them (sandbox until approved): for every pack its four
## upgrade chances (one tap's chance of climbing from each rating) and, worked out from the real
## four-tap rule (RecruitPacks.final_odds), its chance of each final rating. Both, side by side,
## so a tap's chance is never mistaken for the chance of a five-star recruit.

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sz := get_viewport_rect().size
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.chunky(Deck.NAVY, UI.GOLD, false, false, 6, 4))
	panel.position = Vector2(8, 30)
	panel.custom_minimum_size = Vector2(sz.x - 16, 0)
	add_child(panel)
	var v := UI.vbox(4)
	panel.add_child(v)
	var head := UI.label("PACK ODDS: EVERY RECRUIT STARTS AT 1 STAR AND GETS 4 UPGRADE TAPS", 8, UI.GOLD, "caps")
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	var row := UI.hbox(6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	for pk in PackData.PACKS:
		var col := UI.vbox(1)
		col.custom_minimum_size = Vector2(140, 0)
		row.add_child(col)
		col.add_child(UI.label("%s  -  %d COINS" % [pk.name, int(pk.price)], 8, UI.TEXT, "caps"))
		col.add_child(UI.label("CHANCE PER TAP", 8, UI.DIM, "caps"))
		for ln in RecruitPacks.upgrade_lines(String(pk.id)):
			col.add_child(_line(String(ln[0]), String(ln[1]), UI.TEXT))
		col.add_child(UI.label("FINAL RATING (EACH RECRUIT)", 8, UI.DIM, "caps"))
		for ln in RecruitPacks.final_lines(String(pk.id)):
			col.add_child(_line(String(ln[0]), String(ln[1]), UI.GOLD))   # (one gold: no colour per rating)
	var foot := UI.label("Each tap's result and each recruit are decided when you buy. Odds never change with spending or past packs.", 8, UI.DIM)
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.custom_minimum_size = Vector2(sz.x - 32, 0)
	v.add_child(foot)

func _line(a: String, b: String, col: Color) -> Control:
	var h := UI.hbox(0)
	var l := UI.label(a, 8, col, "body")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var r := UI.label(b, 8, UI.TEXT, "body")
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(r)
	return h
