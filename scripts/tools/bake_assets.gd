extends SceneTree
## Alat pembuat aset (dijalankan sekali, bukan bagian dari game):
##   godot --headless --path . --script res://scripts/tools/bake_assets.gd
## Menulis sprite sheet PNG, efek suara dan musik WAV, AnimationLibrary bintang,
## Theme antarmuka, dan susunan audio bus. Game cukup memuat berkas hasilnya.

const RATE := 22050
const BASE := 130.81


func _init() -> void:
	if "--hanya-ikon" in OS.get_cmdline_user_args():
		_bake_icons()
		quit()
		return
	_bake_icons()
	_bake_sprites()
	_bake_audio()
	_bake_animations()
	ResourceSaver.save(ThemeBuilder.build(), "res://assets/ui/theme.tres")
	_bake_bus_layout()
	print("BAKE SELESAI")
	quit()


# ---------------- ikon status (Atlas) ----------------
## Ikon 32x32 putih; warnanya diberikan antarmuka. Dipakai sebagai gambar agar tampil sama
## di semua platform (simbol Unicode seperti ○ ● ★ tidak ada di font bawaan pada build Web).
func _bake_icons() -> void:
	var star := PackedVector2Array()
	for i in 10:
		var r := 15.0 if i % 2 == 0 else 6.5
		var a := -PI / 2.0 + i * PI / 5.0
		star.append(Vector2(16, 16.5) + Vector2(cos(a), sin(a)) * r)
	for kind in ["baru", "menyala", "redup", "emas"]:
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var cover := 0.0
				for sy in 2:
					for sx in 2:
						var p := Vector2(x + 0.25 + 0.5 * sx, y + 0.25 + 0.5 * sy)
						var d := p.distance_to(Vector2(16, 16))
						var inside := false
						match kind:
							"baru":
								inside = d <= 12.0 and d >= 8.5
							"menyala":
								inside = d <= 12.0
							"redup":
								inside = (d <= 12.0 and d >= 8.5) or (d <= 12.0 and p.x <= 16.0)
							"emas":
								inside = Geometry2D.is_point_in_polygon(p, star)
						if inside:
							cover += 0.25
				img.set_pixel(x, y, Color(1, 1, 1, cover))
		img.save_png("res://assets/ui/ikon_%s.png" % kind)
		print("  res://assets/ui/ikon_%s.png" % kind)


# ---------------- sprite ----------------
func _strip(frames: Array, size: int, path: String) -> void:
	var img := Image.create(size * frames.size(), size, false, Image.FORMAT_RGBA8)
	for i in frames.size():
		var f: Image = frames[i].get_image()
		img.blit_rect(f, Rect2i(0, 0, size, size), Vector2i(i * size, 0))
	img.save_png(path)
	print("  ", path)


func _bake_sprites() -> void:
	var diam: Array = []
	var terbang: Array = []
	var nyala: Array = []
	for i in 6:
		diam.append(SpriteFactory._spark_image(64, 1.0, 1.0 + 0.18 * sin(i / 6.0 * TAU), 0.0))
		terbang.append(SpriteFactory._spark_image(64, 1.55 + 0.12 * sin(i / 6.0 * TAU), 0.9 + 0.1 * cos(i / 3.0 * TAU), 0.0))
	for i in 10:
		var p := (i + 1) / 10.0
		nyala.append(SpriteFactory._spark_image(64, 1.0, 1.0 + 0.5 * p, 0.25 + 0.6 * p))
	_strip(diam, 64, "res://assets/sprites/percikan_diam.png")
	_strip(terbang, 64, "res://assets/sprites/percikan_terbang.png")
	_strip(nyala, 64, "res://assets/sprites/percikan_menyalakan.png")
	var noise := FastNoiseLite.new()
	noise.seed = 1963
	noise.frequency = 0.05
	var specs := {"patroli": [1.0, 0.0], "waspada": [1.1, 0.0], "kejar": [1.45, 0.0], "serap": [1.0, 1.0]}
	for anim in specs:
		var fr: Array = []
		for i in 8:
			var swirl: float = specs[anim][1] * (i / 8.0) * 6.0
			var z := i * 9.0 + (40.0 if anim == "waspada" else 0.0)
			fr.append(SpriteFactory._fog_image(96, noise, z, specs[anim][0], swirl))
		_strip(fr, 96, "res://assets/sprites/kabut_%s.png" % anim)
	_gradient_png(128, [0.0, 0.12, 0.4, 1.0], [1.0, 0.8, 0.2, 0.0], "res://assets/sprites/glow.png")
	_gradient_png(32, [0.0, 0.12, 0.4, 1.0], [1.0, 0.8, 0.2, 0.0], "res://assets/sprites/glow_small.png")
	_gradient_png(256, [0.0, 0.5, 1.0], [0.5, 0.15, 0.0], "res://assets/sprites/soft.png")


