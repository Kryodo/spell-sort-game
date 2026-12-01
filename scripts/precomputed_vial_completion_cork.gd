extends Control

const INSERT_DURATION := 0.56
const EXTRACT_DURATION := 0.28
const GLINT_DURATION := 0.28
const RELEASE_SPARK_DURATION := 0.26

# Mouth measurements taken from SpellSort_LabBottle_Glass.svg (160x365).
const MOUTH_OUTER_HALF_WIDTH_RATIO := 28.0 / 160.0
const MOUTH_OPENING_HALF_WIDTH_RATIO := 21.4 / 160.0
const MOUTH_OPENING_HALF_HEIGHT_RATIO := 6.2 / 365.0

const CORK_SOUND_SAMPLE_RATE := 24000
const CORK_SOUND_DURATION := 0.72

static var _shared_completion_sound: AudioStreamWAV

var _audio_player: AudioStreamPlayer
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
var _release_spark_elapsed: float = 0.0
var _release_spark_active: bool = false
var _preview_full: bool = true


func configure(bottle: Control) -> void:
	_bottle = bottle
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 4

	# Build this short PCM effect once per cork layer. No audio asset is
	# imported, and no sample generation runs during gameplay.
	_audio_player = AudioStreamPlayer.new()
	_audio_player.name = "CompletionCorkAudio"
	_audio_player.volume_db = -7.0
	if _shared_completion_sound == null:
		_shared_completion_sound = _build_completion_sound_stream()
	_audio_player.stream = _shared_completion_sound
	add_child(_audio_player)

	set_process(false)


func set_completion_state(
	completed: bool,
	essence_color: Color,
	animate: bool = true
) -> void:
	_essence_color = essence_color
	if not animate:
		_stop_completion_sound()
		_completed = completed
		_progress = 1.0 if completed else 0.0
		_start_progress = _progress
		_target_progress = _progress
		_animating = false
		_glint_active = false
		_release_spark_active = false
		set_process(false)
		queue_redraw()
		return

	if completed == _completed:
		if completed:
			queue_redraw()
		return

	_completed = completed
	if completed:
		_release_spark_active = false
		_animate_to(1.0, INSERT_DURATION, true)
	else:
		_start_release_sparks()
		if _animating and is_zero_approx(_target_progress):
			queue_redraw()
		else:
			_animate_to(0.0, EXTRACT_DURATION, false)


func set_preview_full(is_full: bool) -> void:
	if is_full == _preview_full:
		return
	_preview_full = is_full

	if not is_full:
		if _progress > 0.001:
			_start_release_sparks()
			_animate_to(0.0, EXTRACT_DURATION, false)
	elif _completed and _progress < 0.999 and (
		not _animating or _target_progress < 0.999
	):
		_release_spark_active = false
		_animate_to(1.0, INSERT_DURATION, true)


func prepare_for_awakening() -> void:
	_stop_completion_sound()
	_progress = 0.0
	_start_progress = 0.0
	_target_progress = 0.0
	_animating = false
	_glint_active = false
	_release_spark_active = false
	set_process(false)
	queue_redraw()


func reveal_after_awakening(essence_color: Color) -> void:
	if not _completed:
		return
	_essence_color = essence_color
	_release_spark_active = false
	_animate_to(1.0, INSERT_DURATION, true)


func _start_release_sparks() -> void:
	_release_spark_elapsed = 0.0
	_release_spark_active = true


func _play_completion_sound() -> void:
	if not is_instance_valid(_audio_player) or _audio_player.stream == null:
		return
	if _audio_player.playing:
		_audio_player.stop()
	_audio_player.play()


func _stop_completion_sound() -> void:
	if is_instance_valid(_audio_player) and _audio_player.playing:
		_audio_player.stop()


