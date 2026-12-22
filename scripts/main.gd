extends Node2D
## Adegan utama: membangun galaksi (394 bintang, nebula, sabuk asteroid), menjalankan
## FSM keadaan game (Pertemuan 10), sinaps, kemunculan Kabut Lupa, dan efek partikel.

const STAR_SCENE := preload("res://scenes/star.tscn")
const ASTEROID_SCENE := preload("res://scenes/asteroid.tscn")
const PUING_SCENE := preload("res://scenes/puing.tscn")
const KABUT_SCENE := preload("res://scenes/kabut_lupa.tscn")
const SOFT_TEX := preload("res://assets/sprites/soft.png")
const GLOW_SMALL := preload("res://assets/sprites/glow_small.png")
const MAX_FOG := 3
const FOG_SPAWN_R := 0.7        # kabut muncul di dekat bintang yang retensinya < 0,7
const FOG_FAR := 2600.0         # kabut di luar jarak ini memudar agar bisa muncul di tempat lain
const SAFE_RADIUS := 400.0
const BURST_POOL := 6

var stars := {}                 # id -> Star
var region := -1
var _tick := 0.0
var _fog_tick := 0.0
var _storm_pending := false
var _bursts: Array[CPUParticles2D] = []
var _burst_next := 0
var rng := RandomNumberGenerator.new()

@onready var nebula_root: Node2D = $World/Nebula
@onready var synapse_root: Node2D = $World/Synapses
@onready var star_root: Node2D = $World/Stars
@onready var asteroid_root: Node2D = $World/Asteroids
@onready var fog_root: Node2D = $World/Fog
@onready var fx_root: Node2D = $World/Effects
@onready var player: Percikan = $World/Percikan
@onready var hud: HUD = $HUD


func _ready() -> void:
	rng.seed = 1963
	_build_nebula()
	_build_stars()
	_build_belts()
	_build_burst_pool()
	player.focus_changed.connect(hud.set_focus)
	player.bumped.connect(_on_bumped)
	player.arrived_at_star.connect(_on_arrived)
	hud.start_requested.connect(start_game)
	hud.ignite_finished.connect(_on_ignite_finished)
	hud.panel_closed.connect(_on_panel_closed)
	hud.fly_to_requested.connect(_fly_to)
	hud.resume_requested.connect(resume)
	hud.quit_requested.connect(quit_to_start)
	hud.profile_loaded.connect(_reload_world_state)
	GameState.star_changed.connect(_on_star_changed)
	GameState.edges_changed.connect(_rebuild_synapses)
	GameState.level_up.connect(_on_level_up)
	GameState.set_mode(GameState.Mode.START)
	get_tree().set_auto_accept_quit(false)
	if "--selftest" in OS.get_cmdline_user_args():
		add_child(preload("res://scripts/tools/self_test.gd").new())
	elif _demo_dir() != "":
		var d: Node = preload("res://scripts/tools/demo_runner.gd").new()
		d.out_dir = _demo_dir()
		add_child(d)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		shutdown()


## Keluar dengan rapi: simpan progres, hentikan semua audio, lalu tutup.
## Tanpa ini, playback audio yang masih berjalan tertinggal di memori saat keluar.
func shutdown(exit_code := 0) -> void:
	SaveManager.save_current()
	AudioManager.stop_all()
	for f in fog_root.get_children():
		f.get_node("Dengung").stop()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(exit_code)


func _demo_dir() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--demo="):
			return a.substr(7)
	return ""


# ---------------- membangun dunia ----------------
func _build_nebula() -> void:
	for d in GameState.domains:
		var s := Sprite2D.new()
		s.texture = SOFT_TEX
		s.position = d["pos"]
		s.scale = Vector2.ONE * (d["radius"] + 260.0) / 128.0
		s.modulate = Color.from_hsv(d["hue"], 0.7, 0.8, 0.35)
		nebula_root.add_child(s)


func _build_stars() -> void:
	for n in GameState.nodes:
		var s: Star = STAR_SCENE.instantiate()
		s.setup(n, GameState.domains[n["di"]]["hue"])
		star_root.add_child(s)
		stars[n["id"]] = s


## Sabuk asteroid di celah antarrumpun: asteroid besar (StaticBody2D) dan puing (RigidBody2D).
func _build_belts() -> void:
	var nd := GameState.domains.size()
	for i in range(0, nd, 2):
		var a := (i + 0.5) / nd * TAU - PI / 2.0
		var radial := Vector2(cos(a), sin(a))
		for j in 4:
			var ast: Asteroid = ASTEROID_SCENE.instantiate()
			asteroid_root.add_child(ast)
			ast.position = radial * rng.randf_range(1650.0, 2700.0) + radial.orthogonal() * rng.randf_range(-70.0, 70.0)
			ast.setup(rng.randf_range(40.0, 85.0), rng)
		for j in rng.randi_range(12, 20):
			var p: Puing = PUING_SCENE.instantiate()
			asteroid_root.add_child(p)
			p.position = radial * rng.randf_range(1600.0, 2750.0) + radial.orthogonal() * rng.randf_range(-110.0, 110.0)
			p.setup(rng.randf_range(2.0, 6.0), rng)


