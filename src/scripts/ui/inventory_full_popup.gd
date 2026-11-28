extends CanvasLayer
## Modal popup shown when inventory is full and a new item is gained.
## Call prompt(item_id) and await result: true if item was taken (after discard), false if cancelled.

signal resolved(taken: bool)

@onready var _title: Label = %Title
@onready var _body: Label = %Body
@onready var _item_list: ItemList = %ItemList
@onready var _discard_take_button: Button = %DiscardTakeButton
@onready var _cancel_button: Button = %CancelButton

var _pending_item: StringName = &""
var _busy := false
var last_discarded_id: StringName = &""


func _ready() -> void:
	visible = false
	_discard_take_button.pressed.connect(_on_discard_take_pressed)
	_cancel_button.pressed.connect(_on_cancel_pressed)
	_item_list.item_selected.connect(_on_item_selected)


func prompt(item_id: StringName) -> bool:
	_pending_item = item_id
	_busy = false
	last_discarded_id = &""
	_title.text = "Inventory Full"
	_body.text = "Your pouch is full. Discard an item to take %s, or cancel." % ItemDB.display_name(item_id)
	_refresh_list()
	visible = true
	_discard_take_button.disabled = _item_list.get_selected_items().is_empty()
	var taken: bool = await resolved
	visible = false
	return taken


func _refresh_list() -> void:
	_item_list.clear()
	for i in PlayerInventory.items.size():
		var slot: Dictionary = PlayerInventory.items[i]
		var id := StringName(slot["id"])
		var label := ItemDB.display_name(id)
		var idx := _item_list.add_item(label, ItemDB.texture(id))
		_item_list.set_item_metadata(idx, i)
		_item_list.set_item_tooltip(idx, ItemDB.description(id))
	if _item_list.item_count > 0:
		_item_list.select(0)
		_on_item_selected(0)


func _on_item_selected(_index: int) -> void:
	_discard_take_button.disabled = false


func _on_discard_take_pressed() -> void:
	if _busy:
		return
	var selected := _item_list.get_selected_items()
	if selected.is_empty():
		return
	_busy = true
	var slot_index: int = int(_item_list.get_item_metadata(selected[0]))
	if slot_index < 0 or slot_index >= PlayerInventory.items.size():
		_busy = false
		return
	var discard_id := StringName(PlayerInventory.items[slot_index]["id"])
	if not ItemDB.is_discardable(discard_id):
		_body.text = "%s cannot be discarded. Choose another item or cancel." % ItemDB.display_name(discard_id)
		_busy = false
		return
	PlayerInventory.remove_item(discard_id, 1, true)
	last_discarded_id = discard_id
	if PlayerInventory.can_add(_pending_item):
		resolved.emit(true)
		return
	# Should not happen, but restore state.
	PlayerInventory.add_item(discard_id)
	_body.text = "Could not make room for %s. Try again." % ItemDB.display_name(_pending_item)
	_busy = false
	_refresh_list()


func _on_cancel_pressed() -> void:
	if _busy:
		return
	resolved.emit(false)
