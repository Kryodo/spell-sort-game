extends Control

const REVEAL_DURATION := 0.34
const RETRACT_DURATION := 0.24
const GLINT_DURATION := 0.38
const RELEASE_SHIMMER_DURATION := 0.24
const BOTTLE_CAPACITY := 4.0

var _bottle: Control
var _completed: bool = false
var _essence_color: Color = Color(0.45, 0.78, 0.75, 1.0)

var _progress: float = 0.0
var _start_progress: float = 0.0
var _target_progress: float = 0.0
var _animation_elapsed: float = 0.0
var _animation_duration: float = 0.0
var _animating: bool = false

var _glint_elapsed: float = 0.0
var _glint_active: bool = false
var _release_shimmer_elapsed: float = 0.0
var _release_shimmer_active: bool = false


func configure(bottle: Control) -> void:
	_bottle = bottle
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 4
	set_process(false)


func set_completion_state(
	completed: bool,
	essence_color: Color,
	animate: bool = true
) -> void:
	_essence_color = essence_color
	if not animate:
		_completed = completed
		_progress = 1.0 if completed else 0.0
		_start_progress = _progress
		_target_progress = _progress
		_animating = false
		_glint_active = false
		_release_shimmer_active = false
		set_process(false)
		queue_redraw()
		return

	if completed == _completed:
		if completed:
			queue_redraw()
		return

	_completed = completed
	if completed:
		_animate_to(1.0, REVEAL_DURATION, true)
	else:
		_release_shimmer_elapsed = 0.0
		_release_shimmer_active = true
		_animate_to(0.0, RETRACT_DURATION, false)


func prepare_for_awakening() -> void:
	_progress = 0.0
	_start_progress = 0.0
	_target_progress = 0.0
	_animating = false
	_glint_active = false
	_release_shimmer_active = false
	set_process(false)
	queue_redraw()


func reveal_after_awakening(essence_color: Color) -> void:
	if not _completed:
		return
	_essence_color = essence_color
	_animate_to(1.0, REVEAL_DURATION, true)


func _animate_to(target: float, duration: float, play_glint: bool) -> void:
	_start_progress = _progress
	_target_progress = target
	_animation_elapsed = 0.0
	_animation_duration = maxf(0.001, duration)
	_animating = not is_equal_approx(_start_progress, _target_progress)
	_glint_active = play_glint
	_glint_elapsed = 0.0 if play_glint else GLINT_DURATION

	if not _animating and not _glint_active and not _release_shimmer_active:
		set_process(false)
	else:
		set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	if _animating:
		_animation_elapsed += delta
		var amount: float = clampf(_animation_elapsed / _animation_duration, 0.0, 1.0)
		var eased: float
		if _target_progress > _start_progress:
			eased = 1.0 - pow(1.0 - amount, 3.0)
		else:
			eased = amount * amount * (3.0 - 2.0 * amount)
		_progress = lerpf(_start_progress, _target_progress, eased)
		if amount >= 1.0:
			_progress = _target_progress
			_animating = false

	if _glint_active:
		_glint_elapsed += delta
		if _glint_elapsed >= GLINT_DURATION:
			_glint_elapsed = GLINT_DURATION
			_glint_active = false

	if _release_shimmer_active:
		_release_shimmer_elapsed += delta
		if _release_shimmer_elapsed >= RELEASE_SHIMMER_DURATION:
			_release_shimmer_elapsed = RELEASE_SHIMMER_DURATION
			_release_shimmer_active = false

	if not _animating and not _glint_active and not _release_shimmer_active:
		set_process(false)
	queue_redraw()


func _build_ellipse(
	centre: Vector2,
	radius_x: float,
	radius_y: float,
	start_angle: float = 0.0,
	end_angle: float = TAU,
	samples: int = 40
) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(samples + 1):
		var amount: float = float(index) / float(samples)
		var angle: float = lerpf(start_angle, end_angle, amount)
		points.append(
			centre + Vector2(cos(angle) * radius_x, sin(angle) * radius_y)
		)
	return points


func _draw_four_point_glint(centre: Vector2, radius: float, tint: Color) -> void:
	var points := PackedVector2Array([
		centre + Vector2(0.0, -radius),
		centre + Vector2(radius * 0.22, -radius * 0.22),
		centre + Vector2(radius, 0.0),
		centre + Vector2(radius * 0.22, radius * 0.22),
		centre + Vector2(0.0, radius),
		centre + Vector2(-radius * 0.22, radius * 0.22),
		centre + Vector2(-radius, 0.0),
		centre + Vector2(-radius * 0.22, -radius * 0.22)
	])
	draw_colored_polygon(points, tint)


