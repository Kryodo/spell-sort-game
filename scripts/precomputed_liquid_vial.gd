extends Control

static var _bubble_sprite_cache: Dictionary = {}

const FrontMouthLipOverlayScript = preload("res://scripts/precomputed_vial_front_mouth_lip.gd")
const VialArtworkLayerScript = preload("res://scripts/precomputed_vial_artwork_layer.gd")
const BaseRefractionLayerScript = preload("res://scripts/precomputed_vial_base_refraction.gd")
const CompletionDustLayerScript = preload("res://scripts/precomputed_vial_completion_dust.gd")
const CompletionCorkLayerScript = preload("res://scripts/precomputed_vial_completion_cork.gd")

const CAPACITY := 4

const LIQUID_BOTTOM_RATIO := 1.0

const LIQUID_TOP_RATIO := 0.22

const LIQUID_BAND_STRIPS := 18

const LIQUID_SURFACE_COLUMNS := 64

const LIQUID_WALL_INSET_PIXELS := 4.5

# One predictable inward-normal clearance for both sampled side walls.
# 7.5 px preserves the previous 6 px polygon inset plus 1.5 px side inset
# through the straight body, without applying two separate adjustments.
const LIQUID_GLASS_CLEARANCE_PIXELS := 7.5

# Keep a narrow glass-foot strip between the liquid and the outer base;
# the original base reflection remains visible in this reserved area.
const LIQUID_FOOT_GLASS_INSET_PIXELS := 14.0

# Extend the bottom liquid boundary upward onto the straight body walls before
# it follows the actual lower-foot contour. This gives the U profile room to
# develop without squeezing its curved sections to meet the side-wall inset.
const LIQUID_FOOT_EARLY_CURVE_EXTENSION := 14.0

const LIQUID_FOOT_EXTENSION_SAMPLES := 12

# Preserve the original shallow depth of the exposed top meniscus.
const LIQUID_INNER_FLOOR_CURVE_DEPTH_RATIO := 0.85
const LIQUID_INTERNAL_BOUNDARY_CURVE_DEPTH_RATIO := 0.25

const LIQUID_BAND_OVERLAP_PIXELS := 1.2

const GLASS_OVERLAY_PATHS: Array[String] = [
	"res://assets/environments/SpellSort_Vial_01.svg",
	"res://assets/environments/SpellSort_Vial_02.svg",
	"res://assets/environments/SpellSort_Vial_03.svg",
	"res://assets/environments/SpellSort_Vial_04.svg"
]

var vial_index: int = 0

var display_name: String = ""

var procedural_variant: int = 0

var _contents: Array = []

var _visual_contents: Array = []

var _palette: Dictionary = {}

var _glass_overlay: Texture2D = null

var _liquid_level: float = 0.0

var _selected: bool = false

var _targeted: bool = false

var _dragging: bool = false

var _drag_motion: bool = false

var _drag_motion_release_timer: float = 0.0

var _surface_activity: float = 0.0

var _lift: float = 0.0

var _tilt: float = 0.0

var _draw_scale: float = 1.0

var _slosh: float = 0.0

var _slosh_velocity: float = 0.0

var _wave_time: float = 0.0

var _surface_wave_phase: float = 0.0

var _max_half_width: float = 0.44

var _pose_target := Vector2.ZERO

var _pose_velocity := Vector2.ZERO

var _scale_target: float = 1.0

var _scale_velocity: float = 0.0

const DEFAULT_VIAL_ART: Texture2D = preload("res://assets/environments/SpellSort_LabBottle_Glass.svg")

const DEBUG_NO_REFLECTION_VIAL_ART: Texture2D = preload(
	"res://assets/environments/SpellSort_LabBottle_Glass_Debug_NoReflections.svg"
)

const BASE_REFRACTION_ART: Texture2D = preload("res://assets/environments/SpellSort_LabBottle_BaseRefraction.svg")

# The 160x365 glass SVG path is the authoritative vessel silhouette.
# The left wall is stored as its authored cubic Bezier segments; the right
# wall is mirrored around the SVG centreline, and the floor has its own curve.
const BOTTLE_PROFILE_ART_WIDTH := 160.0

const BOTTLE_PROFILE_ART_HEIGHT := 365.0

const BOTTLE_PROFILE_CENTRE_X := 80.0

const BOTTLE_PROFILE_TOP_Y := 20.0

const BOTTLE_PROFILE_BOTTOM_Y := 344.0

const BOTTLE_LEFT_WALL_BEZIER_SEGMENTS := [
	[Vector2(59.0, 20.0), Vector2(59.0, 32.0), Vector2(58.0, 47.0), Vector2(58.0, 56.0)],
	[Vector2(58.0, 56.0), Vector2(58.0, 65.0), Vector2(55.0, 71.0), Vector2(48.0, 78.0)],
	[Vector2(48.0, 78.0), Vector2(39.0, 86.0), Vector2(25.0, 94.0), Vector2(25.0, 108.0)],
	[Vector2(25.0, 108.0), Vector2(25.0, 150.0), Vector2(25.0, 270.0), Vector2(25.0, 320.0)],
	[Vector2(25.0, 320.0), Vector2(27.0, 332.0), Vector2(40.0, 342.0), Vector2(56.0, 344.0)]
]

const BOTTLE_FLOOR_BEZIER_SEGMENT := [
	Vector2(56.0, 344.0),
	Vector2(68.0, 348.0),
	Vector2(92.0, 348.0),
	Vector2(104.0, 344.0)
]

const BOTTLE_RIGHT_LOWER_WALL_BEZIER_SEGMENT := [
	Vector2(104.0, 344.0),
	Vector2(120.0, 342.0),
	Vector2(133.0, 332.0),
	Vector2(135.0, 320.0)
]

const BOTTLE_BODY_TOP_RATIO := BOTTLE_PROFILE_TOP_Y / BOTTLE_PROFILE_ART_HEIGHT

const BOTTLE_BODY_HEIGHT_RATIO := (
	BOTTLE_PROFILE_BOTTOM_Y - BOTTLE_PROFILE_TOP_Y
) / BOTTLE_PROFILE_ART_HEIGHT

# Keep the animated meniscus separate from the static shaded liquid body.

const SURFACE_CAP_DEPTH := 22.0

const ALPHA_CUTOFF := 0.14

const SCAN_TOP_RATIO := 0.16

const SCAN_BOTTOM_RATIO := 0.90

const SCAN_LEFT_RATIO := 0.28

const SCAN_RIGHT_RATIO := 0.72

const CHAMBER_WIDTH_RATIO := 0.62

const PROFILE_SAMPLES := 160

const PROFILE_SMOOTH_RADIUS := 14

const REFLECTION_BRIDGE_RATIO := 0.035

const CENTRE_SEED_SEARCH_RATIO := 0.12

const LIQUID_SURFACE_SAMPLES := 48

const LIQUID_SIDE_SAMPLES := 32

const LIQUID_LAYER_REVEAL_MIN_AMOUNT := 0.04

const LIQUID_APPEARANCE_FADE_LEVEL := 0.12

const LIQUID_MIN_BAND_HEIGHT := 0.05

const LIQUID_BAND_FADE_HEIGHT := 1.5

const LIQUID_BOUNDARY_SAMPLES := 96

const LIQUID_CHAMBER_SIDE_SAMPLES := 112

const LIQUID_FLOOR_SAMPLES := 64

# Optional experimental outlet-boundary taper (reference only).
# It nudges internal colour interfaces toward the lower inner wall near the
# mouth while pouring. The current layer-aware bottle tilt already gives each
# colour access to the outlet, so this extra geometry deformation stays off.
# Keep its implementation and tuning constants for future pour concepts or
# A/B comparisons; set this to true to re-enable the taper.

const ENABLE_POUR_BOUNDARY_TAPER := false

const POUR_CHANNEL_SHOULDER_START := 0.56

const POUR_WALL_CLEARANCE_BASE := 0.85

const POUR_WALL_CLEARANCE_STEP := 0.75

const LIQUID_GRAVITY_SOLVE_STEPS := 12

const LIQUID_TILT_CACHE_EPSILON := 0.004

# The outlet point stays inside the foreground half of the mouth aperture.
# The stream is layered above the glass artwork and below the foreground lip.

const LIQUID_SURFACE_EXTENT_SAMPLES := 192

# The SVG is the sole source of glass highlights. This experiment draws no
# inherited glass-reflection strokes over the new artwork.

# Draw only the near/front arc of the mouth after the pour stream.
# The rest of the illustration remains on the vial's normal draw layer.

var vial_art: Texture2D = DEFAULT_VIAL_ART

var _debug_no_bottle_reflections: bool = false

var _window_profile := PackedVector3Array()

var _profile_points_cache: Array[Vector2] = []

var _window_top_ratio: float = 0.28

var _window_bottom_ratio: float = 0.76

var _mouth_y_ratio: float = 0.065

var _mouth_width_ratio: float = 0.15

var _front_mouth_lip_overlay: Control

var _artwork_transform: Control

var _artwork_layer: Control

var _base_refraction_layer: Control

var _pour_refraction_visible: bool = true

# Stable liquid body geometry is cached per vial and rebuilt only when its
# contents, fill preview, artwork profile or control size changes.

var _cached_liquid_bands: Array[Dictionary] = []

var _cached_liquid_rect := Rect2()

var _liquid_geometry_dirty: bool = true

var _cached_chamber_polygon := PackedVector2Array()

# Normalized samples of the complete lower bottle contour (both lower
# side transitions plus the central foot). Internal separators reuse it.
var _cached_full_foot_boundary_profile := PackedFloat32Array()

var _cached_full_foot_boundary_depth: float = 0.0

var _cached_pour_wall_profile := PackedVector2Array()

var _cached_liquid_bottom_y: float = 0.0

var _cached_liquid_floor_depth: float = 0.0

var _cached_liquid_surface_curve_depth: float = 0.0

var _cached_liquid_tilt: float = 999.0

var _pour_visual_weight: float = 0.0

var _liquid_level_is_draining: bool = false

const PRECOMPUTED_SURFACE_SHADER: Shader = preload(
	"res://shaders/test_tube_precomputed_surface.gdshader"
)

const REFERENCE_AREA_CURVE_SAMPLES := 48

const COMPLETION_AWAKEN_DURATION := 2.52

const IDLE_SURFACE_ACTIVITY := 0.18

const IDLE_STATE_EPSILON := 0.001

var _completion_awaken_active: bool = false

var _completion_awaken_elapsed: float = 0.0

var _completion_awaken_color: Color = Color.WHITE

var _completion_dust_back: Control

var _completion_dust_front: Control

var _completion_cork_layer: Control

var _liquid_mesh_layer: MeshInstance2D

var _active_liquid_mesh_layer: MeshInstance2D

var _liquid_mesh_material: ShaderMaterial

const POUR_SURFACE_RELEASE_DURATION := 0.56

var _pour_surface_active: bool = false

var _pour_surface_elapsed: float = 0.0

var _pour_surface_release: float = 0.0

var _pour_surface_strength: float = 0.0

var _precomputed_mesh_dirty: bool = true

var _precomputed_mesh_rect := Rect2()

var _precomputed_mesh_tilt: float = 999.0

var _static_mesh_signature: String = ""

var _mesh_vertices := PackedVector2Array()

var _mesh_colors := PackedColorArray()

var _mesh_uvs := PackedVector2Array()

var _mesh_indices := PackedInt32Array()

# Snapshot the active surface's static topology and attributes. When a later
# update changes only positions, reuse its existing ArrayMesh vertex buffer.

var _active_mesh_cached_colors := PackedColorArray()

var _active_mesh_cached_uvs := PackedVector2Array()

var _active_mesh_cached_indices := PackedInt32Array()

# Completed colour bands remain unchanged while only the top band drains.
# Cache them per small tilt bucket; the partial top band stays live.

var _geometry_cache_tilt_bucket: int = 2147483647

var _geometry_cache_rect := Rect2()

var _integer_boundary_offset_cache: Dictionary = {}

var _complete_band_geometry_cache: Dictionary = {}

var _active_surface_solver_samples: Array[Dictionary] = []

var _active_surface_solver_context: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_process(true)


	_build_inner_window_profile()
	_front_mouth_lip_overlay = FrontMouthLipOverlayScript.new() as Control
	_front_mouth_lip_overlay.name = "FrontMouthLipOverlay"
	add_child(_front_mouth_lip_overlay)
	_front_mouth_lip_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_front_mouth_lip_overlay.call("configure", self, vial_art)

	_artwork_transform = Control.new()
	_artwork_transform.name = "VialArtworkTransform"
	_artwork_transform.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_artwork_transform.size = size
	add_child(_artwork_transform)

	_artwork_layer = VialArtworkLayerScript.new() as Control
	_artwork_layer.name = "VialArtwork"
	_artwork_layer.size = size
	_artwork_transform.add_child(_artwork_layer)
	_artwork_layer.call("configure", self)


	if not resized.is_connected(_on_vial_resized):
		resized.connect(_on_vial_resized)
	_update_artwork_transform()
	_invalidate_liquid_geometry()



	_completion_dust_back = CompletionDustLayerScript.new() as Control
	_completion_dust_back.name = "CompletionDustBehindGlass"
	_completion_dust_back.call("configure", self, false)
	_artwork_transform.add_child(_completion_dust_back)
	_artwork_transform.move_child(_completion_dust_back, 0)

	_completion_dust_front = CompletionDustLayerScript.new() as Control
	_completion_dust_front.name = "CompletionDustInFrontOfGlass"
	_completion_dust_front.call("configure", self, true)
	_artwork_transform.add_child(_completion_dust_front)

	_completion_cork_layer = CompletionCorkLayerScript.new() as Control
	_completion_cork_layer.name = "AlchemicalCorkStopper"
	_completion_cork_layer.call("configure", self)
	_artwork_transform.add_child(_completion_cork_layer)
	_sync_completion_cork_state(false)

	_liquid_mesh_layer = MeshInstance2D.new()
	_liquid_mesh_layer.name = "PrecomputedLiquidMesh"
	_liquid_mesh_layer.z_index = 0
	_liquid_mesh_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	_liquid_mesh_material = ShaderMaterial.new()
	_liquid_mesh_material.shader = PRECOMPUTED_SURFACE_SHADER
	_liquid_mesh_layer.material = _liquid_mesh_material
	add_child(_liquid_mesh_layer)

	# The lower, completed colours occupy one persistent mesh. The live top
	# colour is submitted afterwards so its surface remains in front.
	move_child(_liquid_mesh_layer, 1)

	_active_liquid_mesh_layer = MeshInstance2D.new()
	_active_liquid_mesh_layer.name = "PrecomputedActiveLiquidMesh"
	_active_liquid_mesh_layer.z_index = 0
	_active_liquid_mesh_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_active_liquid_mesh_layer.material = _liquid_mesh_material
	add_child(_active_liquid_mesh_layer)
	move_child(_active_liquid_mesh_layer, 2)

	_update_liquid_mesh_transform()



func setup(index: int, label: String, variant: int, palette: Dictionary, contents: Array) -> void:
	_clear_precomputed_geometry_cache()
	_liquid_level_is_draining = false
	vial_index = index
	display_name = label
	procedural_variant = variant
	_glass_overlay = load(GLASS_OVERLAY_PATHS[clampi(variant, 0, GLASS_OVERLAY_PATHS.size() - 1)]) as Texture2D
	_palette = palette
	_contents = contents.duplicate()
	_visual_contents = contents.duplicate()
	_liquid_level = float(contents.size())
	queue_redraw()


	# Numbers are useful while debugging, but they are not part of the vessel's
	# fantasy identity or the player's sorting decision.


	_invalidate_liquid_geometry()
	_clear_precomputed_geometry_cache()
	_reset_pour_surface_state()
	_reset_completion_awakening()
	_sync_completion_cork_state(false)
	_wake_render_processing()



func get_contents() -> Array:
	return _contents.duplicate()



func set_contents(contents: Array) -> void:
	_clear_precomputed_geometry_cache()
	_liquid_level_is_draining = false
	_contents = contents.duplicate()
	_visual_contents = contents.duplicate()
	_liquid_level = float(contents.size())
	queue_redraw()


	_invalidate_liquid_geometry()
	if is_instance_valid(_base_refraction_layer):
		_base_refraction_layer.queue_redraw()
	_reset_pour_surface_state()
	_reset_completion_awakening()
	_sync_completion_cork_state(true)
	_wake_render_processing()

func set_preview(contents: Array, level: float) -> void:
	var next_level: float = clampf(level, 0.0, float(CAPACITY))
	if absf(next_level - _liquid_level) > 0.0001:
		_liquid_level_is_draining = next_level < _liquid_level
	_visual_contents = contents.duplicate()
	_liquid_level = clampf(level, 0.0, float(CAPACITY))
	if is_instance_valid(_completion_cork_layer):
		_completion_cork_layer.call(
			"set_preview_full",
			_liquid_level >= float(CAPACITY) - 0.001
		)
	queue_redraw()


	_invalidate_liquid_geometry()
	if is_instance_valid(_base_refraction_layer):
		_base_refraction_layer.queue_redraw()


	_wake_render_processing()

func _liquid_color_with_value_offset(color: Color, value_offset: float) -> Color:
	# Adjust brightness in HSV so highlights retain the essence's saturation.
	return Color.from_hsv(
		color.h,
		color.s,
		clampf(color.v + value_offset, 0.0, 1.0),
		color.a
	)



func set_pour_refraction_visible(visible: bool) -> void:
	if _pour_refraction_visible == visible:
		return
	_pour_refraction_visible = visible
	if is_instance_valid(_base_refraction_layer):
		_base_refraction_layer.queue_redraw()



func set_feedback(selected: bool, targeted: bool, dragging: bool) -> void:
	_wake_render_processing()
	_selected = selected
	_targeted = targeted
	_dragging = dragging
	if not dragging:
		_drag_motion = false
		_drag_motion_release_timer = 0.0
	queue_redraw()



func set_drag_motion(active: bool) -> void:
	_wake_render_processing()
	if not _dragging:
		_drag_motion = false
		_drag_motion_release_timer = 0.0
		return
	if active:
		_drag_motion = true
		_drag_motion_release_timer = 0.14


func set_pose(pose: Vector2) -> void:
	_wake_render_processing()
	_pose_target = Vector2(
		clampf(pose.x, 0.0, 32.0),
		clampf(pose.y, -2.05, 2.05)
	)



func get_pose() -> Vector2:
	return Vector2(_lift, _tilt)



func set_draw_scale(value: float) -> void:
	_wake_render_processing()
	_scale_target = clampf(value, 0.88, 1.08)



func get_draw_scale() -> float:
	return _draw_scale




func reset_motion() -> void:
	_wake_render_processing()
	_lift = 0.0
	_tilt = 0.0
	_draw_scale = 1.0
	_drag_motion_release_timer = 0.0
	_slosh = 0.0
	_slosh_velocity = 0.0
	_drag_motion = false
	_surface_activity = 0.0
	queue_redraw()

	_pose_target = Vector2.ZERO
	_pose_velocity = Vector2.ZERO
	_scale_target = 1.0
	_scale_velocity = 0.0



func trigger_slosh(strength: float = 0.12) -> void:
	_wake_render_processing()
	_slosh_velocity += strength
	queue_redraw()



func get_mouth_local() -> Vector2:
	var rect := _get_vessel_rect()
	return Vector2(rect.get_center().x, rect.position.y + rect.size.y * _mouth_y_ratio)



func get_mouth_local_for_pose(pose: Vector2, draw_scale: float = -1.0) -> Vector2:
	return get_point_local_for_pose(get_mouth_local(), pose, draw_scale)



func get_mouth_position_in_parent(pose: Vector2 = Vector2.ZERO) -> Vector2:
	return position + get_mouth_local_for_pose(pose)



func get_point_local_for_pose(local_point: Vector2, pose: Vector2 = Vector2.ZERO, draw_scale: float = -1.0) -> Vector2:
	var pivot := Vector2(size.x * 0.5, size.y * 0.86)
	var applied_scale: float = _draw_scale if draw_scale < 0.0 else draw_scale
	return pivot + Vector2(0.0, -pose.x) + (local_point - pivot).rotated(pose.y) * applied_scale



func get_drag_anchor_local(local_point: Vector2, pose: Vector2 = Vector2.ZERO, draw_scale: float = -1.0) -> Vector2:
	# Keep the touch point attached to the finger while retaining the visual lift offset.
	var pivot := Vector2(size.x * 0.5, size.y * 0.86)
	var applied_scale: float = _draw_scale if draw_scale < 0.0 else draw_scale
	return pivot + (local_point - pivot).rotated(pose.y) * applied_scale



func get_liquid_surface_position_in_parent() -> Vector2:
	var rect := _get_vessel_rect()
	if (
		_liquid_geometry_dirty
		or rect != _cached_liquid_rect
		or absf(_tilt - _cached_liquid_tilt) > LIQUID_TILT_CACHE_EPSILON
	):
		_rebuild_cached_liquid_geometry(rect)
	if _cached_liquid_bands.is_empty():
		# An empty receiver has no cached liquid band yet. Use the midpoint
		# of the inset lower-foot contour so the stream does not snap when the
		# first drop appears.
		var outer_foot_points: PackedVector2Array = _build_bottle_lower_foot_contour_points()
		var inner_floor_points: PackedVector2Array = _build_bottle_inner_floor_curve_points(
			outer_foot_points
		)
		var empty_floor_point: Vector2 = _get_bottle_inner_floor_curve_point(
			0.5,
			inner_floor_points
		)
		var empty_surface_local := Vector2(
			rect.position.x + rect.size.x * empty_floor_point.x / BOTTLE_PROFILE_ART_WIDTH,
			rect.position.y + rect.size.y * empty_floor_point.y / BOTTLE_PROFILE_ART_HEIGHT
		)
		return position + get_point_local_for_pose(
			empty_surface_local,
			Vector2(_lift, _tilt),
			_draw_scale
		)

	var top_band: Dictionary = _cached_liquid_bands.back()
	var surface_center: Vector2 = top_band["surface_center"]
	var surface_normal: Vector2 = top_band["surface_normal"]
	surface_center += surface_normal * _get_liquid_surface_wave(0.0) * 0.16
	return position + get_point_local_for_pose(
		surface_center,
		Vector2(_lift, _tilt),
		_draw_scale
	)



