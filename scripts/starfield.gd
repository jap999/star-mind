extends Node2D
## Bintang latar tiga lapis dengan paralaks (digambar di CanvasLayer belakang).

var _layers: Array = []   # [parallax, size, alpha, points]


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for spec in [[150, 0.05, 1.0, 0.45], [110, 0.14, 1.5, 0.6], [60, 0.3, 2.2, 0.8]]:
		var pts: Array = []
		for i in spec[0]:
			pts.append(Vector2(rng.randf(), rng.randf()))
		_layers.append([spec[1], spec[2], spec[3], pts])


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var size := get_viewport_rect().size
	var cam := get_viewport().get_camera_2d()
	var c := cam.get_screen_center_position() if cam else Vector2.ZERO
	for L in _layers:
		var off: Vector2 = -c * float(L[0])
		for p in L[3]:
			var x := fposmod(p.x * size.x + off.x, size.x)
			var y := fposmod(p.y * size.y + off.y, size.y)
			draw_circle(Vector2(x, y), L[1], Color(0.85, 0.9, 1.0, L[2]))
