extends SceneTree
## Headless pure-rules tests for Sand People.

const Data = preload("res://scripts/sand_data.gd")
const FieldState = preload("res://scripts/field_state.gd")
const MetaState = preload("res://scripts/meta_state.gd")

var checks := 0
var fails := 0


func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		printerr("FAIL: " + msg)


func near(a: float, b: float, eps: float = 0.001) -> bool:
	return abs(a - b) <= eps


func _sim(f, seconds: float, mv: Vector2) -> void:
	var dt := 0.05
	var steps := int(round(seconds / dt))
	for i in range(steps):
		f.step(dt, mv)


func _initialize() -> void:
	_test_data()
	_test_start_and_layout()
	_test_movement_resources()
	_test_lamp_visor()
	_test_noise_salt()
	_test_pickups()
	_test_cores_and_progression()
	_test_sandmen()
	_test_learning_nights()
	_test_determinism()
	_test_meta()
	print("RULES %s : %d checks" % ["PASS" if fails == 0 else "FAIL", checks])
	quit(1 if fails > 0 else 0)


func _test_data() -> void:
	ok(Data.NIGHTS.size() == 5, "five nights defined")
	ok(Data.NIGHTS_TOTAL == 5, "nights total constant")
	ok(Data.ZONES_PER_NIGHT == 3, "zones per night")
	ok(Data.CORES_NEEDED == 3, "cores needed")
	ok(Data.TITLE.begins_with("Hidden Ones"), "title")
	ok(Data.SAVE_VERSION == 1, "save version")
	for n in range(1, 6):
		var cfg := Data.night_config(n)
		ok(cfg.has("name") and str(cfg["name"]) != "", "night name %d" % n)
		ok(cfg.has("zones") and (cfg["zones"] as Array).size() == 3, "night zones %d" % n)
		ok(cfg.has("tagline") and str(cfg["tagline"]) != "", "tagline %d" % n)
		ok(Data.night_wind(n) >= 1.0, "wind %d" % n)
		ok(Data.night_title(n) == str(cfg["name"]), "night title %d" % n)
		ok(Data.night_of_night_name(n).contains("NIGHT %d" % n), "night label %d" % n)
		for z in range(3):
			ok(Data.zone_name(n, z) != "", "zone name %d/%d" % [n, z])
			ok(Data.zone_config(n, z).has("objective"), "zone objective %d/%d" % [n, z])
	ok(Data.zone_seed(1, 0) != Data.zone_seed(1, 1), "zone seeds differ")
	ok(Data.zone_seed(1, 0) != Data.zone_seed(2, 0), "night seeds differ")
	ok(Data.sandman_profile(1)["count_bonus"] == 0, "night1 bonus 0")
	ok(Data.sandman_profile(3)["count_bonus"] == 1, "night3 bonus 1")
	ok(Data.sandman_profile(4)["speed_mult"] == 1.15, "night4 speed mult")
	ok(Data.sandman_profile(4)["hear_mult"] == 1.18, "night4 hear mult")
	ok(Data.sandman_profile(4)["sight_mult"] == 1.10, "night4 sight mult")
	ok(Data.sandman_profile(5)["speed_mult"] == 1.15, "night5 speed mult")
	for k in ["bg", "sand", "fog", "player", "lamp", "salt", "core", "beacon", "danger", "sandman"]:
		ok(Data.PALETTE.has(k), "palette has %s" % k)
		ok(Data.HEAT_PALETTE.has(k), "heat palette has %s" % k)
	ok(Data.PALETTE["sandman"] != Data.HEAT_PALETTE["sandman"], "sandman colour changes in heat vision")
	ok(Data.BEACON_POS.y < Data.START_POS.y, "beacon is north of start")


