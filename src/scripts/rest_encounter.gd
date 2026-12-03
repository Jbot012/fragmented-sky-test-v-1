extends Control
## Rest encounter: faded rest image, two choices, reward reveal, then vow selection.

const REST_TEXTURE := preload("res://assets/rest_encounter/Rest.png")
const MENU_SCENE := "res://src/scenes/menu.tscn"
const INVENTORY_FULL_POPUP_SCENE := preload("res://src/scenes/ui/inventory_full_popup.tscn")

enum State { CHOICE, FADING_OUT, REWARD, VOW, DONE }

@onready var _background: TextureRect = %Background
@onready var _dim: ColorRect = %Dim
@onready var _choice_panel: PanelContainer = %ChoicePanel
@onready var _pray_button: Button = %PrayButton
@onready var _replenish_button: Button = %ReplenishButton
@onready var _reward_panel: PanelContainer = %RewardPanel
@onready var _reward_title: Label = %RewardTitle
@onready var _reward_body: Label = %RewardBody
@onready var _reward_continue: Button = %RewardContinue
@onready var _vow_panel: PanelContainer = %VowPanel
@onready var _vow_text: Label = %VowText
@onready var _vow_buttons: VBoxContainer = %VowButtons
@onready var _fade: ColorRect = %Fade
@onready var _return_button: Button = %ReturnButton

var _state := State.CHOICE
var _reward_summary := ""
var _inventory_popup: CanvasLayer

var _vows := [
	{
		"id": "wrath",
		"title": "Vow of Wrath",
		"desc": "One hand for another. I will make you stronger, but your enemies will also gain such wrath.",
	},
	{
		"id": "vigil",
		"title": "Vow of Vigilance",
		"desc": "Your world is dying. I will slow its demise. In return, your light will be snuffed until we see each other again.",
	},
	{
		"id": "greed",
		"title": "Vow of Greed",
		"desc": "I will give you what you desire. In return, your demise will come sooner. Will you accept these terms?",
	},
]


func _ready() -> void:
	HandCursor.install()
	_inventory_popup = INVENTORY_FULL_POPUP_SCENE.instantiate()
	add_child(_inventory_popup)
	_background.texture = REST_TEXTURE
	_background.modulate = Color(0.65, 0.65, 0.7, 1.0)
	_dim.color = Color(0, 0, 0, 0.35)
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_choice_panel.show()
	_reward_panel.hide()
	_vow_panel.hide()
	_pray_button.pressed.connect(_on_pray_pressed)
	_replenish_button.pressed.connect(_on_replenish_pressed)
	_reward_continue.pressed.connect(_on_reward_continue_pressed)
	# The isolated Rest Test gets a visible way out; the embedded full-run rest keeps its flow.
	_return_button.visible = not EncounterFlow.embed_handler.is_valid()
	_return_button.text = "Return to Menu"
	_return_button.pressed.connect(_on_return_pressed)
	_build_vow_buttons()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _state == State.CHOICE:
		EncounterFlow.leave(get_tree())


func _on_return_pressed() -> void:
	EncounterFlow.leave(get_tree())


func _on_pray_pressed() -> void:
	if _state != State.CHOICE:
		return
	PlayerInventory.lantern_used = false
	PlayerInventory.vow_lantern_locked_until_rest = false
	var item_id := _roll_retain_reward()
	var received := false
	if item_id != &"":
		if PlayerInventory.add_item(item_id):
			received = true
		elif await _inventory_popup.prompt(item_id) and PlayerInventory.add_item(item_id):
			received = true
	if received:
		_reward_title.text = "Power Granted"
		_reward_body.text = "You received: %s" % ItemDB.display_name(item_id)
		_reward_summary = ItemDB.display_name(item_id)
	else:
		_reward_title.text = "Power Granted"
		_reward_body.text = "Your pouch is full. You chose to leave the blessing behind."
		_reward_summary = "Nothing (pouch full)"
	await _transition_to_reward()


