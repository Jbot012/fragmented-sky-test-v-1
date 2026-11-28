class_name EncounterFlow
extends RefCounted
## Launches encounters and remembers where to return when the player leaves.

const MENU_SCENE := "res://src/scenes/menu.tscn"
const TEST_LOCATION_GOLD := 150

static var return_scene := MENU_SCENE
static var test_mode := false
## When set, launch/leave are routed through the host instead of changing scenes.
## Handler receives a scene path to show, or "" to return/close the encounter.
static var embed_handler: Callable = Callable()


static func launch_test(tree: SceneTree) -> void:
	return_scene = MENU_SCENE
	test_mode = true
	PlayerInventory.add_gold(TEST_LOCATION_GOLD)
	_launch(tree, EncounterRegistry.get_test_encounter())


static func launch_random(tree: SceneTree, from_scene: String) -> bool:
	var entry := EncounterRegistry.pick_random()
	if entry.is_empty():
		return false
	return_scene = from_scene
	test_mode = false
	return _launch(tree, entry)


static func leave(tree: SceneTree) -> void:
	test_mode = false
	if embed_handler.is_valid():
		embed_handler.call("")
		return
	tree.change_scene_to_file(return_scene)


static func _launch(tree: SceneTree, entry: Dictionary) -> bool:
	if entry.is_empty():
		return false
	var scene := String(entry.get("scene", ""))
	if scene.is_empty():
		return false
	if embed_handler.is_valid():
		embed_handler.call(scene)
		return true
	tree.change_scene_to_file(scene)
	return true
