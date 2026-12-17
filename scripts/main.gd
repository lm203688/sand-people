extends Node2D
## Hidden Ones: Sand People — scene shell, input, HUD, overlays and audio.

const Data = preload("res://scripts/sand_data.gd")
const FieldState = preload("res://scripts/field_state.gd")
const MetaState = preload("res://scripts/meta_state.gd")
const FieldView = preload("res://scripts/field_view.gd")
const HudMeter = preload("res://scripts/hud_meter.gd")

const COL_TEXT := Color(0.94, 0.89, 0.78)
const COL_DIM := Color(0.62, 0.54, 0.42)
const COL_ACCENT := Color(1.0, 0.72, 0.38)
const COL_PANEL := Color(0.07, 0.052, 0.038, 0.94)
const COL_BORDER := Color(0.50, 0.38, 0.23, 0.9)

var field: FieldState
var meta: MetaState
var field_view: Control
var anim_time := 0.0
var screen := "menu"
var overlay_kind := ""
var overlay_layer: CanvasLayer
var overlay_root: Control
var ui_layer: CanvasLayer
var ui_root: Control
var night_label: Label
var zone_label: Label
var pause_btn: Button
var meters: Dictionary = {}
var action_buttons: Dictionary = {}
var joystick_active := false
var joystick_origin := Vector2.ZERO
var joystick_vec := Vector2.ZERO
var touch_index := -1
var howto_from := "menu"
var settings_from := "menu"
var menu_primary_text := "BEGIN DESCENT"
var capture_mode := false
var test_mode := false
var wind_player: AudioStreamPlayer
var heart_player: AudioStreamPlayer
var sfx_player: AudioStreamPlayer
var sfx_cache: Dictionary = {}
var last_step_sound: Dictionary = {}
var pause_from := "playing"


func _ready() -> void:
	capture_mode = OS.get_environment("SANDPEOPLE_CAPTURE") == "1"
	test_mode = OS.get_environment("SANDPEOPLE_TEST") == "1"
	var save_path := MetaState.DEFAULT_SAVE_PATH
	if capture_mode:
		save_path = "user://sand_people_capture_save.json"
	elif test_mode:
		save_path = "user://sand_people_test_save.json"
	meta = MetaState.new("" if not (capture_mode or test_mode) else save_path)
	if not (capture_mode or test_mode):
		meta.load_save()
	field = FieldState.new()
	_build_scene()
	_build_hud()
	_build_audio()
	_layout_ui()
	get_viewport().size_changed.connect(_layout_ui)
	_apply_settings()
	_show_menu()


func _build_scene() -> void:
	field_view = FieldView.new()
	field_view.name = "FieldView"
	field_view.position = Vector2.ZERO
	add_child(field_view)
	field_view.field = field


func _stylebox(bg: Color, border: Color, bw: int = 1, radius: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _style_button(btn: Button, primary: bool = false, font_size: int = 13) -> void:
	var accent := COL_ACCENT if primary else COL_TEXT
	var normal_bg := Color(0.28, 0.17, 0.08, 0.95) if primary else Color(0.11, 0.085, 0.06, 0.94)
	var hover_bg := Color(0.38, 0.23, 0.10, 0.98) if primary else Color(0.19, 0.14, 0.095, 0.96)
	var pressed_bg := Color(0.20, 0.12, 0.055, 1.0) if primary else Color(0.07, 0.055, 0.04, 1.0)
	btn.add_theme_stylebox_override("normal", _stylebox(normal_bg, COL_BORDER, 1, 2))
	btn.add_theme_stylebox_override("hover", _stylebox(hover_bg, accent, 1, 2))
	btn.add_theme_stylebox_override("pressed", _stylebox(pressed_bg, accent, 1, 2))
	btn.add_theme_stylebox_override("focus", _stylebox(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 2))
	btn.add_theme_stylebox_override("disabled", _stylebox(Color(0.07, 0.06, 0.05, 0.8), Color(0.25, 0.21, 0.16, 0.7), 1, 2))
	btn.add_theme_color_override("font_color", accent)
	btn.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.82))
	btn.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	btn.add_theme_color_override("font_focus_color", accent)
	btn.add_theme_color_override("font_disabled_color", Color(0.4, 0.36, 0.3))
	btn.add_theme_font_size_override("font_size", font_size)
	btn.focus_mode = Control.FOCUS_NONE


