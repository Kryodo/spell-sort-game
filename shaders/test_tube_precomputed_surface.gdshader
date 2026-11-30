shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform vec2 surface_normal = vec2(0.0, -1.0);
uniform vec4 liquid_state = vec4(0.0, 0.18, 0.0, 1.0);
uniform vec4 impact_state = vec4(0.0, 0.0, 0.0, 0.0);

varying float splash_particle_alpha;

void vertex() {
	splash_particle_alpha = 1.0;

	// These extra triangles belong to the active liquid mesh itself.
	// They launch from the meniscus and fade as droplets, not as an overlay.
	if (UV.y > 1.5) {
		splash_particle_alpha = 0.0;
		if (impact_state.x > 0.001 && impact_state.y < impact_state.w) {
			float impact_age = max(impact_state.y, 0.0);
			float flight_age = max(impact_age - 0.035, 0.0);
			float launch = smoothstep(0.035, 0.080, impact_age);
			float ballistic_height = max(
				0.0,
				78.0 * flight_age - 195.0 * flight_age * flight_age
			);
			float outward_travel = 12.0 * flight_age + 48.0 * flight_age * flight_age;
			float outward_direction = sign(UV.x - impact_state.z);
			vec2 surface_tangent = vec2(surface_normal.y, -surface_normal.x);
			VERTEX += surface_normal * ballistic_height;
			VERTEX += surface_tangent * outward_direction * outward_travel;
			splash_particle_alpha = launch * (
				1.0 - smoothstep(0.25, 0.43, impact_age)
			);
		}
	} else if (UV.y > 0.5) {
		float normalized_x = clamp(UV.x, -1.0, 1.0);
		float edge_envelope = pow(max(0.0, 1.0 - normalized_x * normalized_x), 0.55);
		float maximum_wave = 0.35 + liquid_state.y * 2.25 + abs(liquid_state.z) * 1.35;
		float secondary_wave = 0.18 + liquid_state.y * 0.48 + abs(liquid_state.z) * 0.50;
		float wave_one = sin(liquid_state.x + normalized_x * 3.1) * maximum_wave;
		float wave_two = sin(liquid_state.x * 1.37 - normalized_x * 6.3) * secondary_wave;
		float wave_offset = (wave_one + wave_two) * edge_envelope * 0.20;

		// The impact is a short liquid breakup: a narrow central jet, two
		// uneven side tongues, and small troughs between the raised sheets.
		// This replaces the broad spring-like rebound that looked gelatinous.
		if (UV.y > 0.8 && impact_state.x > 0.001 && impact_state.y < impact_state.w) {
			float impact_age = max(impact_state.y, 0.0);
			float relative_x = normalized_x - impact_state.z;
			float impact_distance = abs(relative_x);
			float settle = 1.0 - smoothstep(0.56, impact_state.w, impact_age);

			float contact_pulse = exp(-pow(impact_age / 0.032, 2.0));
			float crest_envelope = smoothstep(0.012, 0.065, impact_age)
				* exp(-impact_age * 4.8);

			float central_jet = exp(-pow(relative_x / 0.085, 2.0)) * 14.0;
			float left_tongue = exp(-pow((relative_x + 0.17) / 0.075, 2.0)) * 6.0;
			float right_tongue = exp(-pow((relative_x - 0.13) / 0.065, 2.0)) * 4.3;
			float left_recess = exp(-pow((relative_x + 0.29) / 0.075, 2.0)) * 2.1;
			float right_recess = exp(-pow((relative_x - 0.25) / 0.070, 2.0)) * 1.5;
			float irregular_splash = (
				central_jet
				+ left_tongue
				+ right_tongue
				- left_recess
				- right_recess
			) * crest_envelope;

			// A brief inward contact dip precedes the outward liquid breakup.
			float contact_cavity = -3.5
				* exp(-pow(relative_x / 0.12, 2.0))
				* contact_pulse;

			// Keep the travelling ring subdued; it is residual water movement,
			// not the main bouncing shape.
			float ripple_front = impact_age * 1.35;
			float ripple_band = exp(-pow((impact_distance - ripple_front) / 0.105, 2.0));
			float ripple_oscillation = sin(impact_age * 24.0 - impact_distance * 9.0);
			float travelling_ripple = ripple_band * ripple_oscillation
				* 0.32 * exp(-impact_age * 5.0);

			wave_offset += (
				irregular_splash
				+ contact_cavity
				+ travelling_ripple
			) * impact_state.x * settle;

			// The shoulders peel slightly outward as the splash rises.
			vec2 surface_tangent = vec2(surface_normal.y, -surface_normal.x);
			float lateral_envelope = exp(-pow(impact_distance / 0.36, 4.0))
				* crest_envelope;
			float lateral_direction = smoothstep(-0.02, 0.02, relative_x) * 2.0 - 1.0;
			float lateral_spread = lateral_direction * 1.4
				* lateral_envelope * impact_state.x;
			VERTEX += surface_tangent * lateral_spread;
		}

		VERTEX += surface_normal * wave_offset;
	}
}

void fragment() {
	COLOR = COLOR;
	COLOR.a *= splash_particle_alpha;
}
