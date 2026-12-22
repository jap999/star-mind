class_name SpriteFactory
extends RefCounted
## Membuat aset visual secara prosedural (tanpa berkas gambar):
## tekstur cahaya, SpriteFrames Percikan, dan SpriteFrames Kabut Lupa.

static var _cache := {}


static func glow_texture(size: int = 128) -> Texture2D:
	var key := "glow%d" % size
	if _cache.has(key):
		return _cache[key]
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.12, 0.4, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = size
	t.height = size
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	_cache[key] = t
	return t


static func soft_texture(size: int = 256) -> Texture2D:
	var key := "soft%d" % size
	if _cache.has(key):
		return _cache[key]
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.15), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = size
	t.height = size
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	_cache[key] = t
	return t


# Percikan: inti terang kuning-emas dengan halo. stretch > 1 = memanjang (terbang).
static func _spark_image(size: int, stretch: float, pulse: float, ring: float) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := size * 0.5
	for y in size:
		for x in size:
			var dx := (x + 0.5 - c) / (c * 0.95)
			var dy := (y + 0.5 - c) / (c * 0.95)
			var ex := dx / stretch
			var d := sqrt(ex * ex + dy * dy)
			var dr := sqrt(dx * dx + dy * dy)
			var core := clampf(1.0 - d / (0.22 * pulse), 0.0, 1.0)
			var halo := pow(clampf(1.0 - d, 0.0, 1.0), 2.4) * 0.85
			var rg := 0.0
			if ring > 0.0:
				rg = exp(-pow((dr - ring) / 0.07, 2.0)) * 0.9
			var a := clampf(core + halo + rg, 0.0, 1.0)
			var col := Color(1.0, 0.86 + 0.14 * core, 0.45 + 0.55 * core, a)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func percikan_frames() -> SpriteFrames:
	if _cache.has("percikan"):
		return _cache["percikan"]
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	sf.add_animation("diam")
	sf.set_animation_speed("diam", 8.0)
	sf.set_animation_loop("diam", true)
	for i in 6:
		sf.add_frame("diam", _spark_image(64, 1.0, 1.0 + 0.18 * sin(i / 6.0 * TAU), 0.0))
	sf.add_animation("terbang")
	sf.set_animation_speed("terbang", 12.0)
	sf.set_animation_loop("terbang", true)
	for i in 6:
		sf.add_frame("terbang", _spark_image(64, 1.55 + 0.12 * sin(i / 6.0 * TAU), 0.9 + 0.1 * cos(i / 3.0 * TAU), 0.0))
	sf.add_animation("menyalakan")
	sf.set_animation_speed("menyalakan", 9.0)
	sf.set_animation_loop("menyalakan", false)
	for i in 10:
		var p := (i + 1) / 10.0
		sf.add_frame("menyalakan", _spark_image(64, 1.0, 1.0 + 0.5 * p, 0.25 + 0.6 * p))
	_cache["percikan"] = sf
	return sf


# Kabut Lupa: gumpalan berderau ungu keabu-abuan.
static func _fog_image(size: int, noise: FastNoiseLite, z: float, stretch: float, swirl: float) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := size * 0.5
	for y in size:
		for x in size:
			var dx := (x + 0.5 - c) / c
			var dy := (y + 0.5 - c) / c
			var ex := dx / stretch
			var d := sqrt(ex * ex + dy * dy)
			var ang := atan2(dy, dx) + swirl * (1.0 - d)
			var sx := cos(ang) * d * 40.0
			var sy := sin(ang) * d * 40.0
			var nz := noise.get_noise_3d(sx, sy, z) * 0.5 + 0.5
			var body := clampf((1.0 - d) * 1.7 + nz * 0.8 - 0.75, 0.0, 1.0)
			var eye := 0.0
			var ex2 := dx - 0.18 * stretch
			for e in [-0.17, 0.17]:
				var ed := sqrt(pow(ex2 / 0.07, 2.0) + pow((dy - e) / 0.07, 2.0))
				eye = maxf(eye, clampf(1.0 - ed, 0.0, 1.0))
			var col := Color(0.55 + 0.25 * nz, 0.5 + 0.15 * nz, 0.72 + 0.2 * nz, body * 0.9)
			if eye > 0.0 and body > 0.3:
				col = col.lerp(Color(1.0, 0.35, 0.45, 1.0), eye)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func kabut_frames() -> SpriteFrames:
	if _cache.has("kabut"):
		return _cache["kabut"]
	var noise := FastNoiseLite.new()
	noise.seed = 1963
	noise.frequency = 0.05
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	var specs := {"patroli": [8.0, true, 1.0, 0.0], "kejar": [14.0, true, 1.45, 0.0], "serap": [12.0, false, 1.0, 1.0]}
	for anim in specs:
		var sp: Array = specs[anim]
		sf.add_animation(anim)
		sf.set_animation_speed(anim, sp[0])
		sf.set_animation_loop(anim, sp[1])
		for i in 8:
			var swirl: float = sp[3] * (i / 8.0) * 6.0
			sf.add_frame(anim, _fog_image(96, noise, i * 9.0, sp[2], swirl))
	_cache["kabut"] = sf
	return sf
