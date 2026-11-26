class_name EncounterRegistry
extends RefCounted
## Registry of random encounters, ordered newest first.
##
## Add new encounters to the top of `ENCOUNTERS`. The menu's test button walks
## down that list so a newly added encounter is always seen first, while the
## map's random nodes use an actual random pick.

const ENCOUNTERS := [
	{
		"id": "potion_seller",
		"name": "Potion Seller",
		"scene": "res://src/scenes/encounters/encounter_potion_seller.tscn",
	},
]

static var _test_index := 0
static var _last_random_id := ""


static func get_newest() -> Dictionary:
	if ENCOUNTERS.is_empty():
		return {}
	return ENCOUNTERS[0]


## Returns the newest untested encounter, then the next older one on each call.
static func get_test_encounter() -> Dictionary:
	if ENCOUNTERS.is_empty():
		return {}
	var entry: Dictionary = ENCOUNTERS[_test_index % ENCOUNTERS.size()]
	_test_index = (_test_index + 1) % ENCOUNTERS.size()
	return entry


## Picks a random encounter, avoiding an immediate repeat when more than one exists.
static func pick_random() -> Dictionary:
	if ENCOUNTERS.is_empty():
		return {}
	if ENCOUNTERS.size() == 1:
		return ENCOUNTERS[0]

	var pool: Array = []
	for entry in ENCOUNTERS:
		if String(entry["id"]) != _last_random_id:
			pool.append(entry)
	if pool.is_empty():
		pool = ENCOUNTERS.duplicate()

	var pick: Dictionary = pool[randi() % pool.size()]
	_last_random_id = String(pick["id"])
	return pick


## Tests use this so the next test launch starts from the newest again.
static func reset_test_rotation() -> void:
	_test_index = 0
	_last_random_id = ""
