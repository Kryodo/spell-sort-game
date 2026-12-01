extends Control

const PrecomputedLiquidVialScript = preload("res://scripts/precomputed_liquid_vial.gd")
const SlotMarkerSurfaceScript = preload("res://scripts/precomputed_slot_marker_surface.gd")
const SoftIconButtonScript = preload("res://scripts/precomputed_soft_icon_button.gd")
const AmbientAtmosphereScript = preload("res://scripts/precomputed_ambient_atmosphere.gd")
const BottleCompletionEffectsScript = preload("res://scripts/precomputed_bottle_completion_effects.gd")
const ProceduralSoundControllerScript = preload("res://scripts/precomputed_procedural_sound_controller.gd")
const ATELIER_SCENE := "res://scenes/atelier_hub.tscn"

const CAPACITY := 4

const BOTTLE_SOURCE_SIZE := Vector2(116.0, 365.0)

# A-G are the standard essences used by the expandable track. D is also the
# Dusk result used by the alchemy transmutation levels.

const PALETTE := {
	"A": Color(0.092, 0.920, 0.873, 1.0), # Tide — vivid turquoise
	"B": Color(0.980, 0.313, 0.098, 1.0), # Ember — fiery coral orange
	"C": Color(0.525, 0.235, 0.980, 1.0), # Moon — saturated amethyst
	"D": Color(0.225, 0.900, 0.409, 1.0), # Moss / Dusk result — lush emerald
	"E": Color(0.980, 0.651, 0.118, 1.0), # Amber — rich golden yellow
	"F": Color(0.176, 0.512, 0.980, 1.0), # Azure — vivid alchemical blue
	"G": Color(0.960, 0.230, 0.799, 1.0)  # Violet — brilliant orchid
}

const TRACK_A_LEVELS := [
	{
		"name": "First Separation",
		"description": "Two essences. Learn to lift a vial and pour its complete top layer group into an empty vessel or onto a matching essence.",
		"contents": [["A", "B", "A", "B"], ["B", "A", "B", "A"], [], []],
		"expected": ["A", "B"],
		"special": "classic"
	},
	{
		"name": "Third Essence",
		"description": "Three essences and one empty vessel. Plan where each temporary group should go.",
		"contents": [["C", "A", "B", "A"], ["A", "B", "C", "B"], ["B", "C", "A", "C"], []],
		"expected": ["A", "B", "C"],
		"special": "classic"
	},
	{
		"name": "The Tangle",
		"description": "Three essences with deeper interleaving. No new rule: the puzzle itself must provide the challenge.",
		"contents": [["A", "B", "C", "B"], ["C", "A", "C", "B"], ["A", "B", "A", "C"], []],
		"expected": ["A", "B", "C"],
		"special": "classic"
	},
	{
		"name": "Pipette",
		"description": "A one-use pipette can split a matching top group. Arm it, then pour when a source has multiple matching top layers. The pipette must be used to complete this level.",
		"contents": [["A", "B", "A", "B"], ["B", "A", "B", "A"], [], []],
		"expected": ["A", "B"],
		"special": "pipette",
		"precision_required": true
	},
	{
		"name": "The Careful Draught",
		"description": "Three essences and one precision charge. The pipette moves exactly one layer from a matching top group. Use it once to finish the puzzle.",
		"contents": [["C", "A", "B", "A"], ["A", "B", "C", "B"], ["B", "C", "A", "C"], []],
		"expected": ["A", "B", "C"],
		"special": "pipette",
		"precision_required": true
	},
	{
		"name": "Rune-Sealed Flask",
		"description": "The fourth flask is sealed as a receiver. Join two matching top layers in another vial to break the seal and unlock the extra space.",
		"contents": [["A", "B", "A"], ["B", "C", "A"], ["C", "B", "C"], []],
		"expected": ["A", "B", "C"],
		"special": "seal",
		"locked_vial": 3
	},
	{
		"name": "Breaking the Seal",
		"description": "A different arrangement, the same rune rule. First create a matching pair on top of a vial; only then can the sealed receiver be used.",
		"contents": [["B", "C", "B"], ["C", "A", "B"], ["A", "C", "A"], []],
		"expected": ["A", "B", "C"],
		"special": "seal",
		"locked_vial": 3
	},
	{
		"name": "Recipe Order",
		"description": "Build the recipe in the fourth vial, bottom-to-top: Tide → Ember → Moon → Tide. After the recipe is complete, purify the remaining Ember and Moon layers.",
		"contents": [["B", "C", "A"], ["C", "B"], ["B", "A", "C"], []],
		"special": "recipe",
		"recipe_target": 3,
		"recipe": ["A", "B", "C", "A"],
		"remaining_expected": ["B", "C"]
	},
	{
		"name": "Transmutation",
		"description": "Select the first vial and use TRANSMUTE. The adjacent Tide + Ember pair becomes one Dusk essence. Then sort Tide, Ember and Dusk.",
		"contents": [["A", "B", "A", "B"], ["B", "A", "B", "A"], [], []],
		"expected": ["A", "B", "D"],
		"special": "transmute",
		"transmute_required": true
	},
	{
		"name": "The Master Formula",
		"description": "Combine the known tools. First transmute Tide + Ember into Dusk. Then use the one-use pipette to split a multi-layer top group, and finish sorting.",
		"contents": [["A", "B", "A", "B"], ["B", "A", "B", "A"], [], []],
		"expected": ["A", "B", "D"],
		"special": "master",
		"transmute_required": true,
		"precision_required": true
	}
]

const TRACK_B_LEVELS := [
	{
		"name": "First Separation",
		"description": "Two essences across four vials. Two empty vessels give you room to learn the standard pour rules.",
		"contents": [["A", "B", "A", "B"], ["B", "A", "B", "A"], [], []],
		"expected": ["A", "B"]
	},
	{
		"name": "Third Essence",
		"description": "Three essences and four vials. One empty vessel must do the work of a temporary buffer.",
		"contents": [["C", "A", "B", "A"], ["A", "B", "C", "B"], ["B", "C", "A", "C"], []],
		"expected": ["A", "B", "C"]
	},
	{
		"name": "The Tangle",
		"description": "Three essences, one buffer, and a more interleaved starting state.",
		"contents": [["A", "B", "C", "B"], ["C", "A", "C", "B"], ["A", "B", "A", "C"], []],
		"expected": ["A", "B", "C"]
	},
	{
		"name": "A Wider Bench",
		"description": "Four essences and five vials. The first expansion adds a fifth position; there is no completely empty vial at the start.",
		"contents": [["A", "C", "D", "D"], ["B", "A", "C", "A"], ["C", "D"], ["D", "B", "B", "C"], ["B", "A"]],
		"expected": ["A", "B", "C", "D"]
	},
	{
		"name": "Extra Reagent",
		"description": "Four essences across six vials. One empty buffer remains, but the extra containers create more possible destinations.",
		"contents": [["A", "C", "D"], ["B", "D", "B", "A"], ["C", "B", "D"], ["D", "A", "C"], ["B", "A", "C"], []],
		"expected": ["A", "B", "C", "D"]
	},
	{
		"name": "Five Essences",
		"description": "Five essences across six vials. More colors, with no completely empty vial at the start.",
		"contents": [["A", "C"], ["B", "D", "B", "D"], ["C", "B", "C"], ["D", "E", "D", "C"], ["E", "A", "A", "B"], ["A", "E", "E"]],
		"expected": ["A", "B", "C", "D", "E"]
	},
	{
		"name": "The Second Row",
		"description": "Five essences across seven positions. A second row is now required, with one empty buffer.",
		"contents": [["A", "E", "D", "A"], ["B", "C", "E", "C"], ["C", "A", "C"], ["D", "B", "A"], ["E", "D"], ["D", "B", "B", "E"], []],
		"expected": ["A", "B", "C", "D", "E"]
	},
	{
		"name": "Six Essences",
		"description": "Six essences across seven positions. The second row stays, while the number of possible color groups increases.",
		"contents": [["A", "C", "A"], ["B", "F", "D", "D"], ["C", "B", "C", "C"], ["D", "E", "E", "B"], ["E", "A", "F"], ["F", "D", "A"], ["E", "B", "F"]],
		"expected": ["A", "B", "C", "D", "E", "F"]
	},
	{
		"name": "The Full Rack",
		"description": "Six essences across eight positions. One empty buffer remains in a full two-row layout.",
		"contents": [["A", "E", "B"], ["B", "A", "B", "A"], ["C", "B", "C"], ["D", "F", "F", "E"], ["E", "D", "E"], ["F", "C", "A"], ["F", "D", "D", "C"], []],
		"expected": ["A", "B", "C", "D", "E", "F"]
	},
	{
		"name": "Grand Sorting",
		"description": "Seven essences across eight positions. The largest conventional sorting layout in this test.",
		"contents": [["A", "D", "G"], ["B", "F", "B", "B"], ["C", "E", "D", "D"], ["D", "B", "G"], ["E", "G", "E", "F"], ["F", "C", "C"], ["G", "A", "F"], ["C", "A", "A", "E"]],
		"expected": ["A", "B", "C", "D", "E", "F", "G"]
	}
]

@export var launch_track: String = "A"

@export_range(0, 9, 1) var launch_level: int = 0

var current_track := "A"

var current_level := 0

var level_data: Dictionary = {}

var bottle_nodes: Array[Control] = []

var slot_positions: Array[Vector2] = []

var bottle_contents: Array = []

var move_history: Array[Dictionary] = []

var selected_vial := -1

var tool_selected_vial := -1

var drag_origin := Vector2.ZERO

var grab_offset := Vector2.ZERO

var is_dragging := false

var is_animating := false

var round_complete := false

var precision_armed := false

var precision_used := false

var seal_unlocked := false

var transmute_used := false

var recipe_progress := 0

var move_count := 0

var track_a_button: Button

var track_b_button: Button

var previous_button: Button

var next_button: Button

var next_level_action_button: Button

var restart_button: Button

var undo_button: Button

var pipette_button: Button

var transmute_button: Button

var level_label: Label

var description_label: Label

var status_label: Label

var move_label: Label

var objective_label: Label

var locked_label: Label

const DEBUG_BARE_POUR_STREAM := false

const POUR_DRAW_SCALE := 0.82

const POUR_POSE_LIFT := 24.0

const POUR_FULL_LEVEL := 4.0

