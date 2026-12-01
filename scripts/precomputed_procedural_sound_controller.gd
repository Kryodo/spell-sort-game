extends Node

const SAMPLE_RATE := 24000

var _pickup_player: AudioStreamPlayer
var _release_player: AudioStreamPlayer
var _liquid_shift_player: AudioStreamPlayer
var _pour_player: AudioStreamPlayer
var _splash_player: AudioStreamPlayer
var _awakening_stream: AudioStreamWAV
var _awakening_players: Dictionary = {}
var _pour_fade_tween: Tween


func _ready() -> void:
	# Synthesize once at startup. Runtime playback only reuses cached streams.
	_pickup_player = _make_player("BottlePickup", _build_pickup_stream(), -14.0)
	_release_player = _make_player("BottleSetDown", _build_release_stream(), -16.0)
	_liquid_shift_player = _make_player("LiquidShift", _build_liquid_shift_stream(), -19.0)
	_pour_player = _make_player("NaturalPour", _build_pour_stream(), -16.0)
	_splash_player = _make_player("LiquidSplash", _build_splash_stream(), -18.0)
	_awakening_stream = _build_awakening_stream()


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
	var duration := 0.23
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)

	var random := RandomNumberGenerator.new()
	random.seed = 60421
	var low_noise := 0.0
	var mid_noise := 0.0

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		var white := random.randf_range(-1.0, 1.0)
		low_noise = lerpf(low_noise, white, 0.085)
		mid_noise = lerpf(mid_noise, white, 0.24)

		var attack := 1.0 - exp(-time * 38.0)
		var decay := exp(-time * 15.0)
		var body_phase := TAU * (238.0 * time - 10.0 * time * time)
		var body := sin(body_phase) * 0.042 * decay
		var glass_body := sin(TAU * 412.0 * time + 0.12) * 0.009 * exp(-time * 23.0)
		var soft_friction := (low_noise * 0.055 + mid_noise * 0.012) * decay
		samples[index] = (body + glass_body + soft_friction) * attack

	return _make_wav(samples)


func _build_release_stream() -> AudioStreamWAV:
	var duration := 0.25
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)

	var random := RandomNumberGenerator.new()
	random.seed = 98137
	var low_noise := 0.0
	var mid_noise := 0.0

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		var white := random.randf_range(-1.0, 1.0)
		low_noise = lerpf(low_noise, white, 0.075)
		mid_noise = lerpf(mid_noise, white, 0.21)

		var attack := 1.0 - exp(-time * 52.0)
		var decay := exp(-time * 18.0)
		var body_phase := TAU * (148.0 * time - 5.0 * time * time)
		var body := sin(body_phase) * 0.055 * decay
		var softened_contact := (low_noise * 0.045 + mid_noise * 0.009) * decay
		samples[index] = (body + softened_contact) * attack

	return _make_wav(samples)


func _build_liquid_shift_stream() -> AudioStreamWAV:
	var duration := 0.43
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)

	var random := RandomNumberGenerator.new()
	random.seed = 72891
	var low_noise := 0.0
	var mid_noise := 0.0
	var glug_times: Array[float] = [0.035, 0.175, 0.295]
	var glug_frequencies: Array[float] = [164.0, 218.0, 186.0]
	var glug_levels: Array[float] = [0.018, 0.014, 0.010]

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		var white := random.randf_range(-1.0, 1.0)
		low_noise = lerpf(low_noise, white, 0.075)
		mid_noise = lerpf(mid_noise, white, 0.22)

		var envelope := pow(maxf(0.0, sin(PI * time / duration)), 0.9)
		var glug_mix := 0.0
		for event_index in range(glug_times.size()):
			var age: float = time - glug_times[event_index]
			if age < 0.0 or age > 0.19:
				continue
			var glug_envelope := (1.0 - exp(-age * 72.0)) * exp(-age * 16.0)
			var frequency: float = glug_frequencies[event_index]
			var phase := TAU * (frequency * age - 10.0 * age * age)
			glug_mix += sin(phase) * glug_levels[event_index] * glug_envelope

		var soft_swirl := low_noise * 0.070 + mid_noise * 0.014
		samples[index] = (soft_swirl + glug_mix) * envelope

	return _make_wav(samples)


