extends RefCounted
## Pure deterministic rules for Sand People. No scene or UI dependency.

const Data = preload("res://scripts/sand_data.gd")

var night := 1
var zone := 0
var layout_seed := 1
var rng := RandomNumberGenerator.new()
var mode := "playing"  # playing | caught | zone_clear | night_clear | victory
var time := 0.0
var player := Vector2(160.0, 396.0)
var facing := Vector2(0.0, -1.0)
var input_vec := Vector2.ZERO
var lamp_on := false
var visor_on := false
var battery := 100.0
var noise := 0.0
var water := 100.0
var salt := 2
var samples: Array = []
var pickups: Array = []
var clouds: Array = []
var enemies: Array = []
var beacon := Vector2(160.0, 26.0)
var events: Array = []
var stats := {
	"zones_cleared": 0,
	"nights_cleared": 0,
	"caught": 0,
	"salt_used": 0,
	"samples": 0,
	"steps": 0,
}
var total_time := 0.0


func start_night(n: int) -> void:
	night = clampi(n, 1, Data.NIGHTS_TOTAL)
	battery = Data.BATTERY_MAX
	water = Data.WATER_MAX
	salt = Data.SALT_START
	_enter_zone(0)


func _enter_zone(z: int) -> void:
	zone = clampi(z, 0, Data.ZONES_PER_NIGHT - 1)
	layout_seed = Data.zone_seed(night, zone)
	rng.seed = layout_seed
	mode = "playing"
	time = 0.0
	player = Data.START_POS
	facing = Vector2(0.0, -1.0)
	input_vec = Vector2.ZERO
	lamp_on = false
	visor_on = false
	noise = 0.0
	clouds.clear()
	events.clear()
	samples.clear()
	pickups.clear()
	enemies.clear()
	beacon = Data.BEACON_POS
	_build_zone()


func _build_zone() -> void:
	var used: Array = []
	# Three survey cores, one in each horizontal band, never too close to the start.
	for i in range(Data.CORES_NEEDED):
		var pos := _pick_spot(used, 24.0, 296.0, 46.0 + i * 96.0, 46.0 + i * 96.0 + 78.0, 58.0)
		used.append(pos)
		samples.append({"pos": pos, "taken": false})
	# Canteens, batteries, and one salt cache.
	for i in range(2):
		var pos := _pick_spot(used, 24.0, 296.0, 60.0, 350.0, 34.0)
		used.append(pos)
		pickups.append({"pos": pos, "type": "water", "taken": false})
	var bat_n := 2 if night <= 2 else 1
	for i in range(bat_n):
		var pos := _pick_spot(used, 24.0, 296.0, 60.0, 350.0, 34.0)
		used.append(pos)
		pickups.append({"pos": pos, "type": "battery", "taken": false})
	var pos := _pick_spot(used, 24.0, 296.0, 80.0, 340.0, 34.0)
	used.append(pos)
	pickups.append({"pos": pos, "type": "salt", "taken": false})
	# Sandmen. The last one guards the beacon approach.
	var profile := Data.sandman_profile(night)
	var count: int = 3 + int(profile["count_bonus"])
	for i in range(count):
		var is_guard := i == count - 1
		var ex_min := 28.0
		var ex_max := 292.0
		var ey_min := 28.0
		var ey_max := 96.0 if is_guard else 300.0
		if is_guard:
			ex_min = 84.0
			ex_max = 236.0
		var epos := _pick_spot(used, ex_min, ex_max, ey_min, ey_max, 30.0)
		used.append(epos)
		var kind := "hunter" if (i == 0 or is_guard or (night >= 3 and i % 2 == 0)) else "listener"
		enemies.append({
			"id": i,
			"pos": epos,
			"home": epos,
			"kind": kind,
			"state": "dormant",
			"last": epos,
			"timer": 0.0,
			"phase": rng.randf() * TAU,
			"patrol_r": 16.0 if kind == "listener" else 30.0,
			"patrol_rate": 0.5 if kind == "listener" else 0.34,
			"base_speed": 24.0 if kind == "listener" else 32.0,
			"alerted": false,
		})


func _pick_spot(used: Array, x_min: float, x_max: float, y_min: float, y_max: float, gap: float) -> Vector2:
	for attempt in range(80):
		var p := Vector2(rng.randf_range(x_min, x_max), rng.randf_range(y_min, y_max))
		if p.distance_to(Data.START_POS) < 64.0:
			continue
		var ok := true
		for q in used:
			if p.distance_to(q) < gap:
				ok = false
				break
		if ok:
			return p
	return Vector2(rng.randf_range(x_min, x_max), rng.randf_range(y_min, y_max))


func find_enemy(id: int) -> Dictionary:
	for e in enemies:
		if int(e["id"]) == id:
			return e
	return {}


