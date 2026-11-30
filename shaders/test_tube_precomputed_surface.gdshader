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
		float left_t = smoothstep(-0.90, -0.68, normalized_x);
		float right_t = 1.0 - smoothstep(0.62, 0.90, normalized_x);
		float envelope = left_t * right_t;

		float broad_foot = 2.8 * exp(-pow(normalized_x / 0.75, 4.0));
		float main_peak = 15.3 * exp(-pow((normalized_x + 0.13) / 0.155, 2.0));
		float left_fold = 5.8 * exp(-pow((normalized_x + 0.43) / 0.11, 2.0));
		float right_fold = 8.0 * exp(-pow((normalized_x - 0.10) / 0.12, 2.0));
		float outer_curl = 3.8 * exp(-pow((normalized_x - 0.37) / 0.10, 2.0));
		float left_valley = 2.1 * exp(-pow((normalized_x + 0.27) / 0.05, 2.0));
		float middle_valley = 2.1 * exp(-pow((normalized_x + 0.015) / 0.045, 2.0));
		float right_valley = 1.4 * exp(-pow((normalized_x - 0.245) / 0.045, 2.0));
		float surface_irregularity = 0.28 * sin(normalized_x * 18.0 + 0.7)
			* exp(-pow(normalized_x / 0.55, 2.0));
		float mound_height = max(
			0.85,
			(
				broad_foot
				+ main_peak
				+ left_fold
				+ right_fold
				+ outer_curl
				- left_valley
				- middle_valley
				- right_valley
				+ surface_irregularity
			) * envelope
		);

		// Return the raised contour to the original ellipse as the stream stops.
		VERTEX += surface_normal * mound_height * (1.0 - pour_state.x);

		// The plume is actively fed by the incoming stream. Its folds surge
		// at different moments, shift sideways, and pull down between rises.
		// This makes the attached liquid itself curl and collapse while pouring.
		float pour_cycle = pour_state.y * 8.4;
		float main_peak_shift = -0.13 + 0.045 * sin(pour_cycle * 0.72);
		float left_fold_shift = -0.43 + 0.055 * sin(pour_cycle * 0.83 + 1.0);
		float right_fold_shift = 0.10 + 0.065 * sin(pour_cycle * 0.76 + 2.1);
		float outer_curl_shift = 0.37 + 0.045 * sin(pour_cycle * 0.69 + 3.0);

		float main_peak_mask = exp(-pow((normalized_x - main_peak_shift) / 0.16, 2.0));
		float left_fold_mask = exp(-pow((normalized_x - left_fold_shift) / 0.105, 2.0));
		float right_fold_mask = exp(-pow((normalized_x - right_fold_shift) / 0.12, 2.0));
		float outer_curl_mask = exp(-pow((normalized_x - outer_curl_shift) / 0.10, 2.0));

		float main_surge = 0.5 + 0.5 * sin(pour_cycle);
		float left_surge = 0.5 + 0.5 * sin(pour_cycle - 1.45);
		float right_surge = 0.5 + 0.5 * sin(pour_cycle - 2.35);
		float outer_surge = 0.5 + 0.5 * sin(pour_cycle - 3.1);

		float rising_folds = (
			main_peak_mask * (1.4 + 5.0 * pow(main_surge, 1.7))
			+ left_fold_mask * (0.7 + 3.2 * pow(left_surge, 1.5))
			+ right_fold_mask * (0.8 + 4.0 * pow(right_surge, 1.6))
			+ outer_curl_mask * (0.35 + 2.4 * pow(outer_surge, 1.5))
		);

		// Short-lived troughs follow the rising folds, giving the crest a
		// rolling, liquid silhouette instead of making the whole mound bob.
		float central_recoil = exp(-pow((normalized_x - 0.015) / 0.075, 2.0))
			* (1.4 + 1.3 * (0.5 + 0.5 * sin(pour_cycle - 0.8)));
		float side_recoil = exp(-pow((normalized_x + 0.30) / 0.085, 2.0))
			* (0.55 + 1.0 * (0.5 + 0.5 * sin(pour_cycle - 2.0)));
		float travelling_fold = sin(pour_cycle - normalized_x * 5.8)
			* exp(-pow(normalized_x / 0.62, 2.0)) * 0.85;

		float plume_motion = (
			rising_folds
			- central_recoil
			- side_recoil
			+ travelling_fold
		) * envelope * pour_state.x;
		VERTEX -= surface_normal * plume_motion;

		// The crest also rolls sideways a little as the folds rise and spill.
		vec2 surface_tangent = vec2(surface_normal.y, -surface_normal.x);
		float crest_roll = (
			sin(pour_cycle * 0.82 + normalized_x * 4.4)
			+ 0.55 * sin(pour_cycle * 1.17 - normalized_x * 7.0)
		) * 1.35 * envelope * pour_state.x;
		VERTEX += surface_tangent * crest_roll;
	} else if (UV.y > 0.5) {
		float normalized_x = clamp(UV.x, -1.0, 1.0);
		float edge_envelope = pow(max(0.0, 1.0 - normalized_x * normalized_x), 0.55);
		float maximum_wave = 0.35 + liquid_state.y * 2.25 + abs(liquid_state.z) * 1.35;
		float secondary_wave = 0.18 + liquid_state.y * 0.48 + abs(liquid_state.z) * 0.50;
		float wave_one = sin(liquid_state.x + normalized_x * 3.1) * maximum_wave;
		float wave_two = sin(liquid_state.x * 1.37 - normalized_x * 6.3) * secondary_wave;
		float wave_offset = (wave_one + wave_two) * edge_envelope * 0.20;

		// The same incoming motion sends a stronger travelling wave away
		// from the mound's foot. The crest and trailing trough move together
		// over the existing liquid surface, rather than forming another object.
		if (pour_state.x > 0.001) {
			float ripple_age = mod(pour_state.y, 0.90);
			float ripple_front = ripple_age * 0.90;
			float ripple_distance = abs(normalized_x + 0.13);
			float ripple_crest = exp(-pow((ripple_distance - ripple_front) / 0.070, 2.0));
			float ripple_trough = exp(-pow((ripple_distance - ripple_front - 0.095) / 0.075, 2.0));
			float ripple_secondary = exp(-pow((ripple_distance - ripple_front - 0.19) / 0.11, 2.0));
			float travelling_ripple = (
				ripple_crest
				- 0.46 * ripple_trough
				+ 0.16 * ripple_secondary
			) * 2.15 * exp(-ripple_age * 1.05);
			wave_offset -= travelling_ripple * pour_state.x;
		}

		VERTEX += surface_normal * wave_offset;
	}
}

void fragment() {
	COLOR = COLOR;
	COLOR.a *= splash_particle_alpha;
}
