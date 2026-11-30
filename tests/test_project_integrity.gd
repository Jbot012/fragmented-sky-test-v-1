extends "res://tests/harness.gd"
## Guards the invariants AGENTS.md calls out as fragile.
##
## Resource UIDs (`.uid` files, `uid://` references) and imported assets are load-bearing in
## this project: deleting one silently breaks every scene that points at it, usually as a
## blank node rather than an error. These checks fail loudly instead.

const SRC_DIR := "res://src"
const SCENES_DIR := "res://src/scenes"


func run(t) -> void:
	var project_file := "res://project.godot"
	t.check("project.godot is readable", FileAccess.file_exists(project_file))

	var project_name: String = str(ProjectSettings.get_setting("application/config/name", ""))
	t.check("project has a name", not project_name.is_empty(), "application/config/name='%s'" % project_name)

	# --- main scene resolves through its UID -------------------------------------------------
	var main_scene: String = str(ProjectSettings.get_setting("application/run/main_scene", ""))
	var main_path := _resolve(main_scene)
	t.check("main scene resolves to a file", main_path != "" and FileAccess.file_exists(main_path),
		"setting='%s' resolved='%s'" % [main_scene, main_path])
	if main_path != "":
		var packed: PackedScene = load(main_path)
		t.truthy("main scene loads", packed)
		if packed != null:
			var node: Node = packed.instantiate()
			t.check("main scene root is a Control", node is Control, "root=%s" % node.get_class())
			t.check("main scene root carries a script", node.get_script() != null)
			node.free()

	# --- every scene loads -------------------------------------------------------------------
	var scenes := _files(SCENES_DIR, ".tscn")
	t.truthy("scenes exist under %s" % SCENES_DIR, not scenes.is_empty())
	for scene_path in scenes:
		var scene: PackedScene = load(scene_path)
		t.truthy("%s loads" % scene_path.get_file(), scene)
		if scene != null:
			var instance: Node = scene.instantiate()
			t.truthy("%s instantiates" % scene_path.get_file(), instance != null)
			if instance != null:
				instance.free()

	# --- every external resource a scene points at still exists ------------------------------
	var missing: Array[String] = []
	for scene_path in scenes:
		for ref in _ext_resource_paths(scene_path):
			if not ResourceLoader.exists(ref):
				missing.append("%s -> %s" % [scene_path.get_file(), ref])
	t.check("all scene ext_resources exist", missing.is_empty(), ", ".join(missing))

	# --- script UIDs referenced by scenes match the script's .uid file -----------------------
	var mismatched: Array[String] = []
	for scene_path in scenes:
		for pair in _script_uids(scene_path):
			var script_path: String = pair[1]
			var declared: String = pair[0]
			var uid_file := script_path + ".uid"
			if not FileAccess.file_exists(uid_file):
				mismatched.append("%s has no .uid" % script_path)
				continue
			var on_disk := FileAccess.get_file_as_string(uid_file).strip_edges()
			if on_disk != declared:
				mismatched.append("%s declares %s, file says %s" % [
					scene_path.get_file(), declared, on_disk])
	t.check("scene script UIDs match .uid files", mismatched.is_empty(), ", ".join(mismatched))

	# --- every script keeps a tracked .uid sibling ------------------------------------------
	var orphans: Array[String] = []
	for root in [SRC_DIR, "res://tests"]:
		for script_path in _files(root, ".gd"):
			if not FileAccess.file_exists(script_path + ".uid"):
				orphans.append(script_path)
	t.check("every script has a .uid file", orphans.is_empty(), ", ".join(orphans))


## `uid://x` -> `res://path`, or the input unchanged when it is already a res:// path.
func _resolve(ref: String) -> String:
	if not ref.begins_with("uid://"):
		return ref
	var id := ResourceUID.text_to_id(ref)
	if id == ResourceUID.INVALID_ID or not ResourceUID.has_id(id):
		return ""
	return ResourceUID.get_id_path(id)


func _files(root: String, suffix: String) -> Array[String]:
	var found: Array[String] = []
	var dir := DirAccess.open(root)
	if dir == null:
		return found
	dir.list_dir_begin()
	var file := dir.get_next()
	while file != "":
		var full := root.path_join(file)
		if dir.current_is_dir():
			if not file.begins_with("."):
				found.append_array(_files(full, suffix))
		elif file.ends_with(suffix):
			found.append(full)
		file = dir.get_next()
	dir.list_dir_end()
	found.sort()
	return found


## Every `path="res://..."` in a scene, deduplicated.
func _ext_resource_paths(scene_path: String) -> Array[String]:
	var refs: Array[String] = []
	for line in FileAccess.get_file_as_string(scene_path).split("\n"):
		if not line.begins_with("[ext_resource"):
			continue
		var marker := line.find("path=\"res://")
		if marker == -1:
			continue
		var start := marker + "path=\"".length()
		var stop := line.find("\"", start)
		if stop == -1:
			continue
		var ref := line.substr(start, stop - start)
		if not refs.has(ref):
			refs.append(ref)
	return refs


## [uid, script_path] for each `[ext_resource type="Script" ...]` line.
func _script_uids(scene_path: String) -> Array:
	var pairs: Array = []
	for line in FileAccess.get_file_as_string(scene_path).split("\n"):
		if not line.begins_with("[ext_resource type=\"Script\""):
			continue
		var uid_at := line.find("uid=\"uid://")
		var path_at := line.find("path=\"res://")
		if uid_at == -1 or path_at == -1:
			continue
		var uid_start := uid_at + "uid=\"".length()
		var uid_end := line.find("\"", uid_start)
		var path_start := path_at + "path=\"".length()
		var path_end := line.find("\"", path_start)
		if uid_end == -1 or path_end == -1:
			continue
		pairs.append([line.substr(uid_start, uid_end - uid_start),
			line.substr(path_start, path_end - path_start)])
	return pairs