func _test_start_and_layout() -> void:
	var f := FieldState.new()
	f.start_night(1)
	ok(f.night == 1 and f.zone == 0, "start night 1 zone 0")
	ok(f.mode == "playing", "start mode playing")
	ok(f.player == Data.START_POS, "start position")
	ok(f.lamp_on == false and f.visor_on == false, "lamp/visor off")
	ok(near(f.battery, 100.0) and near(f.water, 100.0), "starting supplies")
	ok(f.salt == Data.SALT_START, "starting salt")
	ok(f.samples.size() == 3, "three cores in zone")
	ok(f.samples_collected() == 0, "cores start untaken")
	ok(f.pickups.size() == 5, "night 1 pickups count (2 water + 2 battery + salt)")
	ok(f.enemies.size() == 3, "night 1 enemy count")
	ok(f.beacon == Data.BEACON_POS, "beacon pos")
	var types := {}
	for pk in f.pickups:
		types[pk["type"]] = int(types.get(pk["type"], 0)) + 1
		ok(not pk["taken"], "pickup untaken")
		ok(pk["pos"].x >= 24.0 and pk["pos"].x <= 296.0, "pickup x inside field")
		ok(pk["pos"].y >= 60.0 and pk["pos"].y <= 350.0, "pickup y inside field")
		ok(pk["pos"].distance_to(Data.START_POS) >= 64.0, "pickup not on start")
	ok(types.get("water", 0) == 2 and types.get("battery", 0) == 2 and types.get("salt", 0) == 1, "pickup types")
	for s in f.samples:
		ok(s["pos"].distance_to(Data.START_POS) >= 64.0, "core not on start")
		ok(s["pos"].x >= 24.0 and s["pos"].x <= 296.0, "core x bounds")
		ok(s["pos"].y >= 46.0 and s["pos"].y <= 316.0, "core y bounds")
	for e in f.enemies:
		ok(e["pos"].distance_to(Data.START_POS) >= 64.0, "enemy not on start")
		ok(e["state"] == "dormant", "enemy dormant at start")
		ok(e["kind"] in ["listener", "hunter"], "enemy kind")
		ok(e["alerted"] == false, "enemy not alerted at start")
	var last_e = f.enemies[f.enemies.size() - 1]
	ok(last_e["pos"].y <= 96.0, "last enemy guards beacon approach")
	ok(last_e["pos"].x >= 84.0 and last_e["pos"].x <= 236.0, "guard x band")
	ok(last_e["kind"] == "hunter", "guard is hunter")
	# Night 2 battery pickups count 2 as well; night 3+ only one battery.
	var f2 := FieldState.new()
	f2.start_night(3)
	var bat := 0
	for pk in f2.pickups:
		if pk["type"] == "battery":
			bat += 1
	ok(bat == 1, "night 3 has one battery pickup")
	ok(f2.enemies.size() == 4, "night 3 enemy count 4")
	f2.start_night(4)
	ok(f2.enemies.size() == 4, "night 4 enemy count 4")
	f2.start_night(5)
	ok(f2.enemies.size() == 4, "night 5 enemy count 4")


func _test_movement_resources() -> void:
	var f := FieldState.new()
	f.start_night(1)
	var p0 := f.player
	_sim(f, 0.5, Vector2(0, -1))
	ok(near(f.player.y, p0.y - 30.0, 0.01), "full speed moves 60px/s north")
	ok(near(f.player.x, p0.x, 0.01), "x unchanged")
	ok(near(f.water, 100.0 - 1.05 * 0.5, 0.02), "moving water drain")
	ok(f.noise > 20.0, "moving builds noise")
	ok(int(f.stats["steps"]) >= 1, "step counted")
	ok(f.facing == Vector2(0, -1), "facing follows input")
	# Slow sneaking is quieter and uses base water drain.
	var f2 := FieldState.new()
	f2.start_night(1)
	_sim(f2, 0.5, Vector2(0, -0.4))
	ok(near(f2.player.y, f2.player.y, 0.01), "sanity")
	ok(f2.player.y < Data.START_POS.y, "slow input still moves")
	ok(near(f2.water, 100.0 - 0.25, 0.01), "slow water drain base only")
	ok(f2.noise < f.noise, "slow input quieter than fast")
	# Stopping decays noise.
	var n_before := f2.noise
	_sim(f2, 0.3, Vector2.ZERO)
	ok(f2.noise < n_before, "stopping decays noise")
	ok(near(f2.noise, max(0.0, n_before - 9.0), 0.05), "noise decay rate 30/s")
	# Bounds clamp.
	var f3 := FieldState.new()
	f3.start_night(1)
	f3.player = Vector2(12, 12)
	_sim(f3, 0.5, Vector2(-1, -1))
	ok(near(f3.player.x, Data.MARGIN, 0.01), "x clamped to left margin")
	ok(near(f3.player.y, Data.MARGIN + 6.0, 0.01), "y clamped to top margin")
	f3.player = Vector2(305, 405)
	_sim(f3, 0.5, Vector2(1, 1))
	ok(near(f3.player.x, Data.WORLD_W - Data.MARGIN, 0.01), "x clamped right")
	ok(near(f3.player.y, Data.WORLD_H - Data.MARGIN, 0.01), "y clamped bottom")
	# Zero dt ignored, negative ignored, large dt clamps to 0.1.
	var before := f3.total_time
	f3.step(0.0, Vector2(1, 0))
	f3.step(-1.0, Vector2(1, 0))
	ok(near(f3.total_time, before, 0.0001), "non-positive dt ignored")
	var py := f3.player.y
	f3.player = Vector2(160, 200)
	f3.step(2.0, Vector2(0, -1))
	ok(near(f3.player.y, 200.0 - 6.0, 0.01), "dt clamped to 0.1s (6px)")
	ok(py > 0.0, "sanity")
	# Water cap and dehydration.
	var f4 := FieldState.new()
	f4.start_night(1)
	f4.water = 0.1
	_sim(f4, 1.0, Vector2(0, -1))
	ok(f4.water == 0.0, "water floors at zero")
	ok(near(f4.hydration_factor(), 0.55), "dehydrated speed factor")
	var pstart := f4.player
	_sim(f4, 0.5, Vector2(0, -1))
	ok(near(pstart.y - f4.player.y, 60.0 * 0.55 * 0.5, 0.02), "dehydrated movement slower")
	# Noise clamped at max.
	var f5 := FieldState.new()
	f5.start_night(1)
	f5.noise = 99.5
	_sim(f5, 0.5, Vector2(1, 0))
	ok(f5.noise <= 100.0, "noise clamped to 100")
	ok(f5.noise >= 99.5, "noise stays high")


