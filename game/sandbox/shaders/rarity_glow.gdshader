// Pixel Polo shader library. Collectible rarity: a diagonal sheen band sweeps across the card art
// every `period` seconds, and the frame's light pixels shimmer in `glow_color`. Stepped in whole
// pixels (pixel_size = the card's texture px) so it never smears. Set `strength` per rarity:
// common 0, rare 0.35, epic 0.6, legendary 1.
shader_type canvas_item;
// (COLOR arrives as texture x modulate in Godot 4: used as it is, never multiplied by the texture again)

uniform vec4 glow_color : source_color = vec4(1.0, 0.824, 0.247, 1.0); // UI.GOLD
uniform float strength : hint_range(0.0, 1.0) = 0.6;
uniform float period = 2.4;
uniform float band = 0.12;

void fragment() {
	vec4 c = COLOR;
	vec2 cell = floor(UV / TEXTURE_PIXEL_SIZE) * TEXTURE_PIXEL_SIZE;   // snap to the texture's pixels
	float t = fract(TIME / period) * 2.0 - 0.5;                        // sweep from off-card to off-card
	float d = abs((cell.x + cell.y) * 0.5 - t);
	float sheen = step(d, band) * strength;
	float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	float shimmer = step(0.7, lum) * step(0.5, fract(TIME * 3.0 + cell.y * 8.0)) * strength * 0.35;
	c.rgb = mix(c.rgb, glow_color.rgb, clamp(sheen * 0.55 + shimmer, 0.0, 1.0));
	COLOR = c;
}
