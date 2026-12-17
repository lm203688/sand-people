extends SceneTree
## Integration tests driving the real Main scene: overlays, HUD, buttons,
## touch joystick, zone/night/caught flow, settings, save persistence.

const Data = preload("res://scripts/sand_data.gd")

var main: Node
var checks := 0
var fails := 0


func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		printerr("FAIL: " + msg)


func _wait(frames: int = 2) -> void:
	for i in range(frames):
		await process_frame


func _find_button(root: Node, text_part: String) -> Button:
	if root is Button and (root as Button).text.to_upper().contains(text_part.to_upper()):
		return root
	for c in root.get_children():
		var r := _find_button(c, text_part)
		if r != null:
			return r
	return null


func _press(text_part: String) -> bool:
	var b := _find_button(main.overlay_root, text_part) if main.overlay_root != null else null
	ok(b != null, "overlay button exists: " + text_part)
	if b == null:
		return false
	b.pressed.emit()
	await _wait(2)
	return true


func _initialize() -> void:
	OS.set_environment("SANDPEOPLE_TEST", "1")
	_cleanup_save()
	_run.call_deferred()


func _cleanup_save() -> void:
	var p := "user://sand_people_test_save.json"
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _all_labels(root: Node) -> Array:
	var out: Array = []
	if root is Label:
		out.append((root as Label).text)
	for c in root.get_children():
		out.append_array(_all_labels(c))
	return out


