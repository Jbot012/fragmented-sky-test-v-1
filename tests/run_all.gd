extends SceneTree
## Headless test runner for Fragmented Sky (test-v-1).
##
## Discovers every `res://tests/test_*.gd`, runs each suite in this single engine
## process, prints a rollup, and exits 1 if anything failed.
##
##     godot --headless --path <project> --script res://tests/run_all.gd
##     godot --headless --path <project> --script res://tests/run_all.gd -- --filter=map
##     ./scripts/test.sh [--filter=map]
##
## Exit codes: 0 = all checks passed, 1 = at least one failure (or no suites).

const TESTS_DIR := "res://tests"
const HARNESS := preload("res://tests/harness.gd")
const PREFIX := "test_"
const SUFFIX := ".gd"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var filter := _filter()
	var paths := _discover(filter)
	if paths.is_empty():
		printerr("FAILED  no test suites found in %s%s" % [
			TESTS_DIR, "" if filter.is_empty() else " matching filter '%s'" % filter])
		quit(1)
		return

	var totals := {"checks": 0, "passed": 0, "failed": 0, "skipped": 0}
	var broken: Array[String] = []

	for path in paths:
		var label := path.trim_prefix(TESTS_DIR + "/").trim_suffix(SUFFIX)
		print("\n:: %s" % label)

		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			printerr("  FAIL  suite script failed to load (parse error?)")
			totals["failed"] += 1
			broken.append(label + " (load)")
			continue

		var suite: Object = script.new()
		if suite == null or not suite.has_method("run"):
			printerr("  FAIL  suite does not implement run(t)")
			totals["failed"] += 1
			broken.append(label + " (no run)")
			continue

		var harness := HARNESS.new()
		harness.bind(self, path)
		await suite.run(harness)

		var s: Dictionary = harness.summary()
		for key in totals:
			totals[key] += int(s[key])

		# A suite that asserts nothing is a silent no-op, not a pass.
		if int(s["checks"]) == 0:
			printerr("  FAIL  suite made no assertions")
			totals["failed"] += 1
			broken.append(label + " (empty)")

		if int(s["failed"]) > 0:
			broken.append(label)
			for failure in s["failures"]:
				printerr("        - %s" % failure)

	print("\n" + "=".repeat(60))
	if broken.is_empty():
		print("OK  %d suites, %d checks, %d passed, %d skipped" % [
			paths.size(), totals["checks"], totals["passed"], totals["skipped"]])
		print("=".repeat(60))
		quit(0)
	else:
		if int(totals["checks"]) > 0:
			print("FAILED  %d of %d suites, %d of %d checks failed" % [
				broken.size(), paths.size(), totals["failed"], totals["checks"]])
		else:
			print("FAILED  %d of %d suites (no checks ran)" % [broken.size(), paths.size()])
		for name in broken:
			print("  - %s" % name)
		print("=".repeat(60))
		quit(1)


## Sorted suite paths, optionally narrowed by a `--filter=<substring>` user argument.
func _discover(filter: String) -> Array[String]:
	var found: Array[String] = []
	for file in DirAccess.get_files_at(TESTS_DIR):
		if not (file.begins_with(PREFIX) and file.ends_with(SUFFIX)):
			continue
		if filter.is_empty() or file.contains(filter):
			found.append("%s/%s" % [TESTS_DIR, file])
	found.sort()
	return found


## `--filter=map` -> "map". Godot only forwards arguments after a bare `--`.
func _filter() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--filter="):
			return arg.trim_prefix("--filter=")
	return ""
