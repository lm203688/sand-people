extends Control
## Small segmented HUD meter: label, fill, numeric readout.

var label_text := "LAMP"
var value_ratio := 1.0
var readout := "100"
var bar_color := Color(1.0, 0.8, 0.42, 1.0)
var alert: bool = false
var high_contrast: bool = false


func setup(p_label: String, p_color: Color) -> void:
	label_text = p_label
	bar_color = p_color
	queue_redraw()


func set_value(ratio: float, text: String, p_alert: bool = false) -> void:
	value_ratio = clampf(ratio, 0.0, 1.0)
	readout = text
	alert = p_alert
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var bg := Color(0.02, 0.016, 0.012, 0.82) if not high_contrast else Color(0.0, 0.0, 0.0, 0.96)
	var border := Color(0.45, 0.36, 0.24, 0.8) if not high_contrast else Color(1.0, 1.0, 1.0, 1.0)
	draw_rect(Rect2(0, 0, w, h), bg)
	draw_rect(Rect2(0, 0, w, h), border, false, 1.0)
	var font := ThemeDB.fallback_font
	var txt_col := Color(0.92, 0.86, 0.74) if not high_contrast else Color(1, 1, 1)
	draw_string(font, Vector2(6, 13), label_text, HORIZONTAL_ALIGNMENT_LEFT, 60, 9, txt_col)
	draw_string(font, Vector2(w - 46, 13), readout, HORIZONTAL_ALIGNMENT_RIGHT, 40, 9, txt_col)
	var bar_x := 6.0
	var bar_y := h - 9.0
	var bar_w := w - 12.0
	var bar_h := 4.0
	draw_rect(Rect2(bar_x, bar_y, bar_w, bar_h), Color(0.16, 0.12, 0.09, 0.9))
	var col := bar_color
	if alert:
		col = Color(1.0, 0.30, 0.22) if not high_contrast else Color(1.0, 0.35, 0.35)
	draw_rect(Rect2(bar_x, bar_y, bar_w * value_ratio, bar_h), col)
	# notch ticks
	for i in range(1, 4):
		var x := bar_x + bar_w * float(i) / 4.0
		draw_line(Vector2(x, bar_y), Vector2(x, bar_y + bar_h), Color(0, 0, 0, 0.35), 1.0)