func _gradient_png(size: int, offs: Array, alphas: Array, path: String) -> void:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := size * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5 - c, y + 0.5 - c).length() / c
			var a := 0.0
			for k in offs.size() - 1:
				if d >= offs[k] and d <= offs[k + 1]:
					a = lerpf(alphas[k], alphas[k + 1], (d - offs[k]) / (offs[k + 1] - offs[k]))
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.save_png(path)
	print("  ", path)


# ---------------- audio ----------------
static func semi(n: float) -> float:
	return BASE * pow(2.0, n / 12.0)


## voices: [frekuensi, mulai (s), durasi (s), amplitudo, geser nada]
func _render(voices: Array, length: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for v in voices:
		var f0: float = v[0]
		var start := int(float(v[1]) * RATE)
		var dur: float = v[2]
		var amp: float = v[3]
		var slide: float = v[4] if v.size() > 4 else 0.0
		var ph := 0.0
		for i in range(start, mini(n, start + int(dur * 1.6 * RATE))):
			var t := float(i - start) / RATE
			var f := f0 * (1.0 + slide * minf(t / dur, 1.0))
			ph += f / RATE
			var env := minf(t / 0.008, 1.0) * exp(-4.0 * t / dur)
			buf[i] += (sin(TAU * ph) + 0.25 * sin(2.0 * TAU * ph)) * amp * env
	return buf


func _save_wav(buf: PackedFloat32Array, path: String, loop := false) -> void:
	var peak := 0.0
	for s in buf:
		peak = maxf(peak, absf(s))
	var gain := 0.9 / peak if peak > 0.9 else 1.0
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i] * gain, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = buf.size()
	w.save_to_wav(path)
	print("  ", path)