func _build_completion_sound_stream() -> AudioStreamWAV:
	var sample_count: int = int(CORK_SOUND_SAMPLE_RATE * CORK_SOUND_DURATION)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)
	samples.fill(0.0)

	var random := RandomNumberGenerator.new()
	random.seed = 284713
	var filtered_noise: float = 0.0

	for sample_index in range(sample_count):
		var time: float = float(sample_index) / float(CORK_SOUND_SAMPLE_RATE)
		var sample: float = 0.0

		# A quiet, rising air movement as the cork drops toward the mouth.
		if time < 0.205:
			var sweep_amount: float = time / 0.205
			var sweep_envelope: float = sin(sweep_amount * PI)
			filtered_noise = lerpf(
				filtered_noise,
				random.randf_range(-1.0, 1.0),
				0.16
			)
			var sweep_phase: float = TAU * (
				720.0 * time - 863.4 * time * time
			)
			sample += sin(sweep_phase) * 0.025 * sweep_envelope
			sample += filtered_noise * 0.055 * sweep_envelope

		# Soft, woody seating impact. The low body tone decays quickly;
		# a very short noise transient gives the impact a defined attack.
		var impact_age: float = time - 0.195
		if impact_age >= 0.0:
			var body_decay: float = exp(-impact_age * 31.0)
			var body_phase: float = TAU * (
				96.0 * impact_age - 34.0 * impact_age * impact_age
			)
			sample += sin(body_phase) * 0.19 * body_decay
			if impact_age < 0.018:
				var click_decay: float = exp(-impact_age * 230.0)
				sample += random.randf_range(-1.0, 1.0) * 0.035 * click_decay

		# A small secondary wooden tap follows the main seating thump.
		var tap_age: float = time - 0.255
		if tap_age >= 0.0:
			var tap_decay: float = exp(-tap_age * 58.0)
			sample += sin(TAU * 238.0 * tap_age) * 0.052 * tap_decay

		# Delicate glass resonance at the rim, kept softer than the cork body.
		var glass_age: float = time - 0.292
		if glass_age >= 0.0:
			var glass_decay: float = exp(-glass_age * 39.0)
			sample += sin(TAU * 1540.0 * glass_age) * 0.026 * glass_decay
			sample += sin(TAU * 2260.0 * glass_age) * 0.010 * glass_decay

		# Two gentle, slightly overlapping chime partials follow the visual
		# neck glint. They fade naturally instead of sounding like a UI ping.
		var chime_age: float = time - 0.425
		if chime_age >= 0.0:
			var chime_attack: float = 1.0 - exp(-chime_age * 85.0)
			var chime_decay: float = exp(-chime_age * 17.0)
			sample += (
				sin(TAU * 1318.5 * chime_age)
				* 0.047
				* chime_attack
				* chime_decay
			)
			sample += (
				sin(TAU * 1976.0 * chime_age)
				* 0.020
				* chime_attack
				* chime_decay
			)

		# A tiny high shimmer trails the glint without adding another hard hit.
		var shimmer_age: float = time - 0.485
		if shimmer_age >= 0.0:
			var shimmer_decay: float = exp(-shimmer_age * 24.0)
			sample += sin(TAU * 2640.0 * shimmer_age) * 0.010 * shimmer_decay

		samples[sample_index] = clampf(sample, -0.85, 0.85)

	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	for sample_index in range(sample_count):
		var pcm_value: int = int(round(samples[sample_index] * 32767.0))
		pcm.encode_s16(sample_index * 2, pcm_value)

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = CORK_SOUND_SAMPLE_RATE
	stream.stereo = false
	stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	stream.data = pcm
	return stream


func _animate_to(target: float, duration: float, play_glint: bool) -> void:
	var should_play_insert_sound: bool = (
		target > _progress + 0.001
		and play_glint
	)
	_start_progress = _progress
	_target_progress = target
	_animation_elapsed = 0.0
	_animation_duration = maxf(0.001, duration)
	_animating = not is_equal_approx(_start_progress, _target_progress)
	_glint_active = play_glint
	# Delay the glint until the cork is almost seated.
	_glint_elapsed = -duration * 0.72 if play_glint else GLINT_DURATION

	if not _animating and not _glint_active and not _release_spark_active:
		set_process(false)
	else:
		set_process(true)
	if should_play_insert_sound:
		_play_completion_sound()
	elif target < _progress:
		_stop_completion_sound()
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

	if _release_spark_active:
		_release_spark_elapsed += delta
		if _release_spark_elapsed >= RELEASE_SPARK_DURATION:
			_release_spark_elapsed = RELEASE_SPARK_DURATION
			_release_spark_active = false

	if not _animating and not _glint_active and not _release_spark_active:
		set_process(false)
	queue_redraw()


func _build_ellipse(
	centre: Vector2,
	radius_x: float,
	radius_y: float,
	start_angle: float = 0.0,
	end_angle: float = TAU,
	samples: int = 32
) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(samples + 1):
		var amount: float = float(index) / float(samples)
		var angle: float = lerpf(start_angle, end_angle, amount)
		points.append(
			centre + Vector2(cos(angle) * radius_x, sin(angle) * radius_y)
		)
	return points