func _build_pour_stream() -> AudioStreamWAV:
	# One varied take, not a short repeating noise loop. The board's pour
	# animation lasts 0.95s; the extra tail gives the fade-out room to breathe.
	var duration := 1.32
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)

	var random := RandomNumberGenerator.new()
	random.seed = 31977
	var low_noise := 0.0
	var mid_noise := 0.0
	var bubble_times: Array[float] = [0.095, 0.305, 0.535, 0.765, 0.995, 1.205]
	var bubble_frequencies: Array[float] = [156.0, 214.0, 178.0, 232.0, 188.0, 205.0]
	var bubble_levels: Array[float] = [0.025, 0.019, 0.023, 0.018, 0.020, 0.014]

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		var white := random.randf_range(-1.0, 1.0)
		low_noise = lerpf(low_noise, white, 0.105)
		mid_noise = lerpf(mid_noise, white, 0.29)

		var flow := (
			0.80
			+ 0.10 * sin(TAU * 2.0 * time + 0.35)
			+ 0.065 * sin(TAU * 3.35 * time + 1.45)
			+ 0.035 * sin(TAU * 6.1 * time + 0.8)
		)
		var liquid_texture := low_noise * 0.205 + mid_noise * 0.052
		var bubble_mix := 0.0

		for event_index in range(bubble_times.size()):
			var age: float = time - bubble_times[event_index]
			if age < 0.0 or age > 0.22:
				continue
			var bubble_envelope := (1.0 - exp(-age * 68.0)) * exp(-age * 17.0)
			var frequency: float = bubble_frequencies[event_index]
			var phase := TAU * (frequency * age - 11.0 * age * age)
			bubble_mix += sin(phase) * bubble_levels[event_index] * bubble_envelope
			bubble_mix += low_noise * 0.020 * bubble_envelope

		samples[index] = (liquid_texture + bubble_mix) * flow

	return _make_wav(samples)


func _build_splash_stream() -> AudioStreamWAV:
	var duration := 0.46
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)

	var random := RandomNumberGenerator.new()
	random.seed = 51029
	var low_noise := 0.0
	var mid_noise := 0.0
	var drop_times: Array[float] = [0.012, 0.078, 0.162, 0.255]
	var drop_frequencies: Array[float] = [238.0, 382.0, 296.0, 205.0]
	var drop_levels: Array[float] = [0.034, 0.022, 0.017, 0.012]

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		var white := random.randf_range(-1.0, 1.0)
		low_noise = lerpf(low_noise, white, 0.12)
		mid_noise = lerpf(mid_noise, white, 0.34)

		var splash_body := 0.0
		for event_index in range(drop_times.size()):
			var age: float = time - drop_times[event_index]
			if age < 0.0 or age > 0.16:
				continue
			var attack := 1.0 - exp(-age * 125.0)
			var decay := exp(-age * 27.0)
			var frequency: float = drop_frequencies[event_index]
			var phase := TAU * (frequency * age - 14.0 * age * age)
			var resonance := sin(phase) * drop_levels[event_index] * attack * decay
			var wet_tick := mid_noise * 0.055 * attack * decay
			splash_body += resonance + wet_tick

		var soft_wash := low_noise * 0.075 * exp(-time * 13.0)
		samples[index] = soft_wash + splash_body

	return _make_wav(samples)