func _test_lamp_visor() -> void:
	var f := FieldState.new()
	f.start_night(1)
	var b0 := f.battery
	ok(f.toggle_lamp() == true, "lamp toggles on")
	ok(f.lamp_on, "lamp on state")
	ok(f.events.has("lamp_on"), "lamp_on event")
	f.events.clear()
	_sim(f, 1.0, Vector2.ZERO)
	ok(near(f.battery, b0 - Data.LAMP_DRAIN, 0.02), "lamp drains battery 1.5/s")
	ok(f.toggle_lamp() == true and f.lamp_on == false, "lamp toggles off")
	_sim(f, 1.0, Vector2.ZERO)
	var b1 := f.battery
	_sim(f, 0.5, Vector2.ZERO)
	ok(near(f.battery, b1, 0.0001), "no drain when lamp off")
	ok(f.toggle_visor() == true and f.visor_on, "visor toggles on")
	var b2 := f.battery
	_sim(f, 1.0, Vector2.ZERO)
	ok(near(f.battery, b2 - Data.VISOR_DRAIN, 0.02), "visor drains 1.1/s")
	f.toggle_lamp()
	var b3 := f.battery
	_sim(f, 1.0, Vector2.ZERO)
	ok(near(f.battery, b3 - (Data.LAMP_DRAIN + Data.VISOR_DRAIN), 0.03), "lamp and visor drains stack")
	# Power out forces both off.
	f.battery = 0.05
	f.events.clear()
	_sim(f, 0.2, Vector2.ZERO)
	ok(f.battery == 0.0, "battery floors at 0")
	ok(f.lamp_on == false and f.visor_on == false, "power out forces lamp and visor off")
	ok(f.events.has("power_out"), "power_out event")
	f.events.clear()
	ok(f.toggle_lamp() == false, "cannot light with empty battery")
	ok(f.events.has("no_power"), "no_power event on lamp")
	f.events.clear()
	ok(f.toggle_visor() == false, "cannot visor with empty battery")
	ok(f.events.has("no_power"), "no_power event on visor")
	# Toggles do nothing outside playing.
	f.mode = "caught"
	ok(f.toggle_lamp() == false, "no lamp toggle when caught")
	ok(f.use_salt() == false, "no salt use when caught")


func _test_noise_salt() -> void:
	var f := FieldState.new()
	f.start_night(1)
	ok(f.salt == 2, "salt initial 2")
	ok(f.use_salt() == true, "use salt returns true")
	ok(f.salt == 1, "salt decremented")
	ok(f.clouds.size() == 1, "cloud created")
	ok(f.in_salt(f.player), "player inside own cloud")
	ok(f.in_salt(f.player + Vector2(40, 0)), "inside radius boundary")
	ok(not f.in_salt(f.player + Vector2(60, 0)), "outside salt radius")
	ok(f.stats["salt_used"] == 1, "salt_used stat")
	ok(f.events.has("salt"), "salt event")
	# Noise decays faster inside salt.
	f.noise = 70.0
	f.events.clear()
	_sim(f, 0.5, Vector2.ZERO)
	ok(f.noise < 70.0 - 30.0 * 0.5, "salt accelerates noise decay")
	ok(near(f.noise, max(0.0, 70.0 - (30.0 + 46.0) * 0.5), 0.1), "salt decay rate")
	# Cloud ages and expires.
	var f2 := FieldState.new()
	f2.start_night(1)
	f2.enemies.clear()
	f2.use_salt()
	_sim(f2, 5.0, Vector2.ZERO)
	ok(f2.clouds.size() == 1, "cloud still alive at 5s")
	ok(near(f2.clouds[0]["t"], 5.0, 0.2), "cloud age tracked")
	_sim(f2, 6.0, Vector2.ZERO)
	_sim(f2, 6.0, Vector2.ZERO)
	ok(f2.clouds.size() == 0, "cloud expired after ttl")
	# Exhaust salt.
	var f3 := FieldState.new()
	f3.start_night(1)
	f3.enemies.clear()
	f3.salt = 1
	f3.use_salt()
	f3.events.clear()
	var ok_use: bool = f3.use_salt()
	ok(ok_use == false, "no salt left fails")
	ok(f3.events.has("no_salt"), "no_salt event")
	ok(f3.clouds.size() == 1, "no extra cloud on failure")
	# Salt pickup above cap clamps at SALT_MAX.
	f3.salt = Data.SALT_MAX
	f3.events.clear()
	var pk := {"pos": f3.player, "type": "salt", "taken": false}
	f3.pickups.append(pk)
	f3.step(0.05, Vector2.ZERO)
	ok(pk["taken"], "salt pickup taken")
	ok(f3.salt == Data.SALT_MAX, "salt capped")
	ok(f3.events.has("salt_pickup"), "salt_pickup event")


