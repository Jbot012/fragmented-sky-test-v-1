class_name CombatScreen
extends Control
## First-person combat scene: the player's attack phase and the slime's retaliation.
##
## The slime idles in the dark while the 3D sword and lantern, the 2D bag and the energy
## counter frame the view. The sword spends energy and ends the turn; the lantern is dragged
## into a glowing drop zone for a one-time energy boost, then returns to the hotbar dimmed;
## the bag opens an empty inventory panel. Every sword swing is answered by the slime's hurt
## animation, then its attack and a full-screen claw overlay. Five sword hits kill the slime
## and end the combat in victory. Energy is not refilled: every non-lethal exchange costs 2
## (the sword and the slime's claw), and reaching zero always ends in defeat, even on the
## killing blow.

const IDLE_DIR := "res://assets/Enemies/Slime/Idle/Idle_Slime-%d.png"
const IDLE_FRAMES := 12
const IDLE_FPS := 10.0
const HURT_DIR := "res://assets/Enemies/Slime/Hurt/Slime_hurt-%d.png"
const HURT_FRAMES := 8
const ATTACK_DIR := "res://assets/Enemies/Slime/Attack/Slime_Attack-%d.png"
const ATTACK_FRAMES := 15
const CLAW_DIR := "res://assets/Animated hits/Claw_or_Slash/Clawslice-%d.png"
const CLAW_FRAMES := 6
const ACTION_FPS := 12.0
const START_ENERGY := 20
const INVENTORY_FULL_POPUP_SCENE := preload("res://src/scenes/ui/inventory_full_popup.tscn")
const LANTERN_GAIN := 3
const LANTERN_DROP_RADIUS := 180.0
const LANTERN_GLOW_SECONDS := 0.35
const LANTERN_RETURN_SECONDS := 0.28
const LANTERN_HIGHLIGHT_TINT := Color(1.15, 1.15, 1.15, 1.0)
const LANTERN_SPENT_TINT := Color(0.55, 0.55, 0.55, 0.45)
const SWORD_DROP_RADIUS := 180.0
const SWORD_RETURN_SECONDS := 0.18
const SWORD_HIGHLIGHT_TINT := Color(1.15, 1.15, 1.15, 1.0)
## How far down the blade the swing trail reaches, as a fraction of tip-to-pivot.
const SWORD_TRAIL_SPAN := 0.42
const IDLE_BOB_SECONDS := 2.4
const IDLE_BOB_FADE_SECONDS := 0.25
const SWORD_IDLE_BOB := 0.08
const LANTERN_IDLE_BOB := 0.09
const SLIME_MIN_HP := 2
const SLIME_MAX_HP := 5
const SLIME_ATTACK_DRAIN := 1
const SLIME_TURN_DELAY := 0.2
const CLAW_START_SECONDS := 0.9
const CLAW_SECONDS := 1.0
const DEATH_HOLD_SECONDS := 0.15
const DEATH_FADE_SECONDS := 0.5
const MENU_SCENE := "res://src/scenes/menu.tscn"
const COMBAT_ITEM_TEST_SCENE := "res://src/scenes/combat_item_test.tscn"

static var return_scene_override := ""
## Energy carried between fights in the same full run. Isolated fights always start full.
static var carried_energy := START_ENERGY
## When set, scene returns are routed through the host instead of changing scenes.
static var embed_handler: Callable = Callable()
## When true, combat actions tick the shared sky health bar.
static var track_sky := false
static var sky_tick_callback: Callable = Callable()


## Starts a fresh run's energy budget. Isolated fights never touch the carried value.
static func reset_run_energy() -> void:
	carried_energy = START_ENERGY


const PLAYER_COLOR := Color(0.133, 0.773, 0.369)
const SLIME_COLOR := Color(0.937, 0.267, 0.267)
const CLAW_TINT := Color(0.95, 0.72, 0.72, 1.0)
const DROP_CHANCE := 0.15
const DROP_RETAIN_CHANCE := 0.04
const REWARD_GOLD := 20
const REWARD_ENERGY := 1
const ATTACK_ICON := preload("res://assets/Energy_icon.png")
const CLAW_SHADER := """
shader_type canvas_item;

uniform vec4 tint : source_color = vec4(0.95, 0.72, 0.72, 1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float shade = max(tex.r, max(tex.g, tex.b));
	COLOR = vec4(tint.rgb * (0.65 + 0.35 * shade), tex.a * tint.a);
}
"""

enum Phase { PLAYER, SLIME, REWARD, DEFEAT, VICTORY }
enum Action { SWORD, LANTERN, BAG }

signal action_started(action: int)
signal action_finished(action: int)
signal phase_changed(new_phase: int)
signal slime_hurt_started
signal slime_attack_started
signal slime_died
signal claw_marks_shown
signal claw_marks_hidden

@onready var _slime: AnimatedSprite2D = %Slime
@onready var _claw: AnimatedSprite2D = %ClawMarks
@onready var _energy_count: Label = %EnergyCount
@onready var _phase_label: Label = %PhaseLabel
@onready var _bag_panel: Control = %BagPanel
@onready var _bag_grid: GridContainer = %BagGrid
@onready var _end_overlay: Control = %EndOverlay
@onready var _end_title: Label = %EndTitle
@onready var _end_hint: Label = %EndHint
@onready var _end_rewards: RichTextLabel = %EndRewards
@onready var _return_button: Button = %ReturnButton
@onready var _sword: SubViewportContainer = $Sword
@onready var _lantern: SubViewportContainer = $Lantern
@onready var _bag: TextureRect = $Bag
@onready var _drop_zone: Control = %DropZone
@onready var _drop_fill: Panel = %DropFill
@onready var _drop_ring: Panel = %DropRing
@onready var _sword_drop_zone: Control = %SwordDropZone
@onready var _sword_drop_fill: Panel = %SwordDropFill
@onready var _sword_drop_ring: Panel = %SwordDropRing
@onready var _lantern_highlight: TextureRect = %LanternHighlight
@onready var _sword_pivot: Node3D = $Sword/SubViewport/SwordPivot
@onready var _sword_model: Node3D = $Sword/SubViewport/SwordPivot/SwordFlip/SwordRoll/SwordModel
@onready var _lantern_model: Node3D = $Lantern/SubViewport/LanternModel
@onready var _glow_light: OmniLight3D = $Lantern/SubViewport/GlowLight
@onready var _intent_bubble: Control = %IntentBubble
@onready var _intent_number: Label = %IntentNumber
@onready var _intent_icon: TextureRect = %IntentIcon
@onready var _sword_status_panel: PanelContainer = %SwordStatusPanel
@onready var _sword_status_label: Label = %SwordStatusLabel
@onready var _sword_hover_panel: PanelContainer = %SwordHoverPanel
@onready var _sword_hover_label: RichTextLabel = %SwordHoverLabel

