// Pixel Polo shader library. Pixel dissolve: `progress` 0 = whole, 1 = gone, burning edge in `edge_color`.
// Noise is a hash on the sprite's own pixel grid (no texture), so it dissolves in whole pixels.
// Uses: a released player leaving the roster, a card disintegrating, a scene transition.
shader_type canvas_item;
// (COLOR arrives as texture x modulate in Godot 4: used as it is, never multiplied by the texture again)

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 edge_color : source_color = vec4(1.0, 0.694, 0.231, 1.0); // UI.WARN
uniform float edge_width : hint_range(0.0, 0.3) = 0.08;
uniform float seed = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p + seed, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec4 c = COLOR;
	vec2 cell = floor(UV / TEXTURE_PIXEL_SIZE);
	float n = hash(cell);
	if (n < progress) {
		c.a = 0.0;
	} else if (n < progress + edge_width && progress > 0.0) {
		c.rgb = edge_color.rgb;
	}
	COLOR = c;
}
