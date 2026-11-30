extends "res://scripts/test_tube_renderer_base_fantasy_bottle.gd"

## One complete illustration per vial. A hand-authored inner chamber profile
## drives the cached liquid body, curved interfaces and gravity response.

const DEFAULT_VIAL_ART: Texture2D = preload("res://assets/environments/SpellSort_LabBottle_Glass.svg")
const BASE_REFRACTION_ART: Texture2D = preload("res://assets/environments/SpellSort_LabBottle_BaseRefraction.svg")

# The SVG uses the same 160x365 aspect as the working renderer's original art.
# Its hand-authored profile below replaces texture-alpha chamber detection.
const BOTTLE_BODY_WIDTH_RATIO := 0.70
const BOTTLE_BODY_TOP_RATIO := 0.055
const BOTTLE_BODY_HEIGHT_RATIO := 0.89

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
const LIQUID_GLASS_CLEARANCE_PIXELS := 6.2
const LIQUID_LAYER_REVEAL_MIN_AMOUNT := 0.04
const LIQUID_APPEARANCE_FADE_LEVEL := 0.12
const LIQUID_MIN_BAND_HEIGHT := 0.05
const LIQUID_BAND_FADE_HEIGHT := 1.5
const LIQUID_BOUNDARY_SAMPLES := 96
const LIQUID_CHAMBER_SIDE_SAMPLES := 112
const LIQUID_FLOOR_SAMPLES := 32
const LIQUID_FLOOR_DEPTH_RATIO := 0.021
const LIQUID_INTERFACE_CURVE_DEPTH := 1.8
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

# The SVG is the sole source of glass highlights. This experiment draws no
# inherited glass-reflection strokes over the new artwork.

# Draw only the near/front arc of the mouth after the pour stream.
# The rest of the illustration remains on the vial's normal draw layer.
class FrontMouthLipOverlay extends Control:
	var _bottle: Control
	var _art: Texture2D

	func configure(bottle: Control, art: Texture2D) -> void:
		_bottle = bottle
		_art = art
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 6
		z_as_relative = true
		visible = false
		queue_redraw()

	func set_art(art: Texture2D) -> void:
		_art = art
		queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(_bottle) or _art == null:
			return

		var pose: Vector2 = _bottle.call("get_pose")
		var applied_scale: float = float(_bottle.call("get_draw_scale"))
		var pivot := Vector2(_bottle.size.x * 0.5, _bottle.size.y * 0.86)
		var draw_origin := pivot + Vector2(0.0, -pose.x) - pivot.rotated(pose.y) * applied_scale
		var vessel_rect: Rect2 = _bottle.call("_get_vessel_rect")
		var texture_size: Vector2 = _art.get_size()

		# This normalized crop contains the lower/front half of the illustrated
		# mouth ring, not the upper/rear arc.
		# The lab bottle has a compact rolled mouth near the top of its SVG.
		# This crop isolates the lower/front lip so the stream remains behind it.
		var source_rect := Rect2(
			texture_size.x * 0.33,
			texture_size.y * 0.075,
			texture_size.x * 0.34,
			texture_size.y * 0.029
		)
		var destination_rect := Rect2(
			vessel_rect.position + Vector2(
				vessel_rect.size.x * source_rect.position.x / texture_size.x,
				vessel_rect.size.y * source_rect.position.y / texture_size.y
			),
			Vector2(
				vessel_rect.size.x * source_rect.size.x / texture_size.x,
				vessel_rect.size.y * source_rect.size.y / texture_size.y
			)
		)

		draw_set_transform(draw_origin, pose.y, Vector2(applied_scale, applied_scale))
		draw_texture_rect_region(_art, destination_rect, source_rect, Color.WHITE)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)



# The new SVG owns the glass appearance; this layer draws that artwork only.
class VialArtworkLayer extends Control:
	var _bottle: Control

	func configure(bottle: Control) -> void:
		_bottle = bottle
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(_bottle):
			return
		var art: Texture2D = _bottle.get("vial_art")
		if art == null:
			return
		var rect: Rect2 = _bottle.call("_get_vessel_rect")
		draw_texture_rect(art, rect, false, Color.WHITE)


