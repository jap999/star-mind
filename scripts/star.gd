class_name Star
extends Area2D
## Satu cabang ilmu. Area2D mendeteksi pemain yang mendekat; AnimationPlayer
## memutar animasi status; GravityWell aktif hanya saat bintang berstatus emas.
## VisibleOnScreenEnabler2D menghentikan animasi saat bintang di luar layar (optimasi).

const GOLD := Color(1.0, 0.8, 0.42)

var node_id := ""
var hue := 0.0
var state := ""

@onready var glow: Sprite2D = $Glow
@onready var core: Sprite2D = $Core
@onready var anim: AnimationPlayer = $AnimationPlayer
@onready var well: Area2D = $GravityWell
@onready var well_ring: Node2D = $GravityWell/Ring


func setup(n: Dictionary, domain_hue: float) -> void:
	node_id = n["id"]
	hue = domain_hue
	position = n["pos"]


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	refresh()


func _on_body_entered(body: Node2D) -> void:
	if body is Percikan:
		body.add_candidate(self)


func _on_body_exited(body: Node2D) -> void:
	if body is Percikan:
		body.remove_candidate(self)


func refresh() -> void:
	var s := GameState.node_state(node_id)
	if s == state:
		return
	state = s
	var base := Color.from_hsv(hue, 0.55, 1.0)
	match s:
		"new":
			glow.modulate = Color.from_hsv(hue, 0.3, 0.85, 0.35)
			core.modulate = Color(1, 1, 1, 0.35)
			anim.play("baru")
		"lit":
			glow.modulate = base
			core.modulate = Color(1, 1, 1, 1)
			anim.play("terang")
		"due":
			glow.modulate = base.darkened(0.35)
			core.modulate = Color(1, 1, 1, 0.5)
			anim.play("redup")
		"gold":
			glow.modulate = GOLD
			core.modulate = Color(1, 0.95, 0.8, 1)
			anim.play("emas")
	var active := s == "gold"
	well.gravity_space_override = Area2D.SPACE_OVERRIDE_COMBINE if active else Area2D.SPACE_OVERRIDE_DISABLED
	well_ring.visible = active


func play_ignite() -> void:
	anim.play("menyala")
	anim.queue("terang")
	state = GameState.node_state(node_id)
	glow.modulate = Color.from_hsv(hue, 0.55, 1.0)
	core.modulate = Color(1, 1, 1, 1)
