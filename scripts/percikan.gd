class_name Percikan
extends CharacterBody2D
## Pemain. Gerak memakai percepatan, redaman eksponensial, dan batas kecepatan
## (dipindahkan dari prototipe JavaScript), ditambah tarikan sumur gravitasi
## lewat get_gravity() dan tumbukan lenting dengan puing.

signal focus_changed(star: Star)
signal bumped(strength: float)
signal arrived_at_star(star: Star)

const ACC := 2300.0          # percepatan mesin (unit/s^2)
const MAXV := 1100.0         # kecepatan maksimum (unit/s)
const WORLD_R := 3300.0      # jari-jari batas dunia
const G_MAX := 1400.0        # batas tarikan sumur (unit/s^2)
const M_EFF := 3.0           # massa efektif Percikan saat menabrak puing
const PANTUL := 0.6          # sisa laju setelah memantul dari asteroid
const FOCUS_R := 78.0

var input_enabled := false
var autopilot = null          # Vector2 tujuan, atau null
var autopilot_star: Star = null
var hold_progress := 0.0      # 0..1 saat menahan tombol menyalakan
var invulnerable := 0.0
var speed_cap := 1.0
var zoom_target := 0.55
var reduced_motion := false
var focus: Star = null
var _candidates: Array[Star] = []

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var trail: GPUParticles2D = $Trail
@onready var cam: Camera2D = $Camera2D


func _ready() -> void:
	reduced_motion = GameState.settings["gerak_dikurangi"]
	GameState.setting_changed.connect(_on_setting_changed)


func _on_setting_changed(key: String, value: Variant) -> void:
	if key == "gerak_dikurangi":
		reduced_motion = value


func add_candidate(s: Star) -> void:
	if not _candidates.has(s):
		_candidates.append(s)


func remove_candidate(s: Star) -> void:
	_candidates.erase(s)


func is_invulnerable() -> bool:
	return invulnerable > 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_target = clampf(zoom_target * 1.12, 0.18, 1.6)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_target = clampf(zoom_target / 1.12, 0.18, 1.6)


func _physics_process(delta: float) -> void:
	var dir := Vector2.ZERO
	if input_enabled:
		dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if Input.is_action_pressed("zoom_in"):
			zoom_target = clampf(zoom_target * (1.0 + delta), 0.18, 1.6)
		if Input.is_action_pressed("zoom_out"):
			zoom_target = clampf(zoom_target / (1.0 + delta), 0.18, 1.6)
	var steering := false
	if dir == Vector2.ZERO and autopilot != null and input_enabled:
		var to: Vector2 = autopilot - global_position
		var want := minf(MAXV, to.length() * 2.6)
		velocity += (to.normalized() * want - velocity) * 5.0 * delta
		steering = true
		if to.length() < 24.0:
			autopilot = null
			if autopilot_star:
				var s := autopilot_star
				autopilot_star = null
				arrived_at_star.emit(s)
	else:
		if dir != Vector2.ZERO:
			autopilot = null
			autopilot_star = null
		velocity += dir * ACC * delta

	var drag := 6.0 if not input_enabled else (0.6 if (dir != Vector2.ZERO or steering) else 2.4)
	velocity *= exp(-drag * delta)

	# Sumur gravitasi bintang emas (Area2D gravity point).
	var g := get_gravity().limit_length(G_MAX)
	velocity += g * delta
	if g.length() > 1.0:
		speed_cap = 1.25
	else:
		speed_cap = move_toward(speed_cap, 1.0, delta * 0.25 / 0.8)
	velocity = velocity.limit_length(MAXV * speed_cap)

	var r := global_position.length()
	if r > WORLD_R:
		velocity -= global_position / r * 900.0 * delta

	var v_before := velocity
	move_and_slide()
	_resolve_collisions(v_before)
	invulnerable = maxf(0.0, invulnerable - delta)
	_update_focus()
	_animate(delta)


# Tumbukan: asteroid besar memantulkan; puing dihitung sebagai tumbukan lenting.
func _resolve_collisions(v_before: Vector2) -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		var other := c.get_collider()
		if other is RigidBody2D:
			var m: float = other.mass
			var vn: float = (v_before - other.linear_velocity).dot(-n)
			if vn <= 0.0:
				continue
			other.apply_central_impulse(-n * (2.0 * M_EFF * m / (M_EFF + m)) * vn)
			velocity = v_before + n * (2.0 * m / (M_EFF + m)) * vn
			bumped.emit(vn)
		elif v_before.dot(n) < -40.0:
			velocity = v_before.bounce(n) * PANTUL
			bumped.emit(-v_before.dot(n))
			_squash()


func _squash() -> void:
	if reduced_motion:
		return
	sprite.scale = Vector2(1.25, 0.8)
	var tw := create_tween()
	tw.tween_property(sprite, "scale", Vector2.ONE, 0.15)


func _update_focus() -> void:
	var best: Star = null
	var bd := FOCUS_R
	for s in _candidates:
		if not is_instance_valid(s):
			continue
		var d := s.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = s
	if best != focus:
		focus = best
		focus_changed.emit(focus)


func _animate(delta: float) -> void:
	var speed := velocity.length()
	if hold_progress > 0.0:
		if sprite.animation != "menyalakan":
			sprite.play("menyalakan")
			sprite.pause()
		sprite.frame = clampi(int(hold_progress * 10.0), 0, 9)
		sprite.rotation = lerp_angle(sprite.rotation, 0.0, 10.0 * delta)
	elif speed > 60.0:
		if sprite.animation != "terbang":
			sprite.play("terbang")
		sprite.rotation = lerp_angle(sprite.rotation, velocity.angle(), 10.0 * delta)
	else:
		if sprite.animation != "diam":
			sprite.play("diam")
		sprite.rotation = lerp_angle(sprite.rotation, 0.0, 4.0 * delta)
	trail.amount_ratio = clampf(speed / MAXV, 0.12, 1.0) * (0.35 if reduced_motion else 1.0)
	sprite.modulate.a = 0.35 if (invulnerable > 0.0 and fmod(invulnerable, 0.2) < 0.1) else 1.0
	cam.offset = cam.offset.lerp(velocity * 0.22, 1.0 - exp(-4.5 * delta))
	var z := zoom_target * (1.0 - clampf(speed / 4200.0, 0.0, 0.2))
	cam.zoom = cam.zoom.lerp(Vector2(z, z), 1.0 - exp(-3.0 * delta))


## Dipanggil Kabut Lupa saat menyerap: pemain terdorong dan kebal 2 detik.
func absorbed_by(fog: Node2D) -> void:
	invulnerable = 2.0
	velocity = (global_position - fog.global_position).normalized() * 650.0
	AudioManager.absorb()
	AudioManager.buzz(220, 0.8)