func _draw_cork_grain(
	start: Vector2,
	finish: Vector2,
	tint: Color,
	width: float
) -> void:
	draw_line(start, finish, tint, width, true)


func _draw_release_sparks(
	mouth: Vector2,
	radius_x: float,
	scale_value: float
) -> void:
	if not _release_spark_active:
		return
	var amount: float = clampf(
		_release_spark_elapsed / RELEASE_SPARK_DURATION,
		0.0,
		1.0
	)
	var fade: float = 1.0 - smoothstep(0.0, 1.0, amount)
	for spark_index in range(5):
		var angle: float = -PI * 0.88 + float(spark_index) * PI * 0.44
		var direction := Vector2(cos(angle), sin(angle))
		var distance: float = radius_x * (0.78 + amount * 0.65)
		var position := mouth + Vector2(
			direction.x * distance,
			direction.y * distance * 0.62 - amount * 2.0 * scale_value
		)
		var radius: float = (0.8 + float(spark_index % 3) * 0.25) * scale_value
		draw_circle(
			position,
			radius * 2.2,
			Color(1.0, 0.77, 0.48, 0.18 * fade)
		)
		draw_circle(
			position,
			radius,
			Color(1.0, 0.91, 0.72, 0.86 * fade)
		)


func _draw_impact_flash(
	mouth: Vector2,
	head_half_width: float,
	scale_value: float
) -> void:
	var impact_progress: float = clampf((_progress - 0.72) / 0.28, 0.0, 1.0)
	if impact_progress <= 0.001:
		return
	var impact: float = sin(impact_progress * PI)
	var ring := _build_ellipse(
		mouth,
		head_half_width * (1.12 + impact * 0.10),
		(2.6 + impact * 1.1) * scale_value,
		0.0,
		TAU,
		32
	)
	draw_polyline(
		ring,
		Color(1.0, 0.83, 0.58, 0.38 * impact),
		maxf(0.8, 1.15 * scale_value),
		true
	)
	for side in [-1.0, 1.0]:
		var glint_position := mouth + Vector2(
			side * head_half_width * (1.06 + impact * 0.12),
			0.0
		)
		draw_circle(
			glint_position,
			1.1 * scale_value * impact,
			Color(1.0, 0.94, 0.78, 0.72 * impact)
		)


