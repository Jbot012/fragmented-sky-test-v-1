class_name MapCrackedSky
extends TextureRect
## Nine-frame cracked-sky overlay at the top of the map.
##
## The map opens scrolled to the bottom, so MapScreen starts the sequence when the
## player scrolls up into the top band. It then runs continuously as a slow ping-pong
## loop, so the last frame eases back through the earlier frames instead of snapping
## straight to frame 1.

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
const FRAME_SECONDS := 0.22
## A small pause on frames 1 and 9 keeps the turnarounds calm.
const ENDPOINT_HOLD := 0.4

var _frame := 0
var _direction := 1
var _elapsed := 0.0
var _playing := false


func _ready() -> void:
	texture = FRAMES[0]
	set_process(false)


func play() -> void:
	if _playing or FRAMES.is_empty():
		return
	_frame = 0
	_direction = 1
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
	var wait := FRAME_SECONDS
	if _frame == 0 or _frame == FRAMES.size() - 1:
		wait += ENDPOINT_HOLD
	while _elapsed >= wait:
		_elapsed -= wait
		_advance()
		wait = FRAME_SECONDS
		if _frame == 0 or _frame == FRAMES.size() - 1:
			wait += ENDPOINT_HOLD


func _advance() -> void:
	if FRAMES.size() <= 1:
		return
	_frame += _direction
	if _frame >= FRAMES.size():
		_direction = -1
		_frame = FRAMES.size() - 2
	elif _frame < 0:
		_direction = 1
		_frame = 1
	texture = FRAMES[_frame]
