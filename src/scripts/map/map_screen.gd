extends Control
## Builds the map view from the session's run and rebuilds it on demand.

const NODE_SCENE := preload("res://src/scenes/map_node.tscn")
const COMBAT_SCENE := preload("res://src/scenes/combat_screen.tscn")
const REST_SCENE := preload("res://src/scenes/rest_encounter.tscn")
const MENU_SCENE := "res://src/scenes/menu.tscn"
## The map opens at the bottom; start the cracked-sky sequence as the top scrolls in.
const SKY_TRIGGER_SCROLL := 360.0

@onready var _scroll: ScrollContainer = %ScrollContainer
@onready var _connections: Control = %Connections
@onready var _node_layer: Control = %NodeLayer
@onready var _regenerate_button: Button = %RegenerateButton
@onready var _return_button: Button = %ReturnButton
@onready var _cracked_sky: MapCrackedSky = %CrackedSky
@onready var _embedded_layer: Control = %EmbeddedLayer
@onready var _sky_fill: ColorRect = %BarFill
@onready var _sky_value: Label = %SkyValue

var _sky_started := false
var _embedded_scene: Node
var _game_over_shown := false


func _ready() -> void:
	HandCursor.install()
	_regenerate_button.pressed.connect(_on_regenerate_pressed)
	_return_button.pressed.connect(_on_return_pressed)
	_scroll.get_v_scroll_bar().value_changed.connect(_on_scroll_changed)
	if TestMode.is_full():
		EncounterFlow.embed_handler = _handle_encounter_embed
		CombatScreen.embed_handler = _handle_combat_embed
		CombatScreen.track_sky = true
		CombatScreen.sky_tick_callback = _tick_sky
		PlayerInventory.start_sky_run()
	else:
		# Map Test is map-only: no run state, no sky meter, no handoffs.
		(get_node("SkyHUD") as Control).hide()
	_update_sky_hud()
	if has_node("SkyHUD"):
		(get_node("SkyHUD") as Control).texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_try_start_sky.call_deferred()
	var run := MapSession.get_run()
	_build(run)
	# Reopening the map after an embedded fight should resume at the player.
	_focus.call_deferred(run.data.nodes[run.current_id])


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		HandCursor.set_grabbing(event.pressed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		HandCursor.set_grabbing(false)


func _exit_tree() -> void:
	HandCursor.set_grabbing(false)
	if EncounterFlow.embed_handler == _handle_encounter_embed:
		EncounterFlow.embed_handler = Callable()
	if CombatScreen.embed_handler == _handle_combat_embed:
		CombatScreen.embed_handler = Callable()
	CombatScreen.track_sky = false
	CombatScreen.sky_tick_callback = Callable()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _is_embedded():
		get_tree().change_scene_to_file(MENU_SCENE)


func _build(run: MapRun) -> void:
	for child in _node_layer.get_children():
		_node_layer.remove_child(child)
		child.free()

	for node in run.data.nodes:
		if node.type == MapNodeData.Type.START:
			continue
		var icon: MapNodeIcon = NODE_SCENE.instantiate()
		_node_layer.add_child(icon)
		icon.setup(node)
		icon.pressed.connect(_on_node_pressed)

	_refresh(run)


func _refresh(run: MapRun) -> void:
	for icon in _node_layer.get_children():
		icon.refresh(run)
	_connections.set_run(run)


func _on_node_pressed(node: MapNodeData) -> void:
	var run := MapSession.get_run()
	if not run.visit(node):
		return
	_refresh(run)
	if TestMode.is_full():
		_tick_sky(1)
		if PlayerInventory.is_sky_dead():
			return
		if node.type == MapNodeData.Type.RANDOM:
			if EncounterFlow.launch_random(get_tree(), TestMode.MAP_SCENE):
				return
		if node.type == MapNodeData.Type.COMBAT or node.type == MapNodeData.Type.BOSS:
			_open_combat()
			return
		if node.type == MapNodeData.Type.REST:
			PlayerInventory.lantern_used = false
			_open_rest()
			return
	_focus(node)


func _open_combat() -> void:
	CombatScreen.return_scene_override = ""
	var combat := COMBAT_SCENE.instantiate()
	_show_embedded(combat)


func _open_rest() -> void:
	var rest := REST_SCENE.instantiate()
	_show_embedded(rest)


func _handle_encounter_embed(scene_path: String) -> void:
	if scene_path == "":
		_close_embedded()
		return
	var packed := load(scene_path) as PackedScene
	if packed == null:
		return
	_show_embedded(packed.instantiate())


func _handle_combat_embed(_target: String) -> void:
	_close_embedded()


func _show_embedded(scene: Node) -> void:
	_close_embedded()
	_embedded_scene = scene
	_embedded_layer.add_child(scene)
	if scene is Control:
		var c := scene as Control
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.set_offsets_preset(Control.PRESET_FULL_RECT)
	_embedded_layer.show()
	_scroll.hide()
	_regenerate_button.hide()


func _close_embedded() -> void:
	if is_instance_valid(_embedded_scene):
		_embedded_scene.queue_free()
	_embedded_scene = null
	for child in _embedded_layer.get_children():
		child.queue_free()
	_embedded_layer.hide()
	_scroll.show()
	_regenerate_button.show()
	# An embedded scene's Esc must not also reach the map and open the menu.
	if is_inside_tree():
		get_viewport().set_input_as_handled()
	if not TestMode.is_full():
		return
	_update_sky_hud()
	if PlayerInventory.is_sky_dead():
		_show_game_over()


func _is_embedded() -> bool:
	return _embedded_layer.visible


func _update_sky_hud() -> void:
	var max_h := PlayerInventory.SKY_MAX_HEALTH
	var h := clampi(PlayerInventory.sky_health, 0, max_h)
	_sky_value.text = "%d/%d" % [h, max_h]
	var ratio := float(h) / float(max_h)
	var full_width := 296.0
	_sky_fill.size.x = full_width * ratio
	var pink := Color(0.95, 0.45, 0.72, 1.0)
	var red := Color(0.92, 0.18, 0.18, 1.0)
	_sky_fill.color = pink.lerp(red, 1.0 - ratio)


func _tick_sky(amount: int = 1) -> void:
	PlayerInventory.tick_sky(amount)
	_update_sky_hud()
	if PlayerInventory.is_sky_dead():
		_show_game_over()


func _show_game_over() -> void:
	if _game_over_shown:
		return
	_game_over_shown = true
	_close_embedded()
	var overlay := ColorRect.new()
	overlay.name = "GameOverOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0, 0, 0, 0.75)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var label := Label.new()
	label.set_anchors_preset(Control.PRESET_CENTER)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.grow_vertical = Control.GROW_DIRECTION_BOTH
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text = "SKY COLLAPSED\nGAME OVER"
	label.add_theme_font_size_override("font_size", 42)
	label.add_theme_color_override("font_color", Color(0.95, 0.3, 0.3, 1))
	overlay.add_child(label)
	add_child(overlay)
	await get_tree().create_timer(2.0).timeout
	if is_inside_tree():
		get_tree().change_scene_to_file(MENU_SCENE)


## Centres the view on `node`, clamped by the scroll range.
func _focus(node: MapNodeData) -> void:
	var bar := _scroll.get_v_scroll_bar()
	var range_max := int(maxf(bar.max_value - bar.page, 0.0))
	_scroll.scroll_vertical = clampi(int(node.position.y - _scroll.size.y / 2.0), 0, range_max)


func _on_return_pressed() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)


func _on_regenerate_pressed() -> void:
	MapSession.regenerate()
	if TestMode.is_full():
		PlayerInventory.start_sky_run()
		PlayerInventory.lantern_used = false
		CombatScreen.reset_run_energy()
		_game_over_shown = false
	_update_sky_hud()
	_build(MapSession.get_run())
	_scroll.call_deferred("_snap_to_bottom")


func _on_scroll_changed(value: float) -> void:
	if value <= SKY_TRIGGER_SCROLL:
		_start_sky()


func _try_start_sky() -> void:
	if _scroll.scroll_vertical <= SKY_TRIGGER_SCROLL:
		_start_sky()


func _start_sky() -> void:
	if _sky_started:
		return
	_sky_started = true
	_cracked_sky.play()