func _draw_release_shimmer(
	centre: Vector2,
	radius_x: float,
	radius_y: float,
	scale_value: float
) -> void:
	if not _release_shimmer_active:
		return
	var amount: float = clampf(
		_release_shimmer_elapsed / RELEASE_SHIMMER_DURATION,
		0.0,
		1.0
	)
	var fade: float = 1.0 - smoothstep(0.0, 1.0, amount)
	var expand: float = 1.0 + amount * 0.52
	var gold := Color(1.0, 0.82, 0.57, 0.0)
	var ring_color := Color(gold.r, gold.g, gold.b, 0.42 * fade)
	var ring := _build_ellipse(
		centre,
		radius_x * expand,
		radius_y * expand,
		0.0,
		TAU,
		32
	)
	draw_polyline(ring, ring_color, maxf(0.8, 1.0 * scale_value), true)

	for spark_index in range(4):
		var angle: float = -PI * 0.5 + float(spark_index) * PI * 0.5
		var direction := Vector2(cos(angle), sin(angle))
		var spark_position := centre + Vector2(
			direction.x * radius_x * (1.0 + amount * 0.82),
			direction.y * radius_y * (1.0 + amount * 1.45)
		)
		draw_circle(
			spark_position,
			1.15 * scale_value * fade,
			Color(1.0, 0.93, 0.77, 0.82 * fade)
		)


func _draw() -> void:
	if not is_instance_valid(_bottle):
		return
	var is_full: bool = (
		float(_bottle.get("_liquid_level")) >= BOTTLE_CAPACITY - 0.001
	)
	if _progress <= 0.001 and not _release_shimmer_active:
		return

	var vessel_rect: Rect2 = _bottle.call("_get_vessel_rect")
	if vessel_rect.size.x <= 0.0 or vessel_rect.size.y <= 0.0:
		return

	var mouth: Vector2 = _bottle.call("get_mouth_local")
	var mouth_profile: Vector2 = _bottle.call("_get_profile_at", 0.025)
	var scale_value: float = clampf(vessel_rect.size.x / 160.0, 0.62, 1.15)
	var radius_x: float = maxf(5.0, vessel_rect.size.x * mouth_profile.y * 0.70)
	var radius_y: float = maxf(2.2, radius_x * 0.22)
	var reveal: float = clampf(_progress, 0.0, 1.0)
	var settle_scale: float = 0.78 + 0.22 * reveal
	var rx: float = radius_x * settle_scale
	var ry: float = radius_y * settle_scale
	var champagne: Color = _essence_color.lerp(
		Color(1.0, 0.94, 0.78, 1.0),
		0.48
	)
	var gold := Color(1.0, 0.78, 0.47, 1.0)

	# A thin translucent membrane sits inside the mouth, rather than forming
	# a separate stopper that would obscure the bottle's glass rim.
	if reveal > 0.001 and is_full:
		var outer_glow := _build_ellipse(
			mouth,
			rx * 1.26,
			ry * 1.65,
			0.0,
			TAU,
			40
		)
		draw_colored_polygon(
			outer_glow,
			Color(gold.r, gold.g, gold.b, 0.075 * reveal)
		)

		var membrane := _build_ellipse(mouth, rx, ry, 0.0, TAU, 40)
		draw_colored_polygon(
			membrane,
			Color(
				_essence_color.r,
				_essence_color.g,
				_essence_color.b,
				0.18 * reveal
			)
		)

		var upper_rim := _build_ellipse(
			mouth,
			rx * 0.96,
			ry * 0.86,
			PI,
			TAU,
			20
		)
		draw_polyline(
			upper_rim,
			Color(champagne.r, champagne.g, champagne.b, 0.46 * reveal),
			maxf(0.8, 1.0 * scale_value),
			true
		)

		var lower_rim := _build_ellipse(
			mouth,
			rx * 0.94,
			ry * 0.92,
			0.0,
			PI,
			20
		)
		draw_polyline(
			lower_rim,
			Color(gold.r, gold.g, gold.b, 0.58 * reveal),
			maxf(0.9, 1.15 * scale_value),
			true
		)

		# A very small central mark makes the seal feel alchemical without
		# turning it into a large rune or another UI indicator.
		_draw_four_point_glint(
			mouth + Vector2(0.0, -0.15 * scale_value),
			1.75 * scale_value,
			Color(champagne.r, champagne.g, champagne.b, 0.76 * reveal)
		)
		draw_circle(
			mouth,
			0.65 * scale_value,
			Color(1.0, 0.98, 0.90, 0.86 * reveal)
		)

	if _glint_active and is_full:
		var glint_amount: float = clampf(_glint_elapsed / GLINT_DURATION, 0.0, 1.0)
		var glint_fade: float = (
			smoothstep(0.0, 0.12, glint_amount)
			* (1.0 - smoothstep(0.58, 1.0, glint_amount))
		)
		var glint_x: float = lerpf(-rx * 0.88, rx * 0.88, smoothstep(0.08, 0.92, glint_amount))
		var glint_position := mouth + Vector2(glint_x, -ry * 0.35)
		draw_line(
			glint_position + Vector2(-3.2, 0.0) * scale_value,
			glint_position + Vector2(3.2, 0.0) * scale_value,
			Color(1.0, 0.97, 0.84, 0.82 * glint_fade),
			maxf(0.8, 1.0 * scale_value),
			true
		)
		draw_line(
			glint_position + Vector2(0.0, -2.6) * scale_value,
			glint_position + Vector2(0.0, 2.6) * scale_value,
			Color(1.0, 0.97, 0.84, 0.82 * glint_fade),
			maxf(0.8, 1.0 * scale_value),
			true
		)
		_draw_four_point_glint(
			glint_position,
			2.1 * scale_value,
			Color(1.0, 0.98, 0.88, 0.92 * glint_fade)
		)

	_draw_release_shimmer(mouth, radius_x, radius_y, scale_value)