func _test_pickups() -> void:
	var f := FieldState.new()
	f.start_night(1)
	f.enemies.clear()
	f.water = 20.0
	var wpk := {"pos": f.player, "type": "water", "taken": false}
	f.pickups.append(wpk)
	f.events.clear()
	f.step(0.05, Vector2.ZERO)
	ok(wpk["taken"], "water pickup taken")
	ok(near(f.water, 20.0 - 0.5 * 0.05 + 28.0, 0.05), "water pickup +28")
	ok(f.events.has("water"), "water event")
	# Cap at 100.
	var f2 := FieldState.new()
	f2.start_night(1)
	f2.enemies.clear()
	f2.water = 95.0
	var wpk2 := {"pos": f2.player, "type": "water", "taken": false}
	f2.pickups.append(wpk2)
	f2.step(0.05, Vector2.ZERO)
	ok(f2.water <= 100.0 and f2.water > 99.0, "water pickup capped at 100")
	# Battery.
	f2.battery = 40.0
	var bpk := {"pos": f2.player, "type": "battery", "taken": false}
	f2.pickups.append(bpk)
	f2.events.clear()
	f2.step(0.05, Vector2.ZERO)
	ok(bpk["taken"], "battery pickup taken")
	ok(near(f2.battery, 70.0, 0.05), "battery pickup +30")
	ok(f2.events.has("battery"), "battery event")
	# Taken pickups never repeat.
	f2.events.clear()
	f2.step(0.05, Vector2.ZERO)
	ok(not f2.events.has("battery"), "taken pickup not collected twice")
	ok(near(f2.battery, 70.0, 0.05), "battery unchanged after repeat")
	# Pickup radius boundary.
	var f3 := FieldState.new()
	f3.start_night(1)
	f3.enemies.clear()
	f3.pickups.clear()
	f3.pickups.append({"pos": f3.player + Vector2(11.0, 0), "type": "water", "taken": false})
	f3.water = 50.0
	f3.step(0.02, Vector2.ZERO)
	ok(f3.pickups[0]["taken"], "pickup inside 12px collected")
	var f4 := FieldState.new()
	f4.start_night(1)
	f4.enemies.clear()
	f4.pickups.clear()
	f4.pickups.append({"pos": f4.player + Vector2(14.0, 0), "type": "water", "taken": false})
	f4.water = 50.0
	f4.step(0.02, Vector2.ZERO)
	ok(not f4.pickups[0]["taken"], "pickup outside 12px ignored")


