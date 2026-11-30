extends "res://tests/harness.gd"
## View-level contract for the generated map: icons, revealed lines, clicking, persistence,
## regeneration.
##
## The generator suite owns the graph rules and test_map_run owns the progress rules. This
## suite pins what the scene shows and how clicks and the regenerate button behave.

const MAP_SCENE := "res://src/scenes/map_screen.tscn"
const MENU_SCENE := "res://src/scenes/menu.tscn"
const SCREEN_SCRIPT := "res://src/scripts/map/map_screen.gd"
const PINNED_SEED := 4242

const ICONS := {
	MapNodeData.Type.COMBAT: "res://assets/map/map_icon_3_Enemy_equal-normal.png",
	MapNodeData.Type.RANDOM: "res://assets/map/map_icon_2_random_encounter.png",
	MapNodeData.Type.REST: "res://assets/map/map_icon_1_camp.png",
	MapNodeData.Type.BOSS: "res://assets/map/map_icon_4_Enemy_equal-Boss.png",
}


func run(t) -> void:
	TestMode.set_mode(TestMode.Mode.MAP)
	MapSession.reset()
	MapSession.data = MapGenerator.generate(PINNED_SEED)

	var screen: Control = load(MAP_SCENE).instantiate()
	t.tree.root.add_child(screen)
	await t.frames(3)

	t.truthy("map screen carries map_screen.gd",
		screen.get_script() != null and screen.get_script().resource_path == SCREEN_SCRIPT)
	t.check("map screen installs the hand cursor", HandCursor.is_installed())
	t.falsy("map-only mode leaves encounters unlinked", TestMode.links_encounters())
	t.falsy("map-only mode leaves combat unlinked", TestMode.links_combat())

	var node_layer := screen.find_child("NodeLayer", true, false) as Control
	var connections := screen.find_child("Connections", true, false) as Control
	var sc := screen.find_child("ScrollContainer", true, false) as ScrollContainer
	t.truthy("node layer exists", node_layer)
	t.truthy("connections layer exists", connections)
	t.truthy("scroll container exists", sc)
	if node_layer == null or connections == null or sc == null:
		t.discard(screen)
		MapSession.reset()
		return

	var data: MapData = MapSession.data
	var run := MapSession.get_run()
	var icons := _icons_by_center(node_layer)
	t.equal("one icon per non-start node", node_layer.get_child_count(), data.nodes.size() - 1)

	# --- every icon sits on its node and shows the right art --------------------------------
	var misplaced := 0
	var wrong_art := 0
	var hidden := 0
	var selectable := 0
	for node in data.nodes:
		if node.type == MapNodeData.Type.START:
			continue
		var icon: TextureRect = _icon_at(icons, node.position)
		if icon == null:
			misplaced += 1
			continue
		if icon.texture == null or icon.texture.resource_path != ICONS[node.type]:
			wrong_art += 1
		if not icon.visible:
			hidden += 1
		if icon.mouse_filter == Control.MOUSE_FILTER_STOP:
			selectable += 1

	t.check("every node has an icon at its slot", misplaced == 0, "misplaced=%d" % misplaced)
	t.check("every icon matches its node type", wrong_art == 0, "wrong_art=%d" % wrong_art)
	t.equal("only revealed nodes are drawn", hidden, _count_not_visible(data, run))
	t.equal("only selectable nodes accept input", selectable, _count_selectable(data, run))
	t.check("the start's children are the only selectable nodes",
		selectable == data.nodes[data.start_id].next.size(), "selectable=%d" % selectable)

	var boss_icon: TextureRect = _icon_at(icons, MapGenerator.BOSS_POS)
	if boss_icon != null:
		t.equal("boss icon uses the boss size", boss_icon.size, Vector2(180.0, 180.0))

		var normal_icon: TextureRect = null
		for node in data.nodes:
			if node.type == MapNodeData.Type.START or node.type == MapNodeData.Type.BOSS:
				continue
			normal_icon = _icon_at(icons, node.position)
			if normal_icon != null:
				break
		t.truthy("a normal icon was found", normal_icon)
		if normal_icon != null:
			t.check("boss icon is larger than a normal icon",
				boss_icon.size.x > normal_icon.size.x and boss_icon.size.y > normal_icon.size.y,
				"boss=%s normal=%s" % [boss_icon.size, normal_icon.size])

	# --- lines -------------------------------------------------------------------------------
	t.equal("one line per revealed edge", int(connections.call("line_count")),
		_revealed_edges(data, run))

	# --- clicking a node ---------------------------------------------------------------------
	var first: MapNodeData = _row(data, 1)[0]
	var first_icon: TextureRect = _icon_at(icons, first.position)
	t.truthy("a row-1 icon is on screen", first_icon)
	if first_icon != null:
		_click(t, first_icon)
		await t.frames(2)

		t.check("clicking a selectable node visits it", run.is_visited(first))
		t.equal("clicking moves the current node", run.current_id, first.id)
		t.equal("clicking redraws the revealed edges", int(connections.call("line_count")),
			_revealed_edges(data, run))

		var revealed_row := 0
		for node in _row(data, 2):
			if run.is_visible(node):
				revealed_row += 1
		t.check("clicking reveals the next row", revealed_row > 0, "revealed=%d" % revealed_row)

		var sibling: MapNodeData = _row(data, 1)[1]
		var sibling_icon: TextureRect = _icon_at(icons, sibling.position)
		if sibling_icon != null:
			t.check("an unchosen sibling stays drawn", sibling_icon.visible)
			t.check("an unchosen sibling is dimmed", sibling_icon.modulate.a < 0.99,
				"alpha=%.2f" % sibling_icon.modulate.a)
			t.equal("an unchosen sibling is not clickable", sibling_icon.mouse_filter,
				Control.MOUSE_FILTER_IGNORE)

		# --- the walked trail ---------------------------------------------------------------
		t.equal("the first walked edge is lit", int(connections.call("path_line_count")), 1)
		if sibling_icon != null:
			t.check("a visited node outshines an unchosen branch",
				first_icon.modulate.a > sibling_icon.modulate.a,
				"visited=%.2f branch=%.2f" % [first_icon.modulate.a, sibling_icon.modulate.a])

		var child: MapNodeData = null
		for node in _row(data, 2):
			if first.next.has(node.id):
				child = node
				break
		var child_icon: TextureRect = _icon_at(icons, child.position) if child != null else null
		t.truthy("the visited node has a child icon", child_icon)
		if child_icon != null:
			_click(t, child_icon)
			await t.frames(2)
			t.equal("a second step extends the trail", int(connections.call("path_line_count")), 2)
			t.check("the second walked edge is on the path", run.is_path_edge(first, child))
			t.equal("the trail recolours revealed edges instead of adding lines",
				int(connections.call("line_count")), _revealed_edges(data, run))
			t.near("a node you left stays lit", first_icon.modulate.a, 0.8, 0.01)

		# --- the view follows the player -----------------------------------------------------
		var before_focus: int = sc.scroll_vertical
		screen.call("_focus", _row(data, 6)[0])
		await t.frames(2)
		t.check("focusing a node scrolls it into view", sc.scroll_vertical < before_focus,
			"%d -> %d" % [before_focus, sc.scroll_vertical])

		screen.call("_focus", data.nodes[data.boss_id])
		await t.frames(2)
		t.equal("focusing past the top clamps to zero", sc.scroll_vertical, 0)

	# --- the scroll range survives the new content layer ------------------------------------
	var bar := sc.get_v_scroll_bar()
	t.check("content still overflows vertically", bar.max_value - bar.page > 1.0,
		"range=%.1f" % (bar.max_value - bar.page))

	# --- regenerate button -------------------------------------------------------------------
	var button := screen.find_child("RegenerateButton", true, false) as Button
	t.truthy("regenerate button exists", button)
	if button != null:
		t.equal("regenerate button is pinned to the top-right", button.anchor_left, 1.0)
		t.check("regenerate button sits outside the scroll area",
			button.get_parent() == screen, "parent=%s" % button.get_parent())

		var seed_before := data.seed
		button.pressed.emit()
		await t.frames(3)
		var after: MapData = MapSession.data
		t.check("regenerate rolls a new seed", after.seed != seed_before,
			"%d -> %d" % [seed_before, after.seed])
		t.equal("regenerate rebuilds the icons", node_layer.get_child_count(), after.nodes.size() - 1)

		var after_run := MapSession.get_run()
		t.equal("regenerate resets progress", after_run.current_id, after.start_id)
		t.equal("regenerate hides everything but the first row",
			int(connections.call("line_count")), after.nodes[after.start_id].next.size())

		var after_range := sc.get_v_scroll_bar().max_value - sc.get_v_scroll_bar().page
		t.near("regenerate snaps back to the bottom", float(sc.scroll_vertical), after_range)

	# --- persistence: reopening the screen keeps the map and the progress --------------------
	MapSession.get_run().visit(_row(MapSession.data, 1)[0])
	var seed_now := MapSession.data.seed
	var current_now := MapSession.get_run().current_id
	t.discard(screen)

	var reopened: Control = load(MAP_SCENE).instantiate()
	t.tree.root.add_child(reopened)
	await t.frames(3)
	t.equal("reopening keeps the same seed", MapSession.data.seed, seed_now)
	t.equal("reopening keeps the player position", MapSession.get_run().current_id, current_now)

	var reopened_layer := reopened.find_child("NodeLayer", true, false) as Control
	if reopened_layer != null:
		t.equal("reopening rebuilds the same node count",
			reopened_layer.get_child_count(), MapSession.data.nodes.size() - 1)
		var visited_icon := _icon_at(_icons_by_center(reopened_layer),
			MapSession.data.nodes[current_now].position)
		t.truthy("reopening keeps the visited node drawn", visited_icon != null and visited_icon.visible)

	t.discard(reopened)
	MapSession.reset()

	# --- map-only mode does not hand off to an encounter ------------------------------------
	MapSession.data = MapGenerator.generate(PINNED_SEED)
	var plain: Control = load(MAP_SCENE).instantiate()
	t.tree.root.add_child(plain)
	await t.frames(3)
	var plain_run := MapSession.get_run()
	var random_node := _first_of_type(MapSession.data, MapNodeData.Type.RANDOM)
	var trail := _path_to(MapSession.data, random_node)
	t.truthy("the pinned map has a random node", random_node != null)
	if random_node == null or trail.size() < 2:
		t.skip("the random node has a parent", "seed %d" % PINNED_SEED)
	else:
		var parent: MapNodeData = trail[trail.size() - 2]
		plain_run.path.clear()
		for i in trail.size() - 1:
			plain_run.path.append(trail[i].id)
		plain_run.current_id = parent.id
		plain.call("_refresh", plain_run)
		plain.call("_on_node_pressed", random_node)
		await t.frames(2)
		t.check("map-only mode does not launch an encounter",
			t.tree.current_scene == null, "scene=%s" % t.tree.current_scene)
		t.check("the random node is still visited", plain_run.is_visited(random_node))
	t.discard(plain)
	MapSession.reset()

	# --- Escape returns to the menu ----------------------------------------------------------
	MapSession.data = MapGenerator.generate(PINNED_SEED)
	var esc_screen: Control = load(MAP_SCENE).instantiate()
	t.tree.root.add_child(esc_screen)
	await t.frames(3)

	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	t.tree.root.push_input(esc, true)
	await t.frames(3)

	if t.truthy("Escape opens the menu scene", t.tree.current_scene != null):
		t.equal("Escape returns to the menu", t.tree.current_scene.scene_file_path,
			MENU_SCENE)

	t.tree.unload_current_scene()
	t.discard(esc_screen)
	MapSession.reset()


