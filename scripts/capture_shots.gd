extends SceneTree
## Deterministic screenshot lane for README / store material checks.
## Run: xvfb-run -a godot --path . --rendering-driver opengl3 -s res://scripts/capture_shots.gd -- --capture

const Data = preload("res://scripts/sand_data.gd")

var main: Node
var out_dir := ""
var anim := 0.0


func _initialize() -> void:
	OS.set_environment("SANDPEOPLE_CAPTURE", "1")
	out_dir = OS.get_environment("SANDPEOPLE_SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("res://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_capture.call_deferred()


func _snap(file_name: String) -> void:
	if main != null:
		main.anim_time = anim
		main.field_view.anim_time = anim
		main._refresh_hud()
		main.field_view.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var path := out_dir.path_join(file_name)
	var err := img.save_png(path)
	print("SHOT ", path, " ", img.get_size(), " err=", err)


func _enter(night: int, zone: int, battery: float = 80.0, water: float = 70.0, salt: int = 2, noise: float = 24.0, lamp: bool = true, visor: bool = false) -> void:
	main.debug_start_night(night)
	main.field.night = night
	main.field.battery = battery
	main.field.water = water
	main.field.salt = salt
	main.field._enter_zone(zone)
	main.field.battery = battery
	main.field.water = water
	main.field.salt = salt
	main.field.noise = noise
	main.field.lamp_on = lamp
	main.field.visor_on = visor
	main.field.player = Data.START_POS


func _enemy_at(id: int, pos: Vector2, kind: String, state: String, alerted: bool = false, last: Vector2 = Vector2.ZERO) -> void:
	var e := {
		"id": id, "pos": pos, "home": pos, "kind": kind, "state": state,
		"last": last if last != Vector2.ZERO else pos, "timer": 0.0,
		"phase": float(id) * 1.3, "patrol_r": 16.0 if kind == "listener" else 30.0,
		"patrol_rate": 0.5, "base_speed": 24.0 if kind == "listener" else 32.0,
		"alerted": alerted,
	}
	main.field.enemies.append(e)


func _capture() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	main.anim_time = 2.4
	main.field_view.anim_time = 2.4
	await _snap("01-menu.png")
	main.set_process(false)

	# ---- 02: Arrival — first descent, lamp on, cores ahead
	_enter(1, 0, 78.0, 71.0, 2, 22.0, true, false)
	main.field.enemies.clear()
	main.field.samples = [
		{"pos": Vector2(160, 300), "taken": false},
		{"pos": Vector2(72, 178), "taken": false},
		{"pos": Vector2(246, 120), "taken": false},
	]
	main.field.pickups = [
		{"pos": Vector2(102, 330), "type": "water", "taken": false},
		{"pos": Vector2(232, 270), "type": "battery", "taken": false},
		{"pos": Vector2(64, 120), "type": "salt", "taken": false},
	]
	main.field.player = Vector2(160, 350)
	main.field.facing = Vector2(0, -1)
	_enemy_at(0, Vector2(78, 252), "listener", "dormant", true)
	_enemy_at(1, Vector2(252, 206), "hunter", "dormant", false)
	_enemy_at(2, Vector2(196, 70), "hunter", "dormant", false)
	anim = 3.2
	await _snap("02-arrival.png")

	# ---- 03: Heat vision — hollow returns
	_enter(1, 1, 66.0, 64.0, 2, 36.0, false, true)
	main.field.enemies.clear()
	main.field.samples = [
		{"pos": Vector2(150, 220), "taken": false},
		{"pos": Vector2(260, 150), "taken": false},
		{"pos": Vector2(70, 110), "taken": false},
	]
	main.field.pickups = [
		{"pos": Vector2(236, 300), "type": "battery", "taken": false},
		{"pos": Vector2(90, 290), "type": "water", "taken": false},
	]
	main.field.player = Vector2(154, 332)
	main.field.facing = Vector2(0.2, -1).normalized()
	_enemy_at(0, Vector2(110, 254), "listener", "dormant", true)
	_enemy_at(1, Vector2(230, 250), "hunter", "hunt", true, Vector2(154, 332))
	_enemy_at(2, Vector2(180, 130), "hunter", "dormant", false)
	anim = 4.1
	await _snap("03-heat-vision.png")

	# ---- 04: Salt cloud — smothering the noise
	_enter(2, 0, 72.0, 66.0, 1, 44.0, true, false)
	main.field.enemies.clear()
	main.field.samples = [
		{"pos": Vector2(190, 176), "taken": false},
		{"pos": Vector2(82, 128), "taken": false},
		{"pos": Vector2(244, 282), "taken": false},
	]
	main.field.pickups = [
		{"pos": Vector2(120, 288), "type": "salt", "taken": false},
		{"pos": Vector2(76, 330), "type": "water", "taken": false},
	]
	main.field.player = Vector2(156, 302)
	main.field.facing = Vector2(-0.15, -1).normalized()
	main.field.clouds = [
		{"pos": Vector2(158, 300), "r": Data.SALT_RADIUS, "t": 3.2, "ttl": Data.SALT_TTL},
		{"pos": Vector2(96, 226), "r": Data.SALT_RADIUS, "t": 8.5, "ttl": Data.SALT_TTL},
	]
	_enemy_at(0, Vector2(224, 226), "hunter", "dormant", true)
	_enemy_at(1, Vector2(70, 170), "listener", "hunt", true, Vector2(156, 302))
	_enemy_at(2, Vector2(196, 84), "hunter", "dormant", false)
	anim = 5.0
	await _snap("04-salt-cloud.png")

	# ---- 05: The Listening Ground — three zones in
	_enter(2, 2, 56.0, 49.0, 1, 68.0, true, false)
	main.field.enemies.clear()
	main.field.samples = [
		{"pos": Vector2(164, 196), "taken": false},
		{"pos": Vector2(78, 140), "taken": false},
		{"pos": Vector2(252, 126), "taken": false},
	]
	main.field.pickups = [
		{"pos": Vector2(206, 300), "type": "water", "taken": false},
		{"pos": Vector2(86, 300), "type": "battery", "taken": false},
	]
	main.field.player = Vector2(156, 336)
	main.field.facing = Vector2(-0.15, -1).normalized()
	main.field.clouds = [{"pos": Vector2(94, 270), "r": Data.SALT_RADIUS, "t": 7.0, "ttl": Data.SALT_TTL}]
	_enemy_at(0, Vector2(216, 286), "hunter", "hunt", true, Vector2(156, 336))
	_enemy_at(1, Vector2(96, 220), "listener", "dormant", true)
	_enemy_at(2, Vector2(250, 166), "hunter", "dormant", false)
	_enemy_at(3, Vector2(150, 68), "hunter", "dormant", false)
	anim = 5.8
	await _snap("05-listening-ground.png")

	# ---- 06: Hollow Pass — they remember your route (Night 4)
	_enter(4, 2, 42.0, 34.0, 1, 74.0, true, false)
	main.field.enemies.clear()
	main.field.samples = [
		{"pos": Vector2(160, 246), "taken": false},
		{"pos": Vector2(72, 196), "taken": false},
		{"pos": Vector2(250, 192), "taken": false},
	]
	main.field.pickups = [
		{"pos": Vector2(204, 330), "type": "water", "taken": false},
		{"pos": Vector2(68, 316), "type": "salt", "taken": false},
	]
	main.field.player = Vector2(160, 350)
	main.field.facing = Vector2(0.1, -1).normalized()
	main.field.clouds = [{"pos": Vector2(132, 332), "r": Data.SALT_RADIUS, "t": 9.0, "ttl": Data.SALT_TTL}]
	_enemy_at(0, Vector2(90, 286), "hunter", "hunt", true, Vector2(160, 350))
	_enemy_at(1, Vector2(236, 300), "hunter", "hunt", true, Vector2(160, 350))
	_enemy_at(2, Vector2(224, 236), "listener", "dormant", true)
	_enemy_at(3, Vector2(90, 210), "hunter", "dormant", false)
	_enemy_at(4, Vector2(160, 74), "hunter", "dormant", false)
	anim = 6.4
	await _snap("06-hollow-pass.png")

	# ---- 07: Caught card
	main.meta.caught_total = 1
	main.debug_show_caught()
	anim = 7.0
	await _snap("07-caught.png")

	# ---- 08: Night clear card
	main.debug_start_night(2)
	main.field.zone = 2
	main.field.battery = 49.0
	main.field.water = 37.0
	main.field.salt = 1
	main.debug_show_night_clear()
	anim = 7.4
	await _snap("08-night-clear.png")

	# ---- 09: The Silent Point — Night 5, final line
	_enter(5, 2, 31.0, 28.0, 1, 58.0, true, false)
	main.field.enemies.clear()
	main.field.samples = [
		{"pos": Vector2(160, 300), "taken": true},
		{"pos": Vector2(84, 216), "taken": true},
		{"pos": Vector2(160, 110), "taken": false},
	]
	main.field.pickups = [
		{"pos": Vector2(246, 330), "type": "water", "taken": false},
	]
	main.field.player = Vector2(160, 356)
	main.field.facing = Vector2(0, -1)
	main.field.clouds = [{"pos": Vector2(160, 330), "r": Data.SALT_RADIUS, "t": 11.0, "ttl": Data.SALT_TTL}]
	_enemy_at(0, Vector2(78, 280), "hunter", "hunt", true, Vector2(160, 356))
	_enemy_at(1, Vector2(248, 268), "hunter", "dormant", true)
	_enemy_at(2, Vector2(236, 154), "listener", "hunt", true, Vector2(160, 110))
	_enemy_at(3, Vector2(74, 132), "hunter", "dormant", false)
	_enemy_at(4, Vector2(160, 64), "hunter", "dormant", false)
	anim = 7.8
	await _snap("09-silent-point.png")

	# ---- 10: How to play
	main.debug_open_howto()
	anim = 8.0
	await _snap("10-howto.png")

	# ---- 11: Settings
	main.debug_open_settings()
	anim = 8.2
	await _snap("11-settings.png")

	# ---- 12: Victory
	main._clear_overlay()
	main.meta.current_night = 5
	main.meta.nights_cleared = 5
	main.meta.caught_total = 3
	main.meta.total_salt_used = 27
	main.meta.total_play_time = 914.0
	main.meta.completed = true
	main._show_victory()
	anim = 8.4
	await _snap("12-victory.png")

	var cap := "user://sand_people_capture_save.json"
	if FileAccess.file_exists(cap):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(cap))
	print("CAPTURE DONE")
	quit(0)