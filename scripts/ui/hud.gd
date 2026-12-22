class_name HUD
extends CanvasLayer
## Antarmuka: layar mulai, HUD (skor/XP, level, statistik, peta mini), kartu bintang baru
## dengan tombol tahan, jendela ulangan, notifikasi XP, kartu naik level, serta panel
## Badai Sinaps, Napas Tenang, Atlas, menu jeda, dan overlay performa.

signal start_requested(player_name: String)
signal ignite_finished(node_id: String)
signal panel_closed
signal fly_to_requested(node_id: String)
signal resume_requested
signal quit_requested
signal profile_loaded

const THEME := preload("res://assets/ui/theme.tres")
const GOLD := UIKit.GOLD
const INK := UIKit.INK
const MUTED := UIKit.MUTED
const HOLD_TIME := 1.1
const REVIEW_TIME := 12.0
const MAX_TOASTS := 4

var root: Control
# HUD
var hud_box: Control
var lbl_level: Label
var bar_xp: ProgressBar
var lbl_xp: Label
var lbl_stats: Label
var lbl_keys: Label
var prompt: PanelContainer
var lbl_prompt_name: Label
var lbl_prompt_key: Label
var lbl_region: Label
var toasts: VBoxContainer
var minimap: MiniMap
var levelup_card: PanelContainer
var _region_tween: Tween
var lbl_levelup: Label
# layar mulai
var start_panel: Control
var name_edit: LineEdit
# kartu bintang baru
var discover_panel: PanelContainer
var lbl_d_domain: Label
var lbl_d_name: Label
var lbl_d_desc: Label
var quest_box: VBoxContainer
var lbl_d_quest: Label
var btn_quest: Button
var ring: HoldRing
var _discover_id := ""
var _hold := 0.0
var _hold_armed := false
var _mouse_hold := false
# ulangan
var review_panel: PanelContainer
var lbl_r_meta: Label
var lbl_r_prompt: Label
var lbl_r_body: Label
var opt_buttons: Array[Button] = []
var bar_timer: ProgressBar
var lbl_feedback: Label
var btn_next: Button
var _q := {}
var _q_elapsed := 0.0
var _answered := false
# panel lain
var storm: StormPanel
var breath: BreathPanel
var atlas: AtlasPanel
var pause_menu: PauseMenu
var perf: PerfOverlay


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = THEME
	add_child(root)
	_build_hud()
	_build_discover()
	_build_review()
	_build_levelup()
	storm = StormPanel.new()
	storm.closed.connect(_on_panel_closed)
	root.add_child(storm)
	breath = BreathPanel.new()
	breath.closed.connect(_on_panel_closed)
	root.add_child(breath)
	atlas = AtlasPanel.new()
	atlas.closed.connect(_on_panel_closed)
	atlas.fly_to.connect(func(id): fly_to_requested.emit(id))
	root.add_child(atlas)
	pause_menu = PauseMenu.new()
	pause_menu.resume.connect(func(): resume_requested.emit())
	pause_menu.quit_to_menu.connect(func(): quit_requested.emit())
	pause_menu.profile_loaded.connect(func(): profile_loaded.emit())
	root.add_child(pause_menu)
	perf = PerfOverlay.new()
	root.add_child(perf)
	_build_start()
	GameState.xp_gained.connect(_on_xp)
	GameState.level_up.connect(_on_level_up)
	GameState.stats_changed.connect(refresh)
	GameState.absorbed.connect(func(): toast("Kabut Lupa menyerap ingatan", Color(0.85, 0.6, 1.0)))
	set_hud_visible(false)


func _label(text: String, size := 18, color := INK) -> Label:
	return UIKit.label(text, size, color)