func in_salt(pos: Vector2) -> bool:
	for c in clouds:
		if pos.distance_to(c["pos"]) <= float(c["r"]):
			return true
	return false


func samples_collected() -> int:
	var n := 0
	for s in samples:
		if bool(s["taken"]):
			n += 1
	return n


func cores_at_beacon() -> bool:
	return samples_collected() >= Data.CORES_NEEDED and player.distance_to(beacon) <= Data.BEACON_DIST


func hydration_factor() -> float:
	return Data.DEHYDRATED_SPEED_MULT if water <= 0.0 else 1.0


func toggle_lamp() -> bool:
	if mode != "playing":
		return false
	if not lamp_on and battery <= 0.0:
		events.append("no_power")
		return false
	lamp_on = not lamp_on
	events.append("lamp_on" if lamp_on else "lamp_off")
	return true


func toggle_visor() -> bool:
	if mode != "playing":
		return false
	if not visor_on and battery <= 0.0:
		events.append("no_power")
		return false
	visor_on = not visor_on
	events.append("visor_on" if visor_on else "visor_off")
	return true


func use_salt() -> bool:
	if mode != "playing":
		return false
	if salt <= 0:
		events.append("no_salt")
		return false
	salt -= 1
	clouds.append({"pos": player, "r": Data.SALT_RADIUS, "t": 0.0, "ttl": Data.SALT_TTL})
	noise = max(0.0, noise - 18.0)
	stats["salt_used"] = int(stats["salt_used"]) + 1
	events.append("salt")
	return true


func step(dt: float, mv: Vector2) -> void:
	if dt <= 0.0:
		return
	dt = min(dt, 0.1)
	total_time += dt
	if mode != "playing":
		return
	time += dt
	# Salt clouds age out.
	for i in range(clouds.size() - 1, -1, -1):
		clouds[i]["t"] = float(clouds[i]["t"]) + dt
		if float(clouds[i]["t"]) >= float(clouds[i]["ttl"]):
			clouds.remove_at(i)
	# Consumables.
	var prev_bat := battery
	if lamp_on:
		battery -= Data.LAMP_DRAIN * dt
	if visor_on:
		battery -= Data.VISOR_DRAIN * dt
	battery = max(0.0, battery)
	if prev_bat > 0.0 and battery <= 0.0:
		lamp_on = false
		visor_on = false
		events.append("power_out")
	if lamp_on or visor_on:
		if battery <= 0.0:
			lamp_on = false
			visor_on = false
	var speed_input := clampf(mv.length(), 0.0, 1.0)
	var drain := Data.WATER_DRAIN + (Data.WATER_MOVE_DRAIN if speed_input > 0.55 else 0.0)
	water = max(0.0, water - drain * dt)
	# Movement.
	input_vec = mv.limit_length(1.0)
	if speed_input > 0.05:
		facing = input_vec.normalized()
		player += input_vec * Data.BASE_SPEED * hydration_factor() * dt
		if player.x < Data.MARGIN:
			player.x = Data.MARGIN
		if player.x > Data.WORLD_W - Data.MARGIN:
			player.x = Data.WORLD_W - Data.MARGIN
		if player.y < Data.MARGIN + 6.0:
			player.y = Data.MARGIN + 6.0
		if player.y > Data.WORLD_H - Data.MARGIN:
			player.y = Data.WORLD_H - Data.MARGIN
		stats["steps"] = int(stats["steps"]) + 1
	# Noise: fast steps ring out, slow steps whisper, stopping decays, salt smothers.
	var in_cloud := in_salt(player)
	if speed_input > 0.06:
		var gain := (20.0 + 34.0 * speed_input) * (1.2 if water <= 0.0 else 1.0)
		noise += gain * dt
	else:
		noise -= 30.0 * dt
	if in_cloud:
		noise -= 46.0 * dt
	noise = clampf(noise, 0.0, Data.NOISE_MAX)
	# Pickups and cores.
	for s in samples:
		if not bool(s["taken"]) and player.distance_to(s["pos"]) <= Data.CORE_PICKUP_DIST:
			s["taken"] = true
			stats["samples"] = int(stats["samples"]) + 1
			events.append("core")
	for pk in pickups:
		if bool(pk["taken"]):
			continue
		if player.distance_to(pk["pos"]) <= 12.0:
			pk["taken"] = true
			match str(pk["type"]):
				"water":
					water = min(Data.WATER_MAX, water + 28.0)
					events.append("water")
				"battery":
					battery = min(Data.BATTERY_MAX, battery + 30.0)
					events.append("battery")
				"salt":
					salt = min(Data.SALT_MAX, salt + 1)
					events.append("salt_pickup")
	_step_enemies(dt)
	if mode == "playing" and cores_at_beacon():
		mode = "zone_clear"
		events.append("zone_clear")


