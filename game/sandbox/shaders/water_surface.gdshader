// Pixel Polo shader library. Stylised pool water for menus, cards and arenas: three game water
// tones in bands that ripple in whole pixels, with drifting shine flecks. Apply to a ColorRect;
// `pixel_size` = the canvas pixels per art pixel (1 at the game's 480x270).
shader_type canvas_item;

uniform vec4 deep : source_color = vec4(0.027, 0.365, 0.863, 1.0);   // UI.WATER_DEEP
uniform vec4 mid : source_color = vec4(0.031, 0.412, 0.961, 1.0);    // UI.WATER
uniform vec4 light : source_color = vec4(0.086, 0.533, 1.0, 1.0);    // UI.WATER_LIGHT
uniform vec4 shine : source_color = vec4(0.561, 0.816, 0.961, 1.0);  // UI.WATER_SHINE
uniform float pixel_size = 1.0;
uniform float speed = 0.6;
uniform float fps = 8.0;   // animate in steps like hand-drawn frames

void fragment() {
	vec2 p = floor(FRAGCOORD.xy / pixel_size);
	float t = floor(TIME * fps) / fps * speed;
	float w = sin(p.x * 0.18 + t * 2.0) + sin(p.y * 0.31 - t * 1.3) + sin((p.x + p.y) * 0.07 + t);
	vec4 c = w > 1.2 ? light : (w > -0.8 ? mid : deep);
	float fleck = fract(sin(dot(floor(p / vec2(6.0, 3.0)) + floor(t * 2.0), vec2(12.9898, 78.233))) * 43758.5453);
	if (fleck > 0.985 && mod(p.x, 6.0) < 2.0 && mod(p.y, 3.0) < 1.0) {
		c = shine;
	}
	COLOR = c;
}
