shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform vec2 surface_normal = vec2(0.0, -1.0);
uniform vec4 liquid_state = vec4(0.0, 0.18, 0.0, 1.0);

void vertex() {
	// UV.y marks only the precomputed meniscus and its two clipped highlights.
	// The liquid body stays fixed; the shader moves the existing surface mesh.
	float wave_weight = clamp(UV.y, 0.0, 1.0);
	if (wave_weight > 0.001) {
		float normalized_x = clamp(UV.x, -1.0, 1.0);
		float edge_envelope = pow(max(0.0, 1.0 - normalized_x * normalized_x), 0.55);
		float maximum_wave = 0.35 + liquid_state.y * 2.25 + abs(liquid_state.z) * 1.35;
		float secondary_wave = 0.18 + liquid_state.y * 0.48 + abs(liquid_state.z) * 0.50;
		float wave_one = sin(liquid_state.x + normalized_x * 3.1) * maximum_wave;
		float wave_two = sin(liquid_state.x * 1.37 - normalized_x * 6.3) * secondary_wave;
		float wave_offset = (wave_one + wave_two) * edge_envelope * 0.20;
		VERTEX += surface_normal * wave_offset * wave_weight;
	}
}

void fragment() {
	// Preserve the mesh's per-vertex liquid gradient without sampling a texture.
	COLOR = COLOR;
}
