extends Control
## Drifting pixel specks around the slime that fade in and out.
##
## Each speck is a hard-edged black square snapped to whole pixels, so the effect
## reads as part of the same low-resolution art as the weapons.

const SPECK_COUNT := 60
const FIELD_HALF_SIZE := Vector2(400.0, 240.0)
const LIFETIME_MIN := 2.6
const LIFETIME_MAX := 5.2
const SIZE_MIN := 2
const SIZE_MAX := 5
const ALPHA_MIN := 0.45
const ALPHA_MAX := 0.9

class Speck:
	var offset := Vector2.ZERO
	var velocity := Vector2.ZERO
	var age := 0.0
	var lifetime := 1.0
	var speck_size := 2
	var peak_alpha := 0.5
	var sway := 0.0
	var phase := 0.0


var _specks: Array[Speck] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()


func _process(delta: float) -> void:
	if _specks.is_empty():
		for i in SPECK_COUNT:
			var speck := Speck.new()
			_respawn(speck, true)
			_specks.append(speck)
	for speck in _specks:
		speck.age += delta
		if speck.age >= speck.lifetime:
			_respawn(speck, false)
		speck.offset += speck.velocity * delta
		speck.offset.x += sin(speck.age * TAU * 0.4 + speck.phase) * speck.sway * delta
	queue_redraw()


func _draw() -> void:
	var centre := size * 0.5
	for speck in _specks:
		var t := clampf(speck.age / speck.lifetime, 0.0, 1.0)
		var fade := clampf(minf(t / 0.18, (1.0 - t) / 0.28), 0.0, 1.0)
		if fade <= 0.0:
			continue
		var corner := (centre + speck.offset).round()
		var block := Vector2(speck.speck_size, speck.speck_size)
		draw_rect(Rect2(corner, block), Color(0.0, 0.0, 0.0, speck.peak_alpha * fade))


func _respawn(speck: Speck, seeded: bool) -> void:
	speck.offset = Vector2(
		_rng.randf_range(-FIELD_HALF_SIZE.x, FIELD_HALF_SIZE.x),
		_rng.randf_range(-FIELD_HALF_SIZE.y, FIELD_HALF_SIZE.y))
	speck.velocity = Vector2(_rng.randf_range(-5.0, 5.0), _rng.randf_range(-7.0, 7.0))
	speck.lifetime = _rng.randf_range(LIFETIME_MIN, LIFETIME_MAX)
	speck.age = _rng.randf_range(0.0, speck.lifetime * 0.8) if seeded else 0.0
	speck.speck_size = _rng.randi_range(SIZE_MIN, SIZE_MAX)
	speck.peak_alpha = _rng.randf_range(ALPHA_MIN, ALPHA_MAX)
	speck.sway = _rng.randf_range(1.5, 4.5)
	speck.phase = _rng.randf_range(0.0, TAU)
