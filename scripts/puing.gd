class_name Puing
extends RigidBody2D
## Puing asteroid: digerakkan mesin fisika (massa, pantulan, gesekan, redaman, gravitasi sumur).


func setup(m: float, rng: RandomNumberGenerator) -> void:
	mass = m
	var r := 7.0 + m * 2.2
	var shape := CircleShape2D.new()
	shape.radius = r
	$CollisionShape2D.shape = shape
	var pts := PackedVector2Array()
	for i in 7:
		pts.append(Vector2.RIGHT.rotated(i * TAU / 7.0) * r * rng.randf_range(0.8, 1.15))
	$Sprite/Polygon2D.polygon = pts
	$Sprite/Polygon2D.color = Color(0.36, 0.33, 0.4).lightened(rng.randf_range(0.0, 0.15))
	rotation = rng.randf() * TAU
