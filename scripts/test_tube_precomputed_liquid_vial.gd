extends "res://scripts/test_tube_cached_liquid_vial.gd"

## Experimental renderer: clipped liquid geometry is converted into one reusable
## ArrayMesh whenever fill, bottle tilt, or size changes. The surface wave is
## applied by a CanvasItem shader instead of rebuilding clipped polygons every frame.

const PRECOMPUTED_SURFACE_SHADER: Shader = preload(
	"res://shaders/test_tube_precomputed_surface.gdshader"
)

var _liquid_mesh_layer: MeshInstance2D
var _liquid_mesh_material: ShaderMaterial
var _precomputed_mesh_dirty: bool = true
var _precomputed_mesh_rect := Rect2()
var _precomputed_mesh_tilt: float = 999.0

var _mesh_vertices := PackedVector2Array()
var _mesh_colors := PackedColorArray()
var _mesh_uvs := PackedVector2Array()
var _mesh_indices := PackedInt32Array()

# Completed colour bands remain unchanged while only the top band drains.
# Cache them per small tilt bucket; the partial top band stays live.
var _geometry_cache_tilt_bucket: int = 2147483647
var _geometry_cache_rect := Rect2()
var _integer_boundary_offset_cache: Dictionary = {}
var _complete_band_geometry_cache: Dictionary = {}




func _ready() -> void:
	super._ready()

	_liquid_mesh_layer = MeshInstance2D.new()
	_liquid_mesh_layer.name = "PrecomputedLiquidMesh"
	_liquid_mesh_layer.z_index = 0
	_liquid_mesh_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	_liquid_mesh_material = ShaderMaterial.new()
	_liquid_mesh_material.shader = PRECOMPUTED_SURFACE_SHADER
	_liquid_mesh_layer.material = _liquid_mesh_material
	add_child(_liquid_mesh_layer)

	# Keep the liquid between the mouth-lip overlay and the full glass artwork.
	# The mouth lip has z_index 6 and therefore remains in front of this mesh.
	move_child(_liquid_mesh_layer, 1)
	_update_liquid_mesh_transform()


func _invalidate_liquid_geometry() -> void:
	_precomputed_mesh_dirty = true
	super._invalidate_liquid_geometry()


func _clear_precomputed_geometry_cache() -> void:
	_geometry_cache_tilt_bucket = 2147483647
	_geometry_cache_rect = Rect2()
	_integer_boundary_offset_cache.clear()
	_complete_band_geometry_cache.clear()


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


func set_contents(contents: Array) -> void:
	_clear_precomputed_geometry_cache()
	super.set_contents(contents)


func set_vial_art(texture: Texture2D) -> void:
	_clear_precomputed_geometry_cache()
	super.set_vial_art(texture)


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
	_complete_band_geometry_cache[cache_key] = built_bands
	return built_bands


func _should_redraw_liquid_each_frame() -> bool:
	# The meniscus is animated by the precomputed surface shader. Static
	# glass and parent-control drawing need no idle refresh.
	return false


func _process(delta: float) -> void:
	super._process(delta)

	if is_instance_valid(_liquid_mesh_material):
		_liquid_mesh_material.set_shader_parameter(
			"liquid_state",
			Vector4(_surface_wave_phase, _surface_activity, _slosh, 1.0)
		)
	_update_liquid_mesh_transform()


func _draw_liquid(_rect: Rect2) -> void:
	if _window_profile.size() < 8 or _visual_contents.is_empty() or _liquid_level <= 0.001:
		if is_instance_valid(_liquid_mesh_layer):
			_liquid_mesh_layer.mesh = null
			_liquid_mesh_layer.visible = false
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


func _rebuild_precomputed_liquid_mesh(rect: Rect2) -> void:
	_mesh_vertices.clear()
	_mesh_colors.clear()
	_mesh_uvs.clear()
	_mesh_indices.clear()

	if _cached_liquid_bands.is_empty() or _cached_chamber_polygon.size() < 8:
		_liquid_mesh_layer.mesh = null
		_liquid_mesh_layer.visible = false
		_precomputed_mesh_dirty = false
		_precomputed_mesh_rect = rect
		_precomputed_mesh_tilt = _tilt
		return

	# 1. Draw each layer's surface behind the partition, as in the reference renderer.
	for band_value in _cached_liquid_bands:
		var band: Dictionary = band_value
		if bool(band["is_layer_surface"]):
			_append_precomputed_surface(band)

	# 2. Composite all coloured bodies from bottom to top.
	var active_surface: Dictionary = {}
	for band_value in _cached_liquid_bands:
		var band: Dictionary = band_value
		_append_precomputed_polygon(
			band["polygon"],
			band["vertex_colors"],
			false
		)
		if bool(band["is_surface"]):
			active_surface = band

	# 3. Draw only the exposed surface in front of the liquid bodies.
	if not active_surface.is_empty():
		_append_precomputed_surface(active_surface)
		_liquid_mesh_material.set_shader_parameter(
			"surface_normal",
			active_surface["surface_normal"]
		)

	if _mesh_indices.is_empty():
		_liquid_mesh_layer.mesh = null
		_liquid_mesh_layer.visible = false
	else:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _mesh_vertices
		arrays[Mesh.ARRAY_COLOR] = _mesh_colors
		arrays[Mesh.ARRAY_TEX_UV] = _mesh_uvs
		arrays[Mesh.ARRAY_INDEX] = _mesh_indices

		var precomputed_mesh := ArrayMesh.new()
		precomputed_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_liquid_mesh_layer.mesh = precomputed_mesh
		_liquid_mesh_layer.visible = true

	_precomputed_mesh_rect = rect
	_precomputed_mesh_tilt = _tilt
	_precomputed_mesh_dirty = false


func _append_precomputed_polygon(
	polygon: PackedVector2Array,
	vertex_colors: PackedColorArray,
	is_animated_surface: bool,
	surface_centre: Vector2 = Vector2.ZERO,
	surface_tangent: Vector2 = Vector2.RIGHT,
	surface_radius_x: float = 1.0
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
			_mesh_uvs.append(Vector2(normalized_x, 1.0))
		else:
			_mesh_uvs.append(Vector2.ZERO)

	for index_value in triangle_indices:
		_mesh_indices.append(vertex_offset + int(index_value))


func _append_precomputed_surface(band: Dictionary) -> void:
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
	var surface_color: Color = liquid_color.lightened(0.06)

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
					surface_color.lightened(0.18),
					front_weight
				)
			)
		_append_precomputed_polygon(
			clipped_surface,
			surface_colors,
			true,
			centre,
			tangent,
			radius_x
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
		radius_x
	)
	_append_precomputed_surface_ribbon(
		front_edge,
		1.2,
		Color(0.96, 1.0, 0.94, 0.24 * liquid_alpha),
		centre,
		tangent,
		radius_x
	)


func _append_precomputed_surface_ribbon(
	edge_points: PackedVector2Array,
	width: float,
	color: Color,
	surface_centre: Vector2,
	surface_tangent: Vector2,
	surface_radius_x: float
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
			surface_radius_x
		)


func _update_liquid_mesh_transform() -> void:
	if not is_instance_valid(_liquid_mesh_layer):
		return

	var pivot := Vector2(size.x * 0.5, size.y * 0.86)
	_liquid_mesh_layer.position = (
		pivot
		+ Vector2(0.0, -_lift)
		- pivot.rotated(_tilt) * _draw_scale
	)
	_liquid_mesh_layer.rotation = _tilt
	_liquid_mesh_layer.scale = Vector2(_draw_scale, _draw_scale)
