extends "res://scripts/test_tube_sorting_board.gd"

## Isolated test board for the cached ArrayMesh liquid renderer.
## The existing cached and reference boards remain unchanged.

const TestTubePrecomputedLiquidVialScript = preload(
	"res://scripts/test_tube_precomputed_liquid_vial.gd"
)
const DEBUG_NO_REFLECTION_VIAL_ART: Texture2D = preload(
	"res://assets/environments/SpellSort_LabBottle_Glass_Debug_NoReflections.svg"
)
const LIQUID_TEST_VIAL_SOURCE_SIZE := Vector2(160.0, 365.0)

@export var debug_no_reflection_artwork: bool = false


func _add_minimal_vial(
	index: int,
	position_value: Vector2,
	size_value: Vector2,
	markers: Array
) -> void:
	var vial: Control = TestTubePrecomputedLiquidVialScript.new()
	vial.name = "PrecomputedLiquidVial%02d" % (index + 1)
	vial.position = position_value
	vial.size = size_value
	vial.z_index = 2
	vial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vial_contents: Array = bottle_contents[index]
	vial.call(
		"setup",
		index,
		"",
		index % 4,
		PALETTE,
		vial_contents
	)
	if debug_no_reflection_artwork:
		# Keep the same chamber profile and liquid renderer; replace only the
		# artwork and suppress its separate far-base reflection pass.
		vial.call("set_vial_art", DEBUG_NO_REFLECTION_VIAL_ART)
		vial.call("set_debug_no_reflections", true)
		vial.call("set_debug_separator_guides", true)
	add_child(vial)
	bottle_nodes.append(vial)
	slot_positions.append(position_value)

	var foot := Vector2(
		position_value.x + size_value.x * 0.5,
		position_value.y + _vial_base_offset(size_value)
	)
	var slot_glow_color: Color = Color(0.54, 0.84, 0.72, 1.0)
	if not vial_contents.is_empty():
		slot_glow_color = PALETTE.get(String(vial_contents.back()), slot_glow_color)
	markers.append({
		"centre": foot,
		"radius": Vector2(size_value.x * 0.27, size_value.x * 0.075),
		"scale": size_value.x / LIQUID_TEST_VIAL_SOURCE_SIZE.x,
		"has_contents": not vial_contents.is_empty(),
		"glow_color": slot_glow_color
	})

	if index == int(level_data.get("locked_vial", -1)):
		locked_label = _make_label(
			"SEALED",
			position_value + Vector2(4.0, size_value.y * 0.54),
			Vector2(size_value.x - 8.0, 24.0),
			11,
			Color("#f5d69a")
		)
		locked_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		locked_label.z_index = 8
		locked_label.add_to_group("direction_level_overlay")
		add_child(locked_label)


func _refresh_hud() -> void:
	super._refresh_hud()
	if debug_no_reflection_artwork:
		if is_instance_valid(_chapter_label):
			_chapter_label.text = "DEBUG  ·  NO GLASS REFLECTIONS"
		if is_instance_valid(_experiment_title):
			_experiment_title.text = "CYAN = CHAMBER LIMIT  ·  GOLD = LIQUID BAND EDGES"
		if is_instance_valid(level_label):
			level_label.text = "REFLECTIONS REMOVED  ·  SEPARATOR CURVES SHOWN"
		return
	if is_instance_valid(_chapter_label):
		_chapter_label.text = "PRECOMPUTED MESH  ·  SHADER SURFACE EXPERIMENT"
	if is_instance_valid(_experiment_title):
		_experiment_title.text = "CACHED LIQUID GEOMETRY  ·  ARRAYMESH"
	if is_instance_valid(level_label):
		if round_complete:
			level_label.text = "PRECOMPUTED MESH  ·  EXPERIMENT COMPLETE"
		else:
			level_label.text = "PRECOMPUTED MESH  ·  LEVEL %02d / 10" % (current_level + 1)