# The custom bottle's far-base Fresnel is a separate, liquid-aware pass.
# It remains part of this copied renderer, not the live main-scene script.
class BaseRefractionLayer extends Control:
	var _bottle: Control
	var _art: Texture2D

	func configure(bottle: Control, art: Texture2D) -> void:
		_bottle = bottle
		_art = art
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 1
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(_bottle) or _art == null:
			return
		if float(_bottle.get("_liquid_level")) > 0.001:
			return
		if not bool(_bottle.get("_pour_refraction_visible")):
			return
		draw_texture_rect(_art, Rect2(Vector2.ZERO, size), false, Color.WHITE)


static var _texture_analysis_cache: Dictionary = {}
static var _bubble_sprite_cache: Dictionary = {}

var vial_art: Texture2D = DEFAULT_VIAL_ART
var _window_profile := PackedVector3Array()
var _window_top_ratio: float = 0.28
var _window_bottom_ratio: float = 0.76
var _mouth_y_ratio: float = 0.065
var _mouth_width_ratio: float = 0.15
var _front_mouth_lip_overlay: FrontMouthLipOverlay
var _artwork_transform: Control
var _artwork_layer: VialArtworkLayer
var _base_refraction_layer: BaseRefractionLayer
var _pour_refraction_visible: bool = true

# Stable liquid body geometry is cached per vial and rebuilt only when its
# contents, fill preview, artwork profile or control size changes.
var _cached_liquid_bands: Array[Dictionary] = []
var _cached_liquid_rect := Rect2()
var _liquid_geometry_dirty: bool = true
var _cached_chamber_polygon := PackedVector2Array()
var _cached_pour_wall_profile := PackedVector2Array()
var _cached_liquid_floor_depth: float = 0.0
var _cached_liquid_tilt: float = 999.0
var _pour_visual_weight: float = 0.0
var _liquid_level_is_draining: bool = false


func _ready() -> void:
	super._ready()
	_build_inner_window_profile()
	_front_mouth_lip_overlay = FrontMouthLipOverlay.new()
	_front_mouth_lip_overlay.name = "FrontMouthLipOverlay"
	add_child(_front_mouth_lip_overlay)
	_front_mouth_lip_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_front_mouth_lip_overlay.configure(self, vial_art)

	_artwork_transform = Control.new()
	_artwork_transform.name = "VialArtworkTransform"
	_artwork_transform.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_artwork_transform.size = size
	add_child(_artwork_transform)

	_artwork_layer = VialArtworkLayer.new()
	_artwork_layer.name = "VialArtwork"
	_artwork_layer.size = size
	_artwork_transform.add_child(_artwork_layer)
	_artwork_layer.configure(self)


	if not resized.is_connected(_on_vial_resized):
		resized.connect(_on_vial_resized)
	_update_artwork_transform()
	_invalidate_liquid_geometry()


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


func _invalidate_liquid_geometry() -> void:
	_liquid_geometry_dirty = true
	queue_redraw()


func setup(index: int, label: String, variant: int, palette: Dictionary, contents: Array) -> void:
	_liquid_level_is_draining = false
	super.setup(index, label, variant, palette, contents)
	_invalidate_liquid_geometry()


func set_contents(contents: Array) -> void:
	_liquid_level_is_draining = false
	super.set_contents(contents)
	_invalidate_liquid_geometry()
	if is_instance_valid(_base_refraction_layer):
		_base_refraction_layer.queue_redraw()


func set_preview(contents: Array, level: float) -> void:
	var next_level: float = clampf(level, 0.0, float(CAPACITY))
	if absf(next_level - _liquid_level) > 0.0001:
		_liquid_level_is_draining = next_level < _liquid_level
	super.set_preview(contents, next_level)
	_invalidate_liquid_geometry()
	if is_instance_valid(_base_refraction_layer):
		_base_refraction_layer.queue_redraw()


func _process(delta: float) -> void:
	super._process(delta)
	_update_artwork_transform()
	if is_instance_valid(_front_mouth_lip_overlay) and _front_mouth_lip_overlay.visible:
		_front_mouth_lip_overlay.queue_redraw()


func set_front_mouth_lip_active(active: bool) -> void:
	if not is_instance_valid(_front_mouth_lip_overlay):
		return
	_front_mouth_lip_overlay.visible = active
	_front_mouth_lip_overlay.queue_redraw()


func set_pour_refraction_visible(visible: bool) -> void:
	if _pour_refraction_visible == visible:
		return
	_pour_refraction_visible = visible
	if is_instance_valid(_base_refraction_layer):
		_base_refraction_layer.queue_redraw()


