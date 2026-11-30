shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform vec2 surface_normal = vec2(0.0, -1.0);
uniform vec4 liquid_state = vec4(0.0, 0.18, 0.0, 1.0);
uniform vec4 impact_state = vec4(0.0, 0.0, 0.0, 0.0);

void vertex() {
	// UV.y marks the active meniscus, its clipped highlights, and the
	// matching upper edge of the liquid body. All move as one continuous surface.
	if (UV.y > 0.5) {
		float normalized_x = clamp(UV.x, -1.0, 1.0);
		float edge_envelope = pow(max(0.0, 1.0 - normalized_x * normalized_x), 0.55);
		float maximum_wave = 0.35 + liquid_state.y * 2.25 + abs(liquid_state.z) * 1.35;
		float secondary_wave = 0.18 + liquid_state.y * 0.48 + abs(liquid_state.z) * 0.50;
		float wave_one = sin(liquid_state.x + normalized_x * 3.1) * maximum_wave;
		float wave_two = sin(liquid_state.x * 1.37 - normalized_x * 6.3) * secondary_wave;
		float wave_offset = (wave_one + wave_two) * edge_envelope * 0.20;

		// The impact profile is applied to the exposed meniscus and its
		// matching body boundary, never to the hidden lower colour surfaces.
		if (UV.y > 0.8 && impact_state.x > 0.001 && impact_state.y < impact_state.w) {
			float impact_age = max(impact_state.y, 0.0);
			float impact_distance = abs(normalized_x - impact_state.z);
			float settle = 1.0 - smoothstep(0.50, impact_state.w, impact_age);

			// A short impact compression is followed by a stronger, damped
			// vertical rebound concentrated around the stream contact point.
			// The surrounding trough keeps the raised centre connected to the
			// liquid instead of making it read like a detached spike.
			float central_core = exp(-pow(impact_distance / 0.16, 2.0));
			float contact_compression = 2.4 * exp(-pow(impact_age / 0.038, 2.0));
			float rebound_oscillation = sin(impact_age * 21.0) * exp(-impact_age * 4.8);
			float vertical_rebound = central_core * (
				contact_compression - rebound_oscillation * 9.5
			);
			float surrounding_trough = exp(-pow((impact_distance - 0.22) / 0.105, 2.0))
				* 1.35 * exp(-impact_age * 5.2);
			float connected_rise = vertical_rebound + surrounding_trough;

			// Keep only a restrained tangential spread; the visible response
			// should read primarily as a compact upward-and-back bounce.
			vec2 surface_tangent = vec2(surface_normal.y, -surface_normal.x);
			float lateral_envelope = exp(-pow(impact_distance / 0.34, 4.0))
				* exp(-impact_age * 5.0);
			float lateral_direction = smoothstep(-0.15, 0.15, normalized_x - impact_state.z) * 2.0 - 1.0;
			float lateral_spread = lateral_direction
				* 0.48 * lateral_envelope * impact_state.x;
			VERTEX += surface_tangent * lateral_spread;

			// The travelling ripple carries the impact outward as the central
			// rebound loses energy and the meniscus returns to its idle motion.
			float ripple_front = impact_age * 1.65;
			float ripple_band = exp(-pow((impact_distance - ripple_front) / 0.12, 2.0));
			float ripple_oscillation = sin(impact_age * 25.0 - impact_distance * 9.0);
			float travelling_ripple = ripple_band * ripple_oscillation * 1.15;

			float impact_wave = (
				connected_rise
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
