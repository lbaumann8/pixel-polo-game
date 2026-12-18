// Pixel Polo shader library. Menu / pack-opening background: diagonal stripes in two colours that
// scroll in whole pixels, plus an optional pulse for reveals. Apply to a ColorRect.
shader_type canvas_item;

uniform vec4 color_a : source_color = vec4(0.165, 0.408, 0.961, 1.0); // UI.BG
uniform vec4 color_b : source_color = vec4(0.114, 0.290, 0.722, 1.0); // UI.PANEL
uniform float stripe = 12.0;     // stripe width in screen px
uniform float pixel_size = 1.0;
uniform float speed = 20.0;      // px per second
uniform float pulse : hint_range(0.0, 1.0) = 0.0;   // tween up on a rare reveal
uniform vec4 pulse_color : source_color = vec4(1.0, 0.824, 0.247, 1.0);

void fragment() {
	vec2 p = floor(FRAGCOORD.xy / pixel_size) * pixel_size;
	float s = mod(floor((p.x + p.y + floor(TIME * speed)) / stripe), 2.0);
	vec3 c = mix(color_a.rgb, color_b.rgb, s);
	c = mix(c, pulse_color.rgb, pulse * 0.5 * s);
	COLOR = vec4(c, 1.0);
}
