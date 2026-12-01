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
	_pickup_player = _make_player("BottlePickup", _build_pickup_stream(), -18.5)
	_release_player = _make_player("BottleSetDown", _build_release_stream(), -20.0)
	_liquid_shift_player = _make_player("LiquidShift", _build_liquid_shift_stream(), -23.5)
	_pour_player = _make_player("NaturalPour", _build_pour_stream(), -14.0)
	_splash_player = _make_player("LiquidSplash", _build_splash_stream(), -19.0)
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
	# A quiet fingertip/glass movement: a little friction and two tiny
	# high, short glass contacts. No low resonant body impact.
	var duration := 0.25
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)

	var random := RandomNumberGenerator.new()
	random.seed = 60421
	var low_filter := 0.0
	var mid_filter := 0.0
	var contact_times: Array[float] = [0.018, 0.083]
	var contact_frequencies: Array[float] = [1180.0, 1670.0]
	var contact_levels: Array[float] = [0.0038, 0.0024]

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		var white := random.randf_range(-1.0, 1.0)
		low_filter = lerpf(low_filter, white, 0.035)
		mid_filter = lerpf(mid_filter, white, 0.19)

		var friction_envelope := (
			smoothstep(0.0, 0.025, time)
			* (1.0 - smoothstep(0.15, 0.24, time))
		)
		var friction := (mid_filter - low_filter) * 0.014 * friction_envelope
		var glass_contacts := 0.0

		for event_index in range(contact_times.size()):
			var age: float = time - contact_times[event_index]
			if age < 0.0 or age > 0.095:
				continue
			var attack := 1.0 - exp(-age * 260.0)
			var decay := exp(-age * 62.0)
			var frequency: float = contact_frequencies[event_index]
			var phase := TAU * (frequency * age - 80.0 * age * age)
			glass_contacts += (
				sin(phase)
				* contact_levels[event_index]
				* attack
				* decay
			)

		samples[index] = friction + glass_contacts

	return _make_wav(samples)


func _build_release_stream() -> AudioStreamWAV:
	# A gentle glass-on-workbench contact, kept small and mid/high rather
	# than a low-frequency thud.
	var duration := 0.20
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)

	var random := RandomNumberGenerator.new()
	random.seed = 98137
	var low_filter := 0.0
	var mid_filter := 0.0

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		var white := random.randf_range(-1.0, 1.0)
		low_filter = lerpf(low_filter, white, 0.04)
		mid_filter = lerpf(mid_filter, white, 0.21)

		var age := time - 0.012
		var contact := 0.0
		if age >= 0.0:
			var attack := 1.0 - exp(-age * 170.0)
			var decay := exp(-age * 48.0)
			var ring := sin(TAU * 640.0 * age) * 0.0045 * decay
			contact = ring * attack
		var soft_contact := (mid_filter - low_filter) * 0.010 * exp(-time * 32.0)
		samples[index] = contact + soft_contact

	return _make_wav(samples)


func _build_liquid_shift_stream() -> AudioStreamWAV:
	# A quiet internal movement, not a second sound-effect flourish.
	var duration := 0.38
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)

	var random := RandomNumberGenerator.new()
	random.seed = 72891
	var low_filter := 0.0
	var mid_filter := 0.0
	var slow_level := 0.0

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		var white := random.randf_range(-1.0, 1.0)
		low_filter = lerpf(low_filter, white, 0.025)
		mid_filter = lerpf(mid_filter, white, 0.105)
		slow_level = lerpf(slow_level, absf(white), 0.008)

		var envelope := pow(maxf(0.0, sin(PI * time / duration)), 1.15)
		var body := (mid_filter - low_filter) * 0.034
		var soft_ripple := low_filter * 0.018 * (0.7 + slow_level * 0.3)
		samples[index] = (body + soft_ripple) * envelope

	return _make_wav(samples)


func _build_pour_stream() -> AudioStreamWAV:
	# Soft irregular trickle and small bubbles. The broadband component is
	# deliberately restrained so the stream does not become a waterfall.
	var duration := 1.32
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)

	var random := RandomNumberGenerator.new()
	random.seed = 31977
	var low_filter := 0.0
	var mid_filter := 0.0
	var slow_level := 0.0
	var bubble_times: Array[float] = [0.11, 0.34, 0.61, 0.83, 1.08]
	var bubble_frequencies: Array[float] = [142.0, 188.0, 158.0, 206.0, 172.0]
	var bubble_levels: Array[float] = [0.0055, 0.0042, 0.0050, 0.0038, 0.0033]

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		var white := random.randf_range(-1.0, 1.0)
		low_filter = lerpf(low_filter, white, 0.032)
		mid_filter = lerpf(mid_filter, white, 0.145)
		slow_level = lerpf(slow_level, absf(white), 0.0035)

		var flow_texture := (
			(mid_filter - low_filter) * 0.078
			+ low_filter * 0.028
			+ (white - mid_filter) * 0.0025
		)
		var irregular_flow := 0.94 + clampf(slow_level * 0.32, 0.0, 0.055)
		var bubbles := 0.0

		for event_index in range(bubble_times.size()):
			var age: float = time - bubble_times[event_index]
			if age < 0.0 or age > 0.17:
				continue
			var attack := 1.0 - exp(-age * 46.0)
			var decay := exp(-age * 22.0)
			var frequency: float = bubble_frequencies[event_index]
			var phase := TAU * (frequency * age - 7.0 * age * age)
			bubbles += sin(phase) * bubble_levels[event_index] * attack * decay

		samples[index] = flow_texture * irregular_flow + bubbles

	return _make_wav(samples)