func get_mouth_hit_radius() -> Vector2:
	var rect := _get_vessel_rect()
	return Vector2(
		maxf(14.0, rect.size.x * _mouth_width_ratio * 0.65),
		rect.size.y * 0.035
	)



func is_pointer_over_mouth(pointer_local: Vector2) -> bool:
	var mouth := get_mouth_local()
	var radii := get_mouth_hit_radius()
	var dx: float = (pointer_local.x - mouth.x) / radii.x
	var dy: float = (pointer_local.y - mouth.y) / radii.y
	return dx * dx + dy * dy <= 1.0




func _process(delta: float) -> void:
	var previous_tilt: float = _tilt

	# Critically damped pose response gives the vessel a little mass.
	var lift_omega: float = 25.0
	var tilt_omega: float = 19.0
	_pose_velocity.x += (
		(_pose_target.x - _lift) * lift_omega * lift_omega
		- 2.0 * lift_omega * _pose_velocity.x
	) * delta
	_pose_velocity.y += (
		(_pose_target.y - _tilt) * tilt_omega * tilt_omega
		- 2.0 * tilt_omega * _pose_velocity.y
	) * delta

	_lift += _pose_velocity.x * delta
	_tilt += _pose_velocity.y * delta
	_slosh_velocity += (_tilt - previous_tilt) * 1.65

	var scale_difference := _scale_target - _draw_scale
	_scale_velocity += (scale_difference * 150.0 - _scale_velocity * 22.0) * delta
	_draw_scale = clampf(_draw_scale + _scale_velocity * delta, 0.88, 1.08)



	if _drag_motion:
		_drag_motion_release_timer = maxf(0.0, _drag_motion_release_timer - delta)
		if _drag_motion_release_timer <= 0.0:
			_drag_motion = false

	var target_activity: float = 0.18
	if _dragging:
		target_activity = 0.82 if _drag_motion else 0.42
	elif _selected:
		target_activity = 0.28

	# Ease state changes over a longer interval so crossing the pointer-speed
	# threshold does not cause a visible jump in the liquid animation.
	_surface_activity = move_toward(_surface_activity, target_activity, delta * 2.8)
	_wave_time += delta * lerpf(1.25, 2.65, _surface_activity)
	# Integrate wave frequency into its own phase; never multiply a changing
	# frequency by total elapsed time, which creates a phase spike on activity changes.
	_surface_wave_phase += delta * lerpf(1.8, 3.2, _surface_activity)

	_slosh_velocity += (-_slosh * 15.0 - _slosh_velocity * 5.2) * delta
	_slosh += _slosh_velocity * delta
	_slosh = clampf(_slosh, -1.0, 1.0)

	if (
		absf(_slosh) > 0.001
		or absf(_slosh_velocity) > 0.001
		or _selected
		or _targeted
		or (_liquid_level > 0.001 and _should_redraw_liquid_each_frame())
	):
		queue_redraw()


	_update_artwork_transform()
	if is_instance_valid(_front_mouth_lip_overlay) and _front_mouth_lip_overlay.visible:
		_front_mouth_lip_overlay.queue_redraw()


	_advance_completion_awakening(delta)

	if _pour_surface_active:
		_pour_surface_elapsed += delta
	elif _pour_surface_release > 0.0:
		_pour_surface_elapsed += delta
		_pour_surface_release = maxf(
			0.0,
			_pour_surface_release - delta / POUR_SURFACE_RELEASE_DURATION
		)
		if _pour_surface_release <= 0.001:
			_pour_surface_release = 0.0
			_pour_surface_strength = 0.0

	if is_instance_valid(_liquid_mesh_material):
		_liquid_mesh_material.set_shader_parameter(
			"liquid_state",
			Vector4(_surface_wave_phase, _surface_activity, _slosh, 1.0)
		)
		_update_pour_surface_shader_state()
	_update_liquid_mesh_transform()

	# Once pose, slosh, surface settling and event effects are finished, freeze
	# this bottle until an interaction explicitly wakes its renderer again.
	if _is_render_state_settled():
		set_process(false)



func _should_redraw_liquid_each_frame() -> bool:
	# The meniscus is animated by the precomputed surface shader. Static
	# glass and parent-control drawing need no idle refresh.
	return false



func _evaluate_bottle_profile_bezier(segment: Array, t: float) -> Vector2:
	var p0: Vector2 = segment[0]
	var p1: Vector2 = segment[1]
	var p2: Vector2 = segment[2]
	var p3: Vector2 = segment[3]
	var inverse_t: float = 1.0 - t
	return (
		p0 * (inverse_t * inverse_t * inverse_t)
		+ p1 * (3.0 * inverse_t * inverse_t * t)
		+ p2 * (3.0 * inverse_t * t * t)
		+ p3 * (t * t * t)
	)



func _get_bottle_left_wall_point_at_y(source_y: float) -> Vector2:
	# Each SVG segment is monotonic in Y, so a short bisection finds its exact
	# point at the requested scanline without approximating the shoulder.
	for segment_value in BOTTLE_LEFT_WALL_BEZIER_SEGMENTS:
		var segment: Array = segment_value
		var segment_end: Vector2 = segment[3]
		if source_y <= segment_end.y:
			var low_t: float = 0.0
			var high_t: float = 1.0
			for _iteration in range(16):
				var mid_t: float = (low_t + high_t) * 0.5
				var sample: Vector2 = _evaluate_bottle_profile_bezier(segment, mid_t)
				if sample.y < source_y:
					low_t = mid_t
				else:
					high_t = mid_t
			return _evaluate_bottle_profile_bezier(segment, (low_t + high_t) * 0.5)
	return Vector2(56.0, BOTTLE_PROFILE_BOTTOM_Y)



func _get_bottle_floor_curve_point(t: float) -> Vector2:
	return _evaluate_bottle_profile_bezier(
		BOTTLE_FLOOR_BEZIER_SEGMENT,
		clampf(t, 0.0, 1.0)
	)



func _build_bottle_lower_foot_contour_points() -> PackedVector2Array:
	# Sample the same three authored Bezier sections used by the internal
	# separator profile: lower-left transition, central foot, lower-right
	# transition. Sampling by X preserves the complete silhouette's shape.
	var points := PackedVector2Array()
	var left_foot_start: Vector2 = BOTTLE_LEFT_WALL_BEZIER_SEGMENTS[4][0]
	var right_foot_end: Vector2 = BOTTLE_RIGHT_LOWER_WALL_BEZIER_SEGMENT[3]
	for sample_index in range(LIQUID_BOUNDARY_SAMPLES + 1):
		var sample_t: float = (
			float(sample_index) / float(LIQUID_BOUNDARY_SAMPLES)
		)
		var source_x: float = lerpf(
			left_foot_start.x,
			right_foot_end.x,
			sample_t
		)
		points.append(_get_bottle_lower_foot_contour_point_at_x(source_x))
	return points



func _build_bottle_inner_floor_curve_points(
	outer_foot_points: PackedVector2Array
) -> PackedVector2Array:
	# Start the bottom liquid curve higher up the straight side walls. The
	# extension transitions from the chamber's 7.5 px side clearance to the
	# fixed 14-unit foot inset; the authored lower-foot curve itself always
	# receives one constant inset so its U shape remains undistorted.
	var inset_points := PackedVector2Array()
	if outer_foot_points.size() < 2:
		return inset_points

	var extension_samples: int = LIQUID_FOOT_EXTENSION_SAMPLES
	var left_foot_start: Vector2 = outer_foot_points[0]
	var right_foot_end: Vector2 = outer_foot_points[outer_foot_points.size() - 1]
	var extended_foot_points := PackedVector2Array()

	# Extend upward along the straight left glass wall.
	for extension_index in range(extension_samples + 1):
		var left_extension_t: float = (
			float(extension_index) / float(extension_samples)
		)
		extended_foot_points.append(Vector2(
			left_foot_start.x,
			left_foot_start.y - LIQUID_FOOT_EARLY_CURVE_EXTENSION * (1.0 - left_extension_t)
		))

	# Preserve every sample of the original complete artwork foot contour.
	for point_index in range(1, outer_foot_points.size()):
		extended_foot_points.append(outer_foot_points[point_index])

	# Continue upward along the straight right glass wall.
	for extension_index in range(1, extension_samples + 1):
		var right_extension_t: float = (
			float(extension_index) / float(extension_samples)
		)
		extended_foot_points.append(Vector2(
			right_foot_end.x,
			right_foot_end.y - LIQUID_FOOT_EARLY_CURVE_EXTENSION * right_extension_t
		))

	var left_extension_end_index: int = extension_samples
	var right_extension_start_index: int = (
		extended_foot_points.size() - extension_samples
	)

	for point_index in range(extended_foot_points.size()):
		var previous_index: int = maxi(0, point_index - 1)
		var next_index: int = mini(point_index + 1, extended_foot_points.size() - 1)
		var tangent: Vector2 = (
			extended_foot_points[next_index] - extended_foot_points[previous_index]
		)
		if tangent.length_squared() <= 0.000001:
			inset_points.append(extended_foot_points[point_index])
			continue

		tangent = tangent.normalized()
		# The contour runs left-to-right, so this normal points into the vial.
		var inward_normal := Vector2(tangent.y, -tangent.x)
		var inset_weight: float = 1.0

		# Blend the clearance only on the newly added straight-wall extensions.
		# The original curved glass-foot samples remain at a fixed 14-unit inset.
		if point_index <= left_extension_end_index:
			var left_t: float = (
				float(point_index) / float(extension_samples)
			)
			inset_weight = left_t * left_t * (3.0 - 2.0 * left_t)
		elif point_index >= right_extension_start_index:
			var right_t: float = (
				float(point_index - right_extension_start_index + 1)
				/ float(extension_samples)
			)
			var right_smooth: float = right_t * right_t * (3.0 - 2.0 * right_t)
			inset_weight = 1.0 - right_smooth

		var inset_distance: float = lerpf(
			LIQUID_GLASS_CLEARANCE_PIXELS,
			LIQUID_FOOT_GLASS_INSET_PIXELS,
			inset_weight
		)
		inset_points.append(
			extended_foot_points[point_index] + inward_normal * inset_distance
		)

	return inset_points



func _get_bottle_lower_foot_contour_point_at_x(source_x: float) -> Vector2:
	# The complete lower silhouette is monotonic in X across these three
	# authored Bezier segments, so a short bisection finds its exact point.
	var segment: Array
	if source_x <= 56.0:
		segment = BOTTLE_LEFT_WALL_BEZIER_SEGMENTS[4]
	elif source_x <= 104.0:
		segment = BOTTLE_FLOOR_BEZIER_SEGMENT
	else:
		segment = BOTTLE_RIGHT_LOWER_WALL_BEZIER_SEGMENT

	var low_t: float = 0.0
	var high_t: float = 1.0
	for _iteration in range(16):
		var mid_t: float = (low_t + high_t) * 0.5
		var sample: Vector2 = _evaluate_bottle_profile_bezier(segment, mid_t)
		if sample.x < source_x:
			low_t = mid_t
		else:
			high_t = mid_t
	return _evaluate_bottle_profile_bezier(segment, (low_t + high_t) * 0.5)



func _get_bottle_inner_floor_curve_point(
	t: float,
	inner_floor_points: PackedVector2Array
) -> Vector2:
	if inner_floor_points.is_empty():
		return Vector2.ZERO
	if inner_floor_points.size() == 1:
		return inner_floor_points[0]

	var sample_position: float = (
		clampf(t, 0.0, 1.0) * float(inner_floor_points.size() - 1)
	)
	var lower_index: int = clampi(
		floori(sample_position),
		0,
		inner_floor_points.size() - 1
	)
	var upper_index: int = mini(lower_index + 1, inner_floor_points.size() - 1)
	return inner_floor_points[lower_index].lerp(
		inner_floor_points[upper_index],
		sample_position - float(lower_index)
	)



func _profile_points() -> Array[Vector2]:
	if _profile_points_cache.size() == PROFILE_SAMPLES:
		return _profile_points_cache

	var profile: Array[Vector2] = []
	for sample_index in range(PROFILE_SAMPLES):
		var t: float = float(sample_index) / float(PROFILE_SAMPLES - 1)
		var source_y: float = lerpf(
			BOTTLE_PROFILE_TOP_Y,
			BOTTLE_PROFILE_BOTTOM_Y,
			t
		)
		var left_point: Vector2 = _get_bottle_left_wall_point_at_y(source_y)
		var half_width_ratio: float = (
			BOTTLE_PROFILE_CENTRE_X - left_point.x
		) / BOTTLE_PROFILE_ART_WIDTH
		profile.append(Vector2(t, half_width_ratio))

	_profile_points_cache = profile
	return _profile_points_cache



func _get_profile_at(y_norm: float) -> Vector2:
	var profile := _profile_points()
	var y: float = clampf(y_norm, 0.0, 1.0)
	var sample_position: float = y * float(profile.size() - 1)
	var low_index: int = clampi(
		floori(sample_position),
		0,
		profile.size() - 1
	)
	var high_index: int = mini(low_index + 1, profile.size() - 1)
	return Vector2(
		y,
		lerpf(
			profile[low_index].y,
			profile[high_index].y,
			sample_position - float(low_index)
		)
	)



func _get_vessel_rect() -> Rect2:
	if vial_art == null:
		return _get_base_vessel_rect()
	var source_size: Vector2 = Vector2(vial_art.get_size())
	var draw_scale: float = size.y / source_size.y
	var draw_size: Vector2 = source_size * draw_scale
	return Rect2((size - draw_size) * 0.5, draw_size)



func _draw() -> void:
	var center_x: float = size.x * 0.5
	var pivot := Vector2(center_x, size.y * 0.86)
	# Keep the vessel shadow flat and oval, matching the perspective of its slot.
	var shadow_center := Vector2(center_x, size.y * 0.953)
	var shadow_shape := _ellipse_points(shadow_center, size.x * 0.47, size.x * 0.125, 48)
	draw_colored_polygon(shadow_shape, Color(0.012, 0.022, 0.027, 0.30))

	var draw_origin := pivot + Vector2(0.0, -_lift) - pivot.rotated(_tilt) * _draw_scale
	draw_set_transform(draw_origin, _tilt, Vector2(_draw_scale, _draw_scale))

	if _selected or _targeted or _dragging:
		var pulse: float = 0.5 + 0.5 * sin(_wave_time * 1.5)
		var glow := Color(0.96, 0.76, 0.43, 0.075 + pulse * 0.075) if _selected or _dragging else Color(0.46, 0.91, 0.76, 0.08 + pulse * 0.075)
		draw_circle(Vector2(center_x, size.y * 0.46), size.x * 0.43, glow)
		draw_arc(Vector2(center_x, size.y * 0.46), size.x * 0.43, 0.0, TAU, 48, Color(glow.r, glow.g, glow.b, 0.40), 2.0, true)

	var vessel_rect := _get_vessel_rect()
	_draw_glass_back(vessel_rect)
	_draw_liquid(vessel_rect)
	_draw_glass_overlay()

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(0.0, size.y - 5.0),
		display_name,
		HORIZONTAL_ALIGNMENT_CENTER,
		size.x,
		15,
		Color(0.96, 0.88, 0.70, 0.96)
	)




func _draw_glass_overlay() -> void:
	# The complete new-vial artwork is drawn by its retained child CanvasItem.
	# This parent redraw now contains only liquid and interaction effects.
	pass


func _draw_glass_back(rect: Rect2) -> void:
	if _debug_no_bottle_reflections:
		return
	# Draw the far-base reflection before the liquid pass. The liquid then
	# naturally occludes it wherever the chamber is filled.
	draw_texture_rect(BASE_REFRACTION_ART, rect, false, Color.WHITE)



func _draw_glass_front(rect: Rect2) -> void:
	var left_edge := PackedVector2Array()
	var right_edge := PackedVector2Array()
	var left_reflection := PackedVector2Array()
	var right_reflection := PackedVector2Array()
	const EDGE_SAMPLES := 44

	for index in range(EDGE_SAMPLES + 1):
		var y_norm: float = float(index) / float(EDGE_SAMPLES)
		var profile := _get_profile_at(y_norm)
		var y: float = rect.position.y + rect.size.y * y_norm
		var left_x: float = rect.position.x + rect.size.x * (0.5 - profile.y)
		var right_x: float = rect.position.x + rect.size.x * (0.5 + profile.y)
		left_edge.append(Vector2(left_x, y))
		right_edge.append(Vector2(right_x, y))
		left_reflection.append(Vector2(left_x + rect.size.x * 0.055, y))
		right_reflection.append(Vector2(right_x - rect.size.x * 0.055, y))

	draw_polyline(left_edge, Color(0.83, 0.95, 0.98, 0.78), 2.8, true)
	draw_polyline(right_edge, Color(0.42, 0.67, 0.76, 0.46), 2.2, true)

	if not _debug_no_bottle_reflections:
		draw_polyline(left_reflection, Color(1.0, 1.0, 1.0, 0.36), 4.5, true)
		draw_polyline(right_reflection, Color(0.67, 0.84, 0.91, 0.20), 3.0, true)

		# Short bevel facets catch the light near the shoulders.
		var facet_y: float = rect.position.y + rect.size.y * 0.23
		var facet_left := PackedVector2Array([
			Vector2(rect.position.x + rect.size.x * 0.18, facet_y - 5.0),
			Vector2(rect.position.x + rect.size.x * 0.27, facet_y + 21.0),
			Vector2(rect.position.x + rect.size.x * 0.34, facet_y + 28.0)
		])
		var facet_right := PackedVector2Array([
			Vector2(rect.position.x + rect.size.x * 0.82, facet_y - 5.0),
			Vector2(rect.position.x + rect.size.x * 0.73, facet_y + 21.0),
			Vector2(rect.position.x + rect.size.x * 0.66, facet_y + 28.0)
		])
		draw_colored_polygon(facet_left, Color(0.94, 0.99, 1.0, 0.17))
		draw_colored_polygon(facet_right, Color(0.52, 0.72, 0.79, 0.13))

		# The thicker bottom gives the glass a visible, dimensional foot.
		var bottom_center := Vector2(rect.get_center().x, rect.position.y + rect.size.y * 0.975)
		var bottom_rx: float = rect.size.x * _get_profile_at(0.96).y * 0.93
		var outer_base := _ellipse_points(bottom_center, bottom_rx, 7.0, 32)
		draw_colored_polygon(outer_base, Color(0.68, 0.85, 0.91, 0.30))
		var base_highlight := _ellipse_points(bottom_center + Vector2(0.0, -1.5), bottom_rx * 0.78, 2.1, 32)
		draw_polyline(_closed_points(base_highlight), Color(0.97, 1.0, 1.0, 0.52), 1.6, true)

	_draw_open_mouth(rect)



func _draw_open_mouth(rect: Rect2) -> void:
	var mouth := Vector2(rect.get_center().x, rect.position.y + 1.0)
	var neck_half_width: float = rect.size.x * _get_profile_at(0.025).y
	var outer_rx: float = neck_half_width * 1.16
	var outer_ry: float = 7.8
	var inner_rx: float = outer_rx * 0.72
	var inner_ry: float = outer_ry * 0.54

	var outer_rim := _ellipse_points(mouth, outer_rx, outer_ry, 36)
	draw_colored_polygon(outer_rim, Color(0.64, 0.83, 0.90, 0.72))
	draw_polyline(_closed_points(outer_rim), Color(0.90, 0.98, 1.0, 0.95), 2.2, true)

	var inner_opening := _ellipse_points(mouth + Vector2(0.0, 0.5), inner_rx, inner_ry, 36)
	draw_colored_polygon(inner_opening, Color(0.012, 0.025, 0.035, 0.92))
	draw_polyline(_closed_points(inner_opening), Color(0.49, 0.70, 0.78, 0.72), 1.0, true)

	var front_rim := PackedVector2Array()
	for index in range(19):
		var angle: float = lerpf(0.0, PI, float(index) / 18.0)
		front_rim.append(mouth + Vector2(cos(angle) * outer_rx, sin(angle) * outer_ry))
	draw_polyline(front_rim, Color(1.0, 1.0, 1.0, 0.85), 2.0, true)




func _draw_liquid(_rect: Rect2) -> void:
	if _window_profile.size() < 8 or _visual_contents.is_empty() or _liquid_level <= 0.001:
		if is_instance_valid(_liquid_mesh_layer):
			_liquid_mesh_layer.mesh = null
			_liquid_mesh_layer.visible = false
		if is_instance_valid(_active_liquid_mesh_layer):
			_active_liquid_mesh_layer.mesh = null
			_active_liquid_mesh_layer.visible = false
		_active_mesh_cached_colors.clear()
		_active_mesh_cached_uvs.clear()
		_active_mesh_cached_indices.clear()
		_precomputed_mesh_dirty = true
		return

	var rect := _get_vessel_rect()
	var geometry_needs_rebuild: bool = (
		_liquid_geometry_dirty
		or rect != _cached_liquid_rect
		or absf(_tilt - _cached_liquid_tilt) > LIQUID_TILT_CACHE_EPSILON
	)
	if geometry_needs_rebuild:
		_rebuild_cached_liquid_geometry(rect)
		_precomputed_mesh_dirty = true

	var mesh_needs_rebuild: bool = (
		_precomputed_mesh_dirty
		or rect != _precomputed_mesh_rect
		or absf(_tilt - _precomputed_mesh_tilt) > LIQUID_TILT_CACHE_EPSILON
	)
	if mesh_needs_rebuild:
		_rebuild_precomputed_liquid_mesh(rect)

	_update_liquid_mesh_transform()
	if _cached_liquid_bands.is_empty():
		return

	# This first mesh pass intentionally omits the procedural window bubbles
	# and surface-impact ripples. They remain intact in the reference renderer;
	# excluding them here isolates the cost and appearance of cached liquid geometry.



func _get_min_profile_width(top_ratio: float, bottom_ratio: float) -> float:
	var low_ratio: float = clampf(minf(top_ratio, bottom_ratio), 0.0, 1.0)
	var high_ratio: float = clampf(maxf(top_ratio, bottom_ratio), 0.0, 1.0)
	var minimum_width: float = minf(
		_get_profile_at(low_ratio).y,
		_get_profile_at(high_ratio).y
	)

	# The vessel profile is piecewise linear, so its exact minimum over this
	# interval can only occur at an interval end or an authored profile point.
	for profile_point in _profile_points():
		if profile_point.x > low_ratio and profile_point.x < high_ratio:
			minimum_width = minf(minimum_width, profile_point.y)

	return minimum_width