var energy := START_ENERGY
var slime_hp := SLIME_MAX_HP
var slime_max_hp := SLIME_MAX_HP
var phase := Phase.PLAYER
var busy := false
var lantern_used := false
var gold_reward := 0
var energy_reward := 0
var reward_item_id: StringName = &""
var reward_claimed := false

var attack_bonus := 0
var next_attack_free := false
var next_attack_bonus := 0
var fiery_oil_armed := false
var hollow_oil_armed := false
var hollow_penalty_active := false
var whetstone_used_this_combat := false
var attacks_made := 0

var slime_enraged := false
var slime_intent_damage := SLIME_ATTACK_DRAIN

var _sword_base_position := Vector3.ZERO
var _sword_base_rotation := Vector3.ZERO
var _sword_model_base := Vector3.ZERO
var _sword_view: SubViewport
var _sword_mesh: MeshInstance3D
var _sword_trail: SwordTrail
var _blade_tip := Vector3.ZERO
var _blade_root := Vector3.ZERO
var _trail_active := false
var _lantern_model_base := Vector3.ZERO
var _glow_base_energy := 2.0
var _idle_time := 0.0
var _sword_idle_blend := 0.0
var _lantern_idle_blend := 0.0
var _sword_dragging := false
var _sword_home := Vector2.ZERO
var _sword_grab_offset := Vector2.ZERO
var _sword_drop_zone_hot := false
var _sword_drop_zone_tween: Tween
var _sword_hovered := false
var _wrath_player_power := 0
var _wrath_enemy_power := 0
var _progress_damage_bonus := 0
var _inventory_popup: CanvasLayer
var _lantern_dragging := false
var _lantern_home := Vector2.ZERO
var _lantern_grab_offset := Vector2.ZERO
var _drop_zone_hot := false
var _drop_zone_tween: Tween
var _lantern_highlight_tween: Tween


func _ready() -> void:
	HandCursor.install()
	_inventory_popup = INVENTORY_FULL_POPUP_SCENE.instantiate()
	add_child(_inventory_popup)
	_progress_damage_bonus = _get_progress_damage_bonus()
	slime_max_hp = randi_range(SLIME_MIN_HP, SLIME_MAX_HP)
	slime_hp = slime_max_hp
	# A full run shares one energy budget; an isolated fight always starts full.
	energy = carried_energy if TestMode.is_full() else START_ENERGY
	_sword_base_position = _sword_pivot.position
	_sword_base_rotation = _sword_pivot.rotation
	_sword_model_base = _sword_model.position
	_setup_sword_trail()
	_lantern_model_base = _lantern_model.position
	_glow_base_energy = _glow_light.light_energy
	lantern_used = PlayerInventory.lantern_used or PlayerInventory.vow_lantern_locked_until_rest
	if lantern_used:
		_lantern.modulate = LANTERN_SPENT_TINT
		_lantern.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if PlayerInventory.vow_wrath_combats > 0:
		PlayerInventory.vow_wrath_combats -= 1
		_wrath_player_power = PlayerInventory.vow_wrath_player_power
		_wrath_enemy_power = PlayerInventory.vow_wrath_enemy_power
		attack_bonus += _wrath_player_power
	_sword.gui_input.connect(_on_sword_gui_input)
	_sword.mouse_entered.connect(_on_sword_mouse_entered)
	_sword.mouse_exited.connect(_on_sword_mouse_exited)
	_lantern.gui_input.connect(_on_lantern_gui_input)
	_bag.gui_input.connect(_on_bag_gui_input)
	_return_button.pressed.connect(_on_return_to_menu_pressed)
	_slime.sprite_frames = _build_slime_frames()
	_slime.play("idle")
	_claw.sprite_frames = _build_claw_frames()
	_claw.material = _build_claw_material()
	_claw.hide()
	_intent_icon.texture = ATTACK_ICON
	_end_rewards.hide()
	_return_button.text = _return_button_text()
	_update_hud()
	_build_bag()
	_refresh_intent()
	_refresh_sword_status()
	_update_sword_hover(false)
	_layout_stage()
	resized.connect(_layout_stage)


## Bobs the weapons while the player idles; the spent lantern no longer hovers.
func _process(delta: float) -> void:
	var idling := phase == Phase.PLAYER and not busy
	_idle_time += delta
	_sword_idle_blend = move_toward(_sword_idle_blend, 1.0 if idling else 0.0,
		delta / IDLE_BOB_FADE_SECONDS)
	_lantern_idle_blend = move_toward(_lantern_idle_blend,
		1.0 if idling and not lantern_used else 0.0, delta / IDLE_BOB_FADE_SECONDS)
	var wave := sin(_idle_time * TAU / IDLE_BOB_SECONDS)
	var sword_parent := _sword_model.get_parent() as Node3D
	var sword_up := sword_parent.global_transform.basis.inverse() * Vector3.UP
	_sword_model.position = _sword_model_base + sword_up * (wave * SWORD_IDLE_BOB * _sword_idle_blend)
	_lantern_model.position = _lantern_model_base + Vector3.UP * (wave * LANTERN_IDLE_BOB * _lantern_idle_blend)
	if _trail_active and _sword_trail != null:
		var blade := _sword_mesh.global_transform
		_sword_trail.sample(blade * _blade_tip, blade * _blade_root)


