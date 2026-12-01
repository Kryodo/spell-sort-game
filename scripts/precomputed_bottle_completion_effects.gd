extends Control
	const ANIMATION_DURATION := 2.18
	const WISP_COUNT := 3
	const WISP_SAMPLE_COUNT := 25
	const WISP_RISE_DURATION := 1.62
	const DUST_COUNT := 22
	const DUST_LIFETIME := 1.02

	var _bottles: Array = []
	var _palette: Dictionary = {}
	var _animations: Array[Dictionary] = []

	func configure(bottles: Array, palette: Dictionary) -> void:
		_bottles = bottles.duplicate()
		_palette = palette.duplicate()
		_animations.clear()
		set_process(false)
		queue_redraw()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)

	func play_for_vial(vial_index: int, essence: String) -> void:
		if vial_index < 0 or vial_index >= _bottles.size():
			return
		var vial_value: Variant = _bottles[vial_index]
		if not is_instance_valid(vial_value):
			return

		for animation_index in range(_animations.size() - 1, -1, -1):
			if int(_animations[animation_index]["vial_index"]) == vial_index:
				_animations.remove_at(animation_index)

		var essence_color: Color = _palette.get(
			essence,
			Color(0.45, 0.78, 0.75, 1.0)
		)
		if vial_value.has_method("play_completion_awakening"):
			vial_value.call("play_completion_awakening", essence_color)
			return

		_animations.append({
			"vial_index": vial_index,
			"elapsed": 0.0,
			"color": essence_color
		})
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		for animation_index in range(_animations.size() - 1, -1, -1):
			var animation: Dictionary = _animations[animation_index]
			var elapsed: float = float(animation["elapsed"]) + delta
			if elapsed >= ANIMATION_DURATION:
				_animations.remove_at(animation_index)
			else:
				animation["elapsed"] = elapsed
				_animations[animation_index] = animation

		if _animations.is_empty():
			set_process(false)
		queue_redraw()

	func _get_bottle_parent_point(vial: Control, local_point: Vector2) -> Vector2:
		var transformed_point: Vector2 = local_point
		if vial.has_method("get_point_local_for_pose"):
			var pose: Vector2 = vial.call("get_pose")
			var draw_scale: float = float(vial.call("get_draw_scale"))
			transformed_point = vial.call(
				"get_point_local_for_pose",
				local_point,
				pose,
				draw_scale
			)
		return vial.position + transformed_point

	func _build_wisp_polygon(
		points: PackedVector2Array,
		half_width: float,
		phase: float
	) -> PackedVector2Array:
		var left_edge := PackedVector2Array()
		var right_edge := PackedVector2Array()
		var polygon := PackedVector2Array()
		if points.size() < 3:
			return polygon

		for point_index in range(points.size()):
			var tangent: Vector2
			if point_index == 0:
				tangent = (points[1] - points[0]).normalized()
			elif point_index == points.size() - 1:
				tangent = (points[point_index] - points[point_index - 1]).normalized()
			else:
				tangent = (points[point_index + 1] - points[point_index - 1]).normalized()
			var along: float = float(point_index) / float(points.size() - 1)
			var petal_body: float = pow(maxf(0.0, sin(PI * along)), 0.52)
			var uneven_fold: float = 0.82 + 0.18 * sin(along * TAU * 1.45 + phase)
			var taper: float = lerpf(0.38, 1.0, petal_body) * uneven_fold
			var offset: Vector2 = tangent.rotated(PI * 0.5) * half_width * taper
			left_edge.append(points[point_index] + offset)
			right_edge.append(points[point_index] - offset)

		for point in left_edge:
			polygon.append(point)
		for point_index in range(right_edge.size() - 1, -1, -1):
			polygon.append(right_edge[point_index])
		return polygon

	func _draw_four_point_star(centre: Vector2, radius: float, colour: Color) -> void:
		var points := PackedVector2Array()
		for point_index in range(8):
			var angle: float = -PI * 0.5 + float(point_index) * PI * 0.25
			var point_radius: float = radius if point_index % 2 == 0 else radius * 0.24
			points.append(centre + Vector2(cos(angle), sin(angle)) * point_radius)
		draw_colored_polygon(points, colour)

	func _draw() -> void:
		for animation in _animations:
			var vial_index: int = int(animation["vial_index"])
			if vial_index < 0 or vial_index >= _bottles.size():
				continue
			var vial_value: Variant = _bottles[vial_index]
			if not is_instance_valid(vial_value):
				continue
			var vial := vial_value as Control
			var vessel_rect: Rect2 = vial.call("_get_vessel_rect")
			if vessel_rect.size.x <= 0.0 or vessel_rect.size.y <= 0.0:
				continue

			var elapsed: float = float(animation["elapsed"])
			var essence_color: Color = animation["color"]
			var champagne := essence_color.lerp(Color(1.0, 0.94, 0.73, 1.0), 0.48)
			var gold := Color(1.0, 0.76, 0.39, 1.0)
			var surface_point: Vector2 = vial.call("get_liquid_surface_position_in_parent")
			var mouth_local: Vector2 = vial.call("get_mouth_local")
			var mouth_point: Vector2 = _get_bottle_parent_point(vial, mouth_local)
			var visual_width: float = vessel_rect.size.x * float(vial.call("get_draw_scale"))
			var rise_height: float = maxf(24.0, surface_point.y - mouth_point.y)
			var orbit_width: float = visual_width * 0.38
			var wisps_fade: float = smoothstep(0.03, 0.22, elapsed) * (
				1.0 - smoothstep(1.48, 1.94, elapsed)
			)

			# Three uneven essence wisps bloom directly from the liquid surface.
			# Each is a filled petal-like flow with its own curl, width and path.
			var wisp_phases: Array[float] = [-0.55, 1.85, 4.05]
			var wisp_turns: Array[float] = [0.66, 0.94, 0.76]
			var wisp_widths: Array[float] = [0.125, 0.105, 0.115]
			for wisp_index in range(WISP_COUNT):
				var phase: float = wisp_phases[wisp_index]
				var turn_count: float = wisp_turns[wisp_index]
				var rise_progress: float = clampf(
					(elapsed - float(wisp_index) * 0.075) / WISP_RISE_DURATION,
					0.0,
					1.0
				)
				if rise_progress <= 0.035 or wisps_fade <= 0.005:
					continue

				var wisp_points := PackedVector2Array()
				for sample_index in range(WISP_SAMPLE_COUNT):
					var sample_t: float = float(sample_index) / float(WISP_SAMPLE_COUNT - 1)
					var rise_t: float = sample_t * rise_progress
					var path_angle: float = rise_t * TAU * turn_count + phase + elapsed * 0.92
					var start_spread: float = sin(phase + 0.7) * visual_width * 0.16
					var end_spread: float = sin(phase + 2.25) * visual_width * 0.075
					var lateral_curl: float = sin(path_angle) * orbit_width * (
						0.16 + 0.68 * sin(PI * rise_t * 0.88)
					)
					var organic_waver: float = sin(
						rise_t * TAU * 2.0 + elapsed * 3.2 + phase
					) * visual_width * 0.035
					var point_x: float = (
						lerpf(surface_point.x + start_spread, mouth_point.x + end_spread, rise_t)
						+ lateral_curl
						+ organic_waver
					)
					var point_y: float = lerpf(
						surface_point.y + 1.0,
						mouth_point.y - vessel_rect.size.y * 0.075,
						rise_t
					)
					wisp_points.append(Vector2(point_x, point_y))

				var half_width: float = visual_width * float(wisp_widths[wisp_index])
				var glow_shape: PackedVector2Array = _build_wisp_polygon(
					wisp_points,
					half_width * 1.65,
					phase
				)
				var body_shape: PackedVector2Array = _build_wisp_polygon(
					wisp_points,
					half_width,
					phase + 0.8
				)
				var core_shape: PackedVector2Array = _build_wisp_polygon(
					wisp_points,
					half_width * 0.34,
					phase + 1.6
				)
				var wisp_tint: Color = essence_color.lerp(
					gold if wisp_index == 1 else champagne,
					0.18 if wisp_index == 1 else 0.24
				)
				draw_colored_polygon(
					glow_shape,
					Color(gold.r, gold.g, gold.b, 0.105 * wisps_fade)
				)
				draw_colored_polygon(
					body_shape,
					Color(wisp_tint.r, wisp_tint.g, wisp_tint.b, 0.31 * wisps_fade)
				)
				draw_colored_polygon(
					core_shape,
					Color(champagne.r, champagne.g, champagne.b, 0.19 * wisps_fade)
				)

			# Fine fragments peel away from the wisps and drift outward as they rise.
			for dust_index in range(DUST_COUNT):
				var dust_phase: float = float(dust_index) * 2.399
				var birth_progress: float = fposmod(float(dust_index) * 0.618, 1.0)
				var birth_time: float = 0.16 + birth_progress * 0.76
				var particle_age: float = elapsed - birth_time
				if particle_age < 0.0 or particle_age >= DUST_LIFETIME:
					continue
				var life: float = clampf(particle_age / DUST_LIFETIME, 0.0, 1.0)
				var origin_t: float = 0.12 + birth_progress * 0.72
				var origin_angle: float = origin_t * TAU * 0.76 + dust_phase
				var origin_spread: float = sin(dust_phase * 1.7) * visual_width * 0.12
				var origin := Vector2(
					lerpf(surface_point.x, mouth_point.x, origin_t)
						+ sin(origin_angle) * orbit_width * 0.48
						+ origin_spread,
					lerpf(surface_point.y, mouth_point.y, origin_t)
				)
				var scatter_amount: float = visual_width * lerpf(
					0.10,
					0.34,
					0.5 + 0.5 * sin(dust_phase * 1.31)
				)
				var particle_position := origin + Vector2(
					sin(dust_phase + life * 3.1) * scatter_amount * life,
					-life * rise_height * 0.18
					+ cos(dust_phase * 1.4 + life * 3.8) * visual_width * 0.055 * life
				)
				var particle_fade: float = smoothstep(0.0, 0.12, life) * (
					1.0 - smoothstep(0.58, 1.0, life)
				)
				var twinkle: float = 0.48 + 0.52 * (
					0.5 + 0.5 * sin(elapsed * 12.5 + dust_phase)
				)
				var particle_radius: float = lerpf(0.72, 1.52, 0.5 + 0.5 * sin(dust_phase))
				draw_circle(
					particle_position,
					particle_radius * 3.0,
					Color(gold.r, gold.g, gold.b, 0.22 * particle_fade * twinkle)
				)
				draw_circle(
					particle_position,
					particle_radius,
					Color(champagne.r, champagne.g, champagne.b, 0.90 * particle_fade * twinkle)
				)
				if dust_index % 5 == 0:
					var spark_pulse: float = pow(
						maxf(0.0, sin(elapsed * 9.0 + dust_phase)),
						3.0
					)
					if spark_pulse > 0.28:
						var spark_size: float = 1.5 + spark_pulse * 1.8
						var spark_color := Color(1.0, 0.98, 0.88, 0.88 * spark_pulse * particle_fade)
						draw_line(
							particle_position + Vector2(-spark_size, 0.0),
							particle_position + Vector2(spark_size, 0.0),
							spark_color,
							1.0,
							true
						)
						draw_line(
							particle_position + Vector2(0.0, -spark_size),
							particle_position + Vector2(0.0, spark_size),
							spark_color,
							1.0,
							true
						)

			# One small alchemical star forms above the neck as the wisps dissolve.
			var star_fade: float = smoothstep(1.43, 1.66, elapsed) * (
				1.0 - smoothstep(1.88, 2.12, elapsed)
			)
			if star_fade > 0.005:
				var star_centre := mouth_point + Vector2(0.0, -vessel_rect.size.y * 0.075)
				var star_approach: float = smoothstep(1.43, 1.73, elapsed)
				var star_radius: float = lerpf(2.0, visual_width * 0.115, star_approach)
				star_radius *= 1.0 + 0.08 * sin(elapsed * 12.0)
				draw_circle(
					star_centre,
					star_radius * 2.7,
					Color(gold.r, gold.g, gold.b, 0.20 * star_fade)
				)
				draw_arc(
					star_centre,
					star_radius * 1.55,
					0.0,
					TAU,
					28,
					Color(gold.r, gold.g, gold.b, 0.44 * star_fade),
					1.0,
					true
				)
				_draw_four_point_star(
					star_centre,
					star_radius,
					Color(champagne.r, champagne.g, champagne.b, 0.96 * star_fade)
				)
				draw_circle(
					star_centre,
					maxf(1.0, star_radius * 0.18),
					Color(1.0, 1.0, 0.97, star_fade)
				)
				var ray_length: float = star_radius * 1.75
				var ray_color := Color(1.0, 0.97, 0.84, 0.76 * star_fade)
				draw_line(
					star_centre + Vector2(-ray_length, 0.0),
					star_centre + Vector2(ray_length, 0.0),
					ray_color,
					1.15,
					true
				)
				draw_line(
					star_centre + Vector2(0.0, -ray_length),
					star_centre + Vector2(0.0, ray_length),
					ray_color,
					1.15,
					true
				)