const POUR_LOW_LEVEL := 1.0

const POUR_FULL_ANGLE_DEGREES := 80.0

const POUR_LOW_ANGLE_DEGREES := 98.0

const POUR_BOTTLE_DIP_PIXELS := 7.0

const TEST_VIAL_SOURCE_SIZE := Vector2(160.0, 365.0)

# One dynamic stream mesh with transparent outer rails and a saturated centre.

const STREAM_POINT_COUNT := 56

const STREAM_RAIL_OFFSETS := [-1.0, -0.72, 0.0, 0.72, 1.0]

const STREAM_RAIL_ALPHA := [1.0, 1.0, 1.0, 1.0, 1.0]

const STREAM_RAIL_VALUE_OFFSETS := [-0.085, -0.025, 0.075, 0.015, -0.065]

const STREAM_RAIL_SATURATION_SCALES := [1.0, 1.0, 0.92, 1.0, 1.0]

const VIAL_LEVELS := {
	4: 0,
	6: 4,
	8: 8
}

const LAYOUT_LABELS := {
	"line": "Line",
	"arc": "Arc",
	"rows": "Two rows"
}

const LAYOUT_NOTES := {
	"line": "Vessels share one horizontal line wherever the screen can comfortably fit them.",
	"arc": "Vessels follow a shallow curve, keeping the central positions slightly lower.",
	"rows": "Vessels use two aligned rows with a clear gap between the upper and lower groups."
}

var _selected_layout: String = "line"

var _selected_vial_count: int = 4

var _slot_surface: Control

var _layout_buttons: Dictionary = {}

var _count_buttons: Dictionary = {}

var _back_button: Button

var _menu_button: Button

var _objective_button: Button

var _experiment_title: Label

var _chapter_label: Label

var _status_tween: Tween

var _sheet_layer: Control

var _sheet_dimmer: ColorRect

var _sheet_panel: Panel

var _sheet_title: Label

var _sheet_content: VBoxContainer

var _sheet_kind: String = ""

var _undo_action_active: bool = false

var _pipette_action_active: bool = false

var _transmute_action_active: bool = false

var _continue_action_active: bool = false

var _drag_pointer := Vector2.ZERO

var _last_drag_pointer := Vector2.ZERO

var _drag_start_pointer := Vector2.ZERO

var _drag_pointer_velocity := Vector2.ZERO

var _drag_follow_velocity := Vector2.ZERO

var _drag_target_position := Vector2.ZERO

var _drag_hover_index: int = -1

var _drag_swing_time: float = 0.0

var _pour_source: int = -1

var _pour_target: int = -1

var _pour_source_preview: Array = []

var _pour_target_preview: Array = []

var _pour_source_start: float = 0.0

var _pour_target_start: float = 0.0

var _pour_amount: int = 0

var _pour_progress: float = 0.0

var _pour_color: Color = Color.WHITE

var _pour_stream_active: bool = false

var _pour_source_mouth_anchor: Vector2 = Vector2.ZERO

var _pour_direction: float = 1.0

var _stream_shape: MeshInstance2D

var _stream_mesh: ArrayMesh

var _stream_vertices: PackedVector2Array = PackedVector2Array()

var _stream_colors: PackedColorArray = PackedColorArray()

var _stream_indices: PackedInt32Array = PackedInt32Array()

var _stream_glint: Line2D

var _stream_drops: Array[Polygon2D] = []

var _splash_ring: Line2D

var _bottle_completion_effects: Control

var _sound_controller: Node

var _last_audio_tilt: float = 0.0


const LIQUID_TEST_VIAL_SOURCE_SIZE := Vector2(160.0, 365.0)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	current_track = "B" if launch_track == "B" else "A"
	current_level = clampi(launch_level, 0, 9)
	_build_interface()
	_load_level()


	if is_instance_valid(_back_button):
		_back_button.tooltip_text = "Return to the Atelier"



func _draw() -> void:
	draw_rect(Rect2(0.0, 0.0, 720.0, 1280.0), Color("#080e11"))
	draw_rect(Rect2(0.0, 0.0, 720.0, 300.0), Color("#0c1518"))

	for radius_step in range(12, 0, -1):
		var radius: float = float(radius_step) * 62.0
		var alpha: float = 0.004 + float(12 - radius_step) * 0.0015
		draw_circle(Vector2(360.0, 638.0), radius, Color(0.19, 0.39, 0.34, alpha))

	draw_rect(Rect2(0.0, 0.0, 720.0, 1280.0), Color(0.0, 0.0, 0.0, 0.10), false, 1.0)



func _build_interface() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

	_back_button = _make_icon_button("back", "", Callable(self, "_return_to_world"))
	_back_button.position = Vector2(22.0, 25.0)
	_back_button.size = Vector2(52.0, 52.0)
	_back_button.z_index = 20
	_back_button.tooltip_text = "Return to the greenhouse"
	add_child(_back_button)

	_menu_button = _make_icon_button("menu", "", Callable(self, "_open_menu"))
	_menu_button.position = Vector2(646.0, 25.0)
	_menu_button.size = Vector2(52.0, 52.0)
	_menu_button.z_index = 20
	_menu_button.tooltip_text = "Experiment menu"
	add_child(_menu_button)

	_chapter_label = _make_label(
		"THE OVERGROWN GREENHOUSE",
		Vector2(88.0, 33.0),
		Vector2(544.0, 22.0),
		11,
		Color("#9db3a8")
	)
	_chapter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chapter_label.add_theme_color_override("font_color", Color("#9db3a8"))
	_chapter_label.z_index = 20
	add_child(_chapter_label)

	_experiment_title = _make_label(
		"",
		Vector2(42.0, 82.0),
		Vector2(636.0, 46.0),
		30,
		Color("#e8e7d8")
	)
	_experiment_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_experiment_title.z_index = 20
	add_child(_experiment_title)

	level_label = _make_label(
		"",
		Vector2(70.0, 130.0),
		Vector2(580.0, 20.0),
		10,
		Color("#b4bda9")
	)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_label.z_index = 20
	add_child(level_label)

	_objective_button = Button.new()
	_objective_button.position = Vector2(44.0, 172.0)
	_objective_button.size = Vector2(632.0, 46.0)
	_objective_button.focus_mode = Control.FOCUS_NONE
	_objective_button.text = ""
	_objective_button.add_theme_font_size_override("font_size", 15)
	_objective_button.add_theme_color_override("font_color", Color("#d5dfd5"))
	_objective_button.add_theme_color_override("font_hover_color", Color("#f0ead9"))
	_objective_button.add_theme_stylebox_override("normal", _flat_style(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 18, 0))
	_objective_button.add_theme_stylebox_override("hover", _flat_style(Color(0.10, 0.19, 0.18, 0.38), Color(0.0, 0.0, 0.0, 0.0), 18, 0))
	_objective_button.add_theme_stylebox_override("pressed", _flat_style(Color(0.15, 0.22, 0.19, 0.50), Color(0.0, 0.0, 0.0, 0.0), 18, 0))
	_objective_button.pressed.connect(Callable(self, "_open_objective_details"))
	_objective_button.z_index = 20
	add_child(_objective_button)

	status_label = _make_label(
		"",
		Vector2(62.0, 226.0),
		Vector2(596.0, 34.0),
		13,
		Color("#c6d8cc")
	)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.modulate = Color(1.0, 1.0, 1.0, 0.0)
	status_label.z_index = 20
	add_child(status_label)

	_slot_surface = SlotMarkerSurfaceScript.new() as Control
	_slot_surface.name = "MinimalSlotMarkers"
	_slot_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_slot_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot_surface.z_index = 1
	add_child(_slot_surface)

	undo_button = _make_icon_button("undo", "Undo", Callable(self, "_undo_move"))
	undo_button.z_index = 24
	add_child(undo_button)

	pipette_button = _make_icon_button("pipette", "Pipette", Callable(self, "_toggle_pipette"))
	pipette_button.z_index = 24
	add_child(pipette_button)

	transmute_button = _make_icon_button("transmute", "Transmute", Callable(self, "_transmute_selected"))
	transmute_button.z_index = 24
	add_child(transmute_button)

	next_level_action_button = _make_icon_button("continue", "Continue", Callable(self, "_continue_from_completion"))
	next_level_action_button.z_index = 24
	add_child(next_level_action_button)

	undo_button.visible = false
	pipette_button.visible = false
	transmute_button.visible = false
	next_level_action_button.visible = false
	undo_button.modulate.a = 0.0
	pipette_button.modulate.a = 0.0
	transmute_button.modulate.a = 0.0
	next_level_action_button.modulate.a = 0.0

	# The inherited sorting controller still owns puzzle state and action rules.
	# These non-rendered controls satisfy its shared HUD refresh contract.
	restart_button = Button.new()
	track_a_button = Button.new()
	track_b_button = Button.new()
	previous_button = Button.new()
	next_button = Button.new()
	description_label = Label.new()
	move_label = Label.new()
	objective_label = Label.new()

	_layout_action_buttons()

	var atmosphere: Control = AmbientAtmosphereScript.new()
	atmosphere.name = "CandlelightAndMotes"
	atmosphere.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	atmosphere.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atmosphere.z_index = 16
	add_child(atmosphere)

	_build_stream_layers()

	_bottle_completion_effects = BottleCompletionEffectsScript.new() as Control
	_bottle_completion_effects.name = "Control"
	_bottle_completion_effects.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bottle_completion_effects.z_index = 13
	add_child(_bottle_completion_effects)

	_sound_controller = ProceduralSoundControllerScript.new() as Node
	_sound_controller.name = "ProceduralSoundController"
	add_child(_sound_controller)

	# The board only needs frame processing during an active drag or pour stream.
	set_process(false)



func _make_label(
	label_text: String,
	position_value: Vector2,
	size_value: Vector2,
	font_size: int,
	font_color: Color,
	wrap: bool = false
) -> Label:
	var label := Label.new()
	label.text = label_text
	label.position = position_value
	label.size = size_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", font_color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label



func _make_button(button_text: String, position_value: Vector2, size_value: Vector2, callback: Callable) -> Button:
	var button := Button.new()
	button.text = button_text
	button.position = position_value
	button.size = size_value
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", Color("#f2e4ca"))
	button.add_theme_color_override("font_hover_color", Color("#fff3df"))
	button.add_theme_color_override("font_pressed_color", Color("#f9d18e"))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#293a34")
	normal.border_color = Color("#8c704b")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(9)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#3a4d43")
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#4a3b29")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.pressed.connect(callback)
	return button



