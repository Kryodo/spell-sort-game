extends Control

var _time: float = 0.0
var _motes: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_motes = [
		{"origin": Vector2(184.0, 682.0), "speed": 5.2, "phase": 0.4, "size": 1.3},
		{"origin": Vector2(256.0, 737.0), "speed": 4.0, "phase": 2.1, "size": 1.0},
		{"origin": Vector2(478.0, 700.0), "speed": 4.7, "phase": 1.2, "size": 1.4},
		{"origin": Vector2(532.0, 787.0), "speed": 3.6, "phase": 3.2, "size": 1.1},
		{"origin": Vector2(142.0, 846.0), "speed": 3.2, "phase": 4.1, "size": 1.0},
		{"origin": Vector2(612.0, 833.0), "speed": 4.4, "phase": 5.0, "size": 1.3},
		{"origin": Vector2(330.0, 705.0), "speed": 2.8, "phase": 2.7, "size": 0.9}
	]
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	for mote in _motes:
		var origin: Vector2 = mote["origin"]
		var speed: float = float(mote["speed"])
		var phase: float = float(mote["phase"])
		var radius: float = float(mote["size"])
		var cycle := _time * speed * 0.12 + phase
		var position_value := origin + Vector2(
			sin(cycle * 0.55) * 7.0,
			-fposmod(_time * speed * 2.0 + phase * 13.0, 146.0)
		)
		var pulse := 0.5 + 0.5 * sin(cycle * 1.4)
		var alpha := 0.035 + pulse * 0.026
		draw_circle(
			position_value,
			radius * 2.7,
			Color(0.88, 0.70, 0.43, alpha * 0.24)
		)
		draw_circle(
			position_value,
			radius,
			Color(0.94, 0.82, 0.59, alpha)
		)