## Object pooling (Pertemuan 13): partikel ledakan cahaya dibuat sekali lalu dipakai ulang.
func _build_burst_pool() -> void:
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	for i in BURST_POOL:
		var p := CPUParticles2D.new()
		p.amount = 90
		p.one_shot = true
		p.emitting = false
		p.explosiveness = 1.0
		p.lifetime = 0.9
		p.spread = 180.0
		p.gravity = Vector2.ZERO
		p.initial_velocity_min = 60.0
		p.initial_velocity_max = 380.0
		p.damping_min = 120.0
		p.damping_max = 200.0
		p.scale_amount_min = 0.3
		p.scale_amount_max = 0.8
		p.texture = GLOW_SMALL
		p.color_ramp = ramp
		fx_root.add_child(p)
		_bursts.append(p)


# ---------------- FSM keadaan game ----------------
func enter_mode(m: int) -> void:
	GameState.set_mode(m)
	player.input_enabled = m == GameState.Mode.EXPLORE
	if m != GameState.Mode.EXPLORE:
		player.autopilot = null
		player.autopilot_star = null
	if m != GameState.Mode.DISCOVER:
		player.hold_progress = 0.0
	get_tree().paused = m == GameState.Mode.PAUSED


func start_game(player_name: String) -> void:
	SaveManager.load_or_create(player_name)
	_reload_world_state()
	player.global_position = Vector2(0, 120)
	player.velocity = Vector2.ZERO
	enter_mode(GameState.Mode.EXPLORE)
	hud.refresh()


func _reload_world_state() -> void:
	for id in stars:
		stars[id].refresh()
	for f in fog_root.get_children():
		f.queue_free()
	_rebuild_synapses()
	hud.refresh()


func quit_to_start() -> void:
	SaveManager.save_current()
	for f in fog_root.get_children():
		f.queue_free()
	enter_mode(GameState.Mode.START)
	hud.show_start()


func resume() -> void:
	hud.hide_pause()
	enter_mode(GameState.Mode.EXPLORE)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_fps"):
		hud.toggle_perf()
		return
	if GameState.mode != GameState.Mode.EXPLORE:
		return
	if event.is_action_pressed("interact") and player.focus:
		open_star(player.focus)
	elif event.is_action_pressed("pause") or event.is_action_pressed("cancel"):
		enter_mode(GameState.Mode.PAUSED)
		hud.show_pause()
	elif event.is_action_pressed("atlas"):
		enter_mode(GameState.Mode.ATLAS)
		hud.show_atlas()
	elif event.is_action_pressed("napas"):
		enter_mode(GameState.Mode.BREATH)
		hud.show_breath()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_click_world()
	else:
		return
	get_viewport().set_input_as_handled()


func _click_world() -> void:
	var w := get_global_mouse_position()
	var best: Star = null
	var bd := 40.0 / player.cam.zoom.x
	for s in stars.values():
		var d: float = s.global_position.distance_to(w)
		if d < bd:
			bd = d
			best = s
	if best and best.global_position.distance_to(player.global_position) < 85.0:
		open_star(best)
	elif best:
		player.autopilot = best.global_position
		player.autopilot_star = best
	else:
		player.autopilot = w
		player.autopilot_star = null


func _on_arrived(s: Star) -> void:
	if GameState.mode == GameState.Mode.EXPLORE:
		open_star(s)


func _fly_to(id: String) -> void:
	enter_mode(GameState.Mode.EXPLORE)
	var s: Star = stars[id]
	player.autopilot = s.global_position
	player.autopilot_star = s
	hud.toast("Terbang ke %s" % GameState.by_id[id]["name"])


func open_star(s: Star) -> void:
	var id := s.node_id
	if GameState.node_state(id) == "new":
		enter_mode(GameState.Mode.DISCOVER)
		hud.show_discover(id)
	else:
		enter_mode(GameState.Mode.REVIEW)
		hud.show_review(GameState.make_question(id))


func _on_ignite_finished(id: String) -> void:
	var s: Star = stars[id]
	s.play_ignite()
	burst(s.global_position, GameState.domains[GameState.by_id[id]["di"]]["hue"])
	AudioManager.bell()
	_storm_pending = GameState.storm_due()


func _on_panel_closed() -> void:
	enter_mode(GameState.Mode.EXPLORE)
	if _storm_pending:
		_storm_pending = false
		await get_tree().create_timer(0.9).timeout
		if GameState.mode == GameState.Mode.EXPLORE:
			enter_mode(GameState.Mode.STORM)
			hud.show_storm(GameState.next_storm_kind())