## Adds the swing trail to the sword's own viewport and finds the blade it should follow.
func _setup_sword_trail() -> void:
	_sword_view = $Sword/SubViewport
	var meshes := _sword_model.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		return
	_sword_mesh = meshes[0] as MeshInstance3D
	var pivot := _sword_mesh.global_transform.affine_inverse() * _sword_pivot.global_position
	_blade_tip = _find_blade_tip(pivot)
	_blade_root = _blade_tip.lerp(pivot, SWORD_TRAIL_SPAN)
	_sword_trail = SwordTrail.new()
	_sword_trail.name = "SwordTrail"
	_sword_view.add_child(_sword_trail)


## The vertex farthest from the swing pivot, which is the point of the blade.
func _find_blade_tip(pivot: Vector3) -> Vector3:
	var arrays := _sword_mesh.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var tip := Vector3.ZERO
	var farthest := -1.0
	for point in points:
		var distance := point.distance_squared_to(pivot)
		if distance > farthest:
			farthest = distance
			tip = point
	return tip


## Keeps the slime, claw overlay, intent bubble, and sword target centred on the enemy.
func _layout_stage() -> void:
	var centre := size * 0.5
	_slime.position = centre
	_claw.position = centre
	_layout_sword_drop_zone()
	_layout_intent_bubble()
	var frame := _claw.sprite_frames.get_frame_texture("claw", 0)
	if frame == null:
		return
	var frame_size := frame.get_size()
	if frame_size.x <= 0.0 or frame_size.y <= 0.0:
		return
	var cover := maxf(size.x / frame_size.x, size.y / frame_size.y) * 1.05
	_claw.scale = Vector2.ONE * cover


func _layout_sword_drop_zone() -> void:
	if not is_instance_valid(_sword_drop_zone):
		return
	var zone_size := _sword_drop_zone.size
	_sword_drop_zone.position = _slime.position - zone_size * 0.5 + Vector2(0, 10)


func _layout_intent_bubble() -> void:
	if not is_instance_valid(_intent_bubble) or not _intent_bubble.visible:
		return
	var bubble_size := _intent_bubble.size
	_intent_bubble.position = Vector2(
		_slime.position.x - bubble_size.x * 0.5,
		_slime.position.y - 250.0)


func _get_progress_damage_bonus() -> int:
	var run := MapSession.get_run()
	if run == null or run.data == null:
		return 0
	var current := run.data.nodes[run.current_id]
	var row: int = current.row
	if row <= 2:
		return 0
	if row <= 5:
		return 1
	if row <= 8:
		return 2
	return 3


func _refresh_intent() -> void:
	slime_intent_damage = SLIME_ATTACK_DRAIN + _progress_damage_bonus + (1 if slime_enraged else 0) + _wrath_enemy_power
	_intent_number.text = str(slime_intent_damage)
	_intent_bubble.visible = phase != Phase.DEFEAT and phase != Phase.VICTORY and phase != Phase.REWARD
	_layout_intent_bubble()


func _on_sword_mouse_entered() -> void:
	_sword_hovered = true
	_update_sword_hover(true)


func _on_sword_mouse_exited() -> void:
	_sword_hovered = false
	if not _sword_dragging:
		_update_sword_hover(false)


func _refresh_sword_status() -> void:
	if not is_instance_valid(_sword_status_panel):
		return
	var effects: Array[String] = []
	if whetstone_used_this_combat:
		effects.append("Whetstone: x2 damage")
	if fiery_oil_armed:
		effects.append("Fiery Oil armed")
	if hollow_oil_armed:
		effects.append("Hollow Oil armed")
	elif hollow_penalty_active:
		effects.append("Hollow penalty: half damage")
	if next_attack_free:
		effects.append("Next attack: 0 energy")
	if next_attack_bonus > 0:
		effects.append("Next attack: +%d damage" % next_attack_bonus)
	if PlayerInventory.has_item(&"sharp_runic_relic"):
		effects.append("Sharp Relic: +1 damage")
	if PlayerInventory.has_item(&"five_corner_runic_relic"):
		effects.append("Five Corner: +5 energy / 5 attacks")
	if PlayerInventory.has_item(&"cursed_runic_relic"):
		effects.append("Cursed Relic: 0-5 cost")
	if effects.is_empty():
		_sword_status_panel.hide()
		return
	_sword_status_label.text = "Active: " + " | ".join(effects)
	_sword_status_panel.show()


func _predict_attack_cost_text() -> String:
	if next_attack_free:
		return "0"
	if PlayerInventory.has_item(&"cursed_runic_relic"):
		return "??"
	return "1"


func _predict_attack_damage() -> int:
	var damage := 1 + attack_bonus
	if PlayerInventory.has_item(&"sharp_runic_relic"):
		damage += 1
	if hollow_oil_armed:
		damage *= 3 if slime_hp >= slime_max_hp else 2
	elif hollow_penalty_active:
		damage = maxi(int(ceil(float(damage) / 2.0)), 1)
	if whetstone_used_this_combat:
		damage *= 2
	return maxi(damage, 1)


func _update_sword_hover(force_show: bool = false) -> void:
	if not is_instance_valid(_sword_hover_panel):
		return
	var should_show := force_show or _sword_hovered or _sword_dragging
	should_show = should_show and phase == Phase.PLAYER and (not busy or _sword_dragging)
	if not should_show:
		_sword_hover_panel.hide()
		return
	var cost_text := _predict_attack_cost_text()
	var damage := _predict_attack_damage()
	_sword_hover_label.text = "[b]Weapon[/b]\n[color=#f0c36a]Energy cost:[/color] %s\n[color=#ff8a8a]Damage:[/color] %d" % [cost_text, damage]
	_sword_hover_panel.show()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		HandCursor.set_grabbing(event.pressed)
	if _sword_dragging:
		if event is InputEventMouseMotion:
			_follow_sword_mouse()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
				and not event.pressed:
			_release_sword()
		return
	if not _lantern_dragging:
		return
	if event is InputEventMouseMotion:
		_follow_mouse()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and not event.pressed:
		_release_lantern()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		HandCursor.set_grabbing(false)
		if _lantern_dragging:
			_cancel_lantern_drag()
		if _sword_dragging:
			_cancel_sword_drag()


