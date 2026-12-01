extends Control
	const MOTE_COUNT := 42
	const NECK_SWIRL_MOTE_COUNT := 16
	const IGNITION_SPARK_COUNT := 9
	const RISE_DURATION := 1.58
	const NECK_SWIRL_START := 1.42
	const NECK_SWIRL_DURATION := 1.05

	var _bottle: Control
	var _front_pass: bool = false

	func configure(bottle: Control, front_pass: bool) -> void:
		_bottle = bottle
		_front_pass = front_pass
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		z_index = 3 if front_pass else 0
		set_process(false)

	func _seed(index: int, salt: float) -> float:
		var value: float = sin(float(index) * 12.9898 + salt * 78.233) * 43758.5453
		return fposmod(value, 1.0)

	func _draw_soft_spark(
		position: Vector2,
		radius: float,
		spark_color: Color,
		alpha: float,
		scale_value: float
	) -> void:
		if alpha <= 0.002:
			return
		draw_circle(
			position,
			radius * 3.5,
			Color(spark_color.r, spark_color.g, spark_color.b, 0.22 * alpha)
		)
		draw_circle(
			position,
			radius * 1.05,
			Color(spark_color.r, spark_color.g, spark_color.b, 0.98 * alpha)
		)
		draw_circle(
			position,
			maxf(0.65, radius * 0.32),
			Color(1.0, 0.98, 0.88, 0.82 * alpha)
		)

	func _draw() -> void:
		if not is_instance_valid(_bottle):
			return
		if not bool(_bottle.get("_completion_awaken_active")):
			return

		var elapsed: float = float(_bottle.get("_completion_awaken_elapsed"))
		var essence_color: Color = _bottle.get("_completion_awaken_color")
		var rect: Rect2 = _bottle.call("_get_vessel_rect")
		if rect.size.x <= 0.0 or rect.size.y <= 0.0:
			return

		var scale_value: float = clampf(rect.size.x / 160.0, 0.62, 1.15)
		var finale_fade: float = 1.0 - smoothstep(2.26, 2.52, elapsed)
		if finale_fade <= 0.001:
			return

		var champagne: Color = essence_color.lerp(Color(1.0, 0.93, 0.77, 1.0), 0.40)
		var gold := Color(1.0, 0.76, 0.43, 1.0)
		var bright_essence: Color = essence_color.lerp(Color(1.0, 0.98, 0.88, 1.0), 0.62)
		var centre_x: float = rect.get_center().x
		var base_point := Vector2(centre_x, rect.position.y + rect.size.y * 0.91)
		# Anchor the finish to the actual mouth opening, then lift its centre
		# above the rim so the essence visibly escapes the glass.
		var mouth_point: Vector2 = _bottle.call("get_mouth_local")
		var neck_point: Vector2 = mouth_point + Vector2(0.0, -8.0 * scale_value)

		# A quick ignition makes the magic feel as though it starts inside the vial.
		if _front_pass and elapsed < 0.38:
			var ignition_progress: float = clampf(elapsed / 0.38, 0.0, 1.0)
			var ignition_ease: float = 1.0 - pow(1.0 - ignition_progress, 2.2)
			var ignition_fade: float = 1.0 - smoothstep(0.18, 1.0, ignition_progress)
			var ignition_radius: float = (3.8 + ignition_ease * 13.0) * scale_value
			draw_circle(
				base_point,
				ignition_radius * 0.72,
				Color(
					bright_essence.r,
					bright_essence.g,
					bright_essence.b,
					0.10 * ignition_fade
				)
			)
			for spark_index in range(IGNITION_SPARK_COUNT):
				var spark_angle: float = (
					TAU * float(spark_index) / float(IGNITION_SPARK_COUNT)
					+ _seed(spark_index, 2.7) * 0.38
				)
				var spark_distance: float = (
					5.0 + ignition_ease * (9.0 + _seed(spark_index, 4.1) * 11.0)
				) * scale_value
				var spark_position := base_point + Vector2(
					cos(spark_angle) * spark_distance,
					sin(spark_angle) * spark_distance * 0.34 - ignition_ease * 5.0 * scale_value
				)
				var spark_alpha: float = ignition_fade * finale_fade
				var spark_color: Color = gold if spark_index % 3 == 0 else bright_essence
				var spark_radius: float = (1.0 + _seed(spark_index, 6.4) * 0.8) * scale_value
				_draw_soft_spark(
					spark_position,
					spark_radius,
					spark_color,
					spark_alpha,
					scale_value
				)

		# The main swarm has several personalities: tight curls, wide swoops,
		# little stalls and quick darts. No two motes share the same orbit.
		for mote_index in range(MOTE_COUNT):
			var seed_a: float = _seed(mote_index, 1.7)
			var seed_b: float = _seed(mote_index, 5.3)
			var seed_c: float = _seed(mote_index, 9.1)
			var birth_time: float = seed_a * 0.17
			var particle_age: float = elapsed - birth_time
			var particle_duration: float = RISE_DURATION * (0.88 + seed_b * 0.24)
			if particle_age < 0.0 or particle_age > particle_duration:
				continue

			var travel: float = clampf(particle_age / particle_duration, 0.0, 1.0)
			var rise: float = smoothstep(0.0, 1.0, travel)
			var normalized_y: float = lerpf(0.91, 0.105, rise)
			var phase: float = seed_a * TAU
			var path_mode: int = mote_index % 4
			match path_mode:
				0:
					normalized_y += sin(travel * TAU * 0.78 + phase) * 0.022
				1:
					normalized_y += sin(travel * TAU * 1.24 + phase) * 0.052 * sin(PI * travel)
				2:
					normalized_y -= 0.072 * sin(PI * travel)
				_:
					normalized_y += sin(travel * TAU * 1.85 + phase) * 0.031
			normalized_y = clampf(normalized_y, 0.085, 0.95)

			var profile: Vector2 = _bottle.call("_get_profile_at", normalized_y)
			var glass_half_width: float = rect.size.x * profile.y
			var turn_count: float = lerpf(0.58, 1.56, seed_b)
			var spin_direction: float = -1.0 if seed_c < 0.16 else 1.0
			var loop_amount: float = sin(travel * TAU * (0.62 + seed_c * 0.55) + phase)
			var orbit_angle: float = (
				phase
				+ spin_direction * TAU * turn_count * rise
				+ loop_amount * (0.16 + seed_b * 0.18)
				+ sin(travel * TAU * 2.1 + phase * 1.7) * 0.11
			)
			var orbit_sway: float = sin(travel * TAU * (1.1 + seed_a) + phase) * (
				2.0 + seed_c * 3.5
			)
			var orbit_gap: float = lerpf(1.0, 10.0, seed_b)
			if path_mode == 1:
				orbit_gap += 3.0 * sin(travel * TAU + phase)
			elif path_mode == 2:
				orbit_gap -= 1.8
			var orbit_radius: float = maxf(2.0, glass_half_width + orbit_gap + orbit_sway)
			var side_offset: float = sin(orbit_angle) * orbit_radius
			if path_mode == 3:
				side_offset += sin(travel * PI * 2.0 + phase) * 4.0 * scale_value
			var mote_position := Vector2(
				centre_x + side_offset,
				rect.position.y + rect.size.y * normalized_y
					+ cos(orbit_angle + phase * 0.3) * (0.8 + seed_a * 1.8) * scale_value
			)

			var depth: float = cos(orbit_angle)
			var depth_visibility: float
			if _front_pass:
				depth_visibility = smoothstep(-0.22, 0.24, depth)
			else:
				depth_visibility = 1.0 - smoothstep(-0.24, 0.22, depth)
			if depth_visibility <= 0.002:
				continue

			var particle_fade: float = (
				smoothstep(0.015, 0.14, travel)
				* (1.0 - smoothstep(0.80, 1.0, travel))
				* finale_fade
				* depth_visibility
			)
			if not _front_pass:
				particle_fade *= 0.38
			if particle_fade <= 0.001:
				continue

			var is_leader: bool = mote_index % 7 == 0
			var particle_radius: float = (
				0.92 + seed_c * 1.42 + (0.92 if is_leader else 0.0)
			) * scale_value
			var mote_color: Color = essence_color.lerp(champagne, 0.26 + seed_b * 0.24)
			if mote_index % 8 == 0:
				mote_color = gold
			elif is_leader:
				mote_color = bright_essence

			_draw_soft_spark(
				mote_position,
				particle_radius,
				mote_color,
				particle_fade,
				scale_value
			)

			# A short, varied tail gives the faster motes a sense of acceleration.
			if mote_index % 2 == 0:
				var tangent := Vector2(
					cos(orbit_angle) * spin_direction * 0.74 + loop_amount * 0.18,
					-1.0
				).normalized()
				var tail_length: float = (3.0 + seed_b * 5.2) * scale_value
				var tail_color := Color(
					mote_color.r,
					mote_color.g,
					mote_color.b,
					0.48 * particle_fade
				)
				draw_line(
					mote_position - tangent * tail_length,
					mote_position + tangent * tail_length * 0.20,
					tail_color,
					maxf(0.75, (0.85 + seed_b * 0.35) * scale_value),
					true
				)

			# Larger sparks occasionally catch the glass with a quick warm glint.
			if _front_pass and is_leader and absf(sin(orbit_angle)) > 0.66:
				var glint_pulse: float = pow(
					maxf(0.0, sin(elapsed * (10.0 + seed_a * 7.0) + phase)),
					6.0
				)
				if glint_pulse > 0.22:
					var edge_x: float = centre_x + signf(sin(orbit_angle)) * (
						glass_half_width - 0.8 * scale_value
					)
					var glint_position := Vector2(edge_x, mote_position.y)
					draw_line(
						glint_position + Vector2(-1.6, -3.2) * scale_value,
						glint_position + Vector2(1.6, 3.2) * scale_value,
						Color(1.0, 0.97, 0.84, 0.68 * glint_pulse * particle_fade),
						maxf(0.8, 1.0 * scale_value),
						true
					)

			# Occasional asymmetric twinkles make the swarm feel irregular, not sequenced.
			if _front_pass and (mote_index % 6 == 2 or is_leader):
				var twinkle: float = pow(
					maxf(0.0, sin(elapsed * (11.0 + seed_c * 5.0) + phase * 1.3)),
					8.0
				)
				if twinkle > 0.50:
					var ray_length: float = (2.0 + twinkle * 2.6) * scale_value
					var ray_direction := Vector2(
						cos(phase + elapsed * 1.4),
						sin(phase + elapsed * 1.4)
					)
					var sparkle_color := Color(
						1.0,
						0.98,
						0.89,
						0.78 * twinkle * particle_fade
					)
					draw_line(
						mote_position - ray_direction * ray_length,
						mote_position + ray_direction * ray_length,
						sparkle_color,
						maxf(0.7, 0.9 * scale_value),
						true
					)
					draw_line(
						mote_position - ray_direction.orthogonal() * ray_length * 0.58,
						mote_position + ray_direction.orthogonal() * ray_length * 0.58,
						sparkle_color,
						maxf(0.65, 0.75 * scale_value),
						true
					)

		# The swarm gathers into a small essence eddy at the neck instead of
		# exploding outward. Its motes circle once or twice, then drift upward
		# as the glow gently dissolves.
		if _front_pass:
			var swirl_progress: float = clampf(
				(elapsed - NECK_SWIRL_START) / NECK_SWIRL_DURATION,
				0.0,
				1.0
			)
			if elapsed >= NECK_SWIRL_START and swirl_progress < 1.0:
				var swirl_ease: float = smoothstep(0.0, 1.0, swirl_progress)
				var swirl_fade: float = (
					smoothstep(0.0, 0.08, swirl_progress)
					* (1.0 - smoothstep(0.62, 1.0, swirl_progress))
					* finale_fade
				)
				var gathered_glow: float = pow(maxf(0.0, sin(PI * swirl_progress)), 1.35)
				var glow_center: Vector2 = neck_point + Vector2(0.0, -2.0 * scale_value)
				draw_circle(
					glow_center,
					(5.0 + gathered_glow * 5.5) * scale_value,
					Color(
						bright_essence.r,
						bright_essence.g,
						bright_essence.b,
						0.12 * gathered_glow * swirl_fade
					)
				)

				for swirl_index in range(NECK_SWIRL_MOTE_COUNT):
					var swirl_seed: float = _seed(swirl_index, 17.3)
					var swirl_variation: float = _seed(swirl_index, 21.9)
					var swirl_phase: float = swirl_seed * TAU
					var swirl_direction: float = -1.0 if swirl_index % 5 == 0 else 1.0
					var rotations: float = lerpf(0.88, 1.52, swirl_variation)
					var swirl_angle: float = (
						swirl_phase
						+ swirl_direction * TAU * rotations * swirl_ease
						+ sin(swirl_progress * TAU + swirl_phase) * 0.16
					)
					var orbit_radius: float = (
						2.8
						+ swirl_variation * 5.8
						+ sin(swirl_progress * TAU + swirl_phase) * 1.15
					) * scale_value
					# Keep the tight orbit at first, then let each mote peel
					# away on its own radial path in every direction.
					var dispersion: float = smoothstep(0.40, 0.94, swirl_progress)
					var dispersion_direction := Vector2(
						cos(swirl_phase),
						sin(swirl_phase)
					).normalized()
					var dispersion_distance: float = (
						10.0 + swirl_variation * 11.0
					) * dispersion * scale_value
					var orbit_offset := Vector2(
						cos(swirl_angle) * orbit_radius,
						sin(swirl_angle) * orbit_radius * 0.34
					)
					var swirl_position: Vector2 = (
						neck_point
						+ orbit_offset
						+ dispersion_direction * dispersion_distance
					)
					var swirl_alpha: float = swirl_fade * (0.64 + swirl_variation * 0.36)
					var swirl_color: Color = gold if swirl_index % 6 == 0 else bright_essence.lerp(champagne, swirl_variation * 0.30)
					var swirl_radius: float = (
						1.0 + swirl_seed * 1.2
						+ (0.45 if swirl_index % 5 == 1 else 0.0)
					) * scale_value
					_draw_soft_spark(
						swirl_position,
						swirl_radius,
						swirl_color,
						swirl_alpha,
						scale_value
					)

					var orbit_tangent := Vector2(
						-sin(swirl_angle) * swirl_direction,
						cos(swirl_angle) * 0.34 - 0.38
					).normalized()
					var motion_direction: Vector2 = (
						orbit_tangent.lerp(dispersion_direction, dispersion * 0.82)
					).normalized()
					var swirl_tail: float = (3.2 + swirl_variation * 3.4) * scale_value
					draw_line(
						swirl_position - motion_direction * swirl_tail,
						swirl_position,
						Color(
							swirl_color.r,
							swirl_color.g,
							swirl_color.b,
							0.46 * swirl_alpha
						),
						maxf(0.75, 0.9 * scale_value),
						true
					)
