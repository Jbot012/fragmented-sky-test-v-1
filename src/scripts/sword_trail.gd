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
## Saturated steel-blue body of the smear.
const TINT := Color(0.25, 0.6, 1.0)
## Near-white edge that keeps the streak readable over the dark stage.
const CORE_TINT := Color(0.92, 0.97, 1.0)
## Half-width of the bright core riding the tip path, in viewport world units.
const CORE_WIDTH := 0.045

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


## Direction of travel at a sample, from its neighbours, flattened to the view plane.
func _tangent_at(index: int) -> Vector3:
	var before: Vector3 = _samples[maxi(index - 1, 0)]["tip"]
	var after: Vector3 = _samples[mini(index + 1, _samples.size() - 1)]["tip"]
	var tangent := after - before
	if tangent.length_squared() < 1e-8:
		return Vector3.UP
	return tangent.normalized()


func _rebuild() -> void:
	if _samples.size() < 2:
		mesh = null
		visible = false
		return
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	vertices.resize(_samples.size() * 5)
	colors.resize(_samples.size() * 5)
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
		var tangent := _tangent_at(i)
		var side := Vector3(-tangent.y, tangent.x, 0.0).normalized()
		var core := CORE_WIDTH * taper
		vertices[i * 5] = inner
		vertices[i * 5 + 1] = middle
		vertices[i * 5 + 2] = tip
		vertices[i * 5 + 3] = tip - side * core
		vertices[i * 5 + 4] = tip + side * core
		# Transparent toward the hilt, bright along the cutting edge, white-hot core.
		colors[i * 5] = Color(TINT, 0.0)
		colors[i * 5 + 1] = Color(TINT, PEAK_ALPHA * taper * 0.9)
		colors[i * 5 + 2] = Color(TINT, PEAK_ALPHA * taper)
		colors[i * 5 + 3] = Color(CORE_TINT, PEAK_ALPHA * taper)
		colors[i * 5 + 4] = Color(CORE_TINT, PEAK_ALPHA * taper)
	for i in _samples.size() - 1:
		var start := i * 5
		var next := start + 5
		indices.append_array([
			start, start + 1, next,
			start + 1, next + 1, next,
			start + 1, start + 2, next + 1,
			start + 2, next + 2, next + 1,
			start + 3, start + 4, next + 3,
			start + 4, next + 4, next + 3,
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
