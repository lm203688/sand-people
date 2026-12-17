extends RefCounted
## Static tuning and content tables for Hidden Ones: Sand People (G06).

const TITLE := "Hidden Ones: Sand People"
const SHORT_TITLE := "Sand People"
const SUBTITLE := "Do not let the desert hear you"
const SAVE_VERSION := 1
const BUNDLE_ID := "com.lixing.hiddenones.sandpeople"

const WORLD_W := 320.0
const WORLD_H := 420.0
const MARGIN := 10.0
const BEACON_POS := Vector2(160.0, 26.0)
const START_POS := Vector2(160.0, 396.0)

const NIGHTS_TOTAL := 5
const ZONES_PER_NIGHT := 3
const CORES_NEEDED := 3

const WATER_MAX := 100.0
const BATTERY_MAX := 100.0
const NOISE_MAX := 100.0
const LAMP_DRAIN := 1.5
const VISOR_DRAIN := 1.1
const WATER_DRAIN := 0.5
const WATER_MOVE_DRAIN := 0.55
const BASE_SPEED := 60.0
const DEHYDRATED_SPEED_MULT := 0.55
const SALT_RADIUS := 48.0
const SALT_TTL := 16.0
const SALT_START := 2
const SALT_MAX := 4
const HEAR_BASE := 30.0
const HEAR_PER_NOISE := 0.8
const SALT_HEAR_MULT := 0.35
const LAMP_SIGHT := 90.0
const DARK_SIGHT := 24.0
const CATCH_DIST := 10.5
const CORE_PICKUP_DIST := 13.0
const BEACON_DIST := 18.0
const LOSE_TRACK_TIME := 2.6
const NIGHT_REMEMBER := 4  # from this night sandmen remember routes

const NIGHTS := [
	{
		"name": "Arrival",
		"tagline": "The survey team walks in at dusk.",
		"wind": 1.0,
		"zones": [
			{"name": "Salt Flat", "objective": "Recover the first cores"},
			{"name": "Survey Camp", "objective": "Find what the team left behind"},
			{"name": "First Dune", "objective": "Reach the extraction beacon"},
		],
	},
	{
		"name": "The Listening Ground",
		"tagline": "Every step is a confession.",
		"wind": 1.15,
		"zones": [
			{"name": "Dry Riverbed", "objective": "Move only when the wind rises"},
			{"name": "Blue Marker", "objective": "Recover the survey cores"},
			{"name": "Crescent Ridge", "objective": "Cross to the beacon"},
		],
	},
	{
		"name": "White Noise",
		"tagline": "The radio remembers their voices.",
		"wind": 1.3,
		"zones": [
			{"name": "Dead Radio", "objective": "Locate the buried cores"},
			{"name": "Mirror Pan", "objective": "Do not wake the mirror"},
			{"name": "The Sink", "objective": "Reach the beacon before they do"},
		],
	},
	{
		"name": "They Remember",
		"tagline": "They have learned the path you took.",
		"wind": 1.45,
		"zones": [
			{"name": "Old Track", "objective": "Break your old route"},
			{"name": "Bone Yard", "objective": "Take the cores, leave nothing loud"},
			{"name": "Hollow Pass", "objective": "Reach the extraction beacon"},
		],
	},
	{
		"name": "The Silent Point",
		"tagline": "Where the desert keeps its people.",
		"wind": 1.6,
		"zones": [
			{"name": "Outer Ring", "objective": "Enter the silent point"},
			{"name": "Core Line", "objective": "Lift the last survey cores"},
			{"name": "Sand Mouth", "objective": "Reach the beacon and leave"},
		],
	},
]

const PALETTE := {
	"bg": Color(0.055, 0.043, 0.035, 1.0),
	"bg2": Color(0.11, 0.075, 0.05, 1.0),
	"sand": Color(0.185, 0.12, 0.075, 1.0),
	"sand_hi": Color(0.32, 0.21, 0.115, 1.0),
	"sand_lo": Color(0.10, 0.062, 0.036, 1.0),
	"fog": Color(0.78, 0.64, 0.42, 1.0),
	"player": Color(0.95, 0.89, 0.76, 1.0),
	"lamp": Color(1.0, 0.80, 0.42, 1.0),
	"salt": Color(0.88, 0.95, 1.0, 1.0),
	"core": Color(1.0, 0.58, 0.28, 1.0),
	"beacon": Color(0.42, 0.88, 0.80, 1.0),
	"water": Color(0.36, 0.68, 0.92, 1.0),
	"danger": Color(1.0, 0.30, 0.22, 1.0),
	"sandman": Color(0.035, 0.025, 0.02, 1.0),
}
const HEAT_PALETTE := {
	"bg": Color(0.01, 0.03, 0.045, 1.0),
	"bg2": Color(0.02, 0.06, 0.08, 1.0),
	"sand": Color(0.025, 0.075, 0.09, 1.0),
	"sand_hi": Color(0.07, 0.21, 0.24, 1.0),
	"sand_lo": Color(0.012, 0.04, 0.055, 1.0),
	"fog": Color(0.30, 0.75, 0.82, 1.0),
	"player": Color(0.62, 0.96, 1.0, 1.0),
	"lamp": Color(0.35, 0.85, 0.95, 1.0),
	"salt": Color(0.80, 0.98, 1.0, 1.0),
	"core": Color(0.30, 0.95, 0.90, 1.0),
	"beacon": Color(0.75, 1.0, 1.0, 1.0),
	"water": Color(0.32, 0.80, 1.0, 1.0),
	"danger": Color(1.0, 0.36, 0.55, 1.0),
	"sandman": Color(0.80, 0.99, 1.0, 1.0),
}


static func night_config(n: int) -> Dictionary:
	return NIGHTS[clampi(n - 1, 0, NIGHTS.size() - 1)]


static func night_title(n: int) -> String:
	return str(night_config(n)["name"])


static func zone_config(n: int, z: int) -> Dictionary:
	var zones: Array = night_config(n)["zones"]
	return zones[clampi(z, 0, zones.size() - 1)]


static func zone_name(n: int, z: int) -> String:
	return str(zone_config(n, z)["name"])


static func zone_seed(n: int, z: int) -> int:
	return 4100 + n * 137 + z * 31


static func night_wind(n: int) -> float:
	return float(night_config(n).get("wind", 1.0))


static func sandman_profile(n: int) -> Dictionary:
	# Sandmen learn the route from night 4 onward.
	var learned := n >= NIGHT_REMEMBER
	return {
		"count_bonus": 1 if learned else (1 if n >= 3 else 0),
		"speed_mult": 1.15 if learned else 1.0,
		"hear_mult": 1.18 if learned else 1.0,
		"sight_mult": 1.10 if learned else 1.0,
	}


static func night_of_night_name(n: int) -> String:
	return "NIGHT %d · %s" % [n, night_title(n).to_upper()]