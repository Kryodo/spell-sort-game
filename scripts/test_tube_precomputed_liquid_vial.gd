extends "res://scripts/test_tube_cached_liquid_vial.gd"

## Experimental renderer: clipped liquid geometry is converted into one reusable
## ArrayMesh whenever fill, bottle tilt, or size changes. The surface wave is
## applied by a CanvasItem shader instead of rebuilding clipped polygons every frame.

const PRECOMPUTED_SURFACE_SHADER: Shader = preload(
	"res://shaders/test_tube_precomputed_surface.gdshader"
)
const REFERENCE_AREA_CURVE_SAMPLES := 48
const COMPLETION_AWAKEN_DURATION := 2.52
const IDLE_SURFACE_ACTIVITY := 0.18
const IDLE_STATE_EPSILON := 0.001

class CompletionDustLayer extends Control:
	const MOTE_COUNT := 42
	const NECK_SWIRL_MOTE_COUNT := 16
	const IGNITION_SPARK_COUNT := 9
	const RISE_DURATION := 1.58
	const NECK_SWIRL_START := 1.42
	const NECK_SWIRL_DURATION := 1.05

	var _bottle: Control
	var _front_pass: bool = false

	func configure(bottle: Control, front_pass: bool) -> void:
		_bottle = bottle
		_front_pass = front_pass
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		z_index = 3 if front_pass else 0
		set_process(false)

	func _seed(index: int, salt: float) -> float:
		var value: float = sin(float(index) * 12.9898 + salt * 78.233) * 43758.5453
		return fposmod(value, 1.0)

	func _draw_soft_spark(
		position: Vector2,
		radius: float,
		spark_color: Color,
		alpha: float,
		scale_value: float
	) -> void:
		if alpha <= 0.002:
			return
		draw_circle(
			position,
			radius * 3.5,
			Color(spark_color.r, spark_color.g, spark_color.b, 0.22 * alpha)
		)
		draw_circle(
			position,
			radius * 1.05,
			Color(spark_color.r, spark_color.g, spark_color.b, 0.98 * alpha)
		)
		draw_circle(
			position,
			maxf(0.65, radius * 0.32),
			Color(1.0, 0.98, 0.88, 0.82 * alpha)
		)

	func _draw() -> void:
		if not is_instance_valid(_bottle):
			return
		if not bool(_bottle.get("_completion_awaken_active")):
			return

		var elapsed: float = float(_bottle.get("_completion_awaken_elapsed"))
		var essence_color: Color = _bottle.get("_completion_awaken_color")
		var rect: Rect2 = _bottle.call("_get_vessel_rect")
		if rect.size.x <= 0.0 or rect.size.y <= 0.0:
			return

		var scale_value: float = clampf(rect.size.x / 160.0, 0.62, 1.15)
		var finale_fade: float = 1.0 - smoothstep(2.26, 2.52, elapsed)
		if finale_fade <= 0.001:
			return

		var champagne: Color = essence_color.lerp(Color(1.0, 0.93, 0.77, 1.0), 0.40)
		var gold := Color(1.0, 0.76, 0.43, 1.0)
		var bright_essence: Color = essence_color.lerp(Color(1.0, 0.98, 0.88, 1.0), 0.62)
		var centre_x: float = rect.get_center().x
		var base_point := Vector2(centre_x, rect.position.y + rect.size.y * 0.91)
		# Anchor the finish to the actual mouth opening, then lift its centre
		# above the rim so the essence visibly escapes the glass.
		var mouth_point: Vector2 = _bottle.call("get_mouth_local")
		var neck_point: Vector2 = mouth_point + Vector2(0.0, -8.0 * scale_value)

		# A quick ignition makes the magic feel as though it starts inside the vial.
		if _front_pass and elapsed < 0.38:
			var ignition_progress: float = clampf(elapsed / 0.38, 0.0, 1.0)
			var ignition_ease: float = 1.0 - pow(1.0 - ignition_progress, 2.2)
			var ignition_fade: float = 1.0 - smoothstep(0.18, 1.0, ignition_progress)
			var ignition_radius: float = (3.8 + ignition_ease * 13.0) * scale_value
			draw_circle(
				base_point,
				ignition_radius * 0.72,
				Color(
					bright_essence.r,
					bright_essence.g,
					bright_essence.b,
					0.10 * ignition_fade
				)
			)
			for spark_index in range(IGNITION_SPARK_COUNT):
				var spark_angle: float = (
					TAU * float(spark_index) / float(IGNITION_SPARK_COUNT)
					+ _seed(spark_index, 2.7) * 0.38
				)
				var spark_distance: float = (
					5.0 + ignition_ease * (9.0 + _seed(spark_index, 4.1) * 11.0)
				) * scale_value
				var spark_position := base_point + Vector2(
					cos(spark_angle) * spark_distance,
					sin(spark_angle) * spark_distance * 0.34 - ignition_ease * 5.0 * scale_value
				)
				var spark_alpha: float = ignition_fade * finale_fade
				var spark_color: Color = gold if spark_index % 3 == 0 else bright_essence
				var spark_radius: float = (1.0 + _seed(spark_index, 6.4) * 0.8) * scale_value
				_draw_soft_spark(
					spark_position,
					spark_radius,
					spark_color,
					spark_alpha,
					scale_value
				)

		# The main swarm has several personalities: tight curls, wide swoops,
		# little stalls and quick darts. No two motes share the same orbit.
		for mote_index in range(MOTE_COUNT):
			var seed_a: float = _seed(mote_index, 1.7)
			var seed_b: float = _seed(mote_index, 5.3)
			var seed_c: float = _seed(mote_index, 9.1)
			var birth_time: float = seed_a * 0.17
			var particle_age: float = elapsed - birth_time
			var particle_duration: float = RISE_DURATION * (0.88 + seed_b * 0.24)
			if particle_age < 0.0 or particle_age > particle_duration:
				continue

			var travel: float = clampf(particle_age / particle_duration, 0.0, 1.0)
			var rise: float = smoothstep(0.0, 1.0, travel)
			var normalized_y: float = lerpf(0.91, 0.105, rise)
			var phase: float = seed_a * TAU
			var path_mode: int = mote_index % 4
			match path_mode:
				0:
					normalized_y += sin(travel * TAU * 0.78 + phase) * 0.022
				1:
					normalized_y += sin(travel * TAU * 1.24 + phase) * 0.052 * sin(PI * travel)
				2:
					normalized_y -= 0.072 * sin(PI * travel)
				_:
					normalized_y += sin(travel * TAU * 1.85 + phase) * 0.031
			normalized_y = clampf(normalized_y, 0.085, 0.95)

			var profile: Vector2 = _bottle.call("_get_profile_at", normalized_y)
			var glass_half_width: float = rect.size.x * profile.y
			var turn_count: float = lerpf(0.58, 1.56, seed_b)
			var spin_direction: float = -1.0 if seed_c < 0.16 else 1.0
			var loop_amount: float = sin(travel * TAU * (0.62 + seed_c * 0.55) + phase)
			var orbit_angle: float = (
				phase
				+ spin_direction * TAU * turn_count * rise
				+ loop_amount * (0.16 + seed_b * 0.18)
				+ sin(travel * TAU * 2.1 + phase * 1.7) * 0.11
			)
			var orbit_sway: float = sin(travel * TAU * (1.1 + seed_a) + phase) * (
				2.0 + seed_c * 3.5
			)
			var orbit_gap: float = lerpf(1.0, 10.0, seed_b)
			if path_mode == 1:
				orbit_gap += 3.0 * sin(travel * TAU + phase)
			elif path_mode == 2:
				orbit_gap -= 1.8
			var orbit_radius: float = maxf(2.0, glass_half_width + orbit_gap + orbit_sway)
			var side_offset: float = sin(orbit_angle) * orbit_radius
			if path_mode == 3:
				side_offset += sin(travel * PI * 2.0 + phase) * 4.0 * scale_value
			var mote_position := Vector2(
				centre_x + side_offset,
				rect.position.y + rect.size.y * normalized_y
					+ cos(orbit_angle + phase * 0.3) * (0.8 + seed_a * 1.8) * scale_value
			)

			var depth: float = cos(orbit_angle)
			var depth_visibility: float
			if _front_pass:
				depth_visibility = smoothstep(-0.22, 0.24, depth)
			else:
				depth_visibility = 1.0 - smoothstep(-0.24, 0.22, depth)
			if depth_visibility <= 0.002:
				continue

			var particle_fade: float = (
				smoothstep(0.015, 0.14, travel)
				* (1.0 - smoothstep(0.80, 1.0, travel))
				* finale_fade
				* depth_visibility
			)
			if not _front_pass:
				particle_fade *= 0.38
			if particle_fade <= 0.001:
				continue

			var is_leader: bool = mote_index % 7 == 0
			var particle_radius: float = (
				0.92 + seed_c * 1.42 + (0.92 if is_leader else 0.0)
			) * scale_value
			var mote_color: Color = essence_color.lerp(champagne, 0.26 + seed_b * 0.24)
			if mote_index % 8 == 0:
				mote_color = gold
			elif is_leader:
				mote_color = bright_essence

			_draw_soft_spark(
				mote_position,
				particle_radius,
				mote_color,
				particle_fade,
				scale_value
			)

			# A short, varied tail gives the faster motes a sense of acceleration.
			if mote_index % 2 == 0:
				var tangent := Vector2(
					cos(orbit_angle) * spin_direction * 0.74 + loop_amount * 0.18,
					-1.0
				).normalized()
				var tail_length: float = (3.0 + seed_b * 5.2) * scale_value
				var tail_color := Color(
					mote_color.r,
					mote_color.g,
					mote_color.b,
					0.48 * particle_fade
				)
				draw_line(
					mote_position - tangent * tail_length,
					mote_position + tangent * tail_length * 0.20,
					tail_color,
					maxf(0.75, (0.85 + seed_b * 0.35) * scale_value),
					true
				)

			# Larger sparks occasionally catch the glass with a quick warm glint.
			if _front_pass and is_leader and absf(sin(orbit_angle)) > 0.66:
				var glint_pulse: float = pow(
					maxf(0.0, sin(elapsed * (10.0 + seed_a * 7.0) + phase)),
					6.0
				)
				if glint_pulse > 0.22:
					var edge_x: float = centre_x + signf(sin(orbit_angle)) * (
						glass_half_width - 0.8 * scale_value
					)
					var glint_position := Vector2(edge_x, mote_position.y)
					draw_line(
						glint_position + Vector2(-1.6, -3.2) * scale_value,
						glint_position + Vector2(1.6, 3.2) * scale_value,
						Color(1.0, 0.97, 0.84, 0.68 * glint_pulse * particle_fade),
						maxf(0.8, 1.0 * scale_value),
						true
					)

			# Occasional asymmetric twinkles make the swarm feel irregular, not sequenced.
			if _front_pass and (mote_index % 6 == 2 or is_leader):
				var twinkle: float = pow(
					maxf(0.0, sin(elapsed * (11.0 + seed_c * 5.0) + phase * 1.3)),
					8.0
				)
				if twinkle > 0.50:
					var ray_length: float = (2.0 + twinkle * 2.6) * scale_value
					var ray_direction := Vector2(
						cos(phase + elapsed * 1.4),
						sin(phase + elapsed * 1.4)
					)
					var sparkle_color := Color(
						1.0,
						0.98,
						0.89,
						0.78 * twinkle * particle_fade
					)
					draw_line(
						mote_position - ray_direction * ray_length,
						mote_position + ray_direction * ray_length,
						sparkle_color,
						maxf(0.7, 0.9 * scale_value),
						true
					)
					draw_line(
						mote_position - ray_direction.orthogonal() * ray_length * 0.58,
						mote_position + ray_direction.orthogonal() * ray_length * 0.58,
						sparkle_color,
						maxf(0.65, 0.75 * scale_value),
						true
					)

		# The swarm gathers into a small essence eddy at the neck instead of
		# exploding outward. Its motes circle once or twice, then drift upward
		# as the glow gently dissolves.
		if _front_pass:
			var swirl_progress: float = clampf(
				(elapsed - NECK_SWIRL_START) / NECK_SWIRL_DURATION,
				0.0,
				1.0
			)
			if elapsed >= NECK_SWIRL_START and swirl_progress < 1.0:
				var swirl_ease: float = smoothstep(0.0, 1.0, swirl_progress)
				var swirl_fade: float = (
					smoothstep(0.0, 0.08, swirl_progress)
					* (1.0 - smoothstep(0.62, 1.0, swirl_progress))
					* finale_fade
				)
				var gathered_glow: float = pow(maxf(0.0, sin(PI * swirl_progress)), 1.35)
				var glow_center: Vector2 = neck_point + Vector2(0.0, -2.0 * scale_value)
				draw_circle(
					glow_center,
					(5.0 + gathered_glow * 5.5) * scale_value,
					Color(
						bright_essence.r,
						bright_essence.g,
						bright_essence.b,
						0.12 * gathered_glow * swirl_fade
					)
				)

				for swirl_index in range(NECK_SWIRL_MOTE_COUNT):
					var swirl_seed: float = _seed(swirl_index, 17.3)
					var swirl_variation: float = _seed(swirl_index, 21.9)
					var swirl_phase: float = swirl_seed * TAU
					var swirl_direction: float = -1.0 if swirl_index % 5 == 0 else 1.0
					var rotations: float = lerpf(0.88, 1.52, swirl_variation)
					var swirl_angle: float = (
						swirl_phase
						+ swirl_direction * TAU * rotations * swirl_ease
						+ sin(swirl_progress * TAU + swirl_phase) * 0.16
					)
					var orbit_radius: float = (
						2.8
						+ swirl_variation * 5.8
						+ sin(swirl_progress * TAU + swirl_phase) * 1.15
					) * scale_value
					# Keep the tight orbit at first, then let each mote peel
					# away on its own radial path in every direction.
					var dispersion: float = smoothstep(0.40, 0.94, swirl_progress)
					var dispersion_direction := Vector2(
						cos(swirl_phase),
						sin(swirl_phase)
					).normalized()
					var dispersion_distance: float = (
						10.0 + swirl_variation * 11.0
					) * dispersion * scale_value
					var orbit_offset := Vector2(
						cos(swirl_angle) * orbit_radius,
						sin(swirl_angle) * orbit_radius * 0.34
					)
					var swirl_position: Vector2 = (
						neck_point
						+ orbit_offset
						+ dispersion_direction * dispersion_distance
					)
					var swirl_alpha: float = swirl_fade * (0.64 + swirl_variation * 0.36)
					var swirl_color: Color = gold if swirl_index % 6 == 0 else bright_essence.lerp(champagne, swirl_variation * 0.30)
					var swirl_radius: float = (
						1.0 + swirl_seed * 1.2
						+ (0.45 if swirl_index % 5 == 1 else 0.0)
					) * scale_value
					_draw_soft_spark(
						swirl_position,
						swirl_radius,
						swirl_color,
						swirl_alpha,
						scale_value
					)

					var orbit_tangent := Vector2(
						-sin(swirl_angle) * swirl_direction,
						cos(swirl_angle) * 0.34 - 0.38
					).normalized()
					var motion_direction: Vector2 = (
						orbit_tangent.lerp(dispersion_direction, dispersion * 0.82)
					).normalized()
					var swirl_tail: float = (3.2 + swirl_variation * 3.4) * scale_value
					draw_line(
						swirl_position - motion_direction * swirl_tail,
						swirl_position,
						Color(
							swirl_color.r,
							swirl_color.g,
							swirl_color.b,
							0.46 * swirl_alpha
						),
						maxf(0.75, 0.9 * scale_value),
						true
					)

