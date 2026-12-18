// Recruit packs: a moving sheen on a pack wrapper. A diagonal band sweeps across every
// `period` seconds; inside it, the wrapper's light pixels turn white and its mid pixels gold.
// Whole colours only (no blending: every pixel stays a palette colour), snapped to the texture's
// pixels, no colour-space conversion (the colours are written as is).
shader_type canvas_item;

uniform float period = 2.8;
uniform float band = 0.05;

void fragment() {
	vec4 c = COLOR;   // (in a Godot 4 canvas_item shader COLOR already holds the texture x modulate)
	vec2 cell = floor(UV / TEXTURE_PIXEL_SIZE) * TEXTURE_PIXEL_SIZE;
	float t = fract(TIME / period) * 2.4 - 0.7;
	float d = abs((cell.x + cell.y * 0.7) - t);
	if (c.a > 0.5 && d < band) {
		float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
		if (lum > 0.7) {
			c.rgb = vec3(1.0);
		} else if (lum > 0.45) {
			c.rgb = vec3(1.0, 0.8235, 0.2471);   // UI.GOLD ffd23f
		}
	}
	COLOR = c;
}