func get_pouring_visual_weight() -> float:
	return _pour_visual_weight


func set_pouring_visual_weight(weight: float) -> void:
	var next_weight: float = clampf(weight, 0.0, 1.0)
	if absf(next_weight - _pour_visual_weight) <= 0.001:
		return
	_pour_visual_weight = next_weight
	_invalidate_liquid_geometry()


func set_vial_art(texture: Texture2D) -> void:
	if texture == null:
		push_warning("Vial renderer: cannot assign a null illustration.")
		return
	vial_art = texture
	if is_instance_valid(_front_mouth_lip_overlay):
		_front_mouth_lip_overlay.set_art(texture)
	if is_node_ready():
		_build_inner_window_profile()
		_liquid_geometry_dirty = true
		if is_instance_valid(_artwork_layer):
			_artwork_layer.queue_redraw()
	queue_redraw()


func _build_inner_window_profile() -> void:
	_window_profile.clear()
	_cached_chamber_polygon = PackedVector2Array()
	_cached_pour_wall_profile = PackedVector2Array()

	# Use the new bottle's hand-authored silhouette instead of scanning the
	# SVG pixels. The profile is mapped into the same normalized full-art
	# coordinates used by the working renderer's cached liquid pipeline.
	for sample_index in range(PROFILE_SAMPLES):
		var t: float = float(sample_index) / float(PROFILE_SAMPLES - 1)
		var profile_point: Vector2 = _get_profile_at(t)
		var y_ratio: float = BOTTLE_BODY_TOP_RATIO + BOTTLE_BODY_HEIGHT_RATIO * t
		var half_width_ratio: float = profile_point.y * BOTTLE_BODY_WIDTH_RATIO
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


func _profile_points() -> Array[Vector2]:
	# Sample the actual outer glass contour in SpellSort_LabBottle_Glass.svg.
	# The liquid chamber is inset from this path separately, leaving a clear
	# glass rim instead of using an approximate shoulder that widens too early.
	return [
		Vector2(0.000, 0.1875),
		Vector2(0.037, 0.1896),
		Vector2(0.062, 0.1923),
		Vector2(0.083, 0.1947),
		Vector2(0.111, 0.1964),
		Vector2(0.123, 0.1984),
		Vector2(0.138, 0.2080),
		Vector2(0.154, 0.2282),
		Vector2(0.169, 0.2607),
		Vector2(0.178, 0.2857),
		Vector2(0.191, 0.3277),
		Vector2(0.206, 0.3737),
		Vector2(0.222, 0.4108),
		Vector2(0.237, 0.4386),
		Vector2(0.262, 0.4652),
		Vector2(0.286, 0.4732),
		Vector2(0.338, 0.4791),
		Vector2(0.388, 0.4821),
		Vector2(0.492, 0.4852),
		Vector2(0.615, 0.4852),
		Vector2(0.738, 0.4813),
		Vector2(0.800, 0.4770),
		Vector2(0.846, 0.4716),
		Vector2(0.880, 0.4643),
		Vector2(0.908, 0.4512),
		Vector2(0.945, 0.4098),
		Vector2(0.969, 0.3544),
		Vector2(0.982, 0.3098),
		Vector2(0.997, 0.2143),
		Vector2(1.000, 0.2143)
	]


func _get_profile_at(y_norm: float) -> Vector2:
	var profile := _profile_points()
	var y: float = clampf(y_norm, 0.0, 1.0)
	for index in range(profile.size() - 1):
		var first: Vector2 = profile[index]
		var second: Vector2 = profile[index + 1]
		if y <= second.x:
			var span: float = maxf(0.0001, second.x - first.x)
			return Vector2(
				y,
				lerpf(
					first.y,
					second.y,
					clampf((y - first.x) / span, 0.0, 1.0)
				)
			)
	return profile.back()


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


func _get_vessel_rect() -> Rect2:
	if vial_art == null:
		return super._get_vessel_rect()
	var source_size: Vector2 = Vector2(vial_art.get_size())
	var draw_scale: float = size.y / source_size.y
	var draw_size: Vector2 = source_size * draw_scale
	return Rect2((size - draw_size) * 0.5, draw_size)


func get_mouth_local() -> Vector2:
	var rect := _get_vessel_rect()
	return Vector2(rect.get_center().x, rect.position.y + rect.size.y * _mouth_y_ratio)