func _current_levels() -> Array:
	return TRACK_A_LEVELS if current_track == "A" else TRACK_B_LEVELS



func _load_base_level() -> void:
	_clear_level_nodes()
	level_data = _current_levels()[current_level]
	bottle_contents = _copy_layout(level_data["contents"])
	move_history.clear()
	selected_vial = -1
	tool_selected_vial = -1
	is_dragging = false
	is_animating = false
	round_complete = false
	precision_armed = false
	precision_used = false
	seal_unlocked = false
	transmute_used = false
	recipe_progress = 0
	move_count = 0
	locked_label = null

	_build_vial_layout()
	_refresh_hud()
	_set_status("Drag a vial onto another vial. A target must be empty or show the same top essence.")


func _load_level() -> void:
	_drag_hover_index = -1
	_drag_pointer_velocity = Vector2.ZERO
	_drag_follow_velocity = Vector2.ZERO
	_pour_stream_active = false
	_pour_source = -1
	_pour_target = -1
	_load_base_level()
	if is_instance_valid(_slot_surface):
		_slot_surface.call("set_completion_state", round_complete, bottle_nodes, PALETTE)
	if is_instance_valid(_bottle_completion_effects):
		_bottle_completion_effects.call("configure", bottle_nodes, PALETTE)



func _clear_level_nodes() -> void:
	for vial in bottle_nodes:
		if is_instance_valid(vial):
			remove_child(vial)
			vial.queue_free()
	bottle_nodes.clear()
	slot_positions.clear()
	for child in get_children():
		if child.is_in_group("direction_level_overlay"):
			remove_child(child)
			child.queue_free()



func _copy_layout(layout: Array) -> Array:
	var copied: Array = []
	for tube in layout:
		copied.append(tube.duplicate())
	return copied



func _build_vial_layout() -> void:
	var count: int = bottle_contents.size()
	var markers: Array = []

	match _selected_layout:
		"arc":
			if count <= 6:
				var scale_value: float = 1.0 if count == 4 else (0.75 if count == 5 else 0.66)
				_place_vial_row(0, count, scale_value, 856.0, markers, 0.0, 48.0)
			else:
				_place_vial_row(0, 4, 0.80, 600.0, markers, 0.0, 22.0)
				_place_vial_row(4, 4, 0.80, 910.0, markers, 0.0, 22.0)
		"rows":
			_place_two_rows(count, markers, false)
		_:
			if count <= 6:
				var scale_value: float = 1.0 if count == 4 else (0.75 if count == 5 else 0.66)
				_place_vial_row(0, count, scale_value, 856.0, markers)
			else:
				_place_vial_row(0, 4, 0.80, 600.0, markers)
				_place_vial_row(4, 4, 0.80, 910.0, markers)

	_slot_surface.call("configure", markers)