func _build_hud() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 2
	add_child(ui_layer)
	ui_root = Control.new()
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(ui_root)
	night_label = Label.new()
	night_label.add_theme_color_override("font_color", COL_ACCENT)
	night_label.add_theme_font_size_override("font_size", 16)
	night_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(night_label)
	zone_label = Label.new()
	zone_label.add_theme_color_override("font_color", COL_TEXT)
	zone_label.add_theme_font_size_override("font_size", 10)
	zone_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	zone_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(zone_label)
	pause_btn = Button.new()
	pause_btn.text = "II"
	pause_btn.focus_mode = Control.FOCUS_NONE
	_style_button(pause_btn, false, 12)
	pause_btn.pressed.connect(_pause)
	ui_root.add_child(pause_btn)
	for def in [["lamp", "LAMP", Data.PALETTE["lamp"]], ["sound", "SOUND", Data.PALETTE["fog"]], ["water", "WATER", Data.PALETTE["water"]]]:
		var m = HudMeter.new()
		m.setup(def[1], def[2])
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui_root.add_child(m)
		meters[def[0]] = m
	for def in [["lamp", "LAMP"], ["visor", "VISOR"], ["salt", "SALT ×2"]]:
		var b := Button.new()
		b.text = def[1]
		b.focus_mode = Control.FOCUS_NONE
		_style_button(b, def[0] == "lamp", 13)
		b.pressed.connect(_on_action.bind(def[0]))
		ui_root.add_child(b)
		action_buttons[def[0]] = b


func _build_audio() -> void:
	wind_player = _make_audio("wind_loop.wav", true)
	heart_player = _make_audio("heart_loop.wav", true)
	sfx_player = _make_audio("pickup.wav", false)
	for n in ["pickup", "core", "salt", "salt_pickup", "lamp", "visor", "detect", "caught", "clear", "water", "battery", "click", "no_power", "no_salt"]:
		var path := "res://assets/audio/%s.wav" % n
		if ResourceLoader.exists(path):
			sfx_cache[n] = load(path)


func _make_audio(file_name: String, loop: bool) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	add_child(p)
	var path := "res://assets/audio/" + file_name
	if ResourceLoader.exists(path):
		var st = load(path)
		if loop and st is AudioStreamWAV:
			st.loop_mode = AudioStreamWAV.LOOP_FORWARD
			st.loop_begin = 0
			st.loop_end = int(st.get_length() * st.mix_rate)
		p.stream = st
	return p


func _apply_settings() -> void:
	if field_view != null:
		field_view.reduce_motion = meta.get_setting("reduce_motion")
		field_view.high_contrast = meta.get_setting("high_contrast")
	var sound_on: bool = meta.get_setting("sound_on")
	if wind_player != null:
		wind_player.volume_db = -14.0 if sound_on else -80.0
	if not sound_on:
		if wind_player != null:
			wind_player.stop()
		if heart_player != null:
			heart_player.stop()


func _layout_ui() -> void:
	var vs: Vector2 = get_viewport().get_visible_rect().size
	if field_view != null:
		field_view.position = Vector2.ZERO
		field_view.size = vs
	if ui_root != null:
		ui_root.position = Vector2.ZERO
		ui_root.size = vs
		night_label.position = Vector2(14, 6)
		night_label.size = Vector2(vs.x - 76, 22)
		pause_btn.position = Vector2(vs.x - 50, 4)
		pause_btn.size = Vector2(42, 32)
		zone_label.position = Vector2(14, 27)
		zone_label.size = Vector2(vs.x - 28, 16)
		var mw: float = (vs.x - 24.0 - 12.0) / 3.0
		var idx := 0
		for key in ["lamp", "sound", "water"]:
			var m = meters[key]
			m.position = Vector2(12.0 + idx * (mw + 6.0), 47.0)
			m.size = Vector2(mw, 34.0)
			idx += 1
		var bw: float = (vs.x - 24.0 - 16.0) / 3.0
		var bx := 12.0
		for key in ["lamp", "visor", "salt"]:
			var b: Button = action_buttons[key]
			b.position = Vector2(bx, vs.y - 62.0)
			b.size = Vector2(bw, 48.0)
			bx += bw + 8.0
	if overlay_root != null:
		overlay_root.position = Vector2.ZERO
		overlay_root.size = vs


