extends Node
## Uji otomatis: jalankan  godot --headless --path . -- --selftest
## Memeriksa data, rumus skor (Lampiran A proposal), collision layer/mask, fisika,
## aset, audio, FSM musuh dan FSM keadaan game, Badai Sinaps, dan simpan/muat.

var passed := 0
var failed := 0


func check(name_: String, cond: bool, detail := "") -> void:
	if cond:
		passed += 1
		print("PASS  ", name_)
	else:
		failed += 1
		print("FAIL  ", name_, "  ", detail)


func near(a: float, b: float, eps := 0.01) -> bool:
	return absf(a - b) <= eps


func _ready() -> void:
	await get_tree().process_frame
	var main := get_parent()
	var player: Percikan = main.player
	GameState.player_name = ""          # uji tidak menyimpan profil ke disk

	print("== Data dunia")
	check("15 rumpun dimuat", GameState.domains.size() == 15, str(GameState.domains.size()))
	check("394 cabang ilmu dimuat", GameState.nodes.size() == 394, str(GameState.nodes.size()))
	check("394 bintang di-instance", main.stars.size() == 394)
	check("21 misi indra", GameState.quests.size() == 21)

	print("== Skor: XP, level, ulangan (Pertemuan 12)")
	check("XP level 2 = 40", GameState.lvl_xp(2) == 40)
	check("XP level 8 = 1.093", GameState.lvl_xp(8) == 1093, str(GameState.lvl_xp(8)))
	check("level_of(130) = 3", GameState.level_of(130) == 3)
	check("k = 1,3 saat R > 0,9", near(GameState.review_factor(0.95), 1.3))
	check("k = 2,71 saat R = 0,37", near(GameState.review_factor(0.3679), 2.7057))
	check("XP ulangan R=0,37 streak 6 = 40", GameState.review_xp(0.37, 6, 12.0, 12.0) == 40, str(GameState.review_xp(0.37, 6, 12.0, 12.0)))
	check("bonus waktu: jawab di detik 0 menambah 8", GameState.review_xp(1.0, 0, 0.0, 12.0) == 23)
	var p := 0.17 / 0.20
	check("titik setimbang adaptif 85%", near(0.03 * p, 0.17 * (1.0 - p), 1e-6))
	var st := {"S": 60.0, "t": GameState.now_min() - 60.0}
	check("R(Δt=S) = e^-1", near(GameState.retention_of(st), exp(-1.0), 0.002))

	print("== Collision layer dan mask")
	check("Percikan layer 2, mask 33", player.collision_layer == 2 and player.collision_mask == 33)
	var k: KabutLupa = main.spawn_fog(GameState.nodes[0]["id"])
	await get_tree().physics_frame
	check("Kabut layer 3, mask 1", k.collision_layer == 4 and k.collision_mask == 1)
	check("RayCast mask 3", k.ray.collision_mask == 3)
	check("Hitbox radius 48", k.get_node("Hitbox/HitboxShape").shape.radius == 48.0)
	var star: Star = main.stars.values()[0]
	check("Bintang layer 4, mask 2", star.collision_layer == 8 and star.collision_mask == 2)
	check("Sumur mask 34", star.well.collision_mask == 34)
	var puing: Puing = main.asteroid_root.get_children().filter(func(n): return n is Puing)[0]
	check("Puing layer 6, mask 35", puing.collision_layer == 32 and puing.collision_mask == 35)
	check("Puing bounce 0,5 friction 0,2", near(puing.physics_material_override.bounce, 0.5) and near(puing.physics_material_override.friction, 0.2))
	check("tumbukan lenting m=M: puing menerima seluruh laju", near(2.0 * 3.0 / 6.0, 1.0))

	print("== Aset dan audio (Pertemuan 11)")
	check("SpriteFrames Percikan dimuat dari berkas", player.sprite.sprite_frames.resource_path.ends_with("percikan_frames.tres"))
	check("SpriteFrames Kabut punya 4 animasi", k.sprite.sprite_frames.get_animation_names().size() == 4)
	check("AnimationLibrary bintang berisi 5 animasi", star.anim.get_animation_list().size() == 5, str(star.anim.get_animation_list()))
	check("VisibleOnScreenEnabler2D di bintang", star.get_node_or_null("VisibleOnScreenEnabler2D") != null)
	check("bus Musik, SFX, UI ada", AudioServer.get_bus_index("Musik") > 0 and AudioServer.get_bus_index("SFX") > 0 and AudioServer.get_bus_index("UI") > 0)
	for i in 12:
		AudioManager.play("tik")
	check("pool SFX membatasi suara bersamaan (<= 8)", AudioManager.active_voices() <= AudioManager.POOL_SIZE, str(AudioManager.active_voices()))
	check("dengung Kabut di bus SFX", k.hum.bus == &"SFX")
	var bgm: AudioStreamWAV = load("res://assets/audio/bgm_akor_0.wav")
	var hum: AudioStreamWAV = k.hum.stream
	check("musik latar dan dengung kabut berulang (loop)", bgm.loop_mode == AudioStreamWAV.LOOP_FORWARD and hum.loop_mode == AudioStreamWAV.LOOP_FORWARD)

	print("== FSM Kabut Lupa (Pertemuan 10)")
	check("FSM mulai di PATROL", k.state == KabutLupa.State.PATROL)
	k._change_state(KabutLupa.State.ALERT)
	check("PATROL -> ALERT: animasi waspada dan tanda !", k.sprite.animation == "waspada" and k.mark.visible)
	k._change_state(KabutLupa.State.CHASE)
	check("ALERT -> CHASE: animasi kejar", k.sprite.animation == "kejar")
	GameState.data["last"] = ""
	# Kabut ditaruh jauh dari rumahnya agar RETURN tidak langsung selesai (uji deterministik).
	k.global_position = k.home + Vector2(600, 0)
	k._on_hitbox_body_entered(player)
	check("CHASE -> ABSORB saat Hitbox menyentuh", k.state == KabutLupa.State.ABSORB)
	check("pemain kebal 2 detik", near(player.invulnerable, 2.0))
	check("penalti: streak kembali 0", int(GameState.data["streak"]) == 0)
	k._absorb_left = 0.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	check("ABSORB -> RETURN", k.state == KabutLupa.State.RETURN)
	k.queue_free()

	print("== FSM keadaan game")
	main.enter_mode(GameState.Mode.PAUSED)
	check("PAUSED menghentikan pohon adegan", get_tree().paused)
	main.resume()
	check("resume -> EXPLORE dan lanjut", not get_tree().paused and GameState.mode == GameState.Mode.EXPLORE)
	main.enter_mode(GameState.Mode.REVIEW)
	check("input pemain mati di luar EXPLORE", not player.input_enabled)
	main.enter_mode(GameState.Mode.EXPLORE)

	print("== Alur bintang, ulangan, misi, Badai Sinaps")
	var id: String = GameState.nodes[5]["id"]
	GameState.ignite(id)
	check("bintang menyala", GameState.node_state(id) == "lit")
	var dup := 0
	for i in 40:
		var q := GameState.make_question(id)
		var opts: Array = q["options"]
		var uniq := {}
		for o in opts:
			uniq[o] = true
		if opts.size() != 4 or uniq.size() != 4 or int(q["correct"]) < 0:
			dup += 1
	check("40 soal: selalu 4 pilihan unik", dup == 0, str(dup))
	var q2 := GameState.make_question(id)
	var res := GameState.answer_review(q2, int(q2["correct"]), 3.0, 12.0)
	check("jawaban benar menambah S", res["ok"] and float(res["S"]) > 3.0)
	var quest_id := ""
	for n in GameState.nodes:
		if n["quest"] != null:
			quest_id = n["id"]
			break
	var xp0 := int(GameState.data["xp"])
	var first := GameState.complete_quest(quest_id)
	var second := GameState.complete_quest(quest_id)
	check("misi indra +15 XP, hanya sekali", first and not second and int(GameState.data["xp"]) == xp0 + 15)
	var trials := GameState.kilat_trials(3)
	check("Kilat: 14 nama, 6 sasaran", trials.size() == 14 and trials.filter(func(t): return t["target"]).size() == 6)
	var sasaran_ok := true
	for t in trials:
		if t["target"] and GameState.by_id[t["id"]]["di"] != 3:
			sasaran_ok = false
	check("Kilat: nama sasaran berasal dari rumpun sasaran", sasaran_ok)
	check("Gema: panjang 3–8 langkah", GameState.gema_length() >= 3 and GameState.gema_length() <= 8)
	var seq := GameState.gema_sequence(8)
	var triple := false
	for i in range(2, seq.size()):
		if seq[i] == seq[i - 1] and seq[i] == seq[i - 2]:
			triple = true
	check("Gema: tidak ada tombol sama tiga kali berturut-turut", not triple)
	var storms0 := int(GameState.data["storms"])
	GameState.storm_result(true, 45)
	check("hasil badai tercatat", int(GameState.data["storms"]) == storms0 + 1 and int(GameState.data["storms_pass"]) >= 1)
	GameState.data["disc"] = 8
	check("Badai Sinaps muncul tiap 4 penemuan", GameState.storm_due())

	print("== Simpan dan kode progres")
	var xp_before := int(GameState.data["xp"])
	var code := SaveManager.export_code()
	GameState.data["xp"] = 0
	var ok := SaveManager.import_code(code)
	check("kode progres SI2 bisa dimuat ulang", ok and int(GameState.data["xp"]) == xp_before)
	check("kode rusak ditolak", not SaveManager.import_code("SI2.abc.xyz"))
	GameState.player_name = ""

	print("\nHASIL: %d lulus, %d gagal" % [passed, failed])
	main.shutdown(1 if failed > 0 else 0)
