extends Node

const SAMPLE_RATE := 24000

const MOVEMENT_TRIGGER_SPEED := 300.0
const TILT_TRIGGER_SPEED := 1.15
const MOVEMENT_RETRIGGER := 0.34
const TILT_RETRIGGER := 0.46

var _pickup_player: AudioStreamPlayer
var _release_player: AudioStreamPlayer
var _movement_player: AudioStreamPlayer
var _tilt_player: AudioStreamPlayer
var _pour_player: AudioStreamPlayer
var _splash_player: AudioStreamPlayer
var _awakening_stream: AudioStreamWAV

var _awakening_players: Dictionary = {}

var _movement_cooldown: float = 0.0
var _tilt_cooldown: float = 0.0


func _ready() -> void:
	# All samples are synthesized once when the controller is created.
	# Playback never performs sample generation or per-frame audio mixing work.
	_pickup_player = _make_player("BottlePickup", _build_pickup_stream(), -9.0)
	_release_player = _make_player("BottleSetDown", _build_release_stream(), -11.0)
	_movement_player = _make_player("BottleMovement", _build_movement_stream(), -19.0)
	_tilt_player = _make_player("LiquidTilt", _build_tilt_stream(), -17.0)
	_pour_player = _make_player("ContinuousPour", _build_pour_loop_stream(), -18.0)
	_splash_player = _make_player("LiquidSplash", _build_splash_stream(), -12.0)
	_awakening_stream = _build_awakening_stream()
	set_process(false)