# ---------------- HUD ----------------
func _build_hud() -> void:
	hud_box = Control.new()
	hud_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud_box)
	var tl := PanelContainer.new()
	tl.position = Vector2(20, 20)
	tl.custom_minimum_size = Vector2(300, 0)
	hud_box.add_child(tl)
	var v := VBoxContainer.new()
	tl.add_child(v)
	lbl_level = _label("Level 1 · Percikan", 20, GOLD)
	v.add_child(lbl_level)
	bar_xp = ProgressBar.new()
	bar_xp.custom_minimum_size = Vector2(260, 10)
	bar_xp.show_percentage = false
	v.add_child(bar_xp)
	lbl_xp = _label("Skor 0 XP", 15, MUTED)
	v.add_child(lbl_xp)

	var top_right := PanelContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.position = Vector2(-20, 20)
	top_right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hud_box.add_child(top_right)
	lbl_stats = _label("", 16)
	top_right.add_child(lbl_stats)

	lbl_keys = _label("M atlas  ·  B napas  ·  Esc jeda  ·  F3 FPS", 13, Color(1, 1, 1, 0.45))
	lbl_keys.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	lbl_keys.position = Vector2(20, -34)
	hud_box.add_child(lbl_keys)

	prompt = PanelContainer.new()
	prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	prompt.position.y = -40
	hud_box.add_child(prompt)
	var pv := VBoxContainer.new()
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	prompt.add_child(pv)
	lbl_prompt_name = _label("", 22)
	lbl_prompt_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(lbl_prompt_name)
	lbl_prompt_key = _label("", 15, MUTED)
	lbl_prompt_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(lbl_prompt_key)
	prompt.visible = false

	lbl_region = _label("", 34, INK)
	lbl_region.set_anchors_preset(Control.PRESET_CENTER_TOP)
	lbl_region.grow_horizontal = Control.GROW_DIRECTION_BOTH
	lbl_region.position.y = 170
	lbl_region.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_region.modulate.a = 0.0
	lbl_region.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_box.add_child(lbl_region)

	toasts = VBoxContainer.new()
	toasts.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toasts.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toasts.position.y = 20
	toasts.alignment = BoxContainer.ALIGNMENT_CENTER
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toasts)

	minimap = MiniMap.new()
	minimap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	minimap.position = Vector2(-200, -200)
	minimap.size = Vector2(180, 180)
	minimap.player = get_node("../World/Percikan")
	minimap.fog_root = get_node("../World/Fog")
	hud_box.add_child(minimap)


func set_hud_visible(v: bool) -> void:
	hud_box.visible = v


func refresh() -> void:
	var xp := int(GameState.data["xp"])
	var lv := GameState.level_of(xp)
	var a := GameState.lvl_xp(lv)
	var b := GameState.lvl_xp(lv + 1)
	lbl_level.text = "Level %d · %s" % [lv, GameState.title_of(lv)]
	bar_xp.max_value = b - a
	bar_xp.value = xp - a
	lbl_xp.text = "Skor %d XP  ·  level berikut %d" % [xp, b]
	var c := GameState.counts()
	lbl_stats.text = "Menyala %d / %d\nEmas %d   ·   Perlu diulang %d\nStreak ×%d   ·   Terbaik ×%d" % [
		c["found"], GameState.nodes.size(), c["gold"], c["due"], int(GameState.data["streak"]), int(GameState.data["best"])]


func set_focus(star: Star) -> void:
	if star == null or GameState.mode != GameState.Mode.EXPLORE:
		prompt.visible = false
		return
	var n: Dictionary = GameState.by_id[star.node_id]
	var known := GameState.node_state(star.node_id) != "new"
	lbl_prompt_name.text = n["name"]
	lbl_prompt_name.add_theme_color_override("font_color", UIKit.hue_color(GameState.domains[n["di"]]["hue"], 0.35))
	lbl_prompt_key.text = "E / Spasi · %s" % ("Ulangi" if known else "Jelajahi")
	prompt.visible = true
	AudioManager.ping(int(n["k"]))


func show_region(di: int) -> void:
	if di < 0:
		return
	var d: Dictionary = GameState.domains[di]
	var found := 0
	for id in d["nodes"]:
		if GameState.data["nodes"].has(id):
			found += 1
	lbl_region.text = "%s\n%d / %d bintang" % [d["name"], found, d["nodes"].size()]
	lbl_region.add_theme_color_override("font_color", UIKit.hue_color(d["hue"], 0.35))
	if _region_tween:
		_region_tween.kill()
	_region_tween = create_tween()
	_region_tween.tween_property(lbl_region, "modulate:a", 1.0, 0.5)
	_region_tween.tween_interval(2.0)
	_region_tween.tween_property(lbl_region, "modulate:a", 0.0, 1.0)


func toast(text: String, color := GOLD) -> void:
	while toasts.get_child_count() >= MAX_TOASTS:
		var old := toasts.get_child(0)
		toasts.remove_child(old)
		old.queue_free()
	var l := _label(text, 18, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toasts.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "modulate:a", 0.0, 1.0).set_delay(1.8)
	tw.tween_callback(l.queue_free)


