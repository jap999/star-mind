class_name MiniMap
extends Control
## Peta mini: rumpun (warna), bintang menyala, posisi pemain, dan Kabut Lupa.

const WORLD_HALF := 2900.0
var player: Node2D
var fog_root: Node2D
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	if _t > 0.1:
		_t = 0.0
		queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	var s := (size.x / 2.0 - 6.0) / WORLD_HALF
	draw_circle(c, size.x / 2.0, Color(0.035, 0.05, 0.1, 0.85))
	draw_arc(c, size.x / 2.0 - 1.0, 0.0, TAU, 64, Color(1, 1, 1, 0.15), 1.0, true)
	for d in GameState.domains:
		draw_circle(c + d["pos"] * s, maxf(4.0, d["radius"] * s), Color.from_hsv(d["hue"], 0.6, 0.9, 0.25))
	for id in GameState.data["nodes"]:
		var st := GameState.node_state(id)
		var col := Color(1.0, 0.8, 0.42) if st == "gold" else (Color(1, 1, 1, 0.35) if st == "due" else Color(1, 1, 1, 0.9))
		draw_circle(c + GameState.by_id[id]["pos"] * s, 1.3, col)
	draw_circle(c, 3.0, Color(1.0, 0.86, 0.55))
	if fog_root:
		for f in fog_root.get_children():
			draw_circle(c + f.global_position * s, 3.0, Color(0.8, 0.5, 1.0))
	if player:
		draw_circle(c + player.global_position * s, 3.5, Color(1, 1, 1))
