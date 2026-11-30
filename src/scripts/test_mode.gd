class_name TestMode
extends RefCounted
## Which test environment is running, and which map handoffs it enables.
##
## The menu sets the mode before opening a scene. The map reads it to decide whether a
## node only moves the player (`MAP`) or opens its encounter, combat or rest (`FULL`).
## The isolated combat, NPC, item and rest tests never touch the map, so their mode only
## records where they came from.

enum Mode { MAP, COMBAT, NPC, FULL, REST }

const MENU_SCENE := "res://src/scenes/menu.tscn"
const MAP_SCENE := "res://src/scenes/map_screen.tscn"
const COMBAT_SCENE := "res://src/scenes/combat_screen.tscn"

static var mode := Mode.MAP


static func set_mode(value: Mode) -> void:
	mode = value


static func is_full() -> bool:
	return mode == Mode.FULL


## Random nodes open an encounter only in the full run.
static func links_encounters() -> bool:
	return is_full()


## Combat, boss and rest nodes open their scene only in the full run.
static func links_combat() -> bool:
	return is_full()