# ------------------------------------------------------------------ overlays

func _clear_overlay() -> void:
	if overlay_root != null:
		overlay_root.queue_free()
		overlay_root = null
	if overlay_layer != null:
		overlay_layer.queue_free()
		overlay_layer = null


func _build_overlay(kicker: String, title: String, body: String, buttons: Array, dim_alpha: float = 0.72, big_title: bool = false, body_align_center: bool = false) -> void:
	_clear_overlay()
	var vs: Vector2 = get_viewport().get_visible_rect().size
	overlay_layer = CanvasLayer.new()
	overlay_layer.layer = 4
	add_child(overlay_layer)
	overlay_root = Control.new()
	overlay_root.position = Vector2.ZERO
	overlay_root.size = vs
	overlay_layer.add_child(overlay_root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.014, 0.01, dim_alpha)
	dim.position = Vector2.ZERO
	dim.size = vs
	overlay_root.add_child(dim)
	var center := CenterContainer.new()
	center.position = Vector2.ZERO
	center.size = vs
	overlay_root.add_child(center)
	var panel := PanelContainer.new()
	var panel_bg: Color = COL_PANEL
	if overlay_kind == "menu":
		panel_bg = Color(0.07, 0.052, 0.038, 0.72)
		center.position = Vector2(0, vs.y * 0.08)
		center.size = Vector2(vs.x, vs.y * 0.92)
	panel.add_theme_stylebox_override("panel", _stylebox(panel_bg, COL_BORDER, 1, 3))
	panel.custom_minimum_size = Vector2(min(360.0, vs.x - 28.0), 0)
	center.add_child(panel)
	ui_root.visible = overlay_kind in ["pause", "caught", "zone_clear", "night_clear"]
	var outer := MarginContainer.new()
	outer.add_theme_constant_override("margin_left", 18)
	outer.add_theme_constant_override("margin_right", 18)
	outer.add_theme_constant_override("margin_top", 14)
	outer.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(outer)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	outer.add_child(vb)
	if kicker != "":
		var kl := Label.new()
		kl.text = kicker
		kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		kl.add_theme_color_override("font_color", COL_DIM)
		kl.add_theme_font_size_override("font_size", 10)
		vb.add_child(kl)
	if title != "":
		var tl := Label.new()
		tl.text = title
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.add_theme_color_override("font_color", COL_ACCENT if big_title else COL_TEXT)
		tl.add_theme_font_size_override("font_size", 36 if big_title else 22)
		vb.add_child(tl)
	if body != "":
		var bl := Label.new()
		bl.text = body
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if body_align_center else HORIZONTAL_ALIGNMENT_LEFT
		bl.add_theme_color_override("font_color", COL_TEXT)
		bl.add_theme_font_size_override("font_size", 11 if body.length() > 420 else 12)
		vb.add_child(bl)
	for b in buttons:
		var btn := Button.new()
		btn.text = str(b["text"])
		btn.custom_minimum_size = Vector2(0, 44)
		btn.focus_mode = Control.FOCUS_NONE
		_style_button(btn, bool(b.get("primary", false)), int(b.get("font_size", 14)))
		btn.pressed.connect(_on_overlay_action.bind(str(b["action"])))
		vb.add_child(btn)


func _show_menu() -> void:
	screen = "menu"
	overlay_kind = "menu"
	field_view.menu_mode = true
	meta.load_save()
	_apply_settings()
	var progress := ""
	if meta.completed:
		progress = "THE SILENT POINT IS REACHED.\nThe desert keeps its people."
	elif meta.current_night > 1 or meta.attempts > 0:
		progress = "NIGHT %d OF %d · %s\n%s" % [meta.current_night, Data.NIGHTS_TOTAL, Data.night_title(meta.current_night).to_upper(), str(Data.night_config(meta.current_night)["tagline"])]
	else:
		progress = "%s\n%s" % [Data.SUBTITLE.to_upper(), "Five nights. Three zones each. Collect three cores, reach the beacon, and never let them hear you."]
	var primary_text := "BEGIN DESCENT" if (meta.current_night <= 1 and meta.attempts == 0 and not meta.completed) else ("PLAY AGAIN · NIGHT 1" if meta.completed else "CONTINUE · NIGHT %d" % meta.current_night)
	menu_primary_text = primary_text
	var buttons := [
		{"text": primary_text, "action": "start", "primary": true},
		{"text": "HOW TO PLAY", "action": "howto"},
		{"text": "SETTINGS", "action": "settings"},
	]
	_build_overlay("THE HIDDEN ONES · G06", "SAND\nPEOPLE", progress, buttons, 0.10, true, true)


