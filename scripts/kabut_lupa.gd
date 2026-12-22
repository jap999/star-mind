class_name KabutLupa
extends CharacterBody2D
## Musuh AI dengan finite state machine lima state (Pertemuan 10):
## PATROL -> ALERT (melihat pemain) -> CHASE -> ABSORB (menyentuh pemain) -> RETURN -> PATROL.
## Dengungnya diputar AudioStreamPlayer2D, jadi suara memberi tahu arah ancaman (Pertemuan 11).

signal state_changed(new_state: String)

enum State { PATROL, ALERT, CHASE, ABSORB, RETURN }

const SPEED_PATROL := 160.0
const SPEED_CHASE := 520.0
const DETECT_RADIUS := 450.0   # = jari-jari VisionArea
const LOSE_RADIUS := 700.0
const ALERT_TIME := 0.4        # waktu reaksi sebelum mengejar
const LOSE_SIGHT_TIME := 1.5
const ABSORB_TIME := 0.9
const PATROL_RADIUS := 200.0
const STATE_NAMES := ["PATROL", "ALERT", "CHASE", "ABSORB", "RETURN"]
const ANIMS := ["patroli", "waspada", "kejar", "serap", "patroli"]

var state: State = State.PATROL
var home := Vector2.ZERO
var home_star_id := ""
var target: Percikan = null
var waypoints: Array[Vector2] = []
var _wp := 0
var _alert := 0.0
var _lost := 0.0
var _absorb_left := 0.0
var _fading := false

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var vision: Area2D = $VisionArea
@onready var hitbox: Area2D = $Hitbox
@onready var ray: RayCast2D = $RayCast2D
@onready var hum: AudioStreamPlayer2D = $Dengung
@onready var mark: Label = $Tanda


func setup(star_pos: Vector2, star_id: String, player: Percikan) -> void:
	home = star_pos
	home_star_id = star_id
	target = player
	position = star_pos + Vector2.RIGHT.rotated(randf() * TAU) * PATROL_RADIUS
	for i in 4:
		waypoints.append(star_pos + Vector2.RIGHT.rotated(i * TAU / 4.0 + randf() * 0.6) * PATROL_RADIUS)


func _ready() -> void:
	hitbox.body_entered.connect(_on_hitbox_body_entered)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 1.2)


func _physics_process(delta: float) -> void:
	match state:
		State.PATROL:
			if _move_to(waypoints[_wp], SPEED_PATROL, delta):
				_wp = (_wp + 1) % waypoints.size()
			if can_see_player():
				_change_state(State.ALERT)
		State.ALERT:
			velocity = velocity.lerp(Vector2.ZERO, 1.0 - exp(-8.0 * delta))
			if not can_see_player():
				_change_state(State.PATROL)
			else:
				_alert += delta
				if _alert >= ALERT_TIME:
					_change_state(State.CHASE)
		State.CHASE:
			if target == null or GameState.player_in_safe_zone \
					or global_position.distance_to(target.global_position) > LOSE_RADIUS:
				_change_state(State.RETURN)
			else:
				if can_see_player():
					_lost = 0.0
				else:
					_lost += delta
					if _lost > LOSE_SIGHT_TIME:
						_change_state(State.RETURN)
				_move_to(target.global_position, SPEED_CHASE, delta)
		State.ABSORB:
			velocity = velocity.lerp(Vector2.ZERO, 1.0 - exp(-6.0 * delta))
			_absorb_left -= delta
			if _absorb_left <= 0.0:
				_change_state(State.RETURN)
		State.RETURN:
			if _move_to(home, SPEED_PATROL * 1.5, delta, PATROL_RADIUS):
				_change_state(State.PATROL)
	move_and_slide()
	var face := state == State.CHASE or state == State.ALERT
	var want := (target.global_position - global_position).angle() if (face and target) else 0.0
	sprite.rotation = lerp_angle(sprite.rotation, want, (8.0 if face else 3.0) * delta)


## Penglihatan = pemain di dalam VisionArea DAN garis pandang tidak terhalang asteroid.
func can_see_player() -> bool:
	if target == null or GameState.player_in_safe_zone:
		return false
	if not vision.overlaps_body(target):
		return false
	ray.target_position = to_local(target.global_position)
	ray.force_raycast_update()
	return ray.is_colliding() and ray.get_collider() == target


func _move_to(p: Vector2, speed: float, delta: float, arrive := 24.0) -> bool:
	var to := p - global_position
	var want := to.normalized() * speed if to.length() > 1.0 else Vector2.ZERO
	velocity = velocity.lerp(want, 1.0 - exp(-4.0 * delta))
	return to.length() < arrive


func _change_state(s: State) -> void:
	if s == state:
		return
	state = s
	_alert = 0.0
	_lost = 0.0
	sprite.play(ANIMS[s])
	mark.visible = s == State.ALERT or s == State.CHASE
	mark.text = "!" if s == State.ALERT else "!!"
	hum.pitch_scale = 1.3 if s == State.CHASE else 1.0
	hum.volume_db = -2.0 if s == State.CHASE else -10.0
	match s:
		State.ALERT:
			AudioManager.alert()
		State.ABSORB:
			_absorb_left = ABSORB_TIME
	state_changed.emit(STATE_NAMES[s])


func _on_hitbox_body_entered(body: Node2D) -> void:
	if body is Percikan and state in [State.PATROL, State.ALERT, State.CHASE] and not body.is_invulnerable():
		_change_state(State.ABSORB)
		body.absorbed_by(self)
		GameState.fog_absorb()


## Kabut memudar saat bintang asalnya sudah diulang, atau saat pemain sudah jauh.
func dissolve() -> void:
	if _fading:
		return
	_fading = true
	set_physics_process(false)
	hitbox.set_deferred("monitoring", false)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 1.0)
	tw.parallel().tween_property(self, "scale", Vector2(1.6, 1.6), 1.0)
	tw.parallel().tween_property(hum, "volume_db", -40.0, 1.0)
	tw.tween_callback(queue_free)
