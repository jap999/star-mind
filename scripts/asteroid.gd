class_name Asteroid
extends StaticBody2D
## Asteroid besar: bentuk poligon acak, menahan gerak dan menghalangi pandangan Kabut Lupa.


func setup(radius: float, rng: RandomNumberGenerator) -> void:
	var pts := PackedVector2Array()
	var count := 11
	for i in count:
		var a := i * TAU / count + rng.randf_range(-0.15, 0.15)
		pts.append(Vector2.RIGHT.rotated(a) * radius * rng.randf_range(0.75, 1.1))
	$CollisionPolygon2D.polygon = pts
	$Polygon2D.polygon = pts
	$Polygon2D.color = Color(0.2, 0.19, 0.24).lightened(rng.randf_range(0.0, 0.12))
	var outline := pts.duplicate()
	outline.append(pts[0])
	$Line2D.points = outline
	rotation = rng.randf() * TAU
