class_name BreathPanel
extends PanelContainer
## Napas tenang (B): 6 siklus napas, masing-masing 5,5 detik tarik dan 5,5 detik hembus.

signal closed

const CYCLES := 6
const PHASE := 5.5

var _token := 0
var _orb: Control
var _orb_scale := 0.4
var _text: Label
var _count: Label


func _ready() -> void:
	# keep_offsets = true: panel tetap di tengah walau dibuat setelah masuk pohon adegan.
	set_anchors_preset(Control.PRESET_CENTER, true)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(520, 0)
	visible = false
	var v := UIKit.vbox(12)
	add_child(v)
	v.add_child(UIKit.label("Napas tenang · sekitar 1 menit", 15, UIKit.GOLD))
	v.add_child(UIKit.label("Bernapas bersama cahaya", 28))
	v.add_child(UIKit.label("Tarik napas saat bola membesar, hembuskan saat mengecil. Iramanya sekitar 5–6 napas per menit, lebih lambat dari biasanya.", 16, UIKit.MUTED, true))
	_orb = Control.new()
	_orb.custom_minimum_size = Vector2(0, 220)
	_orb.draw.connect(_draw_orb)
	v.add_child(_orb)
	_text = UIKit.label("Bersiap...", 22)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_text)
	_count = UIKit.label("", 15, UIKit.MUTED)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_count)
	v.add_child(UIKit.button("Selesai (Esc)", _close))


func _draw_orb() -> void:
	var c := _orb.size / 2.0
	var r := 100.0 * _orb_scale
	for i in 6:
		_orb.draw_circle(c, r * (1.0 + i * 0.12), Color(1.0, 0.8, 0.45, 0.06))
	_orb.draw_circle(c, r, Color(1.0, 0.82, 0.5, 0.85))


func _set_scale(v: float) -> void:
	_orb_scale = v
	_orb.queue_redraw()


func open() -> void:
	_token += 1
	var tok := _token
	visible = true
	_set_scale(0.4)
	_text.text = "Bersiap..."
	_count.text = "%d napas lagi" % CYCLES
	AudioManager.ui("buka")
	await get_tree().create_timer(1.2).timeout
	for cycle in CYCLES:
		for inhale in [true, false]:
			if tok != _token or not visible:
				return
			_text.text = "Tarik napas..." if inhale else "Hembuskan..."
			AudioManager.breath(inhale)
			AudioManager.buzz(20 if inhale else 8, 0.2)
			var tw := create_tween()
			tw.tween_method(_set_scale, _orb_scale, 1.0 if inhale else 0.4, PHASE).set_trans(Tween.TRANS_SINE)
			await get_tree().create_timer(PHASE).timeout
		_count.text = "Napas terakhir" if cycle == CYCLES - 2 else "%d napas lagi" % (CYCLES - cycle - 1)
	if tok == _token and visible:
		GameState.breath_done()
		_close()


func _close() -> void:
	_token += 1
	visible = false
	closed.emit()


func handle_input(event: InputEvent) -> bool:
	if visible and event.is_action_pressed("cancel"):
		_close()
		return true
	return false