func _build_splash_stream() -> AudioStreamWAV:
	# One diffuse wet splash made from overlapping droplets. There are no
	# low pitched resonators or evenly spaced percussive hits.
	var duration := 0.40
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)

	var random := RandomNumberGenerator.new()
	random.seed = 51029
	var low_filter := 0.0
	var mid_filter := 0.0
	var high_filter := 0.0
	var drop_times: Array[float] = [
		0.014, 0.039, 0.071, 0.096, 0.133, 0.166, 0.211, 0.249
	]
	var drop_levels: Array[float] = [
		0.011, 0.007, 0.010, 0.006, 0.008, 0.005, 0.007, 0.004
	]

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		var white := random.randf_range(-1.0, 1.0)
		low_filter = lerpf(low_filter, white, 0.027)
		mid_filter = lerpf(mid_filter, white, 0.17)
		high_filter = lerpf(high_filter, white, 0.40)

		var wet_body := (
			low_filter * 0.060
			+ (mid_filter - low_filter) * 0.045
		) * exp(-time * 17.0)
		var droplets := 0.0

		for event_index in range(drop_times.size()):
			var age: float = time - drop_times[event_index]
			if age < 0.0 or age > 0.075:
				continue
			var attack := 1.0 - exp(-age * 230.0)
			var decay := exp(-age * 42.0)
			var tiny_splash := (
				(mid_filter - low_filter) * 0.55
				+ (white - high_filter) * 0.045
			)
			droplets += tiny_splash * drop_levels[event_index] * attack * decay

		samples[index] = wet_body + droplets

	return _make_wav(samples)


func _build_awakening_stream() -> AudioStreamWAV:
	# A single continuous upward airy sweep. No bell notes, stepped chimes,
	# tonal pings, or repeating pulses.
	var duration := 2.70
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)

	var random := RandomNumberGenerator.new()
	random.seed = 84613
	var low_filter := 0.0
	var sweep_filter := 0.0
	var top_filter := 0.0

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		var progress := clampf(time / duration, 0.0, 1.0)
		var white := random.randf_range(-1.0, 1.0)
		low_filter = lerpf(low_filter, white, 0.018)
		var brightness := smoothstep(0.0, 0.86, progress)
		var cutoff := lerpf(0.035, 0.24, brightness)
		sweep_filter = lerpf(sweep_filter, white, cutoff)
		top_filter = lerpf(top_filter, white, 0.52)

		var attack := smoothstep(0.0, 0.22, progress)
		var release := 1.0 - smoothstep(0.84, 1.0, progress)
		var slow_bloom := 0.92 + 0.08 * sin(TAU * (0.52 * progress + 0.08))
		var envelope := attack * release * slow_bloom

		var airy_band := (sweep_filter - low_filter) * 0.19
		var fine_air := (top_filter - sweep_filter) * 0.022
		var sound := airy_band + fine_air
		samples[index] = sound * envelope

	return _make_wav(samples)


func play_pickup() -> void:
	_play_one_shot(_pickup_player, 1.0, -18.5)


func play_release() -> void:
	_play_one_shot(_release_player, 1.0, -20.0)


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
		lerpf(-26.0, -22.0, amount)
	)


func start_pour() -> void:
	if not is_instance_valid(_pour_player):
		return
	if _pour_fade_tween != null and _pour_fade_tween.is_running():
		_pour_fade_tween.kill()
	if _pour_player.playing:
		_pour_player.stop()
	_pour_player.pitch_scale = 1.0
	_pour_player.volume_db = -22.0
	_pour_player.play()
	_pour_fade_tween = create_tween()
	_pour_fade_tween.tween_property(
		_pour_player,
		"volume_db",
		-17.5,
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
		0.18
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_pour_fade_tween.tween_callback(Callable(_pour_player, "stop"))


func play_splash(strength: float = 0.65) -> void:
	if not is_instance_valid(_splash_player):
		return
	if _splash_player.playing:
		_splash_player.stop()
	var amount: float = clampf(strength, 0.0, 1.0)
	_splash_player.volume_db = lerpf(-24.0, -18.0, amount)
	_splash_player.pitch_scale = 1.0
	_splash_player.play()


func start_awakening(vial_key: int) -> void:
	var player: AudioStreamPlayer = _awakening_players.get(vial_key) as AudioStreamPlayer
	if not is_instance_valid(player):
		player = AudioStreamPlayer.new()
		player.name = "AwakeningAudio_%d" % vial_key
		player.stream = _awakening_stream
		player.volume_db = -16.5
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
