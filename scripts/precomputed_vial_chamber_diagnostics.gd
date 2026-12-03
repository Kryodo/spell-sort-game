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

	_draw_closed_outline(raw_outline, Color(0.15, 0.86, 1.0, 0.95), 1.8)
	_draw_closed_outline(safe_outline, Color(1.0, 0.34, 0.82, 0.98), 1.8)

	var level_colors: Array[Color] = [
		Color(1.0, 0.27, 0.22, 1.0),
		Color(1.0, 0.78, 0.18, 1.0),
		Color(0.36, 1.0, 0.48, 1.0),
		Color(0.45, 0.68, 1.0, 1.0)
	]
	for level_index in range(mini(level_lines.size(), level_colors.size())):
		var points: PackedVector2Array = level_lines[level_index]
		if points.size() < 2:
			continue
		var color: Color = level_colors[level_index]
		draw_polyline(points, color, 1.8, true)
		draw_circle(points[0], 3.2, color)
		draw_circle(points[points.size() - 1], 3.2, color)
		draw_line(
			points[0] + Vector2(0.0, -5.0),
			points[0] + Vector2(0.0, 5.0),
			color,
			1.4,
			true
		)
		draw_line(
			points[points.size() - 1] + Vector2(0.0, -5.0),
			points[points.size() - 1] + Vector2(0.0, 5.0),
			color,
			1.4,
			true
		)
		draw_string(
			ThemeDB.fallback_font,
			points[0] + Vector2(4.0, -5.0),
			str(level_index + 1),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			12,
			color
		)

	draw_string(
		ThemeDB.fallback_font,
		Vector2(3.0, 14.0),
		"CYAN: authored chamber  |  MAGENTA: inset chamber  |  1-4: fill heights",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		11,
		Color(1.0, 1.0, 1.0, 0.95)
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
