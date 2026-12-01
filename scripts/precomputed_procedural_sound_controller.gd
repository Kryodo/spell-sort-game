extends Node

const SAMPLE_RATE := 24000

var _pickup_player: AudioStreamPlayer
var _pour_start_player: AudioStreamPlayer
var _pour_player: AudioStreamPlayer
var _pour_finish_player: AudioStreamPlayer
var _magic_stream: AudioStreamWAV
var _magic_players: Dictionary = {}
var _pour_fade_tween: Tween


func _ready() -> void:
	# Every effect is generated once and cached. Playback performs no synthesis.
	_pickup_player = _make_player("BottlePickup", _build_pickup_stream(), -9.0)
	_pour_start_player = _make_player("PourStart", _build_pour_start_stream(), -10.0)
	_pour_player = _make_player("LiquidPour", _build_pour_stream(), -7.0)
	_pour_finish_player = _make_player("PourFinish", _build_pour_finish_stream(), -9.0)
	_magic_stream = _build_magic_stream()


func _make_player(
	player_name: String,
	audio_stream: AudioStream,
	initial_volume_db: float
) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = player_name
	player.stream = audio_stream
	player.volume_db = initial_volume_db
	add_child(player)
	return player


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for index in range(samples.size()):
		var value: int = int(round(clampf(samples[index], -0.90, 0.90) * 32767.0))
		pcm.encode_s16(index * 2, value)

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	stream.data = pcm
	return stream


func _build_pickup_stream() -> AudioStreamWAV:
	# A glass vessel being lifted: soft friction followed by one small,
	# damped glass contact. There is deliberately no low bucket-like thump.
	var duration := 0.29
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)

	var random := RandomNumberGenerator.new()
	random.seed = 60421
	var filtered_friction := 0.0

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		filtered_friction = lerpf(
			filtered_friction,
			random.randf_range(-1.0, 1.0),
			0.115
		)

		var lift_envelope := (
			smoothstep(0.0, 0.025, time)
			* (1.0 - smoothstep(0.19, 0.28, time))
		)
		var lift_phase := TAU * (480.0 * time - 115.0 * time * time)
		var airy_lift := sin(lift_phase) * 0.018 * lift_envelope
		var fingertip_friction := filtered_friction * 0.028 * lift_envelope

		var contact_age := time - 0.095
		var glass_contact := 0.0
		if contact_age >= 0.0 and contact_age < 0.15:
			var contact_attack := 1.0 - exp(-contact_age * 115.0)
			var contact_decay := exp(-contact_age * 30.0)
			var glass_mode := sin(
				TAU * (790.0 * contact_age - 42.0 * contact_age * contact_age)
			) * 0.045
			var upper_mode := sin(
				TAU * (1370.0 * contact_age - 95.0 * contact_age * contact_age)
			) * 0.012
			glass_contact = (glass_mode + upper_mode) * contact_attack * contact_decay

		samples[index] = airy_lift + fingertip_friction + glass_contact

	return _make_wav(samples)


func _build_pour_start_stream() -> AudioStreamWAV:
	# The first liquid shifts toward the mouth: one rounded, downward glug,
	# softened by a very short air movement.
	var duration := 0.27
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)

	var random := RandomNumberGenerator.new()
	random.seed = 72891
	var filtered_air := 0.0

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		filtered_air = lerpf(
			filtered_air,
			random.randf_range(-1.0, 1.0),
			0.055
		)

		var age := time - 0.025
		var glug := 0.0
		if age >= 0.0:
			var attack := 1.0 - exp(-age * 58.0)
			var decay := exp(-age * 16.0)
			var pitch_phase := TAU * (190.0 * age - 26.0 * age * age)
			glug = (
				sin(pitch_phase) * 0.068
				+ sin(pitch_phase * 1.91) * 0.012
			) * attack * decay

		var soft_air := filtered_air * 0.018 * (1.0 - smoothstep(0.12, 0.26, time))
		samples[index] = glug + soft_air

	return _make_wav(samples)


