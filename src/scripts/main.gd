extends Node
## Menu hub: selects a test environment and opens its scene.
##
## The menu is the one non-test scene, so it keeps the normal OS cursor. Each test
## scene installs the hand cursor itself, and returning here restores the arrow.

const COMBAT_ITEM_TEST_SCENE := "res://src/scenes/combat_item_test.tscn"
const REST_TEST_SCENE := "res://src/scenes/rest_encounter.tscn"


func _ready() -> void:
	TestMode.set_mode(TestMode.Mode.MAP)
	HandCursor.restore()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		HandCursor.set_grabbing(event.pressed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		HandCursor.set_grabbing(false)


func _exit_tree() -> void:
	HandCursor.set_grabbing(false)


func _on_map_pressed() -> void:
	TestMode.set_mode(TestMode.Mode.MAP)
	get_tree().change_scene_to_file(TestMode.MAP_SCENE)


func _on_combat_pressed() -> void:
	TestMode.set_mode(TestMode.Mode.COMBAT)
	CombatScreen.return_scene_override = ""
	CombatScreen.embed_handler = Callable()
	CombatScreen.force_multi_enemy_test = false
	CombatScreen.force_big_boy_test = false
	get_tree().change_scene_to_file(TestMode.COMBAT_SCENE)


func _on_npc_encounter_pressed() -> void:
	TestMode.set_mode(TestMode.Mode.NPC)
	EncounterFlow.launch_test(get_tree())


## The integrated run: a fresh map whose random, combat, boss and rest nodes open their scenes.
func _on_full_run_pressed() -> void:
	TestMode.set_mode(TestMode.Mode.FULL)
	CombatScreen.reset_run_energy()
	MapSession.reset()
	get_tree().change_scene_to_file(TestMode.MAP_SCENE)


func _on_combat_item_test_pressed() -> void:
	TestMode.set_mode(TestMode.Mode.COMBAT)
	get_tree().change_scene_to_file(COMBAT_ITEM_TEST_SCENE)


func _on_multi_enemy_combat_test_pressed() -> void:
	TestMode.set_mode(TestMode.Mode.COMBAT)
	CombatScreen.return_scene_override = ""
	CombatScreen.embed_handler = Callable()
	CombatScreen.force_multi_enemy_test = true
	CombatScreen.force_big_boy_test = false
	get_tree().change_scene_to_file(TestMode.COMBAT_SCENE)


func _on_big_boy_combat_test_pressed() -> void:
	TestMode.set_mode(TestMode.Mode.COMBAT)
	CombatScreen.return_scene_override = ""
	CombatScreen.embed_handler = Callable()
	CombatScreen.force_multi_enemy_test = false
	CombatScreen.force_big_boy_test = true
	get_tree().change_scene_to_file(TestMode.COMBAT_SCENE)


func _on_rest_test_pressed() -> void:
	TestMode.set_mode(TestMode.Mode.REST)
	EncounterFlow.embed_handler = Callable()
	EncounterFlow.return_scene = TestMode.MENU_SCENE
	get_tree().change_scene_to_file(REST_TEST_SCENE)
