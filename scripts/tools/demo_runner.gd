extends Node
## Demo otomatis untuk mengambil tangkapan layar laporan dan mengukur performa:
##   godot --path . -- --demo=<folder keluaran>
## Profil "Demo" dibuat ulang setiap kali, lalu skenario dimainkan otomatis.
## Pengaturan pemain dikembalikan seperti semula di akhir demo.

var out_dir := ""
var main: Node
var hud: HUD
var player: Percikan
var _saved_settings := {}


func _ready() -> void:
	main = get_parent()
	hud = main.hud
	player = main.player
	DirAccess.make_dir_recursive_absolute(out_dir)
	_saved_settings = GameState.settings.duplicate()
	print("Waktu muat sampai layar mulai: %d ms" % Time.get_ticks_msec())
	run()


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func shot(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := out_dir.path_join(file_name + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", file_name)


func node_by_name(n: String) -> String:
	for x in GameState.nodes:
		if x["name"] == n:
			return x["id"]
	return GameState.nodes[0]["id"]


func domain_index(part: String) -> int:
	for i in GameState.domains.size():
		if String(GameState.domains[i]["name"]).contains(part):
			return i
	return 0


func place(pos: Vector2, zoom: float) -> void:
	player.global_position = pos
	player.velocity = Vector2.ZERO
	player.zoom_target = zoom
	player.cam.zoom = Vector2(zoom, zoom)
	player.cam.offset = Vector2.ZERO
	player.cam.reset_smoothing()


func wait_state(k: KabutLupa, s: int, limit: float) -> void:
	var t := 0.0
	while k.state != s and t < limit:
		await wait(0.02)
		t += 0.02


func run() -> void:
	SaveManager.delete_profile("Demo")
	await wait(2.0)
	await shot("01_layar_mulai")

	hud.start_with("Demo")
	var di := domain_index("Informatika")
	var dom: Dictionary = GameState.domains[di]
	var first_id: String = dom["nodes"][0]
	var p0: Vector2 = GameState.by_id[first_id]["pos"]
	place(p0 + p0.normalized() * -520.0, 0.6)
	player.autopilot = p0
	await wait(1.4)
	await shot("02_terbang")
	await wait(1.2)

	# Menemukan bintang yang membawa misi indra, lalu menyalakannya (tahan tombol).
	var quest_id := node_by_name("Kimia Pangan")
	place(GameState.by_id[quest_id]["pos"] + Vector2(20, 10), 0.6)
	await wait(0.6)
	main.open_star(main.stars[quest_id])
	await wait(0.4)
	Input.action_press("interact")
	await wait(0.6)
	await shot("03_bintang_baru")
	await wait(0.7)
	Input.action_release("interact")
	await wait(0.15)
	await shot("04_bintang_menyala")
	await wait(1.0)
	main._storm_pending = false

	# Progres contoh: beberapa rumpun dijelajahi, sebagian redup, sebagian emas.
	var ids: Array = []
	for dj in [di, (di + 1) % 15, (di + 14) % 15, (di + 7) % 15]:
		var dn: Array = GameState.domains[dj]["nodes"]
		for k in mini(dn.size(), 14 if dj == di else 8):
			if not GameState.data["nodes"].has(dn[k]):
				GameState.ignite(dn[k])
			ids.append(dn[k])
	var now := GameState.now_min()
	for k in ids.size():
		var st: Dictionary = GameState.data["nodes"][ids[k]]
		if k % 5 == 3:
			st["t"] = now - st["S"] * 1.4          # redup, perlu diulang
		elif k % 7 == 2:
			st["S"] = 240.0
			st["m"] = 1                              # emas
	GameState.data["answers"] = 26
	GameState.data["correct"] = 22
	GameState.data["best"] = 7
	for s in main.stars.values():
		s.refresh()
	main._rebuild_synapses()
	hud.refresh()
	main._storm_pending = false
	place(dom["pos"] * 0.8, 0.2)
	await wait(3.0)
	await shot("05_galaksi_sinaps")

	# Ulangan pada bintang redup
	var due_id := ""
	for id in ids:
		if GameState.node_state(id) == "due" and GameState.by_id[id]["di"] == di:
			due_id = id
			break
	place(GameState.by_id[due_id]["pos"] + Vector2(15, 0), 0.6)
	await wait(1.2)
	main.open_star(main.stars[due_id])
	await wait(1.5)
	await shot("06_ulangan")
	hud.answer_index(int(hud._q["correct"]))
	await wait(0.5)
	await shot("07_ulangan_benar")
	hud._close(hud.review_panel)
	await wait(0.6)

	# Kabut Lupa: PATROL -> ALERT -> CHASE -> ABSORB
	for f in main.fog_root.get_children():
		f.queue_free()
	var fog_id := ""
	for id in ids:
		if GameState.node_state(id) == "due" and id != due_id:
			fog_id = id
			break
	var t0 := Time.get_ticks_usec()
	var k: KabutLupa = main.spawn_fog(fog_id)
	print("Waktu memunculkan Kabut Lupa: %.2f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	k.state_changed.connect(func(s): print("FSM Kabut Lupa -> ", s))
	var fp: Vector2 = GameState.by_id[fog_id]["pos"]
	k.global_position = fp + Vector2(200, 0)
	place(fp + Vector2(1000, 0), 0.5)
	player.input_enabled = false
	await wait(1.6)
	await shot("08_kabut_patroli")
	place(k.global_position + Vector2(430, 0), 0.5)
	await wait_state(k, KabutLupa.State.ALERT, 3.0)
	await wait(0.1)
	await shot("09_kabut_waspada")
	await wait_state(k, KabutLupa.State.CHASE, 2.0)
	await wait(0.3)
	await shot("10_kabut_mengejar")
	await wait_state(k, KabutLupa.State.ABSORB, 5.0)
	await wait(0.3)
	await shot("11_kabut_menyerap")
	player.input_enabled = true
	await wait(1.0)

	# Sabuk asteroid: Percikan menabrak puing
	var puing: Puing = null
	for n in main.asteroid_root.get_children():
		if n is Puing:
			puing = n
			break
	var pp := puing.global_position
	place(pp + Vector2(-260, 0), 0.8)
	player.velocity = Vector2(1000, 0)
	player.autopilot = pp + Vector2(400, 0)
	await wait(0.25)
	await shot("12_sabuk_asteroid")
	await wait(0.5)
	await shot("13_puing_terdorong")
	print("Laju puing setelah ditabrak: %.0f unit/s" % puing.linear_velocity.length())
	player.autopilot = null

	# Sumur gravitasi bintang emas
	var gold_id := ""
	for id in ids:
		if GameState.node_state(id) == "gold":
			gold_id = id
			break
	var gp: Vector2 = GameState.by_id[gold_id]["pos"]
	place(gp + Vector2(190, -60), 0.7)
	player.velocity = Vector2(0, 300)
	await wait(0.9)
	await shot("14_sumur_gravitasi")

	# Naik level
	var lv := GameState.level_of(int(GameState.data["xp"]))
	GameState.gain_xp(GameState.lvl_xp(lv + 1) - int(GameState.data["xp"]), "Contoh naik level")
	await wait(0.45)
	await shot("15_naik_level")
	await wait(2.5)

	# Badai Sinaps: Gema
	main.enter_mode(GameState.Mode.STORM)
	hud.show_storm("gema")
	await wait(0.5)
	await shot("16_badai_intro")
	hud.storm._start()
	await wait(1.3)
	await shot("17_badai_gema")
	var guard := 0.0
	while not hud.storm._input and guard < 10.0:
		await wait(0.1)
		guard += 0.1
	for v in hud.storm._seq:
		hud.storm._gema_press(v)
		await wait(0.25)
	await wait(0.8)
	await shot("18_badai_hasil")
	hud.storm._close()
	await wait(0.5)

	# Badai Sinaps: Kilat (diambil di tengah permainan)
	main.enter_mode(GameState.Mode.STORM)
	hud.show_storm("kilat")
	await wait(0.3)
	hud.storm._start()
	await wait(4.4)
	await shot("19_badai_kilat")
	hud.storm._close()
	await wait(0.5)

	# Atlas dengan pencarian
	main.enter_mode(GameState.Mode.ATLAS)
	hud.show_atlas()
	await wait(0.3)
	hud.atlas._search.text = "kimia"
	hud.atlas._filter()
	await wait(0.3)
	await shot("20_atlas")
	hud.atlas._close()
	await wait(0.4)

	# Napas tenang
	main.enter_mode(GameState.Mode.BREATH)
	hud.show_breath()
	await wait(3.8)
	await shot("21_napas_tenang")
	hud.breath._close()
	await wait(0.4)

	# Menu jeda: statistik skor dan pengaturan
	main.enter_mode(GameState.Mode.PAUSED)
	hud.show_pause()
	await wait(0.3)
	await shot("22_jeda_statistik")
	hud.pause_menu._show_tab(1)
	await wait(0.2)
	await shot("23_jeda_pengaturan")
	main.resume()
	await wait(0.3)

	# Overlay performa (F3)
	GameState.set_setting("fps", true)
	place(dom["pos"], 0.55)
	await wait(1.2)
	await shot("24_overlay_performa")

	# Uji tampilan pada resolusi lain (bug UI: tampilan terpotong)
	get_window().size = Vector2i(1024, 768)
	main.open_star(main.stars[due_id])
	await wait(0.8)
	await shot("25_resolusi_4x3_ulangan")
	hud._close(hud.review_panel)
	get_window().size = Vector2i(600, 900)
	main.enter_mode(GameState.Mode.PAUSED)
	hud.show_pause()
	await wait(0.8)
	await shot("26_resolusi_potret_jeda")
	main.resume()
	get_window().size = Vector2i(1280, 720)
	await wait(0.6)

	await benchmark(dom)
	for key in _saved_settings:
		if GameState.settings[key] != _saved_settings[key]:
			GameState.set_setting(key, _saved_settings[key])
	print("DEMO SELESAI")
	main.shutdown()


## Uji performa (Pertemuan 13): rata-rata FPS dan waktu proses per frame,
## dengan dan tanpa culling animasi bintang di luar layar. V-Sync dimatikan sementara.
func benchmark(dom: Dictionary) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	place(dom["pos"], 0.55)
	await wait(1.0)
	var a := await measure(4.0)
	main.disable_star_culling()
	await wait(1.0)
	var b := await measure(4.0)
	print("BENCH dengan culling   : %.0f FPS rata-rata, frame terlama %.1f ms" % [a[0], a[1]])
	print("BENCH tanpa culling    : %.0f FPS rata-rata, frame terlama %.1f ms" % [b[0], b[1]])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)


func measure(seconds: float) -> Array:
	var frames := 0
	var proc := 0.0
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < seconds * 1000000.0:
		await get_tree().process_frame
		frames += 1
		proc += Performance.get_monitor(Performance.TIME_PROCESS)
	var dt := (Time.get_ticks_usec() - t0) / 1000000.0
	return [frames / dt, proc / frames * 1000.0]
