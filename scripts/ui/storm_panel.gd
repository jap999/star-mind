class_name StormPanel
extends PanelContainer
## Badai Sinaps: mini-game Gema (memori kerja) dan Kilat (kendali diri, go/no-go).
## Muncul setiap 4 penemuan. Hasilnya menambah skor dan memperbarui keterampilan.

signal closed

var kind := "gema"
var _token := 0
var _box: VBoxContainer
var _title: Label
var _body: Label
var _content: VBoxContainer
var _buttons: HBoxContainer
# Gema
var _pads: Array[Button] = []
var _seq: Array = []
var _idx := 0
var _input := false
var _over := false
var _status: Label
# Kilat
var _trials: Array = []
var _trial := -1
var _responded := false
var _hits := 0
var _cr := 0
var _fa := 0
var _miss := 0
var _word: Label
var _dots: Array[ColorRect] = []
var _target_di := 0


func _ready() -> void:
	# keep_offsets = true: panel tetap di tengah walau dibuat setelah masuk pohon adegan.
	set_anchors_preset(Control.PRESET_CENTER, true)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(600, 0)
	visible = false
	_box = UIKit.vbox(12)
	add_child(_box)
	_title = UIKit.label("", 28, UIKit.GOLD)
	_box.add_child(_title)
	_body = UIKit.label("", 17, UIKit.MUTED, true)
	_box.add_child(_body)
	_content = UIKit.vbox(12)
	_box.add_child(_content)
	_buttons = HBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 10)
	_box.add_child(_buttons)


func _clear() -> void:
	for c in _content.get_children():
		c.queue_free()
	for c in _buttons.get_children():
		c.queue_free()
	_pads.clear()
	_dots.clear()


func open_intro(storm_kind: String) -> void:
	kind = storm_kind
	_token += 1
	_clear()
	visible = true
	AudioManager.ui("buka")
	if kind == "gema":
		_title.text = "Badai Sinaps · Gema"
		_body.text = "Perhatikan urutan cahaya dan nada, lalu ulangi persis. Panjang urutan menyesuaikan kemampuanmu.\nIni melatih memori kerja: kemampuan menahan dan mengolah informasi dalam pikiran."
	else:
		_title.text = "Badai Sinaps · Kilat"
		_body.text = "Nama-nama ilmu muncul cepat. Tekan Spasi hanya jika ilmu itu termasuk rumpun sasaran; diam saja jika tidak.\nIni melatih kendali diri (inhibisi) dan perhatian, sekaligus mengulang pengetahuan rumpun ilmu."
	var go := UIKit.button("Mulai (Enter)", _start)
	_buttons.add_child(go)
	_buttons.add_child(UIKit.button("Nanti saja", _close))
	go.grab_focus()


func _start() -> void:
	_clear()
	if kind == "gema":
		_start_gema()
	else:
		_start_kilat()


func _close() -> void:
	_token += 1
	visible = false
	closed.emit()


func _wait(t: float) -> bool:
	var tok := _token
	await get_tree().create_timer(t).timeout
	return tok == _token and visible


# ---------------- Gema ----------------
func _start_gema() -> void:
	var length := GameState.gema_length()
	_seq = GameState.gema_sequence(length)
	_idx = 0
	_input = false
	_over = false
	_title.text = "Gema · %d langkah" % length
	_body.text = "Perhatikan..."
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	_content.add_child(row)
	var base := GameState.rng.randi() % GameState.domains.size()
	for i in 4:
		var b := Button.new()
		b.text = str(i + 1)
		b.custom_minimum_size = Vector2(110, 110)
		b.add_theme_font_size_override("font_size", 30)
		var hue: float = GameState.domains[(base + [0, 4, 8, 11][i]) % GameState.domains.size()]["hue"]
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color.from_hsv(hue, 0.6, 0.45)
		sb.set_corner_radius_all(16)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("disabled", sb)
		var lit: StyleBoxFlat = sb.duplicate()
		lit.bg_color = Color.from_hsv(hue, 0.35, 1.0)
		b.add_theme_stylebox_override("hover", lit)
		b.add_theme_stylebox_override("pressed", lit)
		b.set_meta("lit", lit)
		b.set_meta("normal", sb)
		b.disabled = true
		b.pressed.connect(_gema_press.bind(i))
		row.add_child(b)
		_pads.append(b)
	_status = UIKit.label("", 18, UIKit.INK)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(_status)
	var gap := 0.7 - float(GameState.data["skill"]) * 0.28
	if not await _wait(0.7):
		return
	for v in _seq:
		_light(v, gap * 0.6)
		if not await _wait(gap):
			return
	_input = true
	for b in _pads:
		b.disabled = false
	_body.text = "Giliranmu: ulangi urutannya (klik atau tombol 1–4)"


func _light(i: int, t: float) -> void:
	var b := _pads[i]
	b.add_theme_stylebox_override("disabled", b.get_meta("lit"))
	b.add_theme_stylebox_override("normal", b.get_meta("lit"))
	AudioManager.pad(i)
	AudioManager.buzz(12, 0.2)
	var tok := _token
	await get_tree().create_timer(t).timeout
	if tok == _token and is_instance_valid(b):
		b.add_theme_stylebox_override("disabled", b.get_meta("normal"))
		b.add_theme_stylebox_override("normal", b.get_meta("normal"))