var _completion_awaken_active: bool = false
var _completion_awaken_elapsed: float = 0.0
var _completion_awaken_color: Color = Color.WHITE
var _completion_dust_back: Control
var _completion_dust_front: Control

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






class LiquidBoundaryDebugOverlay extends Control:
	var _bottle: Control

	func configure(bottle: Control) -> void:
		_bottle = bottle
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 5
		z_as_relative = true
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(_bottle):
			return

		# Cyan traces the exact inset chamber polygon used to clip the liquid.
		var chamber: PackedVector2Array = _bottle.get("_cached_chamber_polygon")
		if chamber.size() >= 3:
			var chamber_outline := chamber.duplicate()
			chamber_outline.append(chamber[0])
			draw_polyline(
				chamber_outline,
				Color(0.10, 0.96, 0.88, 0.96),
				1.35,
				true
			)

		# Gold traces every actual clipped liquid-band polygon, making all
		# colour separators and their side/floor contacts visible for diagnosis.
		var bands: Array = _bottle.get("_cached_liquid_bands")
		for band_value in bands:
			if not band_value is Dictionary:
				continue
			var band: Dictionary = band_value
			var polygon: PackedVector2Array = band.get(
				"polygon",
				PackedVector2Array()
			)
			if polygon.size() < 3:
				continue
			var band_outline := polygon.duplicate()
			band_outline.append(polygon[0])
			draw_polyline(
				band_outline,
				Color(0.015, 0.045, 0.075, 0.92),
				3.0,
				true
			)
			draw_polyline(
				band_outline,
				Color(1.0, 0.84, 0.24, 0.98),
				1.25,
				true
			)


