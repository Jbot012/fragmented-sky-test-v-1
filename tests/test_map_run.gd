extends "res://tests/harness.gd"
## Contract for the run state: where the player is, what they can see, what they can enter.
##
## Generation stays pure; everything here lives on top of a finished MapData.

const SEED := 4242


func run(t) -> void:
	var data: MapData = MapGenerator.generate(SEED)
	var run := MapRun.new(data)

	# --- initial state -----------------------------------------------------------------------
	t.equal("the run starts on the start node", run.current_id, data.start_id)
	t.check("the start node counts as visited", run.is_visited(data.nodes[data.start_id]))

	var row1 := _row(data, 1)
	var row2 := _row(data, 2)

	t.check("row 1 is visible from the start", _all(row1, run.is_visible))
	t.check("row 1 is selectable from the start", _all(row1, run.is_selectable))
	t.check("row 2 is hidden before row 1 is visited", _none(row2, run.is_visible))
	t.check("row 2 is not selectable", _none(row2, run.is_selectable))
	t.check("the start is not selectable", not run.is_selectable(data.nodes[data.start_id]))

	var start: MapNodeData = data.nodes[data.start_id]
	t.equal("the path starts on the start node", run.path.size(), 1)
	t.equal("the path holds the start id", run.path[0], data.start_id)
	t.equal("only the start's edges are revealed at first", _revealed_edges(data, run),
		start.next.size())

	# --- visiting ----------------------------------------------------------------------------
	var target: MapNodeData = row1[0]
	t.check("visiting a child succeeds", run.visit(target))
	t.equal("visiting moves the current node", run.current_id, target.id)
	t.check("the visited node is marked visited", run.is_visited(target))
	t.equal("visiting appends to the path", run.path.size(), 2)
	t.equal("the path ends on the visited node", run.path[1], target.id)
	t.check("the walked edge is on the path", run.is_path_edge(start, target))
	t.equal("visiting reveals that node's edges", _revealed_edges(data, run),
		start.next.size() + target.next.size())

	var children := _children(data, target)
	t.check("the visited node reveals its children", _all(children, run.is_visible))
	t.check("the visited node's children are selectable",
		_all(children, run.is_selectable))

	var sibling: MapNodeData = row1[1]
	t.check("an unchosen sibling stays visible", run.is_visible(sibling))
	t.check("an unchosen sibling is not selectable", not run.is_selectable(sibling))
	t.check("a revealed but untaken edge is not on the path",
		not run.is_path_edge(start, sibling))
	t.check("the trail is directional", not run.is_path_edge(target, start))

	var far: MapNodeData = _row(data, 4)[0]
	var path_before := run.path.size()
	t.check("a node out of reach cannot be visited", not run.visit(far))
	t.equal("a rejected visit leaves the current node alone", run.current_id, target.id)
	t.equal("a rejected visit leaves the path alone", run.path.size(), path_before)

	# --- edges -------------------------------------------------------------------------------
	run.visit(children[0])
	t.check("the second step joins the path", run.is_path_edge(target, children[0]))
	t.equal("the path grows by one per visit", run.path.size(), 3)
	t.check("an edge from an unvisited node stays hidden",
		not run.edge_visible(data.nodes[_row(data, 4)[0].id]))


func _row(data: MapData, row: int) -> Array[MapNodeData]:
	var nodes: Array[MapNodeData] = []
	for node in data.nodes:
		if node.row == row:
			nodes.append(node)
	return nodes


func _children(data: MapData, node: MapNodeData) -> Array[MapNodeData]:
	var nodes: Array[MapNodeData] = []
	for id in node.next:
		nodes.append(data.nodes[id])
	return nodes


func _all(nodes: Array[MapNodeData], test: Callable) -> bool:
	for node in nodes:
		if not test.call(node):
			return false
	return not nodes.is_empty()


func _none(nodes: Array[MapNodeData], test: Callable) -> bool:
	for node in nodes:
		if test.call(node):
			return false
	return true


func _revealed_edges(data: MapData, run: MapRun) -> int:
	var count := 0
	for node in data.nodes:
		if run.edge_visible(node):
			count += node.next.size()
	return count
