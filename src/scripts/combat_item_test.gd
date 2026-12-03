extends Control
## Out-of-game combat item test harness.
##
## Lets the player grant any item, give themselves the temporary 150 gold test
## stipend, clear inventory, and launch a combat where rewards can be inspected.

const COMBAT_SCENE := "res://src/scenes/combat_screen.tscn"
const MENU_SCENE := "res://src/scenes/menu.tscn"
const TEST_GOLD := 150
const INVENTORY_FULL_POPUP_SCENE := preload("res://src/scenes/ui/inventory_full_popup.tscn")

@onready var _item_list: ItemList = %ItemList
@onready var _item_name: Label = %ItemName
@onready var _item_desc: Label = %ItemDesc
@onready var _status: Label = %Status
@onready var _gold_label: Label = %GoldLabel
@onready var _inventory_label: RichTextLabel = %InventoryLabel
@onready var _add_button: Button = %AddButton
@onready var _give_gold_button: Button = %GiveGoldButton
@onready var _clear_button: Button = %ClearButton
@onready var _combat_button: Button = %CombatButton
@onready var _back_button: Button = %BackButton

var _inventory_popup: CanvasLayer


func _ready() -> void:
	HandCursor.install()
	_inventory_popup = INVENTORY_FULL_POPUP_SCENE.instantiate()
	add_child(_inventory_popup)
	_add_button.pressed.connect(_on_add_pressed)
	_give_gold_button.pressed.connect(_on_give_gold_pressed)
	_clear_button.pressed.connect(_on_clear_pressed)
	_combat_button.pressed.connect(_on_combat_pressed)
	_back_button.pressed.connect(_on_back_pressed)
	_item_list.item_selected.connect(_on_item_selected)
	_populate_items()
	_refresh_inventory()
	_set_status("Select an item to add it to your test inventory.")


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		HandCursor.set_grabbing(event.pressed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		HandCursor.set_grabbing(false)


func _exit_tree() -> void:
	HandCursor.set_grabbing(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_tree().change_scene_to_file(MENU_SCENE)


func _populate_items() -> void:
	_item_list.clear()
	var ids := ItemDB.all_ids()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool:
		var ka := String(ItemDB.kind(a))
		var kb := String(ItemDB.kind(b))
		if ka != kb:
			return ka < kb
		return ItemDB.display_name(a) < ItemDB.display_name(b))
	for id in ids:
		var label := "%s [%s]" % [ItemDB.display_name(id), String(ItemDB.kind(id)).to_upper()]
		var idx := _item_list.add_item(label, ItemDB.texture(id))
		_item_list.set_item_metadata(idx, id)
		_item_list.set_item_tooltip(idx, ItemDB.description(id))
	if _item_list.get_item_count() > 0:
		_item_list.select(0)
		_on_item_selected(0)


func _selected_id() -> StringName:
	var selected := _item_list.get_selected_items()
	if selected.is_empty():
		return &""
	return StringName(_item_list.get_item_metadata(selected[0]))


func _on_item_selected(index: int) -> void:
	var id := StringName(_item_list.get_item_metadata(index))
	_item_name.text = ItemDB.display_name(id)
	_item_desc.text = ItemDB.description(id)


func _on_add_pressed() -> void:
	var id := _selected_id()
	if id == &"":
		return
	if PlayerInventory.add_item(id):
		_set_status("Added %s." % ItemDB.display_name(id))
	elif await _inventory_popup.prompt(id) and PlayerInventory.add_item(id):
		_set_status("Added %s." % ItemDB.display_name(id))
	else:
		_set_status("No room for %s." % ItemDB.display_name(id))
	_refresh_inventory()


func _on_give_gold_pressed() -> void:
	PlayerInventory.add_gold(TEST_GOLD)
	_set_status("Granted %d test gold." % TEST_GOLD)
	_refresh_inventory()


func _on_clear_pressed() -> void:
	PlayerInventory.clear_items()
	_set_status("Inventory cleared. Gold kept.")
	_refresh_inventory()


func _on_combat_pressed() -> void:
	CombatScreen.return_scene_override = "res://src/scenes/combat_item_test.tscn"
	CombatScreen.embed_handler = Callable()
	get_tree().change_scene_to_file(COMBAT_SCENE)


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)


func _refresh_inventory() -> void:
	_gold_label.text = "Gold: %d" % PlayerInventory.gold
	if PlayerInventory.items.is_empty():
		_inventory_label.text = "[i]Inventory is empty (%d/%d slots).[/i]" % [
			PlayerInventory.item_count(), PlayerInventory.capacity()]
		return
	var lines: Array[String] = []
	for slot in PlayerInventory.items:
		var id := StringName(slot["id"])
		lines.append("- %s" % ItemDB.display_name(id))
	_inventory_label.text = "Slots %d/%d\n%s" % [
		PlayerInventory.item_count(), PlayerInventory.capacity(), "\n".join(lines)]


func _set_status(text: String) -> void:
	_status.text = text
