// Pixel Polo shader library. Optional retro screen (a settings toggle, replays, the title): reads the
// screen, darkens every other row (scanlines) and adds a mild stepped vignette. Full-screen ColorRect
// on top. Cost: one screen read per pixel; keep it off by default on low-end phones.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float line_px = 3.0;          // screen px per scanline pair (3 at 1440x810 = one art pixel)
uniform float line_dark : hint_range(0.0, 0.6) = 0.18;
uniform float vignette : hint_range(0.0, 1.0) = 0.25;

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float row = mod(floor(FRAGCOORD.y), line_px);
	c *= row < 1.0 ? 1.0 - line_dark : 1.0;
	vec2 d = abs(SCREEN_UV - 0.5) * 2.0;
	c *= 1.0 - vignette * floor(dot(d, d) * 4.0) / 8.0;
	COLOR = vec4(c, 1.0);
}