func _make_player(player_name: String, audio_stream: AudioStream, initial_volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = player_name
	player.stream = audio_stream
	player.volume_db = initial_volume_db
	add_child(player)
	return player


func _make_wav(samples: PackedFloat32Array, looped: bool = false) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for index in range(samples.size()):
		var value: int = int(round(clampf(samples[index], -0.90, 0.90) * 32767.0))
		pcm.encode_s16(index * 2, value)

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = pcm
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = samples.size()
	else:
		stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return stream


func _build_pickup_stream() -> AudioStreamWAV:
	var duration := 0.19
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var random := RandomNumberGenerator.new()
	random.seed = 60421
	var filtered_noise := 0.0

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		var attack := 1.0 - exp(-time * 95.0)
		var decay := exp(-time * 18.0)
		filtered_noise = lerpf(filtered_noise, random.randf_range(-1.0, 1.0), 0.20)
		var body := sin(TAU * 510.0 * time) * 0.075
		var glass := sin(TAU * 1420.0 * time) * 0.026
		samples[index] = (body + glass + filtered_noise * 0.045) * attack * decay
	return _make_wav(samples)


func _build_release_stream() -> AudioStreamWAV:
	var duration := 0.23
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var random := RandomNumberGenerator.new()
	random.seed = 98137
	var filtered_noise := 0.0

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		var decay := exp(-time * 24.0)
		filtered_noise = lerpf(filtered_noise, random.randf_range(-1.0, 1.0), 0.12)
		var body := sin(TAU * 148.0 * time) * 0.115
		var wooden_tone := sin(TAU * 286.0 * time) * 0.035
		samples[index] = (body + wooden_tone + filtered_noise * 0.025) * decay
	return _make_wav(samples)


func _build_movement_stream() -> AudioStreamWAV:
	var duration := 0.155
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var random := RandomNumberGenerator.new()
	random.seed = 48103
	var filtered_noise := 0.0

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		var phase := time / duration
		var envelope := pow(maxf(0.0, sin(PI * phase)), 0.72)
		filtered_noise = lerpf(filtered_noise, random.randf_range(-1.0, 1.0), 0.24)
		var sweep_frequency := lerpf(610.0, 250.0, phase)
		var soft_air := sin(TAU * sweep_frequency * time) * 0.022
		samples[index] = (filtered_noise * 0.105 + soft_air) * envelope
	return _make_wav(samples)


func _build_tilt_stream() -> AudioStreamWAV:
	var duration := 0.255
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var random := RandomNumberGenerator.new()
	random.seed = 72891
	var filtered_noise := 0.0

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		var phase := time / duration
		var envelope := pow(maxf(0.0, sin(PI * phase)), 0.82)
		filtered_noise = lerpf(filtered_noise, random.randf_range(-1.0, 1.0), 0.075)
		var wobble := sin(TAU * (205.0 * time + 24.0 * time * time))
		var hollow := sin(TAU * 392.0 * time + sin(TAU * 3.2 * time) * 0.45)
		samples[index] = (wobble * 0.085 + hollow * 0.026 + filtered_noise * 0.065) * envelope
	return _make_wav(samples)


func _build_pour_loop_stream() -> AudioStreamWAV:
	var duration := 0.42
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var random := RandomNumberGenerator.new()
	random.seed = 31977
	var filtered_noise := 0.0
	var phase := 0.0

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		filtered_noise = lerpf(filtered_noise, random.randf_range(-1.0, 1.0), 0.045)
		phase += TAU * (5.0 + 1.2 * sin(TAU * time * 1.65)) / float(SAMPLE_RATE)
		var liquid_body := sin(TAU * 172.0 * time + sin(phase) * 0.45) * 0.030
		var liquid_hollow := sin(TAU * 338.0 * time + sin(phase * 0.73) * 0.62) * 0.020
		var texture := filtered_noise * 0.105
		var pulse := 0.82 + 0.18 * sin(TAU * time * 2.1)
		samples[index] = (texture + liquid_body + liquid_hollow) * pulse
	return _make_wav(samples, true)


func _build_splash_stream() -> AudioStreamWAV:
	var duration := 0.34
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var random := RandomNumberGenerator.new()
	random.seed = 51029
	var filtered_noise := 0.0

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		filtered_noise = lerpf(filtered_noise, random.randf_range(-1.0, 1.0), 0.18)
		var attack := 1.0 - exp(-time * 180.0)
		var decay := exp(-time * 16.0)
		var plip := sin(TAU * 620.0 * time) * 0.065
		var hollow := sin(TAU * 248.0 * time) * 0.060
		var fizz := filtered_noise * (0.13 * exp(-time * 24.0))
		samples[index] = (plip + hollow + fizz) * attack * decay
	return _make_wav(samples)


func _build_awakening_stream() -> AudioStreamWAV:
	var duration := 2.72
	var count := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var random := RandomNumberGenerator.new()
	random.seed = 84613
	var filtered_noise := 0.0

	for index in range(count):
		var time := float(index) / float(SAMPLE_RATE)
		var progress := clampf(time / duration, 0.0, 1.0)
		var swell := pow(maxf(0.0, sin(PI * progress * 0.78)), 0.72)
		var fade_in := 1.0 - exp(-time * 2.8)
		var tail := 1.0 - smoothstep(0.82, 1.0, progress)
		var envelope := swell * fade_in * tail

		filtered_noise = lerpf(filtered_noise, random.randf_range(-1.0, 1.0), 0.025)
		var rising_frequency := lerpf(392.0, 587.33, smoothstep(0.0, 0.82, progress))
		var rising_phase := TAU * (392.0 * time + 35.8 * time * time)
		var fundamental := sin(rising_phase) * 0.045
		var fifth := sin(TAU * rising_frequency * 1.5 * time) * 0.022
		var upper_harmonic := sin(TAU * rising_frequency * 2.0 * time) * 0.012
		var airy_layer := filtered_noise * 0.095
		var shimmer_envelope := exp(-maxf(0.0, time - 1.62) * 2.7)
		var shimmer := (
			sin(TAU * 1318.5 * time) * 0.012
			+ sin(TAU * 1760.0 * time) * 0.008
		) * shimmer_envelope
		samples[index] = (fundamental + fifth + upper_harmonic + airy_layer) * envelope + shimmer * envelope
	return _make_wav(samples)


func play_pickup() -> void:
	_play_one_shot(_pickup_player, 1.0, -9.0)


func play_release() -> void:
	_play_one_shot(_release_player, 1.0, -11.0)


func _play_one_shot(player: AudioStreamPlayer, pitch: float, volume_db: float) -> void:
	if not is_instance_valid(player):
		return
	if player.playing:
		player.stop()
	player.pitch_scale = pitch
	player.volume_db = volume_db
	player.play()


func play_tilt_transition(strength: float = 0.55) -> void:
	var intensity: float = clampf(strength, 0.0, 1.0)
	_play_one_shot(
		_tilt_player,
		clampf(0.96 + intensity * 0.08, 0.94, 1.08),
		lerpf(-21.0, -16.5, intensity)
	)


func update_drag_motion(movement_speed: float, tilt_speed: float) -> void:
	if movement_speed >= MOVEMENT_TRIGGER_SPEED and _movement_cooldown <= 0.0:
		var intensity: float = clampf((movement_speed - MOVEMENT_TRIGGER_SPEED) / 900.0, 0.0, 1.0)
		var pitch: float = clampf(0.94 + movement_speed / 5200.0, 0.94, 1.12)
		_play_one_shot(
			_movement_player,
			pitch,
			lerpf(-23.0, -18.0, intensity)
		)
		_movement_cooldown = MOVEMENT_RETRIGGER

	if tilt_speed >= TILT_TRIGGER_SPEED and _tilt_cooldown <= 0.0:
		var intensity: float = clampf((tilt_speed - TILT_TRIGGER_SPEED) / 3.2, 0.0, 1.0)
		_play_one_shot(
			_tilt_player,
			clampf(0.94 + tilt_speed * 0.025, 0.94, 1.08),
			lerpf(-21.0, -16.5, intensity)
		)
		_tilt_cooldown = TILT_RETRIGGER

	if _movement_cooldown > 0.0 or _tilt_cooldown > 0.0:
		set_process(true)


func _process(delta: float) -> void:
	_movement_cooldown = maxf(0.0, _movement_cooldown - delta)
	_tilt_cooldown = maxf(0.0, _tilt_cooldown - delta)
	if _movement_cooldown <= 0.0 and _tilt_cooldown <= 0.0:
		set_process(false)


func start_pour() -> void:
	if not is_instance_valid(_pour_player):
		return
	if _pour_player.playing:
		_pour_player.stop()
	_pour_player.pitch_scale = 1.0
	_pour_player.volume_db = -18.0
	_pour_player.play()


func stop_pour() -> void:
	if not is_instance_valid(_pour_player) or not _pour_player.playing:
		return
	var fade := create_tween()
	fade.tween_property(_pour_player, "volume_db", -48.0, 0.13).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	fade.tween_callback(Callable(_pour_player, "stop"))


func play_splash(strength: float = 0.65) -> void:
	if not is_instance_valid(_splash_player):
		return
	if _splash_player.playing:
		_splash_player.stop()
	var volume: float = lerpf(-19.0, -10.0, clampf(strength, 0.0, 1.0))
	_splash_player.volume_db = volume
	_splash_player.pitch_scale = clampf(0.96 + strength * 0.08, 0.94, 1.08)
	_splash_player.play()


func start_awakening(vial_key: int) -> void:
	var player: AudioStreamPlayer = _awakening_players.get(vial_key) as AudioStreamPlayer
	if not is_instance_valid(player):
		player = AudioStreamPlayer.new()
		player.name = "AwakeningAudio_%d" % vial_key
		player.stream = _awakening_stream
		player.volume_db = -17.0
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