var _debug_boundary_overlay: LiquidBoundaryDebugOverlay
var _debug_separator_guides_enabled: bool = false


func _ready() -> void:
	super._ready()

	_completion_dust_back = CompletionDustLayer.new()
	_completion_dust_back.name = "CompletionDustBehindGlass"
	_completion_dust_back.call("configure", self, false)
	_artwork_transform.add_child(_completion_dust_back)
	_artwork_transform.move_child(_completion_dust_back, 0)

	_completion_dust_front = CompletionDustLayer.new()
	_completion_dust_front.name = "CompletionDustInFrontOfGlass"
	_completion_dust_front.call("configure", self, true)
	_artwork_transform.add_child(_completion_dust_front)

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

	_debug_boundary_overlay = LiquidBoundaryDebugOverlay.new()
	_debug_boundary_overlay.name = "DebugLiquidBoundaryGuides"
	add_child(_debug_boundary_overlay)
	_debug_boundary_overlay.configure(self)
	_debug_boundary_overlay.visible = _debug_separator_guides_enabled

	_update_liquid_mesh_transform()


func set_debug_separator_guides(enabled: bool) -> void:
	_debug_separator_guides_enabled = enabled
	if is_instance_valid(_debug_boundary_overlay):
		_debug_boundary_overlay.visible = enabled
		_debug_boundary_overlay.queue_redraw()