func _draw_cork(
	mouth: Vector2,
	head_half_width: float,
	head_bottom_half_width: float,
	stem_half_width: float,
	mouth_depth: float,
	scale_value: float
) -> void:
	var insertion: float = smoothstep(0.0, 0.74, _progress)
	var bounce_progress: float = clampf((_progress - 0.72) / 0.28, 0.0, 1.0)
	var bounce: float = sin(bounce_progress * PI)
	# The cork drops past its resting point on impact, then rebounds once.
	var lift: float = lerpf(-20.0, 0.0, insertion) + bounce * 3.2
	var rotation: float = lerpf(-0.15, 0.0, insertion) + bounce * 0.028
	if not _completed and _progress < 0.98:
		rotation += (1.0 - _progress) * 0.055

	var vertical_compression: float = 1.0 - bounce * 0.12
	var horizontal_expansion: float = 1.0 + bounce * 0.045
	draw_set_transform(
		mouth + Vector2(0.0, lift),
		rotation,
		Vector2(horizontal_expansion, vertical_compression)
	)

	# The top and base follow the vial's flattened mouth perspective. The
	# wider shoulder rests over the outer lip while the tapered base enters
	# the actual opening.
	var head_top_y := -19.5
	var head_bottom_y := 0.0
	var head_top_depth: float = maxf(3.2, mouth_depth)
	var head_bottom_depth: float = maxf(2.8, mouth_depth * 0.86)
	var stem_bottom_y := 9.5

	# The narrow stem is seated inside the neck; the front glass lip is drawn
	# over this layer and naturally overlaps its lower edge.
	var stem := PackedVector2Array([
		Vector2(-stem_half_width * 0.88, -2.4),
		Vector2(-stem_half_width * 0.74, 3.1),
		Vector2(-stem_half_width * 0.62, stem_bottom_y),
		Vector2(stem_half_width * 0.58, stem_bottom_y),
		Vector2(stem_half_width * 0.76, 3.1),
		Vector2(stem_half_width * 0.90, -2.4)
	])
	draw_colored_polygon(stem, Color("#99663d"))
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(stem_half_width * 0.28, -2.0),
			Vector2(stem_half_width * 0.53, -1.8),
			Vector2(stem_half_width * 0.43, 7.3),
			Vector2(stem_half_width * 0.22, 7.8)
		]),
		Color(0.35, 0.20, 0.12, 0.30)
	)
	_draw_cork_grain(
		Vector2(-stem_half_width * 0.42, 0.5),
		Vector2(-stem_half_width * 0.34, 6.7),
		Color(0.93, 0.75, 0.51, 0.30),
		maxf(0.6, 0.8 * scale_value)
	)

	# Rounded, slightly tapered head with an elliptical top surface.
	var head := PackedVector2Array()
	for index in range(17):
		var amount: float = float(index) / 16.0
		var angle: float = PI + PI * amount
		head.append(
			Vector2(
				cos(angle) * head_half_width * 0.94,
				head_top_y + sin(angle) * head_top_depth
			)
		)
	head.append(Vector2(head_bottom_half_width, head_bottom_y))
	# The stopper's underside is an ellipse, not a flat horizontal cut.
	# This follows the mouth's foreshortened opening and seats into the neck.
	for index in range(1, 17):
		var amount: float = float(index) / 16.0
		var angle: float = PI * amount
		head.append(Vector2(
			cos(angle) * head_bottom_half_width,
			head_bottom_y + sin(angle) * head_bottom_depth
		))
	draw_colored_polygon(head, Color("#bd8954"))

	# Soft side shading gives the stopper a rounded wooden/cork body.
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(head_half_width * 0.30, head_top_y - 1.8),
			Vector2(head_half_width * 0.91, head_top_y - 0.2),
			Vector2(head_bottom_half_width, head_bottom_y),
			Vector2(stem_half_width * 0.88, head_bottom_y + 1.6),
			Vector2(stem_half_width * 0.24, head_bottom_y + 1.6)
		]),
		Color(0.36, 0.22, 0.13, 0.25)
	)
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(-head_half_width * 0.72, head_top_y - 0.2),
			Vector2(-head_half_width * 0.39, head_top_y - 1.8),
			Vector2(-head_half_width * 0.32, head_bottom_y - 0.6),
			Vector2(-head_half_width * 0.55, head_bottom_y - 0.4)
		]),
		Color(0.96, 0.79, 0.56, 0.34)
	)

	var top_cap := _build_ellipse(
		Vector2(0.0, head_top_y),
		head_half_width * 0.94,
		head_top_depth,
		0.0,
		TAU,
		32
	)
	draw_colored_polygon(top_cap, Color("#d6ad76"))
	draw_polyline(
		top_cap,
		Color(0.48, 0.30, 0.18, 0.54),
		maxf(0.65, 0.85 * scale_value),
		true
	)

	# Fine, irregular grain marks keep the cork from reading as a flat icon.
	_draw_cork_grain(
		Vector2(-head_half_width * 0.53, -15.8),
		Vector2(-head_half_width * 0.46, -6.2),
		Color(0.50, 0.31, 0.18, 0.43),
		maxf(0.65, 0.8 * scale_value)
	)
	_draw_cork_grain(
		Vector2(-head_half_width * 0.15, -16.8),
		Vector2(-head_half_width * 0.10, -7.6),
		Color(0.97, 0.81, 0.59, 0.35),
		maxf(0.6, 0.7 * scale_value)
	)
	_draw_cork_grain(
		Vector2(head_half_width * 0.49, -14.8),
		Vector2(head_half_width * 0.43, -5.8),
		Color(0.47, 0.29, 0.17, 0.38),
		maxf(0.65, 0.8 * scale_value)
	)
	draw_circle(
		Vector2(-head_half_width * 0.23, -17.0),
		0.72 * scale_value,
		Color(0.48, 0.30, 0.18, 0.42)
	)
	draw_circle(
		Vector2(head_half_width * 0.32, -9.4),
		0.58 * scale_value,
		Color(0.98, 0.82, 0.60, 0.38)
	)
	# Broken contact-shadow flecks sit just above the glass lip.
	# Short separated marks avoid one hard horizontal stripe across the cork.
	var contact_shadow := Color(0.31, 0.20, 0.13, 0.28)
	var contact_width: float = maxf(0.55, 0.68 * scale_value)
	draw_line(
		Vector2(-stem_half_width * 0.84, -1.8),
		Vector2(-stem_half_width * 0.48, -1.8),
		contact_shadow,
		contact_width,
		true
	)
	draw_line(
		Vector2(-stem_half_width * 0.22, -1.65),
		Vector2(stem_half_width * 0.02, -1.65),
		contact_shadow,
		contact_width * 0.9,
		true
	)
	draw_line(
		Vector2(stem_half_width * 0.20, -1.8),
		Vector2(stem_half_width * 0.49, -1.8),
		contact_shadow,
		contact_width,
		true
	)
	draw_line(
		Vector2(stem_half_width * 0.65, -1.7),
		Vector2(stem_half_width * 0.82, -1.7),
		Color(0.31, 0.20, 0.13, 0.22),
		contact_width * 0.85,
		true
	)


	if _glint_active and _glint_elapsed >= 0.0 and _progress > 0.72:
		var glint_amount: float = clampf(_glint_elapsed / GLINT_DURATION, 0.0, 1.0)
		var glint_fade: float = (
			smoothstep(0.0, 0.12, glint_amount)
			* (1.0 - smoothstep(0.58, 1.0, glint_amount))
		)
		var glint_x: float = lerpf(
			-head_half_width * 0.62,
			head_half_width * 0.62,
			smoothstep(0.08, 0.92, glint_amount)
		)
		var glint_position := Vector2(glint_x, head_top_y - 1.6)
		draw_line(
			glint_position + Vector2(-2.6, 0.0) * scale_value,
			glint_position + Vector2(2.6, 0.0) * scale_value,
			Color(1.0, 0.96, 0.83, 0.78 * glint_fade),
			maxf(0.75, 0.95 * scale_value),
			true
		)
		draw_line(
			glint_position + Vector2(0.0, -1.8) * scale_value,
			glint_position + Vector2(0.0, 1.8) * scale_value,
			Color(1.0, 0.96, 0.83, 0.78 * glint_fade),
			maxf(0.75, 0.95 * scale_value),
			true
		)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_front_mouth_lip(vessel_rect: Rect2) -> void:
	# Re-draw only the near/front glass arc after the cork. This preserves
	# the physical depth order: the stopper sits inside the mouth, behind
	# the front glass lip, rather than floating over the entire rim.
	var art := _bottle.get("vial_art") as Texture2D
	if art == null:
		return

	var texture_size: Vector2 = art.get_size()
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
	draw_texture_rect_region(art, destination_rect, source_rect, Color.WHITE)


