// Pixel Polo shader library. Impact flash: the sprite turns solid `flash_color` while `flash` is 1.
// Tween `flash` 1 -> 0 over ~0.12 s on a hit, a save or a steal. Alpha is kept, so the silhouette stays.
shader_type canvas_item;
// (COLOR arrives as texture x modulate in Godot 4: used as it is, never multiplied by the texture again)

uniform vec4 flash_color : source_color = vec4(1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 c = COLOR;
	// stepped, not smooth: two levels keep it reading as pixel art
	float f = flash > 0.66 ? 1.0 : (flash > 0.2 ? 0.5 : 0.0);
	COLOR = vec4(mix(c.rgb, flash_color.rgb, f), c.a);
}
