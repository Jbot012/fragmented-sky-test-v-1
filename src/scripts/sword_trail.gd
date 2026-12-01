class_name SwordTrail
extends MeshInstance3D
## Fading ribbon swept by the outer blade through a swing.
##
## Combat feeds the blade tip and a point partway down the blade each frame. The trail
## keeps the last poses and sweeps a band between them: the current pose spans the whole
## tip-to-mid-blade edge, and older poses shrink toward the tip as they fade, so the smear
## tapers off behind the sword. It lives inside the sword's SubViewport, so its points are
## already in that world's space and the camera looks down -Z.

const MAX_SAMPLES := 24
const LIFETIME := 0.2
## Peak alpha at the cutting edge; the ribbon fades toward the hilt and the tail.
const PEAK_ALPHA := 1.0
## Bright steel-blue smear that fades to nothing behind the blade.
const TINT := Color(0.72, 0.86, 1.0)

var _samples: Array[Dictionary] = []
var _active := false


func _ready() -> void:
	material_override = _build_material()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clear()


func start() -> void:
	_active = true
	clear()


func stop() -> void:
	_active = false


func is_active() -> bool:
	return _active


## Records the blade's cutting edge at its current pose. Only the last MAX_SAMPLES are kept.
func sample(tip: Vector3, root: Vector3) -> void:
	if not _active:
		return
	_samples.append({"tip": tip, "root": root, "age": 0.0})
	while _samples.size() > MAX_SAMPLES:
		_samples.pop_front()
	_rebuild()


func clear() -> void:
	_samples.clear()
	mesh = null
	visible = false


func _process(delta: float) -> void:
	if _samples.is_empty():
		return
	for i in range(_samples.size() - 1, -1, -1):
		_samples[i]["age"] += delta
		if _samples[i]["age"] >= LIFETIME:
			_samples.remove_at(i)
	if _samples.is_empty():
		clear()
		return
	_rebuild()


func _build_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	# The smear draws over the blade it came from.
	material.no_depth_test = true
	return material


func _rebuild() -> void:
	if _samples.size() < 2:
		mesh = null
		visible = false
		return
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	vertices.resize(_samples.size() * 3)
	colors.resize(_samples.size() * 3)
	for i in _samples.size():
		var pose := _samples[i]
		var fade := 1.0 - clampf(float(pose["age"]) / LIFETIME, 0.0, 1.0)
		# Fade along the ribbon as well as with age, so the tail always dissolves.
		var along := float(i + 1) / float(_samples.size())
		var taper := fade * along
		var tip: Vector3 = pose["tip"]
		var root: Vector3 = pose["root"]
		# Older poses collapse toward the tip, so the band narrows behind the blade.
		var inner := tip.lerp(root, taper)
		var middle := inner.lerp(tip, 0.8)
		vertices[i * 3] = inner
		vertices[i * 3 + 1] = middle
		vertices[i * 3 + 2] = tip
		# Transparent toward the hilt, bright along the cutting edge.
		colors[i * 3] = Color(TINT, 0.0)
		colors[i * 3 + 1] = Color(TINT, PEAK_ALPHA * taper * 0.85)
		colors[i * 3 + 2] = Color(TINT, PEAK_ALPHA * taper)
	for i in _samples.size() - 1:
		var start := i * 3
		var next := start + 3
		indices.append_array([
			start, start + 1, next,
			start + 1, next + 1, next,
			start + 1, start + 2, next + 1,
			start + 2, next + 2, next + 1,
		])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var ribbon := ArrayMesh.new()
	ribbon.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = ribbon
	visible = true