func _test_cores_and_progression() -> void:
	var f := FieldState.new()
	f.start_night(1)
	f.enemies.clear()
	# Beacon without cores does nothing.
	f.player = f.beacon
	f.step(0.02, Vector2.ZERO)
	ok(f.mode == "playing", "beacon without cores stays playing")
	f.player = Data.START_POS
	# Collect two cores via proximity.
	f.samples[0]["pos"] = f.player
	f.step(0.02, Vector2.ZERO)
	ok(f.samples_collected() == 1, "first core collected")
	ok(f.events.has("core"), "core event")
	ok(int(f.stats["samples"]) == 1, "samples stat")
	f.samples[1]["pos"] = f.player
	f.step(0.02, Vector2.ZERO)
	ok(f.samples_collected() == 2, "second core collected")
	# Still not enough at beacon.
	f.player = f.beacon
	f.step(0.02, Vector2.ZERO)
	ok(f.mode == "playing", "two cores at beacon not cleared")
	# Third core far from beacon, then walk to beacon.
	f.player = Data.START_POS
	f.samples[2]["pos"] = f.player
	f.step(0.02, Vector2.ZERO)
	ok(f.samples_collected() == 3, "third core collected")
	ok(f.mode == "playing", "three cores away from beacon still playing")
	f.player = f.beacon + Vector2(0, Data.BEACON_DIST - 1.0)
	f.step(0.02, Vector2.ZERO)
	ok(f.mode == "zone_clear", "three cores at beacon triggers zone_clear")
	ok(f.events.has("zone_clear"), "zone_clear event")
	# Stepping in zone_clear is frozen.
	var t0 := f.time
	_sim(f, 1.0, Vector2(1, 0))
	ok(near(f.time, t0), "zone_clear freezes simulation time")
	# Resources carry to next zone, transient state resets.
	f.battery = 64.0
	f.water = 71.0
	f.salt = 1
	f.lamp_on = true
	f.noise = 80.0
	f.advance_zone()
	ok(f.zone == 1, "advance to zone 1")
	ok(f.mode == "playing", "new zone playing")
	ok(near(f.battery, 64.0) and near(f.water, 71.0), "battery/water carry between zones")
	ok(f.salt == 1, "salt carries between zones")
	ok(f.lamp_on == false and f.visor_on == false, "lamp/visor reset each zone")
	ok(near(f.noise, 0.0), "noise reset each zone")
	ok(f.player == Data.START_POS, "player resets to start")
	ok(f.samples_collected() == 0 and f.samples.size() == 3, "fresh cores in next zone")
	ok(f.clouds.size() == 0, "clouds cleared between zones")
	ok(int(f.stats["zones_cleared"]) == 1, "zones_cleared stat")
	ok(f.zone == 1, "zone index 1")
	ok(Data.zone_name(1, 1) == "Survey Camp", "zone 2 is Survey Camp")
	# Clear zone 2 and zone 3.
	for s in f.samples:
		s["taken"] = true
	f.player = f.beacon
	f.step(0.02, Vector2.ZERO)
	ok(f.mode == "zone_clear", "zone 2 clear")
	f.advance_zone()
	ok(f.zone == 2, "zone 3 entered")
	ok(f.mode == "playing", "zone 3 playing")
	for s in f.samples:
		s["taken"] = true
	f.player = f.beacon
	f.step(0.02, Vector2.ZERO)
	f.advance_zone()
	ok(f.mode == "night_clear", "zone 3 clear ends the night")
	ok(f.events.has("night_clear"), "night_clear event")
	ok(int(f.stats["zones_cleared"]) == 3, "three zones cleared")
	# next_night on 1 goes to night 2 with refilled supplies.
	var cont: bool = f.finish_night_cleared()
	ok(cont == true, "finish_night_cleared continues on night 1")
	ok(f.night == 2 and f.zone == 0, "night 2 starts at zone 0")
	ok(near(f.battery, 100.0) and near(f.water, 100.0) and f.salt == 2, "supplies refill each night")
	ok(int(f.stats["nights_cleared"]) == 1, "nights_cleared stat")
	# Night 5 clear finishes the run.
	var f5 := FieldState.new()
	f5.start_night(5)
	f5.mode = "night_clear"
	var cont5: bool = f5.finish_night_cleared()
	ok(cont5 == false, "night 5 finish returns false")
	ok(f5.mode == "victory", "night 5 sets victory")
	ok(f5.events.has("victory"), "victory event")
	# next_night validation.
	var f6 := FieldState.new()
	f6.start_night(1)
	ok(f6.next_night() == false, "next_night refuses unless night_clear")
	f6.mode = "night_clear"
	ok(f6.next_night() == true, "next_night advances")
	ok(f6.night == 2, "next_night night 2")
	f6.night = 5
	f6.mode = "night_clear"
	ok(f6.next_night() == false, "next_night at 5 finishes")
	ok(f6.mode == "victory", "next_night at 5 sets victory")
	# Caught retry resets night to zone 0 with reduced supplies.
	var f7 := FieldState.new()
	f7.start_night(3)
	f7.zone = 2
	f7.battery = 5.0
	f7.water = 9.0
	f7.salt = 0
	f7.mode = "caught"
	f7.retry_night()
	ok(f7.mode == "playing" and f7.zone == 0 and f7.night == 3, "retry restarts current night at zone 0")
	ok(near(f7.battery, 72.0) and near(f7.water, 58.0), "retry supplies reduced")
	ok(f7.salt == Data.SALT_START, "retry salt reset")
	ok(f7.samples_collected() == 0, "retry cores reset")
	# advance_zone ignored outside zone_clear.
	var before_z := f7.zone
	f7.advance_zone()
	ok(f7.zone == before_z, "advance_zone ignored while playing")


