class_name MapCrackedSky
extends TextureRect
## Nine-frame cracked-sky overlay at the top of the map.
##
## The map opens scrolled to the bottom, so MapScreen calls play() when the player
## scrolls up into the top band. The sequence runs once and holds the final frame.

signal finished

const FRAMES := [
	preload("res://assets/map/cracked_sky/Sky_Cracking_Animation-1.png"),
	preload("res://assets/map/cracked_sky/Sky_Cracking_Animation-2.png"),
	preload("res://assets/map/cracked_sky/Sky_Cracking_Animation-3.png"),
	preload("res://assets/map/cracked_sky/Sky_Cracking_Animation-4.png"),
	preload("res://assets/map/cracked_sky/Sky_Cracking_Animation-5.png"),
	preload("res://assets/map/cracked_sky/Sky_Cracking_Animation-6.png"),
	preload("res://assets/map/cracked_sky/Sky_Cracking_Animation-7.png"),
	preload("res://assets/map/cracked_sky/Sky_Cracking_Animation-8.png"),
	preload("res://assets/map/cracked_sky/Sky_Cracking_Animation-9.png"),
]
const FRAME_SECONDS := 0.13

var _frame := 0
var _elapsed := 0.0
var _playing := false


func _ready() -> void:
	texture = FRAMES[0]
	set_process(false)


func play() -> void:
	if _playing or FRAMES.is_empty():
		return
	_frame = 0
	_elapsed = 0.0
	texture = FRAMES[0]
	_playing = true
	set_process(true)


func is_playing() -> bool:
	return _playing


func frame_index() -> int:
	return _frame


func _process(delta: float) -> void:
	_elapsed += delta
	while _elapsed >= FRAME_SECONDS:
		_elapsed -= FRAME_SECONDS
		_frame += 1
		if _frame >= FRAMES.size():
			_frame = FRAMES.size() - 1
			_playing = false
			set_process(false)
			finished.emit()
			return
		texture = FRAMES[_frame]