func _on_xp(amount: int, label: String) -> void:
	toast("+%d XP  %s" % [amount, label])
	refresh()


func _on_level_up(level: int, title: String) -> void:
	AudioManager.level_up()
	AudioManager.buzz(300, 0.7)
	lbl_levelup.text = "Level %d\n%s" % [level, title]
	if _region_tween:
		_region_tween.kill()          # jangan bertumpuk dengan nama rumpun
	lbl_region.modulate.a = 0.0
	levelup_card.visible = true
	levelup_card.pivot_offset = levelup_card.size / 2.0
	levelup_card.scale = Vector2(0.6, 0.6)
	levelup_card.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(levelup_card, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(levelup_card, "modulate:a", 1.0, 0.25)
	tw.tween_interval(2.0)
	tw.tween_property(levelup_card, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func(): levelup_card.visible = false)


func _build_levelup() -> void:
	levelup_card = PanelContainer.new()
	levelup_card.add_theme_stylebox_override("panel", ThemeBuilder.panel_style(GOLD))
	levelup_card.set_anchors_preset(Control.PRESET_CENTER)
	levelup_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	levelup_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	levelup_card.custom_minimum_size = Vector2(320, 0)
	levelup_card.position.y = -160
	levelup_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_levelup = _label("", 32, GOLD)
	lbl_levelup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	levelup_card.add_child(lbl_levelup)
	levelup_card.visible = false
	root.add_child(levelup_card)


# ---------------- layar mulai ----------------
func _build_start() -> void:
	start_panel = Control.new()
	start_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	start_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(start_panel)
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.position.x = 70
	card.custom_minimum_size = Vector2(480, 0)
	start_panel.add_child(card)
	var v := UIKit.vbox(12)
	card.add_child(v)
	v.add_child(_label("SEMESTA ILMU", 44, GOLD))
	v.add_child(UIKit.label("Jelajahi galaksi 394 cabang ilmu, lalu jaga setiap bintang tetap menyala lewat ulangan berjarak.", 17, MUTED, true))
	v.add_child(_label("Nama pengguna", 15, MUTED))
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "Tulis namamu"
	name_edit.max_length = 20
	name_edit.text_submitted.connect(func(_t): _press_start())
	v.add_child(name_edit)
	v.add_child(UIKit.button("Mulai menjelajah", _press_start))
	v.add_child(_label("WASD/panah: terbang  ·  E/Spasi: jelajahi atau ulangi\nKlik: terbang ke titik  ·  Roda tetikus atau +/-: perbesaran\n1–4: pilih jawaban  ·  M: atlas  ·  B: napas  ·  Esc/P: jeda", 14, MUTED))


func _press_start() -> void:
	var n := name_edit.text.strip_edges()
	if n == "":
		name_edit.placeholder_text = "Nama wajib diisi"
		return
	start_with(n)


func start_with(player_name: String) -> void:
	start_panel.visible = false
	set_hud_visible(true)
	start_requested.emit(player_name)
	toast("Selamat datang, %s" % player_name)


func show_start() -> void:
	hide_panels()
	set_hud_visible(false)
	start_panel.visible = true
	name_edit.text = GameState.player_name
	name_edit.grab_focus()


func hide_panels() -> void:
	for p in [discover_panel, review_panel, storm, breath, atlas, pause_menu]:
		p.visible = false
	prompt.visible = false


# ---------------- kartu bintang baru ----------------
func _build_discover() -> void:
	discover_panel = UIKit.center_panel(560)
	root.add_child(discover_panel)
	var v := UIKit.vbox(10)
	discover_panel.add_child(v)
	lbl_d_domain = _label("", 15)
	v.add_child(lbl_d_domain)
	lbl_d_name = _label("", 30)
	v.add_child(lbl_d_name)
	lbl_d_desc = UIKit.label("", 18, MUTED, true)
	v.add_child(lbl_d_desc)
	quest_box = UIKit.vbox(6)
	v.add_child(quest_box)
	lbl_d_quest = UIKit.label("", 15, Color(0.7, 0.9, 0.85), true)
	quest_box.add_child(lbl_d_quest)
	btn_quest = UIKit.button("Sudah kulakukan · +15 XP", _on_quest_done)
	btn_quest.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	quest_box.add_child(btn_quest)
	quest_box.add_child(UIKit.label("Opsional. Pakai bahan yang biasa kamu konsumsi; lewati bila ada alergi atau pantangan.", 13, MUTED, true))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	v.add_child(h)
	ring = HoldRing.new()
	ring.custom_minimum_size = Vector2(96, 96)
	ring.gui_input.connect(_on_ring_input)
	h.add_child(ring)
	var hv := VBoxContainer.new()
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(hv)
	hv.add_child(_label("Tahan untuk menyalakan", 18, GOLD))
	hv.add_child(_label("Tahan E / Spasi / tombol A, atau tahan klik di lingkaran  ·  Esc batal", 14, MUTED))


func show_discover(id: String) -> void:
	var n: Dictionary = GameState.by_id[id]
	var d: Dictionary = GameState.domains[n["di"]]
	_discover_id = id
	_hold = 0.0
	_mouse_hold = false
	# Tombol yang membuka kartu masih tertahan: tahan baru dihitung setelah dilepas.
	_hold_armed = not Input.is_action_pressed("interact")
	lbl_d_domain.text = "%s  ·  Bintang baru" % d["name"]
	lbl_d_domain.add_theme_color_override("font_color", UIKit.hue_color(d["hue"]))
	lbl_d_name.text = n["name"]
	lbl_d_desc.text = n["desc"]
	var q = n["quest"]
	quest_box.visible = q != null
	if q != null:
		lbl_d_quest.text = "Misi indra (%s): %s" % [GameState.SENSE_LABEL.get(q["t"], q["t"]), q["x"]]
		var done: bool = GameState.data["quests"].has(id)
		btn_quest.disabled = done
		btn_quest.text = "Sudah dilakukan" if done else "Sudah kulakukan · +15 XP"
	ring.hue = d["hue"]
	ring.progress = 0.0
	prompt.visible = false
	_pop(discover_panel)


func _on_quest_done() -> void:
	if GameState.complete_quest(_discover_id):
		AudioManager.correct()
		AudioManager.buzz(30, 0.3)
	btn_quest.disabled = true
	btn_quest.text = "Sudah dilakukan"


func _on_ring_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_mouse_hold = e.pressed


## Nama rumpun disembunyikan saat ada panel, supaya tidak tembus di belakangnya.
func _hide_region() -> void:
	if _region_tween:
		_region_tween.kill()
	lbl_region.modulate.a = 0.0


func _pop(p: Control) -> void:
	_hide_region()
	p.visible = true
	p.modulate.a = 0.0
	create_tween().tween_property(p, "modulate:a", 1.0, 0.18)
	AudioManager.ui("buka")


func _close(p: Control) -> void:
	p.visible = false
	_on_panel_closed()


func _on_panel_closed() -> void:
	panel_closed.emit()
	var player: Percikan = get_node("../World/Percikan")
	set_focus(player.focus)


# ---------------- ulangan ----------------
func _build_review() -> void:
	review_panel = UIKit.center_panel(620)
	root.add_child(review_panel)
	var v := UIKit.vbox(10)
	review_panel.add_child(v)
	lbl_r_meta = _label("", 15, MUTED)
	v.add_child(lbl_r_meta)
	lbl_r_prompt = _label("", 17, MUTED)
	v.add_child(lbl_r_prompt)
	lbl_r_body = UIKit.label("", 24, INK, true)
	v.add_child(lbl_r_body)
	for i in 4:
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_answer.bind(i))
		v.add_child(b)
		opt_buttons.append(b)
	bar_timer = ProgressBar.new()
	bar_timer.custom_minimum_size = Vector2(0, 6)
	bar_timer.show_percentage = false
	bar_timer.max_value = 1.0
	v.add_child(bar_timer)
	lbl_feedback = UIKit.label("", 16, INK, true)
	v.add_child(lbl_feedback)
	btn_next = UIKit.button("Lanjut (Enter)", func(): _close(review_panel))
	v.add_child(btn_next)


