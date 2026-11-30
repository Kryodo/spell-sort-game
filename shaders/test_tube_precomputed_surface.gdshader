shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform vec2 surface_normal = vec2(0.0, -1.0);
uniform vec4 liquid_state = vec4(0.0, 0.18, 0.0, 1.0);
uniform vec4 pour_state = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec2 pour_surface_center = vec2(0.0, 0.0);
uniform vec2 pour_surface_radii = vec2(1.0, 1.0);

varying float splash_particle_alpha;

void vertex() {
	splash_particle_alpha = 1.0;

	// One larger central droplet makes a single continuous arc during the pour.
	if (UV.y > 1.5) {
		splash_particle_alpha = 0.0;
		if (pour_state.x > 0.001) {
			float progress = clamp(pour_state.y / 0.95, 0.0, 1.0);
			float launch = smoothstep(0.10, 0.32, progress);
			float landing = 1.0 - smoothstep(0.78, 1.0, progress);
			float droplet_lift = 4.0 * 13.0 * progress * (1.0 - progress);
			if (pour_state.z < 0.5) {
				droplet_lift *= pour_state.w;
				launch *= pour_state.w;
				landing = 1.0;
			}
			VERTEX -= surface_normal * droplet_lift;
			splash_particle_alpha = launch * landing * pour_state.x;
		} 
	} else if (UV.y > 1.4) {
		// A visible annular wave expands over the very same liquid ellipse.
		// Its radius grows once with pour progress instead of pulsing repeatedly.
		float progress = clamp(pour_state.y / 0.95, 0.0, 1.0);
		float expansion = smoothstep(0.02, 0.88, progress);
		float ripple_radius = mix(0.06, 0.88, expansion);
		float ripple_width = (UV.y - 1.45) * 1.55;
		float radius = max(0.015, ripple_radius + ripple_width);
		float angle = UV.x * TAU;
		vec2 surface_tangent = vec2(surface_normal.y, -surface_normal.x);
		VERTEX = pour_surface_center
			+ surface_tangent * (cos(angle) * pour_surface_radii.x * radius)
			+ surface_normal * (sin(angle) * pour_surface_radii.y * radius);

		float ripple_life = 1.0 - smoothstep(0.82, 1.0, progress);
		splash_particle_alpha = ripple_life * pour_state.x;
	} else if (UV.y > 1.2) {
		// The mound is built above a centre chord inside the ellipse. It
		// settles back into that chord when the stream stops.
		float normalized_x = clamp(UV.x, -0.68, 0.68);
		float left_t = smoothstep(-0.68, -0.52, normalized_x);
		float right_t = 1.0 - smoothstep(0.48, 0.68, normalized_x);
		float envelope = left_t * right_t;

		float broad_base = 2.4 * exp(-pow(normalized_x / 0.76, 4.0));
		float main_swell = 13.8 * exp(-pow((normalized_x + 0.035) / 0.46, 2.0));
		float trailing_curl = 1.65 * exp(-pow((normalized_x - 0.26) / 0.30, 2.0));
		float soft_dip = 0.85 * exp(-pow((normalized_x - 0.13) / 0.16, 2.0));
		float mound_height = max(
			0.90,
			(broad_base + main_swell + trailing_curl - soft_dip) * envelope
		);

		float progress = clamp(pour_state.y / 0.95, 0.0, 1.0);
		VERTEX += surface_normal * mound_height * (1.0 - pour_state.x);

		// A single liquid swell travels through the mound during the pour.
		// The leading crest advances while a shallow trough trails behind it.
		float flow_progress = smoothstep(0.0, 1.0, progress);
		float flow_center = mix(-0.62, 0.62, flow_progress);
		float flow_envelope = smoothstep(0.02, 0.18, progress)
			* (1.0 - smoothstep(0.82, 1.0, progress));
		float moving_crest = 4.6
			* exp(-pow((normalized_x - flow_center) / 0.31, 2.0));
		float trailing_trough = 1.45
			* exp(-pow((normalized_x - flow_center + 0.19) / 0.16, 2.0));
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
	}
}
void fragment() {
	COLOR = COLOR;
	COLOR.a *= splash_particle_alpha;
}
