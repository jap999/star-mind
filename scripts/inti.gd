extends Area2D
## Inti "Rasa Ingin Tahu": titik awal dan zona aman (Kabut Lupa tidak mengejar ke sini).


func _ready() -> void:
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)
	var tw := create_tween().set_loops()
	tw.tween_property($Glow, "scale", Vector2(2.3, 2.3), 1.6).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property($Glow, "self_modulate:a", 1.0, 1.6)
	tw.tween_property($Glow, "scale", Vector2(1.9, 1.9), 1.6).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property($Glow, "self_modulate:a", 0.75, 1.6)


func _on_enter(b: Node2D) -> void:
	if b is Percikan:
		GameState.player_in_safe_zone = true


func _on_exit(b: Node2D) -> void:
	if b is Percikan:
		GameState.player_in_safe_zone = false
