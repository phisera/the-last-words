shader_type canvas_item;

// Knocks a card's flat background out so only the drawing sits on the ring.
//
// The cards are two-tone — a solid fill with line art on top — so "everything
// close to the fill colour" is exactly the background and nothing else. The
// ring's own colour then shows through the gaps, and the card stops reading as
// a rectangle glued on top.
//
// key_colour is set per sprite in ring.gd by sampling the art's own corner, so
// it works for both the periwinkle uprights and the cream reversed cards
// without anything being typed in by hand.

uniform vec4 key_colour : source_color = vec4(0.78, 0.82, 0.98, 1.0);

// How far from the key colour still counts as background. Too low leaves a
// halo of fill around the ink; too high starts eating the lighter ink.
uniform float tolerance : hint_range(0.0, 1.0) = 0.22;

// The width of the fade at that edge. A hard cut leaves jaggies on the
// antialiased pixels the drawing program left behind.
uniform float softness : hint_range(0.001, 0.4) = 0.08;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);

	float distance_from_key = distance(tex.rgb, key_colour.rgb);
	float keep = smoothstep(tolerance, tolerance + softness, distance_from_key);

	COLOR = vec4(tex.rgb, tex.a * keep);
}