func show_review(q: Dictionary) -> void:
	_q = q
	_q_elapsed = 0.0
	_answered = false
	var n: Dictionary = GameState.by_id[q["id"]]
	var d: Dictionary = GameState.domains[n["di"]]
	lbl_r_meta.text = "%s  ·  Ulangan  ·  ingatan %d%%" % [d["name"], roundi(float(q["R"]) * 100.0)]
	lbl_r_meta.add_theme_color_override("font_color", UIKit.hue_color(d["hue"]))
	lbl_r_prompt.text = q["prompt"]
	lbl_r_body.text = q["body"]
	for i in 4:
		var b := opt_buttons[i]
		b.text = "%d   %s" % [i + 1, q["options"][i]]
		b.disabled = false
		b.remove_theme_color_override("font_disabled_color")
	lbl_feedback.text = ""
	btn_next.visible = false
	prompt.visible = false
	_pop(review_panel)


func answer_index(i: int) -> void:
	_answer(i)


func _answer(i: int) -> void:
	if _answered or _q.is_empty():
		return
	_answered = true
	var res := GameState.answer_review(_q, i, _q_elapsed, REVIEW_TIME)
	var correct := int(_q["correct"])
	for j in 4:
		opt_buttons[j].disabled = true
		if j == correct:
			opt_buttons[j].add_theme_color_override("font_disabled_color", Color(0.55, 1.0, 0.7))
		elif j == i:
			opt_buttons[j].add_theme_color_override("font_disabled_color", Color(1.0, 0.5, 0.55))
	var n: Dictionary = GameState.by_id[_q["id"]]
	if res["ok"]:
		AudioManager.correct()
		AudioManager.buzz(40, 0.3)
		lbl_feedback.text = "Tepat. %s: %s. Ingatan ini kini bertahan sekitar %s sebelum meredup." % [
			n["name"], String(n["desc"]).to_lower(), GameState.fmt_duration(res["S"])]
		lbl_feedback.add_theme_color_override("font_color", Color(0.6, 1.0, 0.75))
	else:
		AudioManager.wrong()
		AudioManager.buzz(70, 0.5)
		lbl_feedback.text = "Belum tepat. Jawabannya %s. %s mempelajari %s. Bintang ini akan muncul lagi lebih cepat." % [
			res["answer"], n["name"], String(n["desc"]).to_lower()]
		lbl_feedback.add_theme_color_override("font_color", Color(1.0, 0.7, 0.7))
	btn_next.visible = true
	btn_next.grab_focus()