func _exit_tree() -> void:
	HandCursor.set_grabbing(false)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if _sword_dragging:
		_cancel_sword_drag()
		return
	if _lantern_dragging:
		_cancel_lantern_drag()
		return
	if _bag_panel.visible:
		_bag_panel.hide()
		return
	_exit_combat()


# --- actions -------------------------------------------------------------------------------

func _on_sword_gui_input(event: InputEvent) -> void:
	if _is_left_click(event):
		_start_sword_drag()


func _on_lantern_gui_input(event: InputEvent) -> void:
	if _is_left_click(event):
		_start_lantern_drag()


func _on_bag_gui_input(event: InputEvent) -> void:
	if _is_left_click(event):
		_toggle_bag()


func _is_left_click(event: InputEvent) -> bool:
	if not (event is InputEventMouseButton):
		return false
	var mouse := event as InputEventMouseButton
	return mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed


## Spends energy on the sword. Oils, relics, and buffs modify cost and damage.
func _try_sword_swing() -> void:
	if phase != Phase.PLAYER or busy:
		return
	var attack_cost := _roll_attack_cost()
	if energy < attack_cost:
		_phase_label.text = "NOT ENOUGH ENERGY"
		_phase_label.add_theme_color_override("font_color", SLIME_COLOR)
		return
	busy = true
	_bag_panel.hide()
	action_started.emit(Action.SWORD)
	_tick_sky_action()
	if phase == Phase.DEFEAT:
		action_finished.emit(Action.SWORD)
		return

	energy = maxi(energy - attack_cost, 0)
	var damage := _calculate_attack_damage()
	slime_hp = maxi(slime_hp - damage, 0)
	attacks_made += 1
	_consume_attack_buffs()
	_apply_five_corner_relic()
	_update_hud()

	await _play_sword_swing()
	await _play_slime_hurt()
	if slime_hp <= 0:
		await _play_slime_death()
		await _show_reward_phase()
		action_finished.emit(Action.SWORD)
		return
	if energy <= 0:
		_end_combat(Phase.DEFEAT)
		action_finished.emit(Action.SWORD)
		return
	await _start_slime_turn()
	if phase == Phase.PLAYER:
		busy = false
	action_finished.emit(Action.SWORD)


func _roll_attack_cost() -> int:
	if next_attack_free:
		return 0
	if PlayerInventory.has_item(&"cursed_runic_relic"):
		return randi_range(0, 5)
	return 1


func _calculate_attack_damage() -> int:
	var damage := 1 + attack_bonus
	if PlayerInventory.has_item(&"sharp_runic_relic"):
		damage += 1
	if hollow_oil_armed:
		damage *= 3 if slime_hp >= slime_max_hp else 2
	elif hollow_penalty_active:
		damage = maxi(int(ceil(float(damage) / 2.0)), 1)
	if whetstone_used_this_combat:
		damage *= 2
	return maxi(damage, 1)


func _consume_attack_buffs() -> void:
	if next_attack_free:
		next_attack_free = false
	if next_attack_bonus > 0:
		attack_bonus = maxi(attack_bonus - next_attack_bonus, 0)
		next_attack_bonus = 0
	if fiery_oil_armed:
		fiery_oil_armed = false
		slime_enraged = true
		_refresh_intent()
	if hollow_oil_armed:
		hollow_oil_armed = false
		hollow_penalty_active = true


func _apply_five_corner_relic() -> void:
	if not PlayerInventory.has_item(&"five_corner_runic_relic"):
		return
	if attacks_made > 0 and attacks_made % 5 == 0:
		energy += 5
		_update_hud()


func _toggle_bag() -> void:
	if phase != Phase.PLAYER or busy:
		return
	_bag_panel.visible = not _bag_panel.visible
	if _bag_panel.visible:
		_build_bag()


func _build_bag() -> void:
	if not is_instance_valid(_bag_grid):
		return
	for child in _bag_grid.get_children():
		child.queue_free()
	_bag_grid.columns = 2
	var slot_count := PlayerInventory.capacity()
	for i in slot_count:
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(84, 52)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.0862745, 0.0862745, 0.101961, 1)
		style.border_color = Color(0.14902, 0.14902, 0.168627, 1)
		style.set_border_width_all(1)
		style.set_corner_radius_all(3)
		slot.add_theme_stylebox_override("panel", style)
		if i < PlayerInventory.items.size():
			var slot_data: Dictionary = PlayerInventory.items[i]
			var id := StringName(slot_data["id"])
			var btn := Button.new()
			btn.text = ""
			btn.flat = true
			btn.clip_text = true
			btn.icon = ItemDB.texture(id)
			btn.expand_icon = true
			btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			btn.custom_minimum_size = Vector2(84, 52)
			btn.tooltip_text = "%s\n%s" % [ItemDB.display_name(id), ItemDB.description(id)]
			btn.disabled = not _can_use_item(id)
			btn.pressed.connect(_on_bag_item_pressed.bind(id))
			slot.add_child(btn)
		else:
			var label := Label.new()
			label.text = "EMPTY"
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.add_theme_color_override("font_color", Color(0.443137, 0.443137, 0.482353, 1))
			label.add_theme_font_size_override("font_size", 12)
			slot.add_child(label)
		_bag_grid.add_child(slot)


func _can_use_item(id: StringName) -> bool:
	if phase != Phase.PLAYER or busy:
		return false
	if ItemDB.is_passive(id):
		return false
	if id == &"whetstone" and whetstone_used_this_combat:
		return false
	return true


func _tick_sky_action() -> void:
	if not track_sky:
		return
	if sky_tick_callback.is_valid():
		sky_tick_callback.call(1)
	else:
		PlayerInventory.tick_sky(1)
	if not is_inside_tree() or is_queued_for_deletion():
		return
	if PlayerInventory.is_sky_dead() and phase in [Phase.PLAYER, Phase.SLIME]:
		_end_combat(Phase.DEFEAT)
		_end_title.text = "SKY COLLAPSED"
		_end_hint.text = "The sky's energy reached zero."