func _on_replenish_pressed() -> void:
	if _state != State.CHOICE:
		return
	PlayerInventory.lantern_used = false
	PlayerInventory.vow_lantern_locked_until_rest = false
	var before := PlayerInventory.sky_health
	PlayerInventory.sky_health = mini(PlayerInventory.sky_health + 15, PlayerInventory.SKY_MAX_HEALTH)
	var gained := PlayerInventory.sky_health - before
	_reward_title.text = "Restored"
	_reward_body.text = "Lantern relit.\nSky energy restored by %d." % gained
	_reward_summary = "+%d sky energy, lantern relit" % gained
	await _transition_to_reward()


func _roll_retain_reward() -> StringName:
	# 60% relics, 40% other retain items
	var relics: Array[StringName] = [
		&"broken_runic_relic", &"sharp_runic_relic",
		&"five_corner_runic_relic", &"cursed_runic_relic",
	]
	var others: Array[StringName] = [&"pouch_upgrade", &"whetstone"]
	var pool := relics if randf() < 0.60 else others
	# avoid giving pouch upgrade if already upgraded
	var filtered: Array[StringName] = []
	for id in pool:
		if id == &"pouch_upgrade" and PlayerInventory.pouch_upgraded:
			continue
		filtered.append(id)
	if filtered.is_empty():
		filtered = relics
	return filtered[randi() % filtered.size()]


func _transition_to_reward() -> void:
	_state = State.FADING_OUT
	_choice_panel.hide()
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var t := create_tween()
	t.tween_property(_fade, "color:a", 1.0, 0.6)
	await t.finished
	_state = State.REWARD
	_reward_panel.show()
	var t2 := create_tween()
	t2.tween_property(_fade, "color:a", 0.0, 0.6)
	await t2.finished
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _on_reward_continue_pressed() -> void:
	if _state != State.REWARD:
		return
	_reward_panel.hide()
	_show_vows()


func _build_vow_buttons() -> void:
	for child in _vow_buttons.get_children():
		child.queue_free()
	for vow in _vows:
		var btn := Button.new()
		btn.text = "%s\n%s" % [vow["title"], vow["desc"]]
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size = Vector2(520, 64)
		btn.pressed.connect(_on_vow_selected.bind(String(vow["id"])))
		_vow_buttons.add_child(btn)


func _show_vows() -> void:
	_state = State.VOW
	_vow_text.text = "Your god has been generous...\nand now expects a vow."
	_vow_panel.show()


func _on_vow_selected(vow_id: String) -> void:
	if _state != State.VOW:
		return
	_state = State.DONE
	_apply_vow(vow_id)
	if PlayerInventory.is_sky_dead():
		_show_game_over()
		return
	EncounterFlow.leave(get_tree())


func _show_game_over() -> void:
	_vow_panel.hide()
	_reward_panel.hide()
	_choice_panel.hide()
	_fade.color = Color(0, 0, 0, 0.85)
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var label := Label.new()
	label.set_anchors_preset(Control.PRESET_CENTER)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text = "SKY COLLAPSED\nGAME OVER"
	label.add_theme_font_size_override("font_size", 42)
	label.add_theme_color_override("font_color", Color(0.95, 0.3, 0.3, 1))
	add_child(label)
	await get_tree().create_timer(2.0).timeout
	if is_inside_tree():
		get_tree().change_scene_to_file(MENU_SCENE)


func _apply_vow(vow_id: String) -> void:
	match vow_id:
		"wrath":
			PlayerInventory.vow_wrath_combats = maxi(PlayerInventory.vow_wrath_combats, 2)
			PlayerInventory.vow_wrath_player_power = randi_range(1, 4)
			PlayerInventory.vow_wrath_enemy_power = randi_range(1, 6)
		"vigil":
			PlayerInventory.sky_health = mini(PlayerInventory.sky_health + randi_range(8, 14), PlayerInventory.SKY_MAX_HEALTH)
			PlayerInventory.lantern_used = true
			PlayerInventory.vow_lantern_locked_until_rest = true
		"greed":
			PlayerInventory.add_gold(50)
			PlayerInventory.sky_health = maxi(PlayerInventory.sky_health - randi_range(8, 14), 0)
		_:
			pass