## Pad latar yang bisa diulang mulus: semua frekuensi dibulatkan ke kelipatan 1/L Hz.
func _pad_loop(notes: Array, length: float, amp: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for k in notes.size():
		var f := roundf(float(notes[k]) * length) / length
		for i in n:
			var t := float(i) / RATE
			var swell := 0.6 + 0.4 * sin(TAU * t / length + k * 1.3)
			buf[i] += (sin(TAU * f * t) + 0.18 * sin(TAU * 2.0 * f * t)) * amp * swell
	return buf


func _bake_audio() -> void:
	var A := "res://assets/audio/"
	_save_wav(_render([[semi(24), 0.0, 0.35, 0.5]], 0.6), A + "sfx_ping.wav")
	_save_wav(_render([[semi(24), 0.0, 1.2, 0.3], [semi(28), 0.07, 1.2, 0.3], [semi(31), 0.14, 1.2, 0.3], [semi(36), 0.21, 1.2, 0.3]], 2.4), A + "sfx_menyala.wav")
	_save_wav(_render([[semi(28), 0.0, 0.25, 0.45], [semi(31), 0.09, 0.45, 0.45]], 0.9), A + "sfx_benar.wav")
	_save_wav(_render([[semi(7), 0.0, 0.45, 0.55, -0.3]], 0.8), A + "sfx_salah.wav")
	var lv: Array = []
	for i in 6:
		lv.append([semi(19 + [0, 4, 7, 12, 16, 19][i]), i * 0.08, 0.9, 0.28])
	_save_wav(_render(lv, 2.2), A + "sfx_naik_level.wav")
	_save_wav(_render([[55.0, 0.0, 0.18, 0.9, -0.5]], 0.35), A + "sfx_benturan.wav")
	_save_wav(_render([[semi(10), 0.0, 1.0, 0.5, -0.6], [semi(3), 0.1, 1.1, 0.35, -0.6]], 1.9), A + "sfx_serap.wav")
	_save_wav(_render([[semi(12), 0.0, 0.12, 0.35]], 0.2), A + "sfx_tahan.wav")
	_save_wav(_render([[semi(16), 0.0, 0.18, 0.5], [semi(12), 0.16, 0.3, 0.5]], 0.6), A + "sfx_waspada.wav")
	_save_wav(_render([[semi(24), 0.0, 0.5, 0.55]], 0.8), A + "sfx_pad_gema.wav")
	_save_wav(_render([[semi(48), 0.0, 0.03, 0.4]], 0.08), A + "sfx_tik.wav")
	_save_wav(_render([[semi(43), 0.0, 0.04, 0.35]], 0.09), A + "ui_klik.wav")
	_save_wav(_render([[semi(31), 0.0, 0.2, 0.25], [semi(36), 0.06, 0.25, 0.25]], 0.5), A + "ui_buka.wav")
	# napas: bunyi naik saat tarik, turun saat hembus (5,5 detik)
	var inh := PackedFloat32Array()
	inh.resize(int(5.5 * RATE))
	var exh := inh.duplicate()
	for i in inh.size():
		var t := float(i) / RATE
		var env := sin(PI * t / 5.5) * 0.25
		inh[i] = sin(TAU * (semi(12) * t + 8.0 * t * t / 5.5)) * env
		exh[i] = sin(TAU * (semi(19) * t - 8.0 * t * t / 5.5)) * env
	_save_wav(inh, A + "napas_tarik.wav")
	_save_wav(exh, A + "napas_hembus.wav")
	# dengung Kabut Lupa (loop 2 detik), dipakai AudioStreamPlayer2D
	var hum := PackedFloat32Array()
	hum.resize(2 * RATE)
	for i in hum.size():
		var t := float(i) / RATE
		hum[i] = (sin(TAU * 55.0 * t) * 0.5 + sin(TAU * 110.5 * t) * 0.15) * (0.7 + 0.3 * sin(TAU * 3.0 * t))
	_save_wav(hum, A + "kabut_dengung.wav", true)
	# musik latar: satu loop akor per kelompok rumpun
	var chords := [[0, 12, 16, 19], [-3, 9, 12, 16], [5, 12, 16, 21], [2, 14, 17, 21], [7, 14, 19, 24], [4, 16, 19, 23]]
	for c in chords.size():
		var notes: Array = (chords[c] as Array).map(func(s): return semi(s))
		_save_wav(_pad_loop(notes, 8.0, 0.12), A + "bgm_akor_%d.wav" % c, true)


# ---------------- animasi bintang ----------------
func _track(a: Animation, path: String, keys: Array) -> void:
	var t := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(t, path)
	for k in keys:
		a.track_insert_key(t, k[0], k[1])


func _bake_animations() -> void:
	var lib := AnimationLibrary.new()
	var specs := {
		"baru": [2.0, true, [[0.0, Vector2(0.5, 0.5)], [1.0, Vector2(0.56, 0.56)], [2.0, Vector2(0.5, 0.5)]],
			[[0.0, Color(1, 1, 1, 1)], [2.0, Color(1, 1, 1, 1)]]],
		"terang": [3.0, true, [[0.0, Vector2(1.0, 1.0)], [1.5, Vector2(1.08, 1.08)], [3.0, Vector2(1.0, 1.0)]],
			[[0.0, Color(1, 1, 1, 1)], [3.0, Color(1, 1, 1, 1)]]],
		"redup": [2.4, true, [[0.0, Vector2(0.78, 0.78)], [1.2, Vector2(0.9, 0.9)], [2.4, Vector2(0.78, 0.78)]],
			[[0.0, Color(1, 1, 1, 0.35)], [1.2, Color(1, 1, 1, 0.7)], [2.4, Color(1, 1, 1, 0.35)]]],
		"emas": [1.6, true, [[0.0, Vector2(1.2, 1.2)], [0.8, Vector2(1.4, 1.4)], [1.6, Vector2(1.2, 1.2)]],
			[[0.0, Color(1.2, 1.1, 0.9, 1)], [0.8, Color(1.6, 1.4, 1.0, 1)], [1.6, Color(1.2, 1.1, 0.9, 1)]]],
		"menyala": [0.6, false, [[0.0, Vector2(0.5, 0.5)], [0.18, Vector2(2.4, 2.4)], [0.6, Vector2(1.0, 1.0)]],
			[[0.0, Color(3, 3, 3, 1)], [0.6, Color(1, 1, 1, 1)]]],
	}
	for anim_name in specs:
		var sp: Array = specs[anim_name]
		var a := Animation.new()
		a.length = sp[0]
		a.loop_mode = Animation.LOOP_LINEAR if sp[1] else Animation.LOOP_NONE
		_track(a, "Glow:scale", sp[2])
		_track(a, "Glow:self_modulate", sp[3])
		lib.add_animation(anim_name, a)
	ResourceSaver.save(lib, "res://assets/anim/star_animations.tres")
	print("  res://assets/anim/star_animations.tres")


# ---------------- audio bus ----------------
func _bake_bus_layout() -> void:
	for bus_name in ["Musik", "SFX", "UI"]:
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, "Master")
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Musik"), -6.0)
	ResourceSaver.save(AudioServer.generate_bus_layout(), "res://default_bus_layout.tres")
	print("  res://default_bus_layout.tres")