func _show_howto() -> void:
	overlay_kind = "howto"
	screen = "overlay"
	var body := "Drag anywhere to move. Slow steps are quiet; fast steps ring out.\n\nLAMP reveals the ground, drains battery, and lets them see you farther.\n\nVISOR shows the hollow ones and what they can hear. Drains battery.\n\nSALT drops a quiet cloud: noise dies, they lose the trail and slow.\n\nWATER drains always, faster when you rush. Empty, you stagger.\n\nGather 3 survey cores, then reach the teal beacon at the top.\n\nCaught? The night resets with scattered supplies. From Night 4 they remember your route."
	_build_overlay("FIELD MANUAL", "HOW TO SURVIVE", body, [
		{"text": "UNDERSTOOD", "action": "howto_back", "primary": true},
		{"text": "SETTINGS", "action": "settings"},
	])


func _show_settings() -> void:
	overlay_kind = "settings"
	screen = "overlay"
	var s := "Sound: %s\nReduce Motion: %s\nHigh Contrast: %s\nHaptics: %s" % [
		"ON" if meta.get_setting("sound_on") else "OFF",
		"ON" if meta.get_setting("reduce_motion") else "OFF",
		"ON" if meta.get_setting("high_contrast") else "OFF",
		"ON" if meta.get_setting("haptics") else "OFF",
	]
	var body := "Comfort options for the dunes.\n\n" + s
	_build_overlay("SETTINGS", "OPTIONS", body, [
		{"text": "SOUND · %s" % ("ON" if meta.get_setting("sound_on") else "OFF"), "action": "toggle:sound_on"},
		{"text": "REDUCE MOTION · %s" % ("ON" if meta.get_setting("reduce_motion") else "OFF"), "action": "toggle:reduce_motion"},
		{"text": "HIGH CONTRAST · %s" % ("ON" if meta.get_setting("high_contrast") else "OFF"), "action": "toggle:high_contrast"},
		{"text": "HAPTICS · %s" % ("ON" if meta.get_setting("haptics") else "OFF"), "action": "toggle:haptics"},
		{"text": "RESET PROGRESS", "action": "reset_confirm"},
		{"text": "BACK", "action": "back_previous", "primary": true},
	])


func _show_reset_confirm() -> void:
	overlay_kind = "reset_confirm"
	screen = "overlay"
	_build_overlay("CONFIRM", "RESET PROGRESS?", "This erases your night progress, statistics and how-to flag. Settings are kept.", [
		{"text": "RESET", "action": "do_reset"},
		{"text": "CANCEL", "action": "reset_cancel", "primary": true},
	])


func _show_pause() -> void:
	screen = "overlay"
	overlay_kind = "pause"
	_build_overlay("PAUSED", Data.night_of_night_name(field.night), "Zone %d/%d · %s\n\nBattery %d%% · Water %d%% · Salt %d" % [field.zone + 1, Data.ZONES_PER_NIGHT, Data.zone_name(field.night, field.zone), int(field.battery), int(field.water), field.salt], [
		{"text": "RESUME", "action": "resume", "primary": true},
		{"text": "RESTART NIGHT", "action": "restart_night"},
		{"text": "HOW TO PLAY", "action": "howto"},
		{"text": "SETTINGS", "action": "settings"},
		{"text": "RETURN TO TITLE", "action": "quit_to_title"},
	])


func _show_caught() -> void:
	screen = "overlay"
	overlay_kind = "caught"
	_build_overlay("CAUGHT", "DRAGGED INTO\nTHE SAND", "They heard you.\nThe night restarts and your supplies scatter.\n\nRetry with %d%% battery, %d%% water and %d salt." % [72, 58, Data.SALT_START], [
		{"text": "RETRY NIGHT", "action": "retry_night", "primary": true},
		{"text": "RETURN TO TITLE", "action": "quit_to_title"},
	], 0.78, true, true)