func _test_sandmen() -> void:
	# Hearing triggers hunt.
	var f := FieldState.new()
	f.start_night(1)
	f.enemies.clear()
	var e := {"id": 0, "pos": f.player + Vector2(0, -20), "home": f.player + Vector2(0, -20), "kind": "listener", "state": "dormant", "last": f.player, "timer": 0.0, "phase": 0.0, "patrol_r": 16.0, "patrol_rate": 0.5, "base_speed": 24.0, "alerted": false}
	f.enemies.append(e)
	f.noise = 50.0
	f.lamp_on = false
	f.events.clear()
	f.step(0.02, Vector2.ZERO)
	ok(e["state"] == "hunt", "loud noise within hearing range triggers hunt")
	ok(e["alerted"], "alerted flag")
	ok(f.events.has("hunt"), "hunt event")
	ok(f.sign_of_hunt() == 1, "sign_of_hunt counts hunters")
	# Quiet and dark: sandman stays dormant beyond a short distance.
	var f2 := FieldState.new()
	f2.start_night(1)
	f2.enemies.clear()
	var e2 := {"id": 0, "pos": f2.player + Vector2(0, -80), "home": f2.player + Vector2(0, -80), "kind": "listener", "state": "dormant", "last": f2.player, "timer": 0.0, "phase": 0.0, "patrol_r": 0.0, "patrol_rate": 0.0, "base_speed": 24.0, "alerted": false}
	f2.enemies.append(e2)
	f2.noise = 0.0
	_sim(f2, 0.5, Vector2.ZERO)
	ok(e2["state"] == "dormant", "quiet dark far enemy stays dormant")
	ok(not e2["alerted"], "not alerted when quiet far")
	# Lamp sight reaches farther (90) than dark (24).
	f2.lamp_on = true
	f2.battery = 100.0
	f2.step(0.05, Vector2.ZERO)
	ok(e2["state"] == "hunt", "lamp sight triggers hunt at 80px")
	# Salt blocks hearing: player in cloud with loud noise doesn't wake neighbor at same distance.
	var f3 := FieldState.new()
	f3.start_night(1)
	f3.enemies.clear()
	var e3 := {"id": 0, "pos": f3.player + Vector2(0, -46), "home": f3.player + Vector2(0, -46), "kind": "listener", "state": "dormant", "last": f3.player, "timer": 0.0, "phase": 0.0, "patrol_r": 0.0, "patrol_rate": 0.0, "base_speed": 24.0, "alerted": false}
	f3.enemies.append(e3)
	f3.noise = 90.0
	f3.use_salt()
	ok(f3.in_salt(f3.player), "player in salt cloud")
	f3.step(0.02, Vector2.ZERO)
	# hearing radius = (30 + 90*0.8) * 0.35 = 35.7 < 46
	ok(e3["state"] == "dormant", "salt cloud suppresses hearing at 46px")
	# Without salt same distance wakes.
	var f4 := FieldState.new()
	f4.start_night(1)
	f4.enemies.clear()
	var e4 := {"id": 0, "pos": f4.player + Vector2(0, -46), "home": f4.player + Vector2(0, -46), "kind": "listener", "state": "dormant", "last": f4.player, "timer": 0.0, "phase": 0.0, "patrol_r": 0.0, "patrol_rate": 0.0, "base_speed": 24.0, "alerted": false}
	f4.enemies.append(e4)
	f4.noise = 90.0
	f4.step(0.02, Vector2.ZERO)
	ok(e4["state"] == "hunt", "same noise without salt triggers hunt")
	# Hunting loses track after LOSE_TRACK_TIME without new stimuli.
	var f5 := FieldState.new()
	f5.start_night(1)
	f5.enemies.clear()
	var e5 := {"id": 0, "pos": Data.BEACON_POS, "home": Data.BEACON_POS, "kind": "listener", "state": "hunt", "last": f5.player + Vector2(0, -10), "timer": 0.0, "phase": 0.0, "patrol_r": 0.0, "patrol_rate": 0.0, "base_speed": 10.0, "alerted": true}
	f5.enemies.append(e5)
	f5.noise = 0.0
	f5.lamp_on = false
	f5.player = Vector2(160, 400)
	e5["pos"] = Vector2(160, 250)
	_sim(f5, 1.0, Vector2.ZERO)
	ok(e5["state"] == "hunt", "still hunting after 1s without stimuli")
	_sim(f5, 2.0, Vector2.ZERO)
	ok(e5["state"] == "dormant", "loses track after 2.6s")
	ok(f5.events.has("lost"), "lost event")
	# Caught when hunter reaches player.
	var f6 := FieldState.new()
	f6.start_night(1)
	f6.enemies.clear()
	var e6 := {"id": 0, "pos": f6.player + Vector2(0, -30), "home": f6.player, "kind": "hunter", "state": "hunt", "last": f6.player, "timer": 0.0, "phase": 0.0, "patrol_r": 0.0, "patrol_rate": 0.0, "base_speed": 40.0, "alerted": true}
	f6.enemies.append(e6)
	f6.noise = 0.0
	f6.lamp_on = false
	f6.events.clear()
	f6.lamp_on = true
	f6.battery = 100.0
	_sim(f6, 0.5, Vector2.ZERO)
	ok(f6.mode == "caught", "hunter contact catches player")
	ok(int(f6.stats["caught"]) == 1, "caught stat increments")
	ok(f6.events.has("caught"), "caught event")
	# Salt slows a hunter inside the cloud.
	var f7 := FieldState.new()
	f7.start_night(1)
	f7.enemies.clear()
	f7.noise = 0.0
	var p7 := Vector2(160, 360)
	f7.player = p7
	f7.clouds.append({"pos": Vector2(160, 250), "r": 48.0, "t": 0.0, "ttl": 16.0})
	var e7 := {"id": 0, "pos": Vector2(160, 250), "home": Vector2(160, 250), "kind": "hunter", "state": "hunt", "last": Vector2(160, 390), "timer": 0.0, "phase": 0.0, "patrol_r": 0.0, "patrol_rate": 0.0, "base_speed": 40.0, "alerted": true}
	f7.enemies.append(e7)
	var y0: float = e7["pos"].y
	_sim(f7, 0.1, Vector2.ZERO)
	var moved_salt: float = e7["pos"].y - y0
	var f8 := FieldState.new()
	f8.start_night(1)
	f8.enemies.clear()
	f8.noise = 0.0
	f8.player = p7
	var e8 := {"id": 0, "pos": Vector2(160, 250), "home": Vector2(160, 250), "kind": "hunter", "state": "hunt", "last": Vector2(160, 390), "timer": 0.0, "phase": 0.0, "patrol_r": 0.0, "patrol_rate": 0.0, "base_speed": 40.0, "alerted": true}
	f8.enemies.append(e8)
	var y1: float = e8["pos"].y
	_sim(f8, 0.1, Vector2.ZERO)
	var moved_open: float = e8["pos"].y - y1
	ok(moved_salt < moved_open * 0.5, "salt slows hunter inside cloud")
	ok(moved_open > 0.0, "hunter moved toward last heard")
	# Enemy stays inside world bounds.
	ok(e8["pos"].x >= 12.0 and e8["pos"].x <= Data.WORLD_W - 12.0, "enemy x bounds")


