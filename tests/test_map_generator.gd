extends "res://tests/harness.gd"
## Contract for the procedural map generator (src/scripts/map/map_generator.gd).
##
## Generation is pure and seeded, so the same seed must always produce the same graph.
## Every invariant is audited across many seeds; the suite reports only the first failing
## seed per rule so the output stays readable.

const SEEDS := 200
const ROWS := 10

const COLUMN_X: Array[float] = [149.0, 329.0, 509.0, 689.0]
const START_POS := Vector2(419.0, 1700.0)
const BOSS_POS := Vector2(419.0, 320.0)
const ROW_Y: Array[float] = [
	0.0,
	1575.0, 1449.0, 1324.0, 1198.0, 1073.0,
	947.0, 822.0, 696.0, 571.0, 445.0,
]

const REST_MIN_ROW := 3

const RULES: Array[String] = [
	"boss sits at the fixed slot",
	"boss is the boss type",
	"start sits at the fixed slot",
	"rows hold 2-4 nodes",
	"every node uses a legal slot",
	"no two nodes share a slot",
	"every edge advances exactly one row",
	"every edge moves at most one column",
	"every node has a parent and a child",
	"all nodes are reachable from the start",
	"every node can reach the boss",
	"no rest site before row 3",
	"no rest site in rows 8-9",
	"both nodes before the boss are rest sites",
	"at most one rest site per row outside the final row",
]


func run(t) -> void:
	var first_bad := {}
	for seed in SEEDS:
		var data: MapData = MapGenerator.generate(seed)
		for rule in _audit(data):
			if not first_bad.has(rule):
				first_bad[rule] = seed

	for rule in RULES:
		t.check(rule, not first_bad.has(rule),
			"first failing seed=%d" % int(first_bad.get(rule, -1)))

	# --- determinism -------------------------------------------------------------------------
	var a: MapData = MapGenerator.generate(12345)
	var b: MapData = MapGenerator.generate(12345)
	t.equal("same seed produces the same graph", _fingerprint(a), _fingerprint(b))
	t.equal("the seed is stored on the result", a.seed, 12345)
	t.check("a different seed produces a different graph",
		_fingerprint(a) != _fingerprint(MapGenerator.generate(54321)))


func _audit(data: MapData) -> Array[String]:
	var bad: Array[String] = []
	var boss: MapNodeData = data.nodes[data.boss_id]
	var start: MapNodeData = data.nodes[data.start_id]

	if boss.position != BOSS_POS:
		bad.append("boss sits at the fixed slot")
	if boss.type != MapNodeData.Type.BOSS:
		bad.append("boss is the boss type")
	if start.position != START_POS:
		bad.append("start sits at the fixed slot")

	# --- slots ------------------------------------------------------------------------------
	var per_row := {}
	var seen_slots := {}
	for node in data.nodes:
		if node.row == 0 or node.row == ROWS + 1:
			continue
		per_row[node.row] = int(per_row.get(node.row, 0)) + 1

		var legal_x := COLUMN_X.has(node.position.x)
		var legal_y := is_equal_approx(node.position.y, ROW_Y[node.row])
		if not legal_x or not legal_y:
			bad.append("every node uses a legal slot")

		var key := "%d:%d" % [node.row, node.col]
		if seen_slots.has(key):
			bad.append("no two nodes share a slot")
		seen_slots[key] = true

	for row in range(1, ROWS + 1):
		var count := int(per_row.get(row, 0))
		if count < 2 or count > 4:
			bad.append("rows hold 2-4 nodes")

	# --- edges ------------------------------------------------------------------------------
	# Start (row 0) and boss (row ROWS + 1) carry col -1, so column distance only applies
	# between grid rows.
	var has_parent := {}
	for node in data.nodes:
		for nxt in node.next:
			var child: MapNodeData = data.nodes[nxt]
			has_parent[nxt] = true
			if child.row != node.row + 1:
				bad.append("every edge advances exactly one row")
			if node.col >= 0 and child.col >= 0 and absi(child.col - node.col) > 1:
				bad.append("every edge moves at most one column")

	for node in data.nodes:
		var needs_parent := node.id != data.start_id
		var needs_child := node.id != data.boss_id
		if needs_parent and not has_parent.has(node.id):
			bad.append("every node has a parent and a child")
		if needs_child and node.next.is_empty():
			bad.append("every node has a parent and a child")

	# --- connectivity -----------------------------------------------------------------------
	var from_start := _reachable(data, data.start_id)
	if from_start.size() != data.nodes.size():
		bad.append("all nodes are reachable from the start")

	var to_boss := _reachable_reverse(data, data.boss_id)
	if to_boss.size() != data.nodes.size():
		bad.append("every node can reach the boss")

	# --- types ------------------------------------------------------------------------------
	var rests_per_row := {}
	for node in data.nodes:
		if node.type != MapNodeData.Type.REST:
			continue
		if node.row < REST_MIN_ROW:
			bad.append("no rest site before row 3")
		rests_per_row[node.row] = int(rests_per_row.get(node.row, 0)) + 1

	for row in rests_per_row:
		if row == ROWS:
			continue
		if int(rests_per_row[row]) > 1:
			bad.append("at most one rest site per row outside the final row")
		if row == ROWS - 2 or row == ROWS - 1:
			bad.append("no rest site in rows 8-9")

	var final_row_nodes := 0
	for node in data.nodes:
		if node.row == ROWS:
			final_row_nodes += 1
	if final_row_nodes != 2 or int(rests_per_row.get(ROWS, 0)) != final_row_nodes:
		bad.append("both nodes before the boss are rest sites")

	return bad


## Node ids reached by following `next` edges from `from`.
func _reachable(data: MapData, from: int) -> Dictionary:
	var seen := {from: true}
	var stack: Array[int] = [from]
	while not stack.is_empty():
		var id: int = stack.pop_back()
		for nxt in data.nodes[id].next:
			if not seen.has(nxt):
				seen[nxt] = true
				stack.append(nxt)
	return seen


## Node ids that can reach `to`, by walking the graph backwards.
func _reachable_reverse(data: MapData, to: int) -> Dictionary:
	var parents := {}
	for node in data.nodes:
		for nxt in node.next:
			if not parents.has(nxt):
				parents[nxt] = []
			parents[nxt].append(node.id)

	var seen := {to: true}
	var stack: Array[int] = [to]
	while not stack.is_empty():
		var id: int = stack.pop_back()
		for parent in parents.get(id, []):
			if not seen.has(parent):
				seen[parent] = true
				stack.append(parent)
	return seen


func _fingerprint(data: MapData) -> String:
	var parts: Array[String] = []
	for node in data.nodes:
		var next_ids: Array[String] = []
		for nxt in node.next:
			next_ids.append(str(nxt))
		parts.append("%d|%d|%d|%s|%d|%s" % [
			node.id, node.row, node.col, node.position, node.type, ",".join(next_ids)])
	return ";".join(parts)