func _show_zone_clear() -> void:
	screen = "overlay"
	overlay_kind = "zone_clear"
	var body := "Zone %d/%d — %s cleared.\n\nSupplies carry forward: %d%% battery · %d%% water · %d salt." % [field.zone + 1, Data.ZONES_PER_NIGHT, Data.zone_name(field.night, field.zone), int(field.battery), int(field.water), field.salt]
	_build_overlay("NIGHT %d · %s" % [field.night, Data.night_title(field.night).to_upper()], "ZONE CLEAR", body, [
		{"text": "CONTINUE", "action": "zone_continue", "primary": true},
		{"text": "RETURN TO TITLE", "action": "quit_to_title"},
	], 0.68, false, true)


func _show_night_clear() -> void:
	screen = "overlay"
	overlay_kind = "night_clear"
	var body := "Night %d survived.\n\nThe beacon is behind you. Ahead: %s." % [field.night, Data.night_title(min(field.night + 1, Data.NIGHTS_TOTAL))]
	_build_overlay("NIGHT %d COMPLETE" % field.night, "NIGHT CLEARED", body, [
		{"text": "NEXT NIGHT" if field.night < Data.NIGHTS_TOTAL else "FINAL RECKONING", "action": "next_night", "primary": true},
		{"text": "RETURN TO TITLE", "action": "quit_to_title"},
	], 0.68, false, true)


func _show_victory() -> void:
	screen = "overlay"
	overlay_kind = "victory"
	var mins: int = int(meta.total_play_time / 60.0)
	var secs: int = int(meta.total_play_time) % 60
	var body := "You reached the silent point and walked out.\n\nThe desert keeps the rest.\n\nNights cleared: %d / %d\nCaught by the sand: %d\nSalt clouds spent: %d\nTime in the storm: %02d:%02d" % [Data.NIGHTS_TOTAL, Data.NIGHTS_TOTAL, meta.caught_total, meta.total_salt_used, mins, secs]
	_build_overlay("THE HIDDEN ONES · G06", "THE SILENT POINT", body, [
		{"text": "RETURN TO TITLE", "action": "quit_to_title", "primary": true},
		{"text": "PLAY AGAIN", "action": "play_again"},
	], 0.80, true, true)


# ------------------------------------------------------------------ actions

func _pause() -> void:
	if screen != "playing":
		return
	pause_from = "playing"
	_show_pause()


func _on_action(act: String) -> void:
	if screen != "playing" or overlay_root != null:
		return
	var ok := false
	var sname := ""
	match act:
		"lamp":
			ok = field.toggle_lamp()
			sname = "lamp" if ok else "no_power"
		"visor":
			ok = field.toggle_visor()
			sname = "visor" if ok else "no_power"
		"salt":
			ok = field.use_salt()
			sname = "salt" if ok else "no_salt"
	if sname != "":
		_play_sfx(sname)
	if ok and meta.get_setting("haptics") and OS.has_feature("mobile"):
		Input.vibrate_handheld(18)
	_refresh_hud()
	field_view.queue_redraw()


func _on_overlay_action(action: String) -> void:
	_play_sfx("click")
	if action.begins_with("toggle:"):
		var key := action.substr(7)
		meta.toggle_setting(key)
		_apply_settings()
		_show_settings()
		return
	match action:
		"start", "play_again":
			if action == "play_again":
				meta.current_night = 1
				meta.completed = false
				meta.save()
			if not meta.seen_howto:
				howto_from = "start"
				meta.mark_howto_seen()
				_show_howto()
			else:
				_start_night(meta.current_night)
		"howto":
			if screen == "overlay" and overlay_kind == "pause":
				howto_from = "pause"
			elif overlay_kind == "settings":
				howto_from = "settings"
			else:
				howto_from = "menu"
			_show_howto()
		"howto_back":
			if howto_from == "start":
				_start_night(meta.current_night)
			elif howto_from == "pause":
				_show_pause()
			elif howto_from == "settings":
				_show_settings()
			else:
				_show_menu()
		"settings":
			if overlay_kind == "pause":
				settings_from = "pause"
			elif overlay_kind == "howto":
				settings_from = "howto"
			else:
				settings_from = "menu"
			_show_settings()
		"back_previous":
			if settings_from == "pause":
				_show_pause()
			elif settings_from == "howto":
				_show_howto()
			else:
				_show_menu()
		"reset_confirm":
			_show_reset_confirm()
		"reset_cancel":
			_show_settings()
		"do_reset":
			var keep_sound: bool = meta.get_setting("sound_on")
			var keep_motion: bool = meta.get_setting("reduce_motion")
			var keep_hc: bool = meta.get_setting("high_contrast")
			var keep_hap: bool = meta.get_setting("haptics")
			meta.reset_progress()
			meta.set_setting("sound_on", keep_sound)
			meta.set_setting("reduce_motion", keep_motion)
			meta.set_setting("high_contrast", keep_hc)
			meta.set_setting("haptics", keep_hap)
			_show_menu()
		"resume":
			_close_overlay_playing()
		"restart_night":
			meta.mark_attempt()
			field.start_night(field.night)
			_close_overlay_playing()
		"retry_night":
			field.retry_night()
			_close_overlay_playing()
		"zone_continue":
			if field.mode == "zone_clear":
				field.advance_zone()
				if field.mode == "night_clear":
					meta.mark_night_cleared(field.night)
					_show_night_clear()
				else:
					_close_overlay_playing()
					_toast_event("zone")
		"next_night":
			if field.mode == "night_clear":
				var cleared_night := field.night
				if cleared_night >= Data.NIGHTS_TOTAL:
					field.mode = "victory"
					_show_victory()
				else:
					field.finish_night_cleared()
					meta.note_night_started(field.night)
					_close_overlay_playing()
		"quit_to_title":
			_show_menu()