func _click(t, control: Control) -> void:
	var at := control.get_global_rect().get_center()

	var hover := InputEventMouseMotion.new()
	hover.position = at
	hover.global_position = at
	t.tree.root.push_input(hover, true)

	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = at
	press.global_position = at
	t.tree.root.push_input(press, true)

	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = at
	release.global_position = at
	t.tree.root.push_input(release, true)


func _row(data: MapData, row: int) -> Array[MapNodeData]:
	var nodes: Array[MapNodeData] = []
	for node in data.nodes:
		if node.row == row:
			nodes.append(node)
	return nodes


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


func _count_not_visible(data: MapData, run: MapRun) -> int:
	var count := 0
	for node in data.nodes:
		if node.type != MapNodeData.Type.START and not run.is_visible(node):
			count += 1
	return count


func _count_selectable(data: MapData, run: MapRun) -> int:
	var count := 0
	for node in data.nodes:
		if node.type != MapNodeData.Type.START and run.is_selectable(node):
			count += 1
	return count


func _revealed_edges(data: MapData, run: MapRun) -> int:
	var count := 0
	for node in data.nodes:
		if run.edge_visible(node):
			count += node.next.size()
	return count


func _icons_by_center(layer: Control) -> Array[TextureRect]:
	var icons: Array[TextureRect] = []
	for child in layer.get_children():
		if child is TextureRect:
			icons.append(child)
	return icons


## The icon whose centre matches `position`, or null.
func _icon_at(icons: Array[TextureRect], position: Vector2) -> TextureRect:
	for icon in icons:
		if icon.position + icon.size / 2.0 == position:
			return icon
	return null