func _on_bag_item_pressed(id: StringName) -> void:
	if not _can_use_item(id):
		return
	if await _use_item(id):
		_tick_sky_action()
	_build_bag()
	_update_hud()
	_refresh_intent()


func _use_item(id: StringName) -> bool:
	match id:
		&"pouch_upgrade":
			if PlayerInventory.consume_item(id):
				PlayerInventory.pouch_upgraded = true
				return true
		&"whetstone":
			if whetstone_used_this_combat:
				return false
			if PlayerInventory.consume_item(id):
				whetstone_used_this_combat = true
				return true
		&"broken_runic_relic":
			if PlayerInventory.consume_item(id):
				await _apply_broken_relic_effect()
				return true
		&"fiery_oil":
			if PlayerInventory.consume_item(id):
				fiery_oil_armed = true
				hollow_oil_armed = false
				return true
		&"hollow_oil":
			if PlayerInventory.consume_item(id):
				hollow_oil_armed = true
				hollow_penalty_active = false
				fiery_oil_armed = false
				return true
		&"healthy_strike":
			if PlayerInventory.consume_item(id):
				next_attack_free = true
				return true
		&"light_replenish_potion":
			if PlayerInventory.consume_item(id):
				energy += 2
				return true
		&"strength_enhance_potion":
			if PlayerInventory.consume_item(id):
				next_attack_bonus += 2
				attack_bonus += 2
				return true
		_:
			pass
	return false


func _apply_broken_relic_effect() -> void:
	var roll := randi_range(0, 5)
	match roll:
		0:
			energy += 2
		1:
			next_attack_bonus += 2
			attack_bonus += 2
		2:
			energy = maxi(energy - 1, 0)
			if energy <= 0 and phase == Phase.PLAYER:
				_end_combat(Phase.DEFEAT)
		3:
			var temp_id := ItemDB.random_temp_item_id()
			if temp_id != &"":
				if not PlayerInventory.add_item(temp_id):
					if await _inventory_popup.prompt(temp_id):
						PlayerInventory.add_item(temp_id)
		4:
			# Nothing happens.
			pass
		5:
			slime_hp = maxi(slime_hp - 2, 0)
			if slime_hp <= 0:
				# Defer reward display to avoid nested combat-state conflicts.
				call_deferred("_resolve_broken_relic_kill")


func _resolve_broken_relic_kill() -> void:
	if phase == Phase.PLAYER and slime_hp <= 0:
		await _play_slime_death()
		await _show_reward_phase()


## Spends the lantern for the rest of the combat: it greys out and stops taking clicks.
func _spend_lantern() -> void:
	lantern_used = true
	PlayerInventory.lantern_used = true
	_lantern.modulate = LANTERN_SPENT_TINT
	_lantern.mouse_filter = Control.MOUSE_FILTER_IGNORE


# --- lantern drag ---------------------------------------------------------------------------

## Picks the lantern up, highlights it and reveals the drop zone near the middle of the screen.
func _start_lantern_drag() -> void:
	if phase != Phase.PLAYER or busy or energy <= 0 or lantern_used:
		return
	busy = true
	_bag_panel.hide()
	_lantern_dragging = true
	_lantern_home = _lantern.position
	_lantern_grab_offset = get_global_mouse_position() - _lantern.global_position
	_lantern.z_index = 10
	_highlight_lantern()
	_show_drop_zone()
	_update_drop_zone_feedback()


## Keeps the grabbed point of the lantern under the mouse while the drag is active.
func _follow_mouse() -> void:
	var half := _lantern.size * 0.5
	_lantern.global_position = (get_global_mouse_position() - _lantern_grab_offset) \
		.clamp(-half, size - half)
	_update_drop_zone_feedback()


## Drops the lantern: activating it inside the circle, otherwise sending it home.
func _release_lantern() -> void:
	if not _lantern_dragging:
		return
	_lantern_dragging = false
	var in_zone := _is_lantern_over_drop_zone()
	_set_drop_zone_hot(false)
	_hide_drop_zone()
	if in_zone:
		_activate_lantern()
	else:
		_return_lantern_home()


func _cancel_lantern_drag() -> void:
	if not _lantern_dragging:
		return
	_lantern_dragging = false
	_set_drop_zone_hot(false)
	_hide_drop_zone()
	_return_lantern_home()


func _drop_zone_center() -> Vector2:
	return _drop_zone.position + _drop_zone.size * 0.5


func _is_lantern_over_drop_zone() -> bool:
	var lantern_center := _lantern.position + _lantern.size * 0.5
	return lantern_center.distance_to(_drop_zone_center()) <= LANTERN_DROP_RADIUS


func _highlight_lantern() -> void:
	if _lantern_highlight_tween != null and _lantern_highlight_tween.is_valid():
		_lantern_highlight_tween.kill()
	_lantern_highlight_tween = create_tween()
	_lantern_highlight_tween.set_parallel(true)
	_lantern_highlight_tween.tween_property(_lantern, "modulate", LANTERN_HIGHLIGHT_TINT, 0.12) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_lantern_highlight_tween.tween_property(_lantern_highlight, "modulate:a", 1.0, 0.12) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _show_drop_zone() -> void:
	_drop_zone_hot = false
	_drop_fill.self_modulate = Color.WHITE
	_drop_ring.self_modulate = Color.WHITE
	if _drop_zone_tween != null and _drop_zone_tween.is_valid():
		_drop_zone_tween.kill()
	_drop_zone.show()
	_drop_zone.modulate.a = 0.0
	_drop_zone_tween = create_tween()
	_drop_zone_tween.tween_property(_drop_zone, "modulate:a", 1.0, 0.15)


func _hide_drop_zone() -> void:
	if _drop_zone_tween != null and _drop_zone_tween.is_valid():
		_drop_zone_tween.kill()
	if not _drop_zone.visible:
		return
	_drop_zone_tween = create_tween()
	_drop_zone_tween.tween_property(_drop_zone, "modulate:a", 0.0, 0.12)
	_drop_zone_tween.tween_callback(_drop_zone.hide)


