extends RefCounted
## Minimal headless test harness for Fragmented Sky (test-v-1).
##
## No third-party addon: every suite is a plain GDScript class that extends this file,
## receives the runner's SceneTree, and prints PASS/FAIL lines plus a summary.
## See tests/README.md for the copy-paste template.
##
## Suites are instantiated by tests/run_all.gd, which supplies the tree:
##
##     func run(t) -> void:
##         t.check("something is true", 1 + 1 == 2)

var tree: SceneTree
var suite_name := "suite"

var _checks := 0
var _passed := 0
var _failed := 0
var _skipped := 0
var _failures: Array[String] = []


func bind(p_tree: SceneTree, p_name: String) -> void:
	tree = p_tree
	suite_name = p_name


## Let layout, deferred calls and signals settle. Await it: `await t.frames(3)`.
func frames(count: int = 3) -> void:
	for i in count:
		await tree.process_frame


func check(label: String, ok: bool, detail: String = "") -> bool:
	_checks += 1
	if ok:
		_passed += 1
		print("  PASS  %s" % label)
	else:
		_failed += 1
		_failures.append(label)
		var suffix := "" if detail.is_empty() else " :: " + detail
		printerr("  FAIL  %s%s" % [label, suffix])
	return ok


func equal(label: String, actual: Variant, expected: Variant) -> bool:
	return check(label, actual == expected, "actual=%s expected=%s" % [actual, expected])


func near(label: String, actual: float, expected: float, tolerance: float = 2.0) -> bool:
	return check(label, absf(actual - expected) <= tolerance,
		"actual=%.2f expected=%.2f tolerance=%.2f" % [actual, expected, tolerance])


func truthy(label: String, value: Variant) -> bool:
	return check(label, _as_bool(value), "value=%s" % [value])


func falsy(label: String, value: Variant) -> bool:
	return check(label, not _as_bool(value), "value=%s" % [value])


## Variant-safe truthiness. `bool(object)` is not a valid conversion, so objects are judged
## by validity instead — a freed instance must read as false, not crash the suite.
func _as_bool(value: Variant) -> bool:
	if value == null:
		return false
	if value is Object:
		return is_instance_valid(value)
	if value is bool:
		return value
	if value is int or value is float:
		return value != 0
	if value is String or value is StringName or value is NodePath:
		return not String(value).is_empty()
	return true


func skip(label: String, reason: String = "") -> void:
	_checks += 1
	_skipped += 1
	print("  SKIP  %s%s" % [label, "" if reason.is_empty() else " (%s)" % reason])


## Detach and free a node the suite added to the tree, so the next suite starts clean.
func discard(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func summary() -> Dictionary:
	return {
		"suite": suite_name,
		"checks": _checks,
		"passed": _passed,
		"failed": _failed,
		"skipped": _skipped,
		"failures": _failures.duplicate(),
	}
