class_name MapClouds
extends Control
## Drifting cloud layers for the map backdrop.
##
## Clouds are built in code so their lanes, scale, speed, and depth are in one place.
## The two "Behind" assets live on the lower child layer; Cloud_1 and Cloud_4 sit on
## the front layer. Both layers are below the connections and nodes, so clouds can
## never cover the branching web the player clicks.
##
## Movement is a straight horizontal drift. A cloud wraps back to the left once its
## frame has fully left the right edge, keeping each lane's height fixed. Each cycle
## may shrink a cloud slightly, but never past its configured base size. Cloud_2_Behind
## trails just behind Cloud_1 so the depth pair always stays together.

const MAP_WIDTH := 838.0
const WRAP_PADDING := 90.0
const WRAP_X := MAP_WIDTH + WRAP_PADDING
const SCALE_MIN := 0.92
const SCALE_MAX := 1.0
## Positive values overlap the trailing cloud behind its leader.
const FOLLOW_OVERLAP := 24.0

const CLOUD_1: Texture2D = preload("res://assets/map/clouds/Cloud_1.png")
const CLOUD_2: Texture2D = preload("res://assets/map/clouds/Cloud_2_Behind.png")
const CLOUD_3: Texture2D = preload("res://assets/map/clouds/Cloud_3_Behind_2.png")
const CLOUD_4: Texture2D = preload("res://assets/map/clouds/Cloud_4.png")

## Opaque bounds inside each 838x838 texture, used to keep the trailing pair tight.
const ART_1 := Rect2(16.0, 142.0, 821.0, 493.0)
const ART_2 := Rect2(42.0, 254.0, 685.0, 289.0)
const ART_3 := Rect2(92.0, 262.0, 647.0, 369.0)
const ART_4 := Rect2(0.0, 150.0, 601.0, 463.0)

## Lanes are below the cracked sky and spread down the full map height.
const BEHIND_CLOUDS := [
	{
		"name": "Cloud_2", "texture": CLOUD_2, "art": ART_2,
		"start_x": 0.0, "y": 390.0, "scale": 0.54, "speed": 0.0,
		"follows": "Cloud_1",
	},
	{
		"name": "Cloud_3", "texture": CLOUD_3, "art": ART_3,
		"start_x": -270.0, "y": 930.0, "scale": 0.58, "speed": 8.5,
	},
]
const FRONT_CLOUDS := [
	{
		"name": "Cloud_1", "texture": CLOUD_1, "art": ART_1,
		"start_x": 120.0, "y": 390.0, "scale": 0.55, "speed": 10.0,
	},
	{
		"name": "Cloud_4", "texture": CLOUD_4, "art": ART_4,
		"start_x": 520.0, "y": 1480.0, "scale": 0.55, "speed": 11.0,
	},
]

@onready var _behind_layer: Control = $Behind
@onready var _front_layer: Control = $Front

var _clouds: Array[TextureRect] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	# Spawn front clouds first so the trailing pair can find its leader.
	for data in FRONT_CLOUDS:
		_spawn(data, _front_layer)
	for data in BEHIND_CLOUDS:
		_spawn(data, _behind_layer)
	_link_followers()


func _process(delta: float) -> void:
	for cloud in _clouds:
		var target: TextureRect = null
		if cloud.has_meta("follow_target"):
			target = cloud.get_meta("follow_target") as TextureRect
		if target != null:
			_stick_behind(cloud, target)
			continue

		cloud.position.x += float(cloud.get_meta("drift_speed")) * delta
		if cloud.position.x > WRAP_X:
			cloud.position.x = -cloud.size.x - WRAP_PADDING
			_shrink_slightly(cloud)


func cloud_count() -> int:
	return _clouds.size()


func _spawn(data: Dictionary, layer: Control) -> void:
	var texture: Texture2D = data["texture"]
	var cloud := TextureRect.new()
	cloud.name = String(data["name"])
	cloud.texture = texture
	cloud.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cloud.stretch_mode = TextureRect.STRETCH_SCALE
	cloud.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cloud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cloud.position = Vector2(float(data["start_x"]), float(data["y"]))
	cloud.set_meta("art_rect", data["art"])
	cloud.set_meta("base_scale", float(data["scale"]))
	cloud.set_meta("scale_factor", float(data["scale"]) * _rng.randf_range(SCALE_MIN, SCALE_MAX))
	cloud.set_meta("drift_speed", float(data["speed"]))
	cloud.set_meta("follows", String(data.get("follows", "")))
	_apply_scale(cloud)
	layer.add_child(cloud)
	_clouds.append(cloud)


func _link_followers() -> void:
	for cloud in _clouds:
		var target_name := String(cloud.get_meta("follows", ""))
		if target_name.is_empty():
			continue
		var target := _find_cloud(target_name)
		if target == null:
			continue
		cloud.set_meta("follow_target", target)
		_stick_behind(cloud, target)


func _find_cloud(cloud_name: String) -> TextureRect:
	for cloud in _clouds:
		if cloud.name == cloud_name:
			return cloud
	return null


## Keeps the follower's visible trailing edge just behind the leader's visible left edge.
func _stick_behind(cloud: TextureRect, target: TextureRect) -> void:
	var target_art: Rect2 = target.get_meta("art_rect")
	var target_scale: float = target.get_meta("scale_factor")
	var target_left := target.position.x + target_art.position.x * target_scale
	var target_center_y := target.position.y \
		+ (target_art.position.y + target_art.size.y / 2.0) * target_scale

	var art: Rect2 = cloud.get_meta("art_rect")
	var scale_factor: float = cloud.get_meta("scale_factor")
	cloud.position.x = target_left + FOLLOW_OVERLAP \
		- (art.position.x + art.size.x) * scale_factor
	cloud.position.y = target_center_y \
		- (art.position.y + art.size.y / 2.0) * scale_factor


func _shrink_slightly(cloud: TextureRect) -> void:
	# Only shrink: the new scale is capped by the current one, and never below the floor.
	var base_scale: float = cloud.get_meta("base_scale")
	var current: float = cloud.get_meta("scale_factor")
	var minimum := base_scale * SCALE_MIN
	var next := maxf(minimum, current * _rng.randf_range(0.97, 1.0))
	cloud.set_meta("scale_factor", minf(current, next))
	_apply_scale(cloud)


func _apply_scale(cloud: TextureRect) -> void:
	var scale_factor: float = cloud.get_meta("scale_factor")
	cloud.size = cloud.texture.get_size() * scale_factor
