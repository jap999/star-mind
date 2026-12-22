class_name HoldRing
extends Control
## Lingkaran progres untuk aksi "tahan untuk menyalakan".

var progress := 0.0:
	set(v):
		progress = v
		queue_redraw()
var hue := 0.12


func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) / 2.0 - 6.0
	draw_arc(c, r, 0.0, TAU, 64, Color(1, 1, 1, 0.15), 5.0, true)
	if progress > 0.0:
		draw_arc(c, r, -PI / 2.0, -PI / 2.0 + TAU * progress, 64, Color.from_hsv(hue, 0.5, 1.0), 6.0, true)
	draw_circle(c, r * (0.35 + 0.25 * progress), Color.from_hsv(hue, 0.4, 1.0, 0.25 + 0.6 * progress))
