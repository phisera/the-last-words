shader_type canvas_item;


uniform vec4 key_colour : source_color = vec4(0.78, 0.82, 0.98, 1.0);

uniform float tolerance : hint_range(0.0, 1.0) = 0.22;

uniform float softness : hint_range(0.001, 0.4) = 0.08;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);

	float distance_from_key = distance(tex.rgb, key_colour.rgb);
	float keep = smoothstep(tolerance, tolerance + softness, distance_from_key);

	COLOR = vec4(tex.rgb, tex.a * keep);
}