func _update_drop_zone_feedback() -> void:
	_set_drop_zone_hot(_is_lantern_over_drop_zone())


func _set_drop_zone_hot(hot: bool) -> void:
	if _drop_zone_hot == hot:
		return
	_drop_zone_hot = hot
	var tint := Color(1.4, 1.4, 1.4, 1.0) if hot else Color.WHITE
	_drop_fill.self_modulate = tint
	_drop_ring.self_modulate = tint


## Glows at the centre for a beat, then returns home faded and spent.
func _activate_lantern() -> void:
	action_started.emit(Action.LANTERN)
	_tick_sky_action()
	if phase == Phase.DEFEAT:
		action_finished.emit(Action.LANTERN)
		return
	energy += LANTERN_GAIN - 1
	_update_hud()
	if _lantern_highlight_tween != null and _lantern_highlight_tween.is_valid():
		_lantern_highlight_tween.kill()
	var tween := create_tween()
	tween.tween_property(_lantern, "position", _lantern_center_position(), 0.15) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_glow_light, "light_energy", _glow_base_energy + 3.0, 0.15)
	tween.parallel().tween_property(_lantern_highlight, "modulate:a", 1.0, 0.15)
	tween.parallel().tween_property(_lantern, "modulate", LANTERN_HIGHLIGHT_TINT, 0.15)
	tween.tween_interval(LANTERN_GLOW_SECONDS)
	tween.tween_property(_lantern, "position", _lantern_home, LANTERN_RETURN_SECONDS) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(_glow_light, "light_energy", _glow_base_energy,
		LANTERN_RETURN_SECONDS)
	tween.parallel().tween_property(_lantern_highlight, "modulate:a", 0.0, LANTERN_RETURN_SECONDS)
	tween.parallel().tween_property(_lantern, "modulate", LANTERN_SPENT_TINT,
		LANTERN_RETURN_SECONDS)
	await tween.finished
	_lantern.z_index = 0
	_lantern_highlight.modulate.a = 0.0
	_spend_lantern()
	if phase == Phase.PLAYER:
		busy = false
	action_finished.emit(Action.LANTERN)


## Tweens the lantern back to its hotbar slot, clearing the drag highlight.
func _return_lantern_home() -> void:
	if _lantern_highlight_tween != null and _lantern_highlight_tween.is_valid():
		_lantern_highlight_tween.kill()
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_lantern, "position", _lantern_home, LANTERN_RETURN_SECONDS) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_lantern, "modulate", Color.WHITE, LANTERN_RETURN_SECONDS)
	tween.tween_property(_lantern_highlight, "modulate:a", 0.0, LANTERN_RETURN_SECONDS * 0.6)
	await tween.finished
	_lantern.z_index = 0
	_lantern.modulate = Color.WHITE
	_lantern_highlight.modulate.a = 0.0
	if phase == Phase.PLAYER:
		busy = false


# --- sword drag -----------------------------------------------------------------------------

## Picks the sword up so it can be dragged onto the red strike marker.
func _start_sword_drag() -> void:
	if phase != Phase.PLAYER or busy:
		return
	if energy <= 0 and not next_attack_free:
		return
	busy = true
	_bag_panel.hide()
	_sword_dragging = true
	_sword_home = _sword.position
	_sword_grab_offset = get_global_mouse_position() - _sword.global_position
	_sword.z_index = 10
	_sword.modulate = SWORD_HIGHLIGHT_TINT
	_layout_sword_drop_zone()
	_show_sword_drop_zone()
	_update_sword_drop_zone_feedback()
	_update_sword_hover(true)


## Keeps the grabbed point of the sword under the mouse while the drag is active.
func _follow_sword_mouse() -> void:
	var half := _sword.size * 0.5
	_sword.global_position = (get_global_mouse_position() - _sword_grab_offset) \
		.clamp(-half, size - half)
	_update_sword_drop_zone_feedback()


## Drops the sword: a hit inside the red marker triggers the swing, otherwise it goes home.
func _release_sword() -> void:
	if not _sword_dragging:
		return
	_sword_dragging = false
	var in_zone := _is_sword_over_drop_zone()
	_set_sword_drop_zone_hot(false)
	_hide_sword_drop_zone()
	await _return_sword_home()
	busy = false
	_update_sword_hover()
	if in_zone:
		_try_sword_swing()


func _cancel_sword_drag() -> void:
	if not _sword_dragging:
		return
	_sword_dragging = false
	_set_sword_drop_zone_hot(false)
	_hide_sword_drop_zone()
	await _return_sword_home()
	busy = false
	_update_sword_hover()


func _sword_drop_zone_center() -> Vector2:
	return _sword_drop_zone.position + _sword_drop_zone.size * 0.5


func _is_sword_over_drop_zone() -> bool:
	var sword_center := _sword.position + _sword.size * 0.5
	return sword_center.distance_to(_sword_drop_zone_center()) <= SWORD_DROP_RADIUS


func _show_sword_drop_zone() -> void:
	_sword_drop_zone_hot = false
	_sword_drop_fill.self_modulate = Color.WHITE
	_sword_drop_ring.self_modulate = Color.WHITE
	if _sword_drop_zone_tween != null and _sword_drop_zone_tween.is_valid():
		_sword_drop_zone_tween.kill()
	_sword_drop_zone.show()
	_sword_drop_zone.modulate.a = 0.0
	_sword_drop_zone_tween = create_tween()
	_sword_drop_zone_tween.tween_property(_sword_drop_zone, "modulate:a", 1.0, 0.15)


func _hide_sword_drop_zone() -> void:
	if _sword_drop_zone_tween != null and _sword_drop_zone_tween.is_valid():
		_sword_drop_zone_tween.kill()
	if not _sword_drop_zone.visible:
		return
	_sword_drop_zone_tween = create_tween()
	_sword_drop_zone_tween.tween_property(_sword_drop_zone, "modulate:a", 0.0, 0.12)
	_sword_drop_zone_tween.tween_callback(_sword_drop_zone.hide)


