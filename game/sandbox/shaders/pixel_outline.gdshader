// Pixel Polo shader library (original, MIT like the project). GL Compatibility, web and mobile safe.
// 1 px outline around a sprite's opaque pixels, drawn inside the frame (leave 1 px of transparent margin).
shader_type canvas_item;
// (COLOR arrives as texture x modulate in Godot 4: used as it is, never multiplied by the texture again)

uniform vec4 outline_color : source_color = vec4(0.024, 0.063, 0.227, 1.0); // UI.INK
uniform bool diagonals = false;   // 8-neighbour outline (rounder) instead of 4-neighbour (crisper)

void fragment() {
	vec4 c = COLOR;
	if (c.a < 0.5) {
		vec2 px = TEXTURE_PIXEL_SIZE;
		float a = texture(TEXTURE, UV + vec2(px.x, 0.0)).a + texture(TEXTURE, UV - vec2(px.x, 0.0)).a
			+ texture(TEXTURE, UV + vec2(0.0, px.y)).a + texture(TEXTURE, UV - vec2(0.0, px.y)).a;
		if (diagonals) {
			a += texture(TEXTURE, UV + px).a + texture(TEXTURE, UV - px).a
				+ texture(TEXTURE, UV + vec2(px.x, -px.y)).a + texture(TEXTURE, UV + vec2(-px.x, px.y)).a;
		}
		c = a > 0.5 ? outline_color : vec4(0.0);   // (where the sprite is clear COLOR is 0: the outline's own colour)
	}
	COLOR = c;
}
