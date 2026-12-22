class_name AtlasPanel
extends PanelContainer
## Atlas Ilmu (M): 394 cabang dalam 15 rumpun, dengan pencarian dan status tiap bintang.
## Memilih cabang membuat Percikan terbang ke bintangnya.

signal fly_to(node_id: String)
signal closed

const STATE_COLOR := {"new": Color(1, 1, 1, 0.35), "lit": Color(0.6, 0.95, 1.0), "due": Color(1.0, 0.6, 0.6), "gold": Color(1.0, 0.8, 0.42)}
const ICONS := {"new": preload("res://assets/ui/ikon_baru.png"), "lit": preload("res://assets/ui/ikon_menyala.png"),
	"due": preload("res://assets/ui/ikon_redup.png"), "gold": preload("res://assets/ui/ikon_emas.png")}

var _search: LineEdit
var _summary: Label
var _list: VBoxContainer
var _sections: Array = []     # [section VBox, header Label, grid, [buttons]]
var _built := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 60
	offset_top = 40
	offset_right = -60
	offset_bottom = -40
	visible = false
	var v := UIKit.vbox(10)
	add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	v.add_child(top)
	top.add_child(UIKit.label("Atlas Ilmu", 28, UIKit.GOLD))
	_search = LineEdit.new()
	_search.placeholder_text = "Cari cabang ilmu atau rumpun..."
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_t): _filter())
	top.add_child(_search)
	top.add_child(UIKit.button("Tutup (Esc)", _close))
	_summary = UIKit.label("", 15, UIKit.MUTED, true)
	v.add_child(_summary)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_list = UIKit.vbox(14)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)


func _build() -> void:
	_built = true
	for di in GameState.domains.size():
		var d: Dictionary = GameState.domains[di]
		var sec := UIKit.vbox(6)
		_list.add_child(sec)
		var head := UIKit.label("", 20, UIKit.hue_color(d["hue"]))
		sec.add_child(head)
		sec.add_child(UIKit.label(d["desc"], 14, UIKit.MUTED, true))
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 6)
		sec.add_child(grid)
		var buttons: Array = []
		for id in d["nodes"]:
			var n: Dictionary = GameState.by_id[id]
			var b := Button.new()
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.tooltip_text = n["desc"]
			b.clip_text = true
			b.custom_minimum_size = Vector2(250, 0)
			b.add_theme_font_size_override("font_size", 15)
			b.add_theme_constant_override("icon_max_width", 14)
			b.set_meta("id", id)
			b.pressed.connect(_pick.bind(id))
			grid.add_child(b)
			buttons.append(b)
		_sections.append([sec, head, grid, buttons, di])


func open() -> void:
	if not _built:
		_build()
	visible = true
	AudioManager.ui("buka")
	_search.text = ""
	_refresh()
	_filter()
	_search.grab_focus()


func _refresh() -> void:
	var c := GameState.counts()
	_summary.text = "%d cabang ilmu dalam %d rumpun · %d menyala · %d emas · %d perlu diulang. Ikon: lingkaran kosong belum ditemukan, bulat biru menyala, setengah merah perlu diulang, bintang emas dikuasai. Pilih cabang untuk terbang ke bintangnya." % [
		GameState.nodes.size(), GameState.domains.size(), c["found"], c["gold"], c["due"]]
	for s in _sections:
		var d: Dictionary = GameState.domains[s[4]]
		var found := 0
		for b in s[3]:
			var id: String = b.get_meta("id")
			var st := GameState.node_state(id)
			if st != "new":
				found += 1
			var n: Dictionary = GameState.by_id[id]
			var q := "  ·  misi indra%s" % (" (selesai)" if GameState.data["quests"].has(id) else "") if n["quest"] != null else ""
			b.text = "%s%s" % [n["name"], q]
			b.icon = ICONS[st]
			b.add_theme_color_override("font_color", STATE_COLOR[st])
			for prop in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
				b.add_theme_color_override(prop, STATE_COLOR[st])
		s[1].text = "%s   %d / %d" % [d["name"], found, d["nodes"].size()]


func _filter() -> void:
	var q := _search.text.strip_edges().to_lower()
	for s in _sections:
		var d: Dictionary = GameState.domains[s[4]]
		var dom_match := q == "" or String(d["name"]).to_lower().contains(q)
		var any := false
		for b in s[3]:
			var n: Dictionary = GameState.by_id[b.get_meta("id")]
			var match_ := dom_match or String(n["name"]).to_lower().contains(q) or String(n["desc"]).to_lower().contains(q)
			b.visible = match_
			any = any or match_
		s[0].visible = any


func _pick(id: String) -> void:
	AudioManager.ui("klik")
	visible = false
	fly_to.emit(id)


func _close() -> void:
	visible = false
	closed.emit()


## Esc ditangkap di _input, sebelum kotak pencarian yang sedang fokus menelannya.
func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("cancel"):
		_close()
		get_viewport().set_input_as_handled()


func handle_input(_event: InputEvent) -> bool:
	return false