func _on_star_changed(id: String) -> void:
	if stars.has(id):
		stars[id].refresh()
	hud.refresh()


func _on_bumped(strength: float) -> void:
	if strength > 120.0:
		AudioManager.thud()
		AudioManager.buzz(40, clampf(strength / 1000.0, 0.2, 0.8))


func _on_level_up(_level: int, _title: String) -> void:
	burst(player.global_position, 0.12, true)


func _process(delta: float) -> void:
	if GameState.mode == GameState.Mode.START:
		return
	_tick += delta
	if _tick > 1.0:
		# Optimasi: retensi hanya berubah pada bintang yang sudah ditemukan.
		_tick = 0.0
		for id in GameState.data["nodes"]:
			if stars.has(id):
				stars[id].refresh()
		hud.refresh()
	_update_region()
	_fog_tick += delta
	if _fog_tick > 2.0:
		_fog_tick = 0.0
		_manage_fog()


func _update_region() -> void:
	var reg := -1
	var rd := INF
	for i in GameState.domains.size():
		var d: Dictionary = GameState.domains[i]
		var dist: float = d["pos"].distance_to(player.global_position)
		if dist < d["radius"] + 240.0 and dist < rd:
			rd = dist
			reg = i
	if reg != region:
		region = reg
		hud.show_region(reg)
		AudioManager.set_chord(maxi(reg, 0))


# ---------------- Kabut Lupa ----------------
func _manage_fog() -> void:
	for f in fog_root.get_children():
		var kf: KabutLupa = f
		if GameState.retention(kf.home_star_id) >= FOG_SPAWN_R or kf.global_position.distance_to(player.global_position) > FOG_FAR:
			kf.dissolve()
	if fog_root.get_child_count() >= MAX_FOG or GameState.mode == GameState.Mode.START:
		return
	var taken := fog_root.get_children().map(func(f): return f.home_star_id)
	var best_id := ""
	var best_d := INF
	for id in GameState.data["nodes"]:
		if id in taken or GameState.retention(id) >= FOG_SPAWN_R:
			continue
		var p: Vector2 = GameState.by_id[id]["pos"]
		var d := p.distance_to(player.global_position)
		if p.length() < SAFE_RADIUS + 250.0 or d < 500.0 or d > FOG_FAR - 400.0:
			continue
		if d < best_d:
			best_d = d
			best_id = id
	if best_id != "":
		spawn_fog(best_id)


func spawn_fog(star_id: String) -> KabutLupa:
	var k: KabutLupa = KABUT_SCENE.instantiate()
	k.setup(GameState.by_id[star_id]["pos"], star_id, player)
	fog_root.add_child(k)
	return k


# ---------------- sinaps & efek ----------------
func _rebuild_synapses() -> void:
	for c in synapse_root.get_children():
		c.queue_free()
	for key in GameState.data["edges"]:
		var ab: PackedStringArray = key.split("|")
		if not (GameState.by_id.has(ab[0]) and GameState.by_id.has(ab[1])):
			continue
		var A: Dictionary = GameState.by_id[ab[0]]
		var B: Dictionary = GameState.by_id[ab[1]]
		var w := int(GameState.data["edges"][key])
		var pa: Vector2 = A["pos"]
		var pb: Vector2 = B["pos"]
		var mid := (pa + pb) / 2.0
		var dir := pb - pa
		var bend := 0.2 * dir.length() * (1.0 if key.hash() % 2 == 0 else -1.0)
		var ctrl := mid + dir.normalized().orthogonal() * bend
		var line := Line2D.new()
		for i in 17:
			var t := i / 16.0
			line.add_point(pa.lerp(ctrl, t).lerp(ctrl.lerp(pb, t), t))
		line.width = 2.0 + minf(w, 6) * 0.8
		var cross: bool = A["di"] != B["di"]
		line.default_color = Color(1.0, 0.8, 0.42, 0.45) if cross else Color.from_hsv(GameState.domains[A["di"]]["hue"], 0.5, 1.0, 0.35)
		line.antialiased = true
		synapse_root.add_child(line)


func burst(at: Vector2, hue: float, gold := false) -> void:
	var p := _bursts[_burst_next]
	_burst_next = (_burst_next + 1) % BURST_POOL
	p.global_position = at
	p.color = Color(1.0, 0.82, 0.45) if gold else Color.from_hsv(hue, 0.5, 1.0)
	p.lifetime = 0.4 if GameState.settings["gerak_dikurangi"] else 0.9
	p.restart()


## Untuk uji performa: mematikan culling animasi bintang di luar layar.
func disable_star_culling() -> void:
	for s in stars.values():
		var en: Node = s.get_node_or_null("VisibleOnScreenEnabler2D")
		if en:
			en.free()
		s.anim.process_mode = Node.PROCESS_MODE_INHERIT
