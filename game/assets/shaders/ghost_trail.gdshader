// Pixel Polo shader library. Motion trail afterimage: a sprite copy drawn as a flat silhouette in
// `tint`, alpha stepped by `life` (1 new -> 0 gone). Used by sandbox/fx/motion_trail.gd, which
// drops copies behind a fast mover (a counterattack sprint, a skip shot).
shader_type canvas_item;

uniform vec4 tint : source_color = vec4(0.561, 0.816, 0.961, 1.0);  // UI.WATER_SHINE
uniform float life : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float a = texture(TEXTURE, UV).a;
	float stepped = life > 0.66 ? 0.6 : (life > 0.33 ? 0.35 : 0.15);
	COLOR = vec4(tint.rgb, a * stepped);
}
