extends "res://tests/harness.gd"
## Full Run: mode routing, embedded map handoffs, fresh run and cursor scoping.
##
## The Full Run is the only mode that links map nodes to encounters, combat and rest.
## Test-v-1 embeds those scenes inside the map instead of changing scene, so the checks
## look at `EmbeddedLayer` rather than `SceneTree.current_scene`.

const MENU_SCENE := "res://src/scenes/menu.tscn"
const MAP_SCENE := "res://src/scenes/map_screen.tscn"
const COMBAT_SCENE := "res://src/scenes/combat_screen.tscn"
const ENCOUNTER_SCENE := "res://src/scenes/encounters/encounter_potion_seller.tscn"
const REST_SCENE := "res://src/scenes/rest_encounter.tscn"
const SEED := 1234


func run(t) -> void:
	# --- mode predicates ------------------------------------------------------------------
	TestMode.set_mode(TestMode.Mode.MAP)
	t.falsy("map mode does not link encounters", TestMode.links_encounters())
	t.falsy("map mode does not link combat", TestMode.links_combat())

	TestMode.set_mode(TestMode.Mode.COMBAT)
	t.falsy("combat mode does not link encounters", TestMode.links_encounters())
	t.falsy("combat mode does not link combat", TestMode.links_combat())

	TestMode.set_mode(TestMode.Mode.NPC)
	t.falsy("npc mode does not link encounters", TestMode.links_encounters())
	t.falsy("npc mode does not link combat", TestMode.links_combat())

	TestMode.set_mode(TestMode.Mode.REST)
	t.falsy("rest mode does not link encounters", TestMode.links_encounters())
	t.falsy("rest mode does not link combat", TestMode.links_combat())

	TestMode.set_mode(TestMode.Mode.FULL)
	t.check("full mode links encounters", TestMode.links_encounters())
	t.check("full mode links combat", TestMode.links_combat())

	# --- the menu starts a fresh run and clears the hand cursor ----------------------------
	MapSession.reset()
	MapSession.data = MapGenerator.generate(4242)
	MapSession.get_run()
	HandCursor.install()

	var menu: Control = load(MENU_SCENE).instantiate()
	t.tree.root.add_child(menu)
	await t.frames(2)
	t.falsy("menu clears the hand cursor", HandCursor.is_installed())

	var full_button := menu.find_child("Full Run", true, false) as Button
	t.truthy("full run button exists", full_button)
	if full_button != null:
		full_button.pressed.emit()
		t.equal("full run button selects full mode", TestMode.mode, TestMode.Mode.FULL)
		t.truthy("full run button drops the cached map", MapSession.data == null)
		await t.frames(3)
		var started: Node = t.tree.current_scene
		t.truthy("full run opens a scene", started)
		if started != null:
			t.equal("full run opens the map", started.scene_file_path, MAP_SCENE)
			t.check("the map installs the hand cursor", HandCursor.is_installed())
			t.check("a fresh full run has sky health",
				PlayerInventory.sky_health > 0
					and PlayerInventory.sky_health <= PlayerInventory.SKY_MAX_HEALTH,
				"sky=%d" % PlayerInventory.sky_health)
			t.tree.current_scene = null
			t.discard(started)
	t.discard(menu)
	MapSession.reset()

	# --- Map Test shows no sky meter and hands nothing off ---------------------------------
	TestMode.set_mode(TestMode.Mode.MAP)
	MapSession.data = MapGenerator.generate(SEED)
	var map_plain: Control = load(MAP_SCENE).instantiate()
	t.tree.root.add_child(map_plain)
	await t.frames(3)

	t.falsy("map test hides the sky HUD", (map_plain.get_node("SkyHUD") as Control).visible)
	t.check("map test offers a return to menu",
		(map_plain.get_node("%ReturnButton") as Button).visible)
	var plain_run := MapSession.get_run()
	var plain_random := _first_of_type(MapSession.data, MapNodeData.Type.RANDOM)
	var plain_trail := _path_to(MapSession.data, plain_random)
	if plain_random == null or plain_trail.size() < 2:
		t.skip("the map has a reachable random node", "seed %d" % SEED)
	else:
		_walk_to_parent(plain_run, plain_trail)
		map_plain.call("_on_node_pressed", plain_random)
		await t.frames(2)

		var layer := map_plain.get_node("%EmbeddedLayer") as Control
		t.falsy("map-only mode does not embed a random encounter", layer.visible)
		t.check("map-only mode stays in the map scene", t.tree.current_scene == null)
		t.check("the random node is still visited", plain_run.is_visited(plain_random))
	t.discard(map_plain)
	MapSession.reset()

	# --- a full-run combat node embeds combat ----------------------------------------------
	TestMode.set_mode(TestMode.Mode.FULL)
	MapSession.data = MapGenerator.generate(SEED)
	var map: Control = load(MAP_SCENE).instantiate()
	t.tree.root.add_child(map)
	await t.frames(3)

	t.check("full run shows the sky HUD", (map.get_node("SkyHUD") as Control).visible)
	t.check("full run offers a return to menu",
		(map.get_node("%ReturnButton") as Button).visible)
	var run := MapSession.get_run()
	var combat_node := _first_selectable(run, MapNodeData.Type.COMBAT)
	t.truthy("the start has a selectable combat node", combat_node)
	if combat_node != null:
		map.call("_on_node_pressed", combat_node)
		await t.frames(3)

		var layer := map.get_node("%EmbeddedLayer") as Control
		t.check("a combat node shows the embedded layer", layer.visible)
		t.equal("a combat node embeds combat", _embedded_path(map), COMBAT_SCENE)
		t.check("the full run stays in the map scene", t.tree.current_scene == null)
		var combat := layer.get_child(0)
		if combat != null:
			t.equal("embedded combat offers a return to the map",
				(combat.get_node("%ReturnButton") as Button).text, "RETURN TO MAP")
			t.equal("embedded combat offers Skip",
				(combat.get_node("%MenuButton") as Button).text, "Skip")

			# Spending energy in one fight must leave the next fight short.
			combat.energy = 7
			combat.call("_exit_combat")
			await t.frames(2)
			t.falsy("leaving combat restores the map", layer.visible)
			t.equal("the full run keeps the spent energy",
				CombatScreen.carried_energy, 7)

			var next_node := _first_selectable(run, MapNodeData.Type.COMBAT)
			t.truthy("another combat node is reachable", next_node)
			if next_node != null:
				map.call("_on_node_pressed", next_node)
				await t.frames(3)
				t.check("the next combat shows the embedded layer", layer.visible)
				var next_combat := layer.get_child(0)
				t.truthy("the next combat is embedded", next_combat)
				if next_combat != null:
					t.equal("the next combat starts with the carried energy",
						next_combat.energy, 7)

					# Esc closes the embedded fight and restores the map, not the menu.
					var esc := InputEventKey.new()
					esc.keycode = KEY_ESCAPE
					esc.pressed = true
					t.tree.root.push_input(esc, true)
					await t.frames(2)
					t.falsy("Esc closes the embedded fight", layer.visible)
					t.check("Esc stays in the map scene", t.tree.current_scene == null)
	t.discard(map)
	MapSession.reset()

	# --- isolated combat ignores the full-run energy ----------------------------------------
	TestMode.set_mode(TestMode.Mode.COMBAT)
	var isolated: CombatScreen = load(COMBAT_SCENE).instantiate()
	t.tree.root.add_child(isolated)
	await t.frames(2)
	t.equal("isolated combat starts full despite carried energy", isolated.energy,
		CombatScreen.START_ENERGY)
	t.discard(isolated)
	await t.frames(2)

	# --- a fresh run resets the budget ------------------------------------------------------
	CombatScreen.reset_run_energy()
	t.equal("a fresh run restores the energy budget", CombatScreen.carried_energy,
		CombatScreen.START_ENERGY)
	MapSession.reset()

	# --- a full-run random node embeds the potion seller -----------------------------------
	TestMode.set_mode(TestMode.Mode.FULL)
	MapSession.data = MapGenerator.generate(SEED)
	var map_random: Control = load(MAP_SCENE).instantiate()
	t.tree.root.add_child(map_random)
	await t.frames(3)

	var random_run := MapSession.get_run()
	var random_node := _first_of_type(MapSession.data, MapNodeData.Type.RANDOM)
	var trail := _path_to(MapSession.data, random_node)
	t.truthy("the map has a random node", random_node != null)
	if random_node == null or trail.size() < 2:
		t.skip("the random node has a parent", "seed %d" % SEED)
	else:
		_walk_to_parent(random_run, trail)
		map_random.call("_refresh", random_run)
		map_random.call("_on_node_pressed", random_node)
		await t.frames(3)

		var layer := map_random.get_node("%EmbeddedLayer") as Control
		t.check("a random node shows the embedded layer", layer.visible)
		t.equal("a random node embeds the potion seller", _embedded_path(map_random),
			ENCOUNTER_SCENE)
		t.check("the encounter stays in the map scene", t.tree.current_scene == null)
		var encounter := layer.get_child(0)
		if encounter != null:
			var skip := encounter.get_node("%MenuButton") as Button
			t.equal("embedded encounter offers Skip", skip.text, "Skip")
			skip.pressed.emit()
			await t.frames(2)
			t.falsy("Skip closes the embedded encounter", layer.visible)
	t.discard(map_random)
	MapSession.reset()

	# --- a full-run rest node embeds the rest encounter ------------------------------------
	TestMode.set_mode(TestMode.Mode.FULL)
	MapSession.data = MapGenerator.generate(SEED)
	var map_rest: Control = load(MAP_SCENE).instantiate()
	t.tree.root.add_child(map_rest)
	await t.frames(3)

	var rest_run := MapSession.get_run()
	var rest_node := _first_of_type(MapSession.data, MapNodeData.Type.REST)
	var rest_trail := _path_to(MapSession.data, rest_node)
	t.truthy("the map has a rest node", rest_node != null)
	if rest_node == null or rest_trail.size() < 2:
		t.skip("the rest node has a parent", "seed %d" % SEED)
	else:
		_walk_to_parent(rest_run, rest_trail)
		map_rest.call("_refresh", rest_run)
		map_rest.call("_on_node_pressed", rest_node)
		await t.frames(3)

		var layer := map_rest.get_node("%EmbeddedLayer") as Control
		t.check("a rest node shows the embedded layer", layer.visible)
		t.equal("a rest node embeds the rest encounter", _embedded_path(map_rest), REST_SCENE)
		var rest := layer.get_child(0)
		if rest != null:
			t.truthy("the embedded rest scene offers choices",
				rest.get_node_or_null("%PrayButton") is Button)
			t.falsy("the embedded rest hides the test return button",
				(rest.get_node("%ReturnButton") as Button).visible)
		map_rest.call("_close_embedded")
		await t.frames(2)
		t.falsy("closing the rest encounter restores the map", layer.visible)
	t.discard(map_rest)
	MapSession.reset()

	# --- the boss embeds combat, preserving test-v-1's boss fight --------------------------
	TestMode.set_mode(TestMode.Mode.FULL)
	MapSession.data = MapGenerator.generate(SEED)
	var map_boss: Control = load(MAP_SCENE).instantiate()
	t.tree.root.add_child(map_boss)
	await t.frames(3)

	var boss_run := MapSession.get_run()
	var boss: MapNodeData = MapSession.data.nodes[MapSession.data.boss_id]
	var boss_trail := _path_to(MapSession.data, boss)
	t.truthy("the boss has a parent", boss_trail.size() >= 2)
	if boss_trail.size() >= 2:
		_walk_to_parent(boss_run, boss_trail)
		map_boss.call("_refresh", boss_run)
		map_boss.call("_on_node_pressed", boss)
		await t.frames(3)

		t.check("clicking the boss visits it", boss_run.current_id == boss.id)
		var layer := map_boss.get_node("%EmbeddedLayer") as Control
		t.check("clicking the boss shows the embedded layer", layer.visible)
		t.equal("clicking the boss embeds combat", _embedded_path(map_boss), COMBAT_SCENE)
		map_boss.call("_close_embedded")
	t.discard(map_boss)
	MapSession.reset()

	TestMode.set_mode(TestMode.Mode.MAP)


