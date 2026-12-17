extends RefCounted
## Persistent meta progression and comfort settings for Sand People.

const Data = preload("res://scripts/sand_data.gd")
const DEFAULT_SAVE_PATH := "user://sand_people_save.json"
const DEFAULT_SETTINGS := {
	"sound_on": true,
	"reduce_motion": false,
	"high_contrast": false,
	"haptics": true,
}

var save_path := DEFAULT_SAVE_PATH
var current_night := 1  # highest night unlocked / next to play (1..5)
var highest_night := 1  # furthest night ever reached
var nights_cleared := 0
var attempts := 0
var caught_total := 0
var completed := false
var total_play_time := 0.0
var total_salt_used := 0
var seen_howto := false
var settings: Dictionary = DEFAULT_SETTINGS.duplicate()


func _init(p_path: String = "") -> void:
	if p_path != "":
		save_path = p_path
	load_save()


func get_setting(key: String) -> bool:
	if not DEFAULT_SETTINGS.has(key):
		return false
	return bool(settings.get(key, DEFAULT_SETTINGS[key]))


func set_setting(key: String, value: bool) -> bool:
	if not DEFAULT_SETTINGS.has(key):
		return false
	settings[key] = value
	save()
	return true


func toggle_setting(key: String) -> bool:
	if not DEFAULT_SETTINGS.has(key):
		return false
	settings[key] = not get_setting(key)
	save()
	return get_setting(key)


func has_progress() -> bool:
	return current_night > 1 or attempts > 0 or seen_howto or completed


func mark_attempt() -> void:
	attempts += 1
	save()


func note_night_started(n: int) -> void:
	if n > highest_night:
		highest_night = n
	if n > current_night:
		current_night = n
	save()


func mark_night_cleared(n: int) -> void:
	nights_cleared += 1
	var next_n: int = min(Data.NIGHTS_TOTAL, n + 1)
	current_night = max(current_night, next_n)
	highest_night = max(highest_night, n)
	if n >= Data.NIGHTS_TOTAL:
		completed = true
		current_night = Data.NIGHTS_TOTAL
	save()


func record_caught() -> void:
	caught_total += 1
	save()


func mark_howto_seen() -> void:
	seen_howto = true
	save()


func add_time(sec: float) -> void:
	total_play_time += max(0.0, sec)


func add_salt(n: int) -> void:
	total_salt_used += max(0, n)
	save()


func reset_progress() -> void:
	current_night = 1
	highest_night = 1
	nights_cleared = 0
	attempts = 0
	caught_total = 0
	completed = false
	total_play_time = 0.0
	total_salt_used = 0
	seen_howto = false
	save()


func to_dict() -> Dictionary:
	return {
		"version": Data.SAVE_VERSION,
		"current_night": current_night,
		"highest_night": highest_night,
		"nights_cleared": nights_cleared,
		"attempts": attempts,
		"caught_total": caught_total,
		"completed": completed,
		"total_play_time": total_play_time,
		"total_salt_used": total_salt_used,
		"seen_howto": seen_howto,
		"settings": settings.duplicate(),
	}


func from_dict(d: Dictionary) -> void:
	current_night = clampi(int(d.get("current_night", 1)), 1, Data.NIGHTS_TOTAL)
	highest_night = clampi(int(d.get("highest_night", current_night)), 1, Data.NIGHTS_TOTAL)
	nights_cleared = max(0, int(d.get("nights_cleared", 0)))
	attempts = max(0, int(d.get("attempts", 0)))
	caught_total = max(0, int(d.get("caught_total", 0)))
	completed = bool(d.get("completed", false))
	total_play_time = max(0.0, float(d.get("total_play_time", 0.0)))
	total_salt_used = max(0, int(d.get("total_salt_used", 0)))
	seen_howto = bool(d.get("seen_howto", false))
	var s = d.get("settings", {})
	if s is Dictionary:
		for k in DEFAULT_SETTINGS.keys():
			settings[k] = bool(s.get(k, DEFAULT_SETTINGS[k]))
	else:
		settings = DEFAULT_SETTINGS.duplicate()


func save() -> bool:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict(), "  "))
	f.close()
	return true


func load_save() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return false
	var txt := f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(txt) != OK:
		return false
	var parsed = j.data
	if not (parsed is Dictionary):
		return false
	from_dict(parsed)
	return true