func _draw_liquid_band(
	rect: Rect2,
	top_ratio: float,
	bottom_ratio: float,
	liquid_color: Color,
	is_surface: bool,
	is_bottom: bool
) -> void:
	var top_y: float = rect.position.y + rect.size.y * top_ratio
	var bottom_y: float = rect.position.y + rect.size.y * bottom_ratio
	if not is_bottom:
		bottom_y += LIQUID_BAND_OVERLAP_PIXELS

	var surface_depth: float = 0.0
	if is_surface:
		surface_depth = minf(12.0, maxf(0.0, bottom_y - top_y) * 0.34)

	var body_top: float = top_y + surface_depth - 0.6 if is_surface else top_y
	var strip_height: float = (bottom_y - body_top) / float(LIQUID_BAND_STRIPS)
	if strip_height <= 0.5:
		return

	if is_surface:
		var first_strip_bottom: float = body_top + strip_height + 1.5
		_draw_wavy_surface_fill(rect, top_y, body_top + 0.8, first_strip_bottom, liquid_color)

	var left_contour := PackedVector2Array()
	var right_contour := PackedVector2Array()

	for strip_index in range(LIQUID_BAND_STRIPS):
		var strip_top: float = body_top + strip_height * float(strip_index)
		var strip_bottom: float = minf(bottom_y, body_top + strip_height * float(strip_index + 1) + 1.5)
		var strip_top_ratio: float = (strip_top - rect.position.y) / rect.size.y
		var strip_bottom_ratio: float = (strip_bottom - rect.position.y) / rect.size.y
		var half_width_ratio: float = _get_min_profile_width(strip_top_ratio, strip_bottom_ratio)
		var half_width: float = rect.size.x * half_width_ratio - LIQUID_WALL_INSET_PIXELS
		if half_width <= 2.0:
			continue

		var strip_rect := Rect2(
			rect.get_center().x - half_width,
			strip_top,
			half_width * 2.0,
			strip_bottom - strip_top
		)
		if left_contour.is_empty():
			left_contour.append(Vector2(strip_rect.position.x, strip_top))
			right_contour.append(Vector2(strip_rect.end.x, strip_top))
		left_contour.append(Vector2(strip_rect.position.x, strip_bottom))
		right_contour.append(Vector2(strip_rect.end.x, strip_bottom))

		var depth_factor: float = 0.07 + 0.08 * sin(PI * (float(strip_index) + 0.5) / float(LIQUID_BAND_STRIPS))
		var fill_color: Color = liquid_color.lerp(liquid_color.lightened(0.15), depth_factor)
		draw_rect(strip_rect, fill_color, true, -1.0, false)

		var side_width: float = minf(2.2, half_width * 0.08)
		draw_rect(
			Rect2(strip_rect.position.x, strip_rect.position.y, side_width, strip_rect.size.y),
			liquid_color.darkened(0.18),
			true,
			-1.0,
			false
		)
		draw_rect(
			Rect2(strip_rect.end.x - side_width, strip_rect.position.y, side_width, strip_rect.size.y),
			liquid_color.darkened(0.24),
			true,
			-1.0,
			false
		)

	if left_contour.size() >= 2:
		var soft_edge: Color = liquid_color.darkened(0.20)
		soft_edge.a = 0.20
		draw_polyline(left_contour, soft_edge, 1.15, true)
		draw_polyline(right_contour, soft_edge, 1.15, true)



func _get_surface_wave_offset(normalized_x: float) -> float:
	var inherited_wave: float = _get_base_surface_wave_offset(normalized_x)
	var slow_roll: float = sin(_surface_wave_phase * 1.45 + normalized_x * 4.2) * 0.55
	return inherited_wave + slow_roll



func _draw_wavy_surface_fill(
	rect: Rect2,
	surface_y: float,
	fill_bottom: float,
	first_strip_bottom: float,
	liquid_color: Color
) -> void:
	_draw_base_wavy_surface_fill(rect, surface_y, fill_bottom, first_strip_bottom, liquid_color)

	var profile := _get_profile_at(clampf(
		(surface_y - rect.position.y) / rect.size.y,
		0.0,
		1.0
	))
	var half_width: float = rect.size.x * profile.y - LIQUID_WALL_INSET_PIXELS - 3.0
	if half_width <= 4.0:
		return

	var meniscus := PackedVector2Array()
	for point_index in range(33):
		var x_norm: float = float(point_index) / 32.0 * 2.0 - 1.0
		var x_value: float = rect.get_center().x + x_norm * half_width * 0.82
		var y_value: float = surface_y + _get_surface_wave_offset(x_norm * 0.82)
		meniscus.append(Vector2(x_value, y_value))
	draw_polyline(
		meniscus,
		Color(1.0, 0.98, 0.88, 0.14 + _surface_activity * 0.06),
		2.2,
		true
	)



func _is_safe_convex_quad(points: PackedVector2Array) -> bool:
	if points.size() != 4:
		return false

	var signed_area: float = 0.0
	var cross_sign: int = 0
	for index in range(4):
		var current: Vector2 = points[index]
		var next: Vector2 = points[(index + 1) % 4]
		var after_next: Vector2 = points[(index + 2) % 4]
		signed_area += current.x * next.y - next.x * current.y
		var cross_value: float = (next - current).cross(after_next - next)
		if absf(cross_value) < 0.0001:
			return false
		var this_sign: int = 1 if cross_value > 0.0 else -1
		if cross_sign != 0 and this_sign != cross_sign:
			return false
		cross_sign = this_sign

	return absf(signed_area) > 0.8