func get_mouth_hit_radius() -> Vector2:
	var rect := _get_vessel_rect()
	return Vector2(
		maxf(14.0, rect.size.x * _mouth_width_ratio * 0.65),
		rect.size.y * 0.035
	)


func _get_pour_outlet_local(rect: Rect2) -> Vector2:
	var mouth_bounds: Vector2 = _window_bounds_at(_mouth_y_ratio)
	var mouth_half_width: float = (
		rect.size.x * (mouth_bounds.y - mouth_bounds.x) * 0.5
	)
	# Gravity selects the lower lip of the tilted opening: right when tilted
	# clockwise, left when tilted counter-clockwise.
	var lower_side: float = 1.0 if sin(_tilt) >= 0.0 else -1.0
	return Vector2(
		rect.get_center().x + lower_side * mouth_half_width * 0.78,
		rect.position.y + rect.size.y * _mouth_y_ratio + 1.0
	)


func get_pour_outlet_position_in_parent() -> Vector2:
	var rect := _get_vessel_rect()
	var frame: Dictionary = _get_liquid_gravity_frame(rect, _tilt)
	var normal: Vector2 = frame["normal"]
	var outlet_local: Vector2 = _get_pour_outlet_local(rect) + normal * 2.1
	return position + get_point_local_for_pose(
		outlet_local,
		Vector2(_lift, _tilt),
		_draw_scale
	)