func _test_learning_nights() -> void:
	# From night 4 the sandmen are faster and hear farther.
	var slow := FieldState.new()
	slow.start_night(1)
	slow.enemies.clear()
	slow.player = Vector2(160, 300)
	var fast := FieldState.new()
	fast.start_night(4)
	fast.enemies.clear()
	fast.player = Vector2(160, 300)
	var mk := func() -> Dictionary:
		return {"id": 0, "pos": Vector2(160, 220), "home": Vector2(160, 220), "kind": "hunter", "state": "hunt", "last": Vector2(160, 360), "timer": 0.0, "phase": 0.0, "patrol_r": 0.0, "patrol_rate": 0.0, "base_speed": 40.0, "alerted": true}
	slow.enemies.append(mk.call())
	fast.enemies.append(mk.call())
	slow.noise = 0.0
	fast.noise = 0.0
	_sim(slow, 0.1, Vector2.ZERO)
	_sim(fast, 0.1, Vector2.ZERO)
	var ds: float = float(slow.enemies[0]["pos"].y) - 220.0
	var df: float = float(fast.enemies[0]["pos"].y) - 220.0
	ok(df > ds * 1.1, "night 4 hunters move faster")
	# Hearing check: place quiet player at distance between normal and learned radius.
	# night1 hear radius with noise 40 = 30+32=62; night4 = 62*1.18=73.16
	var n1 := FieldState.new()
	n1.start_night(1)
	n1.enemies.clear()
	n1.player = Vector2(160, 300)
	var ne := {"id": 0, "pos": Vector2(160, 230), "home": Vector2(160, 230), "kind": "listener", "state": "dormant", "last": Vector2(160, 230), "timer": 0.0, "phase": 0.0, "patrol_r": 0.0, "patrol_rate": 0.0, "base_speed": 24.0, "alerted": false}
	n1.enemies.append(ne)
	n1.noise = 40.0
	n1.step(0.02, Vector2.ZERO)
	ok(ne["state"] == "dormant", "night 1 does not hear at 70px")
	var n4 := FieldState.new()
	n4.start_night(4)
	n4.enemies.clear()
	n4.player = Vector2(160, 300)
	var ne4 = ne.duplicate(true)
	ne4["pos"] = Vector2(160, 230)
	ne4["home"] = Vector2(160, 230)
	n4.enemies.append(ne4)
	n4.noise = 40.0
	n4.step(0.02, Vector2.ZERO)
	ok(ne4["state"] == "hunt", "night 4 hears at 70px")


