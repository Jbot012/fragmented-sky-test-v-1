extends Node
## Menu hub. Also installs the hand cursor for the whole session.

const COMBAT_ITEM_TEST_SCENE := "res://src/scenes/combat_item_test.tscn"
const REST_TEST_SCENE := "res://src/scenes/rest_encounter.tscn"


func _ready() -> void:
	HandCursor.install()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		HandCursor.set_grabbing(event.pressed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		HandCursor.set_grabbing(false)


func _exit_tree() -> void:
	HandCursor.set_grabbing(false)


func _on_map_pressed() -> void:
	get_tree().change_scene_to_file("res://src/scenes/map_screen.tscn")


func _on_combat_pressed() -> void:
	CombatScreen.return_scene_override = ""
	get_tree().change_scene_to_file("res://src/scenes/combat_screen.tscn")


func _on_npc_encounter_pressed() -> void:
	EncounterFlow.launch_test(get_tree())


func _on_combat_item_test_pressed() -> void:
	get_tree().change_scene_to_file(COMBAT_ITEM_TEST_SCENE)


func _on_rest_test_pressed() -> void:
	EncounterFlow.embed_handler = Callable()
	EncounterFlow.return_scene = "res://src/scenes/menu.tscn"
	get_tree().change_scene_to_file(REST_TEST_SCENE)
