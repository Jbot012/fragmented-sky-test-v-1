class_name EncounterOption
extends Control
## One selectable encounter option: a blacked-out potion silhouette plus a
## bordered question box. The row is hover-responsive even while locked.
##
## `stacked` shows two silhouettes in one slot. They overlap at rest and spread
## apart on hover; single options simply scale up a little.

signal selected(index: int)

const ICON_SIZE := 104.0
const SINGLE_REST_X := 23.0
const STACKED_A_REST_X := 18.0
const STACKED_B_REST_X := 28.0
const STACKED_A_HOVER_X := -20.0
const STACKED_B_HOVER_X := 50.0
const ICON_Y := 4.0
const HOVER_SCALE := 1.08
const STACKED_HOVER_SCALE := 1.05
const TWEEN_TIME := 0.14

@export_multiline var question_text := ""
@export var icon_texture: Texture2D
@export var stacked := false
@export var option_index := 0

@onready var _question: Label = %Question
@onready var _icon_a: Control = %IconA
@onready var _icon_b: Control = %IconB
@onready var _silhouette_a: TextureRect = %SilhouetteA
@onready var _silhouette_b: TextureRect = %SilhouetteB
@onready var _mark_a: Label = %MarkA
@onready var _mark_b: Label = %MarkB

var _interactive := false
var _hovered := false
var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	for child in find_children("*", "Control", true, false):
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_question.text = question_text
	_silhouette_a.texture = icon_texture
	_silhouette_b.texture = icon_texture
	_icon_b.visible = stacked
	_icon_a.pivot_offset = Vector2(ICON_SIZE, ICON_SIZE) * 0.5
	_icon_b.pivot_offset = Vector2(ICON_SIZE, ICON_SIZE) * 0.5
	_icon_b.modulate = Color(0.82, 0.78, 0.92, 1.0)
	_apply_rest_state()

	mouse_entered.connect(_set_hovered.bind(true))
	mouse_exited.connect(_set_hovered.bind(false))
	gui_input.connect(_on_gui_input)


func set_interactive(value: bool) -> void:
	_interactive = value
	mouse_default_cursor_shape = (
		Control.CURSOR_POINTING_HAND if value else Control.CURSOR_ARROW
	)


func _apply_rest_state() -> void:
	_icon_a.position = Vector2(
		STACKED_A_REST_X if stacked else SINGLE_REST_X, ICON_Y)
	_icon_a.scale = Vector2.ONE
	_icon_a.rotation = -0.055 if stacked else 0.0
	_icon_b.position = Vector2(STACKED_B_REST_X, ICON_Y)
	_icon_b.scale = Vector2.ONE
	_icon_b.rotation = 0.055
	_mark_a.modulate = Color.WHITE
	_mark_b.modulate = Color.WHITE


func _set_hovered(value: bool) -> void:
	if _hovered == value:
		return
	_hovered = value
	if _tween != null and _tween.is_valid():
		_tween.kill()

	_tween = create_tween().set_parallel(true)
	_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if stacked:
		var a_x := STACKED_A_HOVER_X if value else STACKED_A_REST_X
		var b_x := STACKED_B_HOVER_X if value else STACKED_B_REST_X
		_tween.tween_property(_icon_a, "position",
			Vector2(a_x, ICON_Y - (2.0 if value else 0.0)), TWEEN_TIME)
		_tween.tween_property(_icon_b, "position",
			Vector2(b_x, ICON_Y + (2.0 if value else 0.0)), TWEEN_TIME)
		_tween.tween_property(_icon_a, "scale",
			Vector2.ONE * (STACKED_HOVER_SCALE if value else 1.0), TWEEN_TIME)
		_tween.tween_property(_icon_b, "scale",
			Vector2.ONE * (STACKED_HOVER_SCALE if value else 1.0), TWEEN_TIME)
		_tween.tween_property(_icon_a, "rotation",
			-0.09 if value else -0.055, TWEEN_TIME)
		_tween.tween_property(_icon_b, "rotation",
			0.09 if value else 0.055, TWEEN_TIME)
	else:
		var target := Vector2.ONE * (HOVER_SCALE if value else 1.0)
		_tween.tween_property(_icon_a, "scale", target, TWEEN_TIME)


func _on_gui_input(event: InputEvent) -> void:
	if not _interactive:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			selected.emit(option_index)
			accept_event()