func _test_determinism() -> void:
	var a := FieldState.new()
	a.start_night(2)
	var b := FieldState.new()
	b.start_night(2)
	ok(a.layout_seed == b.layout_seed, "same night/z seed")
	var same := true
	for i in range(3):
		if a.samples[i]["pos"] != b.samples[i]["pos"]:
			same = false
		if a.enemies[i]["pos"] != b.enemies[i]["pos"]:
			same = false
	ok(same, "layout deterministic for same seed")
	ok(a.pickups.size() == b.pickups.size(), "pickup count deterministic")
	var c := FieldState.new()
	c.start_night(3)
	ok(c.samples[0]["pos"] != a.samples[0]["pos"], "different night differs")
	# Same inputs lead to identical state.
	a.enemies.clear()
	b.enemies.clear()
	for i in range(30):
		a.step(0.05, Vector2(0.6, -0.8))
		b.step(0.05, Vector2(0.6, -0.8))
	ok(a.player == b.player, "identical input yields identical position")
	ok(near(a.noise, b.noise) and near(a.water, b.water), "identical resources")
	ok(a.state_summary()["cores"] == b.state_summary()["cores"], "summary equal")


func _test_meta() -> void:
	var p := "user://sand_people_rules_save.json"
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	var m := MetaState.new(p)
	ok(m.current_night == 1 and m.highest_night == 1, "fresh meta nights")
	ok(m.attempts == 0 and m.nights_cleared == 0, "fresh meta stats")
	ok(m.completed == false, "fresh not completed")
	ok(m.has_progress() == false, "fresh has no progress")
	ok(m.get_setting("sound_on") == true, "default sound on")
	ok(m.get_setting("reduce_motion") == false, "default motion full")
	ok(m.get_setting("high_contrast") == false, "default hc off")
	ok(m.get_setting("haptics") == true, "default haptics on")
	ok(m.set_setting("reduce_motion", true) == true, "set setting")
	ok(m.get_setting("reduce_motion") == true, "setting applied")
	ok(m.set_setting("bogus", true) == false, "unknown setting rejected")
	ok(m.toggle_setting("sound_on") == false, "toggle sound off")
	ok(m.get_setting("sound_on") == false, "sound now off")
	ok(m.toggle_setting("bogus") == false, "toggle unknown returns false")
	m.mark_attempt()
	ok(m.attempts == 1, "mark_attempt")
	ok(m.has_progress(), "has progress after attempt")
	m.note_night_started(2)
	ok(m.current_night == 2 and m.highest_night == 2, "note night started")
	m.note_night_started(1)
	ok(m.current_night == 2, "note lower night does not regress")
	m.record_caught()
	ok(m.caught_total == 1, "record_caught")
	m.add_time(65.5)
	m.add_time(-10.0)
	ok(near(m.total_play_time, 65.5), "time ignores negatives")
	m.add_salt(2)
	ok(m.total_salt_used == 2, "add_salt")
	m.mark_howto_seen()
	ok(m.seen_howto, "howto seen")
	m.mark_night_cleared(2)
	ok(m.nights_cleared == 1, "nights cleared 1")
	ok(m.current_night == 3, "current advances to 3")
	m.mark_night_cleared(5)
	ok(m.completed == true, "night 5 completes run")
	ok(m.current_night == 5, "completed keeps night 5")
	# Reload persistence.
	var m2 := MetaState.new(p)
	ok(m2.current_night == 5 and m2.completed, "reload completed")
	ok(m2.nights_cleared == 2, "reload nights cleared")
	ok(m2.attempts == 1 and m2.caught_total == 1, "reload stats")
	ok(m2.get_setting("sound_on") == false and m2.get_setting("reduce_motion") == true, "reload settings")
	ok(m2.seen_howto, "reload howto")
	ok(near(m2.total_play_time, 65.5) and m2.total_salt_used == 2, "reload totals")
	# from_dict clamps bad values.
	var od := {"current_night": 99, "highest_night": -3, "attempts": -4, "settings": {"sound_on": false}}
	var m3 := MetaState.new("user://sand_people_rules_missing.json")
	m3.from_dict(od)
	ok(m3.current_night == 5, "clamp current night high")
	ok(m3.highest_night == 1, "clamp highest night low")
	ok(m3.attempts == 0, "clamp attempts")
	ok(m3.get_setting("sound_on") == false, "partial settings loaded")
	ok(m3.get_setting("haptics") == true, "partial settings default fill")
	# Reset keeps settings.
	m2.set_setting("high_contrast", true)
	m2.reset_progress()
	ok(m2.current_night == 1 and m2.completed == false, "reset progress")
	ok(m2.attempts == 0 and m2.caught_total == 0 and m2.nights_cleared == 0, "reset stats")
	ok(m2.get_setting("high_contrast") == true and m2.get_setting("sound_on") == false, "reset keeps settings")
	# Corrupt save does not mutate state.
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string("{not valid json")
	f.close()
	var m4 := MetaState.new(p)
	ok(m4.current_night == 1 and m4.get_setting("sound_on") == true, "corrupt save falls back to defaults")
	# Clean up.
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	if FileAccess.file_exists("user://sand_people_rules_missing.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://sand_people_rules_missing.json"))
	ok(true, "meta cleanup")