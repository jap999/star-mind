class_name ThemeBuilder
extends RefCounted
## Membuat Theme antarmuka (disimpan sekali menjadi assets/ui/theme.tres).

const BG := Color(0.035, 0.05, 0.1, 0.93)
const GOLD := Color(0.957, 0.773, 0.416)
const INK := Color(0.9, 0.92, 0.97)


static func panel_style(border := Color(1, 1, 1, 0.12)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = BG
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(18)
	return sb


static func build() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18
	t.set_stylebox("panel", "PanelContainer", panel_style())
	t.set_color("font_color", "Label", INK)
	var btn := StyleBoxFlat.new()
	btn.bg_color = Color(1, 1, 1, 0.06)
	btn.border_color = Color(1, 1, 1, 0.16)
	btn.set_border_width_all(1)
	btn.set_corner_radius_all(10)
	btn.set_content_margin_all(12)
	var hover: StyleBoxFlat = btn.duplicate()
	hover.bg_color = Color(1, 1, 1, 0.12)
	hover.border_color = GOLD
	for s in ["normal", "disabled"]:
		t.set_stylebox(s, "Button", btn)
	for s in ["hover", "focus", "pressed"]:
		t.set_stylebox(s, "Button", hover)
	t.set_color("font_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", INK)
	t.set_color("font_hover_color", "Button", Color(1, 1, 1))
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.1)
	bg.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = GOLD
	fill.set_corner_radius_all(6)
	t.set_stylebox("background", "ProgressBar", bg)
	t.set_stylebox("fill", "ProgressBar", fill)
	var le: StyleBoxFlat = btn.duplicate()
	le.bg_color = Color(1, 1, 1, 0.08)
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", hover)
	t.set_color("font_color", "LineEdit", INK)
	var slider := StyleBoxFlat.new()
	slider.bg_color = Color(1, 1, 1, 0.15)
	slider.set_corner_radius_all(4)
	slider.content_margin_top = 3
	slider.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", slider)
	var area: StyleBoxFlat = slider.duplicate()
	area.bg_color = GOLD
	t.set_stylebox("grabber_area", "HSlider", area)
	t.set_stylebox("grabber_area_highlight", "HSlider", area)
	t.set_color("font_color", "CheckButton", INK)
	t.set_color("font_hover_color", "CheckButton", Color(1, 1, 1))
	t.set_color("font_pressed_color", "CheckButton", INK)
	t.set_color("font_hover_pressed_color", "CheckButton", Color(1, 1, 1))
	var sbg := StyleBoxFlat.new()
	sbg.bg_color = Color(0, 0, 0, 0)
	t.set_stylebox("panel", "ScrollContainer", sbg)
	return t
