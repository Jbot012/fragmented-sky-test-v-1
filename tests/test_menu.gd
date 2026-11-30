extends "res://tests/harness.gd"
## The menu hub and the scenes its buttons open.
##
## Six buttons select six environments: Map, Combat, NPC, Full Run, the Combat Item
## test and the Rest test. Each sets `TestMode` before opening its scene, and the menu
## is the one place that clears the hand cursor.

const MENU_SCENE := "res://src/scenes/menu.tscn"
const MAIN_SCRIPT := "res://src/scripts/main.gd"
const MAP_SCENE := "res://src/scenes/map_screen.tscn"
const COMBAT_SCENE := "res://src/scenes/combat_screen.tscn"
const NPC_SCENE := "res://src/scenes/encounters/encounter_potion_seller.tscn"
const ITEM_SCENE := "res://src/scenes/combat_item_test.tscn"
const REST_SCENE := "res://src/scenes/rest_encounter.tscn"

const EXPECTED_BUTTONS := {
	"Map": "Map Test",
	"Combat Encounter": "Combat Encounter Test",
	"NPC Encounter": "NPC Encounter Test",
	"Full Run": "Full Run Test",
	"Combat Item Test": "Combat Item Test",
	"Rest Test": "Rest Test",
}


func run(t) -> void:
	var packed: PackedScene = load(MENU_SCENE)
	t.truthy("menu.tscn loads", packed)
	if packed == null:
		return

	# Pretend a test scene left the hand cursor installed; the menu must clear it.
	HandCursor.install()
	var menu := await _open_menu(t)
	t.truthy("menu opens", menu)
	if menu != null:
		t.equal("menu root is named Menu", menu.name, "Menu")
		t.truthy("menu root carries main.gd",
			menu.get_script() != null and menu.get_script().resource_path == MAIN_SCRIPT)
		t.falsy("menu clears the hand cursor", HandCursor.is_installed())

		for node_name in EXPECTED_BUTTONS:
			var button := menu.find_child(node_name, true, false) as Button
			t.truthy("button '%s' exists" % node_name, button)
			if button == null:
				continue
			t.equal("button '%s' label" % node_name, button.text.strip_edges(),
				EXPECTED_BUTTONS[node_name])

		_check_handler(t, menu, "Map", "_on_map_pressed")
		_check_handler(t, menu, "Combat Encounter", "_on_combat_pressed")
		_check_handler(t, menu, "NPC Encounter", "_on_npc_encounter_pressed")
		_check_handler(t, menu, "Full Run", "_on_full_run_pressed")
		_check_handler(t, menu, "Combat Item Test", "_on_combat_item_test_pressed")
		_check_handler(t, menu, "Rest Test", "_on_rest_test_pressed")

	# --- Combat opens the combat staging scene in combat-only mode --------------------------
	CombatScreen.return_scene_override = "res://stale.tscn"
	var combat_menu := await _open_menu(t)
	_press_button(t, combat_menu, "Combat Encounter")
	t.equal("Combat button selects combat mode", TestMode.mode, TestMode.Mode.COMBAT)
	t.equal("Combat button clears a stale return override",
		CombatScreen.return_scene_override, "")
	await _assert_scene(t, COMBAT_SCENE, "Combat")

	# --- Map opens the map in map-only mode -------------------------------------------------
	var map_menu := await _open_menu(t)
	_press_button(t, map_menu, "Map")
	t.equal("Map button selects map mode", TestMode.mode, TestMode.Mode.MAP)
	await _assert_scene(t, MAP_SCENE, "Map")

	# --- Full Run starts a fresh integrated run --------------------------------------------
	MapSession.data = MapGenerator.generate(4242)
	MapSession.get_run()
	CombatScreen.carried_energy = 3
	var full_menu := await _open_menu(t)
	_press_button(t, full_menu, "Full Run")
	t.equal("Full Run button selects full mode", TestMode.mode, TestMode.Mode.FULL)
	t.truthy("Full Run button drops the cached map", MapSession.data == null)
	t.equal("Full Run button restores the energy budget", CombatScreen.carried_energy,
		CombatScreen.START_ENERGY)
	await _assert_scene(t, MAP_SCENE, "Full Run")

	# --- NPC opens the newest encounter and returns to the menu -----------------------------
	var npc_menu := await _open_menu(t)
	_press_button(t, npc_menu, "NPC Encounter")
	t.equal("NPC button selects NPC mode", TestMode.mode, TestMode.Mode.NPC)
	await _assert_scene(t, NPC_SCENE, "NPC")

	# --- Combat Item opens the item harness -------------------------------------------------
	var item_menu := await _open_menu(t)
	_press_button(t, item_menu, "Combat Item Test")
	t.equal("Combat Item button selects combat mode", TestMode.mode, TestMode.Mode.COMBAT)
	await _assert_scene(t, ITEM_SCENE, "Combat Item")

	# --- Rest opens the rest encounter in its own mode -------------------------------------
	EncounterFlow.embed_handler = func() -> void: pass
	var rest_menu := await _open_menu(t)
	_press_button(t, rest_menu, "Rest Test")
	t.equal("Rest button selects rest mode", TestMode.mode, TestMode.Mode.REST)
	t.falsy("Rest button clears any embed handler", EncounterFlow.embed_handler.is_valid())
	t.equal("Rest returns to the menu", EncounterFlow.return_scene, MENU_SCENE)
	await _assert_scene(t, REST_SCENE, "Rest")

	MapSession.reset()
	TestMode.set_mode(TestMode.Mode.MAP)


func _open_menu(t) -> Control:
	var menu: Control = load(MENU_SCENE).instantiate()
	t.tree.root.add_child(menu)
	await t.frames(2)
	return menu


func _press_button(t, menu: Control, node_name: String) -> void:
	var button := menu.find_child(node_name, true, false) as Button
	t.truthy("'%s' can be pressed" % node_name, button)
	if button != null:
		button.pressed.emit()


func _check_handler(t, menu: Control, node_name: String, method: String) -> void:
	var button := menu.find_child(node_name, true, false) as Button
	if button == null:
		return
	var connections := button.get_signal_connection_list("pressed")
	t.equal("'%s' has one pressed handler" % node_name, connections.size(), 1)
	if connections.size() == 1:
		var target: Callable = connections[0]["callable"]
		t.equal("'%s' calls %s" % [node_name, method], target.get_method(), method)


func _assert_scene(t, path: String, label: String) -> void:
	await t.frames(3)
	var current: Node = t.tree.current_scene
	t.truthy("%s sets a current scene" % label, current)
	if current != null:
		t.equal("%s opens %s" % [label, path], current.scene_file_path, path)
		t.tree.current_scene = null
		t.discard(current)
