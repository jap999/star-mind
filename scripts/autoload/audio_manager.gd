extends Node
## Audio Manager (Pertemuan 11): pengendali musik latar (BGM), efek suara (SFX),
## suara antarmuka (UI), pengatur volume per bus, dan getar.
## Optimasi (Pertemuan 13): SFX memakai pool berisi 8 pemutar, jadi jumlah suara
## bersamaan dibatasi dan tidak ada node baru yang dibuat saat bermain.

const SFX := {
	"ping": preload("res://assets/audio/sfx_ping.wav"),
	"menyala": preload("res://assets/audio/sfx_menyala.wav"),
	"benar": preload("res://assets/audio/sfx_benar.wav"),
	"salah": preload("res://assets/audio/sfx_salah.wav"),
	"naik_level": preload("res://assets/audio/sfx_naik_level.wav"),
	"benturan": preload("res://assets/audio/sfx_benturan.wav"),
	"serap": preload("res://assets/audio/sfx_serap.wav"),
	"tahan": preload("res://assets/audio/sfx_tahan.wav"),
	"waspada": preload("res://assets/audio/sfx_waspada.wav"),
	"pad_gema": preload("res://assets/audio/sfx_pad_gema.wav"),
	"tik": preload("res://assets/audio/sfx_tik.wav"),
	"napas_tarik": preload("res://assets/audio/napas_tarik.wav"),
	"napas_hembus": preload("res://assets/audio/napas_hembus.wav"),
}
const UI_SOUNDS := {
	"klik": preload("res://assets/audio/ui_klik.wav"),
	"buka": preload("res://assets/audio/ui_buka.wav"),
}
const BGM := [
	preload("res://assets/audio/bgm_akor_0.wav"), preload("res://assets/audio/bgm_akor_1.wav"),
	preload("res://assets/audio/bgm_akor_2.wav"), preload("res://assets/audio/bgm_akor_3.wav"),
	preload("res://assets/audio/bgm_akor_4.wav"), preload("res://assets/audio/bgm_akor_5.wav"),
]
const PENT := [0, 2, 4, 7, 9]
const POOL_SIZE := 8

var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _ui: AudioStreamPlayer
var _bgm: Array[AudioStreamPlayer] = []
var _bgm_active := 0
var _chord := -1


func _ready() -> void:
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_pool.append(p)
	_ui = AudioStreamPlayer.new()
	_ui.bus = &"UI"
	_ui.process_mode = Node.PROCESS_MODE_ALWAYS   # tetap berbunyi di menu pause
	add_child(_ui)
	for i in 2:
		var b := AudioStreamPlayer.new()
		b.bus = &"Musik"
		b.volume_db = -40.0
		add_child(b)
		_bgm.append(b)
	apply_settings()
	GameState.setting_changed.connect(func(_k, _v): apply_settings())
	set_chord(0)


func apply_settings() -> void:
	var s: Dictionary = GameState.settings
	_set_bus("Master", 1.0 if s["suara"] else 0.0)
	_set_bus("Musik", float(s["musik"]))
	_set_bus("SFX", float(s["sfx"]))
	_set_bus("UI", float(s["ui"]))


func _set_bus(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_mute(idx, linear <= 0.001)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.001)))


## Memutar efek suara lewat pool. Bila semua pemutar sibuk, pemutar tertua dipakai ulang.
func play(key: String, pitch := 1.0, volume_db := 0.0) -> void:
	var p: AudioStreamPlayer = null
	for q in _pool:
		if not q.playing:
			p = q
			break
	if p == null:
		p = _pool[_next]
		_next = (_next + 1) % POOL_SIZE
	p.stream = SFX[key]
	p.pitch_scale = pitch
	p.volume_db = volume_db
	p.play()


func ui(key := "klik") -> void:
	_ui.stream = UI_SOUNDS[key]
	_ui.play()


## Menghentikan semua suara (dipanggil sebelum keluar dan saat kembali ke layar mulai).
func stop_all() -> void:
	for q in _pool:
		q.stop()
	_ui.stop()
	for b in _bgm:
		b.stop()
	_chord = -1


func active_voices() -> int:
	var n := 0
	for q in _pool:
		if q.playing:
			n += 1
	return n


## Musik latar berganti akor sesuai rumpun; dua pemutar saling memudar (crossfade).
func set_chord(region: int) -> void:
	var idx := posmod(region, BGM.size())
	if idx == _chord:
		return
	_chord = idx
	var old := _bgm[_bgm_active]
	_bgm_active = 1 - _bgm_active
	var cur := _bgm[_bgm_active]
	cur.stream = BGM[idx]
	cur.volume_db = -40.0
	cur.play()
	var tw := create_tween()
	tw.tween_property(cur, "volume_db", 0.0, 2.0)
	tw.parallel().tween_property(old, "volume_db", -40.0, 2.0)
	tw.tween_callback(old.stop)


static func semitone(n: float) -> float:
	return pow(2.0, n / 12.0)


# ---------------- pemicu suara (audio trigger) ----------------
func ping(k: int) -> void:
	play("ping", semitone(PENT[k % 5] + 12 * (floori(k / 5.0) % 2)), -8.0)

func bell() -> void:
	play("menyala")

func correct() -> void:
	play("benar")

func wrong() -> void:
	play("salah")

func level_up() -> void:
	play("naik_level")

func thud() -> void:
	play("benturan", randf_range(0.9, 1.1))

func absorb() -> void:
	play("serap")

func alert() -> void:
	play("waspada", 1.0, -4.0)

func hold(progress: float) -> void:
	if randf() < 0.25:
		play("tahan", semitone(progress * 24.0), -6.0)

func pad(i: int) -> void:
	play("pad_gema", semitone([0, 4, 7, 9][i]))

func tick() -> void:
	play("tik", 1.0, -6.0)

func breath(inhale: bool) -> void:
	play("napas_tarik" if inhale else "napas_hembus")


## Getar: ponsel (vibrate_handheld) dan gamepad (start_joy_vibration). Bisa dimatikan.
func buzz(ms: int, strength := 0.5) -> void:
	if not GameState.settings["getar"]:
		return
	Input.vibrate_handheld(ms)
	for id in Input.get_connected_joypads():
		Input.start_joy_vibration(id, strength * 0.6, strength, ms / 1000.0)
