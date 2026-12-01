extends "res://scripts/atelier_hub.gd"



func _process(delta: float) -> void:
	# Candle placement is authored in the scene. Only animate its appearance
	# here, so editor-adjusted positions remain intact at runtime.
	_ambience_time += delta
	if not is_instance_valid(_candle_flame) or not is_instance_valid(_candle_glow):
		return

	_candle_flame.rotation = sin(_ambience_time * 4.7) * 0.026
	_candle_flame.scale = Vector2(
		1.0 + sin(_ambience_time * 7.3) * 0.018,
		1.0 + sin(_ambience_time * 5.9) * 0.035
	)
	_candle_glow.modulate.a = 0.76 + sin(_ambience_time * 1.9) * 0.045 + sin(_ambience_time * 3.2) * 0.018


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_load_progress()

	# These nodes are authored in atelier_hub_editable.tscn and remain
	# directly selectable and movable in the Godot 2D editor.
	_candle_glow = get_node("RoomAtmosphere/CandleGlow") as TextureRect
	_candle_flame = get_node("RoomAtmosphere/CandleFlame") as TextureRect
	_atlas_button = get_node("RoomUI/AtlasHotspot") as Button
	_atlas_status = get_node("RoomUI/AtlasStatus") as Label
	_subtitle_label = get_node("RoomUI/Subtitle") as Label
	_workbench_button = get_node("RoomUI/WorkbenchButton") as Button

	_atlas_button.disabled = not _first_lessons_complete
	var atlas_title := get_node("RoomUI/AtlasTitle") as Label
	atlas_title.add_theme_color_override(
		"font_color",
		Color("#d4c29a") if _first_lessons_complete else Color("#817f6d")
	)
	_atlas_status.add_theme_color_override(
		"font_color",
		Color("#c0a36d") if _first_lessons_complete else Color("#777b6d")
	)
	_atlas_button.add_theme_stylebox_override("normal", _empty_style())
	_atlas_button.add_theme_stylebox_override("hover", _flat_style(
		Color(0.72, 0.60, 0.37, 0.045),
		Color(0.72, 0.60, 0.37, 0.10),
		10,
		1
	))
	_atlas_button.add_theme_stylebox_override("pressed", _flat_style(
		Color(0.72, 0.60, 0.37, 0.075),
		Color(0.72, 0.60, 0.37, 0.16),
		10,
		1
	))
	_atlas_button.add_theme_stylebox_override("disabled", _empty_style())
	_atlas_button.pressed.connect(_open_atlas)

	# Keep the original button appearance; only its node placement moved
	# from code into the editable scene.
	var normal_fill := Color(0.075, 0.105, 0.088, 0.90)
	var normal_border := Color(0.67, 0.54, 0.34, 0.50)
	_workbench_button.add_theme_color_override("font_color", Color("#e0d7bd"))
	_workbench_button.add_theme_color_override("font_hover_color", Color("#f0e5c9"))
	_workbench_button.add_theme_stylebox_override("normal", _flat_style(
		normal_fill, normal_border, 16, 1
	))
	_workbench_button.add_theme_stylebox_override("hover", _flat_style(
		normal_fill.lightened(0.15), normal_border.lightened(0.16), 16, 1
	))
	_workbench_button.add_theme_stylebox_override("pressed", _flat_style(
		normal_fill.lightened(0.23), normal_border.lightened(0.24), 16, 1
	))
	_workbench_button.add_theme_stylebox_override("disabled", _flat_style(
		Color(0.05, 0.07, 0.06, 0.70),
		Color(0.36, 0.38, 0.31, 0.12),
		16,
		1
	))
	_workbench_button.pressed.connect(_open_workbench)

	_update_room_state()
	set_process(true)
