shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform vec2 surface_normal = vec2(0.0, -1.0);
uniform vec4 liquid_state = vec4(0.0, 0.18, 0.0, 1.0);
uniform vec4 pour_state = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec2 pour_surface_center = vec2(0.0, 0.0);
uniform vec2 pour_surface_radii = vec2(1.0, 1.0);
uniform vec4 completion_state = vec4(0.0, 0.0, 1.82, 0.0);
uniform vec4 completion_color = vec4(1.0);
uniform vec4 completion_rect = vec4(0.0, 0.0, 1.0, 1.0);

float get_pour_mound_height(float normalized_x) {
	float left_t = smoothstep(-0.68, -0.52, normalized_x);
	float right_t = 1.0 - smoothstep(0.48, 0.68, normalized_x);
	float envelope = left_t * right_t;

	float broad_base = 2.4 * exp(-pow(normalized_x / 0.76, 4.0));
	float main_swell = 15.8 * exp(-pow((normalized_x + 0.035) / 0.46, 2.0));
	float trailing_curl = 2.25 * exp(-pow((normalized_x - 0.26) / 0.30, 2.0));
	float soft_dip = 1.05 * exp(-pow((normalized_x - 0.13) / 0.16, 2.0));
	return max(0.90, (broad_base + main_swell + trailing_curl - soft_dip) * envelope);
}

varying float splash_particle_alpha;
varying vec2 liquid_local_position;

