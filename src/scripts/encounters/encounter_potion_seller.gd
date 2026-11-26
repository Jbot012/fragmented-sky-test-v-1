extends Control
## Potion seller random encounter.
##
## The seller animation is built from the seven individual transparent frames,
## cropped to one shared union region so the open coat never shifts the sprite.
## The dialog types into a small speech bubble; when it finishes the player can
## hover it and scroll back through the text.

const SELLER_FRAMES := [
	preload("res://assets/random_encounters/potion_seller/RE_1-1.png"),
	preload("res://assets/random_encounters/potion_seller/RE_1-2.png"),
	preload("res://assets/random_encounters/potion_seller/RE_1-3.png"),
	preload("res://assets/random_encounters/potion_seller/RE_1-4.png"),
	preload("res://assets/random_encounters/potion_seller/RE_1-5.png"),
	preload("res://assets/random_encounters/potion_seller/RE_1-6.png"),
	preload("res://assets/random_encounters/potion_seller/RE_1-7.png"),
]
const UNION_REGION := Rect2(74, 46, 1179, 1034)
const OPEN_ANIMATION := &"open"
const ANIMATION_FPS := 7.0

const DIALOG_TEXT := "Welcome. Your passion is Commendable. To have such faith ---\n\nI meant no offense. I wish to help. Hehe, take a potion or two. \n\n Tell you what they are? Oh I cannot possibly do that. \n\n I'm sorry but these are too special understand. I could get in trouble if word got out of what I'm offering. \n\n So, what ya having?"
const TYPE_INTERVAL := 0.025
const PUNCTUATION_PAUSE := 0.14
const COMMA_PAUSE := 0.07
const DASH_PAUSE := 0.5
const NEWLINE_PAUSE := 0.35
const DIALOG_DELAY := 0.15

@onready var _seller: AnimatedSprite2D = %Seller
@onready var _seller_stage: Control = %SellerStage
@onready var _dialog: RichTextLabel = %DialogText
@onready var _options: VBoxContainer = %Options

var _typing := false
var _finished := false
var _visible_chars := 0
var _total_chars := 0
var _char_clock := 0.0
var _pause := 0.0


func _ready() -> void:
	HandCursor.install()
	_build_seller_frames()
	_seller.animation_finished.connect(_on_seller_animation_finished)
	_seller.play(OPEN_ANIMATION)

	_dialog.text = DIALOG_TEXT
	_dialog.visible_characters = 0
	_dialog.scroll_active = true
	_dialog.scroll_following = true
	_dialog.gui_input.connect(_on_dialog_gui_input)
	_total_chars = DIALOG_TEXT.length()

	for option in _options.get_children():
		if option is EncounterOption:
			option.selected.connect(_on_option_selected)
			option.set_interactive(false)

	_seller_stage.resized.connect(_layout_seller)
	_layout_seller()
	_begin_dialog()


func _process(delta: float) -> void:
	if not _typing:
		return
	if _pause > 0.0:
		_pause = maxf(_pause - delta, 0.0)
		return

	_char_clock += delta
	var advanced := false
	while _char_clock >= TYPE_INTERVAL and _visible_chars < _total_chars:
		_char_clock -= TYPE_INTERVAL
		_visible_chars += 1
		advanced = true
		var character := DIALOG_TEXT[_visible_chars - 1]
		if character == "\n":
			_pause = NEWLINE_PAUSE
			break
		if character == "." or character == "!" or character == "?":
			_pause = PUNCTUATION_PAUSE
			break
		if character == ",":
			_pause = COMMA_PAUSE
			break
		if _visible_chars >= 3 and DIALOG_TEXT.substr(_visible_chars - 3, 3) == "---":
			_pause = DASH_PAUSE
			break

	if advanced:
		_dialog.visible_characters = _visible_chars
		_scroll_dialog_to_bottom()
	if _visible_chars >= _total_chars:
		_finish_typing()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		EncounterFlow.leave(get_tree())


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		HandCursor.set_grabbing(event.pressed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		HandCursor.set_grabbing(false)


func _exit_tree() -> void:
	HandCursor.set_grabbing(false)


func _build_seller_frames() -> void:
	var frames := SpriteFrames.new()
	frames.add_animation(OPEN_ANIMATION)
	frames.set_animation_speed(OPEN_ANIMATION, ANIMATION_FPS)
	frames.set_animation_loop(OPEN_ANIMATION, false)
	for texture in SELLER_FRAMES:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = UNION_REGION
		frames.add_frame(OPEN_ANIMATION, atlas)
	_seller.sprite_frames = frames
	_seller.centered = false


func _layout_seller() -> void:
	if not is_instance_valid(_seller) or _seller_stage.size == Vector2.ZERO:
		return
	var stage := _seller_stage.size
	var bounds := UNION_REGION.size
	var fit := minf(
		maxf(stage.x - 2.0, 1.0) / bounds.x,
		maxf(stage.y - 2.0, 1.0) / bounds.y)
	_seller.scale = Vector2(fit, fit)
	var art_size := bounds * fit
	_seller.position = Vector2(
		stage.x - art_size.x - 2.0,
		stage.y - art_size.y - 2.0)


func _on_seller_animation_finished() -> void:
	_seller.pause()
	_seller.frame = _seller.sprite_frames.get_frame_count(OPEN_ANIMATION) - 1


func _begin_dialog() -> void:
	await get_tree().create_timer(DIALOG_DELAY).timeout
	if is_inside_tree():
		_typing = true


func _finish_typing() -> void:
	if _finished:
		return
	_finished = true
	_typing = false
	_visible_chars = _total_chars
	_dialog.visible_characters = -1
	_dialog.scroll_following = false
	_scroll_dialog_to_bottom()
	for option in _options.get_children():
		if option is EncounterOption:
			option.set_interactive(true)


func _scroll_dialog_to_bottom() -> void:
	if _visible_chars <= 0:
		return
	var char_index := mini(_visible_chars - 1, _dialog.get_total_character_count() - 1)
	var current_line := _dialog.get_character_line(char_index)
	var visible_lines := maxi(_dialog.get_visible_line_count(), 3)
	_dialog.scroll_to_line(maxi(current_line - visible_lines + 1, 0))


func _on_dialog_gui_input(event: InputEvent) -> void:
	if not _typing:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_finish_typing()
			accept_event()


func _on_option_selected(index: int) -> void:
	if not _finished:
		return
	print("[encounter] potion seller option %d selected" % index)
