class_name SandboxPlayerCard
extends Control
## A collectible player card, drawn in the game's UI palette and fonts at 1x (96x136 art pixels).
## Meant to be rendered into a SubViewport so its texture can take rarity_glow.gdshader.

const SIZE := Vector2i(96, 136)
const RARITY := {
	"common": {"frame": Color("d3dbe6"), "glow": 0.0},
	"rare": {"frame": Color("5cc8ff"), "glow": 0.35},
	"epic": {"frame": Color("ff8cc0"), "glow": 0.6},
	"legendary": {"frame": Color("ffd23f"), "glow": 1.0},
}

@export var player_name := "JAMIE VALE"
@export var position_code := "DRIVER"
@export var school := "PIXEL POLO U"
@export var overall := 84
@export var rarity := "epic"
@export var stats := {"SHT": 86, "SPD": 81, "IQ": 79, "DEF": 72}
@export var portrait: Texture2D

var _font_big: Font
var _font_small: Font

func _ready() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	_font_big = load("res://assets/fonts/Jersey10-Regular.ttf")
	_font_small = load("res://assets/fonts/Tiny5-Regular.ttf")

func _draw() -> void:
	var frame: Color = RARITY.get(rarity, RARITY.common).frame
	var ink := Color("06103a")
	# frame, inner panel, header band
	draw_rect(Rect2(0, 0, SIZE.x, SIZE.y), ink)
	draw_rect(Rect2(1, 1, SIZE.x - 2, SIZE.y - 2), frame)
	draw_rect(Rect2(4, 4, SIZE.x - 8, SIZE.y - 8), Color("1d4ab8"))
	# portrait window: pool water with the athlete
	var win := Rect2(8, 18, SIZE.x - 16, 64)
	draw_rect(win, Color("0869f5"))
	for y in range(int(win.position.y) + 44, int(win.end.y)):
		draw_rect(Rect2(win.position.x, y, win.size.x, 1), Color("075ddc") if y % 3 else Color("1688ff"))
	if portrait:
		var s := 2.0
		var p := Vector2(win.position.x + (win.size.x - portrait.get_width() * s) / 2.0, win.end.y - portrait.get_height() * s - 4)
		draw_texture_rect(portrait, Rect2(p, portrait.get_size() * s), false)
	draw_rect(win, ink, false, 1.0)
	# overall + position badge
	draw_rect(Rect2(6, 5, 22, 12), ink)
	draw_string(_font_big, Vector2(8, 15), str(overall), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("ffd23f"))
	draw_string(_font_small, Vector2(31, 13), position_code, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
	# name plate
	draw_rect(Rect2(6, 84, SIZE.x - 12, 13), Color("4b5068"))
	draw_rect(Rect2(6, 96, SIZE.x - 12, 1), Color("323650"))
	draw_string(_font_small, Vector2(6, 94), player_name, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x - 12, 8, Color.WHITE)
	# stat bars
	var y := 99
	for k in stats:
		var v := int(stats[k])
		draw_string(_font_small, Vector2(9, y + 6), k, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("c3d4ff"))
		draw_rect(Rect2(30, y + 1, 52, 4), ink)
		draw_rect(Rect2(30, y + 1, int(52.0 * v / 99.0), 4), Color("7fe35f") if v >= 80 else Color("ffb13b"))
		draw_string(_font_small, Vector2(84, y + 6), str(v), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
		y += 6
	draw_string(_font_small, Vector2(0, SIZE.y - 5), school, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 8, frame.darkened(0.1))

## The rarity_glow strength for this card's rarity.
func glow_strength() -> float:
	return float(RARITY.get(rarity, RARITY.common).glow)

## A SubViewport holding a card, plus a TextureRect showing it with the rarity glow.
static func make_glowing(parent: Node, at: Vector2, setup: Callable) -> TextureRect:
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.transparent_bg = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	var card := SandboxPlayerCard.new()
	setup.call(card)
	vp.add_child(card)
	parent.add_child(vp)
	var tr := TextureRect.new()
	tr.texture = vp.get_texture()
	tr.position = at
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := ShaderMaterial.new()
	m.shader = preload("res://sandbox/shaders/rarity_glow.gdshader")
	m.set_shader_parameter("strength", card.glow_strength())
	m.set_shader_parameter("glow_color", RARITY.get(card.rarity, RARITY.common).frame)
	tr.material = m
	parent.add_child(tr)
	return tr