void vertex() {
	splash_particle_alpha = 1.0;

	// Two round droplets peel away from either side of the incoming stream.
	if (UV.y > 1.5) {
		splash_particle_alpha = 0.0;
		float start_x = UV.y - 2.0;
		float landing_x = UV.x;
		float side = sign(landing_x - start_x);

		if (pour_state.x > 0.001) {
			float launch_delay = side < 0.0 ? 0.055 : 0.19;
			float flight_duration = side < 0.0 ? 0.82 : 0.90;
			float flight = clamp(
				(pour_state.y - launch_delay) / flight_duration,
				0.0,
				1.0
			);
			float activity = clamp(pour_state.x, 0.0, 1.0);
			vec2 surface_tangent = vec2(surface_normal.y, -surface_normal.x);

			// Follow the same mound as it relaxes, then land on its current surface.
			float start_height = get_pour_mound_height(start_x);
			float landing_height = get_pour_mound_height(landing_x) * activity;
			vec2 start_center = pour_surface_center
				+ surface_tangent * (start_x * pour_surface_radii.x)
				+ surface_normal * (
					pour_surface_radii.y * 0.08 - start_height * activity - 1.6
				);
			vec2 landing_center = pour_surface_center
				+ surface_tangent * (landing_x * pour_surface_radii.x)
				+ surface_normal * (
					pour_surface_radii.y * 0.08 - landing_height - 1.2
				);

			// The first droplet is higher and quicker; the second follows lower and later.
			VERTEX += surface_normal * start_height * (1.0 - activity);
			VERTEX += (landing_center - start_center) * flight;
			float arc_height = side < 0.0 ? 11.5 : 9.3;
			VERTEX -= surface_normal * (
				4.0 * arc_height * flight * (1.0 - flight)
			);

			float takeoff = smoothstep(
				launch_delay,
				launch_delay + 0.07,
				pour_state.y
			);
			float merge = 1.0 - smoothstep(0.97, 1.0, flight);
			float phase_activity = max(pour_state.z, pour_state.w);
			splash_particle_alpha = takeoff * merge * phase_activity;
		}
	} else if (UV.y > 1.4) {
		// The expanding wave persists through the mound's settling phase.
		// It grows from the centre of the same receiving-surface ellipse.
		float ripple_progress = clamp(pour_state.y / 1.51, 0.0, 1.0);
		float expansion = smoothstep(0.0, 1.0, ripple_progress);
		float ripple_radius = mix(0.045, 0.96, expansion);
		float ripple_width = (UV.y - 1.45) * 2.1;
		float radius = max(0.015, ripple_radius + ripple_width);
		float angle = UV.x * TAU;
		vec2 surface_tangent = vec2(surface_normal.y, -surface_normal.x);
		float ripple_radius_x = pour_surface_radii.x * 0.92;
		float ripple_radius_y = pour_surface_radii.y * 0.86;
		VERTEX = pour_surface_center
			+ surface_tangent * (cos(angle) * ripple_radius_x * radius)
			+ surface_normal * (sin(angle) * ripple_radius_y * radius);

		float ripple_life = 1.0 - smoothstep(0.84, 1.0, ripple_progress);
		float ripple_activity = max(pour_state.z, pour_state.w);
		splash_particle_alpha = ripple_life * ripple_activity;
	} else if (UV.y > 1.2) {
		// The mound is built above a centre chord inside the ellipse. It
		// settles back into that chord when the stream stops.
		float normalized_x = clamp(UV.x, -0.68, 0.68);
		float left_t = smoothstep(-0.68, -0.52, normalized_x);
		float right_t = 1.0 - smoothstep(0.48, 0.68, normalized_x);
		float envelope = left_t * right_t;
		float mound_height = get_pour_mound_height(normalized_x);

		float progress = clamp(pour_state.y / 0.95, 0.0, 1.0);
		VERTEX += surface_normal * mound_height * (1.0 - pour_state.x);

		// A single liquid swell travels through the mound during the pour.
		// The leading crest advances while a shallow trough trails behind it.
		float flow_progress = smoothstep(0.0, 1.0, progress);
		float flow_center = mix(-0.62, 0.62, flow_progress);
		float flow_envelope = smoothstep(0.02, 0.18, progress)
			* (1.0 - smoothstep(0.82, 1.0, progress));
		float moving_crest = 6.2
			* exp(-pow((normalized_x - flow_center) / 0.34, 2.0));
		float trailing_trough = 1.9
			* exp(-pow((normalized_x - flow_center + 0.20) / 0.17, 2.0));
		float flowing_contour = (moving_crest - trailing_trough)
			* flow_envelope * pour_state.x;
		VERTEX -= surface_normal * flowing_contour;

		// The whole crest slowly leans with the incoming stream; no repeated bounce.
		vec2 surface_tangent = vec2(surface_normal.y, -surface_normal.x);
		float lean = mix(-0.035, 0.055, flow_progress) * envelope;
		VERTEX += surface_tangent * lean * pour_state.x;
	} else if (UV.y > 0.5) {
		float normalized_x = clamp(UV.x, -1.0, 1.0);
		float edge_envelope = pow(max(0.0, 1.0 - normalized_x * normalized_x), 0.55);
		float maximum_wave = 0.35 + liquid_state.y * 2.25 + abs(liquid_state.z) * 1.35;
		float secondary_wave = 0.18 + liquid_state.y * 0.48 + abs(liquid_state.z) * 0.50;
		float wave_one = sin(liquid_state.x + normalized_x * 3.1) * maximum_wave;
		float wave_two = sin(liquid_state.x * 1.37 - normalized_x * 6.3) * secondary_wave;
		float wave_offset = (wave_one + wave_two) * edge_envelope * 0.20;
		VERTEX += surface_normal * wave_offset;

		// The completion ring expands across the same elliptical meniscus.
		// It deforms the liquid surface itself rather than drawing a ring sprite.
		if (completion_state.x > 0.001 && UV.y < 1.0) {
			float completion_progress = clamp(
				completion_state.y / max(completion_state.z, 0.001),
				0.0,
				1.0
			);
			float ripple_envelope = smoothstep(0.66, 0.76, completion_progress)
				* (1.0 - smoothstep(0.94, 1.0, completion_progress));
			float ripple_progress = smoothstep(0.70, 0.97, completion_progress);
			float ripple_radius = mix(0.025, 0.94, ripple_progress);
			float radial_position = abs(normalized_x);
			float crest = exp(-pow((radial_position - ripple_radius) / 0.085, 2.0));
			float trailing_trough = exp(-pow(
				(radial_position - ripple_radius + 0.11) / 0.072,
				2.0
			));
			float completion_ripple = (
				crest * 1.65 - trailing_trough * 0.34
			) * ripple_envelope * completion_state.w;
			VERTEX += surface_normal * completion_ripple;
		}
	}
	liquid_local_position = VERTEX;
}
void fragment() {
	COLOR = COLOR;

	// The light front travels upward through the actual liquid volume.
	// Fragment shading is naturally clipped to the precomputed liquid mesh.
	if (completion_state.x > 0.001) {
		vec2 local_uv = (
			liquid_local_position - completion_rect.xy
		) / max(completion_rect.zw, vec2(0.001));
		float completion_progress = clamp(
			completion_state.y / max(completion_state.z, 0.001),
			0.0,
			1.0
		);
		float travel = smoothstep(0.08, 0.76, completion_progress);
		float front_y = mix(0.86, 0.20, travel);
		float front_curve = sin(
			(local_uv.x - 0.5) * TAU * 1.25 + completion_progress * 2.35
		) * 0.022;
		float front_distance = local_uv.y - (front_y + front_curve);
		float front_core = exp(-pow(front_distance / 0.019, 2.0));
		float front_halo = exp(-pow(front_distance / 0.074, 2.0));
		float liquid_wake = exp(-pow(max(front_distance, 0.0) / 0.22, 2.0));
		float moving_core_x = 0.5 + 0.12 * sin(completion_progress * TAU * 0.82);
		float inner_bloom = exp(
			-pow((local_uv.x - moving_core_x) / 0.20, 2.0)
			-pow(front_distance / 0.16, 2.0)
		);
		float rise_envelope = smoothstep(0.02, 0.11, completion_progress)
			* (1.0 - smoothstep(0.77, 0.96, completion_progress));
		float body_energy = clamp(
			(front_core * 0.52 + front_halo * 0.22 + liquid_wake * 0.075
			+ inner_bloom * 0.13) * rise_envelope * completion_state.w,
			0.0,
			0.82
		);
		vec3 awakening_tint = mix(
			completion_color.rgb,
			vec3(1.0, 0.94, 0.80),
			0.42
		);
		COLOR.rgb = mix(COLOR.rgb, awakening_tint, body_energy * 0.66);
		COLOR.rgb = min(
			COLOR.rgb * (1.0 + front_core * rise_envelope * 0.18),
			vec3(1.0)
		);

		// Only the meniscus and its attached surface boundary carry this UV
		// marker, so the final glint follows the expanding liquid ripple.
		if (UV.y > 0.5 && UV.y < 1.0) {
			float ripple_envelope = smoothstep(0.66, 0.76, completion_progress)
				* (1.0 - smoothstep(0.94, 1.0, completion_progress));
			float ripple_progress = smoothstep(0.70, 0.97, completion_progress);
			float ripple_radius = mix(0.025, 0.94, ripple_progress);
			float ripple_distance = abs(abs(UV.x) - ripple_radius);
			float surface_glint = exp(-pow(ripple_distance / 0.095, 2.0))
				* ripple_envelope * completion_state.w;
			COLOR.rgb = mix(
				COLOR.rgb,
				awakening_tint,
				surface_glint * 0.42
			);
		}
	}

	COLOR.a *= splash_particle_alpha;
}
