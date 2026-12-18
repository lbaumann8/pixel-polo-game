class_name UpgradeHud
extends Control
## THE TAPS LEFT (recruit packs): under the face-down card, four pips and
## the words (4 TAPS REMAINING; MAX RATING! once five stars ends it early). The stars themselves
## are StarUpgradeAnimator's. PackOpening drives it:
##   set_state(stars, taps_left)   what it shows (a pip going out is pressed in for a moment)
## Whole pixels only, no alpha; the same gold at every rating.

const HOLLOW := Color("1b2342")   # Deck.STAR_HOLLOW
const OPEN := Color("7886aa")     # Deck.STAR_OPEN

var stars := 1
var taps_left := 4
var pip_top := Vector2.ZERO    # the pips' row: its centre x, its top y
var show_pips := true
var maxed := false             # the rating can't climb further (the label says so)
var motion := true
var _spent := -1               # the pip that just went out
var _spent_t := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func set_state(s: int, left: int) -> void:
	if left < taps_left:
		_spent = PackData.TAPS - taps_left
		_spent_t = 0.18 if motion else 0.0
	stars = clampi(s, 0, PackData.MAX_STARS)
	taps_left = maxi(0, left)
	queue_redraw()

func _process(delta: float) -> void:
	if _spent_t > 0.0:
		_spent_t = maxf(0.0, _spent_t - delta)
		queue_redraw()

func _draw() -> void:
	if not visible or not show_pips:
		return
	var n := PackData.TAPS
	var w := n * 6 + (n - 1) * 3
	var x0 := roundf(pip_top.x - w / 2.0)
	var y := roundf(pip_top.y)
	var used := n - taps_left
	for i in n:
		var r := Rect2(x0 + i * 9, y, 6, 6)
		if i == _spent and _spent_t > 0.0:
			r.position.y += 1.0   # (the tap pressing it in)
		draw_rect(r, UI.INK)
		if i >= used:
			draw_rect(r.grow(-1), UI.GOLD)
			draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(2, 1)), Color.WHITE)
		else:
			draw_rect(r.grow(-1), OPEN)        # a used tap: an empty socket, still clearly one of four
			draw_rect(r.grow(-2), HOLLOW)
	var text := "MAX RATING!" if maxed else ("%d TAP%s REMAINING" % [taps_left, "" if taps_left == 1 else "S"])
	if taps_left > 0 or maxed:
		var tw := ceilf(Deck.font_of("caps").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x)
		var cx := roundf(pip_top.x)
		draw_rect(Rect2(cx - roundf(tw / 2.0) - 3, y + 8, tw + 6, 10), UI.INK)   # (a plate: legible over any light)
		Deck.text(self, x0 - 60, y + 13, text, 8, UI.GOLD if maxed else UI.TEXT, "caps", 1, w + 120)