func _build_pour_stream() -> AudioStreamWAV:
	# A single non-looping pour bed. The flow is low-passed and restrained;
	# uneven hollow glugs provide the liquid identity without a waterfall hiss.
	var duration := 1.18
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)

	var random := RandomNumberGenerator.new()
	random.seed = 31977
	var low_flow := 0.0
	var mid_flow := 0.0
	var flow_level := 0.74

	var glug_times: Array[float] = [0.075, 0.31, 0.58, 0.86, 1.045]
	var glug_frequencies: Array[float] = [168.0, 214.0, 176.0, 226.0, 188.0]
	var glug_levels: Array[float] = [0.047, 0.036, 0.043, 0.032, 0.025]

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		var white := random.randf_range(-1.0, 1.0)
		low_flow = lerpf(low_flow, white, 0.033)
		mid_flow = lerpf(mid_flow, white, 0.125)
		flow_level = lerpf(flow_level, random.randf_range(0.62, 0.94), 0.006)

		var flow_attack := smoothstep(0.0, 0.075, time)
		var flow_tail := 1.0 - smoothstep(1.02, 1.18, time)
		var soft_flow := (
			low_flow * 0.060
			+ (mid_flow - low_flow) * 0.020
		) * flow_level * flow_attack * flow_tail

		var glugs := 0.0
		for event_index in range(glug_times.size()):
			var age: float = time - glug_times[event_index]
			if age < 0.0 or age > 0.19:
				continue
			var attack := 1.0 - exp(-age * 62.0)
			var decay := exp(-age * 15.0)
			var frequency: float = glug_frequencies[event_index]
			var phase := TAU * (frequency * age - 18.0 * age * age)
			var body := sin(phase) * glug_levels[event_index]
			var hollow_partial := sin(phase * 2.18 + 0.2) * glug_levels[event_index] * 0.18
			glugs += (body + hollow_partial) * attack * decay

		samples[index] = soft_flow + glugs

	return _make_wav(samples)


func _build_pour_finish_stream() -> AudioStreamWAV:
	# One rounded water landing followed by a few quiet, non-tonal droplets.
	# Avoids the evenly spaced pitched hits that made the earlier version drum-like.
	var duration := 0.39
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)

	var random := RandomNumberGenerator.new()
	random.seed = 51029
	var wet_body := 0.0
	var detail_filter := 0.0
	var droplet_times: Array[float] = [0.045, 0.102, 0.174, 0.252, 0.301]
	var droplet_levels: Array[float] = [0.022, 0.015, 0.018, 0.012, 0.009]

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		var white := random.randf_range(-1.0, 1.0)
		wet_body = lerpf(wet_body, white, 0.042)
		detail_filter = lerpf(detail_filter, white, 0.21)

		var impact_age := time - 0.004
		var rounded_impact := 0.0
		if impact_age >= 0.0:
			var impact_attack := 1.0 - exp(-impact_age * 125.0)
			var impact_decay := exp(-impact_age * 20.0)
			var body := sin(TAU * (152.0 * impact_age - 13.0 * impact_age * impact_age)) * 0.072
			var wet_noise := wet_body * 0.105
			rounded_impact = (body + wet_noise) * impact_attack * impact_decay

		var droplets := 0.0
		for event_index in range(droplet_times.size()):
			var age: float = time - droplet_times[event_index]
			if age < 0.0 or age > 0.052:
				continue
			var droplet_envelope := (1.0 - exp(-age * 190.0)) * exp(-age * 40.0)
			var tiny_wet_edge := (detail_filter - wet_body) * droplet_levels[event_index]
			droplets += tiny_wet_edge * droplet_envelope

		samples[index] = rounded_impact + droplets

	return _make_wav(samples)


