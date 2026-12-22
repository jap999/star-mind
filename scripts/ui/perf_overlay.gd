class_name PerfOverlay
extends Label
## Overlay performa (F3), Pertemuan 13: FPS, frame time, draw call, jumlah node/objek,
## body fisika aktif, memori, dan jumlah suara yang sedang diputar.

var _t := 0.0


func _ready() -> void:
	add_theme_font_size_override("font_size", 14)
	add_theme_color_override("font_color", Color(0.7, 1.0, 0.8))
	add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	position = Vector2(20, 130)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = GameState.settings["fps"]
	GameState.setting_changed.connect(_on_setting)


func _on_setting(key: String, value: Variant) -> void:
	if key == "fps":
		visible = value


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	if _t < 0.25:
		return
	_t = 0.0
	var fps := Engine.get_frames_per_second()
	text = "FPS %d  ·  frame rata-rata %.2f ms\nframe terlama (1 dtk) %.2f ms  ·  fisika terlama %.2f ms\ndraw call %d  ·  node %d  ·  objek %d\nbody fisika aktif %d  ·  memori %.1f MB\nsuara aktif %d / %d" % [
		fps, 1000.0 / maxf(fps, 1.0),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.PHYSICS_2D_ACTIVE_OBJECTS),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		AudioManager.active_voices(), AudioManager.POOL_SIZE]
