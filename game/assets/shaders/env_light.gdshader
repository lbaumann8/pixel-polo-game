// Pixel Polo shader library. Arena lighting overlay: a stepped vertical light gradient (floodlights
// from the top), an optional warm/cool tint and a stepped vignette. Put it on a full-screen ColorRect
// above the pool, below the HUD. Banding is deliberate: 4 levels.
shader_type canvas_item;
render_mode blend_mul;

uniform vec4 top_tint : source_color = vec4(1.0, 0.98, 0.92, 1.0);
uniform vec4 bottom_tint : source_color = vec4(0.78, 0.84, 1.0, 1.0);
uniform float vignette : hint_range(0.0, 1.0) = 0.2;
uniform float levels = 4.0;

void fragment() {
	float g = floor(UV.y * levels) / max(levels - 1.0, 1.0);
	vec3 tint = mix(top_tint.rgb, bottom_tint.rgb, g);
	vec2 d = (UV - 0.5) * vec2(2.0, 2.4);
	float r = clamp(dot(d, d) - 0.55, 0.0, 1.0);          // radial, only near the corners
	float dark = 1.0 - vignette * floor(r * levels) / levels;
	COLOR = vec4(tint * dark, 1.0);
}