# ---------------- panel lain ----------------
func show_storm(kind: String) -> void:
	prompt.visible = false
	_hide_region()
	storm.open_intro(kind)


func show_breath() -> void:
	prompt.visible = false
	_hide_region()
	breath.open()


func show_atlas() -> void:
	prompt.visible = false
	_hide_region()
	atlas.open()


func show_pause() -> void:
	prompt.visible = false
	_hide_region()
	pause_menu.open()


func hide_pause() -> void:
	pause_menu.visible = false


func toggle_perf() -> void:
	GameState.set_setting("fps", not bool(GameState.settings["fps"]))


# ---------------- per frame ----------------
func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if discover_panel.visible:
		var key_down := Input.is_action_pressed("interact")
		if not key_down:
			_hold_armed = true
		var holding := _mouse_hold or (key_down and _hold_armed)
		_hold = clampf(_hold + (delta / HOLD_TIME if holding else -delta / 0.6), 0.0, 1.0)
		ring.progress = _hold
		var player: Percikan = get_node("../World/Percikan")
		player.hold_progress = _hold
		if holding:
			AudioManager.hold(_hold)
		if _hold >= 1.0:
			var id := _discover_id
			_discover_id = ""
			player.hold_progress = 0.0
			discover_panel.visible = false
			GameState.ignite(id)
			AudioManager.buzz(90, 0.6)
			ignite_finished.emit(id)
			_on_panel_closed()
	if review_panel.visible and not _answered:
		_q_elapsed += delta
		bar_timer.value = clampf(1.0 - _q_elapsed / REVIEW_TIME, 0.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if pause_menu.handle_input(event) or storm.handle_input(event) or breath.handle_input(event) or atlas.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if review_panel.visible:
		if not _answered:
			for i in 4:
				if event.is_action_pressed("answer_%d" % (i + 1)):
					_answer(i)
					get_viewport().set_input_as_handled()
					return
		elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			_close(review_panel)
			get_viewport().set_input_as_handled()
	elif discover_panel.visible and event.is_action_pressed("cancel"):
		_hold = 0.0
		get_node("../World/Percikan").hold_progress = 0.0
		_close(discover_panel)
		get_viewport().set_input_as_handled()