func _toast_event(_kind: String) -> void:
	pass


func _close_overlay_playing() -> void:
	_clear_overlay()
	screen = "playing"
	overlay_kind = ""
	ui_root.visible = true
	field_view.menu_mode = false
	joystick_active = false
	joystick_vec = Vector2.ZERO
	touch_index = -1
	_refresh_hud()
	field_view.queue_redraw()


func _start_night(n: int) -> void:
	var target: int = clampi(n, 1, Data.NIGHTS_TOTAL)
	meta.mark_attempt()
	meta.note_night_started(target)
	field.start_night(target)
	_close_overlay_playing()
	if wind_player != null and meta.get_setting("sound_on") and wind_player.stream != null and not wind_player.playing:
		wind_player.play()
	_play_sfx("clear")


# ------------------------------------------------------------------ frame loop

func _process(delta: float) -> void:
	anim_time += delta
	field_view.anim_time = anim_time
	field_view.reduce_motion = meta.get_setting("reduce_motion")
	field_view.high_contrast = meta.get_setting("high_contrast")
	field_view.joystick_active = joystick_active
	field_view.joystick_origin = joystick_origin
	field_view.joystick_vec = joystick_vec
	if screen == "playing":
		var dt: float = min(delta, 0.05)
		var mv := _movement_vector()
		field.step(dt, mv)
		meta.add_time(dt)
		_consume_events()
		_refresh_hud()
		_update_audio_state()
	elif screen == "menu":
		if wind_player != null and meta.get_setting("sound_on") and wind_player.stream != null and not wind_player.playing:
			wind_player.play()
		if heart_player != null and heart_player.playing:
			heart_player.stop()
	field_view.queue_redraw()


func _movement_vector() -> Vector2:
	if joystick_active and joystick_vec.length() > 0.06:
		return joystick_vec.limit_length(1.0)
	var kb := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		kb.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		kb.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		kb.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		kb.y += 1.0
	return kb.limit_length(1.0)


func _consume_events() -> void:
	for ev in field.events:
		match str(ev):
			"core", "water", "battery", "salt_pickup":
				_play_sfx(str(ev))
			"salt":
				_play_sfx("salt")
				meta.add_salt(1)
			"hunt":
				_play_sfx("detect")
				if meta.get_setting("haptics") and OS.has_feature("mobile"):
					Input.vibrate_handheld(35)
			"caught":
				_play_sfx("caught")
				meta.record_caught()
				_show_caught()
			"zone_clear":
				_play_sfx("clear")
				_show_zone_clear()
	field.drain_events()


func _update_audio_state() -> void:
	if not meta.get_setting("sound_on"):
		return
	if wind_player != null and wind_player.stream != null and not wind_player.playing:
		wind_player.play()
	var hunting: int = field.sign_of_hunt()
	if heart_player != null and heart_player.stream != null:
		if hunting > 0:
			if not heart_player.playing:
				heart_player.play()
			heart_player.volume_db = -13.0 + min(hunting, 3) * 2.0
		elif heart_player.playing:
			heart_player.stop()