func _invalidate_liquid_geometry() -> void:
	_precomputed_mesh_dirty = true
	super._invalidate_liquid_geometry()
	if is_instance_valid(_debug_boundary_overlay):
		_debug_boundary_overlay.queue_redraw()


func _on_vial_resized() -> void:
	super._on_vial_resized()
	# The mesh transform used to be refreshed by _process every frame.
	# Update it directly now that settled vials can sleep.
	_update_liquid_mesh_transform()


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


func setup(index: int, label: String, variant: int, palette: Dictionary, contents: Array) -> void:
	_clear_precomputed_geometry_cache()
	super.setup(index, label, variant, palette, contents)
	_reset_pour_surface_state()
	_reset_completion_awakening()
	_wake_render_processing()


func set_contents(contents: Array) -> void:
	_clear_precomputed_geometry_cache()
	super.set_contents(contents)
	_reset_pour_surface_state()
	_reset_completion_awakening()
	_wake_render_processing()


func set_preview(contents: Array, level: float) -> void:
	super.set_preview(contents, level)
	_wake_render_processing()


func set_feedback(selected: bool, targeted: bool, dragging: bool) -> void:
	super.set_feedback(selected, targeted, dragging)
	_wake_render_processing()


func set_drag_motion(active: bool) -> void:
	super.set_drag_motion(active)
	_wake_render_processing()