func _update_sword_drop_zone_feedback() -> void:
	_set_sword_drop_zone_hot(_is_sword_over_drop_zone())


func _set_sword_drop_zone_hot(hot: bool) -> void:
	if _sword_drop_zone_hot == hot:
		return
	_sword_drop_zone_hot = hot
	var tint := Color(1.4, 1.4, 1.4, 1.0) if hot else Color.WHITE
	_sword_drop_fill.self_modulate = tint
	_sword_drop_ring.self_modulate = tint


## Tweens the sword back to its hotbar slot, clearing the drag highlight.
func _return_sword_home() -> void:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_sword, "position", _sword_home, SWORD_RETURN_SECONDS) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_sword, "modulate", Color.WHITE, SWORD_RETURN_SECONDS)
	await tween.finished
	_sword.z_index = 0
	_sword.modulate = Color.WHITE


func _return_button_text() -> String:
	if return_scene_override == COMBAT_ITEM_TEST_SCENE:
		return "RETURN TO ITEM TEST"
	if embed_handler.is_valid() and return_scene_override == "":
		return "RETURN TO MAP"
	return "RETURN TO MENU"


func _exit_combat() -> void:
	if TestMode.is_full():
		carried_energy = energy
	var target := return_scene_override if return_scene_override != "" else MENU_SCENE
	return_scene_override = ""
	if target == COMBAT_ITEM_TEST_SCENE:
		PlayerInventory.clear_items()
	if embed_handler.is_valid() and target != COMBAT_ITEM_TEST_SCENE:
		embed_handler.call(target)
		return
	get_tree().change_scene_to_file(target)


func _on_return_to_menu_pressed() -> void:
	if phase == Phase.REWARD:
		if embed_handler.is_valid() and return_scene_override == "":
			_exit_combat()
			return
		_show_victory_screen()
		return
	_exit_combat()


# --- slime turn ----------------------------------------------------------------------------

## Plays the hurt one-shot, then returns the slime to its idle loop while it is alive.
func _play_slime_hurt() -> void:
	_slime.play("hurt")
	slime_hurt_started.emit()
	await _slime.animation_finished
	if slime_hp > 0:
		_slime.play("idle")


## Holds the last hurt frame, then fades the slime out. There is no death animation yet.
func _play_slime_death() -> void:
	_slime.stop()
	slime_died.emit()
	await get_tree().create_timer(DEATH_HOLD_SECONDS).timeout
	var tween := create_tween()
	tween.tween_property(_slime, "modulate:a", 0.0, DEATH_FADE_SECONDS) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tween.finished
	_slime.hide()


## Runs the slime's retaliation: a short beat, its attack, then the claw overlay.
func _start_slime_turn() -> void:
	phase = Phase.SLIME
	_bag_panel.hide()
	_refresh_intent()
	_update_hud()
	phase_changed.emit(phase)
	await get_tree().create_timer(SLIME_TURN_DELAY).timeout
	_slime.play("attack")
	slime_attack_started.emit()
	await get_tree().create_timer(CLAW_START_SECONDS).timeout
	_show_claw_marks()
	await _slime.animation_finished
	if slime_hp > 0:
		_slime.play("idle")
	var claw_remaining := CLAW_SECONDS - (ATTACK_FRAMES / ACTION_FPS - CLAW_START_SECONDS)
	if claw_remaining > 0.0:
		await get_tree().create_timer(claw_remaining).timeout
	_hide_claw_marks()
	if slime_hp <= 0:
		await _play_slime_death()
		await _show_reward_phase()
		return
	if energy <= 0:
		_end_combat(Phase.DEFEAT)
		return
	phase = Phase.PLAYER
	_refresh_intent()
	_update_hud()
	phase_changed.emit(phase)


## The claw landing drains energy; enraged slimes take recoil when they attack.
func _show_claw_marks() -> void:
	energy = maxi(energy - slime_intent_damage, 0)
	if slime_enraged:
		slime_hp = maxi(slime_hp - 3, 0)
	_update_hud()
	_play_player_hit_impact()
	_claw.show()
	_claw.play("claw")
	claw_marks_shown.emit()