func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await _wait(4)
	# --- Menu first boot
	ok(main.screen == "menu", "boot lands on menu")
	ok(main.overlay_kind == "menu", "menu overlay built")
	ok(main.overlay_root != null, "menu overlay root exists")
	ok(main.field_view.menu_mode == true, "field view in menu mode")
	var labels := _all_labels(main.overlay_root)
	var joined := "\n".join(labels)
	ok(joined.contains("SAND"), "menu shows title")
	ok(joined.contains("PEOPLE"), "menu shows title line 2")
	ok(joined.contains("FIVE NIGHTS") or joined.contains("DO NOT LET"), "menu shows pitch")
	ok(main.meta.current_night == 1, "fresh meta night 1")
	ok(main.meta.attempts == 0, "fresh meta attempts 0")
	ok(main.field_view.size.x > 300.0, "field view sized to viewport")
	# --- Start: first-time how-to appears before play
	var begin_btn := _find_button(main.overlay_root, "BEGIN DESCENT")
	ok(begin_btn != null, "begin button on fresh menu")
	if begin_btn != null:
		begin_btn.pressed.emit()
		await _wait(3)
	ok(main.overlay_kind == "howto", "first run opens how to play")
	ok(main.meta.seen_howto == true, "howto marked seen")
	var howto_text := "\n".join(_all_labels(main.overlay_root))
	ok(howto_text.contains("Drag anywhere"), "howto mentions movement")
	ok(howto_text.contains("LAMP"), "howto mentions lamp")
	ok(howto_text.contains("VISOR"), "howto mentions visor")
	ok(howto_text.contains("SALT"), "howto mentions salt")
	ok(howto_text.contains("WATER"), "howto mentions water")
	await _press("UNDERSTOOD")
	ok(main.screen == "playing", "understood starts the night")
	ok(main.overlay_root == null, "overlay cleared in play")
	ok(main.field_view.menu_mode == false, "field view in play mode")
	ok(main.field.night == 1 and main.field.zone == 0, "night 1 zone 0 started")
	ok(main.meta.attempts == 1, "attempt recorded")
	await _wait(3)
	# --- HUD
	ok(main.night_label.text == "NIGHT 1 · ARRIVAL", "night label")
	ok(main.zone_label.text.contains("ZONE 1/3"), "zone label")
	ok(main.zone_label.text.contains("CORES 0/3"), "cores label")
	ok(main.meters.has("lamp") and main.meters.has("sound") and main.meters.has("water"), "three meters")
	ok(main.action_buttons.size() == 3, "three action buttons")
	ok(main.action_buttons["lamp"].text == "LAMP", "lamp button text")
	ok(main.action_buttons["salt"].text == "SALT ×2", "salt button text")
	var vp: Vector2 = main.get_viewport().get_visible_rect().size
	for key in ["lamp", "visor", "salt"]:
		var b: Button = main.action_buttons[key]
		ok(b.position.x >= 0.0 and b.position.x + b.size.x <= vp.x + 0.5, "button in viewport x: " + key)
		ok(b.position.y + b.size.y <= vp.y + 0.5, "button in viewport y: " + key)
	ok(main.pause_btn.position.x + main.pause_btn.size.x <= vp.x + 0.5, "pause button in viewport")
	# --- Action buttons
	var lamp_btn: Button = main.action_buttons["lamp"]
	lamp_btn.pressed.emit()
	await _wait(2)
	ok(main.field.lamp_on, "lamp button turns lamp on")
	ok(lamp_btn.text == "LAMP · ON", "lamp button reflects state")
	ok(main.meters["lamp"].readout.contains("ON"), "lamp meter shows ON")
	var b0: float = main.field.battery
	await _wait(20)
	ok(main.field.battery < b0, "lamp drains battery while playing")
	lamp_btn.pressed.emit()
	await _wait(2)
	ok(not main.field.lamp_on, "lamp button turns lamp off")
	var visor_btn: Button = main.action_buttons["visor"]
	visor_btn.pressed.emit()
	await _wait(2)
	ok(main.field.visor_on, "visor button toggles on")
	ok(visor_btn.text == "VISOR · ON", "visor button text on")
	await _wait(3)
	ok(main.field_view._palette() == Data.HEAT_PALETTE, "heat palette active when visor on")
	visor_btn.pressed.emit()
	await _wait(2)
	ok(not main.field.visor_on, "visor off")
	ok(main.field_view._palette() == Data.PALETTE, "normal palette restored")
	var salt_btn: Button = main.action_buttons["salt"]
	salt_btn.pressed.emit()
	await _wait(2)
	ok(main.field.clouds.size() == 1, "salt button places cloud")
	ok(main.field.salt == 1, "salt decremented by button")
	ok(salt_btn.text == "SALT ×1", "salt button text updates")
	ok(main.meta.total_salt_used == 1, "meta salt count updated")
	salt_btn.pressed.emit()
	await _wait(2)
	salt_btn.pressed.emit()
	await _wait(2)
	ok(main.field.salt == 0 and main.field.clouds.size() == 2, "salt button exhausted safely")
	ok(salt_btn.text == "SALT ×0", "salt zero text")
	# Battery empty blocks lamp.
	main.field.battery = 0.0
	main.field.lamp_on = false
	lamp_btn.pressed.emit()
	await _wait(2)
	ok(not main.field.lamp_on, "empty battery blocks lamp button")
	main.field.battery = 90.0
	# --- Touch joystick
	var origin := Vector2(180, 320)
	var ev_down := InputEventScreenTouch.new()
	ev_down.index = 1
	ev_down.position = origin
	ev_down.pressed = true
	main._unhandled_input(ev_down)
	ok(main.joystick_active, "touch starts joystick")
	ok(main.touch_index == 1, "touch index tracked")
	ok(main.field_view.joystick_active, "field view sees joystick")
	var ev_drag := InputEventScreenDrag.new()
	ev_drag.index = 1
	ev_drag.position = origin + Vector2(36, -36)
	main._unhandled_input(ev_drag)
	ok(main.joystick_vec.x > 0.6 and main.joystick_vec.y < -0.6, "drag sets joystick vector")
	ok(main._movement_vector().x > 0.6, "movement vector follows joystick")
	var p_before: Vector2 = main.field.player
	main.debug_sim(0.4, main._movement_vector())
	ok(main.field.player.x > p_before.x and main.field.player.y < p_before.y, "joystick moves player NE")
	var ev_up := InputEventScreenTouch.new()
	ev_up.index = 1
	ev_up.position = origin
	ev_up.pressed = false
	main._unhandled_input(ev_up)
	ok(not main.joystick_active, "touch release stops joystick")
	ok(main.joystick_vec == Vector2.ZERO, "joystick vector reset")
	# Input is ignored while an overlay is open.
	main.debug_start_night(1)
	main.field.player = Data.START_POS
	main.field.noise = 0.0
	main._on_action("lamp")
	ok(main.field.lamp_on, "direct action works")
	main._pause()
	await _wait(2)
	ok(main.overlay_kind == "pause", "pause opens overlay")
	ok(main.screen == "overlay", "screen is overlay while paused")
	var was_lamp: bool = main.field.lamp_on
	main._on_action("lamp")
	ok(main.field.lamp_on == was_lamp, "actions ignored while paused")
	var paused_time: float = main.field.time
	await _wait(10)
	ok(main.field.time == paused_time, "simulation frozen while paused")
	# --- Pause -> settings -> toggle -> back
	await _press("SETTINGS")
	ok(main.overlay_kind == "settings", "settings from pause")
	await _press("HIGH CONTRAST · OFF")
	ok(main.meta.get_setting("high_contrast") == true, "high contrast toggled on")
	ok(main.overlay_kind == "settings", "settings rebuilds after toggle")
	await _press("BACK")
	ok(main.overlay_kind == "pause", "settings back to pause")
	await _press("HOW TO PLAY")
	ok(main.overlay_kind == "howto", "howto from pause")
	await _press("UNDERSTOOD")
	ok(main.overlay_kind == "pause", "howto returns to pause")
	await _press("RESUME")
	ok(main.screen == "playing" and main.overlay_root == null, "resume closes pause")
	ok(main.field_view.high_contrast == true, "high contrast applied to view")
	# --- Pickup & core flow through the real HUD
	main.debug_start_night(1)
	main.field.enemies.clear()
	main.field.pickups.clear()
	main.field.player = main.field.samples[0]["pos"]
	main.debug_sim(0.1, Vector2.ZERO)
	ok(main.field.samples_collected() == 1, "core collected in real scene")
	ok(main.zone_label.text.contains("CORES 1/3"), "HUD updates cores")
	main.field.player = main.field.samples[1]["pos"]
	main.debug_sim(0.1, Vector2.ZERO)
	main.field.player = main.field.samples[2]["pos"]
	main.debug_sim(0.1, Vector2.ZERO)
	ok(main.field.samples_collected() == 3, "all cores collected")
	main.field.player = main.field.beacon
	main.debug_sim(0.05, Vector2.ZERO)
	ok(main.screen == "overlay" and main.overlay_kind == "zone_clear", "zone clear overlay after beacon")
	ok(main.overlay_root != null, "zone clear overlay rendered")
	var zc_text := "\n".join(_all_labels(main.overlay_root))
	ok(zc_text.contains("ZONE CLEAR"), "zone clear title")
	ok(zc_text.contains("Salt Flat"), "zone clear names zone")
	# Flash screenshots-friendly states: heat vision & salt before continuing.
	main.debug_start_night(1)
	main.field.visor_on = true
	main.field.use_salt()
	main.field.noise = 62.0
	main.field_view.queue_redraw()
	await _wait(3)
	main._refresh_hud()
	ok(main.field_view._palette() == Data.HEAT_PALETTE, "heat view renders")
	# Walk zones 1..3 with UI continue.
	main.debug_start_night(1)
	main.field.enemies.clear()
	main.field.pickups.clear()
	for s in main.field.samples:
		s["taken"] = true
	main.field.player = main.field.beacon
	main.debug_sim(0.05, Vector2.ZERO)
	ok(main.overlay_kind == "zone_clear", "zone 1 clear")
	await _press("CONTINUE")
	ok(main.field.zone == 1 and main.screen == "playing", "continue to zone 2")
	main.field.enemies.clear()
	main.field.pickups.clear()
	for s in main.field.samples:
		s["taken"] = true
	main.field.player = main.field.beacon
	main.debug_sim(0.05, Vector2.ZERO)
	ok(main.overlay_kind == "zone_clear", "zone 2 clear")
	ok(main.overlay_root != null and "\n".join(_all_labels(main.overlay_root)).contains("Survey Camp"), "zone 2 card names Survey Camp")
	await _press("CONTINUE")
	ok(main.field.zone == 2 and main.screen == "playing", "continue to zone 3")
	main.field.enemies.clear()
	main.field.pickups.clear()
	for s in main.field.samples:
		s["taken"] = true
	main.field.player = main.field.beacon
	main.debug_sim(0.05, Vector2.ZERO)
	ok(main.overlay_kind == "zone_clear", "zone 3 clear")
	await _press("CONTINUE")
	ok(main.overlay_kind == "night_clear", "night clear card")
	ok(main.meta.nights_cleared == 1, "meta night cleared recorded")
	ok(main.meta.current_night == 2, "meta unlock night 2")
	var ncl := "\n".join(_all_labels(main.overlay_root))
	ok(ncl.contains("NIGHT CLEARED"), "night clear title")
	await _press("NEXT NIGHT")
	ok(main.screen == "playing", "next night starts")
	ok(main.field.night == 2 and main.field.zone == 0, "night 2 zone 1 active")
	ok(main.field.battery > 99.0 and main.field.water > 99.0, "night 2 refilled")
	ok(main.night_label.text == "NIGHT 2 · THE LISTENING GROUND", "night 2 label")
	# --- Caught -> retry night
	main.field.enemies.clear()
	main.field.noise = 80.0
	main.field.lamp_on = true
	var e := {"id": 0, "pos": main.field.player + Vector2(0, -40), "home": main.field.player, "kind": "hunter", "state": "hunt", "last": main.field.player, "timer": 0.0, "phase": 0.0, "patrol_r": 0.0, "patrol_rate": 0.0, "base_speed": 60.0, "alerted": true}
	main.field.enemies.append(e)
	main.debug_sim(0.5, Vector2.ZERO)
	ok(main.screen == "overlay" and main.overlay_kind == "caught", "caught opens overlay")
	ok(main.meta.caught_total == 1, "meta caught recorded once")
	var ct := "\n".join(_all_labels(main.overlay_root))
	ok(ct.contains("DRAGGED INTO"), "caught card title")
	await _press("RETRY NIGHT")
	ok(main.screen == "playing", "retry closes overlay")
	ok(main.field.night == 2 and main.field.zone == 0, "retry restarts the night")
	ok(abs(main.field.battery - 72.0) < 0.5 and abs(main.field.water - 58.0) < 0.5, "retry starts with reduced supplies")
	ok(main.field.salt == 2, "retry salt reset")
	# --- Pause paths: restart, howto, title
	main._pause()
	await _wait(2)
	await _press("RESTART NIGHT")
	ok(main.screen == "playing" and main.field.zone == 0, "restart night button")
	ok(main.meta.attempts >= 2, "restart increments attempts")
	main._pause()
	await _wait(2)
	await _press("RETURN TO TITLE")
	ok(main.screen == "menu" and main.overlay_kind == "menu", "return to title")
	ok(main.field_view.menu_mode == true, "menu art restored")
	ok(_find_button(main.overlay_root, "CONTINUE · NIGHT 2") != null, "menu offers continue at night 2")
	# --- Menu settings, reset flow
	await _press("SETTINGS")
	ok(main.overlay_kind == "settings", "settings from menu")
	await _press("SOUND · ON")
	ok(main.meta.get_setting("sound_on") == false, "sound toggled off")
	await _press("RESET PROGRESS")
	ok(main.overlay_kind == "reset_confirm", "reset confirmation shown")
	await _press("CANCEL")
	ok(main.overlay_kind == "settings", "reset cancelled back to settings")
	await _press("SOUND · OFF")
	ok(main.meta.get_setting("sound_on") == true, "sound toggled back on")
	await _press("RESET PROGRESS")
	await _press("RESET")
	ok(main.overlay_kind == "menu", "reset returns to menu")
	ok(main.meta.current_night == 1 and main.meta.caught_total == 0, "progress reset")
	ok(main.meta.get_setting("high_contrast") == true, "settings survive progress reset")
	ok(_find_button(main.overlay_root, "BEGIN DESCENT") != null, "menu fresh again")
	# Howto from menu (no auto-start now that howto flag was reset? directly shows)
	await _press("HOW TO PLAY")
	ok(main.overlay_kind == "howto", "howto from menu")
	await _press("UNDERSTOOD")
	ok(main.overlay_kind == "menu", "howto returns to menu when opened there")
	# --- Full 5-night victory path
	for n in range(1, 6):
		main.debug_start_night(n)
		ok(main.field.night == n, "debug start night %d" % n)
		for z in range(3):
			main.field.enemies.clear()
			main.field.pickups.clear()
			for s in main.field.samples:
				s["taken"] = true
			main.field.player = main.field.beacon
			main.debug_sim(0.05, Vector2.ZERO)
			ok(main.overlay_kind == "zone_clear", "night %d zone %d clear card" % [n, z])
			await _press("CONTINUE")
		ok(main.overlay_kind == "night_clear", "night %d clear card" % n)
		if n < 5:
			await _press("NEXT NIGHT")
			ok(main.screen == "playing" and main.field.night == n + 1, "advance to night %d" % (n + 1))
		else:
			await _press("FINAL RECKONING")
			ok(main.overlay_kind == "victory", "victory card after night 5")
			ok(main.meta.completed == true, "meta completed flag")
	var vt := "\n".join(_all_labels(main.overlay_root))
	ok(vt.contains("THE SILENT POINT"), "victory title")
	ok(vt.contains("Nights cleared: 5 / 5"), "victory stats")
	ok(vt.contains("Caught by the sand"), "victory caught stat")
	ok(main.meta.save_path == "user://sand_people_test_save.json", "test save path active")
	await _press("PLAY AGAIN")
	ok(main.screen == "playing" and main.field.night == 1, "play again starts night 1")
	# --- Persistence on a fresh scene
	main.queue_free()
	await _wait(3)
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await _wait(4)
	ok(main.screen == "menu", "fresh boot menu")
	ok(main.meta.nights_cleared >= 5, "nights cleared persisted")
	ok(main.meta.current_night == 1 and main.meta.completed == false, "play again reset current run")
	ok(_find_button(main.overlay_root, "CONTINUE · NIGHT 1") != null, "menu offers continue after play again")
	ok(main.meta.seen_howto == true, "howto flag persisted")
	# Debug overlay helpers render.
	main.debug_open_howto()
	await _wait(2)
	ok(main.overlay_kind == "howto", "debug howto")
	main.debug_open_settings()
	await _wait(2)
	ok(main.overlay_kind == "settings", "debug settings")
	main.debug_open_menu()
	await _wait(2)
	ok(main.overlay_kind == "menu", "debug menu")
	await _wait(2)
	_cleanup_save()
	main.queue_free()
	print("PLAYTHROUGH %s : %d checks" % ["PASS" if fails == 0 else "FAIL", checks])
	quit(1 if fails > 0 else 0)