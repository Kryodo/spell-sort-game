extends Control
	var _time: float = 0.0
	var _motes: Array[Dictionary] = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(true)
		for index in range(15):
			_motes.append({
				"position": Vector2(
					randf_range(55.0, 665.0),
					randf_range(300.0, 1080.0)
				),
				"speed": randf_range(3.5, 10.0),
				"size": randf_range(0.7, 1.6),
				"phase": randf_range(0.0, TAU)
			})

	func _process(delta: float) -> void:
		_time += delta
		for index in range(_motes.size()):
			var mote: Dictionary = _motes[index]
			var position_value: Vector2 = mote["position"]
			position_value.y -= float(mote["speed"]) * delta
			position_value.x += sin(_time * 0.34 + float(mote["phase"])) * delta * 2.0
			if position_value.y < 280.0:
				position_value.y = randf_range(940.0, 1090.0)
				position_value.x = randf_range(55.0, 665.0)
			mote["position"] = position_value
			_motes[index] = mote
		queue_redraw()

	func _draw() -> void:
		for mote in _motes:
			var position_value: Vector2 = mote["position"]
			var pulse := 0.5 + 0.5 * sin(_time * 1.25 + float(mote["phase"]))
			var radius: float = float(mote["size"])
			var alpha: float = 0.035 + pulse * 0.045
			draw_circle(position_value, radius * 2.8, Color(0.44, 0.78, 0.68, alpha * 0.16))
			draw_circle(position_value, radius, Color(0.75, 0.91, 0.78, alpha))

		_draw_candle(Vector2(144.0, 1228.0), 0.0)
		_draw_candle(Vector2(576.0, 1228.0), 1.8)

	func _draw_candle(base: Vector2, phase_offset: float) -> void:
		var flicker: float = sin(_time * 8.4 + phase_offset) * 1.7 + sin(_time * 13.1 + phase_offset) * 0.8
		var flame_center := Vector2(base.x + flicker * 0.34, base.y - 72.0)
		draw_circle(flame_center, 27.0, Color(1.0, 0.58, 0.25, 0.018))
		draw_circle(flame_center, 15.0, Color(1.0, 0.69, 0.35, 0.035))

		draw_rect(
			Rect2(base.x - 8.0, base.y - 54.0, 16.0, 52.0),
			Color("#cbbd91")
		)
		draw_rect(
			Rect2(base.x - 5.5, base.y - 51.0, 3.0, 44.0),
			Color(1.0, 0.96, 0.80, 0.24)
		)
		draw_colored_polygon(
			PackedVector2Array([
				Vector2(base.x - 8.0, base.y - 54.0),
				Vector2(base.x - 5.0, base.y - 59.0),
				Vector2(base.x + 1.0, base.y - 55.0),
				Vector2(base.x + 8.0, base.y - 58.0),
				Vector2(base.x + 8.0, base.y - 51.0),
				Vector2(base.x - 8.0, base.y - 51.0)
			]),
			Color("#e0d1a7")
		)
		draw_line(
			Vector2(base.x, base.y - 55.0),
			Vector2(base.x + 0.5, base.y - 65.0),
			Color("#40352a"),
			1.3,
			true
		)

		draw_colored_polygon(
			PackedVector2Array([
				flame_center + Vector2(0.0, -14.0 - flicker * 0.25),
				flame_center + Vector2(7.0, -2.0),
				flame_center + Vector2(5.0, 8.0),
				flame_center + Vector2(-4.0, 9.0),
				flame_center + Vector2(-8.0, 0.0)
			]),
			Color(1.0, 0.54, 0.19, 0.86)
		)
		draw_colored_polygon(
			PackedVector2Array([
				flame_center + Vector2(0.0, -7.0),
				flame_center + Vector2(3.0, 1.0),
				flame_center + Vector2(1.5, 6.0),
				flame_center + Vector2(-2.0, 5.0),
				flame_center + Vector2(-3.0, 0.0)
			]),
			Color(1.0, 0.87, 0.56, 0.94)
		)

		draw_colored_polygon(
			PackedVector2Array([
				Vector2(base.x - 15.0, base.y - 2.0),
				Vector2(base.x - 12.0, base.y - 8.0),
				Vector2(base.x + 12.0, base.y - 8.0),
				Vector2(base.x + 15.0, base.y - 2.0),
				Vector2(base.x + 11.0, base.y + 2.0),
				Vector2(base.x - 11.0, base.y + 2.0)
			]),
			Color(0.38, 0.29, 0.18, 0.82)
		)
		draw_line(
			Vector2(base.x - 10.0, base.y - 5.0),
			Vector2(base.x + 10.0, base.y - 5.0),
			Color(0.85, 0.69, 0.43, 0.60),
			1.1,
			true
		)

