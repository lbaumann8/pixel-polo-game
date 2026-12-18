// Pixel Polo shader library. The selected / controlled player: a pulsing 1 px rim in `rim_color`
// plus a slight brighten. Cheap: 4 taps. Use on the swimmer's sprite (needs 1 px transparent margin).
shader_type canvas_item;
// (COLOR arrives as texture x modulate in Godot 4: used as it is, never multiplied by the texture again)

uniform vec4 rim_color : source_color = vec4(1.0, 0.824, 0.247, 1.0); // UI.GOLD
uniform float pulse_speed = 4.0;
uniform float brighten : hint_range(0.0, 0.5) = 0.12;

void fragment() {
	vec4 c = COLOR;
	float pulse = step(0.0, sin(TIME * pulse_speed));   // on/off blink, not a fade
	if (c.a < 0.5) {
		vec2 px = TEXTURE_PIXEL_SIZE;
		float a = texture(TEXTURE, UV + vec2(px.x, 0.0)).a + texture(TEXTURE, UV - vec2(px.x, 0.0)).a
			+ texture(TEXTURE, UV + vec2(0.0, px.y)).a + texture(TEXTURE, UV - vec2(0.0, px.y)).a;
		c = (a > 0.5 && pulse > 0.5) ? rim_color : vec4(0.0);
	} else {
		c.rgb = min(c.rgb + brighten * pulse, vec3(1.0));
	}
	COLOR = c;
}
