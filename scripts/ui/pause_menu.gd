class_name PauseMenu
extends PanelContainer
## Menu jeda (Esc/P): statistik skor (Pertemuan 12), pengaturan audio dan aksesibilitas,
## serta kode progres. Saat jeda, pohon adegan dihentikan sehingga fisika, musuh,
## dan efek suara ikut berhenti; hanya suara antarmuka yang tetap aktif.

signal resume
signal quit_to_menu
signal profile_loaded

var _stats: Label
var _tabs: Array[Control] = []
var _code_out: LineEdit
var _code_in: LineEdit
var _code_msg: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# keep_offsets = true: panel tetap di tengah walau dibuat setelah masuk pohon adegan.
	set_anchors_preset(Control.PRESET_CENTER, true)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(640, 0)
	visible = false
	var v := UIKit.vbox(12)
	add_child(v)
	v.add_child(UIKit.label("Jeda", 30, UIKit.GOLD))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	var pages := UIKit.vbox(10)
	v.add_child(pages)
	_tabs = [_build_stats(), _build_settings(), _build_code()]
	for i in _tabs.size():
		pages.add_child(_tabs[i])
		tabs.add_child(UIKit.button(["Statistik", "Pengaturan", "Kode progres"][i], _show_tab.bind(i)))
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	v.add_child(bottom)
	bottom.add_child(UIKit.button("Lanjut bermain (Esc)", func(): resume.emit()))
	bottom.add_child(UIKit.button("Kembali ke layar mulai", func(): quit_to_menu.emit()))
	_show_tab(0)


func _show_tab(i: int) -> void:
	for j in _tabs.size():
		_tabs[j].visible = j == i


func _build_stats() -> Control:
	_stats = UIKit.label("", 17)
	return _stats


func open() -> void:
	visible = true
	_show_tab(0)
	_refresh_stats()
	_code_out.text = ""
	_code_msg.text = ""
	AudioManager.ui("buka")


func _refresh_stats() -> void:
	var d: Dictionary = GameState.data
	var c := GameState.counts()
	var lv := GameState.level_of(int(d["xp"]))
	_stats.text = "Pemain: %s\nSkor (XP): %d  ·  Level %d, %s\nBintang menyala: %d / %d  ·  emas: %d  ·  perlu diulang: %d\nUlangan dijawab: %d  ·  ketepatan: %d%%  (target ±85%%)\nStreak saat ini: ×%d  ·  streak terbaik: ×%d\nBadai Sinaps: %d dimainkan, %d lolos\nMisi indra selesai: %d  ·  napas tenang: %d kali\nDiserap Kabut Lupa: %d kali" % [
		GameState.player_name, int(d["xp"]), lv, GameState.title_of(lv), c["found"], GameState.nodes.size(), c["gold"], c["due"],
		int(d["answers"]), roundi(GameState.accuracy() * 100.0), int(d["streak"]), int(d["best"]),
		int(d["storms"]), int(d["storms_pass"]), d["quests"].size(), int(d["breaths"]), int(d.get("absorbed", 0))]


func _build_settings() -> Control:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 20)
	g.add_theme_constant_override("v_separation", 10)
	for spec in [["Volume musik", "musik"], ["Volume efek suara", "sfx"], ["Volume antarmuka", "ui"]]:
		g.add_child(UIKit.label(spec[0], 17))
		var s := HSlider.new()
		s.min_value = 0.0
		s.max_value = 1.0
		s.step = 0.05
		s.custom_minimum_size = Vector2(260, 24)
		s.value = float(GameState.settings[spec[1]])
		s.value_changed.connect(func(val): GameState.set_setting(spec[1], val))
		g.add_child(s)
	for spec in [["Suara", "suara"], ["Getar (ponsel dan gamepad)", "getar"], ["Gerak dikurangi", "gerak_dikurangi"], ["Tampilkan FPS (F3)", "fps"]]:
		g.add_child(UIKit.label(spec[0], 17))
		var cb := CheckButton.new()
		cb.button_pressed = bool(GameState.settings[spec[1]])
		cb.toggled.connect(func(on): GameState.set_setting(spec[1], on))
		g.add_child(cb)
	return g


func _build_code() -> Control:
	var v := UIKit.vbox(8)
	v.add_child(UIKit.label("Kode progres memindahkan progresmu ke perangkat lain tanpa server.", 15, UIKit.MUTED, true))
	var row := HBoxContainer.new()
	v.add_child(row)
	_code_out = LineEdit.new()
	_code_out.editable = false
	_code_out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_code_out)
	row.add_child(UIKit.button("Buat dan salin", _make_code))
	var row2 := HBoxContainer.new()
	v.add_child(row2)
	_code_in = LineEdit.new()
	_code_in.placeholder_text = "Tempel kode SI2. di sini"
	_code_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(_code_in)
	row2.add_child(UIKit.button("Muat", _load_code))
	_code_msg = UIKit.label("", 15, UIKit.GOLD)
	v.add_child(_code_msg)
	return v


func _make_code() -> void:
	_code_out.text = SaveManager.export_code()
	DisplayServer.clipboard_set(_code_out.text)
	_code_msg.text = "Kode disalin ke papan klip (%d karakter)." % _code_out.text.length()


func _load_code() -> void:
	if SaveManager.import_code(_code_in.text):
		_code_msg.text = "Progres %s dimuat." % GameState.player_name
		_refresh_stats()
		profile_loaded.emit()
	else:
		_code_msg.text = "Kode tidak valid."


## Esc ditangkap di _input agar tetap berfungsi saat kotak kode progres sedang fokus.
func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("cancel"):
		resume.emit()
		get_viewport().set_input_as_handled()


## Tombol P (jeda) lewat _unhandled_input, supaya huruf P tetap bisa diketik di kotak kode.
func handle_input(event: InputEvent) -> bool:
	if visible and event.is_action_pressed("pause"):
		resume.emit()
		return true
	return false
