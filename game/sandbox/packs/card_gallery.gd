extends Control
## Sandbox: a recruit card of each star rating face up (top, with the reveal's gold halo) and face
## down (bottom: the same back at every rating). Run:
##   godot --path game res://sandbox/packs/card_gallery.tscn [-- --shot out.png]

func _ready() -> void:
	theme = UI.theme
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var c := PackShot.demo_career()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for s in range(1, PackData.MAX_STARS + 1):
		var p := RecruitPacks.make_recruit(rng, s, {})
		p.id = 9000 + s
		var card := RecruitCard.new().setup(p, s, c.team())
		card.flip = 1.0
		card.glow = [0, 0, 0, 0, 1, 2][s]
		card.position = Vector2(8 + (s - 1) * 94, 16)
		add_child(card)
		var back := RecruitCard.new().setup(p, s, c.team())
		back.flip = 0.0
		back.position = Vector2(8 + (s - 1) * 94, 146)
		add_child(back)
	var title := UI.label("RECRUIT CARDS: 1 TO 5 STARS, FACE UP AND FACE DOWN", 8, UI.TEXT, "caps")
	title.position = Vector2(6, 3)
	add_child(title)
	PackShot.maybe_shoot(self, float(PackShot.arg("--wait", "0.6")))