func _build_magic_stream() -> AudioStreamWAV:
	# One warm glass-like bloom with a small rising lead-in. It is not a
	# sequence of chimes and has no long broadband swell.
	var duration := 2.30
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)

	var random := RandomNumberGenerator.new()
	random.seed = 84613
	var filtered_air := 0.0
	var glass_texture := 0.0

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		filtered_air = lerpf(
			filtered_air,
			random.randf_range(-1.0, 1.0),
			0.12
		)
		glass_texture = lerpf(
			glass_texture,
			random.randf_range(-1.0, 1.0),
			0.035
		)

		var lead_amount := clampf(time / 0.30, 0.0, 1.0)
		var lead_envelope := sin(PI * lead_amount)
		var lead_frequency := lerpf(410.0, 620.0, smoothstep(0.0, 1.0, lead_amount))
		var lead_phase := TAU * (410.0 * time + 105.0 * time * time)
		var rising_lead := (
			sin(lead_phase) * 0.014
			+ filtered_air * 0.018
		) * lead_envelope

		var bloom_age := time - 0.22
		var bloom := 0.0
		if bloom_age >= 0.0:
			var bloom_attack := 1.0 - exp(-bloom_age * 7.0)
			var bloom_decay := exp(-bloom_age * 2.15)
			var bloom_progress := clampf(bloom_age / 1.9, 0.0, 1.0)
			var slight_rise := lerpf(0.0, 22.0, smoothstep(0.0, 0.65, bloom_progress))
			var core_phase := TAU * ((512.0 + slight_rise) * bloom_age)
			var glass_phase := TAU * ((927.0 + slight_rise * 1.55) * bloom_age + 0.05)
			var upper_phase := TAU * ((1518.0 + slight_rise * 2.1) * bloom_age + 0.2)
			var warm_core := sin(core_phase) * 0.052
			var glass_partial := sin(glass_phase) * 0.023
			var upper_glint := sin(upper_phase) * 0.008
			var fine_texture := glass_texture * 0.010
			bloom = (
				warm_core
				+ glass_partial
				+ upper_glint
				+ fine_texture
			) * bloom_attack * bloom_decay

		var final_fade := 1.0 - smoothstep(0.90, 1.0, time / duration)
		samples[index] = (rising_lead + bloom) * final_fade

	return _make_wav(samples)


func _play_one_shot(player: AudioStreamPlayer, volume_db: float) -> void:
	if not is_instance_valid(player):
		return
	if player.playing:
		player.stop()
	player.volume_db = volume_db
	player.pitch_scale = 1.0
	player.play()


func play_pickup() -> void:
	_play_one_shot(_pickup_player, -9.0)


func play_pour_start() -> void:
	_play_one_shot(_pour_start_player, -10.0)


func start_pour() -> void:
	if not is_instance_valid(_pour_player):
		return
	if _pour_fade_tween != null and _pour_fade_tween.is_running():
		_pour_fade_tween.kill()
	if _pour_player.playing:
		_pour_player.stop()
	_pour_player.pitch_scale = 1.0
	_pour_player.volume_db = -7.0
	_pour_player.play()


func stop_pour() -> void:
	if not is_instance_valid(_pour_player) or not _pour_player.playing:
		return
	if _pour_fade_tween != null and _pour_fade_tween.is_running():
		_pour_fade_tween.kill()
	_pour_fade_tween = create_tween()
	_pour_fade_tween.tween_property(
		_pour_player,
		"volume_db",
		-44.0,
		0.16
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_pour_fade_tween.tween_callback(Callable(_pour_player, "stop"))


func play_pour_finish(strength: float = 0.6) -> void:
	var amount: float = clampf(strength, 0.0, 1.0)
	var volume := lerpf(-12.0, -7.5, amount)
	_play_one_shot(_pour_finish_player, volume)


func start_magic_finish(vial_key: int) -> void:
	var player: AudioStreamPlayer = _magic_players.get(vial_key) as AudioStreamPlayer
	if not is_instance_valid(player):
		player = AudioStreamPlayer.new()
		player.name = "MagicFinish_%d" % vial_key
		player.stream = _magic_stream
		player.volume_db = -12.5
		add_child(player)
		_magic_players[vial_key] = player
	elif player.playing:
		player.stop()
	player.pitch_scale = 1.0
	player.play()


func stop_magic_finish(vial_key: int) -> void:
	if not _magic_players.has(vial_key):
		return
	var player: AudioStreamPlayer = _magic_players[vial_key] as AudioStreamPlayer
	if is_instance_valid(player) and player.playing:
		player.stop()
