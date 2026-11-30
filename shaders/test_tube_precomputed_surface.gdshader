shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform vec2 surface_normal = vec2(0.0, -1.0);
uniform vec4 liquid_state = vec4(0.0, 0.18, 0.0, 1.0);
uniform vec4 pour_state = vec4(0.0, 0.0, 0.0, 0.0);

varying float splash_particle_alpha;

void vertex() {
	splash_particle_alpha = 1.0;

	// One central droplet repeatedly lifts from the top of the pouring plume.
	if (UV.y > 1.5) {
		splash_particle_alpha = 0.0;
		if (pour_state.x > 0.001) {
			float active_pour = pour_state.z;
			float release = pour_state.w;
			float droplet_lift = 0.0;

			if (active_pour > 0.5) {
				float bounce_phase = mod(pour_state.y, 0.62) / 0.62;
				droplet_lift = 4.0 * 13.0 * bounce_phase * (1.0 - bounce_phase);
				float takeoff = smoothstep(0.025, 0.16, bounce_phase);
				float landing = 1.0 - smoothstep(0.82, 0.98, bounce_phase);
				splash_particle_alpha = takeoff * landing;
			} else {
				// As the stream stops, let the droplet merge back into the surface.
				droplet_lift = 4.0 * release;
				splash_particle_alpha = release * 0.82;
			}

			VERTEX -= surface_normal * droplet_lift;
			vec2 surface_tangent = vec2(surface_normal.y, -surface_normal.x);
			VERTEX += surface_tangent * (sin(pour_state.y * 8.0) * 0.55);
		}
	} else if (UV.y > 0.5) {
		float normalized_x = clamp(UV.x, -1.0, 1.0);
		float edge_envelope = pow(max(0.0, 1.0 - normalized_x * normalized_x), 0.55);
		float maximum_wave = 0.35 + liquid_state.y * 2.25 + abs(liquid_state.z) * 1.35;
		float secondary_wave = 0.18 + liquid_state.y * 0.48 + abs(liquid_state.z) * 0.50;
		float wave_one = sin(liquid_state.x + normalized_x * 3.1) * maximum_wave;
		float wave_two = sin(liquid_state.x * 1.37 - normalized_x * 6.3) * secondary_wave;
		float wave_offset = (wave_one + wave_two) * edge_envelope * 0.20;

		// The incoming stream sustains an attached asymmetric mound.
		// Its offset peak and uneven shoulder create a rounded, irregular plume.
		if (UV.y > 0.8 && pour_state.x > 0.001) {
			float pour_age = max(pour_state.y, 0.0);
			float distance_from_center = abs(normalized_x);

			float main_peak = exp(-pow((normalized_x + 0.045) / 0.12, 2.0)) * 12.0;
			float left_curl = exp(-pow((normalized_x + 0.18) / 0.075, 2.0)) * 3.8;
			float right_shoulder = exp(-pow((normalized_x - 0.11) / 0.14, 2.0)) * 4.4;
			float trailing_notch = exp(-pow((normalized_x - 0.27) / 0.065, 2.0)) * 1.8;
			float asymmetric_mound = main_peak + left_curl + right_shoulder - trailing_notch;
			float soft_breathing = 0.96 + 0.04 * sin(pour_age * 8.5);
			float surface_detail = sin(normalized_x * 48.0 + pour_age * 5.0)
				* exp(-pow(distance_from_center / 0.34, 2.0)) * 0.24;

			// A narrow ripple ring moves outward repeatedly while liquid pours in.
			float ripple_age = mod(pour_age, 0.68);
			float ripple_front = ripple_age * 0.78;
			float ripple_band = exp(-pow((distance_from_center - ripple_front) / 0.045, 2.0));
			float ripple_trough = exp(-pow((distance_from_center - ripple_front - 0.065) / 0.055, 2.0));
			float travelling_ripple = (ripple_band - 0.34 * ripple_trough)
				* 0.95 * exp(-ripple_age * 1.5);

			wave_offset -= (
				asymmetric_mound * soft_breathing
				+ surface_detail
				+ travelling_ripple
			) * pour_state.x;

			// Keep the flanks slightly uneven rather than raising a uniform ridge.
			vec2 surface_tangent = vec2(surface_normal.y, -surface_normal.x);
			float lateral_spread = sign(normalized_x + 0.02)
				* exp(-pow(distance_from_center / 0.34, 4.0))
				* 0.42 * pour_state.x;
			VERTEX += surface_tangent * lateral_spread;
		}

		VERTEX += surface_normal * wave_offset;
	}
}
void fragment() {
	COLOR = COLOR;
	COLOR.a *= splash_particle_alpha;
}
