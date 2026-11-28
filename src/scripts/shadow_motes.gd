extends Control
## Large fading darkness patches over the slime that make it jut in and out of shadow.
##
## Replaces the old small pixel dust with bigger, slower fade-out blobs centered
## around the slime area.

const PATCH_COUNT := 5
const FIELD_HALF_SIZE := Vector2(220.0, 140.0)
const LIFETIME_MIN := 2.8
const LIFETIME_MAX := 5.0
const SIZE_MIN := Vector2(180.0, 120.0)
const SIZE_MAX := Vector2(360.0, 240.0)
const ALPHA_MIN := 0.18
const ALPHA_MAX := 0.42

class Patch:
	var offset := Vector2.ZERO
	var velocity := Vector2.ZERO
	var age := 0.0
	var lifetime := 1.0
	var patch_size := Vector2(200, 140)
	var peak_alpha := 0.3
	var phase := 0.0


var _patches: Array[Patch] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()


func _process(delta: float) -> void:
	if _patches.is_empty():
		for i in PATCH_COUNT:
			var patch := Patch.new()
			_respawn(patch, true)
			_patches.append(patch)
	for patch in _patches:
		patch.age += delta
		if patch.age >= patch.lifetime:
			_respawn(patch, false)
		patch.offset += patch.velocity * delta
		patch.offset.x += sin(patch.age * TAU * 0.18 + patch.phase) * 8.0 * delta
	queue_redraw()


func _draw() -> void:
	var centre := size * 0.5 + Vector2(0, -20)
	for patch in _patches:
		var t := clampf(patch.age / patch.lifetime, 0.0, 1.0)
		var fade := sin(t * PI)
		fade = fade * fade
		if fade <= 0.001:
			continue
		var alpha := patch.peak_alpha * fade
		var rect_size := patch.patch_size
		var pos := centre + patch.offset - rect_size * 0.5
		# Layered dark rects give a soft fade-out edge without a shader.
		var steps := 4
		for s in steps:
			var k := float(steps - s) / float(steps)
			var inset := Vector2(rect_size.x * (1.0 - k) * 0.18, rect_size.y * (1.0 - k) * 0.18)
			var r := Rect2(pos + inset, rect_size - inset * 2.0)
			draw_rect(r, Color(0.02, 0.02, 0.04, alpha * k * 0.55))


func _respawn(patch: Patch, seeded: bool) -> void:
	patch.offset = Vector2(
		_rng.randf_range(-FIELD_HALF_SIZE.x, FIELD_HALF_SIZE.x),
		_rng.randf_range(-FIELD_HALF_SIZE.y, FIELD_HALF_SIZE.y))
	patch.velocity = Vector2(_rng.randf_range(-6.0, 6.0), _rng.randf_range(-4.0, 4.0))
	patch.lifetime = _rng.randf_range(LIFETIME_MIN, LIFETIME_MAX)
	patch.age = _rng.randf_range(0.0, patch.lifetime * 0.8) if seeded else 0.0
	patch.patch_size = Vector2(
		_rng.randf_range(SIZE_MIN.x, SIZE_MAX.x),
		_rng.randf_range(SIZE_MIN.y, SIZE_MAX.y))
	patch.peak_alpha = _rng.randf_range(ALPHA_MIN, ALPHA_MAX)
	patch.phase = _rng.randf_range(0.0, TAU)