func _play_player_hit_impact() -> void:
	# Brief screen shake + impact flash so the hit lands on the player.
	var base_pos := position
	var shake := create_tween()
	shake.tween_property(self, "position", base_pos + Vector2(-14, 6), 0.03)
	shake.tween_property(self, "position", base_pos + Vector2(12, -8), 0.03)
	shake.tween_property(self, "position", base_pos + Vector2(-10, 4), 0.03)
	shake.tween_property(self, "position", base_pos + Vector2(8, -3), 0.03)
	shake.tween_property(self, "position", base_pos, 0.04)
	var flash := ColorRect.new()
	flash.color = Color(1.0, 0.15, 0.12, 0.28)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)
	var ft := create_tween()
	ft.tween_property(flash, "color:a", 0.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	ft.tween_callback(flash.queue_free)


func _hide_claw_marks() -> void:
	_claw.hide()
	_claw.stop()
	claw_marks_hidden.emit()


func _show_reward_phase() -> void:
	if reward_claimed:
		_show_victory_screen()
		return
	phase = Phase.REWARD
	busy = true
	_bag_panel.hide()
	_refresh_intent()
	await _claim_rewards()
	_end_title.text = "REWARDS"
	_end_title.add_theme_color_override("font_color", PLAYER_COLOR)
	_end_hint.text = "The slime is defeated. Claim your spoils."
	_end_rewards.show()
	_end_rewards.text = _reward_text()
	_return_button.text = "CONTINUE"
	_end_overlay.show()
	_update_hud()
	phase_changed.emit(phase)


func _claim_rewards() -> void:
	if reward_claimed:
		return
	reward_claimed = true
	gold_reward = REWARD_GOLD
	energy_reward = REWARD_ENERGY
	PlayerInventory.add_gold(gold_reward)
	energy += energy_reward
	if randf() < DROP_CHANCE:
		var drop_id := ItemDB.random_drop_id(DROP_RETAIN_CHANCE)
		if drop_id != &"":
			if PlayerInventory.add_item(drop_id):
				reward_item_id = drop_id
			elif await _inventory_popup.prompt(drop_id) and PlayerInventory.add_item(drop_id):
				reward_item_id = drop_id
			else:
				reward_item_id = &""
	_update_hud()
	_build_bag()


func _reward_text() -> String:
	var lines: Array[String] = []
	lines.append("[color=#f2d94e]Gold:[/color] +%d (Total %d)" % [gold_reward, PlayerInventory.gold])
	lines.append("[color=#7ad17a]Energy:[/color] +%d" % energy_reward)
	if reward_item_id != &"":
		var item_name := ItemDB.display_name(reward_item_id)
		lines.append("[color=#d7b3ff]Item:[/color] %s" % item_name)
	else:
		lines.append("[color=#a0a0ad]Item:[/color] No item drop")
	return "\n".join(lines)


func _show_victory_screen() -> void:
	phase = Phase.VICTORY
	busy = true
	_bag_panel.hide()
	_refresh_intent()
	_end_title.text = "VICTORY"
	_end_title.add_theme_color_override("font_color", PLAYER_COLOR)
	_end_hint.text = "The slime melts into the dark."
	_end_rewards.show()
	_end_rewards.text = _reward_text()
	_return_button.text = _return_button_text()
	_end_overlay.show()
	_update_hud()
	phase_changed.emit(phase)


## Locks input and shows the shared end panel with the outcome's title, hint and colour.
func _end_combat(outcome: Phase) -> void:
	phase = outcome
	busy = true
	_bag_panel.hide()
	_refresh_intent()
	_update_hud()
	_end_rewards.hide()
	_return_button.text = _return_button_text()
	if outcome == Phase.VICTORY:
		_end_title.text = "VICTORY"
		_end_title.add_theme_color_override("font_color", PLAYER_COLOR)
		_end_hint.text = "The slime melts into the dark."
	else:
		_end_title.text = "DEFEAT"
		_end_title.add_theme_color_override("font_color", SLIME_COLOR)
		_end_hint.text = "Your energy ran out."
	_end_overlay.show()
	phase_changed.emit(phase)


func _update_hud() -> void:
	_energy_count.text = str(energy)
	var text := "YOUR TURN"
	var color := PLAYER_COLOR
	if phase == Phase.SLIME:
		text = "SLIME TURN"
		color = SLIME_COLOR
	elif phase == Phase.REWARD:
		text = "REWARDS"
		color = PLAYER_COLOR
	elif phase == Phase.DEFEAT:
		text = "DEFEAT"
		color = SLIME_COLOR
	elif phase == Phase.VICTORY:
		text = "VICTORY"
		color = PLAYER_COLOR
	_phase_label.text = text
	_phase_label.add_theme_color_override("font_color", color)
	_refresh_sword_status()
	_update_sword_hover()


# --- animations ----------------------------------------------------------------------------

## Where the whole sword winds up: above the slime, ready to chop down.
func _sword_raise_position() -> Vector2:
	return Vector2(_slime.position.x - _sword.size.x * 0.9,
		_slime.position.y - _sword.size.y)


## Where the whole sword ends its chop: below and right of the slime's centre.
func _sword_slash_position() -> Vector2:
	return Vector2(_slime.position.x - _sword.size.x * 0.1,
		_slime.position.y + _sword.size.y * 0.45)


func _play_sword_swing() -> void:
	var base := _sword.position
	var tween := create_tween()
	tween.tween_property(_sword, "position", _sword_raise_position(), 0.16) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_sword_pivot, "rotation:z", _sword_base_rotation.z + 0.18, 0.16) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_sword_pivot, "position",
		_sword_base_position + Vector3(-0.04, 0.03, 0.0), 0.16)
	tween.tween_callback(_begin_sword_trail)
	tween.tween_property(_sword, "position", _sword_slash_position(), 0.18) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(_sword_pivot, "rotation:z", _sword_base_rotation.z - 0.85, 0.18) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(_sword_pivot, "position",
		_sword_base_position + Vector3(0.35, -0.18, 0.0), 0.18)
	tween.tween_callback(_end_sword_trail)
	tween.tween_property(_sword, "position", base, 0.28) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(_sword_pivot, "rotation:z", _sword_base_rotation.z, 0.28) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(_sword_pivot, "position", _sword_base_position, 0.28)
	await tween.finished


## Starts sampling the blade as the down-stroke begins.
func _begin_sword_trail() -> void:
	_trail_active = true
	if _sword_trail != null:
		_sword_trail.start()


## Stops sampling; the ribbon fades out on its own over `SwordTrail.LIFETIME`.
func _end_sword_trail() -> void:
	_trail_active = false
	if _sword_trail != null:
		_sword_trail.stop()


## Top-left that centres the lantern inside the drop zone.
func _lantern_center_position() -> Vector2:
	return _drop_zone_center() - _lantern.size * 0.5


# --- sprite frames -------------------------------------------------------------------------

## Builds the slime animations at runtime so the scene file stays free of frame plumbing.
func _build_slime_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	_add_animation(frames, "idle", IDLE_DIR, IDLE_FRAMES, IDLE_FPS, true)
	_add_animation(frames, "hurt", HURT_DIR, HURT_FRAMES, ACTION_FPS, false)
	_add_animation(frames, "attack", ATTACK_DIR, ATTACK_FRAMES, ACTION_FPS, false)
	return frames


func _build_claw_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	_add_animation(frames, "claw", CLAW_DIR, CLAW_FRAMES, ACTION_FPS, false)
	return frames


func _add_animation(frames: SpriteFrames, _name: String, dir: String, count: int,
		fps: float, loop: bool) -> void:
	frames.add_animation(_name)
	frames.set_animation_speed(_name, fps)
	frames.set_animation_loop(_name, loop)
	for i in range(1, count + 1):
		frames.add_frame(_name, load(dir % i))


## Recolours the black claw art so it reads against the dark scene.
func _build_claw_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = CLAW_SHADER
	var _material := ShaderMaterial.new()
	_material.shader = shader
	_material.set_shader_parameter("tint", CLAW_TINT)
	return _material
