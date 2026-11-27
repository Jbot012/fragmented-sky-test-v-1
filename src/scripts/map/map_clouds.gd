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
## frame has fully left the right edge, keeping each lane's height fixed.

const MAP_WIDTH := 838.0
const WRAP_PADDING := 90.0
const WRAP_X := MAP_WIDTH + WRAP_PADDING

const CLOUD_1: Texture2D = preload("res://assets/map/clouds/Cloud_1.png")
const CLOUD_2: Texture2D = preload("res://assets/map/clouds/Cloud_2_Behind.png")
const CLOUD_3: Texture2D = preload("res://assets/map/clouds/Cloud_3_Behind_2.png")
const CLOUD_4: Texture2D = preload("res://assets/map/clouds/Cloud_4.png")

## Lanes are below the cracked sky and spread down the full map height.
const BEHIND_CLOUDS := [
	{"texture": CLOUD_2, "start_x": 330.0, "y": 640.0, "scale": 0.60, "speed": 7.0},
	{"texture": CLOUD_3, "start_x": -270.0, "y": 930.0, "scale": 0.58, "speed": 8.5},
]
const FRONT_CLOUDS := [
	{"texture": CLOUD_1, "start_x": 120.0, "y": 390.0, "scale": 0.55, "speed": 10.0},
	{"texture": CLOUD_4, "start_x": 520.0, "y": 1480.0, "scale": 0.55, "speed": 11.0},
]

@onready var _behind_layer: Control = $Behind
@onready var _front_layer: Control = $Front

var _clouds: Array[TextureRect] = []


func _ready() -> void:
	for data in BEHIND_CLOUDS:
		_spawn(data, _behind_layer)
	for data in FRONT_CLOUDS:
		_spawn(data, _front_layer)


func _process(delta: float) -> void:
	for cloud in _clouds:
		cloud.position.x += float(cloud.get_meta("drift_speed")) * delta
		if cloud.position.x > WRAP_X:
			cloud.position.x = -cloud.size.x - WRAP_PADDING


func cloud_count() -> int:
	return _clouds.size()


func _spawn(data: Dictionary, layer: Control) -> void:
	var texture: Texture2D = data["texture"]
	var scale_factor: float = data["scale"]
	var cloud := TextureRect.new()
	cloud.texture = texture
	cloud.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cloud.stretch_mode = TextureRect.STRETCH_SCALE
	cloud.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cloud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cloud.size = texture.get_size() * scale_factor
	cloud.position = Vector2(float(data["start_x"]), float(data["y"]))
	cloud.set_meta("drift_speed", float(data["speed"]))
	layer.add_child(cloud)
	_clouds.append(cloud)