func _gui_input(event: InputEvent) -> void:
	if is_animating or round_complete:
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			_begin_drag(event.position)
		else:
			_finish_drag(event.position)
		accept_event()
	elif event is InputEventScreenDrag:
		_update_drag(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_drag(event.position)
		else:
			_finish_drag(event.position)
		accept_event()
	elif event is InputEventMouseMotion and selected_vial >= 0 and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_update_drag(event.position)
		accept_event()


# The inherited global input handler is intentionally bypassed. The proven
# main interaction scene handles the complete pointer lifecycle in _gui_input.
# F8 runs a one-shot, non-visual gravity/contact sweep for every populated vial.

func _input(_event: InputEvent) -> void:
	pass



func _get_vial_at(pointer: Vector2) -> int:
	for index in range(bottle_nodes.size() - 1, -1, -1):
		var vial: Control = bottle_nodes[index]
		if Rect2(slot_positions[index], vial.size).has_point(pointer):
			return index
	return -1



func _begin_drag(pointer: Vector2) -> void:
	if selected_vial >= 0 or is_animating or round_complete:
		return

	for index in range(bottle_nodes.size()):
		var vial: Control = bottle_nodes[index]
		if not Rect2(vial.position, vial.size).has_point(pointer):
			continue

		if bottle_contents[index].is_empty():
			_set_status("That vial is empty. Choose one containing an essence.")
			return
		if current_track == "A" and level_data.get("special", "") == "recipe" and index == int(level_data["recipe_target"]):
			_set_status("The formula flask is the receiver. Choose an ingredient vial.")
			return

		if tool_selected_vial >= 0 and tool_selected_vial < bottle_nodes.size():
			bottle_nodes[tool_selected_vial].call("set_feedback", false, false, false)

		tool_selected_vial = -1
		selected_vial = index
		is_dragging = true
		set_process(true)
		drag_origin = slot_positions[index]
		grab_offset = pointer - vial.position
		_drag_pointer = pointer
		_last_drag_pointer = pointer
		_drag_start_pointer = pointer
		_drag_pointer_velocity = Vector2.ZERO
		_drag_follow_velocity = Vector2.ZERO
		_drag_target_position = vial.position
		_drag_hover_index = -1
		_drag_swing_time = 0.0
		_last_audio_tilt = 0.0

		vial.z_index = 50
		vial.call("set_feedback", true, false, true)
		vial.call("set_drag_motion", false)
		# Begin upright; horizontal movement will build the tilt gradually.
		vial.call("set_pose", Vector2(18.0, 0.0))
		vial.call("set_draw_scale", 1.035)
		if is_instance_valid(_sound_controller):
			_sound_controller.call("play_pickup")

		_set_status("Vial lifted. Guide its open mouth to a receiving vessel.")
		return



func _update_drag(pointer: Vector2) -> void:
	if selected_vial < 0 or not is_dragging or is_animating:
		return

	_drag_pointer_velocity = (pointer - _last_drag_pointer) * 60.0
	var pointer_delta: Vector2 = pointer - _last_drag_pointer
	_last_drag_pointer = pointer
	_drag_pointer = pointer

	var source: Control = bottle_nodes[selected_vial]
	source.call("set_drag_motion", pointer_delta.length() > 0.65)

	# Tilt follows horizontal pointer travel continuously, avoiding a sudden
	# left/right flip when the pointer crosses the vial's original centre.
	var tilt_angle: float = _get_drag_tilt_angle(pointer.x)
	source.call("set_pose", Vector2(18.0, tilt_angle))

	var pose: Vector2 = source.call("get_pose")
	_drag_target_position = pointer - source.call("get_drag_anchor_local", grab_offset, pose)
	_refresh_drag_target()



func _finish_drag(pointer: Vector2) -> void:
	if selected_vial < 0 or not is_dragging:
		return

	_update_drag(pointer)
	var source_index: int = selected_vial
	var source: Control = bottle_nodes[source_index]
	var pose: Vector2 = source.call("get_pose")
	source.position = pointer - source.call("get_drag_anchor_local", grab_offset, pose)
	_drag_follow_velocity = Vector2.ZERO

	var source_mouth: Vector2 = source.position + source.call("get_mouth_local_for_pose", pose)
	var target_index := _find_target_for_mouth(source_index, source_mouth)
	if target_index >= 0 and _can_pour(source_index, target_index):
		_perform_pour(source_index, target_index)
		return

	if Rect2(drag_origin, source.size).has_point(pointer):
		tool_selected_vial = source_index
		_return_dragged_vial(
			source_index,
			"Vial selected. Use the available alchemy tool.",
			true
		)
	else:
		tool_selected_vial = -1
		_return_dragged_vial(
			source_index,
			"No receiving opening aligned. Try guiding the vial mouth to a target.",
			false
		)



func _get_transfer_details(source_index: int, target_index: int) -> Dictionary:
	if source_index == target_index:
		return {}
	var source: Array = bottle_contents[source_index]
	var target: Array = bottle_contents[target_index]
	if source.is_empty() or target.size() >= CAPACITY:
		return {}

	if current_track == "A" and level_data.get("special", "") == "seal":
		if target_index == int(level_data.get("locked_vial", -1)) and not seal_unlocked:
			return {}

	var essence := String(source.back())
	var special := String(level_data.get("special", ""))

	if special == "recipe" and target_index == int(level_data["recipe_target"]):
		var recipe: Array = level_data["recipe"]
		if recipe_progress >= recipe.size() or essence != String(recipe[recipe_progress]):
			return {}
		return {"amount": 1, "pipette": false, "recipe": true}

	if not target.is_empty() and String(target.back()) != essence:
		return {}

	var run_length := 0
	for layer_index in range(source.size() - 1, -1, -1):
		if String(source[layer_index]) == essence:
			run_length += 1
		else:
			break
	var available_space := CAPACITY - target.size()
	var amount := mini(run_length, available_space)
	var use_pipette := false
	if (special == "pipette" or special == "master") and precision_armed and not precision_used and run_length > 1 and available_space > 1:
		amount = 1
		use_pipette = true
	return {"amount": amount, "pipette": use_pipette, "recipe": false}



func _can_pour(source_index: int, target_index: int) -> bool:
	return not _get_transfer_details(source_index, target_index).is_empty()



func _perform_pour(source_index: int, target_index: int) -> void:
	var details: Dictionary = _get_transfer_details(source_index, target_index)
	if details.is_empty():
		tool_selected_vial = -1
		_return_dragged_vial(source_index, "That vial cannot receive this essence.", false)
		return

	is_animating = true
	_save_history()
	is_dragging = false
	selected_vial = -1
	_drag_hover_index = -1

	_pour_source = source_index
	_pour_target = target_index
	_pour_amount = int(details["amount"])
	_pour_progress = 0.0
	_pour_source_preview = bottle_contents[source_index].duplicate()
	_pour_target_preview = bottle_contents[target_index].duplicate()

	if _pour_amount <= 0:
		_pour_source = -1
		_pour_target = -1
		_return_dragged_vial(source_index, "No transferable essence was found.", false)
		return

	var essence: String = String(_pour_source_preview.back())
	_pour_color = PALETTE.get(essence, Color.WHITE)
	for _layer_index in range(_pour_amount):
		_pour_target_preview.append(essence)

	_pour_source_start = float(_pour_source_preview.size())
	_pour_target_start = float(bottle_contents[target_index].size())

	var source: Control = bottle_nodes[source_index]
	var target: Control = bottle_nodes[target_index]
	var direction: float = signf(target.position.x + target.size.x * 0.5 - drag_origin.x - source.size.x * 0.5)
	if is_zero_approx(direction):
		direction = 1.0

	var initial_pour_angle: float = _get_pour_angle_degrees_for_level(_pour_source_start)
	var pour_pose := Vector2(
		POUR_POSE_LIFT,
		deg_to_rad(initial_pour_angle) * direction
	)
	var target_mouth: Vector2 = target.call("get_mouth_position_in_parent")
	# Keep the two rims visibly separated: the source mouth sits slightly
	# above and to the outside of the receiver instead of directly overlapping it.
	var desired_source_mouth: Vector2 = target_mouth + Vector2(-direction * 14.0, -24.0)
	_pour_source_mouth_anchor = desired_source_mouth
	_pour_direction = direction
	var staging_position: Vector2 = desired_source_mouth - source.call("get_mouth_local_for_pose", pour_pose, POUR_DRAW_SCALE)
	var target_original_z: int = target.z_index
	# Keep the receiver above the moving stream while the source pours.
	target.z_index = 7
	target.call("set_front_mouth_lip_active", true)

	source.call("set_drag_motion", false)
	source.call("set_feedback", false, false, false)
	target.call("set_preview", _pour_target_preview, _pour_target_start)
	source.call("set_preview", _pour_source_preview, _pour_source_start)
	target.call("set_feedback", false, true, false)

	_set_status("Aligning the glass spouts...")
	var approach := create_tween().set_parallel(true)
	approach.tween_property(source, "position", staging_position, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	approach.tween_method(Callable(source, "set_pose"), source.call("get_pose"), pour_pose, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	approach.tween_method(Callable(source, "set_draw_scale"), source.call("get_draw_scale"), POUR_DRAW_SCALE, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if source.has_method("get_pouring_visual_weight") and source.has_method("set_pouring_visual_weight"):
		approach.tween_method(
			Callable(source, "set_pouring_visual_weight"),
			float(source.call("get_pouring_visual_weight")),
			1.0,
			0.24
		).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await approach.finished

	var settled_pose: Vector2 = source.call("get_pose")
	var settled_scale: float = float(source.call("get_draw_scale"))
	var settled_mouth_local: Vector2 = source.call(
		"get_mouth_local_for_pose",
		settled_pose,
		settled_scale
	)
	_pour_source_mouth_anchor = source.position + settled_mouth_local

	source.call("trigger_slosh", 0.24)
	if is_instance_valid(_sound_controller):
		_sound_controller.call("play_tilt_transition", 0.52)
	_set_status("Pouring %s essence..." % essence.capitalize())

	# Hide the receiver's far-base refraction while moving liquid is visible.
	target.call("set_pour_refraction_visible", false)
	_pour_stream_active = true
	set_process(true)
	if is_instance_valid(_sound_controller):
		_sound_controller.call("start_pour")
		_sound_controller.call("play_splash", 0.34)
	if target.has_method("set_pour_surface_active"):
		target.call("set_pour_surface_active", true, 0.82)
	# Fix the vertex colours for this pour; subsequent frames only move vertices.
	_stream_mesh = null
	_stream_shape.mesh = null
	_stream_vertices.resize(STREAM_POINT_COUNT * STREAM_RAIL_OFFSETS.size())
	_stream_colors.clear()
	_stream_indices.clear()
	_stream_shape.visible = true
	_stream_glint.visible = not DEBUG_BARE_POUR_STREAM
	_update_stream()
	for drop in _stream_drops:
		drop.visible = not DEBUG_BARE_POUR_STREAM
	_splash_ring.visible = not DEBUG_BARE_POUR_STREAM

	var pour_tween := create_tween()
	pour_tween.tween_method(Callable(self, "_set_pour_progress"), 0.0, 1.0, 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await pour_tween.finished

	if is_instance_valid(_sound_controller):
		_sound_controller.call("stop_pour")
		_sound_controller.call(
			"play_splash",
			clampf(0.52 + float(_pour_amount - 1) * 0.12, 0.52, 0.88)
		)
	_pour_stream_active = false
	if target.has_method("set_pour_surface_active"):
		target.call("set_pour_surface_active", false)
	# Restore the optical reflection after the incoming stream has stopped.
	target.call("set_pour_refraction_visible", true)
	target.call("set_front_mouth_lip_active", false)
	target.z_index = target_original_z
	_stream_shape.visible = false
	_stream_glint.visible = false
	for drop in _stream_drops:
		drop.visible = false
	_splash_ring.visible = false

	# The receiver is filled at the end of the stream. Start its celebration
	# here; the source's return tween is only visual cleanup.
	var target_was_fully_sorted: bool = _is_fully_sorted_bottle(bottle_contents[target_index])
	var next_source: Array = bottle_contents[source_index].duplicate()
	var next_target: Array = bottle_contents[target_index].duplicate()
	for _layer_index in range(_pour_amount):
		next_source.pop_back()
		next_target.append(essence)
	bottle_contents[source_index] = next_source
	bottle_contents[target_index] = next_target
	target.call("set_contents", next_target)
	target.call("trigger_slosh", 0.22)
	if not target_was_fully_sorted and _is_fully_sorted_bottle(next_target):
		if is_instance_valid(_bottle_completion_effects):
			_bottle_completion_effects.call("play_for_vial", target_index, essence)

	var final_source_level: float = maxf(POUR_LOW_LEVEL, _pour_source_start - float(_pour_amount))
	var final_pour_angle: float = _get_pour_angle_degrees_for_level(final_source_level)
	var final_pour_pose := Vector2(
		POUR_POSE_LIFT,
		deg_to_rad(final_pour_angle) * _pour_direction
	)
	var return_tween := create_tween().set_parallel(true)
	return_tween.tween_property(source, "position", slot_positions[source_index], 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	return_tween.tween_method(Callable(source, "set_pose"), final_pour_pose, Vector2.ZERO, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	return_tween.tween_method(Callable(source, "set_draw_scale"), POUR_DRAW_SCALE, 1.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if source.has_method("get_pouring_visual_weight") and source.has_method("set_pouring_visual_weight"):
		return_tween.tween_method(
			Callable(source, "set_pouring_visual_weight"),
			float(source.call("get_pouring_visual_weight")),
			0.0,
			0.25
		).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await return_tween.finished

	if is_instance_valid(_sound_controller):
		_sound_controller.call("play_release")
	source.call("set_contents", next_source)
	source.call("reset_motion")
	source.z_index = 2
	target.call("set_feedback", false, false, false)

	if bool(details["pipette"]):
		precision_used = true
		precision_armed = false
	if bool(details["recipe"]):
		recipe_progress += 1

	move_count += 1
	if current_track == "A" and level_data.get("special", "") == "seal" and not seal_unlocked:
		_check_seal_unlock()

	round_complete = _is_puzzle_solved()
	tool_selected_vial = -1
	_pour_source = -1
	_pour_target = -1
	_pour_progress = 0.0
	is_animating = false

	if round_complete:
		_set_status("The essences settle into balance. Experiment complete.")
	else:
		_set_status("Transfer complete. Watch the surface settle.")
	_refresh_hud()



func _check_seal_unlock() -> void:
	for tube in bottle_contents:
		if tube.size() >= 2 and String(tube[-1]) == String(tube[-2]):
			seal_unlocked = true
			if is_instance_valid(locked_label):
				locked_label.visible = false
			_set_status("The matching pair resonates. The rune seal breaks and the fourth vial is unlocked.")
			return



func _return_vial(index: int, message: String) -> void:
	is_animating = true
	var vial: Control = bottle_nodes[index]
	var current_pose: Vector2 = vial.call("get_pose")
	var tween := create_tween().set_parallel(true)
	tween.tween_property(vial, "position", slot_positions[index], 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_method(Callable(vial, "set_pose"), current_pose, Vector2.ZERO, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tween.finished
	vial.z_index = 2
	vial.call("set_feedback", false, false, false)
	vial.call("reset_motion")
	if tool_selected_vial == index:
		vial.call("set_feedback", true, false, false)
	selected_vial = -1
	is_animating = false
	_set_status(message)
	_refresh_hud()



func _save_history() -> void:
	move_history.append({
		"contents": _copy_layout(bottle_contents),
		"moves": move_count,
		"precision_armed": precision_armed,
		"precision_used": precision_used,
		"seal_unlocked": seal_unlocked,
		"transmute_used": transmute_used,
		"recipe_progress": recipe_progress
	})



func _undo_move() -> void:
	if is_animating or move_history.is_empty():
		return
	var snapshot: Dictionary = move_history.pop_back()
	bottle_contents = _copy_layout(snapshot["contents"])
	move_count = int(snapshot["moves"])
	precision_armed = bool(snapshot["precision_armed"])
	precision_used = bool(snapshot["precision_used"])
	seal_unlocked = bool(snapshot["seal_unlocked"])
	transmute_used = bool(snapshot["transmute_used"])
	recipe_progress = int(snapshot["recipe_progress"])
	for index in range(bottle_nodes.size()):
		var vial: Control = bottle_nodes[index]
		vial.position = slot_positions[index]
		vial.z_index = 2
		vial.call("reset_motion")
		vial.call("set_contents", bottle_contents[index])
	if is_instance_valid(locked_label):
		locked_label.visible = not seal_unlocked
	selected_vial = -1
	tool_selected_vial = -1
	round_complete = _is_puzzle_solved()
	_set_status("Last action undone.")
	_refresh_hud()



func _restart_level() -> void:
	if is_animating:
		return
	_load_level()



func _toggle_pipette() -> void:
	if is_animating or precision_used:
		return
	precision_armed = not precision_armed
	_set_status("Pipette armed. It will move exactly one layer from a matching top group." if precision_armed else "Pipette disarmed. Normal pours move the complete top group.")
	_refresh_hud()



func _transmute_selected() -> void:
	if is_animating or transmute_used:
		return
	if tool_selected_vial < 0:
		_set_status("Drag the retort vial onto itself to select it, then press TRANSMUTE.")
		return
	var tube: Array = bottle_contents[tool_selected_vial]
	for index in range(tube.size() - 1):
		if String(tube[index]) == "A" and String(tube[index + 1]) == "B":
			_save_history()
			tube[index] = "D"
			tube.remove_at(index + 1)
			bottle_contents[tool_selected_vial] = tube
			bottle_nodes[tool_selected_vial].call("set_contents", tube)
			bottle_nodes[tool_selected_vial].call("trigger_slosh", 0.24)
			transmute_used = true
			move_count += 1
			selected_vial = -1
			tool_selected_vial = -1
			round_complete = _is_puzzle_solved()
			_set_status("Tide and Ember combine into Dusk. Now separate all three essences.")
			_refresh_hud()
			return
	_set_status("The selected vial does not contain Tide directly beneath Ember. Select the retort vial.")



func _is_puzzle_solved() -> bool:
	var special := String(level_data.get("special", "classic"))
	if special == "recipe":
		if recipe_progress < level_data["recipe"].size():
			return false
		if not _pure_sort_except(int(level_data["recipe_target"]), level_data["remaining_expected"]):
			return false
		return true

	if not _pure_sort(level_data["expected"]):
		return false
	if bool(level_data.get("precision_required", false)) and not precision_used:
		return false
	if bool(level_data.get("transmute_required", false)) and not transmute_used:
		return false
	if special == "seal" and not seal_unlocked:
		return false
	return true



func _pure_sort(expected_essences: Array) -> bool:
	var found: Array = []
	for tube in bottle_contents:
		if tube.is_empty():
			continue
		var essence := String(tube[0])
		for layer in tube:
			if String(layer) != essence:
				return false
		if found.has(essence):
			return false
		found.append(essence)
	if found.size() != expected_essences.size():
		return false
	for essence in expected_essences:
		if not found.has(String(essence)):
			return false
	return true



func _pure_sort_except(excluded_vial: int, expected_essences: Array) -> bool:
	var found: Array = []
	for index in range(bottle_contents.size()):
		if index == excluded_vial:
			continue
		var tube: Array = bottle_contents[index]
		if tube.is_empty():
			continue
		var essence := String(tube[0])
		for layer in tube:
			if String(layer) != essence:
				return false
		if found.has(essence):
			return false
		found.append(essence)
	if found.size() != expected_essences.size():
		return false
	for essence in expected_essences:
		if not found.has(String(essence)):
			return false
	return true



func _copy_contents_for_counts() -> Dictionary:
	var counts := {}
	for tube in bottle_contents:
		for layer in tube:
			var essence := String(layer)
			counts[essence] = int(counts.get(essence, 0)) + 1
	return counts



func _refresh_base_hud() -> void:
	if not is_instance_valid(level_label):
		return
	var track_name := "FOUR-VIAL" if current_track == "A" else "EXPANDABLE"
	level_label.text = "%s  %02d / 10" % [track_name, current_level + 1]
	description_label.text = level_data.get("description", "")
	move_label.text = "MOVES  %02d" % move_count

	var special := String(level_data.get("special", "classic"))
	var objective := "Goal: consolidate every essence into one pure vial."
	if special == "seal":
		objective = "Goal: make a matching top pair to unlock the SEALED receiver, then purify all three essences."
	elif special == "recipe":
		var recipe_text := "TIDE  →  EMBER  →  MOON  →  TIDE"
		objective = "Recipe progress %d / 4: %s. Then consolidate the remaining essences." % [recipe_progress, recipe_text]
	elif special == "transmute":
		objective = "Select the retort vial and transmute the adjacent Tide + Ember pair into Dusk. Then sort."
	elif special == "master":
		objective = "Transmute Tide + Ember into Dusk, then use the pipette once before sorting."
	elif special == "pipette":
		objective = "Arm the one-use pipette and split a multi-layer top group. This action is required."
	objective_label.text = objective

	pipette_button.visible = special == "pipette" or special == "master"
	pipette_button.disabled = precision_used or is_animating
	pipette_button.text = "PIPETTE ARMED" if precision_armed else ("PIPETTE USED" if precision_used else "PIPETTE  1")
	transmute_button.visible = special == "transmute" or special == "master"
	transmute_button.disabled = transmute_used or is_animating
	transmute_button.text = "TRANSMUTED" if transmute_used else "TRANSMUTE"
	undo_button.disabled = move_history.is_empty() or is_animating
	restart_button.disabled = is_animating
	previous_button.disabled = current_level <= 0 or is_animating
	next_button.disabled = current_level >= 9 or is_animating
	next_level_action_button.disabled = current_level >= 9 or is_animating
	track_a_button.disabled = current_track == "A" or is_animating
	track_b_button.disabled = current_track == "B" or is_animating


func _refresh_dark_hud_content() -> void:
	if not is_instance_valid(level_label) or not is_instance_valid(_experiment_title):
		return

	if is_instance_valid(_slot_surface):
		_slot_surface.set_completion_state(round_complete, bottle_nodes, PALETTE)

	_selected_vial_count = bottle_contents.size()
	var level_number := current_level + 1
	_experiment_title.text = String(level_data.get("name", "Alchemy experiment"))
	if round_complete:
		level_label.text = "THE OVERGROWN GREENHOUSE  ·  EXPERIMENT COMPLETE"
		_objective_button.text = "The essences are balanced  ·  View experiment notes  ⌄"
	else:
		level_label.text = "CHAPTER I  ·  EXPERIMENT %02d / 10" % level_number
		_objective_button.text = _short_objective() + "   ⌄"

	description_label.visible = false
	move_label.visible = false
	objective_label.visible = false
	restart_button.visible = false

	var special := String(level_data.get("special", "classic"))
	var show_undo := not round_complete
	var show_pipette := not round_complete and (special == "pipette" or special == "master")
	var show_transmute := not round_complete and (special == "transmute" or special == "master")
	var show_continue := round_complete

	_transition_action_visibility(undo_button, show_undo, _undo_action_active)
	_transition_action_visibility(pipette_button, show_pipette, _pipette_action_active)
	_transition_action_visibility(transmute_button, show_transmute, _transmute_action_active)
	_transition_action_visibility(next_level_action_button, show_continue, _continue_action_active)

	_undo_action_active = show_undo
	_pipette_action_active = show_pipette
	_transmute_action_active = show_transmute
	_continue_action_active = show_continue

	undo_button.disabled = move_history.is_empty() or is_animating
	undo_button.configure("undo", "Undo")
	pipette_button.disabled = precision_used or is_animating
	pipette_button.configure("pipette", "Used" if precision_used else ("Armed" if precision_armed else "Pipette"))
	transmute_button.disabled = transmute_used or is_animating
	transmute_button.configure("transmute", "Done" if transmute_used else "Transmute")
	next_level_action_button.disabled = is_animating
	next_level_action_button.configure("continue", "Return" if current_level >= 9 else "Continue")

	_layout_action_buttons()


func _refresh_hud() -> void:
	_refresh_base_hud()
	_refresh_dark_hud_content()
	if is_instance_valid(_chapter_label):
		_chapter_label.text = "BOTTLE DESIGN  ·  GLASS REFLECTION STUDY"
	if is_instance_valid(level_label):
		if round_complete:
			level_label.text = "BOTTLE STUDY  ·  EXPERIMENT COMPLETE"
		else:
			level_label.text = "BOTTLE STUDY  ·  LEVEL %02d / 10" % (current_level + 1)


	if is_instance_valid(_chapter_label):
		_chapter_label.text = "PRECOMPUTED MESH  ·  SHADER SURFACE EXPERIMENT"
	if is_instance_valid(_experiment_title):
		_experiment_title.text = "CACHED LIQUID GEOMETRY  ·  ARRAYMESH"
	if is_instance_valid(level_label):
		if round_complete:
			level_label.text = "PRECOMPUTED MESH  ·  EXPERIMENT COMPLETE"
		else:
			level_label.text = "PRECOMPUTED MESH  ·  LEVEL %02d / 10" % (current_level + 1)


func _set_status(value: String) -> void:
	if not is_instance_valid(status_label):
		return
	status_label.text = value
	if _status_tween != null and _status_tween.is_running():
		_status_tween.kill()
	status_label.modulate.a = 0.0
	_status_tween = create_tween()
	_status_tween.tween_property(status_label, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_status_tween.tween_interval(2.6)
	_status_tween.tween_property(status_label, "modulate:a", 0.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)



func _select_track_a() -> void:
	if is_animating:
		return
	current_track = "A"
	current_level = 0
	_load_level()



func _select_track_b() -> void:
	if is_animating:
		return
	current_track = "B"
	current_level = 0
	_load_level()



func _previous_level() -> void:
	if is_animating or current_level <= 0:
		return
	current_level -= 1
	_load_level()



func _next_level() -> void:
	if is_animating or current_level >= 9:
		return
	current_level += 1
	_load_level()



func _return_to_world() -> void:
	if is_animating:
		return
	SceneTransition.transition_to(ATELIER_SCENE)


func _flat_style(background_color: Color, border_color: Color, radius: int, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background_color
	style.border_color = border_color
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(0.0)
	return style



func _make_icon_button(kind: String, caption_text: String, callback: Callable) -> Button:
	var button: Button = SoftIconButtonScript.new()
	button.call("configure", kind, caption_text)
	button.pressed.connect(callback)
	return button



func _place_two_rows(count: int, markers: Array, staggered: bool) -> void:
	var columns: int = int(ceil(float(count) * 0.5))
	var upper_count: int = columns
	var lower_count: int = count - upper_count
	var scale_value: float
	match count:
		4:
			scale_value = 0.80
		6:
			scale_value = 0.78
		_:
			scale_value = 0.72

	_place_vial_row(0, upper_count, scale_value, 610.0, markers, 20.0 if staggered else 0.0)
	if lower_count > 0:
		_place_vial_row(upper_count, lower_count, scale_value, 910.0, markers, -20.0 if staggered else 0.0)



func _place_vial_row(
	start_index: int,
	row_count: int,
	scale_value: float,
	base_y: float,
	markers: Array,
	horizontal_shift: float = 0.0,
	arc_strength: float = 0.0
) -> void:
	var size_value: Vector2 = TEST_VIAL_SOURCE_SIZE * scale_value
	var gap: float = (720.0 - float(row_count) * size_value.x) / float(row_count + 1)

	for column in range(row_count):
		var x_position: float = gap + float(column) * (size_value.x + gap) + horizontal_shift
		var normalized_x: float = (x_position + size_value.x * 0.5 - 360.0) / 330.0
		var foot_y: float = base_y - pow(absf(normalized_x), 1.45) * arc_strength
		var position_value := Vector2(
			x_position,
			foot_y - _vial_base_offset(size_value)
		)
		var vial_index: int = start_index + column
		_add_minimal_vial(vial_index, position_value, size_value, markers)



func _add_minimal_vial(
	index: int,
	position_value: Vector2,
	size_value: Vector2,
	markers: Array
) -> void:
	var vial: Control = PrecomputedLiquidVialScript.new()
	vial.name = "PrecomputedLiquidVial%02d" % (index + 1)
	vial.position = position_value
	vial.size = size_value
	vial.z_index = 2
	vial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vial_contents: Array = bottle_contents[index]
	vial.call("set_sound_controller", _sound_controller)
	vial.call(
		"setup",
		index,
		"",
		index % 4,
		PALETTE,
		vial_contents
	)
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



func _vial_base_offset(size_value: Vector2) -> float:
	return size_value.y * 0.953



func _short_objective() -> String:
	var special := String(level_data.get("special", "classic"))
	match special:
		"seal":
			return "Break the seal, then purify each essence"
		"recipe":
			return "Complete the formula in the receiving vial"
		"transmute":
			return "Combine Tide + Ember, then sort the essences"
		"master":
			return "Transmute, use the pipette, then sort"
		"pipette":
			return "Use the precision pipette, then sort"
		_:
			return "Separate each essence into its own vessel"



func _layout_action_buttons() -> void:
	if not is_instance_valid(undo_button):
		return

	if _continue_action_active:
		_animate_action_position(next_level_action_button, Vector2(236.0, 1128.0), Vector2(248.0, 78.0))
		return

	var actions: Array = []
	if _undo_action_active:
		actions.append(undo_button)
	if _pipette_action_active:
		actions.append(pipette_button)
	if _transmute_action_active:
		actions.append(transmute_button)

	var button_width := 88.0
	var button_height := 78.0
	var separation := 22.0
	var total_width := float(actions.size()) * button_width + float(maxi(0, actions.size() - 1)) * separation
	var start_x := (720.0 - total_width) * 0.5

	for index in range(actions.size()):
		var action: Button = actions[index]
		var target := Vector2(start_x + float(index) * (button_width + separation), 1128.0)
		_animate_action_position(action, target, Vector2(button_width, button_height))



func _transition_action_visibility(button: Button, should_show: bool, was_showing: bool) -> void:
	if should_show:
		button.visible = true
		if not was_showing:
			button.modulate.a = 0.0
			button.position.y = 1146.0
			var reveal := create_tween().set_parallel(true)
			reveal.tween_property(button, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			reveal.tween_property(button, "position:y", 1128.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			button.modulate.a = 1.0
	elif was_showing:
		button.visible = true
		var conceal := create_tween().set_parallel(true)
		conceal.tween_property(button, "modulate:a", 0.0, 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		conceal.tween_property(button, "position:y", 1144.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		conceal.chain().tween_callback(Callable(button, "hide"))
	else:
		button.visible = false
		button.modulate.a = 0.0



func _animate_action_position(button: Button, target: Vector2, target_size: Vector2) -> void:
	button.size = target_size
	if button.visible and button.modulate.a <= 0.95:
		# Keep the reveal tween's vertical travel while placing the control in
		# the correct horizontal group immediately.
		button.position.x = target.x
		return
	if button.visible and button.position.distance_to(target) > 1.0:
		var tween := create_tween()
		tween.tween_property(button, "position", target, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		button.position = target



func _process(delta: float) -> void:
	if selected_vial >= 0 and is_dragging and not is_animating:
		var source: Control = bottle_nodes[selected_vial]
		_drag_swing_time += delta
		var tilt_angle: float = _get_drag_tilt_angle(_drag_pointer.x)
		var inertial_tilt: float = clampf(_drag_pointer_velocity.x / 2400.0, -0.035, 0.035)
		inertial_tilt += sin(_drag_swing_time * 3.6) * 0.006
		var gentle_bob: float = sin(_drag_swing_time * 2.1) * 0.6
		source.call("set_pose", Vector2(18.0 + gentle_bob, tilt_angle + inertial_tilt))
		source.call("set_drag_motion", _drag_pointer_velocity.length() > 20.0)

		var pose: Vector2 = source.call("get_pose")
		var tilt_speed: float = absf(pose.y - _last_audio_tilt) / maxf(delta, 0.0001)
		_last_audio_tilt = pose.y
		if is_instance_valid(_sound_controller):
			_sound_controller.call(
				"update_drag_motion",
				_drag_pointer_velocity.length(),
				tilt_speed
			)
		_drag_target_position = _drag_pointer - source.call("get_drag_anchor_local", grab_offset, pose)

		# Spring-follow the finger rather than pinning the vessel rigidly to it.
		var acceleration: Vector2 = (_drag_target_position - source.position) * 132.0 - _drag_follow_velocity * 22.5
		_drag_follow_velocity += acceleration * delta
		source.position += _drag_follow_velocity * delta
		_refresh_drag_target()

		_drag_pointer_velocity = _drag_pointer_velocity.move_toward(Vector2.ZERO, delta * 210.0)

	if _pour_stream_active:
		_update_stream()

	# Drag following and stream geometry are the only work owned by this loop.
	# Tweens and bottle animations continue independently while the board sleeps.
	if not _pour_stream_active and not (selected_vial >= 0 and is_dragging and not is_animating):
		set_process(false)



func _refresh_drag_target() -> void:
	if selected_vial < 0:
		return
	var source: Control = bottle_nodes[selected_vial]
	var source_mouth: Vector2 = _drag_target_position + source.call("get_mouth_local_for_pose", source.call("get_pose"))
	var target_index := _find_target_for_mouth(selected_vial, source_mouth)

	if target_index == _drag_hover_index:
		return
	if _drag_hover_index >= 0 and _drag_hover_index < bottle_nodes.size():
		bottle_nodes[_drag_hover_index].call("set_feedback", false, false, false)

	_drag_hover_index = target_index
	if target_index >= 0:
		bottle_nodes[target_index].call("set_feedback", false, true, false)
		_set_status("Openings aligned. Release to transfer the top essence.")
	else:
		_set_status("Guide the source opening onto an empty or matching vial.")



func _get_drag_tilt_angle(pointer_x: float) -> float:
	# Base the lean on movement since pickup, not pointer position relative to
	# the vial centre. A small dead-simple linear response keeps vertical drags
	# upright and makes left/right changes pass smoothly through zero.
	var horizontal_travel: float = pointer_x - _drag_start_pointer.x
	var normalized_travel: float = clampf(horizontal_travel / 110.0, -1.0, 1.0)
	return deg_to_rad(38.0) * normalized_travel



func _find_target_for_mouth(source_index: int, source_mouth: Vector2) -> int:
	var source: Control = bottle_nodes[source_index]
	var source_radius: Vector2 = source.call("get_mouth_hit_radius")

	var best_target: int = -1
	var best_distance: float = INF
	for index in range(bottle_nodes.size()):
		if index == source_index or not _can_pour(source_index, index):
			continue

		var target: Control = bottle_nodes[index]
		var target_mouth: Vector2 = target.call("get_mouth_position_in_parent")
		var target_radius: Vector2 = target.call("get_mouth_hit_radius")
		# Treat the mouths as two real openings: their hit regions should meet
		# when the rims approach, without requiring the bodies to overlap.
		var tolerance := Vector2(
			maxf(24.0, (source_radius.x + target_radius.x) * 0.84),
			maxf(22.0, (source_radius.y + target_radius.y) * 0.84)
		)
		var delta: Vector2 = source_mouth - target_mouth
		var normalized_distance: float = pow(delta.x / tolerance.x, 2.0) + pow(delta.y / tolerance.y, 2.0)
		if normalized_distance <= 1.0 and normalized_distance < best_distance:
			best_distance = normalized_distance
			best_target = index

	return best_target



func _return_dragged_vial(source_index: int, message: String, keep_tool_selection: bool) -> void:
	is_animating = true
	is_dragging = false
	selected_vial = -1

	var source: Control = bottle_nodes[source_index]
	if _drag_hover_index >= 0 and _drag_hover_index < bottle_nodes.size():
		bottle_nodes[_drag_hover_index].call("set_feedback", false, false, false)
	_drag_hover_index = -1
	source.call("set_drag_motion", false)

	var return_tween := create_tween().set_parallel(true)
	return_tween.tween_property(source, "position", slot_positions[source_index], 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return_tween.tween_method(Callable(source, "set_pose"), source.call("get_pose"), Vector2.ZERO, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return_tween.tween_method(Callable(source, "set_draw_scale"), source.call("get_draw_scale"), 1.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await return_tween.finished

	if is_instance_valid(_sound_controller):
		_sound_controller.call("play_release")
	source.z_index = 2
	source.call("reset_motion")
	source.call("set_feedback", keep_tool_selection, false, false)
	_drag_swing_time = 0.0
	is_animating = false
	_refresh_hud()
	_set_status(message)



func _get_pour_angle_degrees_for_level(liquid_level: float) -> float:
	# A fuller vial needs less rotation. As each colour layer is exposed,
	# the bottle progressively tips farther to bring that lower layer to the lip.
	var normalized_fill: float = clampf(
		(liquid_level - POUR_LOW_LEVEL) / (POUR_FULL_LEVEL - POUR_LOW_LEVEL),
		0.0,
		1.0
	)
	return lerpf(
		POUR_LOW_ANGLE_DEGREES,
		POUR_FULL_ANGLE_DEGREES,
		normalized_fill
	)



func _is_fully_sorted_bottle(contents: Array) -> bool:
	if contents.size() != CAPACITY:
		return false
	var essence: String = String(contents[0])
	for layer in contents:
		if String(layer) != essence:
			return false
	return true



func _set_pour_progress(progress: float) -> void:
	_pour_progress = clampf(progress, 0.0, 1.0)
	var source_level: float = lerpf(
		_pour_source_start,
		_pour_source_start - float(_pour_amount),
		_pour_progress
	)
	var target_level: float = lerpf(
		_pour_target_start,
		_pour_target_start + float(_pour_amount),
		_pour_progress
	)
	var source: Control = bottle_nodes[_pour_source]
	var target: Control = bottle_nodes[_pour_target]

	# The bottle angle follows the current fill level, so the newly exposed
	# lower colour gets a progressively steeper pour instead of reusing one pose.
	var angle_degrees: float = _get_pour_angle_degrees_for_level(
		maxf(POUR_LOW_LEVEL, source_level)
	)
	var source_pose := Vector2(
		POUR_POSE_LIFT,
		deg_to_rad(angle_degrees) * _pour_direction
	)
	source.call("set_pose", source_pose)

	# Keep the mouth aligned as the bottle rotates. A small sinusoidal dip
	# and recovery adds the hand-guided cocktail-pour movement.
	var current_pose: Vector2 = source.call("get_pose")
	var current_scale: float = float(source.call("get_draw_scale"))
	var mouth_local: Vector2 = source.call(
		"get_mouth_local_for_pose",
		current_pose,
		current_scale
	)
	var bottle_dip: float = sin(PI * _pour_progress) * POUR_BOTTLE_DIP_PIXELS
	source.position = _pour_source_mouth_anchor - mouth_local + Vector2(0.0, bottle_dip)

	source.call("set_preview", _pour_source_preview, source_level)
	target.call("set_preview", _pour_target_preview, target_level)
	_update_stream()




func _build_stream_layers() -> void:
	# One dynamic ArrayMesh carries the full stream cross-section. Its vertex
	# alpha falls toward both outer rails, replacing the separate glow polygon.
	_stream_shape = MeshInstance2D.new()
	_stream_shape.name = "PourStreamBody"
	_stream_shape.z_index = 9
	_stream_shape.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_stream_shape.visible = false
	add_child(_stream_shape)
	_stream_vertices.resize(STREAM_POINT_COUNT * STREAM_RAIL_OFFSETS.size())

	# A short rounded glint travels along the stream; there is no permanent
	# full-length white centre line.
	_stream_glint = Line2D.new()
	_stream_glint.width = 1.25
	_stream_glint.antialiased = true
	_stream_glint.joint_mode = Line2D.LINE_JOINT_ROUND
	_stream_glint.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_stream_glint.end_cap_mode = Line2D.LINE_CAP_ROUND
	_stream_glint.default_color = Color(1.0, 1.0, 1.0, 0.52)
	_stream_glint.z_index = 11
	_stream_glint.visible = false
	add_child(_stream_glint)

	# Keep the existing lightweight droplets and receiver ripple.
	for index in range(3):
		var drop := Polygon2D.new()
		drop.polygon = PackedVector2Array([
			Vector2(0.0, -4.5),
			Vector2(2.5, -0.5),
			Vector2(2.0, 3.0),
			Vector2(0.0, 4.2),
			Vector2(-2.0, 3.0),
			Vector2(-2.5, -0.5)
		])
		drop.antialiased = true
		drop.color = Color(1.0, 1.0, 1.0, 0.82)
		drop.z_index = 11
		drop.visible = false
		add_child(drop)
		_stream_drops.append(drop)

	_splash_ring = Line2D.new()
	_splash_ring.width = 1.8
	_splash_ring.antialiased = true
	_splash_ring.default_color = Color(1.0, 1.0, 1.0, 0.40)
	_splash_ring.z_index = 12
	_splash_ring.visible = false
	add_child(_splash_ring)



func _get_pour_stream_start(source: Control) -> Vector2:
	if source.has_method("get_pour_outlet_position_in_parent"):
		return source.call("get_pour_outlet_position_in_parent")
	var pose: Vector2 = source.call("get_pose")
	var outlet_direction: Vector2 = Vector2.UP.rotated(pose.y).normalized()
	return source.call("get_mouth_position_in_parent", pose) + outlet_direction * 1.6



func _get_stream_half_width(t: float) -> float:
	var fullness: float = pow(maxf(0.0, sin(PI * t)), 0.70)
	var source_taper: float = lerpf(0.88, 1.0, smoothstep(0.0, 0.16, t))
	var receiver_taper: float = lerpf(0.82, 1.0, 1.0 - smoothstep(0.84, 1.0, t))
	var gentle_flow: float = 1.0 + 0.012 * sin(t * TAU * 1.25 + _pour_progress * PI)
	return (2.8 + 3.6 * fullness) * source_taper * receiver_taper * gentle_flow



func _create_stream_mesh() -> void:
	_stream_colors.clear()
	_stream_indices.clear()

	# Build a crisp, fully opaque silhouette. Subtle HSV value shifts create
	# darker liquid edges and a brighter central body without a blur halo.
	var rail_count: int = STREAM_RAIL_OFFSETS.size()
	for point_index in range(STREAM_POINT_COUNT):
		var stream_t: float = float(point_index) / float(STREAM_POINT_COUNT - 1)
		var longitudinal_tone: float = 0.022 * sin(PI * stream_t) - 0.012 * stream_t
		for rail_index in range(rail_count):
			var rail_saturation: float = clampf(
				_pour_color.s * float(STREAM_RAIL_SATURATION_SCALES[rail_index]),
				0.0,
				1.0
			)
			var rail_value: float = clampf(
				_pour_color.v
				+ float(STREAM_RAIL_VALUE_OFFSETS[rail_index])
				+ longitudinal_tone,
				0.0,
				1.0
			)
			_stream_colors.append(Color.from_hsv(
				_pour_color.h,
				rail_saturation,
				rail_value,
				float(STREAM_RAIL_ALPHA[rail_index])
			))

	for segment_index in range(STREAM_POINT_COUNT - 1):
		for rail_index in range(rail_count - 1):
			var a: int = segment_index * rail_count + rail_index
			var b: int = (segment_index + 1) * rail_count + rail_index
			var c: int = (segment_index + 1) * rail_count + rail_index + 1
			var d: int = segment_index * rail_count + rail_index + 1
			_stream_indices.append(a)
			_stream_indices.append(b)
			_stream_indices.append(c)
			_stream_indices.append(a)
			_stream_indices.append(c)
			_stream_indices.append(d)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _stream_vertices
	arrays[Mesh.ARRAY_COLOR] = _stream_colors
	arrays[Mesh.ARRAY_INDEX] = _stream_indices

	_stream_mesh = ArrayMesh.new()
	_stream_mesh.add_surface_from_arrays(
		Mesh.PRIMITIVE_TRIANGLES,
		arrays,
		[],
		{},
		Mesh.ARRAY_FLAG_USE_2D_VERTICES | Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE
	)
	_stream_mesh.custom_aabb = AABB(
		Vector3(-16.0, -16.0, -1.0),
		Vector3(size.x + 32.0, size.y + 32.0, 2.0)
	)
	_stream_shape.mesh = _stream_mesh



func _update_stream_body_mesh(start: Vector2, finish: Vector2) -> void:
	var rail_count: int = STREAM_RAIL_OFFSETS.size()
	var normal := Vector2.RIGHT
	for sample_index in range(STREAM_POINT_COUNT):
		var t: float = float(sample_index) / float(STREAM_POINT_COUNT - 1)
		var centre := Vector2(start.x, lerpf(start.y, finish.y, t))
		var half_width: float = _get_stream_half_width(t)
		for rail_index in range(rail_count):
			var vertex_index: int = sample_index * rail_count + rail_index
			_stream_vertices[vertex_index] = (
				centre
				+ normal * (half_width * float(STREAM_RAIL_OFFSETS[rail_index]))
			)

	if _stream_mesh == null:
		_create_stream_mesh()
	else:
		# Stable topology uploads positions in-place; colour and index buffers stay put.
		_stream_mesh.surface_update_vertex_region(
			0,
			0,
			_stream_vertices.to_byte_array()
		)



func _update_stream() -> void:
	if not _pour_stream_active or _pour_source < 0 or _pour_target < 0:
		return

	var source: Control = bottle_nodes[_pour_source]
	var target: Control = bottle_nodes[_pour_target]
	var start: Vector2 = _get_pour_stream_start(source)
	var surface_contact: Vector2 = target.call("get_liquid_surface_position_in_parent")

	# Gravity pulls the stream straight down. The source spout is already staged
	# over the receiver's opening, so keep its x coordinate fixed to avoid a curve.
	var impact_point := Vector2(start.x, surface_contact.y)
	var finish := Vector2(start.x, surface_contact.y + 2.2)
	if finish.y <= start.y + 1.0:
		return

	_update_stream_body_mesh(start, finish)
	if DEBUG_BARE_POUR_STREAM:
		return

	# A short rounded specular glint travels down the straight stream.
	var glint_progress: float = clampf(_pour_progress, 0.0, 1.0)
	var glint_start: float = lerpf(0.06, 0.78, glint_progress)
	var glint_end: float = minf(0.96, glint_start + 0.14)
	var glint_points := PackedVector2Array()
	const GLINT_SAMPLES := 9
	for index in range(GLINT_SAMPLES):
		var glint_t: float = lerpf(
			glint_start,
			glint_end,
			float(index) / float(GLINT_SAMPLES - 1)
		)
		glint_points.append(Vector2(start.x, lerpf(start.y, finish.y, glint_t)))
	_stream_glint.points = glint_points
	_stream_glint.default_color = Color(1.0, 1.0, 1.0, 0.42 * sin(PI * glint_progress))

	for index in range(_stream_drops.size()):
		var travel: float = clampf(_pour_progress * 1.5 - float(index) * 0.25, 0.0, 1.0)
		var drop_position := Vector2(start.x, lerpf(start.y, finish.y, travel))
		var drop: Polygon2D = _stream_drops[index]
		drop.position = drop_position
		drop.rotation = 0.0
		drop.scale = Vector2(
			0.75 + 0.25 * sin(PI * travel),
			0.90 + 0.4 * sin(PI * travel)
		)
		drop.color = Color(1.0, 1.0, 1.0, 0.42 * sin(PI * travel))

	var ring_radius: float = 4.5 + 13.0 * _pour_progress
	var ring_alpha: float = 0.16 * sin(PI * _pour_progress)
	var ring_points := PackedVector2Array()
	for index in range(25):
		var angle: float = TAU * float(index) / 24.0
		ring_points.append(
			impact_point + Vector2(cos(angle) * ring_radius, sin(angle) * ring_radius * 0.42)
		)
	_splash_ring.points = ring_points
	_splash_ring.default_color = Color(1.0, 1.0, 1.0, ring_alpha)



func _continue_from_completion() -> void:
	if is_animating or not round_complete:
		return
	if current_level >= 9:
		_return_to_world()
	else:
		_next_level()



func _open_menu() -> void:
	_show_sheet("menu")



func _open_objective_details() -> void:
	_show_sheet("details")



func _show_sheet(kind: String) -> void:
	if not is_instance_valid(_sheet_layer):
		_create_sheet_layer()
	_populate_sheet(kind)
	_sheet_panel.position.y = 1280.0
	_sheet_panel.modulate.a = 0.92
	_sheet_dimmer.color.a = 0.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_sheet_dimmer, "color:a", 0.58, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_sheet_panel, "position:y", 760.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_sheet_panel, "modulate:a", 1.0, 0.20)



func _create_sheet_layer() -> void:
	_sheet_layer = Control.new()
	_sheet_layer.name = "AdaptiveSheetLayer"
	_sheet_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_sheet_layer.z_index = 100
	add_child(_sheet_layer)

	_sheet_dimmer = ColorRect.new()
	_sheet_dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet_dimmer.color = Color(0.0, 0.0, 0.0, 0.0)
	_sheet_dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	_sheet_dimmer.gui_input.connect(_on_sheet_dimmer_input)
	_sheet_layer.add_child(_sheet_dimmer)

	_sheet_panel = Panel.new()
	_sheet_panel.position = Vector2(20.0, 1280.0)
	_sheet_panel.size = Vector2(680.0, 500.0)
	_sheet_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_sheet_panel.add_theme_stylebox_override(
		"panel",
		_flat_style(Color("#142326"), Color(0.60, 0.78, 0.68, 0.18), 28, 1)
	)
	_sheet_layer.add_child(_sheet_panel)

	var handle := Panel.new()
	handle.position = Vector2(304.0, 12.0)
	handle.size = Vector2(72.0, 4.0)
	handle.add_theme_stylebox_override(
		"panel",
		_flat_style(Color(0.74, 0.85, 0.77, 0.34), Color(0.0, 0.0, 0.0, 0.0), 4, 0)
	)
	handle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet_panel.add_child(handle)

	_sheet_title = _make_label("", Vector2(30.0, 28.0), Vector2(540.0, 38.0), 22, Color("#e7e8da"))
	_sheet_panel.add_child(_sheet_title)

	var close_button := Button.new()
	close_button.position = Vector2(612.0, 22.0)
	close_button.size = Vector2(42.0, 42.0)
	close_button.text = "×"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.add_theme_font_size_override("font_size", 26)
	close_button.add_theme_color_override("font_color", Color("#bdcbc1"))
	close_button.add_theme_stylebox_override("normal", _flat_style(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 20, 0))
	close_button.add_theme_stylebox_override("hover", _flat_style(Color(0.35, 0.48, 0.42, 0.30), Color(0.0, 0.0, 0.0, 0.0), 20, 0))
	close_button.pressed.connect(_close_sheet)
	_sheet_panel.add_child(close_button)

	_sheet_content = VBoxContainer.new()
	_sheet_content.position = Vector2(30.0, 82.0)
	_sheet_content.size = Vector2(620.0, 390.0)
	_sheet_content.add_theme_constant_override("separation", 12)
	_sheet_content.mouse_filter = Control.MOUSE_FILTER_PASS
	_sheet_panel.add_child(_sheet_content)



func _populate_sheet(kind: String) -> void:
	_sheet_kind = kind
	for child in _sheet_content.get_children():
		_sheet_content.remove_child(child)
		child.queue_free()

	match kind:
		"menu":
			_sheet_title.text = "Experiment menu"
			_add_sheet_copy("A little more room for the details. The sorting space stays clear while you play.")
			_add_sheet_button("Experiment notes", Callable(self, "_show_sheet").bind("details"))
			_add_sheet_button("Arrangement & vial count", Callable(self, "_show_sheet").bind("layout"))
			_add_sheet_button("Restart experiment", Callable(self, "_show_sheet").bind("restart"))
			_add_sheet_button("Return to greenhouse", Callable(self, "_return_to_world"))
		"details":
			_sheet_title.text = "Experiment notes"
			_add_sheet_heading("THE OBJECTIVE")
			_add_sheet_copy(_short_objective() + ".")
			_add_sheet_heading("FIELD NOTES")
			_add_sheet_copy(String(level_data.get("description", "No additional notes for this experiment.")))
			var stats := "MOVES  %02d     ·     VIALS  %02d     ·     EXPERIMENT  %02d / 10" % [move_count, bottle_contents.size(), current_level + 1]
			_add_sheet_copy(stats, 12, Color("#a8b8ae"))
			_add_sheet_button("Back to experiment menu", Callable(self, "_show_sheet").bind("menu"))
		"layout":
			_sheet_title.text = "Arrangement"
			_add_sheet_copy("These comparison controls are tucked away here so they never compete with the actual sorting.")
			_add_sheet_heading("VIAL ARRANGEMENT")
			var layout_row := HBoxContainer.new()
			layout_row.add_theme_constant_override("separation", 8)
			_sheet_content.add_child(layout_row)
			for layout_id in ["line", "arc", "rows"]:
				var layout_button := _make_choice_button(
					String(LAYOUT_LABELS[layout_id]),
					Callable(self, "_choose_layout").bind(layout_id),
					_selected_layout == layout_id
				)
				layout_row.add_child(layout_button)
				_layout_buttons[layout_id] = layout_button

			_add_sheet_heading("VIAL COUNT")
			var count_row := HBoxContainer.new()
			count_row.add_theme_constant_override("separation", 8)
			_sheet_content.add_child(count_row)
			for vial_count in [4, 6, 8]:
				var count_button := _make_choice_button(
					"%d vials" % vial_count,
					Callable(self, "_choose_vial_count").bind(vial_count),
					_selected_vial_count == vial_count
				)
				count_row.add_child(count_button)
				_count_buttons[vial_count] = count_button
			_add_sheet_copy("Changing either setting reloads the current sample puzzle.", 12, Color("#9eaea4"))
			_add_sheet_button("Back to experiment menu", Callable(self, "_show_sheet").bind("menu"))
		"restart":
			_sheet_title.text = "Start this experiment again?"
			_add_sheet_copy("Your current sorting progress will be cleared. The experiment will return to its original arrangement.")
			_add_sheet_button("Restart experiment", Callable(self, "_confirm_restart"), true)
			_add_sheet_button("Keep sorting", Callable(self, "_show_sheet").bind("menu"))



func _add_sheet_heading(value: String) -> void:
	var heading := Label.new()
	heading.text = value
	heading.add_theme_font_size_override("font_size", 10)
	heading.add_theme_color_override("font_color", Color("#9fb6a8"))
	heading.custom_minimum_size = Vector2(0.0, 18.0)
	_sheet_content.add_child(heading)



func _add_sheet_copy(value: String, font_size: int = 15, font_color: Color = Color("#d3ddd3")) -> void:
	var copy := Label.new()
	copy.text = value
	copy.add_theme_font_size_override("font_size", font_size)
	copy.add_theme_color_override("font_color", font_color)
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.custom_minimum_size = Vector2(0.0, 34.0 if font_size >= 14 else 22.0)
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet_content.add_child(copy)



func _add_sheet_button(value: String, callback: Callable, primary: bool = false) -> void:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size = Vector2(0.0, 54.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_color", Color("#e0e8de"))
	var base_color := Color(0.25, 0.39, 0.33, 0.78) if primary else Color(0.11, 0.20, 0.20, 0.74)
	button.add_theme_stylebox_override("normal", _flat_style(base_color, Color(0.62, 0.79, 0.68, 0.13), 17, 1))
	button.add_theme_stylebox_override("hover", _flat_style(base_color.lightened(0.16), Color(0.72, 0.88, 0.76, 0.25), 17, 1))
	button.add_theme_stylebox_override("pressed", _flat_style(base_color.lightened(0.24), Color(0.72, 0.88, 0.76, 0.30), 17, 1))
	button.pressed.connect(callback)
	_sheet_content.add_child(button)



func _make_choice_button(value: String, callback: Callable, selected: bool) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size = Vector2(0.0, 48.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_stretch_ratio = 1.0
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_color_override("font_color", Color("#e1e8df"))
	var fill := Color(0.27, 0.42, 0.35, 0.82) if selected else Color(0.09, 0.17, 0.17, 0.74)
	button.add_theme_stylebox_override("normal", _flat_style(fill, Color(0.62, 0.79, 0.68, 0.16), 14, 1))
	button.add_theme_stylebox_override("hover", _flat_style(fill.lightened(0.14), Color(0.72, 0.88, 0.76, 0.26), 14, 1))
	button.add_theme_stylebox_override("pressed", _flat_style(fill.lightened(0.22), Color(0.72, 0.88, 0.76, 0.30), 14, 1))
	button.pressed.connect(callback)
	return button



func _choose_layout(layout_id: String) -> void:
	_select_layout(layout_id)
	_populate_sheet("layout")



func _choose_vial_count(vial_count: int) -> void:
	_select_vial_count(vial_count)
	_populate_sheet("layout")



func _confirm_restart() -> void:
	_close_sheet()
	_restart_level()



func _on_sheet_dimmer_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_close_sheet()
	elif event is InputEventScreenTouch and event.pressed:
		_close_sheet()



func _close_sheet() -> void:
	if not is_instance_valid(_sheet_layer):
		return
	var layer := _sheet_layer
	var panel := _sheet_panel
	var dimmer := _sheet_dimmer
	_sheet_layer = null
	_sheet_panel = null
	_sheet_dimmer = null
	_sheet_content = null
	_sheet_title = null
	_sheet_kind = ""

	var tween := create_tween().set_parallel(true)
	tween.tween_property(panel, "position:y", 1280.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(dimmer, "color:a", 0.0, 0.20)
	tween.tween_property(panel, "modulate:a", 0.82, 0.18)
	tween.chain().tween_callback(Callable(layer, "queue_free"))



func _select_layout(layout_id: String) -> void:
	if layout_id == _selected_layout or is_animating:
		return
	_selected_layout = layout_id
	_load_level()
	_set_status(String(LAYOUT_NOTES[layout_id]) + " The sorting rules stay the same.")



func _select_vial_count(vial_count: int) -> void:
	if is_animating or not VIAL_LEVELS.has(vial_count):
		return
	_selected_vial_count = vial_count
	current_track = "B"
	current_level = int(VIAL_LEVELS[vial_count])
	_load_level()
	_set_status("Showing %d playable vials." % vial_count)
