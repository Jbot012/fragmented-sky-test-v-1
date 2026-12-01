class_name SwordTrail
extends MeshInstance3D
## Fading streak that follows the blade tip through a swing.
##
## Combat pushes the tip position once per frame while a chop runs. The streak keeps the
## last few positions and draws a soft-edged ribbon through them: brightest along its core,
## transparent at the edges, thinning to a point at the tail. That reads as motion blur
## without a shader or a captured frame. It lives inside the sword's SubViewport, so its
## points are already in that world's space and the camera looks down -Z.

const MAX_SAMPLES := 24
const LIFETIME := 0.2
## Peak alpha of the streak's core; the edges fade to nothing.
const PEAK_ALPHA := 0.8
## Bright steel-blue smear that fades to nothing behind the blade.
const TINT := Color(0.62, 0.8, 1.0)
## Half-width of the streak at its head, in viewport world units.
const WIDTH := 0.07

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


## Records the blade tip at its current pose. Only the last MAX_SAMPLES are kept.
func sample(tip: Vector3) -> void:
	if not _active:
		return
	_samples.append({"tip": tip, "age": 0.0})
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
	vertices.resize(_samples.size() * 3)
	colors.resize(_samples.size() * 3)
	for i in _samples.size():
		var pose := _samples[i]
		var fade := 1.0 - clampf(float(pose["age"]) / LIFETIME, 0.0, 1.0)
		var tip: Vector3 = pose["tip"]
		var tangent := _tangent_at(i)
		var side := Vector3(-tangent.y, tangent.x, 0.0).normalized()
		var half := WIDTH * fade
		vertices[i * 3] = tip - side * half
		vertices[i * 3 + 1] = tip
		vertices[i * 3 + 2] = tip + side * half
		# Soft edges around a bright core, so the ribbon reads as a streak of light.
		colors[i * 3] = Color(TINT, 0.0)
		colors[i * 3 + 1] = Color(TINT, PEAK_ALPHA * fade)
		colors[i * 3 + 2] = Color(TINT, 0.0)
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