func _draw() -> void:
	if not is_instance_valid(_bottle):
		return
	if _progress <= 0.001 and not _release_spark_active:
		return

	var vessel_rect: Rect2 = _bottle.call("_get_vessel_rect")
	if vessel_rect.size.x <= 0.0 or vessel_rect.size.y <= 0.0:
		return

	var mouth: Vector2 = _bottle.call("get_mouth_local")
	var scale_value: float = clampf(vessel_rect.size.x / 160.0, 0.62, 1.15)
	# Use the actual SVG mouth geometry instead of the bottle chamber's
	# broader shoulder profile. The outer shoulder covers the glass ring;
	# the narrower base and stem fit inside the dark aperture.
	var outer_half_width: float = vessel_rect.size.x * MOUTH_OUTER_HALF_WIDTH_RATIO
	var opening_half_width: float = vessel_rect.size.x * MOUTH_OPENING_HALF_WIDTH_RATIO
	var mouth_depth: float = vessel_rect.size.y * MOUTH_OPENING_HALF_HEIGHT_RATIO
	var head_half_width: float = maxf(8.5, outer_half_width * 1.015)
	var head_bottom_half_width: float = maxf(6.5, opening_half_width * 0.96)
	var stem_half_width: float = maxf(5.5, opening_half_width * 0.72)

	if _progress > 0.001:
		_draw_impact_flash(mouth, head_half_width, scale_value)
		_draw_cork(
			mouth,
			head_half_width,
			head_bottom_half_width,
			stem_half_width,
			mouth_depth,
			scale_value
		)
		_draw_front_mouth_lip(vessel_rect)

	_draw_release_sparks(mouth, outer_half_width, scale_value)