func _walk_to_parent(run: MapRun, trail: Array[MapNodeData]) -> void:
	run.path.clear()
	for i in trail.size() - 1:
		run.path.append(trail[i].id)
	run.current_id = trail[trail.size() - 2].id


func _embedded_path(map: Control) -> String:
	var layer := map.get_node("%EmbeddedLayer") as Control
	if layer == null or layer.get_child_count() == 0:
		return ""
	return layer.get_child(0).scene_file_path


## The first selectable node of `type`, or null when the current node has no such child.
func _first_selectable(run: MapRun, type: int) -> MapNodeData:
	for node in run.data.nodes:
		if node.type == type and run.is_selectable(node):
			return node
	return null


## The first node of `type` in generation order, regardless of reachability from the start.
func _first_of_type(data: MapData, type: int) -> MapNodeData:
	for node in data.nodes:
		if node.type == type:
			return node
	return null


## Breadth-first path from the start to `target`, inclusive. Empty when unreachable.
func _path_to(data: MapData, target: MapNodeData) -> Array[MapNodeData]:
	var empty: Array[MapNodeData] = []
	if target == null:
		return empty
	var start: MapNodeData = data.nodes[data.start_id]
	var frontier: Array[MapNodeData] = [start]
	var came_from := {start.id: -1}
	while not frontier.is_empty():
		var node: MapNodeData = frontier.pop_front()
		if node.id == target.id:
			var path: Array[MapNodeData] = []
			var at := node.id
			while at != -1:
				path.push_front(data.nodes[at])
				at = came_from[at]
			return path
		for child_id in node.next:
			if not came_from.has(child_id):
				came_from[child_id] = node.id
				frontier.append(data.nodes[child_id])
	return empty
