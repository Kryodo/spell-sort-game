shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform vec2 surface_normal = vec2(0.0, -1.0);
uniform vec4 liquid_state = vec4(0.0, 0.18, 0.0, 1.0);
uniform vec4 impact_state = vec4(0.0, 0.0, 0.0, 0.0);

void vertex() {
	// UV.y marks the active meniscus, its clipped highlights, and the
	// matching upper edge of the liquid body. All move as one continuous surface.
	// Keep idle waves on the exposed ellipse and its highlights only. The
	// active body's matching boundary (UV.y ~= 0.85) stays fixed at rest;
	// it joins the same deformation only during the short splash event.
	bool impact_active = impact_state.x > 0.001 && impact_state.y < impact_state.w;
	bool idle_ellipse = (UV.y > 0.5 && UV.y < 0.8) || UV.y > 0.95;
	bool connected_impact_boundary = UV.y > 0.8 && impact_active;
	if (idle_ellipse || connected_impact_boundary) {
		float normalized_x = clamp(UV.x, -1.0, 1.0);
		float edge_envelope = pow(max(0.0, 1.0 - normalized_x * normalized_x), 0.55);
		float maximum_wave = 0.35 + liquid_state.y * 2.25 + abs(liquid_state.z) * 1.35;
		float secondary_wave = 0.18 + liquid_state.y * 0.48 + abs(liquid_state.z) * 0.50;
		float wave_one = sin(liquid_state.x + normalized_x * 3.1) * maximum_wave;
		float wave_two = sin(liquid_state.x * 1.37 - normalized_x * 6.3) * secondary_wave;
		float wave_offset = (wave_one + wave_two) * edge_envelope * 0.20;

		// The impact profile is applied to the exposed meniscus and its
		// matching body boundary, never to the hidden lower colour surfaces.
		if (connected_impact_boundary) {
			float impact_age = max(impact_state.y, 0.0);
			float impact_distance = abs(normalized_x - impact_state.z);
			float settle = 1.0 - smoothstep(0.50, impact_state.w, impact_age);

			// Build a low, connected crown instead of a single central peak:
			// a broad liquid sheet, a small contact depression, two uneven
			// rounded inner lobes, and softer outer shoulders.
			float crown_rise = smoothstep(0.0, 0.035, impact_age);
			float crown_collapse = 1.0 - smoothstep(0.22, 0.56, impact_age);
			float crown_envelope = crown_rise * crown_collapse;
			float opening = smoothstep(0.02, 0.20, impact_age);
			float lobe_spread = opening * 0.035;

			float broad_sheet = exp(-pow(impact_distance / 0.46, 4.0)) * 1.35;
			float contact_dip = exp(-pow(impact_distance / 0.105, 2.0)) * 3.6;
			float inner_left = exp(-pow((normalized_x - (impact_state.z - 0.18 - lobe_spread)) / 0.145, 2.0)) * 4.3;
			float inner_right = exp(-pow((normalized_x - (impact_state.z + 0.19 + lobe_spread)) / 0.155, 2.0)) * 4.7;
			float outer_left = exp(-pow((normalized_x - (impact_state.z - 0.38 - lobe_spread * 0.45)) / 0.12, 2.0)) * 2.2;
			float outer_right = exp(-pow((normalized_x - (impact_state.z + 0.36 + lobe_spread * 0.45)) / 0.13, 2.0)) * 2.6;
			float crown_profile = (
				broad_sheet
				+ inner_left
				+ inner_right
				+ outer_left
				+ outer_right
				- contact_dip
			) * crown_envelope;

			// A slight tangential push makes the connected sheet spread outward
			// as it rises. Deriving the tangent from the normal keeps this valid
			// when the vial is tilted.
			vec2 surface_tangent = vec2(surface_normal.y, -surface_normal.x);
			float lateral_envelope = exp(-pow(impact_distance / 0.52, 4.0)) * crown_envelope;
			float lateral_direction = smoothstep(-0.15, 0.15, normalized_x - impact_state.z) * 2.0 - 1.0;
			float lateral_spread = lateral_direction
				* 1.25 * lateral_envelope * impact_state.x;
			VERTEX += surface_tangent * lateral_spread;

			// The crown collapses quickly; the travelling ripple remains and
			// carries the reaction across the meniscus before the surface settles.
			float ripple_front = impact_age * 1.65;
			float ripple_band = exp(-pow((impact_distance - ripple_front) / 0.12, 2.0));
			float ripple_oscillation = sin(impact_age * 25.0 - impact_distance * 9.0);
			float travelling_ripple = ripple_band * ripple_oscillation * 1.15;

			float impact_wave = (
				crown_profile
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
