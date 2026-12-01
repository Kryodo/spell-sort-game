extends Button
	var icon_kind: String = "undo"
	var caption: String = ""

	func configure(kind: String, caption_text: String = "") -> void:
		icon_kind = kind
		caption = caption_text
		queue_redraw()

	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(84.0, 78.0)
		add_theme_color_override("font_color", Color("#dce7df"))
		add_theme_color_override("font_disabled_color", Color(0.75, 0.82, 0.77, 0.28))
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color(0.10, 0.17, 0.17, 0.48)
		normal.border_color = Color(0.55, 0.73, 0.65, 0.08)
		normal.set_border_width_all(1)
		normal.set_corner_radius_all(24)
		normal.set_content_margin_all(0.0)
		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = Color(0.19, 0.31, 0.28, 0.82)
		hover.border_color = Color(0.66, 0.84, 0.74, 0.20)
		var pressed := normal.duplicate() as StyleBoxFlat
		pressed.bg_color = Color(0.28, 0.32, 0.25, 0.92)
		add_theme_stylebox_override("normal", normal)
		add_theme_stylebox_override("hover", hover)
		add_theme_stylebox_override("pressed", pressed)
		add_theme_stylebox_override("disabled", normal)

	func _draw() -> void:
		var centre := Vector2(size.x * 0.5, 25.0)
		var ink := Color("#dce8df")
		if disabled:
			ink.a = 0.30

		match icon_kind:
			"back":
				draw_line(centre + Vector2(7.0, -8.0), centre + Vector2(-2.0, 0.0), ink, 2.0, true)
				draw_line(centre + Vector2(-2.0, 0.0), centre + Vector2(7.0, 8.0), ink, 2.0, true)
				draw_line(centre + Vector2(-2.0, 0.0), centre + Vector2(12.0, 0.0), ink, 2.0, true)
			"menu":
				for offset in [-9.0, 0.0, 9.0]:
					draw_circle(centre + Vector2(offset, 0.0), 1.9, ink)
			"pipette":
				var stem := PackedVector2Array([
					centre + Vector2(-8.0, -8.0),
					centre + Vector2(7.0, 7.0)
				])
				draw_line(stem[0], stem[1], ink, 3.0, true)
				draw_line(centre + Vector2(-11.0, -5.0), centre + Vector2(-5.0, -11.0), ink, 3.0, true)
				draw_line(centre + Vector2(4.0, 4.0), centre + Vector2(10.0, -2.0), ink, 3.0, true)
				draw_line(centre + Vector2(7.0, 7.0), centre + Vector2(11.0, 15.0), ink, 1.8, true)
				draw_circle(centre + Vector2(12.0, 17.0), 1.8, ink)
			"transmute":
				draw_line(centre + Vector2(0.0, -12.0), centre + Vector2(0.0, 12.0), ink, 1.8, true)
				draw_line(centre + Vector2(-12.0, 0.0), centre + Vector2(12.0, 0.0), ink, 1.8, true)
				draw_line(centre + Vector2(-7.0, -7.0), centre + Vector2(7.0, 7.0), ink, 1.4, true)
				draw_line(centre + Vector2(-7.0, 7.0), centre + Vector2(7.0, -7.0), ink, 1.4, true)
				draw_circle(centre, 3.0, ink)
			"continue":
				draw_line(centre + Vector2(-10.0, 0.0), centre + Vector2(10.0, 0.0), ink, 2.2, true)
				draw_line(centre + Vector2(3.0, -8.0), centre + Vector2(11.0, 0.0), ink, 2.2, true)
				draw_line(centre + Vector2(11.0, 0.0), centre + Vector2(3.0, 8.0), ink, 2.2, true)
			"info":
				draw_arc(centre, 11.0, 0.0, TAU, 36, ink, 1.8, true)
				draw_circle(centre + Vector2(0.0, -5.0), 1.2, ink)
				draw_line(centre + Vector2(0.0, 0.0), centre + Vector2(0.0, 7.0), ink, 1.8, true)
			"undo":
				draw_arc(centre + Vector2(1.0, 1.0), 9.0, deg_to_rad(42.0), deg_to_rad(318.0), 28, ink, 2.0, true)
				draw_line(centre + Vector2(-8.0, -8.0), centre + Vector2(-13.0, -1.0), ink, 2.0, true)
				draw_line(centre + Vector2(-8.0, -8.0), centre + Vector2(-1.0, -10.0), ink, 2.0, true)
			_:
				draw_circle(centre, 8.0, ink)

		if not caption.is_empty():
			var caption_color := ink
			caption_color.a *= 0.92
			draw_string(
				ThemeDB.fallback_font,
				Vector2(3.0, size.y - 7.0),
				caption,
				HORIZONTAL_ALIGNMENT_CENTER,
				size.x - 6.0,
				11,
				caption_color
			)


