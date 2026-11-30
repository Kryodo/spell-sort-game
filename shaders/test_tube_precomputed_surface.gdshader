shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform vec2 surface_normal = vec2(0.0, -1.0);
uniform vec4 liquid_state = vec4(0.0, 0.18, 0.0, 1.0);
uniform vec4 pour_state = vec4(0.0, 0.0, 0.0, 0.0);

varying float splash_particle_alpha;

void vertex() {
	splash_particle_alpha = 1.0;

	// One slightly larger central droplet lifts from the highest part of the mound.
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
	} else if (UV.y > 1.2) {
		// Only the extra crest contour moves. The ellipse and body boundary stay put.
		float normalized_x = clamp(UV.x, -0.90, 0.90);
		float left_envelope = smoothstep(-0.90, -0.68, normalized_x);
		float right_envelope = 1.0 - smoothstep(0.62, 0.90, normalized_x);
		float envelope = left_envelope * right_envelope;

		float main_peak = 13.2 * exp(-pow((normalized_x + 0.105) / 0.235, 2.0));
		float left_shoulder = 3.2 * exp(-pow((normalized_x + 0.39) / 0.145, 2.0));
		float right_shoulder = 5.0 * exp(-pow((normalized_x - 0.22) / 0.17, 2.0));
		float shallow_notch = 1.8 * exp(-pow((normalized_x + 0.005) / 0.062, 2.0));
		float surface_irregularity = 0.45 * sin(normalized_x * 19.0 + 0.7)
			* exp(-pow(normalized_x / 0.55, 2.0));
		float mound_height = max(
			0.85,
			(main_peak + left_shoulder + right_shoulder - shallow_notch + surface_irregularity)
			* envelope
		);

		// The contour is real mesh geometry; this only animates its tiny
		// settling movement and folds the mound back into the ellipse on release.
		VERTEX += surface_normal * mound_height * (1.0 - pour_state.x);
		float breathing = sin(pour_state.y * 7.0 + normalized_x * 4.0)
			* 0.28 * envelope * pour_state.x;
		VERTEX -= surface_normal * breathing;
	} else if (UV.y > 0.5) {
		float normalized_x = clamp(UV.x, -1.0, 1.0);
		float edge_envelope = pow(max(0.0, 1.0 - normalized_x * normalized_x), 0.55);
		float maximum_wave = 0.35 + liquid_state.y * 2.25 + abs(liquid_state.z) * 1.35;
		float secondary_wave = 0.18 + liquid_state.y * 0.48 + abs(liquid_state.z) * 0.50;
		float wave_one = sin(liquid_state.x + normalized_x * 3.1) * maximum_wave;
		float wave_two = sin(liquid_state.x * 1.37 - normalized_x * 6.3) * secondary_wave;
		float wave_offset = (wave_one + wave_two) * edge_envelope * 0.20;

		// A low ripple travels outward across the undistorted receiving surface.
		if (pour_state.x > 0.001) {
			float ripple_age = mod(pour_state.y, 0.74);
			float ripple_front = ripple_age * 0.92;
			float ripple_distance = abs(normalized_x + 0.105);
			float ripple_crest = exp(-pow((ripple_distance - ripple_front) / 0.060, 2.0));
			float ripple_trough = exp(-pow((ripple_distance - ripple_front - 0.085) / 0.070, 2.0));
			float travelling_ripple = (
				ripple_crest - 0.34 * ripple_trough
			) * 0.72 * exp(-ripple_age * 1.35);
			wave_offset -= travelling_ripple * pour_state.x;
		}

		VERTEX += surface_normal * wave_offset;
	}
}

void fragment() {
	COLOR = COLOR;
	COLOR.a *= splash_particle_alpha;
}
