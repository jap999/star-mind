class_name UIKit
extends RefCounted
## Pembantu kecil untuk membuat elemen antarmuka yang seragam.

const GOLD := Color(0.957, 0.773, 0.416)
const INK := Color(0.9, 0.92, 0.97)
const MUTED := Color(0.62, 0.66, 0.76)


static func label(text: String, size := 18, color := INK, wrapped := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if wrapped:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Tombol dengan suara klik UI.
static func button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(func(): AudioManager.ui("klik"))
	b.pressed.connect(on_press)
	return b


static func center_panel(width: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size = Vector2(width, 0)
	p.visible = false
	return p


static func vbox(sep := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hue_color(hue: float, sat := 0.45) -> Color:
	return Color.from_hsv(hue, sat, 1.0)
