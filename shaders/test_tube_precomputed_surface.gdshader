shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform vec2 surface_normal = vec2(0.0, -1.0);
uniform vec4 liquid_state = vec4(0.0, 0.18, 0.0, 1.0);
uniform vec4 impact_state = vec4(0.0, 0.0, 0.0, 0.0);

void vertex() {
	// UV.y marks only the precomputed meniscus and its two clipped highlights.
	// The liquid body stays fixed; the shader moves the existing surface mesh.
	if (UV.y > 0.5) {
		float normalized_x = clamp(UV.x, -1.0, 1.0);
		float edge_envelope = pow(max(0.0, 1.0 - normalized_x * normalized_x), 0.55);
		float maximum_wave = 0.35 + liquid_state.y * 2.25 + abs(liquid_state.z) * 1.35;
		float secondary_wave = 0.18 + liquid_state.y * 0.48 + abs(liquid_state.z) * 0.50;
		float wave_one = sin(liquid_state.x + normalized_x * 3.1) * maximum_wave;
		float wave_two = sin(liquid_state.x * 1.37 - normalized_x * 6.3) * secondary_wave;
		float wave_offset = (wave_one + wave_two) * edge_envelope * 0.20;

		// A single short-lived impact pulse travels outward from the contact
		// point. It is shader-only: no liquid mesh or geometry is rebuilt.
		if (impact_state.x > 0.001 && impact_state.y < impact_state.w) {
			float impact_age = max(impact_state.y, 0.0);
			float impact_distance = abs(normalized_x - impact_state.z);
			float ripple_front = impact_age * 2.25;
			float ripple_band = exp(-pow((impact_distance - ripple_front) / 0.14, 2.0));
			float ripple_oscillation = sin(impact_age * 31.0 - impact_distance * 5.2);
			float settle = 1.0 - smoothstep(0.46, impact_state.w, impact_age);
			float contact_splash = exp(-impact_age * 10.0)
				* exp(-pow((normalized_x - impact_state.z) / 0.11, 2.0));
			float impact_wave = (
				ripple_band * ripple_oscillation * 0.95
				+ contact_splash * 2.8
			) * impact_state.x * settle;
			wave_offset -= impact_wave;
		}

		VERTEX += surface_normal * wave_offset;
	}
}

void fragment() {
	// Preserve the mesh's per-vertex liquid gradient without sampling a texture.
	COLOR = COLOR;
}