func _ellipse_points(center: Vector2, radius_x: float, radius_y: float, segments: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(segments):
		var angle: float = TAU * float(index) / float(segments)
		points.append(center + Vector2(cos(angle) * radius_x, sin(angle) * radius_y))
	return points



func _closed_points(points: PackedVector2Array) -> PackedVector2Array:
	var closed := points.duplicate()
	if not closed.is_empty():
		closed.append(closed[0])
	return closed


func _draw_neck_ornament(rect: Rect2) -> void:
	var centre_x: float = size.x * 0.5
	var neck_ratio := 0.075
	var neck_profile := _get_profile_at(neck_ratio)
	var half_width: float = rect.size.x * neck_profile.y
	var band_y: float = rect.position.y + rect.size.y * neck_ratio

	var fabric_color: Color
	match procedural_variant:
		0:
			fabric_color = Color("#526b4e")
		1:
			fabric_color = Color("#71526c")
		2:
			fabric_color = Color("#8c6042")
		_:
			fabric_color = Color("#476a72")

	var band := PackedVector2Array([
		Vector2(centre_x - half_width, band_y - 1.0),
		Vector2(centre_x + half_width, band_y + 1.0),
		Vector2(centre_x + half_width * 0.96, band_y + 7.0),
		Vector2(centre_x - half_width * 0.96, band_y + 5.0)
	])
	draw_colored_polygon(band, fabric_color)
	draw_line(
		Vector2(centre_x - half_width, band_y - 1.0),
		Vector2(centre_x + half_width, band_y + 1.0),
		Color(0.91, 0.79, 0.55, 0.68),
		1.5,
		true
	)
	draw_line(
		Vector2(centre_x - half_width * 0.92, band_y + 5.0),
		Vector2(centre_x + half_width * 0.92, band_y + 7.0),
		Color(0.08, 0.11, 0.10, 0.42),
		1.0,
		true
	)

	# A tiny tied knot and two short tails sit to the side of the neck,
	# leaving the open mouth and the visible liquid unobstructed.
	var knot := Vector2(centre_x + half_width * 0.74, band_y + 5.0)
	var bow_left := PackedVector2Array([
		knot + Vector2(-1.0, 0.0),
		knot + Vector2(-9.0, -6.0),
		knot + Vector2(-7.0, 2.0),
		knot + Vector2(-1.0, 3.0)
	])
	var bow_right := PackedVector2Array([
		knot + Vector2(1.0, 0.0),
		knot + Vector2(9.0, -5.0),
		knot + Vector2(7.0, 3.0),
		knot + Vector2(1.0, 3.0)
	])
	draw_colored_polygon(bow_left, fabric_color.lightened(0.12))
	draw_colored_polygon(bow_right, fabric_color.darkened(0.08))
	draw_circle(knot, 2.3, Color("#c7a66e"))

	var tail := PackedVector2Array([
		knot + Vector2(1.0, 2.0),
		knot + Vector2(7.0, 7.0),
		knot + Vector2(4.0, 15.0),
		knot + Vector2(0.0, 10.0)
	])
	draw_colored_polygon(tail, fabric_color)



func _draw_base_ornament(rect: Rect2) -> void:
	var centre_x: float = size.x * 0.5
	var base_ratio := 0.965
	var profile := _get_profile_at(base_ratio)
	var half_width: float = rect.size.x * profile.y * 0.92
	var base_y: float = rect.position.y + rect.size.y * base_ratio

	draw_line(
		Vector2(centre_x - half_width, base_y),
		Vector2(centre_x + half_width, base_y),
		Color(0.70, 0.54, 0.31, 0.52),
		2.4,
		true
	)
	draw_line(
		Vector2(centre_x - half_width * 0.78, base_y + 3.5),
		Vector2(centre_x + half_width * 0.78, base_y + 3.5),
		Color(0.91, 0.80, 0.57, 0.42),
		1.1,
		true
	)
	draw_arc(
		Vector2(centre_x, base_y + 1.0),
		maxf(4.0, half_width * 0.70),
		deg_to_rad(10.0),
		deg_to_rad(170.0),
		24,
		Color(0.96, 0.84, 0.62, 0.34),
		1.0,
		true
	)



func _draw_side_charm(rect: Rect2) -> void:
	if procedural_variant == 2:
		return
	var centre_x: float = size.x * 0.5
	var body_profile := _get_profile_at(0.20)
	var side_x: float = centre_x + rect.size.x * body_profile.y * 0.86
	var charm_y: float = rect.position.y + rect.size.y * 0.23
	var chain := PackedVector2Array([
		Vector2(side_x - 2.0, charm_y - 10.0),
		Vector2(side_x + 1.0, charm_y - 2.0),
		Vector2(side_x + 3.0, charm_y + 4.0)
	])
	draw_polyline(chain, Color(0.77, 0.65, 0.43, 0.60), 1.2, true)
	draw_arc(
		Vector2(side_x + 3.0, charm_y + 8.0),
		4.0,
		0.0,
		TAU,
		20,
		Color(0.86, 0.73, 0.49, 0.78),
		1.4,
		true
	)
	draw_circle(
		Vector2(side_x + 3.0, charm_y + 8.0),
		1.8,
		Color("#d0b27a")
	)



func _draw_neck_motes() -> void:
	if _visual_contents.is_empty():
		return
	var centre_x: float = size.x * 0.5
	for mote_index in range(2):
		var phase: float = fposmod(_wave_time * 0.14 + float(mote_index) * 0.53, 1.0)
		var x_offset: float = -14.0 if mote_index == 0 else 16.0
		var mote_position := Vector2(
			centre_x + x_offset + sin(_wave_time * 0.8 + float(mote_index)) * 3.0,
			66.0 - phase * 24.0
		)
		var alpha: float = (1.0 - phase) * 0.18
		draw_circle(mote_position, 3.2, Color(0.65, 0.89, 0.79, alpha * 0.18))
		draw_circle(mote_position, 1.1, Color(0.88, 1.0, 0.84, alpha))


func _update_artwork_transform() -> void:
	if not is_instance_valid(_artwork_transform):
		return
	var pivot := Vector2(size.x * 0.5, size.y * 0.86)
	_artwork_transform.position = (
		pivot
		+ Vector2(0.0, -_lift)
		- pivot.rotated(_tilt) * _draw_scale
	)
	_artwork_transform.rotation = _tilt
	_artwork_transform.scale = Vector2(_draw_scale, _draw_scale)
	_artwork_transform.size = size
	if is_instance_valid(_artwork_layer):
		_artwork_layer.size = size



func _on_vial_resized() -> void:
	_update_artwork_transform()
	_invalidate_liquid_geometry()
	if is_instance_valid(_artwork_layer):
		_artwork_layer.queue_redraw()
	if is_instance_valid(_base_refraction_layer):
		_base_refraction_layer.queue_redraw()


	_update_liquid_mesh_transform()

func _invalidate_liquid_geometry() -> void:
	_precomputed_mesh_dirty = true
	_liquid_geometry_dirty = true
	queue_redraw()



func set_front_mouth_lip_active(active: bool) -> void:
	if active:
		_wake_render_processing()
	if not is_instance_valid(_front_mouth_lip_overlay):
		return
	_front_mouth_lip_overlay.visible = active
	_front_mouth_lip_overlay.queue_redraw()



func get_pouring_visual_weight() -> float:
	return _pour_visual_weight



func set_pouring_visual_weight(weight: float) -> void:
	var next_weight: float = clampf(weight, 0.0, 1.0)
	if absf(next_weight - _pour_visual_weight) <= 0.001:
		return
	_pour_visual_weight = next_weight
	_invalidate_liquid_geometry()



func set_debug_no_bottle_reflections(enabled: bool) -> void:
	if _debug_no_bottle_reflections == enabled:
		return
	_debug_no_bottle_reflections = enabled
	set_vial_art(
		DEBUG_NO_REFLECTION_VIAL_ART if enabled else DEFAULT_VIAL_ART
	)
	queue_redraw()


func set_vial_art(texture: Texture2D) -> void:
	_clear_precomputed_geometry_cache()
	_reset_pour_surface_state()
	if texture == null:
		push_warning("Vial renderer: cannot assign a null illustration.")
		return
	vial_art = texture
	if is_instance_valid(_front_mouth_lip_overlay):
		_front_mouth_lip_overlay.call("set_art", texture)
	if is_node_ready():
		_build_inner_window_profile()
		_liquid_geometry_dirty = true
		if is_instance_valid(_artwork_layer):
			_artwork_layer.queue_redraw()
	queue_redraw()



func _build_inner_window_profile() -> void:
	_window_profile.clear()
	_cached_chamber_polygon = PackedVector2Array()
	_cached_full_foot_boundary_profile = PackedFloat32Array()
	_cached_full_foot_boundary_depth = 0.0
	_cached_liquid_surface_curve_depth = 0.0
	_cached_pour_wall_profile = PackedVector2Array()

	# Use the new bottle's hand-authored silhouette instead of scanning the
	# SVG pixels. The profile is mapped into the same normalized full-art
	# coordinates used by the working renderer's cached liquid pipeline.
	for sample_index in range(PROFILE_SAMPLES):
		var t: float = float(sample_index) / float(PROFILE_SAMPLES - 1)
		var profile_point: Vector2 = _get_profile_at(t)
		var y_ratio: float = BOTTLE_BODY_TOP_RATIO + BOTTLE_BODY_HEIGHT_RATIO * t
		var half_width_ratio: float = profile_point.y
		var left_ratio: float = 0.5 - half_width_ratio
		var right_ratio: float = 0.5 + half_width_ratio
		var sample := Vector3(y_ratio, left_ratio, right_ratio)
		_window_profile.append(sample)

	_window_top_ratio = (
		BOTTLE_BODY_TOP_RATIO + BOTTLE_BODY_HEIGHT_RATIO * LIQUID_TOP_RATIO
	)
	_window_bottom_ratio = (
		BOTTLE_BODY_TOP_RATIO + BOTTLE_BODY_HEIGHT_RATIO * LIQUID_BOTTOM_RATIO
	)
	_mouth_y_ratio = 23.0 / 365.0
	_mouth_width_ratio = 56.0 / 160.0

	if is_instance_valid(_artwork_layer):
		_artwork_layer.queue_redraw()



func _apply_cached_analysis(analysis: Dictionary) -> void:
	_window_profile = analysis["profile"]
	_window_top_ratio = float(analysis["top"])
	_window_bottom_ratio = float(analysis["bottom"])
	_mouth_y_ratio = float(analysis["mouth_y"])
	_mouth_width_ratio = float(analysis["mouth_width"])



func _find_centre_transparent_run(
	source_image: Image,
	row: int,
	centre_x: int,
	x_min: int,
	x_max: int,
	search_radius: int
) -> Vector2i:
	var seed_x: int = -1
	for offset in range(search_radius + 1):
		var left_candidate: int = centre_x - offset
		if left_candidate >= x_min:
			if source_image.get_pixel(left_candidate, row).a <= ALPHA_CUTOFF:
				seed_x = left_candidate
				break

		if offset > 0:
			var right_candidate: int = centre_x + offset
			if right_candidate <= x_max:
				if source_image.get_pixel(right_candidate, row).a <= ALPHA_CUTOFF:
					seed_x = right_candidate
					break

	if seed_x < 0:
		return Vector2i(-1, -1)

	var left_x: int = seed_x
	while left_x > x_min:
		if source_image.get_pixel(left_x - 1, row).a > ALPHA_CUTOFF:
			break
		left_x -= 1

	var right_x: int = seed_x
	while right_x < x_max:
		if source_image.get_pixel(right_x + 1, row).a > ALPHA_CUTOFF:
			break
		right_x += 1

	return Vector2i(left_x, right_x)



func _find_centre_transparent_span(
	source_image: Image,
	row: int,
	centre_x: int,
	x_min: int,
	x_max: int,
	search_radius: int
) -> Vector2i:
	# Bridge only narrow opaque interruptions inside the source artwork.
	# Bridge those gaps and stop only at the thicker continuous glass wall.
	var seed_x: int = -1
	var seed_radius: int = maxi(
		search_radius,
		int(round(float(source_image.get_width()) * CENTRE_SEED_SEARCH_RATIO))
	)
	for offset in range(seed_radius + 1):
		var left_candidate: int = centre_x - offset
		if left_candidate >= x_min and source_image.get_pixel(left_candidate, row).a <= ALPHA_CUTOFF:
			seed_x = left_candidate
			break
		if offset > 0:
			var right_candidate: int = centre_x + offset
			if right_candidate <= x_max and source_image.get_pixel(right_candidate, row).a <= ALPHA_CUTOFF:
				seed_x = right_candidate
				break

	if seed_x < 0:
		return Vector2i(-1, -1)

	var bridge_limit: int = maxi(
		8,
		int(round(float(source_image.get_width()) * REFLECTION_BRIDGE_RATIO))
	)
	var left_x: int = seed_x
	var cursor: int = seed_x - 1
	while cursor >= x_min:
		if source_image.get_pixel(cursor, row).a <= ALPHA_CUTOFF:
			left_x = cursor
			cursor -= 1
			continue
		var gap_start: int = cursor
		while cursor >= x_min and source_image.get_pixel(cursor, row).a > ALPHA_CUTOFF:
			cursor -= 1
		var gap_width: int = gap_start - cursor
		if gap_width > bridge_limit or cursor < x_min:
			break
		if source_image.get_pixel(cursor, row).a > ALPHA_CUTOFF:
			break
		left_x = cursor
		cursor -= 1

	var right_x: int = seed_x
	cursor = seed_x + 1
	while cursor <= x_max:
		if source_image.get_pixel(cursor, row).a <= ALPHA_CUTOFF:
			right_x = cursor
			cursor += 1
			continue
		var gap_start: int = cursor
		while cursor <= x_max and source_image.get_pixel(cursor, row).a > ALPHA_CUTOFF:
			cursor += 1
		var gap_width: int = cursor - gap_start
		if gap_width > bridge_limit or cursor > x_max:
			break
		if source_image.get_pixel(cursor, row).a > ALPHA_CUTOFF:
			break
		right_x = cursor
		cursor += 1

	if right_x - left_x < 4:
		return Vector2i(-1, -1)
	return Vector2i(left_x, right_x)



func _detect_top_chamber_contour(source_image: Image) -> PackedVector2Array:
	var contour := PackedVector2Array()
	if _window_profile.size() < 8:
		return contour

	var image_width: int = source_image.get_width()
	var image_height: int = source_image.get_height()
	var first_profile: Vector3 = _window_profile[0]
	var left_column: int = clampi(
		floori(first_profile.y * float(image_width)),
		0,
		image_width - 1
	)
	var right_column: int = clampi(
		ceili(first_profile.z * float(image_width)) - 1,
		left_column + 1,
		image_width - 1
	)
	var scan_top: int = maxi(0, roundi(float(image_height) * SCAN_TOP_RATIO))
	var chamber_row: int = clampi(
		roundi(first_profile.x * float(image_height)),
		scan_top,
		image_height - 1
	)
	# Search only the upper chamber band. Within the measured left/right span,
	# the first transparent pixel in each column is the actual inner arch edge.
	var scan_bottom: int = mini(
		image_height - 1,
		chamber_row + maxi(4, roundi(float(image_height) * 0.035))
	)

	for column in range(left_column, right_column + 1, 2):
		var boundary_row: int = -1
		for row in range(scan_top, scan_bottom + 1):
			if source_image.get_pixel(column, row).a <= ALPHA_CUTOFF:
				boundary_row = row
				break
		if boundary_row >= 0:
			contour.append(Vector2(
				(float(column) + 0.5) / float(image_width),
				(float(boundary_row) + 0.5) / float(image_height)
			))

	if contour.size() < 8:
		return PackedVector2Array()

	# A small moving average removes single-pixel alpha noise without replacing
	# the detected silhouette with a guessed curve.
	var smoothed := PackedVector2Array()
	for index in range(contour.size()):
		var y_sum: float = 0.0
		var sample_count: int = 0
		for neighbour in range(maxi(0, index - 2), mini(contour.size() - 1, index + 2) + 1):
			y_sum += contour[neighbour].y
			sample_count += 1
		smoothed.append(Vector2(
			contour[index].x,
			y_sum / float(maxi(1, sample_count))
		))
	return smoothed



func _detect_mouth(
	source_image: Image,
	x_min: int,
	x_max: int,
	centre_x: int,
	search_radius: int
) -> void:
	var image_height: int = source_image.get_height()
	var image_width: int = source_image.get_width()
	var search_end: int = int(round(float(image_height) * 0.18))

	for row in range(maxi(1, int(round(float(image_height) * 0.01))), search_end):
		var run := _find_centre_transparent_run(
			source_image,
			row,
			centre_x,
			x_min,
			x_max,
			search_radius
		)
		if run.x < 0:
			continue
		var width_ratio: float = float(run.y - run.x + 1) / float(image_width)
		if width_ratio < 0.035 or width_ratio > 0.32:
			continue
		_mouth_y_ratio = float(row) / float(image_height)
		_mouth_width_ratio = width_ratio
		return



func _window_bounds_at(y_ratio: float) -> Vector2:
	if _window_profile.is_empty():
		return Vector2.ZERO
	var profile_count: int = _window_profile.size()
	var first: Vector3 = _window_profile[0]
	if y_ratio <= first.x:
		return Vector2(first.y, first.z)
	var last: Vector3 = _window_profile[profile_count - 1]
	if y_ratio >= last.x:
		return Vector2(last.y, last.z)

	# Profile samples are generated at nearly uniform vertical intervals.
	# Estimate the lower sample directly, then correct the bracket against the
	# actual profile values. This preserves the exact interpolation segment
	# while avoiding a binary search for every point in every animated band.
	var profile_span: float = maxf(0.000001, last.x - first.x)
	var normalized_position: float = clampf(
		(y_ratio - first.x) / profile_span,
		0.0,
		1.0
	)
	var low_index: int = clampi(
		floori(normalized_position * float(profile_count - 1)),
		0,
		profile_count - 2
	)
	if _window_profile[low_index].x > y_ratio:
		while low_index > 0 and _window_profile[low_index].x > y_ratio:
			low_index -= 1
	else:
		while (
			low_index < profile_count - 2
			and _window_profile[low_index + 1].x <= y_ratio
		):
			low_index += 1

	first = _window_profile[low_index]
	last = _window_profile[low_index + 1]
	var span: float = maxf(0.000001, last.x - first.x)
	var weight: float = clampf((y_ratio - first.x) / span, 0.0, 1.0)
	return Vector2(
		lerpf(first.y, last.y, weight),
		lerpf(first.z, last.z, weight)
	)



func _get_pour_outlet_local(rect: Rect2) -> Vector2:
	# Place the origin in the front half of the aperture, not at the gravity-low
	# side edge of the mouth. The foreground lip overlays the stream as it exits.
	return Vector2(
		rect.get_center().x,
		rect.position.y + rect.size.y * _mouth_y_ratio + 1.0
	)



func get_pour_outlet_position_in_parent() -> Vector2:
	var rect := _get_vessel_rect()
	return position + get_point_local_for_pose(
		_get_pour_outlet_local(rect),
		Vector2(_lift, _tilt),
		_draw_scale
	)



func _get_visible_liquid_layer_count() -> int:
	if _visual_contents.is_empty() or _liquid_level <= 0.001:
		return 0

	var full_layers: int = floori(_liquid_level)
	var partial_amount: float = _liquid_level - float(full_layers)
	var visible_layers: int = full_layers
	# Don't promote a sub-2 px sliver to the active colour surface. Keeping
	# the previous layer exposed avoids a one-frame gap at integer handoffs.
	if partial_amount >= LIQUID_LAYER_REVEAL_MIN_AMOUNT:
		visible_layers += 1
	return mini(visible_layers, _visual_contents.size())



func _draw_surface_bubble_activity(rect: Rect2) -> void:
	var visible_layers: int = _get_visible_liquid_layer_count()
	if _liquid_level <= 0.02 or visible_layers <= 0 or _cached_liquid_bands.is_empty():
		return

	const EVENT_PERIOD := 8.4
	const EVENT_DURATION := 1.15
	const EVENT_COUNT := 2
	var top_band: Dictionary = _cached_liquid_bands.back()
	var surface_center: Vector2 = top_band["surface_center"]
	var surface_tangent: Vector2 = top_band["surface_tangent"]
	var surface_normal: Vector2 = top_band["surface_normal"]
	var surface_half_width: float = float(top_band["surface_radius_x"])
	if surface_half_width <= 4.0:
		return

	var top_index: int = clampi(visible_layers - 1, 0, _visual_contents.size() - 1)
	var visible_level: float = minf(_liquid_level, float(visible_layers))
	var top_amount: float = clampf(visible_level - float(top_index), 0.0, 1.0)
	var appearance_alpha: float = smoothstep(0.0, LIQUID_APPEARANCE_FADE_LEVEL, top_amount)
	if appearance_alpha <= 0.08:
		return

	var liquid_color: Color = _palette.get(
		String(_visual_contents[top_index]),
		Color(0.45, 0.78, 0.75, 1.0)
	)
	var pickup_blend: float = smoothstep(0.18, 0.42, _surface_activity)
	var movement_blend: float = smoothstep(0.42, 0.82, _surface_activity)
	var wave_strength: float = lerpf(1.20, 1.30, pickup_blend)
	wave_strength = lerpf(wave_strength, 1.75, movement_blend)

	for event_index in range(EVENT_COUNT):
		var event_phase: float = fposmod(
			_wave_time
			+ float(vial_index) * 1.71
			+ float(event_index) * EVENT_PERIOD * 0.5
			+ 1.35,
			EVENT_PERIOD
		)
		if event_phase > EVENT_DURATION:
			continue

		var progress: float = event_phase / EVENT_DURATION
		var side: float = -1.0 if event_index == 0 else 1.0
		var x_norm: float = side * (0.27 + 0.035 * float(vial_index % 3))
		x_norm += sin(_wave_time * 0.22 + float(vial_index)) * 0.025
		var surface_wave: float = _get_liquid_surface_wave(x_norm) * wave_strength
		var centre := (
			surface_center
			+ surface_tangent * (x_norm * surface_half_width)
			+ surface_normal * surface_wave
		)

		if progress < 0.52:
			var swell: float = smoothstep(0.0, 0.46, progress)
			var bubble_radius: float = lerpf(0.95, 2.75, swell)
			var bubble_fade: float = 1.0 - smoothstep(0.34, 0.52, progress)
			var bubble_centre: Vector2 = centre - surface_normal * bubble_radius * 0.20
			var bubble_tint: Color = liquid_color.lerp(
				Color(0.92, 1.0, 0.97, 1.0),
				0.46
			)
			draw_circle(
				bubble_centre,
				bubble_radius * 2.0,
				Color(bubble_tint.r, bubble_tint.g, bubble_tint.b, 0.14 * bubble_fade)
			)
			draw_circle(
				bubble_centre,
				bubble_radius,
				Color(bubble_tint.r, bubble_tint.g, bubble_tint.b, 0.66 * bubble_fade)
			)
			draw_arc(
				bubble_centre - surface_normal * 0.25,
				bubble_radius * 0.74,
				PI * 1.12,
				PI * 1.88,
				10,
				Color(0.96, 1.0, 0.96, 0.70 * bubble_fade),
				0.9,
				true
			)
		else:
			var pop_progress: float = (progress - 0.52) / 0.48
			var ripple_radius: float = lerpf(2.5, 8.5, pop_progress)
			var ripple_alpha: float = 0.30 * (1.0 - smoothstep(0.25, 1.0, pop_progress))
			var ripple_points := PackedVector2Array()
			const RIPPLE_SEGMENTS := 20
			for point_index in range(RIPPLE_SEGMENTS + 1):
				var angle: float = TAU * float(point_index) / float(RIPPLE_SEGMENTS)
				ripple_points.append(
					centre
					+ surface_tangent * (cos(angle) * ripple_radius)
					+ surface_normal * (sin(angle) * ripple_radius * 0.28)
				)
			draw_polyline(
				ripple_points,
				Color(
					liquid_color.r,
					liquid_color.g,
					liquid_color.b,
					ripple_alpha * appearance_alpha
				),
				1.05,
				true
			)



func _rebuild_cached_liquid_geometry(rect: Rect2) -> void:
	var rect_changed: bool = rect != _cached_liquid_rect
	_cached_liquid_bands.clear()
	_cached_liquid_tilt = _tilt
	_liquid_geometry_dirty = false

	if _window_profile.size() < 8 or _visual_contents.is_empty() or _liquid_level <= 0.001:
		_cached_liquid_rect = rect
		return

	if rect_changed or _cached_chamber_polygon.is_empty():
		_cached_chamber_polygon = _build_liquid_chamber_polygon(rect)
	if _cached_chamber_polygon.size() < 8:
		_cached_liquid_rect = rect
		return

	_cached_liquid_rect = rect
	var gravity_frame: Dictionary = _get_liquid_gravity_frame(rect, _tilt)
	_cached_pour_wall_profile.clear()
	if (
		ENABLE_POUR_BOUNDARY_TAPER
		and _pour_visual_weight > 0.001
		and absf(_tilt) >= deg_to_rad(30.0)
	):
		_cached_pour_wall_profile = _build_pour_wall_profile(rect, gravity_frame)
	var boundary_offsets: Dictionary = {}
	var visible_layers: int = _get_visible_liquid_layer_count()
	var layer_index: int = 0

	# Every unique adjacent essence is a band in one shared partition.
	# Each interface is reused by both neighbouring colours.
	while layer_index < visible_layers:
		var group_start: int = layer_index
		var essence: String = String(_visual_contents[group_start])
		var liquid_color: Color = _palette.get(
			essence,
			Color(0.45, 0.78, 0.75, 1.0)
		)
		var group_end: int = group_start + 1
		while group_end < visible_layers:
			var next_essence: String = String(_visual_contents[group_end])
			var next_color: Color = _palette.get(
				next_essence,
				Color(0.45, 0.78, 0.75, 1.0)
			)
			if not _same_liquid_colour(liquid_color, next_color):
				break
			group_end += 1

		var bottom_units: float = float(group_start)
		var top_units: float = minf(float(group_end), _liquid_level)
		var visible_amount: float = top_units - bottom_units
		if visible_amount > 0.001:
			var appearance_color: Color = liquid_color
			if not _liquid_level_is_draining:
				appearance_color.a *= smoothstep(
					0.0,
					LIQUID_APPEARANCE_FADE_LEVEL,
					visible_amount
				)
			var is_top_group: bool = group_end >= visible_layers
			var bands: Array[Dictionary] = _build_cached_liquid_band(
				rect,
				_cached_chamber_polygon,
				_cached_chamber_polygon,
				gravity_frame,
				boundary_offsets,
				boundary_offsets,
				bottom_units,
				top_units,
				appearance_color,
				is_top_group
			)
			if not bands.is_empty():
				_cached_liquid_bands.append_array(bands)

		layer_index = group_end



func _same_liquid_colour(first: Color, second: Color) -> bool:
	return (
		absf(first.r - second.r) <= 0.002
		and absf(first.g - second.g) <= 0.002
		and absf(first.b - second.b) <= 0.002
		and absf(first.a - second.a) <= 0.002
	)



func _build_liquid_foot_inset_clip_polygon(
	rect: Rect2,
	inner_floor_points: PackedVector2Array
) -> PackedVector2Array:
	var clip_polygon := PackedVector2Array()
	if inner_floor_points.size() < 2:
		return clip_polygon
	var margin: float = maxf(rect.size.length() * 2.5, 120.0)
	var horizontal_scale: float = rect.size.x / BOTTLE_PROFILE_ART_WIDTH
	var vertical_scale: float = rect.size.y / BOTTLE_PROFILE_ART_HEIGHT
	var left_floor_art: Vector2 = inner_floor_points[0]
	var right_floor_art: Vector2 = inner_floor_points[inner_floor_points.size() - 1]
	var left_floor_point := Vector2(
		rect.position.x + left_floor_art.x * horizontal_scale,
		rect.position.y + left_floor_art.y * vertical_scale
	)
	var right_floor_point := Vector2(
		rect.position.x + right_floor_art.x * horizontal_scale,
		rect.position.y + right_floor_art.y * vertical_scale
	)
	var left_tangent_art: Vector2 = (
		inner_floor_points[1] - inner_floor_points[0]
	).normalized()
	var right_tangent_art: Vector2 = (
		inner_floor_points[inner_floor_points.size() - 1]
		- inner_floor_points[inner_floor_points.size() - 2]
	).normalized()
	var left_tangent := Vector2(
		left_tangent_art.x * horizontal_scale,
		left_tangent_art.y * vertical_scale
	).normalized()
	var right_tangent := Vector2(
		right_tangent_art.x * horizontal_scale,
		right_tangent_art.y * vertical_scale
	).normalized()
	var left_extension: Vector2 = left_floor_point - left_tangent * margin
	var right_extension: Vector2 = right_floor_point + right_tangent * margin

	# Keep the area above the complete inset lower-foot contour. Its endpoint
	# tangents continue smoothly into the side walls without a flat cutoff.
	clip_polygon.append(Vector2(
		rect.position.x - margin,
		rect.position.y - margin
	))
	clip_polygon.append(Vector2(
		rect.end.x + margin,
		rect.position.y - margin
	))
	clip_polygon.append(right_extension)
	for sample_index in range(LIQUID_FLOOR_SAMPLES, -1, -1):
		var floor_t: float = float(sample_index) / float(LIQUID_FLOOR_SAMPLES)
		var floor_point: Vector2 = _get_bottle_inner_floor_curve_point(
			floor_t,
			inner_floor_points
		)
		clip_polygon.append(Vector2(
			rect.position.x + floor_point.x * horizontal_scale,
			rect.position.y + floor_point.y * vertical_scale
		))
	clip_polygon.append(left_extension)
	return _sanitize_liquid_polygon(clip_polygon)



func _offset_liquid_wall_profile(
	wall_points: PackedVector2Array,
	inset_pixels: float,
	is_left_wall: bool
) -> PackedVector2Array:
	var offset_points := PackedVector2Array()
	var point_count: int = wall_points.size()
	if point_count < 2:
		return wall_points

	for point_index in range(point_count):
		var previous_index: int = maxi(0, point_index - 1)
		var next_index: int = mini(point_index + 1, point_count - 1)
		var tangent: Vector2 = (
			wall_points[next_index] - wall_points[previous_index]
		)
		if tangent.length_squared() <= 0.000001:
			offset_points.append(wall_points[point_index])
			continue

		tangent = tangent.normalized()
		var inward_normal: Vector2
		if is_left_wall:
			inward_normal = Vector2(tangent.y, -tangent.x)
		else:
			inward_normal = Vector2(-tangent.y, tangent.x)

		offset_points.append(
			wall_points[point_index] + inward_normal * inset_pixels
		)

	return offset_points



func _build_liquid_chamber_polygon(
	rect: Rect2,
	top_ratio: float = BOTTLE_BODY_TOP_RATIO
) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	var left_wall := PackedVector2Array()
	var right_wall := PackedVector2Array()
	# One continuous chamber follows the actual inner glass from mouth to base.
	# The coordinated layer partition, not a neck mask, controls colour placement.
	var top_y: float = rect.position.y + rect.size.y * top_ratio
	var bottom_y: float = rect.position.y + rect.size.y * _window_bottom_ratio
	# Sample the complete outer foot once, then derive the inset chamber
	# floor and separator profile from the exact same source contour.
	var outer_foot_points: PackedVector2Array = _build_bottle_lower_foot_contour_points()
	var inner_floor_points: PackedVector2Array = _build_bottle_inner_floor_curve_points(
		outer_foot_points
	)
	var inset_floor_start: Vector2 = inner_floor_points[0]
	var deepest_floor_y: float = -INF
	for inner_floor_point in inner_floor_points:
		deepest_floor_y = maxf(deepest_floor_y, inner_floor_point.y)
	_cached_liquid_bottom_y = (
		rect.position.y
		+ inset_floor_start.y * rect.size.y / BOTTLE_PROFILE_ART_HEIGHT
	)
	var inner_floor_depth_art: float = maxf(
		0.001,
		deepest_floor_y - inset_floor_start.y
	)
	_cached_liquid_floor_depth = (
		inner_floor_depth_art
		* rect.size.y
		/ BOTTLE_PROFILE_ART_HEIGHT
	)

	# Keep the exposed top meniscus on its original shallow central-floor
	# depth. Only the bottom chamber edge adopts the complete inset contour.
	var outer_floor_start: Vector2 = _get_bottle_floor_curve_point(0.0)
	var outer_floor_centre: Vector2 = _get_bottle_floor_curve_point(0.5)
	var authored_floor_rise: float = maxf(
		0.0,
		outer_floor_centre.y - outer_floor_start.y
	)
	_cached_liquid_surface_curve_depth = (
		authored_floor_rise
		* LIQUID_INNER_FLOOR_CURVE_DEPTH_RATIO
		* rect.size.y
		/ BOTTLE_PROFILE_ART_HEIGHT
	)

	# Build the separator profile from the same complete lower bottle outline
	# that generated the inset bottom edge, keeping all three sections aligned.
	var left_foot_start: Vector2 = outer_foot_points[0]
	var right_foot_end: Vector2 = outer_foot_points[outer_foot_points.size() - 1]
	var foot_side_y: float = (left_foot_start.y + right_foot_end.y) * 0.5
	var foot_centre_y: float = outer_foot_points[int(LIQUID_BOUNDARY_SAMPLES / 2)].y
	var full_foot_depth_art: float = maxf(0.001, foot_centre_y - foot_side_y)
	_cached_full_foot_boundary_depth = (
		full_foot_depth_art
		* rect.size.y
		/ BOTTLE_PROFILE_ART_HEIGHT
	)
	_cached_full_foot_boundary_profile.resize(LIQUID_BOUNDARY_SAMPLES + 1)
	for profile_index in range(LIQUID_BOUNDARY_SAMPLES + 1):
		var profile_point: Vector2 = outer_foot_points[profile_index]
		_cached_full_foot_boundary_profile[profile_index] = clampf(
			(profile_point.y - foot_side_y) / full_foot_depth_art,
			0.0,
			1.0
		)

	for sample_index in range(LIQUID_CHAMBER_SIDE_SAMPLES + 1):
		var t: float = float(sample_index) / float(LIQUID_CHAMBER_SIDE_SAMPLES)
		var y: float = lerpf(top_y, bottom_y, t)
		var y_ratio: float = clampf(
			(y - rect.position.y) / rect.size.y,
			top_ratio,
			_window_bottom_ratio
		)
		var bounds: Vector2 = _window_bounds_at(y_ratio)
		var left_x: float = rect.position.x + rect.size.x * bounds.x
		var right_x: float = rect.position.x + rect.size.x * bounds.y
		left_wall.append(Vector2(left_x, y))
		right_wall.append(Vector2(right_x, y))

	# Offset each sampled wall independently along its local inward normal.
	# A vertical wall therefore receives an exact horizontal shift, while the
	# shoulders and lower side transitions follow their own tangent direction.
	left_wall = _offset_liquid_wall_profile(
		left_wall,
		LIQUID_GLASS_CLEARANCE_PIXELS,
		true
	)
	right_wall = _offset_liquid_wall_profile(
		right_wall,
		LIQUID_GLASS_CLEARANCE_PIXELS,
		false
	)

	for point in left_wall:
		polygon.append(point)

	# Continue around the exact authored bottle-floor Bezier instead of
	# generating an unrelated sine bowl between the wall endpoints.
	for sample_index in range(1, LIQUID_FLOOR_SAMPLES + 1):
		var floor_t: float = float(sample_index) / float(LIQUID_FLOOR_SAMPLES)
		var floor_point: Vector2 = _get_bottle_floor_curve_point(floor_t)
		polygon.append(Vector2(
			rect.position.x + rect.size.x * floor_point.x / BOTTLE_PROFILE_ART_WIDTH,
			rect.position.y + rect.size.y * floor_point.y / BOTTLE_PROFILE_ART_HEIGHT
		))

	for sample_index in range(LIQUID_CHAMBER_SIDE_SAMPLES - 1, -1, -1):
		polygon.append(right_wall[sample_index])

	# The chamber boundary is already inset by the explicit wall offsets above.
	# Sanitize its sampled outline without running a whole-polygon erosion pass.
	var safe_polygon: PackedVector2Array = _sanitize_liquid_polygon(polygon)
	if safe_polygon.size() < 8:
		push_warning("Vial renderer: unable to build the inward-offset liquid chamber.")
		return PackedVector2Array()

	var foot_clip_polygon: PackedVector2Array = _build_liquid_foot_inset_clip_polygon(
		rect,
		inner_floor_points
	)
	if foot_clip_polygon.size() >= 4:
		var foot_clipped_polygons: Array = Geometry2D.intersect_polygons(
			safe_polygon,
			foot_clip_polygon
		)
		var foot_safe_polygon := PackedVector2Array()
		var foot_greatest_area: float = 0.0
		for foot_value in foot_clipped_polygons:
			var foot_candidate: PackedVector2Array = _sanitize_liquid_polygon(foot_value)
			if foot_candidate.size() < 8:
				continue
			var foot_candidate_area: float = _polygon_area(foot_candidate)
			if foot_candidate_area > foot_greatest_area:
				foot_greatest_area = foot_candidate_area
				foot_safe_polygon = foot_candidate
		if not foot_safe_polygon.is_empty():
			return foot_safe_polygon
		push_warning("Vial renderer: bottom-foot inset clipping failed; retaining the wall-inset chamber.")
	else:
		push_warning("Vial renderer: bottom-foot inset boundary could not be built; retaining the wall-inset chamber.")
	return safe_polygon



func _get_pour_boundary_sample_distance(
	rect: Rect2,
	frame: Dictionary,
	sample_index: int
) -> float:
	var tangent_span: float = float(frame["tangent_span"])
	var margin: float = maxf(rect.size.length() * 2.5, 120.0)
	var extended_span: float = tangent_span + margin
	return lerpf(
		-extended_span,
		extended_span,
		float(sample_index) / float(LIQUID_BOUNDARY_SAMPLES)
	)



func _build_pour_wall_profile(
	rect: Rect2,
	frame: Dictionary
) -> PackedVector2Array:
	var profile := PackedVector2Array()
	for sample_index in range(LIQUID_BOUNDARY_SAMPLES + 1):
		var tangent_distance: float = _get_pour_boundary_sample_distance(
			rect,
			frame,
			sample_index
		)
		var wall_offset: float = _get_lower_inner_wall_normal_offset(
			frame,
			tangent_distance
		)
		profile.append(Vector2(tangent_distance, wall_offset))

	return profile



func _get_lower_inner_wall_normal_offset(
	frame: Dictionary,
	tangent_distance: float
) -> float:
	var centre: Vector2 = frame["centre"]
	var tangent: Vector2 = frame["tangent"]
	var normal: Vector2 = frame["normal"]
	var greatest_normal_offset: float = -1.0e20

	for edge_index in range(_cached_chamber_polygon.size()):
		var first: Vector2 = _cached_chamber_polygon[edge_index]
		var second: Vector2 = _cached_chamber_polygon[
			(edge_index + 1) % _cached_chamber_polygon.size()
		]
		var first_tangent: float = (first - centre).dot(tangent)
		var second_tangent: float = (second - centre).dot(tangent)
		var first_normal: float = (first - centre).dot(normal)
		var second_normal: float = (second - centre).dot(normal)

		var tangent_delta: float = second_tangent - first_tangent
		if absf(tangent_delta) <= 0.0001:
			if absf(tangent_distance - first_tangent) <= 0.75:
				greatest_normal_offset = maxf(
					greatest_normal_offset,
					maxf(first_normal, second_normal)
				)
			continue

		var edge_min: float = minf(first_tangent, second_tangent)
		var edge_max: float = maxf(first_tangent, second_tangent)
		if tangent_distance < edge_min - 0.001 or tangent_distance > edge_max + 0.001:
			continue

		var edge_weight: float = clampf(
			(tangent_distance - first_tangent) / tangent_delta,
			0.0,
			1.0
		)
		var wall_point: Vector2 = first.lerp(second, edge_weight)
		greatest_normal_offset = maxf(
			greatest_normal_offset,
			(wall_point - centre).dot(normal)
		)

	return greatest_normal_offset



func _get_pouring_taper_progress(
	rect: Rect2,
	frame: Dictionary,
	tangent_distance: float
) -> float:
	var mouth_direction: float = 1.0 if sin(_tilt) >= 0.0 else -1.0
	var centre: Vector2 = frame["centre"]
	var tangent: Vector2 = frame["tangent"]
	var tangent_span: float = float(frame["tangent_span"])
	var mouth_center := Vector2(
		rect.get_center().x,
		rect.position.y + rect.size.y * _mouth_y_ratio
	)
	var mouth_distance: float = (
		(mouth_center - centre).dot(tangent) * mouth_direction
	)
	var shoulder_distance: float = tangent_span * POUR_CHANNEL_SHOULDER_START
	var mouth_end_distance: float = maxf(
		shoulder_distance + 8.0,
		mouth_distance
	)
	var current_distance: float = tangent_distance * mouth_direction
	return smoothstep(
		shoulder_distance,
		mouth_end_distance,
		current_distance
	)



func _get_liquid_gravity_frame(rect: Rect2, angle: float) -> Dictionary:
	var tangent := Vector2(cos(angle), -sin(angle))
	var normal := Vector2(sin(angle), cos(angle))
	var tangent_span: float = (
		absf(tangent.x) * rect.size.x * 0.5
		+ absf(tangent.y) * rect.size.y * 0.5
		+ 8.0
	)
	return {
		"centre": rect.get_center(),
		"tangent": tangent,
		"normal": normal,
		"tangent_span": tangent_span
	}



func _build_gravity_half_plane(
	rect: Rect2,
	frame: Dictionary,
	offset: float,
	keep_below: bool,
	curve_depth: float,
	pour_channel_weight: float = 0.0,
	pour_wall_clearance: float = 0.0,
	boundary_tangent_range: Vector2 = Vector2.ZERO
) -> PackedVector2Array:
	var centre: Vector2 = frame["centre"]
	var tangent: Vector2 = frame["tangent"]
	var normal: Vector2 = frame["normal"]
	var tangent_span: float = float(frame["tangent_span"])
	var margin: float = maxf(rect.size.length() * 2.5, 120.0)
	var boundary := PackedVector2Array()

	for sample_index in range(LIQUID_BOUNDARY_SAMPLES + 1):
		var tangent_distance: float = _get_pour_boundary_sample_distance(
			rect,
			frame,
			sample_index
		)
		var normalized_distance: float = tangent_distance / tangent_span
		if boundary_tangent_range.y - boundary_tangent_range.x > 1.0:
			var contact_midpoint: float = (
				boundary_tangent_range.x + boundary_tangent_range.y
			) * 0.5
			var contact_half_span: float = maxf(
				1.0,
				(boundary_tangent_range.y - boundary_tangent_range.x) * 0.5
			)
			normalized_distance = (
				tangent_distance - contact_midpoint
			) / contact_half_span
		var curve: float = _get_liquid_boundary_curve_offset(
			normalized_distance,
			curve_depth
		)
		var normal_offset: float = offset + curve

		if (
			pour_channel_weight > 0.001
			and pour_wall_clearance > 0.0
			and _cached_pour_wall_profile.size() == LIQUID_BOUNDARY_SAMPLES + 1
		):
			var wall_offset: float = _cached_pour_wall_profile[sample_index].y
			if wall_offset > -1.0e19:
				var taper_progress: float = _get_pouring_taper_progress(
					rect,
					frame,
					tangent_distance
				)
				# Remain just inside the inner wall to avoid coincident polygon
				# edges; lower colour opacity handles the final disappearance.
				var target_wall_offset: float = wall_offset - pour_wall_clearance
				normal_offset = lerpf(
					normal_offset,
					target_wall_offset,
					taper_progress * pour_channel_weight
				)

		boundary.append(
			centre
			+ tangent * tangent_distance
			+ normal * normal_offset
		)

	var half_plane := PackedVector2Array()
	if keep_below:
		for point in boundary:
			half_plane.append(point)
		half_plane.append(boundary[boundary.size() - 1] + normal * margin * 2.0)
		half_plane.append(boundary[0] + normal * margin * 2.0)
	else:
		for index in range(boundary.size() - 1, -1, -1):
			half_plane.append(boundary[index])
		half_plane.append(boundary[0] - normal * margin * 2.0)
		half_plane.append(boundary[boundary.size() - 1] - normal * margin * 2.0)

	return half_plane



func _polygon_area(polygon: PackedVector2Array) -> float:
	if polygon.size() < 3:
		return 0.0
	var twice_area: float = 0.0
	for index in range(polygon.size()):
		var first: Vector2 = polygon[index]
		var second: Vector2 = polygon[(index + 1) % polygon.size()]
		twice_area += first.x * second.y - second.x * first.y
	return absf(twice_area) * 0.5



func _polygons_area(polygons: Array) -> float:
	var total_area: float = 0.0
	for item in polygons:
		var polygon: PackedVector2Array = item
		total_area += _polygon_area(polygon)
	return total_area



func _sanitize_liquid_polygon(source_polygon: PackedVector2Array) -> PackedVector2Array:
	var cleaned := PackedVector2Array()
	const DUPLICATE_DISTANCE_SQUARED := 0.0004

	for point in source_polygon:
		if (
			cleaned.is_empty()
			or point.distance_squared_to(cleaned[cleaned.size() - 1])
				> DUPLICATE_DISTANCE_SQUARED
		):
			cleaned.append(point)

	if (
		cleaned.size() > 2
		and cleaned[0].distance_squared_to(cleaned[cleaned.size() - 1])
			<= DUPLICATE_DISTANCE_SQUARED
	):
		cleaned.remove_at(cleaned.size() - 1)

	# Remove zero-length and forward-collinear edges left by polygon clipping.
	var changed: bool = true
	var remaining_passes: int = cleaned.size() * 2
	while changed and cleaned.size() >= 3 and remaining_passes > 0:
		changed = false
		remaining_passes -= 1
		for index in range(cleaned.size()):
			var previous: Vector2 = cleaned[(index - 1 + cleaned.size()) % cleaned.size()]
			var current: Vector2 = cleaned[index]
			var following: Vector2 = cleaned[(index + 1) % cleaned.size()]
			var incoming: Vector2 = current - previous
			var outgoing: Vector2 = following - current
			if (
				incoming.length_squared() <= DUPLICATE_DISTANCE_SQUARED
				or outgoing.length_squared() <= DUPLICATE_DISTANCE_SQUARED
			):
				cleaned.remove_at(index)
				changed = true
				break
			var cross_magnitude: float = absf(incoming.cross(outgoing))
			var collinear_tolerance: float = maxf(
				0.0001,
				incoming.length() * outgoing.length() * 0.00001
			)
			if cross_magnitude <= collinear_tolerance and incoming.dot(outgoing) >= 0.0:
				cleaned.remove_at(index)
				changed = true
				break

	if cleaned.size() < 3 or _polygon_area(cleaned) <= 0.05:
		return PackedVector2Array()
	return cleaned



func _draw_triangulated_liquid_polygon(
	polygon: PackedVector2Array,
	vertex_colors: PackedColorArray
) -> void:
	if polygon.size() < 3 or vertex_colors.size() != polygon.size():
		return

	# Submit the whole vertex-coloured polygon in one CanvasItem draw command.
	# Godot handles the triangulation internally, avoiding a GDScript loop and
	# one draw_primitive() submission for every generated triangle.
	draw_polygon(polygon, vertex_colors)


func _draw_triangulated_solid_liquid_polygon(
	polygon: PackedVector2Array,
	color: Color
) -> void:
	var vertex_colors := PackedColorArray()
	for _point in polygon:
		vertex_colors.append(color)
	_draw_triangulated_liquid_polygon(polygon, vertex_colors)



func _valid_liquid_polygons(polygons: Array) -> Array[PackedVector2Array]:
	# Keep clipping/sanitation here, but defer triangulation until the final
	# mesh append. The mesh builder already rejects empty or invalid triangles,
	# so triangulating here would repeat the same work for every emitted band.
	var valid_polygons: Array[PackedVector2Array] = []
	for polygon_value in polygons:
		var polygon: PackedVector2Array = _sanitize_liquid_polygon(polygon_value)
		if polygon.size() < 3:
			continue
		valid_polygons.append(polygon)
	return valid_polygons



func _get_pouring_boundary_weight(fill_units: float) -> float:
	if (
		not ENABLE_POUR_BOUNDARY_TAPER
		or _pour_visual_weight <= 0.001
		or absf(_tilt) < deg_to_rad(30.0)
	):
		return 0.0

	# Internal interfaces retain their fixed integer boundary. Once that same
	# interface becomes the exposed surface, follow the live fill level but
	# keep its boundary index stable until the next colour is revealed.
	var is_exposed_surface: bool = absf(fill_units - _liquid_level) <= 0.001
	var boundary_index: int = ceili(fill_units) if is_exposed_surface else roundi(fill_units)
	if (
		not is_exposed_surface
		and absf(fill_units - float(boundary_index)) > 0.001
	):
		return 0.0

	var visible_layers: int = _get_visible_liquid_layer_count()
	if boundary_index <= 0 or boundary_index >= _visual_contents.size():
		return 0.0
	if boundary_index > visible_layers:
		return 0.0
	# An internal boundary stops being internal at the layer handoff. The
	# exposed-surface case above keeps it shaped continuously on the new top.
	if not is_exposed_surface and boundary_index >= visible_layers:
		return 0.0

	# Only real boundaries between differently coloured groups converge.
	var lower_color: Color = _palette.get(
		String(_visual_contents[boundary_index - 1]),
		Color(0.45, 0.78, 0.75, 1.0)
	)
	var upper_color: Color = _palette.get(
		String(_visual_contents[boundary_index]),
		Color(0.45, 0.78, 0.75, 1.0)
	)
	if _same_liquid_colour(lower_color, upper_color):
		return 0.0

	var angle_weight: float = smoothstep(
		deg_to_rad(30.0),
		deg_to_rad(78.0),
		absf(_tilt)
	)
	return angle_weight * _pour_visual_weight



func _get_pouring_boundary_clearance(fill_units: float) -> float:
	var is_exposed_surface: bool = absf(fill_units - _liquid_level) <= 0.001
	var boundary_index: int = ceili(fill_units) if is_exposed_surface else roundi(fill_units)
	if (
		(not is_exposed_surface and absf(fill_units - float(boundary_index)) > 0.001)
		or _get_pouring_boundary_weight(fill_units) <= 0.001
	):
		return 0.0
	return (
		POUR_WALL_CLEARANCE_BASE
		+ float(boundary_index - 1) * POUR_WALL_CLEARANCE_STEP
	)



func _get_reference_liquid_area(
	rect: Rect2,
	chamber_polygon: PackedVector2Array,
	fill_units: float,
	curve_depth: float
) -> float:
	if fill_units <= 0.0 or chamber_polygon.size() < 3:
		return 0.0

	# The reference-volume plane is always upright. Only the chamber's
	# horizontal bounds matter; the inherited helper unnecessarily samples a
	# much wider off-screen span with the same curved boundary.
	var frame: Dictionary = _get_liquid_gravity_frame(rect, 0.0)
	var centre: Vector2 = frame["centre"]
	var tangent: Vector2 = frame["tangent"]
	var normal: Vector2 = frame["normal"]
	var bottom_y: float = _cached_liquid_bottom_y
	var top_y: float = rect.position.y + rect.size.y * _window_top_ratio
	var effective_bottom_y: float = bottom_y + _cached_liquid_floor_depth
	var reference_y: float = effective_bottom_y - (
		(effective_bottom_y - top_y) * fill_units / float(CAPACITY)
	)
	var offset: float = reference_y - centre.y - curve_depth

	var min_x: float = INF
	var max_x: float = -INF
	for point in chamber_polygon:
		min_x = minf(min_x, point.x)
		max_x = maxf(max_x, point.x)

	# Extend just beyond the chamber so the half-plane's closing edges cannot
	# intersect it. Normalize the foot profile to the actual chamber contacts,
	# matching the gravity-frame boundary used by the visible liquid bands.
	const HORIZONTAL_MARGIN := 8.0
	var left_x: float = min_x - HORIZONTAL_MARGIN
	var right_x: float = max_x + HORIZONTAL_MARGIN
	var chamber_midpoint_x: float = (min_x + max_x) * 0.5
	var chamber_half_span: float = maxf(1.0, (max_x - min_x) * 0.5)
	var boundary := PackedVector2Array()
	for sample_index in range(REFERENCE_AREA_CURVE_SAMPLES + 1):
		var tangent_distance: float = lerpf(
			left_x - centre.x,
			right_x - centre.x,
			float(sample_index) / float(REFERENCE_AREA_CURVE_SAMPLES)
		)
		var normalized_distance: float = (
			centre.x + tangent_distance - chamber_midpoint_x
		) / chamber_half_span
		var curve: float = _get_liquid_boundary_curve_offset(
			normalized_distance,
			curve_depth
		)
		boundary.append(
			centre
			+ tangent * tangent_distance
			+ normal * (offset + curve)
		)

	var half_plane := PackedVector2Array()
	for point in boundary:
		half_plane.append(point)
	var vertical_margin: float = maxf(rect.size.length() * 2.5, 120.0)
	half_plane.append(boundary[boundary.size() - 1] + normal * vertical_margin * 2.0)
	half_plane.append(boundary[0] + normal * vertical_margin * 2.0)

	return _polygons_area(Geometry2D.intersect_polygons(chamber_polygon, half_plane))



func _get_gravity_boundary_offset(
	rect: Rect2,
	chamber_polygon: PackedVector2Array,
	frame: Dictionary,
	fill_units: float,
	curve_depth: float,
	pour_channel_weight: float = 0.0,
	pour_wall_clearance: float = 0.0
) -> float:
	var is_moving_top_surface: bool = (
		absf(fill_units - _liquid_level) <= 0.001
		and absf(fill_units - roundf(fill_units)) > 0.0001
	)
	if not is_moving_top_surface or absf(_tilt) < 0.0005:
		return _get_cached_gravity_boundary_offset(
			rect,
			chamber_polygon,
			frame,
			fill_units,
			curve_depth,
			pour_channel_weight,
			pour_wall_clearance
		)

	_ensure_precomputed_geometry_cache(rect)
	if not _active_surface_solver_context_matches(
		rect,
		curve_depth,
		pour_channel_weight,
		pour_wall_clearance
	):
		_active_surface_solver_samples.clear()
		_set_active_surface_solver_context(
			rect,
			curve_depth,
			pour_channel_weight,
			pour_wall_clearance
		)

	var target_area: float = _get_reference_liquid_area(
		rect,
		chamber_polygon,
		fill_units,
		curve_depth
	)
	var centre: Vector2 = frame["centre"]
	var normal: Vector2 = frame["normal"]
	var margin: float = maxf(rect.size.length() * 2.5, 120.0)
	var min_projection: float = INF
	var max_projection: float = -INF
	for point in chamber_polygon:
		var projection: float = (point - centre).dot(normal)
		min_projection = minf(min_projection, projection)
		max_projection = maxf(max_projection, projection)
	var min_offset: float = min_projection - curve_depth - margin
	var max_offset: float = max_projection + margin
	var area_tolerance: float = maxf(3.0, _polygon_area(chamber_polygon) * 0.0001)

	if _active_surface_solver_samples.size() >= 2:
		var first_sample: Dictionary = _active_surface_solver_samples[0]
		var second_sample: Dictionary = _active_surface_solver_samples[1]
		var candidate: float = _get_active_surface_secant_offset(
			first_sample,
			second_sample,
			target_area,
			min_offset,
			max_offset
		)
		if candidate < 1.0e20:
			var candidate_area: float = _get_gravity_boundary_area(
				rect,
				chamber_polygon,
				frame,
				candidate,
				curve_depth,
				pour_channel_weight,
				pour_wall_clearance
			)
			if absf(candidate_area - target_area) <= area_tolerance:
				var retained_sample: Dictionary = _get_opposite_surface_solver_sample(
					target_area,
					candidate_area,
					first_sample
				)
				_store_active_surface_solver_samples(
					float(retained_sample["offset"]),
					float(retained_sample["area"]),
					candidate,
					candidate_area
				)
				return candidate

			var correction_sample: Dictionary = _get_opposite_surface_solver_sample(
				target_area,
				candidate_area,
				first_sample
			)
			var corrected_candidate: float = _get_active_surface_secant_offset(
				correction_sample,
				{"offset": candidate, "area": candidate_area},
				target_area,
				min_offset,
				max_offset
			)
			if corrected_candidate < 1.0e20:
				var corrected_area: float = _get_gravity_boundary_area(
					rect,
					chamber_polygon,
					frame,
					corrected_candidate,
					curve_depth,
					pour_channel_weight,
					pour_wall_clearance
				)
				if absf(corrected_area - target_area) <= area_tolerance:
					_store_active_surface_solver_samples(
						candidate,
						candidate_area,
						corrected_candidate,
						corrected_area
					)
					return corrected_candidate

	var solved: Dictionary = _solve_active_surface_boundary_binary(
		rect,
		chamber_polygon,
		frame,
		target_area,
		curve_depth,
		pour_channel_weight,
		pour_wall_clearance
	)
	_store_active_surface_solver_samples(
		float(solved["low_offset"]),
		float(solved["low_area"]),
		float(solved["high_offset"]),
		float(solved["high_area"])
	)
	return float(solved["offset"])



func _get_liquid_boundary_curve_depth(fill_units: float) -> float:
	# Keep the exposed top meniscus on its original shallow central-floor curve.
	# The bottommost chamber edge is clipped by the separate inset foot contour.
	if fill_units >= float(CAPACITY) - 0.0001:
		return 0.0
	return _cached_liquid_surface_curve_depth



func _get_internal_liquid_boundary_curve_depth(fill_units: float) -> float:
	if fill_units >= float(CAPACITY) - 0.0001:
		return 0.0
	# Reuse the full lower-glass contour shape, but keep its depth restrained
	# so internal separators do not inherit the entire glass-foot drop.
	return (
		_cached_full_foot_boundary_depth
		* LIQUID_INTERNAL_BOUNDARY_CURVE_DEPTH_RATIO
	)


func _get_liquid_boundary_curve_offset(
	normalized_distance: float,
	curve_depth: float
) -> float:
	# Internal boundaries use the full-width lower-glass profile. The exposed
	# top meniscus passes the shallower inner-floor depth and retains its cosine.
	var internal_foot_curve_depth: float = (
		_cached_full_foot_boundary_depth
		* LIQUID_INTERNAL_BOUNDARY_CURVE_DEPTH_RATIO
	)
	var use_full_foot_profile: bool = (
		_cached_full_foot_boundary_profile.size() >= 2
		and internal_foot_curve_depth > 0.001
		and absf(curve_depth - internal_foot_curve_depth) <= 0.001
	)
	if not use_full_foot_profile:
		var normalized_position: float = clampf(absf(normalized_distance), 0.0, 1.0)
		return curve_depth * maxf(0.0, cos(normalized_position * PI * 0.5))

	var profile_position: float = (
		clampf(normalized_distance, -1.0, 1.0) + 1.0
	) * 0.5 * float(_cached_full_foot_boundary_profile.size() - 1)
	var lower_index: int = clampi(
		floori(profile_position),
		0,
		_cached_full_foot_boundary_profile.size() - 1
	)
	var upper_index: int = mini(
		lower_index + 1,
		_cached_full_foot_boundary_profile.size() - 1
	)
	var interpolation: float = profile_position - float(lower_index)
	var profile_weight: float = lerpf(
		_cached_full_foot_boundary_profile[lower_index],
		_cached_full_foot_boundary_profile[upper_index],
		interpolation
	)
	return curve_depth * profile_weight



func _get_cached_boundary_tangent_range(
	chamber_polygon: PackedVector2Array,
	frame: Dictionary,
	fill_units: float,
	boundary_offset: float
) -> Vector2:
	# Resolve contacts in the active gravity frame. The exposed top surface
	# remains on its separate surface-range path.
	if chamber_polygon.size() < 3:
		return Vector2.ZERO

	var range_cache: Dictionary = frame.get(
		"boundary_tangent_ranges",
		{}
	)
	var cache_key: String = "%0.4f|%0.3f" % [
		fill_units,
		boundary_offset
	]
	if range_cache.has(cache_key):
		var cached_range: Vector2 = range_cache[cache_key]
		return cached_range

	var centre: Vector2 = frame["centre"]
	var tangent: Vector2 = frame["tangent"]
	var normal: Vector2 = frame["normal"]
	var first_contact: float = INF
	var last_contact: float = -INF
	const CONTACT_EPSILON := 0.001

	# A single polygon-edge pass finds where this exact gravity line meets
	# the two inner chamber walls. The same range is reused by both colours
	# sharing this interface.
	for edge_index in range(chamber_polygon.size()):
		var first_point: Vector2 = chamber_polygon[edge_index]
		var second_point: Vector2 = chamber_polygon[
			(edge_index + 1) % chamber_polygon.size()
		]
		var first_projection: float = (
			(first_point - centre).dot(normal) - boundary_offset
		)
		var second_projection: float = (
			(second_point - centre).dot(normal) - boundary_offset
		)
		var first_tangent: float = (first_point - centre).dot(tangent)
		var second_tangent: float = (second_point - centre).dot(tangent)

		if absf(first_projection) <= CONTACT_EPSILON:
			first_contact = minf(first_contact, first_tangent)
			last_contact = maxf(last_contact, first_tangent)

		if first_projection * second_projection < 0.0:
			var intersection_weight: float = (
				first_projection / (first_projection - second_projection)
			)
			var intersection_tangent: float = lerpf(
				first_tangent,
				second_tangent,
				intersection_weight
			)
			first_contact = minf(first_contact, intersection_tangent)
			last_contact = maxf(last_contact, intersection_tangent)

	var resolved_range := Vector2.ZERO
	if first_contact != INF and last_contact - first_contact > 1.0:
		resolved_range = Vector2(first_contact, last_contact)

	range_cache[cache_key] = resolved_range
	frame["boundary_tangent_ranges"] = range_cache
	return resolved_range





func _get_cached_boundary_offset(
	rect: Rect2,
	chamber_polygon: PackedVector2Array,
	frame: Dictionary,
	fill_units: float,
	curve_depth: float,
	offset_cache: Dictionary
) -> float:
	_ensure_precomputed_geometry_cache(rect)

	var pour_channel_weight: float = _get_pouring_boundary_weight(fill_units)
	var pour_wall_clearance: float = _get_pouring_boundary_clearance(fill_units)
	var local_key: String = "%0.4f|%0.3f|%0.3f" % [
		fill_units,
		pour_channel_weight,
		pour_wall_clearance
	]
	if offset_cache.has(local_key):
		return float(offset_cache[local_key])

	# Integer interfaces do not move while a colour above them drains.
	# Reuse their gravity solution until the bottle crosses a tilt bucket.
	var is_integer_boundary: bool = absf(fill_units - roundf(fill_units)) <= 0.0001
	var persistent_key: String = "%s|%0.2f" % [local_key, curve_depth]
	if is_integer_boundary and _integer_boundary_offset_cache.has(persistent_key):
		var cached_offset: float = float(_integer_boundary_offset_cache[persistent_key])
		offset_cache[local_key] = cached_offset
		return cached_offset

	var boundary_offset: float = _get_cached_boundary_offset_base(
		rect,
		chamber_polygon,
		frame,
		fill_units,
		curve_depth,
		offset_cache
	)
	if is_integer_boundary:
		_integer_boundary_offset_cache[persistent_key] = boundary_offset
	return boundary_offset



func _build_cached_liquid_band(
	rect: Rect2,
	chamber_polygon: PackedVector2Array,
	bottom_boundary_polygon: PackedVector2Array,
	frame: Dictionary,
	top_offset_cache: Dictionary,
	bottom_offset_cache: Dictionary,
	bottom_units: float,
	top_units: float,
	liquid_color: Color,
	is_surface: bool
) -> Array[Dictionary]:
	_ensure_precomputed_geometry_cache(rect)

	var is_complete_band: bool = (
		absf(bottom_units - roundf(bottom_units)) <= 0.0001
		and absf(top_units - roundf(top_units)) <= 0.0001
	)
	if not is_complete_band:
		return _build_cached_liquid_band_base(
			rect,
			chamber_polygon,
			bottom_boundary_polygon,
			frame,
			top_offset_cache,
			bottom_offset_cache,
			bottom_units,
			top_units,
			liquid_color,
			is_surface
		)

	var cache_key: String = "%d|%d|%s|%d|%0.3f" % [
		roundi(bottom_units),
		roundi(top_units),
		liquid_color.to_html(true),
		int(is_surface),
		_pour_visual_weight
	]
	if _complete_band_geometry_cache.has(cache_key):
		var cached_bands: Array[Dictionary] = _complete_band_geometry_cache[cache_key]
		return cached_bands

	var built_bands: Array[Dictionary] = _build_cached_liquid_band_base(
		rect,
		chamber_polygon,
		bottom_boundary_polygon,
		frame,
		top_offset_cache,
		bottom_offset_cache,
		bottom_units,
		top_units,
		liquid_color,
		is_surface
	)
	for band in built_bands:
		band["_precomputed_geometry_key"] = cache_key
	_complete_band_geometry_cache[cache_key] = built_bands
	return built_bands



func _get_surface_tangent_range(
	chamber_polygon: PackedVector2Array,
	frame: Dictionary,
	boundary_offset: float,
	curve_depth: float
) -> Vector2:
	var centre: Vector2 = frame["centre"]
	var tangent: Vector2 = frame["tangent"]
	var normal: Vector2 = frame["normal"]
	var tangent_span: float = float(frame["tangent_span"])
	var first_inside: float = INF
	var last_inside: float = -INF

	# The surface line can cross the vessel away from its centre when the
	# bottle is heavily tilted. Sample both directions instead of guessing
	# the opening width from a single horizontal profile row.
	for sample_index in range(LIQUID_SURFACE_EXTENT_SAMPLES + 1):
		var distance: float = lerpf(
			-tangent_span,
			tangent_span,
			float(sample_index) / float(LIQUID_SURFACE_EXTENT_SAMPLES)
		)
		var normalized_distance: float = distance / tangent_span
		var curve: float = _get_liquid_boundary_curve_offset(
			normalized_distance,
			curve_depth
		)
		var candidate: Vector2 = (
			centre
			+ tangent * distance
			+ normal * (boundary_offset + curve + 0.25)
		)
		if Geometry2D.is_point_in_polygon(candidate, chamber_polygon):
			first_inside = minf(first_inside, distance)
			last_inside = maxf(last_inside, distance)

	if first_inside == INF or last_inside <= first_inside:
		return Vector2.ZERO
	return Vector2(first_inside, last_inside)



func _get_liquid_surface_wave(normalized_x: float) -> float:
	var maximum_wave: float = 0.35 + _surface_activity * 2.25 + absf(_slosh) * 1.35
	var secondary_wave: float = 0.18 + _surface_activity * 0.48 + absf(_slosh) * 0.50
	var edge_envelope: float = pow(
		maxf(0.0, 1.0 - normalized_x * normalized_x),
		0.55
	)
	var wave_one: float = sin(_surface_wave_phase + normalized_x * 3.1) * maximum_wave
	var wave_two: float = sin(_surface_wave_phase * 1.37 - normalized_x * 6.3) * secondary_wave
	return (wave_one + wave_two) * edge_envelope



func _draw_cached_liquid_surface(band: Dictionary) -> void:
	var centre: Vector2 = band["surface_center"]
	var tangent: Vector2 = band["surface_tangent"]
	var normal: Vector2 = band["surface_normal"]
	var radius_x: float = float(band["surface_radius_x"])
	var radius_y: float = float(band["surface_depth"])
	if radius_x <= 4.0 or _cached_chamber_polygon.size() < 8:
		return

	var surface_polygon := PackedVector2Array()
	var liquid_color: Color = band["fill_color"]
	var surface_color: Color = _liquid_color_with_value_offset(liquid_color, 0.035)
	for sample_index in range(LIQUID_SURFACE_SAMPLES):
		var angle: float = TAU * float(sample_index) / float(LIQUID_SURFACE_SAMPLES)
		var normalized_x: float = cos(angle)
		var wave: float = _get_liquid_surface_wave(normalized_x) * 0.20
		surface_polygon.append(
			centre
			+ tangent * (normalized_x * radius_x)
			+ normal * (sin(angle) * radius_y + wave)
		)

	# The surface ellipse is clipped independently from its body. The body's
	# polygon was already chamber-clipped, but the old full ellipse could escape
	# through the shoulder or mouth when the bottle was tilted.
	var clipped_surfaces: Array = Geometry2D.intersect_polygons(
		surface_polygon,
		_cached_chamber_polygon
	)
	for clipped_value in clipped_surfaces:
		var clipped_surface: PackedVector2Array = _sanitize_liquid_polygon(clipped_value)
		if clipped_surface.size() < 3:
			continue
		var surface_colours := PackedColorArray()
		for point in clipped_surface:
			var normalized_height: float = clampf(
				(point - centre).dot(normal) / maxf(1.0, radius_y),
				-1.0,
				1.0
			)
			var front_weight: float = 0.5 + 0.5 * normalized_height
			surface_colours.append(
				surface_color.darkened(0.07).lerp(
					_liquid_color_with_value_offset(surface_color, 0.08),
					front_weight
				)
			)
		_draw_triangulated_liquid_polygon(clipped_surface, surface_colours)

	var rear_edge := PackedVector2Array()
	var front_edge := PackedVector2Array()
	for sample_index in range(LIQUID_SURFACE_SAMPLES / 2 + 1):
		var t: float = float(sample_index) / float(LIQUID_SURFACE_SAMPLES / 2)
		var rear_angle: float = PI + PI * t
		var front_angle: float = PI * t
		rear_edge.append(
			centre
			+ tangent * (cos(rear_angle) * radius_x)
			+ normal * (
				sin(rear_angle) * radius_y
				+ _get_liquid_surface_wave(cos(rear_angle)) * 0.20
			)
		)
		front_edge.append(
			centre
			+ tangent * (cos(front_angle) * radius_x)
			+ normal * (
				sin(front_angle) * radius_y
				+ _get_liquid_surface_wave(cos(front_angle)) * 0.20
			)
		)

	var liquid_alpha: float = float(band["liquid_alpha"])
	var rear_color: Color = liquid_color.darkened(0.30)
	rear_color.a = 0.42 * liquid_alpha
	_draw_clipped_surface_ribbon(rear_edge, 1.1, rear_color)
	_draw_clipped_surface_ribbon(
		front_edge,
		1.2,
		Color(0.96, 1.0, 0.94, 0.24 * liquid_alpha)
	)



func _draw_clipped_surface_ribbon(
	edge_points: PackedVector2Array,
	width: float,
	color: Color
) -> void:
	if edge_points.size() < 2:
		return
	var outer_edge := PackedVector2Array()
	var inner_edge := PackedVector2Array()
	for point_index in range(edge_points.size()):
		var previous_point: Vector2 = edge_points[maxi(0, point_index - 1)]
		var next_point: Vector2 = edge_points[mini(edge_points.size() - 1, point_index + 1)]
		var direction: Vector2 = (next_point - previous_point).normalized()
		if direction.length_squared() <= 0.0001:
			continue
		var perpendicular := Vector2(-direction.y, direction.x) * (width * 0.5)
		outer_edge.append(edge_points[point_index] + perpendicular)
		inner_edge.append(edge_points[point_index] - perpendicular)
	if outer_edge.size() < 2 or inner_edge.size() != outer_edge.size():
		return

	var ribbon_polygon := PackedVector2Array()
	for point in outer_edge:
		ribbon_polygon.append(point)
	for point_index in range(inner_edge.size() - 1, -1, -1):
		ribbon_polygon.append(inner_edge[point_index])
	ribbon_polygon = _sanitize_liquid_polygon(ribbon_polygon)
	if ribbon_polygon.size() < 3:
		return

	# Clip the actual highlight strip, not just its centre line, so its full
	# thickness remains inside the clear-glass margin.
	var clipped_ribbons: Array = Geometry2D.intersect_polygons(
		ribbon_polygon,
		_cached_chamber_polygon
	)
	for ribbon_value in clipped_ribbons:
		var clipped_ribbon: PackedVector2Array = _sanitize_liquid_polygon(ribbon_value)
		if clipped_ribbon.size() >= 3:
			_draw_triangulated_solid_liquid_polygon(clipped_ribbon, color)



func _get_cached_bubble_sprite(
	base_color: Color,
	core_color: Color,
	core_radius_ratio: float,
	halo_alpha: float,
	core_alpha: float,
	include_glint: bool
) -> Texture2D:
	var cache_key: String = "%s|%s|%.4f|%.4f|%.4f|%s" % [
		base_color.to_html(true),
		core_color.to_html(true),
		core_radius_ratio,
		halo_alpha,
		core_alpha,
		str(include_glint)
	]
	if _bubble_sprite_cache.has(cache_key):
		return _bubble_sprite_cache[cache_key] as Texture2D

	const TEXTURE_SIZE := 48
	var image := Image.create(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	var outer_radius: float = float(TEXTURE_SIZE) * 0.5 - 1.0
	var core_radius: float = outer_radius * core_radius_ratio
	var glint_centre := Vector2(-0.30 / 2.35, -0.34 / 2.35) * outer_radius
	var glint_radius: float = outer_radius * (0.22 / 2.35)

	for y in range(TEXTURE_SIZE):
		for x in range(TEXTURE_SIZE):
			var local := Vector2(
				float(x) + 0.5 - float(TEXTURE_SIZE) * 0.5,
				float(y) + 0.5 - float(TEXTURE_SIZE) * 0.5
			)
			var distance: float = local.length()
			var outer_coverage: float = clampf(outer_radius - distance + 0.5, 0.0, 1.0)
			if outer_coverage <= 0.0:
				continue

			var alpha: float = halo_alpha * outer_coverage
			var pixel_color: Color = base_color
			var core_coverage: float = clampf(core_radius - distance + 0.5, 0.0, 1.0)
			var effective_core_alpha: float = core_alpha * core_coverage
			if effective_core_alpha > 0.0:
				var combined_alpha: float = effective_core_alpha + alpha * (1.0 - effective_core_alpha)
				pixel_color = (
					core_color * effective_core_alpha
					+ base_color * (alpha * (1.0 - effective_core_alpha))
				) / maxf(0.0001, combined_alpha)
				alpha = combined_alpha

			if include_glint:
				var glint_coverage: float = clampf(
					glint_radius - local.distance_to(glint_centre) + 0.5,
					0.0,
					1.0
				)
				var glint_alpha: float = 0.95 * glint_coverage
				if glint_alpha > 0.0:
					var combined_alpha: float = glint_alpha + alpha * (1.0 - glint_alpha)
					pixel_color = (
						Color.WHITE * glint_alpha
						+ pixel_color * (alpha * (1.0 - glint_alpha))
					) / maxf(0.0001, combined_alpha)
					alpha = combined_alpha

			image.set_pixel(
				x,
				y,
				Color(pixel_color.r, pixel_color.g, pixel_color.b, alpha)
			)

	var texture := ImageTexture.create_from_image(image)
	_bubble_sprite_cache[cache_key] = texture
	return texture



func _draw_window_bubbles(rect: Rect2, visible_layers: int) -> void:
	if visible_layers <= 0 or _window_profile.is_empty() or _cached_liquid_bands.is_empty():
		return

	var appearance_alpha: float = smoothstep(0.0, LIQUID_APPEARANCE_FADE_LEVEL, _liquid_level)
	var top_band: Dictionary = _cached_liquid_bands.back()
	var surface_center: Vector2 = top_band["surface_center"]
	var tangent: Vector2 = top_band["surface_tangent"]
	var normal: Vector2 = top_band["surface_normal"]
	var surface_half_width: float = float(top_band["surface_radius_x"])
	if surface_half_width <= 4.0:
		return

	var gravity_normal: Vector2 = top_band["surface_normal"]
	var vessel_centre: Vector2 = rect.get_center()
	var lowest_chamber_projection: float = -INF
	for chamber_point in _cached_chamber_polygon:
		lowest_chamber_projection = maxf(
			lowest_chamber_projection,
			(chamber_point - vessel_centre).dot(gravity_normal)
		)
	var surface_projection: float = (surface_center - vessel_centre).dot(gravity_normal)
	var liquid_depth: float = maxf(0.0, lowest_chamber_projection - surface_projection)

	const BUBBLE_SIZES := [1.65, 2.25, 1.85, 2.35]
	for bubble_index in range(BUBBLE_SIZES.size()):
		var speed: float = 0.082 + float(bubble_index % 3) * 0.021 + float(bubble_index / 3) * 0.008
		var phase: float = fposmod(
			_wave_time * speed + float(bubble_index) * 0.163,
			1.0
		)
		var sway: float = sin(
			_wave_time * (0.34 + float(bubble_index % 3) * 0.09)
			+ float(bubble_index) * 1.71
		)
		var bubble_position: Vector2 = (
			surface_center
			+ normal * (liquid_depth * (1.0 - phase))
			+ tangent * (sway * surface_half_width * 0.24)
		)
		if not Geometry2D.is_point_in_polygon(bubble_position, _cached_chamber_polygon):
			continue

		var bubble_size: float = BUBBLE_SIZES[bubble_index]
		var travel_fade: float = sin(PI * phase)
		var pulse: float = 0.55 + 0.45 * sin(_wave_time * 1.15 + float(bubble_index) * 1.37)
		var bubble_alpha: float = (0.18 + 0.06 * pulse) * travel_fade * appearance_alpha
		if bubble_alpha <= 0.004:
			continue

		var layer_index: int = clampi(
			int(floor(phase * float(visible_layers))),
			0,
			visible_layers - 1
		)
		var essence: String = String(_visual_contents[layer_index])
		var bubble_color: Color = _palette.get(essence, Color(0.45, 0.78, 0.75, 1.0))
		var core_color: Color = bubble_color.lightened(0.56)
		var bubble_texture := _get_cached_bubble_sprite(
			bubble_color,
			core_color,
			1.0 / 2.35,
			0.34,
			0.52,
			true
		)
		var bubble_diameter: float = bubble_size * 4.70
		draw_texture_rect(
			bubble_texture,
			Rect2(bubble_position - Vector2.ONE * (bubble_diameter * 0.5), Vector2.ONE * bubble_diameter),
			false,
			Color(1.0, 1.0, 1.0, bubble_alpha)
		)

	for mote_index in range(2):
		var mote_phase: float = fposmod(
			_wave_time * (0.055 + float(mote_index) * 0.012)
			+ float(mote_index) * 0.317,
			1.0
		)
		var mote_y: float = liquid_depth * (1.0 - mote_phase)
		var mote_position: Vector2 = (
			surface_center
			+ normal * mote_y
			+ tangent * sin(_wave_time * 0.27 + float(mote_index) * 2.1) * surface_half_width * 0.38
		)
		var mote_alpha: float = (
			(0.065 + 0.035 * sin(_wave_time * 0.8 + float(mote_index)))
			* sin(PI * mote_phase)
			* appearance_alpha
		)
		if not Geometry2D.is_point_in_polygon(mote_position, _cached_chamber_polygon):
			continue
		var mote_layer: int = clampi(
			int(floor(mote_phase * float(visible_layers))),
			0,
			visible_layers - 1
		)
		var mote_essence: String = String(_visual_contents[mote_layer])
		var mote_color: Color = _palette.get(mote_essence, Color(0.45, 0.78, 0.75, 1.0))
		var mote_texture := _get_cached_bubble_sprite(
			mote_color,
			Color(0.95, 1.0, 0.92, 1.0),
			0.75 / 2.2,
			0.24,
			0.72,
			false
		)
		var mote_diameter := 4.4
		draw_texture_rect(
			mote_texture,
			Rect2(mote_position - Vector2.ONE * (mote_diameter * 0.5), Vector2.ONE * mote_diameter),
			false,
			Color(1.0, 1.0, 1.0, mote_alpha)
		)






func _clear_precomputed_geometry_cache() -> void:
	_geometry_cache_tilt_bucket = 2147483647
	_geometry_cache_rect = Rect2()
	_integer_boundary_offset_cache.clear()
	_complete_band_geometry_cache.clear()
	_active_surface_solver_samples.clear()
	_active_surface_solver_context.clear()
	_static_mesh_signature = ""
	_active_mesh_cached_colors.clear()
	_active_mesh_cached_uvs.clear()
	_active_mesh_cached_indices.clear()



func _ensure_precomputed_geometry_cache(rect: Rect2) -> void:
	var tilt_bucket: int = roundi(_tilt / LIQUID_TILT_CACHE_EPSILON)
	if tilt_bucket != _geometry_cache_tilt_bucket or rect != _geometry_cache_rect:
		_integer_boundary_offset_cache.clear()
		_complete_band_geometry_cache.clear()
		_geometry_cache_tilt_bucket = tilt_bucket
		_geometry_cache_rect = rect



func _wake_render_processing() -> void:
	# A static precomputed vial has no reason to run a per-frame script loop.
	# All meaningful animation entry points explicitly wake it.
	set_process(true)



func _is_render_state_settled() -> bool:
	return (
		not _completion_awaken_active
		and not _pour_surface_active
		and _pour_surface_release <= IDLE_STATE_EPSILON
		and not _selected
		and not _targeted
		and not _dragging
		and not _drag_motion
		and _drag_motion_release_timer <= IDLE_STATE_EPSILON
		and absf(_slosh) <= IDLE_STATE_EPSILON
		and absf(_slosh_velocity) <= IDLE_STATE_EPSILON
		and absf(_surface_activity - IDLE_SURFACE_ACTIVITY) <= IDLE_STATE_EPSILON
		and absf(_lift) <= IDLE_STATE_EPSILON
		and absf(_tilt) <= IDLE_STATE_EPSILON
		and absf(_draw_scale - 1.0) <= IDLE_STATE_EPSILON
		and absf(_pour_visual_weight) <= IDLE_STATE_EPSILON
	)



func _reset_pour_surface_state() -> void:
	_pour_surface_active = false
	_pour_surface_elapsed = 0.0
	_pour_surface_release = 0.0
	_pour_surface_strength = 0.0
	if is_instance_valid(_liquid_mesh_material):
		_liquid_mesh_material.set_shader_parameter("pour_state", Vector4.ZERO)



func set_pour_surface_active(active: bool, strength: float = 0.82) -> void:
	if active:
		if not _pour_surface_active:
			_pour_surface_elapsed = 0.0
			_pour_surface_release = 1.0
			_pour_surface_strength = clampf(strength, 0.0, 1.0)
			_pour_surface_active = _pour_surface_strength > 0.001
	elif _pour_surface_active:
		_pour_surface_active = false
		_pour_surface_release = 1.0

	_update_pour_surface_shader_state()
	if active or _pour_surface_release > IDLE_STATE_EPSILON:
		_wake_render_processing()



func _update_pour_surface_shader_state() -> void:
	if not is_instance_valid(_liquid_mesh_material):
		return

	var activity: float = _pour_surface_strength * (
		1.0 if _pour_surface_active else _pour_surface_release
	)
	if activity <= 0.001:
		_liquid_mesh_material.set_shader_parameter("pour_state", Vector4.ZERO)
		return

	_liquid_mesh_material.set_shader_parameter(
		"pour_state",
		Vector4(
			activity,
			_pour_surface_elapsed,
			1.0 if _pour_surface_active else 0.0,
			_pour_surface_release
		)
	)



func _active_surface_solver_context_matches(
	rect: Rect2,
	curve_depth: float,
	pour_channel_weight: float,
	pour_wall_clearance: float
) -> bool:
	if _active_surface_solver_samples.size() < 2 or _active_surface_solver_context.is_empty():
		return false
	if _active_surface_solver_context["rect"] != rect:
		return false
	if absf(_tilt - float(_active_surface_solver_context["tilt"])) > 0.04:
		return false
	if absf(curve_depth - float(_active_surface_solver_context["curve_depth"])) > 0.0001:
		return false
	if absf(pour_channel_weight - float(_active_surface_solver_context["pour_channel_weight"])) > 0.001:
		return false
	if absf(pour_wall_clearance - float(_active_surface_solver_context["pour_wall_clearance"])) > 0.001:
		return false
	return true



func _set_active_surface_solver_context(
	rect: Rect2,
	curve_depth: float,
	pour_channel_weight: float,
	pour_wall_clearance: float
) -> void:
	_active_surface_solver_context = {
		"rect": rect,
		"tilt": _tilt,
		"curve_depth": curve_depth,
		"pour_channel_weight": pour_channel_weight,
		"pour_wall_clearance": pour_wall_clearance
	}



func _store_active_surface_solver_samples(
	first_offset: float,
	first_area: float,
	second_offset: float,
	second_area: float
) -> void:
	_active_surface_solver_samples.clear()
	_active_surface_solver_samples.append({
		"offset": first_offset,
		"area": first_area
	})
	_active_surface_solver_samples.append({
		"offset": second_offset,
		"area": second_area
	})



func _get_active_surface_secant_offset(
	first_sample: Dictionary,
	second_sample: Dictionary,
	target_area: float,
	min_offset: float,
	max_offset: float
) -> float:
	var area_delta: float = float(second_sample["area"]) - float(first_sample["area"])
	if absf(area_delta) <= 0.001:
		return 1.0e30

	var first_offset: float = float(first_sample["offset"])
	var second_offset: float = float(second_sample["offset"])
	var candidate: float = second_offset + (
		(target_area - float(second_sample["area"]))
		* (second_offset - first_offset)
		/ area_delta
	)
	if candidate < min_offset or candidate > max_offset:
		return 1.0e30
	if absf(candidate - second_offset) > 64.0:
		return 1.0e30
	return candidate



func _get_gravity_boundary_area(
	rect: Rect2,
	chamber_polygon: PackedVector2Array,
	frame: Dictionary,
	offset: float,
	curve_depth: float,
	pour_channel_weight: float,
	pour_wall_clearance: float
) -> float:
	var half_plane := _build_gravity_half_plane(
		rect,
		frame,
		offset,
		true,
		curve_depth,
		pour_channel_weight,
		pour_wall_clearance
	)
	return _polygons_area(Geometry2D.intersect_polygons(chamber_polygon, half_plane))



func _get_opposite_surface_solver_sample(
	target_area: float,
	candidate_area: float,
	fallback_sample: Dictionary
) -> Dictionary:
	var candidate_is_above_target: bool = candidate_area > target_area
	var best_sample: Dictionary = fallback_sample
	var best_area_distance: float = absf(float(fallback_sample["area"]) - candidate_area)

	for sample in _active_surface_solver_samples:
		var sample_area: float = float(sample["area"])
		if (candidate_is_above_target and sample_area <= target_area) or (
			not candidate_is_above_target and sample_area >= target_area
		):
			return sample

		var area_distance: float = absf(sample_area - candidate_area)
		if area_distance > best_area_distance:
			best_area_distance = area_distance
			best_sample = sample

	return best_sample



func _solve_active_surface_boundary_binary(
	rect: Rect2,
	chamber_polygon: PackedVector2Array,
	frame: Dictionary,
	target_area: float,
	curve_depth: float,
	pour_channel_weight: float,
	pour_wall_clearance: float
) -> Dictionary:
	var centre: Vector2 = frame["centre"]
	var normal: Vector2 = frame["normal"]
	var margin: float = maxf(rect.size.length() * 2.5, 120.0)
	var min_projection: float = INF
	var max_projection: float = -INF
	for point in chamber_polygon:
		var projection: float = (point - centre).dot(normal)
		min_projection = minf(min_projection, projection)
		max_projection = maxf(max_projection, projection)

	var low: float = min_projection - curve_depth - margin
	var high: float = max_projection + margin
	var low_area: float = _polygon_area(chamber_polygon)
	var high_area: float = 0.0

	for _iteration in range(LIQUID_GRAVITY_SOLVE_STEPS):
		var middle: float = (low + high) * 0.5
		var area: float = _get_gravity_boundary_area(
			rect,
			chamber_polygon,
			frame,
			middle,
			curve_depth,
			pour_channel_weight,
			pour_wall_clearance
		)
		if area > target_area:
			low = middle
			low_area = area
		else:
			high = middle
			high_area = area

	return {
		"offset": (low + high) * 0.5,
		"low_offset": low,
		"low_area": low_area,
		"high_offset": high,
		"high_area": high_area
	}



func _get_fully_sorted_essence(contents: Array) -> String:
	if contents.size() != CAPACITY:
		return ""
	var essence: String = String(contents[0])
	if essence.is_empty():
		return ""
	for layer in contents:
		if String(layer) != essence:
			return ""
	return essence



func _sync_completion_cork_state(animate: bool = true) -> void:
	if not is_instance_valid(_completion_cork_layer):
		return
	_completion_cork_layer.call(
		"set_preview_full",
		_liquid_level >= float(CAPACITY) - 0.001
	)
	var essence: String = _get_fully_sorted_essence(_contents)
	var completed: bool = not essence.is_empty()
	var essence_color: Color = _palette.get(
		essence,
		Color(0.45, 0.78, 0.75, 1.0)
	)
	_completion_cork_layer.call(
		"set_completion_state",
		completed,
		essence_color,
		animate
	)



func play_completion_awakening(essence_color: Color) -> void:
	if _get_fully_sorted_essence(_contents).is_empty() or _liquid_level < float(CAPACITY) - 0.001:
		return
	if is_instance_valid(_completion_cork_layer):
		_completion_cork_layer.call("prepare_for_awakening")
	_completion_awaken_active = true
	_completion_awaken_elapsed = 0.0
	_completion_awaken_color = essence_color
	_queue_completion_dust_redraw()
	_wake_render_processing()



func _advance_completion_awakening(delta: float) -> void:
	if not _completion_awaken_active:
		return
	_completion_awaken_elapsed += delta
	if _completion_awaken_elapsed >= COMPLETION_AWAKEN_DURATION:
		var completed_essence: String = _get_fully_sorted_essence(_contents)
		if not completed_essence.is_empty() and is_instance_valid(_completion_cork_layer):
			var cork_color: Color = _palette.get(
				completed_essence,
				Color(0.45, 0.78, 0.75, 1.0)
			)
			_completion_cork_layer.call("reveal_after_awakening", cork_color)
		_reset_completion_awakening()
		return
	_queue_completion_dust_redraw()



func _reset_completion_awakening() -> void:
	_completion_awaken_active = false
	_completion_awaken_elapsed = 0.0
	_queue_completion_dust_redraw()



func _queue_completion_dust_redraw() -> void:
	if is_instance_valid(_completion_dust_back):
		_completion_dust_back.queue_redraw()
	if is_instance_valid(_completion_dust_front):
		_completion_dust_front.queue_redraw()



func _rebuild_precomputed_liquid_mesh(rect: Rect2) -> void:
	if _cached_liquid_bands.is_empty() or _cached_chamber_polygon.size() < 8:
		_liquid_mesh_layer.mesh = null
		_liquid_mesh_layer.visible = false
		_active_liquid_mesh_layer.mesh = null
		_active_liquid_mesh_layer.visible = false
		_static_mesh_signature = ""
		_precomputed_mesh_dirty = false
		_precomputed_mesh_rect = rect
		_precomputed_mesh_tilt = _tilt
		return

	_ensure_precomputed_geometry_cache(rect)

	# The first band marked as the exposed surface begins the live top colour
	# group. Everything before it is complete and can stay in the base mesh.
	var active_band_start: int = _cached_liquid_bands.size()
	for band_index in range(_cached_liquid_bands.size()):
		var band: Dictionary = _cached_liquid_bands[band_index]
		if bool(band["is_surface"]):
			active_band_start = band_index
			break

	var next_static_signature: String = "%d|%s|%s" % [
		_geometry_cache_tilt_bucket,
		str(rect.position),
		str(rect.size)
	]
	for band_index in range(active_band_start):
		var band: Dictionary = _cached_liquid_bands[band_index]
		next_static_signature += "|" + String(
			band.get("_precomputed_geometry_key", "uncached")
		)

	# Rebuild the lower mesh only when its completed colour groups change,
	# the vessel changes size, or the bottle enters another tilt cache bucket.
	if next_static_signature != _static_mesh_signature:
		_mesh_vertices.clear()
		_mesh_colors.clear()
		_mesh_uvs.clear()
		_mesh_indices.clear()

		# Completed colour bodies composite bottom to top. Their shared curved
		# boundaries meet directly; only the exposed top colour gets a meniscus.
		for band_index in range(active_band_start):
			var band: Dictionary = _cached_liquid_bands[band_index]
			_append_precomputed_polygon(
				band["polygon"],
				band["vertex_colors"],
				false
			)

		_assign_precomputed_mesh(_liquid_mesh_layer)
		_static_mesh_signature = next_static_signature

	# The top group is the only geometry that changes continuously as the
	# fill level moves. Rebuild just that body and its exposed surface.
	_mesh_vertices.clear()
	_mesh_colors.clear()
	_mesh_uvs.clear()
	_mesh_indices.clear()

	var active_surface: Dictionary = {}
	for band_index in range(active_band_start, _cached_liquid_bands.size()):
		var band: Dictionary = _cached_liquid_bands[band_index]
		if bool(band["is_surface"]):
			_append_precomputed_active_liquid_body_polygon(band, rect)
			active_surface = band
		else:
			_append_precomputed_polygon(
				band["polygon"],
				band["vertex_colors"],
				false
			)

	if not active_surface.is_empty():
		_append_precomputed_surface(
			active_surface,
			_pour_surface_active or _pour_surface_release > 0.001
		)
		_liquid_mesh_material.set_shader_parameter(
			"surface_normal",
			active_surface["surface_normal"]
		)
		_liquid_mesh_material.set_shader_parameter(
			"pour_surface_center",
			active_surface["surface_center"]
		)
		_liquid_mesh_material.set_shader_parameter(
			"pour_surface_radii",
			Vector2(
				float(active_surface["surface_radius_x"]),
				float(active_surface["surface_depth"])
			)
		)

	_assign_precomputed_mesh(_active_liquid_mesh_layer)

	_precomputed_mesh_rect = rect
	_precomputed_mesh_tilt = _tilt
	_precomputed_mesh_dirty = false



func _assign_precomputed_mesh(target_layer: MeshInstance2D) -> void:
	var is_active_mesh: bool = target_layer == _active_liquid_mesh_layer
	if _mesh_indices.is_empty():
		target_layer.mesh = null
		target_layer.visible = false
		if is_active_mesh:
			_active_mesh_cached_colors.clear()
			_active_mesh_cached_uvs.clear()
			_active_mesh_cached_indices.clear()
		return

	# A matching vertex layout can keep its existing GPU mesh. Only positions
	# are uploaded in that case; any topology or attribute change takes the
	# normal rebuild path below.
	if is_active_mesh:
		var existing_mesh: ArrayMesh = target_layer.mesh as ArrayMesh
		if (
			existing_mesh != null
			and existing_mesh.get_surface_count() == 1
			and existing_mesh.surface_get_array_len(0) == _mesh_vertices.size()
			and existing_mesh.surface_get_array_index_len(0) == _mesh_indices.size()
			and _active_mesh_cached_colors == _mesh_colors
			and _active_mesh_cached_uvs == _mesh_uvs
			and _active_mesh_cached_indices == _mesh_indices
		):
			existing_mesh.surface_update_vertex_region(
				0,
				0,
				_mesh_vertices.to_byte_array()
			)
			target_layer.visible = true
			return

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _mesh_vertices
	arrays[Mesh.ARRAY_COLOR] = _mesh_colors
	arrays[Mesh.ARRAY_TEX_UV] = _mesh_uvs
	arrays[Mesh.ARRAY_INDEX] = _mesh_indices

	var mesh_flags: int = Mesh.ARRAY_FLAG_USE_2D_VERTICES
	if is_active_mesh:
		mesh_flags |= Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE

	var precomputed_mesh := ArrayMesh.new()
	precomputed_mesh.add_surface_from_arrays(
		Mesh.PRIMITIVE_TRIANGLES,
		arrays,
		[],
		{},
		mesh_flags
	)
	# Keep the bounds wide enough for all valid fills during in-place updates.
	precomputed_mesh.custom_aabb = AABB(
		Vector3(-16.0, -16.0, -1.0),
		Vector3(size.x + 32.0, size.y + 32.0, 2.0)
	)
	target_layer.mesh = precomputed_mesh
	target_layer.visible = true

	if is_active_mesh:
		_active_mesh_cached_colors = _mesh_colors.duplicate()
		_active_mesh_cached_uvs = _mesh_uvs.duplicate()
		_active_mesh_cached_indices = _mesh_indices.duplicate()



func _append_precomputed_active_liquid_body_polygon(
	band: Dictionary,
	rect: Rect2
) -> void:
	var polygon: PackedVector2Array = band["polygon"]
	var vertex_colors: PackedColorArray = band["vertex_colors"]
	if polygon.size() < 3 or vertex_colors.size() != polygon.size():
		return

	var triangle_indices: PackedInt32Array = Geometry2D.triangulate_polygon(polygon)
	if triangle_indices.is_empty() or triangle_indices.size() % 3 != 0:
		return

	var surface_center: Vector2 = band["surface_center"]
	var surface_tangent: Vector2 = band["surface_tangent"]
	var surface_normal: Vector2 = band["surface_normal"]
	var surface_radius_x: float = maxf(1.0, float(band["surface_radius_x"]))
	var boundary_offset: float = float(band["surface_boundary_offset"])
	var curve_depth: float = float(band["surface_curve_depth"])
	var gravity_center: Vector2 = rect.get_center()
	var tangent_span: float = (
		absf(surface_tangent.x) * rect.size.x * 0.5
		+ absf(surface_tangent.y) * rect.size.y * 0.5
		+ 8.0
	)

	var vertex_offset: int = _mesh_vertices.size()
	for point_index in range(polygon.size()):
		var point: Vector2 = polygon[point_index]
		_mesh_vertices.append(point)
		_mesh_colors.append(vertex_colors[point_index])

		var tangent_distance: float = (point - gravity_center).dot(surface_tangent)
		var curve_position: float = tangent_distance / maxf(1.0, tangent_span)
		var expected_boundary_offset: float = boundary_offset + _get_liquid_boundary_curve_offset(
			curve_position,
			curve_depth
		)
		var point_normal_offset: float = (point - gravity_center).dot(surface_normal)
		var is_surface_boundary: bool = absf(
			point_normal_offset - expected_boundary_offset
		) <= 1.8

		if is_surface_boundary:
			var normalized_x: float = clampf(
				(point - surface_center).dot(surface_tangent) / surface_radius_x,
				-1.0,
				1.0
			)
			_mesh_uvs.append(Vector2(normalized_x, 0.85))
		else:
			_mesh_uvs.append(Vector2.ZERO)

	for index_value in triangle_indices:
		_mesh_indices.append(vertex_offset + int(index_value))



func _append_precomputed_polygon(
	polygon: PackedVector2Array,
	vertex_colors: PackedColorArray,
	is_animated_surface: bool,
	surface_centre: Vector2 = Vector2.ZERO,
	surface_tangent: Vector2 = Vector2.RIGHT,
	surface_radius_x: float = 1.0,
	surface_animation_marker: float = 1.0
) -> void:
	if polygon.size() < 3 or vertex_colors.size() != polygon.size():
		return

	# Triangulation happens only when the mesh is rebuilt, never in the frame draw.
	var triangle_indices: PackedInt32Array = Geometry2D.triangulate_polygon(polygon)
	if triangle_indices.is_empty() or triangle_indices.size() % 3 != 0:
		return

	var vertex_offset: int = _mesh_vertices.size()
	for point_index in range(polygon.size()):
		var point: Vector2 = polygon[point_index]
		_mesh_vertices.append(point)
		_mesh_colors.append(vertex_colors[point_index])

		if is_animated_surface:
			var normalized_x: float = clampf(
				(point - surface_centre).dot(surface_tangent) / maxf(1.0, surface_radius_x),
				-1.0,
				1.0
			)
			_mesh_uvs.append(Vector2(normalized_x, surface_animation_marker))
		else:
			_mesh_uvs.append(Vector2.ZERO)

	for index_value in triangle_indices:
		_mesh_indices.append(vertex_offset + int(index_value))



func _append_precomputed_surface(band: Dictionary, pour_effect_enabled: bool = false) -> void:
	var centre: Vector2 = band["surface_center"]
	var tangent: Vector2 = band["surface_tangent"]
	var normal: Vector2 = band["surface_normal"]
	var radius_x: float = float(band["surface_radius_x"])
	var radius_y: float = float(band["surface_depth"])
	if radius_x <= 4.0 or radius_y <= 0.0:
		return

	# Build the undeformed ellipse once. The shader adds the same small wave
	# displacement used by the original renderer after the clipping is complete.
	var surface_polygon := PackedVector2Array()
	for sample_index in range(LIQUID_SURFACE_SAMPLES):
		var angle: float = TAU * float(sample_index) / float(LIQUID_SURFACE_SAMPLES)
		surface_polygon.append(
			centre
			+ tangent * (cos(angle) * radius_x)
			+ normal * (sin(angle) * radius_y)
		)

	var clipped_surfaces: Array = Geometry2D.intersect_polygons(
		surface_polygon,
		_cached_chamber_polygon
	)
	var liquid_color: Color = band["fill_color"]
	var surface_color: Color = _liquid_color_with_value_offset(liquid_color, 0.035)
	var surface_animation_marker: float = 1.0 if pour_effect_enabled else 0.6

	for clipped_value in clipped_surfaces:
		var clipped_surface: PackedVector2Array = _sanitize_liquid_polygon(clipped_value)
		if clipped_surface.size() < 3:
			continue

		var surface_colors := PackedColorArray()
		for point in clipped_surface:
			var normalized_height: float = clampf(
				(point - centre).dot(normal) / maxf(1.0, radius_y),
				-1.0,
				1.0
			)
			var front_weight: float = 0.5 + 0.5 * normalized_height
			surface_colors.append(
				surface_color.darkened(0.07).lerp(
					_liquid_color_with_value_offset(surface_color, 0.08),
					front_weight
				)
			)
		_append_precomputed_polygon(
			clipped_surface,
			surface_colors,
			true,
			centre,
			tangent,
			radius_x,
			surface_animation_marker
		)

	# Both edge ribbons use the same clipping as the reference renderer, but
	# their polygons are built only when the cached liquid mesh changes.
	var rear_edge := PackedVector2Array()
	var front_edge := PackedVector2Array()
	var half_samples: int = int(LIQUID_SURFACE_SAMPLES / 2)
	for sample_index in range(half_samples + 1):
		var t: float = float(sample_index) / float(half_samples)
		var rear_angle: float = PI + PI * t
		var front_angle: float = PI * t
		rear_edge.append(
			centre
			+ tangent * (cos(rear_angle) * radius_x)
			+ normal * (sin(rear_angle) * radius_y)
		)
		front_edge.append(
			centre
			+ tangent * (cos(front_angle) * radius_x)
			+ normal * (sin(front_angle) * radius_y)
		)

	var liquid_alpha: float = float(band["liquid_alpha"])
	var rear_color: Color = liquid_color.darkened(0.30)
	rear_color.a = 0.42 * liquid_alpha
	_append_precomputed_surface_ribbon(
		rear_edge,
		1.1,
		rear_color,
		centre,
		tangent,
		radius_x,
		surface_animation_marker
	)
	_append_precomputed_surface_ribbon(
		front_edge,
		1.2,
		Color(0.96, 1.0, 0.94, 0.24 * liquid_alpha),
		centre,
		tangent,
		radius_x,
		surface_animation_marker
	)

	if pour_effect_enabled:
		_append_precomputed_pour_mound(
			centre,
			tangent,
			normal,
			radius_x,
			radius_y,
			surface_color
		)
		_append_precomputed_pour_ripple(
			centre,
			radius_x,
			radius_y,
			liquid_color,
			liquid_alpha
		)
		_append_precomputed_pour_droplet(
			centre,
			tangent,
			normal,
			radius_x,
			radius_y,
			liquid_color
		)



func _get_pour_mound_height(normalized_x: float) -> float:
	# One broad, asymmetric swell with a soft trailing curl. Keep the profile
	# continuous: no separate peaks or deep valleys that read as mountains.
	var left_t: float = clampf((normalized_x + 0.68) / 0.16, 0.0, 1.0)
	left_t = left_t * left_t * (3.0 - 2.0 * left_t)
	var right_t: float = clampf((0.68 - normalized_x) / 0.20, 0.0, 1.0)
	right_t = right_t * right_t * (3.0 - 2.0 * right_t)
	var envelope: float = left_t * right_t

	var broad_base: float = 2.4 * exp(-pow(normalized_x / 0.76, 4.0))
	var main_swell: float = 15.8 * exp(-pow((normalized_x + 0.035) / 0.46, 2.0))
	var trailing_curl: float = 2.25 * exp(-pow((normalized_x - 0.26) / 0.30, 2.0))
	var soft_dip: float = 1.05 * exp(-pow((normalized_x - 0.13) / 0.16, 2.0))
	return maxf(
		0.0,
		(broad_base + main_swell + trailing_curl - soft_dip) * envelope
	)



func _append_precomputed_pour_mound(
	centre: Vector2,
	tangent: Vector2,
	normal: Vector2,
	radius_x: float,
	radius_y: float,
	surface_color: Color
) -> void:
	# Build the mound as a strip of connected quads rather than triangulating
	# one closed concave polygon. This avoids zero-length end caps at the
	# places where the raised contour meets the base ellipse.
	const MOUND_SEGMENTS := 40
	const MOUND_LEFT := -0.68
	const MOUND_RIGHT := 0.68
	const MOUND_TOE_HEIGHT := 0.90

	var top_vertices := PackedVector2Array()
	var base_vertices := PackedVector2Array()
	var top_colors := PackedColorArray()
	var base_colors := PackedColorArray()

	for sample_index in range(MOUND_SEGMENTS + 1):
		var t: float = float(sample_index) / float(MOUND_SEGMENTS)
		var normalized_x: float = lerpf(MOUND_LEFT, MOUND_RIGHT, t)
		var ellipse_ratio: float = sqrt(
			maxf(0.0, 1.0 - normalized_x * normalized_x)
		)
		var ellipse_height: float = ellipse_ratio * radius_y
		var mound_height: float = maxf(
			MOUND_TOE_HEIGHT,
			_get_pour_mound_height(normalized_x)
		)

		# The base chord crosses the middle of the ellipse, slightly
		# toward its front half. The plume therefore grows out of the liquid
		# surface itself instead of hiding behind its far edge.
		var base_point: Vector2 = (
			centre
			+ tangent * (normalized_x * radius_x)
			+ normal * (radius_y * 0.08)
		)
		top_vertices.append(base_point - normal * mound_height)
		base_vertices.append(base_point)

		var highlight_weight: float = clampf(mound_height / 18.0, 0.0, 1.0)
		top_colors.append(
			_liquid_color_with_value_offset(surface_color, 0.025 + highlight_weight * 0.085)
		)

		# Match the existing ellipse's upper-edge colour at the attached base.
		var normalized_height: float = 0.08
		var front_weight: float = 0.5 + 0.5 * normalized_height
		base_colors.append(
			surface_color.darkened(0.07).lerp(
				surface_color.lightened(0.18),
				front_weight
			)
		)

	var vertex_offset: int = _mesh_vertices.size()
	var base_vertex_offset: int = vertex_offset + top_vertices.size()

	for point_index in range(top_vertices.size()):
		_mesh_vertices.append(top_vertices[point_index])
		_mesh_colors.append(top_colors[point_index])
		# Dedicated marker: only the raised contour responds to pour-state easing.
		_mesh_uvs.append(Vector2(
			lerpf(MOUND_LEFT, MOUND_RIGHT, float(point_index) / float(MOUND_SEGMENTS)),
			1.25
		))

	for point_index in range(base_vertices.size()):
		_mesh_vertices.append(base_vertices[point_index])
		_mesh_colors.append(base_colors[point_index])
		_mesh_uvs.append(Vector2.ZERO)

	# Two triangles per segment. Keeping every quad explicit makes the mound
	# reliable even when its contour approaches zero height at its ends.
	for segment_index in range(MOUND_SEGMENTS):
		var top_left: int = vertex_offset + segment_index
		var top_right: int = top_left + 1
		var base_left: int = base_vertex_offset + segment_index
		var base_right: int = base_left + 1

		_mesh_indices.append(top_left)
		_mesh_indices.append(top_right)
		_mesh_indices.append(base_right)
		_mesh_indices.append(top_left)
		_mesh_indices.append(base_right)
		_mesh_indices.append(base_left)



func _append_precomputed_pour_ripple(
	centre: Vector2,
	radius_x: float,
	radius_y: float,
	liquid_color: Color,
	liquid_alpha: float
) -> void:
	# A thin expanding annulus is part of the active liquid mesh/material.
	# Its vertices are repositioned over the surface ellipse by the shader.
	const RIPPLE_SEGMENTS := 48
	const INNER_MARKER := 1.41
	const OUTER_MARKER := 1.49
	var vertex_offset: int = _mesh_vertices.size()

	var inner_color: Color = liquid_color.darkened(0.18)
	inner_color.a *= 0.82 * liquid_alpha
	var outer_color: Color = _liquid_color_with_value_offset(liquid_color, 0.12)
	outer_color.a *= 0.94 * liquid_alpha

	for segment_index in range(RIPPLE_SEGMENTS):
		var angle_ratio: float = float(segment_index) / float(RIPPLE_SEGMENTS)
		_mesh_vertices.append(centre)
		_mesh_colors.append(inner_color)
		_mesh_uvs.append(Vector2(angle_ratio, INNER_MARKER))

	for segment_index in range(RIPPLE_SEGMENTS):
		var angle_ratio: float = float(segment_index) / float(RIPPLE_SEGMENTS)
		_mesh_vertices.append(centre)
		_mesh_colors.append(outer_color)
		_mesh_uvs.append(Vector2(angle_ratio, OUTER_MARKER))

	# Two triangles form each segment of the continuous ripple band.
	for segment_index in range(RIPPLE_SEGMENTS):
		var next_index: int = (segment_index + 1) % RIPPLE_SEGMENTS
		var inner_current: int = vertex_offset + segment_index
		var inner_next: int = vertex_offset + next_index
		var outer_current: int = vertex_offset + RIPPLE_SEGMENTS + segment_index
		var outer_next: int = vertex_offset + RIPPLE_SEGMENTS + next_index

		_mesh_indices.append(inner_current)
		_mesh_indices.append(inner_next)
		_mesh_indices.append(outer_next)
		_mesh_indices.append(inner_current)
		_mesh_indices.append(outer_next)
		_mesh_indices.append(outer_current)



func _append_precomputed_pour_droplet(
	centre: Vector2,
	tangent: Vector2,
	normal: Vector2,
	radius_x: float,
	radius_y: float,
	liquid_color: Color
) -> void:
	# Two round droplets peel outward from different points and follow distinct arcs.
	const DROPLET_SEGMENTS := 12
	const DROPLET_START_X := [-0.24, 0.14]
	const DROPLET_LANDING_X := [-0.54, 0.47]
	const DROPLET_RADII := [2.9, 2.35]

	for drop_index in range(2):
		var start_x: float = float(DROPLET_START_X[drop_index])
		var landing_x: float = float(DROPLET_LANDING_X[drop_index])
		var mound_height: float = maxf(
			0.90,
			_get_pour_mound_height(start_x)
		)
		var drop_radius: float = float(DROPLET_RADII[drop_index])
		var origin: Vector2 = (
			centre
			+ tangent * (start_x * radius_x)
			+ normal * (radius_y * 0.08 - mound_height - 1.6)
		)
		var vertex_offset: int = _mesh_vertices.size()
		var droplet_color: Color = _liquid_color_with_value_offset(
			liquid_color,
			0.07 + float(drop_index) * 0.025
		)
		var droplet_uv := Vector2(landing_x, 2.0 + start_x)

		# Centre vertex plus a 12-sided perimeter keeps each particle rounded.
		_mesh_vertices.append(origin)
		_mesh_colors.append(droplet_color)
		_mesh_uvs.append(droplet_uv)

		for segment_index in range(DROPLET_SEGMENTS):
			var angle: float = TAU * float(segment_index) / float(DROPLET_SEGMENTS)
			var point: Vector2 = (
				origin
				+ tangent * (cos(angle) * drop_radius)
				+ normal * (sin(angle) * drop_radius)
			)
			_mesh_vertices.append(point)
			_mesh_colors.append(droplet_color)
			_mesh_uvs.append(droplet_uv)

		for segment_index in range(DROPLET_SEGMENTS):
			var current_ring: int = vertex_offset + 1 + segment_index
			var next_ring: int = vertex_offset + 1 + ((segment_index + 1) % DROPLET_SEGMENTS)
			_mesh_indices.append(vertex_offset)
			_mesh_indices.append(current_ring)
			_mesh_indices.append(next_ring)



func _append_precomputed_surface_ribbon(
	edge_points: PackedVector2Array,
	width: float,
	color: Color,
	surface_centre: Vector2,
	surface_tangent: Vector2,
	surface_radius_x: float,
	surface_animation_marker: float
) -> void:
	if edge_points.size() < 2:
		return

	var outer_edge := PackedVector2Array()
	var inner_edge := PackedVector2Array()
	for point_index in range(edge_points.size()):
		var previous_point: Vector2 = edge_points[maxi(0, point_index - 1)]
		var next_point: Vector2 = edge_points[mini(edge_points.size() - 1, point_index + 1)]
		var direction: Vector2 = (next_point - previous_point).normalized()
		if direction.length_squared() <= 0.0001:
			continue
		var perpendicular := Vector2(-direction.y, direction.x) * (width * 0.5)
		outer_edge.append(edge_points[point_index] + perpendicular)
		inner_edge.append(edge_points[point_index] - perpendicular)

	if outer_edge.size() < 2 or inner_edge.size() != outer_edge.size():
		return

	var ribbon_polygon := PackedVector2Array()
	for point in outer_edge:
		ribbon_polygon.append(point)
	for point_index in range(inner_edge.size() - 1, -1, -1):
		ribbon_polygon.append(inner_edge[point_index])
	ribbon_polygon = _sanitize_liquid_polygon(ribbon_polygon)
	if ribbon_polygon.size() < 3:
		return

	var clipped_ribbons: Array = Geometry2D.intersect_polygons(
		ribbon_polygon,
		_cached_chamber_polygon
	)
	for ribbon_value in clipped_ribbons:
		var clipped_ribbon: PackedVector2Array = _sanitize_liquid_polygon(ribbon_value)
		if clipped_ribbon.size() < 3:
			continue

		var ribbon_colors := PackedColorArray()
		for _point in clipped_ribbon:
			ribbon_colors.append(color)
		_append_precomputed_polygon(
			clipped_ribbon,
			ribbon_colors,
			true,
			surface_centre,
			surface_tangent,
			surface_radius_x,
			surface_animation_marker
		)



func _update_liquid_mesh_transform() -> void:
	if not is_instance_valid(_liquid_mesh_layer):
		return

	var pivot := Vector2(size.x * 0.5, size.y * 0.86)
	var mesh_position: Vector2 = (
		pivot
		+ Vector2(0.0, -_lift)
		- pivot.rotated(_tilt) * _draw_scale
	)
	_liquid_mesh_layer.position = mesh_position
	_liquid_mesh_layer.rotation = _tilt
	_liquid_mesh_layer.scale = Vector2(_draw_scale, _draw_scale)

	if is_instance_valid(_active_liquid_mesh_layer):
		_active_liquid_mesh_layer.position = mesh_position
		_active_liquid_mesh_layer.rotation = _tilt
		_active_liquid_mesh_layer.scale = Vector2(_draw_scale, _draw_scale)


func _get_base_vessel_rect() -> Rect2:
	var width: float = size.x * 0.91
	var height: float = size.y * 0.735
	return Rect2(Vector2((size.x - width) * 0.5, 72.0), Vector2(width, height))



func _get_base_surface_wave_offset(normalized_x: float) -> float:
	var maximum_wave: float = 0.90 + _surface_activity * 1.75 + absf(_slosh) * 1.20
	var secondary_wave: float = 0.18 + _surface_activity * 0.48 + absf(_slosh) * 0.50
	var edge_envelope: float = sin((normalized_x + 1.0) * PI * 0.5)
	edge_envelope = pow(maxf(0.0, edge_envelope), 0.55)

	# Frequency changes are accumulated into _surface_wave_phase in _process.
	# This keeps the wave continuous when activity rises or falls.
	var wave_one: float = sin(_surface_wave_phase + normalized_x * 3.1) * maximum_wave
	var wave_two: float = sin(_surface_wave_phase * 1.37 - normalized_x * 6.3) * secondary_wave
	var tilt_offset: float = clampf(-tan(_tilt) * normalized_x * 10.0 * 0.035, -3.0, 3.0)
	return (wave_one + wave_two) * edge_envelope + tilt_offset



func _draw_base_wavy_surface_fill(
	rect: Rect2,
	surface_y: float,
	fill_bottom: float,
	first_strip_bottom: float,
	liquid_color: Color
) -> void:
	if fill_bottom <= surface_y + 1.0:
		return

	var height: float = maxf(1.0, rect.size.y)
	var maximum_wave: float = 0.35 + _surface_activity * 2.25 + absf(_slosh) * 1.35
	var width_ratio: float = _get_min_profile_width(
		(surface_y - maximum_wave - 3.5 - rect.position.y) / height,
		(first_strip_bottom - rect.position.y) / height
	)
	var half_width: float = rect.size.x * width_ratio - LIQUID_WALL_INSET_PIXELS
	if half_width <= 2.0:
		return

	var top_edge := PackedVector2Array()
	var bottom_edge := PackedVector2Array()
	for point_index in range(LIQUID_SURFACE_COLUMNS + 1):
		var normalized_x: float = float(point_index) / float(LIQUID_SURFACE_COLUMNS) * 2.0 - 1.0
		var x: float = rect.get_center().x + normalized_x * half_width
		var moving_surface_y: float = surface_y + _get_surface_wave_offset(normalized_x)
		moving_surface_y = clampf(moving_surface_y, surface_y - maximum_wave - 3.5, fill_bottom - 1.5)
		top_edge.append(Vector2(x, moving_surface_y))
		bottom_edge.append(Vector2(x, fill_bottom))

	var surface_polygon := PackedVector2Array()
	for point in top_edge:
		surface_polygon.append(point)
	for index in range(bottom_edge.size() - 1, -1, -1):
		surface_polygon.append(bottom_edge[index])

	var surface_color: Color = liquid_color.lerp(liquid_color.lightened(0.18), 0.16)
	draw_colored_polygon(surface_polygon, surface_color)

	var highlight_color: Color = surface_color.lightened(0.35)
	highlight_color.a = 0.15 + _surface_activity * 0.07 + absf(_slosh) * 0.035
	draw_polyline(top_edge, highlight_color, 1.25, true)


func _get_cached_gravity_boundary_offset(
	rect: Rect2,
	chamber_polygon: PackedVector2Array,
	frame: Dictionary,
	fill_units: float,
	curve_depth: float,
	pour_channel_weight: float = 0.0,
	pour_wall_clearance: float = 0.0
) -> float:
	var centre: Vector2 = frame["centre"]
	var normal: Vector2 = frame["normal"]
	var margin: float = maxf(rect.size.length() * 2.5, 120.0)

	if fill_units <= 0.0:
		var lowest_projection: float = -INF
		for point in chamber_polygon:
			lowest_projection = maxf(lowest_projection, (point - centre).dot(normal))
		return lowest_projection + margin

	var target_area: float = _get_reference_liquid_area(
		rect,
		chamber_polygon,
		fill_units,
		curve_depth
	)

	if absf(_tilt) < 0.0005:
		var bottom_y: float = _cached_liquid_bottom_y
		var top_y: float = rect.position.y + rect.size.y * _window_top_ratio
		var effective_bottom_y: float = bottom_y + _cached_liquid_floor_depth
		var reference_y: float = effective_bottom_y - (
			(effective_bottom_y - top_y) * fill_units / float(CAPACITY)
		)
		return reference_y - centre.y - curve_depth

	var min_projection: float = INF
	var max_projection: float = -INF
	for point in chamber_polygon:
		var projection: float = (point - centre).dot(normal)
		min_projection = minf(min_projection, projection)
		max_projection = maxf(max_projection, projection)

	var low: float = min_projection - curve_depth - margin
	var high: float = max_projection + margin
	for _iteration in range(LIQUID_GRAVITY_SOLVE_STEPS):
		var middle: float = (low + high) * 0.5
		var half_plane := _build_gravity_half_plane(
			rect,
			frame,
			middle,
			true,
			curve_depth,
			pour_channel_weight,
			pour_wall_clearance
		)
		var area: float = _polygons_area(
			Geometry2D.intersect_polygons(chamber_polygon, half_plane)
		)
		if area > target_area:
			low = middle
		else:
			high = middle

	return (low + high) * 0.5



func _get_cached_boundary_offset_base(
	rect: Rect2,
	chamber_polygon: PackedVector2Array,
	frame: Dictionary,
	fill_units: float,
	curve_depth: float,
	offset_cache: Dictionary
) -> float:
	var pour_channel_weight: float = _get_pouring_boundary_weight(fill_units)
	var pour_wall_clearance: float = _get_pouring_boundary_clearance(fill_units)
	var key: String = "%0.4f|%0.3f|%0.3f" % [
		fill_units,
		pour_channel_weight,
		pour_wall_clearance
	]
	if offset_cache.has(key):
		return float(offset_cache[key])
	var offset: float = _get_gravity_boundary_offset(
		rect,
		chamber_polygon,
		frame,
		fill_units,
		curve_depth,
		pour_channel_weight,
		pour_wall_clearance
	)
	offset_cache[key] = offset
	return offset



func _build_cached_liquid_band_base(
	rect: Rect2,
	chamber_polygon: PackedVector2Array,
	bottom_boundary_polygon: PackedVector2Array,
	frame: Dictionary,
	top_offset_cache: Dictionary,
	bottom_offset_cache: Dictionary,
	bottom_units: float,
	top_units: float,
	liquid_color: Color,
	is_surface: bool
) -> Array[Dictionary]:
	var top_curve_depth: float = _get_liquid_boundary_curve_depth(top_units)
	if not is_surface:
		top_curve_depth = _get_internal_liquid_boundary_curve_depth(top_units)
	var top_channel_weight: float = _get_pouring_boundary_weight(top_units)
	var top_wall_clearance: float = _get_pouring_boundary_clearance(top_units)
	var top_offset: float = _get_cached_boundary_offset(
		rect,
		chamber_polygon,
		frame,
		top_units,
		top_curve_depth,
		top_offset_cache
	)
	var top_boundary_tangent_range := Vector2.ZERO
	if (
		not is_surface
		and top_curve_depth > 0.001
		and top_channel_weight <= 0.001
		and top_wall_clearance <= 0.001
	):
		top_boundary_tangent_range = _get_cached_boundary_tangent_range(
			chamber_polygon,
			frame,
			top_units,
			top_offset
		)
	var top_half_plane := _build_gravity_half_plane(
		rect,
		frame,
		top_offset,
		true,
		top_curve_depth,
		top_channel_weight,
		top_wall_clearance,
		top_boundary_tangent_range
	)
	var clipped_polygons: Array = Geometry2D.intersect_polygons(
		chamber_polygon,
		top_half_plane
	)

	if bottom_units > 0.0001 and not clipped_polygons.is_empty():
		var bottom_curve_depth: float = _get_internal_liquid_boundary_curve_depth(bottom_units)
		var bottom_channel_weight: float = _get_pouring_boundary_weight(bottom_units)
		var bottom_wall_clearance: float = _get_pouring_boundary_clearance(bottom_units)
		var bottom_offset: float = _get_cached_boundary_offset(
			rect,
			bottom_boundary_polygon,
			frame,
			bottom_units,
			bottom_curve_depth,
			bottom_offset_cache
		)
		var bottom_boundary_tangent_range := Vector2.ZERO
		if (
			bottom_curve_depth > 0.001
			and bottom_channel_weight <= 0.001
			and bottom_wall_clearance <= 0.001
		):
			bottom_boundary_tangent_range = _get_cached_boundary_tangent_range(
				bottom_boundary_polygon,
				frame,
				bottom_units,
				bottom_offset
			)
		var bottom_half_plane := _build_gravity_half_plane(
			rect,
			frame,
			bottom_offset,
			false,
			bottom_curve_depth,
			bottom_channel_weight,
			bottom_wall_clearance,
			bottom_boundary_tangent_range
		)
		var band_polygons: Array = []
		for current_polygon in clipped_polygons:
			var lower_clipped: Array = Geometry2D.intersect_polygons(
				current_polygon,
				bottom_half_plane
			)
			for output_polygon in lower_clipped:
				band_polygons.append(output_polygon)
		clipped_polygons = band_polygons

	var render_pieces: Array[PackedVector2Array] = _valid_liquid_polygons(
		clipped_polygons
	)
	if render_pieces.is_empty():
		return []

	var band_amount: float = maxf(0.001, top_units - bottom_units)
	var band_alpha: float = 1.0
	if not _liquid_level_is_draining:
		band_alpha = smoothstep(
			LIQUID_MIN_BAND_HEIGHT,
			LIQUID_BAND_FADE_HEIGHT,
			band_amount * rect.size.y / float(CAPACITY)
		)
	var fill_color: Color = _liquid_color_with_value_offset(liquid_color, 0.015)
	fill_color.a *= band_alpha
	var edge_color: Color = fill_color.darkened(0.10)
	var bottom_color: Color = fill_color.darkened(0.045)
	var center_color: Color = _liquid_color_with_value_offset(fill_color, 0.10)

	var centre: Vector2 = frame["centre"]
	var normal: Vector2 = frame["normal"]
	var tangent: Vector2 = frame["tangent"]
	var tangent_range: Vector2 = _get_surface_tangent_range(
		chamber_polygon,
		frame,
		top_offset,
		top_curve_depth
	)
	var surface_radius_x: float = maxf(
		0.0,
		(tangent_range.y - tangent_range.x) * 0.5
	)
	var surface_center: Vector2 = (
		centre
		+ tangent * ((tangent_range.x + tangent_range.y) * 0.5)
		+ normal * (top_offset + top_curve_depth)
	)
	var output_bands: Array[Dictionary] = []
	for piece_index in range(render_pieces.size()):
		var polygon: PackedVector2Array = render_pieces[piece_index]
		var min_y: float = INF
		var max_y: float = -INF
		for point in polygon:
			min_y = minf(min_y, point.y)
			max_y = maxf(max_y, point.y)

		var vertex_colors := PackedColorArray()
		for point in polygon:
			var horizontal_distance: float = absf(point.x - rect.get_center().x)
			var horizontal_weight: float = 1.0 - clampf(
				horizontal_distance / maxf(1.0, rect.size.x * 0.5),
				0.0,
				1.0
			)
			var center_weight: float = pow(horizontal_weight, 0.85) * 0.42
			var vertical_weight: float = clampf(
				(point.y - min_y) / maxf(1.0, max_y - min_y),
				0.0,
				1.0
			)
			var shaded_color: Color = edge_color.lerp(center_color, center_weight)
			shaded_color = shaded_color.lerp(bottom_color, vertical_weight * 0.08)
			vertex_colors.append(shaded_color)

		output_bands.append({
			"polygon": polygon,
			"vertex_colors": vertex_colors,
			"fill_color": fill_color,
			"liquid_alpha": liquid_color.a * band_alpha,
			"surface_center": surface_center,
			"surface_tangent": tangent,
			"surface_normal": normal,
			"surface_radius_x": surface_radius_x,
			"surface_boundary_offset": top_offset,
			"surface_curve_depth": top_curve_depth,
			"surface_depth": clampf(rect.size.y * 0.032, 5.0, 10.0),
			"is_surface": is_surface and piece_index == 0,
			"is_top_essence": is_surface
		})

	return output_bands
