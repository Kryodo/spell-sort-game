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

		// Only the active meniscus and its connected liquid-body edge carry
		// UV.y > 0.8. The splash therefore deforms the liquid itself, not a
		// separate overlay or the hidden lower-colour surfaces.
		if (UV.y > 0.8 && impact_state.x > 0.001 && impact_state.y < impact_state.w) {
			float impact_age = max(impact_state.y, 0.0);
			float impact_distance = abs(normalized_x - impact_state.z);
			float settle = 1.0 - smoothstep(0.52, impact_state.w, impact_age);

			// A broad central rise with two smaller shoulders creates an
			// irregular liquid crest that remains attached to the top boundary.
			float contact_decay = exp(-impact_age * 5.0);
			float central_crest = exp(-pow(impact_distance / 0.135, 2.0))
				* 5.4 * contact_decay;
			float left_crest = exp(-pow((normalized_x - (impact_state.z - 0.085)) / 0.045, 2.0))
				* 1.7 * exp(-impact_age * 5.8);
			float right_crest = exp(-pow((normalized_x - (impact_state.z + 0.085)) / 0.045, 2.0))
				* 1.7 * exp(-impact_age * 5.8);

			// The reaction then travels outwards along the same meniscus as a
			// restrained wave before settling back into the idle surface motion.
			float ripple_front = impact_age * 1.65;
			float ripple_band = exp(-pow((impact_distance - ripple_front) / 0.12, 2.0));
			float ripple_oscillation = sin(impact_age * 25.0 - impact_distance * 9.0);
			float travelling_ripple = ripple_band * ripple_oscillation * 1.15;

			float impact_wave = (
				central_crest
				+ left_crest
				+ right_crest
				+ travelling_ripple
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