func set_pose(pose: Vector2) -> void:
	super.set_pose(pose)
	_wake_render_processing()


func set_draw_scale(value: float) -> void:
	super.set_draw_scale(value)
	_wake_render_processing()


func reset_motion() -> void:
	super.reset_motion()
	_wake_render_processing()


func trigger_slosh(strength: float = 0.12) -> void:
	super.trigger_slosh(strength)
	_wake_render_processing()


func set_front_mouth_lip_active(active: bool) -> void:
	super.set_front_mouth_lip_active(active)
	if active:
		_wake_render_processing()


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


func set_vial_art(texture: Texture2D) -> void:
	_clear_precomputed_geometry_cache()
	super.set_vial_art(texture)
	_reset_pour_surface_state()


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

	var boundary_offset: float = super._get_cached_boundary_offset(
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
		return super._build_cached_liquid_band(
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

	var built_bands: Array[Dictionary] = super._build_cached_liquid_band(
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
	var tangent_span: float = float(frame["tangent_span"])
	var bottom_y: float = rect.position.y + rect.size.y * _window_bottom_ratio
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
	# intersect it. The curve is still evaluated from the exact same formula.
	const HORIZONTAL_MARGIN := 8.0
	var left_x: float = min_x - HORIZONTAL_MARGIN
	var right_x: float = max_x + HORIZONTAL_MARGIN
	var boundary := PackedVector2Array()
	for sample_index in range(REFERENCE_AREA_CURVE_SAMPLES + 1):
		var tangent_distance: float = lerpf(
			left_x - centre.x,
			right_x - centre.x,
			float(sample_index) / float(REFERENCE_AREA_CURVE_SAMPLES)
		)
		var normalized_distance: float = tangent_distance / tangent_span
		var curve: float = curve_depth * maxf(
			0.0,
			1.0 - normalized_distance * normalized_distance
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
		return super._get_gravity_boundary_offset(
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


func play_completion_awakening(essence_color: Color) -> void:
	if _visual_contents.is_empty() or _liquid_level < float(CAPACITY) - 0.001:
		return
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


func _should_redraw_liquid_each_frame() -> bool:
	# The meniscus is animated by the precomputed surface shader. Static
	# glass and parent-control drawing need no idle refresh.
	return false


func _process(delta: float) -> void:
	super._process(delta)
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
	if is_instance_valid(_debug_boundary_overlay):
		_debug_boundary_overlay.queue_redraw()
	if _cached_liquid_bands.is_empty():
		return

	# This first mesh pass intentionally omits the procedural window bubbles
	# and surface-impact ripples. They remain intact in the reference renderer;
	# excluding them here isolates the cost and appearance of cached liquid geometry.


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

		# Hidden layer ellipses are laid down first. The completed bodies
		# composite over them from bottom to top, matching the original order.
		for band_index in range(active_band_start):
			var band: Dictionary = _cached_liquid_bands[band_index]
			if bool(band["is_layer_surface"]):
				_append_precomputed_surface(band)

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
		var expected_boundary_offset: float = boundary_offset + (
			curve_depth * maxf(0.0, 1.0 - curve_position * curve_position)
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

	if is_instance_valid(_debug_boundary_overlay):
		_debug_boundary_overlay.position = mesh_position
		_debug_boundary_overlay.rotation = _tilt
		_debug_boundary_overlay.scale = Vector2(_draw_scale, _draw_scale)
		_debug_boundary_overlay.size = size
