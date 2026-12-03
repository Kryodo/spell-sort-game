extends Node2D

var _bottle: Control


func configure(bottle: Control) -> void:
	_bottle = bottle
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(_bottle):
		return

	var diagnostic_data: Dictionary = _bottle.call(
		"get_liquid_chamber_diagnostic_data"
	)
	var raw_outline: PackedVector2Array = diagnostic_data.get(
		"raw_outline",
		PackedVector2Array()
	)
	var safe_outline: PackedVector2Array = diagnostic_data.get(
		"safe_outline",
		PackedVector2Array()
	)
	var level_lines: Array = diagnostic_data.get("level_lines", [])

	# Use visibly different line weights so the authored and inset contours
	# remain distinguishable where they run close together.
	_draw_closed_outline(raw_outline, Color(0.10, 0.88, 1.0, 1.0), 2.4)
	_draw_closed_outline(safe_outline, Color(1.0, 0.28, 0.78, 1.0), 1.5)

	var level_colors: Array[Color] = [
		Color(1.0, 0.25, 0.19, 1.0),
		Color(1.0, 0.76, 0.10, 1.0),
		Color(0.25, 1.0, 0.38, 1.0),
		Color(0.38, 0.68, 1.0, 1.0)
	]
	for level_index in range(mini(level_lines.size(), level_colors.size())):
		var points: PackedVector2Array = level_lines[level_index]
		if points.size() < 2:
			continue

		var color: Color = level_colors[level_index]
		draw_polyline(points, color, 2.2, true)

		# Both wall hits are marked independently; the short crossbars make
		# the exact left/right endpoint locations easy to compare.
		for endpoint in [points[0], points[points.size() - 1]]:
			draw_circle(endpoint, 4.2, color)
			draw_line(
				endpoint + Vector2(0.0, -6.0),
				endpoint + Vector2(0.0, 6.0),
				Color(0.015, 0.025, 0.03, 1.0),
				1.0,
				true
			)

		# Number badge at the left wall: 1 is the lowest fill, 4 the highest.
		var badge_rect := Rect2(points[0] + Vector2(5.0, -10.0), Vector2(17.0, 18.0))
		draw_rect(badge_rect, Color(0.005, 0.018, 0.022, 0.92), true)
		draw_string(
			ThemeDB.fallback_font,
			badge_rect.position + Vector2(5.0, 14.0),
			str(level_index + 1),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			14,
			color
		)

	_draw_compact_legend()


func _draw_compact_legend() -> void:
	# This legend is intentionally short and fully contained within each vial.
	# The old full-width sentence was repeated by every bottle and collided.
	var panel := Rect2(Vector2(4.0, 4.0), Vector2(116.0, 48.0))
	draw_rect(panel, Color(0.003, 0.014, 0.019, 0.92), true)
	draw_rect(panel, Color(0.42, 0.60, 0.66, 0.85), false, 1.0)

	draw_line(
		Vector2(11.0, 19.0),
		Vector2(27.0, 19.0),
		Color(0.10, 0.88, 1.0, 1.0),
		2.4,
		true
	)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(34.0, 23.0),
		"RAW PROFILE",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		12,
		Color(0.95, 0.98, 1.0, 1.0)
	)

	draw_line(
		Vector2(11.0, 39.0),
		Vector2(27.0, 39.0),
		Color(1.0, 0.28, 0.78, 1.0),
		1.8,
		true
	)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(34.0, 43.0),
		"INSET",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		12,
		Color(0.95, 0.98, 1.0, 1.0)
	)


func _draw_closed_outline(
	points: PackedVector2Array,
	color: Color,
	line_width: float
) -> void:
	if points.size() < 3:
		return
	var closed_points := points.duplicate()
	closed_points.append(points[0])
	draw_polyline(closed_points, color, line_width, true)