func get_liquid_surface_position_in_parent() -> Vector2:
	var rect := _get_vessel_rect()
	if (
		_liquid_geometry_dirty
		or rect != _cached_liquid_rect
		or absf(_tilt - _cached_liquid_tilt) > LIQUID_TILT_CACHE_EPSILON
	):
		_rebuild_cached_liquid_geometry(rect)
	if _cached_liquid_bands.is_empty():
		return position + get_point_local_for_pose(
			Vector2(rect.get_center().x, rect.position.y + rect.size.y * _window_bottom_ratio),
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


func _draw_liquid(_rect: Rect2) -> void:
	if _window_profile.size() < 8 or _visual_contents.is_empty() or _liquid_level <= 0.001:
		return

	var rect := _get_vessel_rect()
	if (
		_liquid_geometry_dirty
		or rect != _cached_liquid_rect
		or absf(_tilt - _cached_liquid_tilt) > LIQUID_TILT_CACHE_EPSILON
	):
		_rebuild_cached_liquid_geometry(rect)
	if _cached_liquid_bands.is_empty():
		return

	var visible_layers: int = _get_visible_liquid_layer_count()
	var surface_band: Dictionary = {}

	# Put every layer's existing ellipse behind the liquid partition. The
	# adjacent colour bodies then cover the hidden interfaces naturally.
	for band_value in _cached_liquid_bands:
		var band: Dictionary = band_value
		if bool(band["is_layer_surface"]):
			_draw_cached_liquid_surface(band)

	# Composite the colour bodies from bottom to top over those hidden surfaces.
	for band_value in _cached_liquid_bands:
		var band: Dictionary = band_value
		var polygon: PackedVector2Array = band["polygon"]
		var vertex_colors: PackedColorArray = band["vertex_colors"]
		_draw_triangulated_liquid_polygon(polygon, vertex_colors)

		if bool(band["is_surface"]):
			surface_band = band

	# Only the currently exposed liquid ellipse is drawn in front of the bodies.
	if not surface_band.is_empty():
		_draw_cached_liquid_surface(surface_band)

	_draw_window_bubbles(rect, visible_layers)
	_draw_surface_bubble_activity(rect)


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
	_cached_liquid_floor_depth = clampf(
		rect.size.y * LIQUID_FLOOR_DEPTH_RATIO,
		5.0,
		9.5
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

	for point in left_wall:
		polygon.append(point)

	var floor_left_x: float = left_wall[left_wall.size() - 1].x
	var floor_right_x: float = right_wall[right_wall.size() - 1].x
	for sample_index in range(1, LIQUID_FLOOR_SAMPLES + 1):
		var t: float = float(sample_index) / float(LIQUID_FLOOR_SAMPLES)
		var floor_y: float = bottom_y + sin(PI * t) * _cached_liquid_floor_depth
		polygon.append(Vector2(
			lerpf(floor_left_x, floor_right_x, t),
			floor_y
		))

	for sample_index in range(LIQUID_CHAMBER_SIDE_SAMPLES - 1, -1, -1):
		polygon.append(right_wall[sample_index])

	# Erode the measured glass contour by the line's inward half-width plus
	# the desired 2-3 px clear-glass gap. This safe polygon is shared by every
	# liquid body, surface ellipse, highlight and pour connector.
	var inset_polygons: Array[PackedVector2Array] = Geometry2D.offset_polygon(
		polygon,
		-LIQUID_GLASS_CLEARANCE_PIXELS,
		Geometry2D.JOIN_ROUND
	)
	var safe_polygon := PackedVector2Array()
	var greatest_area: float = 0.0
	for inset_value in inset_polygons:
		var inset_candidate: PackedVector2Array = _sanitize_liquid_polygon(inset_value)
		if inset_candidate.size() < 8:
			continue
		var candidate_area: float = _polygon_area(inset_candidate)
		if candidate_area > greatest_area:
			greatest_area = candidate_area
			safe_polygon = inset_candidate
	if safe_polygon.is_empty():
		push_warning("Vial renderer: unable to build the inset liquid-safe chamber.")
		return PackedVector2Array()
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


func _build_gravity_boundary_curve(
	rect: Rect2,
	frame: Dictionary,
	offset: float,
	curve_depth: float,
	pour_channel_weight: float = 0.0,
	pour_wall_clearance: float = 0.0
) -> PackedVector2Array:
	var centre: Vector2 = frame["centre"]
	var tangent: Vector2 = frame["tangent"]
	var normal: Vector2 = frame["normal"]
	var boundary := PackedVector2Array()

	for sample_index in range(LIQUID_BOUNDARY_SAMPLES + 1):
		var tangent_distance: float = _get_pour_boundary_sample_distance(
			rect,
			frame,
			sample_index
		)
		var u: float = tangent_distance / float(frame["tangent_span"])
		var curve: float = curve_depth * maxf(0.0, 1.0 - u * u)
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
				# Keep the optional pour taper identical for the body and its
				# exposed meniscus attachment curve.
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

	return boundary


func _build_gravity_half_plane(
	rect: Rect2,
	frame: Dictionary,
	offset: float,
	keep_below: bool,
	curve_depth: float,
	pour_channel_weight: float = 0.0,
	pour_wall_clearance: float = 0.0
) -> PackedVector2Array:
	var normal: Vector2 = frame["normal"]
	var margin: float = maxf(rect.size.length() * 2.5, 120.0)
	var boundary: PackedVector2Array = _build_gravity_boundary_curve(
		rect,
		frame,
		offset,
		curve_depth,
		pour_channel_weight,
		pour_wall_clearance
	)
	if boundary.size() < 2:
		return PackedVector2Array()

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


func _get_liquid_segment_intersection_parameter(
	segment_start: Vector2,
	segment_end: Vector2,
	edge_start: Vector2,
	edge_end: Vector2
) -> float:
	var segment_direction: Vector2 = segment_end - segment_start
	var edge_direction: Vector2 = edge_end - edge_start
	var denominator: float = segment_direction.cross(edge_direction)
	if absf(denominator) <= 0.000001:
		return -1.0

	var relative_start: Vector2 = edge_start - segment_start
	var segment_t: float = relative_start.cross(edge_direction) / denominator
	var edge_t: float = relative_start.cross(segment_direction) / denominator
	if (
		segment_t < -0.00001
		or segment_t > 1.00001
		or edge_t < -0.00001
		or edge_t > 1.00001
	):
		return -1.0
	return clampf(segment_t, 0.0, 1.0)


func _is_point_inside_or_on_liquid_polygon(
	point: Vector2,
	polygon: PackedVector2Array
) -> bool:
	if Geometry2D.is_point_in_polygon(point, polygon):
		return true

	# Polygon tests can classify a point exactly on an edge as outside.
	# Treat that edge as part of the chamber so full-fill surfaces remain valid.
	for edge_index in range(polygon.size()):
		var edge_start: Vector2 = polygon[edge_index]
		var edge_end: Vector2 = polygon[(edge_index + 1) % polygon.size()]
		var edge: Vector2 = edge_end - edge_start
		var edge_length_squared: float = edge.length_squared()
		if edge_length_squared <= 0.000001:
			continue
		var along: float = clampf(
			(point - edge_start).dot(edge) / edge_length_squared,
			0.0,
			1.0
		)
		var closest: Vector2 = edge_start + edge * along
		if point.distance_squared_to(closest) <= 0.0025:
			return true
	return false


func _get_liquid_polyline_length(points: PackedVector2Array) -> float:
	var total_length: float = 0.0
	for point_index in range(points.size() - 1):
		total_length += points[point_index].distance_to(points[point_index + 1])
	return total_length


func _clip_gravity_boundary_to_chamber(
	boundary_curve: PackedVector2Array,
	chamber_polygon: PackedVector2Array
) -> PackedVector2Array:
	if boundary_curve.size() < 2 or chamber_polygon.size() < 3:
		return PackedVector2Array()

	# Clip the very same piecewise-linear curve used by the liquid half-plane.
	# Intersections are solved on each segment instead of estimating the
	# attachment endpoints with a separate inside/outside sampling pass.
	var current_run := PackedVector2Array()
	var best_run := PackedVector2Array()
	var best_length: float = 0.0

	for curve_index in range(boundary_curve.size() - 1):
		var segment_start: Vector2 = boundary_curve[curve_index]
		var segment_end: Vector2 = boundary_curve[curve_index + 1]
		var cuts: Array = [0.0, 1.0]

		for edge_index in range(chamber_polygon.size()):
			var edge_start: Vector2 = chamber_polygon[edge_index]
			var edge_end: Vector2 = chamber_polygon[(edge_index + 1) % chamber_polygon.size()]
			var intersection_t: float = _get_liquid_segment_intersection_parameter(
				segment_start,
				segment_end,
				edge_start,
				edge_end
			)
			if intersection_t >= 0.0:
				cuts.append(intersection_t)

		cuts.sort()
		var unique_cuts: Array = []
		for cut_value in cuts:
			var cut_t: float = float(cut_value)
			if unique_cuts.is_empty() or absf(cut_t - float(unique_cuts.back())) > 0.00001:
				unique_cuts.append(cut_t)

		for cut_index in range(unique_cuts.size() - 1):
			var start_t: float = float(unique_cuts[cut_index])
			var end_t: float = float(unique_cuts[cut_index + 1])
			if end_t - start_t <= 0.00001:
				continue

			var middle_t: float = (start_t + end_t) * 0.5
			var middle_point: Vector2 = segment_start.lerp(segment_end, middle_t)
			if _is_point_inside_or_on_liquid_polygon(middle_point, chamber_polygon):
				var clipped_start: Vector2 = segment_start.lerp(segment_end, start_t)
				var clipped_end: Vector2 = segment_start.lerp(segment_end, end_t)

				if current_run.is_empty():
					current_run.append(clipped_start)
				elif current_run[current_run.size() - 1].distance_squared_to(clipped_start) > 0.0025:
					var run_length: float = _get_liquid_polyline_length(current_run)
					if run_length > best_length:
						best_run = current_run.duplicate()
						best_length = run_length
					current_run.clear()
					current_run.append(clipped_start)

				if current_run[current_run.size() - 1].distance_squared_to(clipped_end) > 0.0001:
					current_run.append(clipped_end)
			elif not current_run.is_empty():
				var run_length: float = _get_liquid_polyline_length(current_run)
				if run_length > best_length:
					best_run = current_run.duplicate()
					best_length = run_length
				current_run.clear()

	if not current_run.is_empty():
		var final_run_length: float = _get_liquid_polyline_length(current_run)
		if final_run_length > best_length:
			best_run = current_run.duplicate()

	return best_run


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
	# Keep every valid fragment returned by Geometry2D. Selecting only the
	# largest one can silently discard shoulder/body sections after clipping.
	var valid_polygons: Array[PackedVector2Array] = []
	for polygon_value in polygons:
		var polygon: PackedVector2Array = _sanitize_liquid_polygon(polygon_value)
		if polygon.size() < 3:
			continue
		var triangle_indices: PackedInt32Array = Geometry2D.triangulate_polygon(polygon)
		if triangle_indices.is_empty() or triangle_indices.size() % 3 != 0:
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
	if fill_units <= 0.0:
		return 0.0
	var frame: Dictionary = _get_liquid_gravity_frame(rect, 0.0)
	var bottom_y: float = rect.position.y + rect.size.y * _window_bottom_ratio
	var top_y: float = rect.position.y + rect.size.y * _window_top_ratio
	var effective_bottom_y: float = bottom_y + _cached_liquid_floor_depth
	var reference_y: float = effective_bottom_y - (
		(effective_bottom_y - top_y) * fill_units / float(CAPACITY)
	)
	var offset: float = reference_y - rect.get_center().y - curve_depth
	var half_plane := _build_gravity_half_plane(
		rect,
		frame,
		offset,
		true,
		curve_depth
	)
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
		var bottom_y: float = rect.position.y + rect.size.y * _window_bottom_ratio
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


func _get_liquid_boundary_curve_depth(fill_units: float) -> float:
	# A full upright vial reaches the chamber's actual top edge, where the
	# projected meniscus should span the complete neck-to-shoulder opening.
	if fill_units >= float(CAPACITY) - 0.0001:
		return 0.0
	return LIQUID_INTERFACE_CURVE_DEPTH


func _get_cached_boundary_offset(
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
	var top_curve_depth: float = _get_liquid_boundary_curve_depth(top_units)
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
	var top_half_plane := _build_gravity_half_plane(
		rect,
		frame,
		top_offset,
		true,
		top_curve_depth,
		top_channel_weight,
		top_wall_clearance
	)
	var clipped_polygons: Array = Geometry2D.intersect_polygons(
		chamber_polygon,
		top_half_plane
	)

	if bottom_units > 0.0001 and not clipped_polygons.is_empty():
		var bottom_curve_depth: float = _get_liquid_boundary_curve_depth(bottom_units)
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
		var bottom_half_plane := _build_gravity_half_plane(
			rect,
			frame,
			bottom_offset,
			false,
			bottom_curve_depth,
			bottom_channel_weight,
			bottom_wall_clearance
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
	var fill_color: Color = liquid_color.lerp(liquid_color.lightened(0.12), 0.10)
	fill_color.a *= band_alpha
	var edge_color: Color = fill_color.darkened(0.10)
	var bottom_color: Color = fill_color.darkened(0.045)
	var center_color: Color = fill_color.lightened(0.18)

	var centre: Vector2 = frame["centre"]
	var normal: Vector2 = frame["normal"]
	var tangent: Vector2 = frame["tangent"]
	var surface_curve: PackedVector2Array = _build_gravity_boundary_curve(
		rect,
		frame,
		top_offset,
		top_curve_depth,
		top_channel_weight,
		top_wall_clearance
	)
	var surface_boundary: PackedVector2Array = _clip_gravity_boundary_to_chamber(
		surface_curve,
		chamber_polygon
	)
	var min_surface_tangent: float = INF
	var max_surface_tangent: float = -INF
	for surface_point in surface_boundary:
		var tangent_distance: float = (surface_point - centre).dot(tangent)
		min_surface_tangent = minf(min_surface_tangent, tangent_distance)
		max_surface_tangent = maxf(max_surface_tangent, tangent_distance)

	var surface_radius_x: float = 0.0
	var surface_center: Vector2 = centre
	if surface_boundary.size() >= 2:
		surface_radius_x = maxf(
			0.0,
			(max_surface_tangent - min_surface_tangent) * 0.5
		)
		var target_tangent: float = (min_surface_tangent + max_surface_tangent) * 0.5
		surface_center = surface_boundary[int(surface_boundary.size() / 2)]
		for surface_index in range(surface_boundary.size() - 1):
			var first_point: Vector2 = surface_boundary[surface_index]
			var second_point: Vector2 = surface_boundary[surface_index + 1]
			var first_tangent: float = (first_point - centre).dot(tangent)
			var second_tangent: float = (second_point - centre).dot(tangent)
			if target_tangent >= first_tangent and target_tangent <= second_tangent:
				var span: float = maxf(0.0001, second_tangent - first_tangent)
				surface_center = first_point.lerp(
					second_point,
					clampf((target_tangent - first_tangent) / span, 0.0, 1.0)
				)
				break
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
			"surface_boundary": surface_boundary,
			"surface_boundary_offset": top_offset,
			"surface_curve_depth": top_curve_depth,
			"surface_depth": clampf(rect.size.y * 0.032, 5.0, 10.0),
			"is_layer_surface": piece_index == 0,
			"is_surface": is_surface and piece_index == 0,
			"is_top_essence": is_surface
		})

	return output_bands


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


func _build_liquid_surface_outer_edge(
	surface_boundary: PackedVector2Array,
	surface_centre: Vector2,
	surface_tangent: Vector2,
	normal: Vector2,
	radius_x: float,
	radius_y: float,
	animate: bool
) -> PackedVector2Array:
	var outer_edge := PackedVector2Array()
	if surface_boundary.size() < 2:
		return outer_edge

	for point_index in range(surface_boundary.size()):
		var normalized_x: float = clampf(
			(surface_boundary[point_index] - surface_centre).dot(surface_tangent)
				/ maxf(1.0, radius_x),
			-1.0,
			1.0
		)
		var ellipse_height: float = sqrt(
			maxf(0.0, 1.0 - normalized_x * normalized_x)
		) * radius_y
		var wave: float = (
			_get_liquid_surface_wave(normalized_x) * 0.20
			if animate
			else 0.0
		)
		# The shared gravity boundary is the fixed attachment edge. The
		# raised half-ellipse extends opposite gravity, into the free space.
		outer_edge.append(
			surface_boundary[point_index]
			- normal * ellipse_height
			+ normal * wave
		)
	return outer_edge


func _build_liquid_surface_cap_polygon(
	surface_boundary: PackedVector2Array,
	outer_edge: PackedVector2Array
) -> PackedVector2Array:
	var cap_polygon := PackedVector2Array()
	if (
		surface_boundary.size() < 2
		or outer_edge.size() != surface_boundary.size()
	):
		return cap_polygon

	for point in surface_boundary:
		cap_polygon.append(point)
	# Both endpoints are already present in the attachment edge.
	for point_index in range(outer_edge.size() - 2, 0, -1):
		cap_polygon.append(outer_edge[point_index])
	return cap_polygon


func _draw_cached_liquid_surface(band: Dictionary) -> void:
	var centre: Vector2 = band["surface_center"]
	var tangent: Vector2 = band["surface_tangent"]
	var normal: Vector2 = band["surface_normal"]
	var radius_x: float = float(band["surface_radius_x"])
	var radius_y: float = float(band["surface_depth"])
	var surface_boundary: PackedVector2Array = band["surface_boundary"]
	if (
		radius_x <= 4.0
		or radius_y <= 0.0
		or surface_boundary.size() < 3
		or _cached_chamber_polygon.size() < 8
	):
		return

	var outer_edge: PackedVector2Array = _build_liquid_surface_outer_edge(
		surface_boundary,
		centre,
		tangent,
		normal,
		radius_x,
		radius_y,
		true
	)
	var surface_polygon: PackedVector2Array = _build_liquid_surface_cap_polygon(
		surface_boundary,
		outer_edge
	)
	var clipped_surfaces: Array = Geometry2D.intersect_polygons(
		surface_polygon,
		_cached_chamber_polygon
	)
	var liquid_color: Color = band["fill_color"]
	var surface_color: Color = liquid_color.lightened(0.06)

	for clipped_value in clipped_surfaces:
		var clipped_surface: PackedVector2Array = _sanitize_liquid_polygon(clipped_value)
		if clipped_surface.size() < 3:
			continue
		var surface_colours := PackedColorArray()
		for point in clipped_surface:
			var outward_weight: float = clampf(
				-(point - centre).dot(normal) / maxf(1.0, radius_y),
				0.0,
				1.0
			)
			var front_weight: float = 0.5 - 0.5 * outward_weight
			surface_colours.append(
				surface_color.darkened(0.07).lerp(
					surface_color.lightened(0.18),
					front_weight
				)
			)
		_draw_triangulated_liquid_polygon(clipped_surface, surface_colours)

	var liquid_alpha: float = float(band["liquid_alpha"])
	var rear_color: Color = liquid_color.darkened(0.30)
	rear_color.a = 0.42 * liquid_alpha
	_draw_clipped_surface_ribbon(surface_boundary, 1.1, rear_color)
	_draw_clipped_surface_ribbon(
		outer_edge,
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





func _draw_glass_back(rect: Rect2) -> void:
	# Draw the far-base reflection before the liquid pass. The liquid then
	# naturally occludes it wherever the chamber is filled.
	draw_texture_rect(BASE_REFRACTION_ART, rect, false, Color.WHITE)


func _draw_glass_overlay() -> void:
	# The complete new-vial artwork is drawn by its retained child CanvasItem.
	# This parent redraw now contains only liquid and interaction effects.
	pass
