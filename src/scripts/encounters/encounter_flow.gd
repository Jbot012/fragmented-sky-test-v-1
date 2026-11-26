class_name EncounterFlow
extends RefCounted
## Launches encounters and remembers where to return when the player leaves.

const MENU_SCENE := "res://src/scenes/menu.tscn"

static var return_scene := MENU_SCENE


static func launch_test(tree: SceneTree) -> void:
	return_scene = MENU_SCENE
	_launch(tree, EncounterRegistry.get_test_encounter())


static func launch_random(tree: SceneTree, from_scene: String) -> bool:
	var entry := EncounterRegistry.pick_random()
	if entry.is_empty():
		return false
	return_scene = from_scene
	return _launch(tree, entry)


static func leave(tree: SceneTree) -> void:
	tree.change_scene_to_file(return_scene)


static func _launch(tree: SceneTree, entry: Dictionary) -> bool:
	if entry.is_empty():
		return false
	var scene := String(entry.get("scene", ""))
	if scene.is_empty():
		return false
	tree.change_scene_to_file(scene)
	return true
