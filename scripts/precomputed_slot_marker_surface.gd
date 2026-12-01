extends Control
	const COMPLETION_STAGGER := 0.115
	const COMPLETION_BLOOM_DURATION := 0.90

	var slot_markers: Array = []
	var _marker_geometry: Array[Dictionary] = []
	var _completion_active: bool = false
	var _completion_time: float = 0.0

	func _ready() -> void:
		set_process(false)

	func configure(markers: Array) -> void:
		slot_markers = markers.duplicate(true)
		_rebuild_marker_geometry()
		queue_redraw()

	func _rebuild_marker_geometry() -> void:
		_marker_geometry.clear()
		for marker in slot_markers:
			var centre: Vector2 = marker["centre"]
			var radius: Vector2 = marker["radius"]
			var shadow := _ellipse_points(
				centre + Vector2(0.0, 5.0),
				radius.x * 1.12,
				radius.y * 1.28,
				48
			)
			var inset := _ellipse_points(centre, radius.x, radius.y, 48)
			var inner := _ellipse_points(
				centre + Vector2(0.0, -1.0),
				radius.x * 0.82,
				radius.y * 0.72,
				48
			)

			var completion_halos: Array[PackedVector2Array] = []
			for layer in range(1, 6):
				var fraction: float = float(layer) / 5.0
				var radius_scale: float = lerpf(1.12, 1.92, fraction)
				completion_halos.append(_ellipse_points(
					centre + Vector2(0.0, 1.0),
					radius.x * radius_scale,
					radius.y * (radius_scale + 0.28),
					48
				))

			_marker_geometry.append({
				"shadow": shadow,
				"inset": inset,
				"inset_closed": _closed_points(inset),
				"inner": inner,
				"inner_closed": _closed_points(inner),
				"inner_light": _ellipse_points(
					centre,
					radius.x * 0.88,
					radius.y * 0.76,
					48
				),
				"completion_halos": completion_halos
			})

	func set_completion_state(completed: bool, bottles: Array, palette: Dictionary) -> void:
		if completed:
			_update_completion_targets(bottles, palette)

		if completed == _completion_active:
			if completed:
				queue_redraw()
			return

		_completion_active = completed
		_completion_time = 0.0
		set_process(_completion_active)
		queue_redraw()

	func _update_completion_targets(bottles: Array, palette: Dictionary) -> void:
		# Read the live vial contents after the final pour, not the level's starting layout.
		for marker_index in range(slot_markers.size()):
			var marker: Dictionary = slot_markers[marker_index]
			var has_contents := false
			var glow_color: Color = Color(0.54, 0.84, 0.72, 1.0)

			if marker_index < bottles.size():
				var vial_value: Variant = bottles[marker_index]
				if is_instance_valid(vial_value):
					var contents: Array = vial_value.call("get_contents")
					has_contents = not contents.is_empty()
					if has_contents:
						glow_color = palette.get(String(contents.back()), glow_color)

			marker["has_contents"] = has_contents
			marker["glow_color"] = glow_color
			slot_markers[marker_index] = marker

	func _process(delta: float) -> void:
		if not _completion_active:
			return
		_completion_time += delta
		queue_redraw()

	func _draw() -> void:
		for marker_index in range(slot_markers.size()):
			if marker_index >= _marker_geometry.size():
				continue
			var marker: Dictionary = slot_markers[marker_index]
			var geometry: Dictionary = _marker_geometry[marker_index]
			var scale_value: float = float(marker["scale"])
			var has_contents: bool = bool(marker.get("has_contents", false))
			var glow_color: Color = marker.get("glow_color", Color(0.54, 0.84, 0.72, 1.0))
			var glow_strength: float = _get_completion_strength(marker_index) if has_contents else 0.0

			draw_colored_polygon(geometry["shadow"], Color(0.0, 0.0, 0.0, 0.38))

			if glow_strength > 0.001:
				_draw_completion_glow(geometry["completion_halos"], glow_color, glow_strength)

			draw_colored_polygon(geometry["inset"], Color(0.012, 0.025, 0.026, 0.72))

			if glow_strength > 0.001:
				draw_colored_polygon(
					geometry["inner_light"],
					Color(glow_color.r, glow_color.g, glow_color.b, 0.060 * glow_strength)
				)

			var rim_color := Color(0.38, 0.60, 0.54, 0.25)
			if glow_strength > 0.001:
				rim_color = Color(
					lerpf(rim_color.r, glow_color.r, 0.38 * glow_strength),
					lerpf(rim_color.g, glow_color.g, 0.38 * glow_strength),
					lerpf(rim_color.b, glow_color.b, 0.38 * glow_strength),
					lerpf(rim_color.a, 0.40, glow_strength)
				)
			draw_polyline(
				geometry["inset_closed"],
				rim_color,
				maxf(1.0, 1.35 * scale_value),
				true
			)

			draw_polyline(
				geometry["inner_closed"],
				Color(0.72, 0.80, 0.69, 0.10),
				1.0,
				true
			)

	func _get_completion_strength(marker_index: int) -> float:
		if not _completion_active:
			return 0.0
		var local_time: float = _completion_time - float(marker_index) * COMPLETION_STAGGER
		if local_time <= 0.0:
			return 0.0
		var progress: float = clampf(local_time / COMPLETION_BLOOM_DURATION, 0.0, 1.0)
		var bloom: float = 1.0 - pow(1.0 - progress, 3.0)
		var breathing: float = 0.96 + 0.04 * sin(local_time * 1.15)
		return bloom * breathing

	func _draw_completion_glow(
		halos: Array,
		glow_color: Color,
		strength: float
	) -> void:
		# The five halo paths are precomputed; only their alpha animates.
		for halo_index in range(halos.size() - 1, -1, -1):
			var fraction: float = float(halo_index + 1) / 5.0
			var alpha: float = lerpf(0.032, 0.012, fraction) * strength
			draw_colored_polygon(
				halos[halo_index],
				Color(glow_color.r, glow_color.g, glow_color.b, alpha)
			)

	func _ellipse_points(centre: Vector2, radius_x: float, radius_y: float, segments: int) -> PackedVector2Array:
		var points := PackedVector2Array()
		for index in range(segments):
			var angle: float = TAU * float(index) / float(segments)
			points.append(centre + Vector2(cos(angle) * radius_x, sin(angle) * radius_y))
		return points

	func _closed_points(points: PackedVector2Array) -> PackedVector2Array:
		var closed := points.duplicate()
		if not closed.is_empty():
			closed.append(closed[0])
		return closed