func _play_sfx(sname: String) -> void:
	if not meta.get_setting("sound_on"):
		return
	if sfx_player == null or not sfx_cache.has(sname):
		return
	sfx_player.stream = sfx_cache[sname]
	sfx_player.volume_db = -6.0
	sfx_player.play()


func _refresh_hud() -> void:
	if field == null:
		return
	night_label.text = Data.night_of_night_name(field.night)
	zone_label.text = "ZONE %d/%d · %s    CORES %d/%d" % [field.zone + 1, Data.ZONES_PER_NIGHT, Data.zone_name(field.night, field.zone).to_upper(), field.samples_collected(), Data.CORES_NEEDED]
	if field.mode == "caught":
		zone_label.text += "   ·   DRAGGED UNDER"
	meters["lamp"].set_value(field.battery / 100.0, ("ON " if field.lamp_on else "") + "%d%%" % int(field.battery), field.battery < 20.0)
	meters["sound"].set_value(field.noise / 100.0, "%d" % int(field.noise), field.noise > 55.0)
	meters["water"].set_value(field.water / 100.0, "%d%%" % int(field.water), field.water < 20.0)
	var lb: Button = action_buttons["lamp"]
	lb.text = "LAMP · ON" if field.lamp_on else "LAMP"
	lb.modulate = Color(1.0, 0.88, 0.62) if field.lamp_on else (Color(0.55, 0.52, 0.47) if field.battery <= 0.0 else Color(0.92, 0.9, 0.86))
	var vb: Button = action_buttons["visor"]
	vb.text = "VISOR · ON" if field.visor_on else "VISOR"
	vb.modulate = Color(0.65, 0.95, 1.0) if field.visor_on else (Color(0.55, 0.52, 0.47) if field.battery <= 0.0 else Color(0.88, 0.9, 0.92))
	var sb: Button = action_buttons["salt"]
	sb.text = "SALT ×%d" % field.salt
	sb.modulate = Color(0.55, 0.52, 0.47) if field.salt <= 0 else Color(0.92, 0.9, 0.86)


# ------------------------------------------------------------------ input

func _unhandled_input(event: InputEvent) -> void:
	if screen != "playing":
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if touch_index == -1:
				touch_index = event.index
				joystick_active = true
				joystick_origin = event.position
				joystick_vec = Vector2.ZERO
				field_view.joystick_active = true
				field_view.joystick_origin = joystick_origin
				field_view.joystick_vec = joystick_vec
				get_viewport().set_input_as_handled()
		elif event.index == touch_index:
			touch_index = -1
			joystick_active = false
			joystick_vec = Vector2.ZERO
			field_view.joystick_active = false
			field_view.joystick_vec = Vector2.ZERO
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if event.index == touch_index:
			joystick_vec = (event.position - joystick_origin) / 36.0
			joystick_vec = joystick_vec.limit_length(1.0)
			field_view.joystick_vec = joystick_vec
			get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ debug / test helpers

func debug_start_night(n: int, go_playing: bool = true) -> void:
	meta.current_night = clampi(n, 1, Data.NIGHTS_TOTAL)
	meta.seen_howto = true
	field.start_night(n)
	if go_playing:
		_close_overlay_playing()


func debug_show_caught() -> void:
	field.mode = "caught"
	meta.record_caught()
	_show_caught()


func debug_zone_clear(collect: bool = true) -> void:
	if collect:
		for s in field.samples:
			s["taken"] = true
		field.player = field.beacon + Vector2(0, 2)
	field.mode = "zone_clear"
	_show_zone_clear()


func debug_show_night_clear() -> void:
	field.mode = "night_clear"
	_show_night_clear()


func debug_open_howto() -> void:
	howto_from = "menu"
	_show_howto()


func debug_open_settings() -> void:
	settings_from = "menu"
	_show_settings()


func debug_open_menu() -> void:
	_show_menu()


func debug_set_save_for_tests(path: String) -> void:
	meta.save_path = path
	meta.save()
	meta.load_save()


func debug_sim(seconds: float, mv: Vector2) -> void:
	var dt := 1.0 / 30.0
	var steps := int(seconds / dt)
	for i in range(steps):
		if screen != "playing":
			break
		field.step(dt, mv)
		_consume_events()
	_refresh_hud()
	field_view.queue_redraw()