func _step_enemies(dt: float) -> void:
	var profile := Data.sandman_profile(night)
	var speed_mult := float(profile["speed_mult"])
	var hear_profile := float(profile["hear_mult"])
	var sight_profile := float(profile["sight_mult"])
	var player_in_salt := in_salt(player)
	var hear_mult := Data.SALT_HEAR_MULT if player_in_salt else 1.0
	var hear_r := (Data.HEAR_BASE + noise * Data.HEAR_PER_NOISE) * hear_mult * hear_profile
	var sight_r := (Data.LAMP_SIGHT if lamp_on else Data.DARK_SIGHT) * sight_profile
	if lamp_on and player_in_salt:
		sight_r *= 0.65
	for e in enemies:
		var pos: Vector2 = e["pos"]
		var dist: float = pos.distance_to(player)
		var salt_here := in_salt(pos)
		var can_hear: bool = noise > 10.0 and dist <= hear_r
		var can_see: bool = dist <= sight_r
		if can_hear or can_see:
			if e["state"] != "hunt":
				e["state"] = "hunt"
				e["timer"] = 0.0
				e["alerted"] = true
				events.append("hunt")
			e["last"] = player
			e["timer"] = 0.0
		elif e["state"] == "hunt":
			e["timer"] = float(e["timer"]) + dt
			if float(e["timer"]) > Data.LOSE_TRACK_TIME:
				e["state"] = "dormant"
				e["timer"] = 0.0
				events.append("lost")
		# Movement.
		var spd: float = float(e["base_speed"]) * speed_mult
		if salt_here:
			spd *= 0.38
		if e["state"] == "hunt":
			var target: Vector2 = e["last"]
			if dist <= hear_r or dist <= sight_r:
				target = player
			var delta: Vector2 = target - pos
			if delta.length() > 3.0:
				pos += delta.normalized() * spd * 1.05 * dt
		else:
			e["phase"] = float(e["phase"]) + float(e["patrol_rate"]) * dt
			var center: Vector2 = e["home"]
			var pr: float = e["patrol_r"]
			var target2 := center + Vector2(cos(float(e["phase"])), sin(float(e["phase"]) * 0.73)) * pr
			var delta2: Vector2 = target2 - pos
			if delta2.length() > 1.5:
				pos += delta2.normalized() * spd * 0.36 * dt
		pos.x = clampf(pos.x, 12.0, Data.WORLD_W - 12.0)
		pos.y = clampf(pos.y, 12.0, Data.WORLD_H - 12.0)
		e["pos"] = pos
		if mode == "playing" and pos.distance_to(player) <= Data.CATCH_DIST:
			mode = "caught"
			stats["caught"] = int(stats["caught"]) + 1
			events.append("caught")
			return


func advance_zone() -> void:
	if mode != "zone_clear":
		return
	stats["zones_cleared"] = int(stats["zones_cleared"]) + 1
	if zone < Data.ZONES_PER_NIGHT - 1:
		_enter_zone(zone + 1)
	else:
		mode = "night_clear"
		events.append("night_clear")


func next_night() -> bool:
	if mode != "night_clear":
		return false
	if night >= Data.NIGHTS_TOTAL:
		mode = "victory"
		events.append("victory")
		return false
	night += 1
	battery = Data.BATTERY_MAX
	water = Data.WATER_MAX
	salt = Data.SALT_START
	_enter_zone(0)
	return true


func retry_night() -> void:
	# Caught once: the night restarts and supplies are lost.
	battery = 72.0
	water = 58.0
	salt = Data.SALT_START
	_enter_zone(0)


func finish_night_cleared() -> bool:
	# Called by the shell when a night clear card is confirmed.
	stats["nights_cleared"] = int(stats["nights_cleared"]) + 1
	if night >= Data.NIGHTS_TOTAL:
		mode = "victory"
		events.append("victory")
		return false
	night += 1
	battery = Data.BATTERY_MAX
	water = Data.WATER_MAX
	salt = Data.SALT_START
	_enter_zone(0)
	return true


func sign_of_hunt() -> int:
	var n := 0
	for e in enemies:
		if e["state"] == "hunt":
			n += 1
	return n


func active_cloud_count() -> int:
	return clouds.size()


func drain_events() -> void:
	events.clear()


func state_summary() -> Dictionary:
	return {
		"night": night,
		"zone": zone,
		"mode": mode,
		"battery": battery,
		"noise": noise,
		"water": water,
		"salt": salt,
		"cores": samples_collected(),
		"in_salt": in_salt(player),
		"lamp": lamp_on,
		"visor": visor_on,
		"hunting": sign_of_hunt(),
	}