func _gema_press(i: int) -> void:
	if not _input or _over:
		return
	_light(i, 0.2)
	if i != _seq[_idx]:
		_over = true
		var order := ", ".join(_seq.map(func(x): return str(x + 1)))
		if await _wait(0.5):
			_result(false, "Gema", "Kamu mengingat %d dari %d langkah. Urutannya: %s." % [_idx, _seq.size(), order], 5)
		return
	_idx += 1
	_status.text = "%d / %d" % [_idx, _seq.size()]
	if _idx == _seq.size():
		_over = true
		if await _wait(0.45):
			_result(true, "Gema", "Seluruh %d langkah kamu ulangi dengan tepat." % _seq.size(), 30 + 5 * _seq.size())


# ---------------- Kilat ----------------
func _start_kilat() -> void:
	var last: String = GameState.data["last"]
	_target_di = GameState.by_id[last]["di"] if GameState.by_id.has(last) else GameState.rng.randi() % GameState.domains.size()
	var dom: Dictionary = GameState.domains[_target_di]
	_trials = GameState.kilat_trials(_target_di)
	_trial = -1
	_hits = 0
	_cr = 0
	_fa = 0
	_miss = 0
	_title.text = "Kilat · sasaran: %s" % dom["name"]
	_title.add_theme_color_override("font_color", UIKit.hue_color(dom["hue"]))
	_body.text = "Tekan Spasi (atau tombol di bawah) hanya untuk cabang ilmu dari rumpun sasaran."
	_word = UIKit.label("Siap...", 34, UIKit.INK)
	_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_word.custom_minimum_size = Vector2(0, 90)
	_word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_content.add_child(_word)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	_content.add_child(row)
	for i in _trials.size():
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(14, 14)
		d.color = Color(1, 1, 1, 0.15)
		row.add_child(d)
		_dots.append(d)
	_buttons.add_child(UIKit.button("Termasuk! (Spasi)", _kilat_press))
	if not await _wait(1.2):
		return
	var dur := GameState.kilat_duration()
	for i in _trials.size():
		_trial = i
		_responded = false
		_word.text = GameState.by_id[_trials[i]["id"]]["name"]
		_word.add_theme_color_override("font_color", UIKit.INK)
		AudioManager.tick()
		if not await _wait(dur):
			return
		if not _responded:
			if _trials[i]["target"]:
				_miss += 1
				_dots[i].color = Color(1.0, 0.45, 0.5)
			else:
				_cr += 1
				_dots[i].color = Color(0.5, 1.0, 0.7)
		if not await _wait(0.26):
			return
	_trial = _trials.size()
	var acc := float(_hits + _cr) / _trials.size()
	var passed := acc >= 0.75
	var xp := 40 + roundi(float(GameState.data["skill"]) * 20.0) if passed else 5
	_result(passed, "Kilat", "Akurasi %d%%: %d tepat ditekan, %d tepat dibiarkan, %d tertekan padahal bukan, %d terlewat." % [
		roundi(acc * 100.0), _hits, _cr, _fa, _miss], xp)


func _kilat_press() -> void:
	if _trial < 0 or _trial >= _trials.size() or _responded:
		return
	_responded = true
	if _trials[_trial]["target"]:
		_hits += 1
		_dots[_trial].color = Color(0.5, 1.0, 0.7)
		_word.add_theme_color_override("font_color", Color(0.6, 1.0, 0.75))
		AudioManager.correct()
		AudioManager.buzz(12, 0.2)
	else:
		_fa += 1
		_dots[_trial].color = Color(1.0, 0.45, 0.5)
		_word.add_theme_color_override("font_color", Color(1.0, 0.6, 0.6))
		AudioManager.wrong()
		AudioManager.buzz(45, 0.4)


# ---------------- hasil ----------------
func _result(passed: bool, title: String, detail: String, xp: int) -> void:
	_clear()
	_title.remove_theme_color_override("font_color")
	_title.text = ("Lolos! " if passed else "Hampir! ") + title
	_body.text = detail + "\n" + ("Badai berikutnya akan sedikit lebih menantang." if passed else "Badai berikutnya disesuaikan supaya tetap menantang tapi bisa dicapai.")
	if passed:
		AudioManager.correct()
		AudioManager.bell()
		AudioManager.buzz(120, 0.6)
	else:
		AudioManager.wrong()
	GameState.storm_result(passed, xp)
	var b := UIKit.button("Lanjut (Enter)", _close)
	_buttons.add_child(b)
	b.grab_focus()


func handle_input(event: InputEvent) -> bool:
	if not visible:
		return false
	if kind == "gema" and _input and not _over:
		for i in 4:
			if event.is_action_pressed("answer_%d" % (i + 1)):
				_gema_press(i)
				return true
	if kind == "kilat" and _trial >= 0 and _trial < _trials.size() and event.is_action_pressed("interact"):
		_kilat_press()
		return true
	if event.is_action_pressed("cancel"):
		_close()
		return true
	return false
