extends Node2D
## Lingkaran tipis penanda batas sumur gravitasi.

@export var radius := 220.0
var _t := 0.0


func _process(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()


func _draw() -> void:
	var a := 0.18 + 0.08 * sin(_t * 2.0)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 96, Color(1.0, 0.8, 0.42, a), 2.0, true)
	draw_arc(Vector2.ZERO, radius * fmod(_t * 0.35, 1.0), 0.0, TAU, 64, Color(1.0, 0.8, 0.42, 0.12 * (1.0 - fmod(_t * 0.35, 1.0))), 3.0, true)