func _build_awakening_stream() -> AudioStreamWAV:
	# Short, staggered glass resonances replace the sustained rising synth chord.
	var duration := 2.70
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)

	var random := RandomNumberGenerator.new()
	random.seed = 84613
	var low_noise := 0.0
	var mid_noise := 0.0
	var chime_times: Array[float] = [0.28, 1.03, 1.74]
	var chime_frequencies: Array[float] = [548.0, 714.0, 626.0]
	var chime_levels: Array[float] = [0.031, 0.022, 0.016]
	var chime_decays: Array[float] = [2.5, 3.0, 3.6]

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		var progress := clampf(time / duration, 0.0, 1.0)
		var white := random.randf_range(-1.0, 1.0)
		low_noise = lerpf(low_noise, white, 0.035)
		mid_noise = lerpf(mid_noise, white, 0.13)

		var bloom := pow(maxf(0.0, sin(PI * progress)), 1.35)
		var air := (low_noise * 0.018 + mid_noise * 0.0035) * bloom
		var glass_resonance := 0.0

		for event_index in range(chime_times.size()):
			var age: float = time - chime_times[event_index]
			if age < 0.0 or age > 1.35:
				continue
			var attack := 1.0 - exp(-age * 44.0)
			var decay := exp(-age * chime_decays[event_index])
			var frequency: float = chime_frequencies[event_index]
			var fundamental := sin(TAU * frequency * age) * chime_levels[event_index] * attack * decay
			var inharmonic_partial := sin(TAU * frequency * 2.17 * age) * chime_levels[event_index] * 0.17 * attack * exp(-age * (chime_decays[event_index] + 1.1))
			glass_resonance += fundamental + inharmonic_partial

		var tail := 1.0 - smoothstep(0.88, 1.0, progress)
		samples[index] = (air + glass_resonance) * tail

	return _make_wav(samples)


func play_pickup() -> void:
	_play_one_shot(_pickup_player, 1.0, -14.0)


func play_release() -> void:
	_play_one_shot(_release_player, 1.0, -16.0)


func _play_one_shot(player: AudioStreamPlayer, pitch: float, volume_db: float) -> void:
	if not is_instance_valid(player):
		return
	if player.playing:
		player.stop()
	player.pitch_scale = pitch
	player.volume_db = volume_db
	player.play()


func play_liquid_shift(strength: float = 0.55) -> void:
	var amount: float = clampf(strength, 0.0, 1.0)
	_play_one_shot(
		_liquid_shift_player,
		1.0,
		lerpf(-22.0, -17.5, amount)
	)


func start_pour() -> void:
	if not is_instance_valid(_pour_player):
		return
	if _pour_fade_tween != null and _pour_fade_tween.is_running():
		_pour_fade_tween.kill()
	if _pour_player.playing:
		_pour_player.stop()
	_pour_player.pitch_scale = 1.0
	_pour_player.volume_db = -25.0
	_pour_player.play()
	_pour_fade_tween = create_tween()
	_pour_fade_tween.tween_property(
		_pour_player,
		"volume_db",
		-16.0,
		0.18
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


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


func play_splash(strength: float = 0.65) -> void:
	if not is_instance_valid(_splash_player):
		return
	if _splash_player.playing:
		_splash_player.stop()
	var amount: float = clampf(strength, 0.0, 1.0)
	_splash_player.volume_db = lerpf(-23.0, -13.5, amount)
	_splash_player.pitch_scale = 1.0
	_splash_player.play()


func start_awakening(vial_key: int) -> void:
	var player: AudioStreamPlayer = _awakening_players.get(vial_key) as AudioStreamPlayer
	if not is_instance_valid(player):
		player = AudioStreamPlayer.new()
		player.name = "AwakeningAudio_%d" % vial_key
		player.stream = _awakening_stream
		player.volume_db = -20.0
		add_child(player)
		_awakening_players[vial_key] = player
	elif player.playing:
		player.stop()
	player.play()


func stop_awakening(vial_key: int) -> void:
	if not _awakening_players.has(vial_key):
		return
	var player: AudioStreamPlayer = _awakening_players[vial_key] as AudioStreamPlayer
	if is_instance_valid(player) and player.playing:
		player.stop()
