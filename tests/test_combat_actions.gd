extends "res://tests/harness.gd"
## Combat rules: the sword is dragged onto its strike marker and ends the turn, the slime
## plays hurt/attack/claw, the lantern is dragged into its drop zone for a one-time boost,
## the bag is free, five sword hits lead to the reward phase, and zero energy ends in defeat.

const COMBAT_SCENE := "res://src/scenes/combat_screen.tscn"
const MENU_SCENE := "res://src/scenes/menu.tscn"


func run(t) -> void:
	TestMode.set_mode(TestMode.Mode.COMBAT)
	PlayerInventory.reset()
	var packed: PackedScene = load(COMBAT_SCENE)
	t.truthy("combat_screen.tscn loads", packed)
	if packed == null:
		return

	var combat: CombatScreen = packed.instantiate()
	t.tree.root.add_child(combat)
	await t.frames(3)

	var slime := combat.get_node("%Slime") as AnimatedSprite2D
	var claw := combat.get_node("%ClawMarks") as AnimatedSprite2D
	var phase_label := combat.get_node("%PhaseLabel") as Label
	var end_overlay := combat.get_node("%EndOverlay") as Control
	var sword := combat.get_node("Sword") as Control
	var pivot := combat.get_node("Sword/SubViewport/SwordPivot") as Node3D
	var lantern := combat.get_node("Lantern") as Control
	var bag := combat.get_node("Bag") as Control
	var panel := combat.get_node("%BagPanel") as Control
	var sword_base := sword.position
	var lantern_base := lantern.position
	var pivot_base := pivot.position

	t.equal("player starts with the full energy", combat.energy, CombatScreen.START_ENERGY)
	t.check("slime hp starts within its range",
		combat.slime_hp >= CombatScreen.SLIME_MIN_HP
			and combat.slime_hp <= CombatScreen.SLIME_MAX_HP,
		"hp=%d range=%d..%d" % [combat.slime_hp, CombatScreen.SLIME_MIN_HP,
			CombatScreen.SLIME_MAX_HP])
	t.equal("slime max hp is five", CombatScreen.SLIME_MAX_HP, 5)
	# Pin the roll so the hit sequence below is deterministic.
	combat.slime_hp = CombatScreen.SLIME_MAX_HP
	combat.slime_max_hp = CombatScreen.SLIME_MAX_HP
	t.equal("player starts in the attack phase", combat.phase, CombatScreen.Phase.PLAYER)
	t.equal("energy label starts full", (combat.get_node("%EnergyCount") as Label).text,
		str(CombatScreen.START_ENERGY))
	t.equal("phase label starts on the player", phase_label.text, "YOUR TURN")
	t.falsy("bag panel starts hidden", panel.visible)
	t.falsy("claw marks start hidden", claw.visible)
	t.falsy("end overlay starts hidden", end_overlay.visible)
	t.falsy("lantern starts unused", combat.lantern_used)
	t.check("hand cursor is installed", HandCursor.is_installed())

	# --- sword drag: hurt, slime turn, attack, claw, back to the player ------------------------
	await _drag(t, combat, sword, combat.get_node("%SwordDropZone") as Control)
	await combat.action_started
	await t.frames(1)
	t.check("sword action locks input", combat.busy)
	t.check("sword spends one energy", combat.energy == CombatScreen.START_ENERGY - 1,
		"energy=%d" % combat.energy)
	t.equal("sword takes one slime hit point", combat.slime_hp, 4)
	var left_corner := await _wait_for(t, func() -> bool:
		return not sword.position.is_equal_approx(sword_base))
	t.check("the whole sword leaves its corner", left_corner,
		"position=%s base=%s" % [sword.position, sword_base])
	var raised := await _wait_for(t, func() -> bool: return sword.position.y < sword_base.y - 1.0)
	t.check("the whole sword raises above its corner", raised,
		"position=%s base=%s" % [sword.position, sword_base])
	var pivoted := await _wait_for(t, func() -> bool:
		return not pivot.position.is_equal_approx(pivot_base))
	t.check("the blade pivots during the swing", pivoted,
		"position=%s base=%s" % [pivot.position, pivot_base])

	await combat.slime_hurt_started
	t.equal("sword attack plays the slime hurt animation", slime.animation, "hurt")

	# A drag during the exchange must not spend the lantern's one use.
	_click(t, _visible_center(lantern, combat))
	await t.frames(1)
	t.falsy("blocked lantern drag is not consumed", combat.lantern_used)
	t.check("blocked lantern drag is ignored", combat.energy == CombatScreen.START_ENERGY - 1,
		"energy=%d" % combat.energy)

	await combat.slime_attack_started
	t.equal("the attack itself does not drain yet", combat.energy,
		CombatScreen.START_ENERGY - 1)
	t.equal("sword attack ends the player turn", combat.phase, CombatScreen.Phase.SLIME)
	t.equal("phase label shows the slime turn", phase_label.text, "SLIME TURN")
	t.equal("slime plays its attack animation", slime.animation, "attack")

	await combat.claw_marks_shown
	t.equal("the claw drains one energy", combat.energy, CombatScreen.START_ENERGY - 2)
	t.check("claw marks appear", claw.visible)
	var claw_start := Time.get_ticks_msec()
	t.equal("claw marks play their animation", claw.animation, "claw")

	await combat.claw_marks_hidden
	t.falsy("claw marks disappear", claw.visible)
	var claw_ms := Time.get_ticks_msec() - claw_start
	t.check("claw marks stay for about a second", claw_ms >= 800 and claw_ms <= 1300,
		"visible=%dms" % claw_ms)

	await combat.action_finished
	await t.frames(3)
	t.falsy("sword exchange releases input", combat.busy)
	t.equal("a full exchange costs two energy", combat.energy,
		CombatScreen.START_ENERGY - 2)
	t.equal("player gets the turn back", combat.phase, CombatScreen.Phase.PLAYER)
	t.equal("phase label returns to the player", phase_label.text, "YOUR TURN")
	t.check("sword returns to its corner", sword.position.is_equal_approx(sword_base),
		"position=%s base=%s" % [sword.position, sword_base])
	t.check("the blade returns to its base", pivot.position.is_equal_approx(pivot_base),
		"position=%s base=%s" % [pivot.position, pivot_base])
	t.equal("slime returns to idle", slime.animation, "idle")

	# --- lantern drag: one use per combat, does not end the turn --------------------------------
	var energy_before := combat.energy
	var lantern_start := Time.get_ticks_msec()
	await _drag(t, combat, lantern, combat.get_node("%DropZone") as Control)
	# The lantern activates synchronously on release, so `action_started` has already fired;
	# wait on the animation instead of the signal.
	var pulled := await _wait_for(t, func() -> bool:
		return not lantern.position.is_equal_approx(lantern_base))
	t.check("lantern is pulled toward the middle", pulled,
		"position=%s base=%s" % [lantern.position, lantern_base])
	await combat.action_finished
	var lantern_ms := Time.get_ticks_msec() - lantern_start
	t.check("the lantern holds for a beat", lantern_ms >= 600, "elapsed=%dms" % lantern_ms)
	t.equal("lantern nets two energy", combat.energy, energy_before + 2)
	t.check("lantern is spent", combat.lantern_used)
	t.near("spent lantern is dimmed", lantern.modulate.a, 0.45, 0.01)
	t.equal("spent lantern ignores clicks", lantern.mouse_filter,
		Control.MOUSE_FILTER_IGNORE)
	t.equal("lantern does not end the turn", combat.phase, CombatScreen.Phase.PLAYER)
	t.check("lantern returns to its corner", lantern.position.is_equal_approx(lantern_base),
		"position=%s base=%s" % [lantern.position, lantern_base])

	var spent_energy := combat.energy
	await _drag(t, combat, lantern, combat.get_node("%DropZone") as Control)
	await t.frames(2)
	t.equal("lantern cannot be used twice", combat.energy, spent_energy)
	t.falsy("second lantern drag does not start an action", combat.busy)

	# --- bag: free and does not end the turn ---------------------------------------------------
	var before := combat.energy
	_click(t, _visible_center(bag, combat))
	await t.frames(2)
	t.check("bag opens the panel", panel.visible)
	t.equal("bag does not spend energy", combat.energy, before)
	t.equal("bag does not end the turn", combat.phase, CombatScreen.Phase.PLAYER)

	var bag_rect := bag.get_global_rect()
	var panel_rect := panel.get_global_rect()
	t.check("bag panel sits above the bag", panel_rect.end.y <= bag_rect.position.y,
		"panel=%s bag=%s" % [panel_rect, bag_rect])
	t.check("bag panel is right-aligned", is_equal_approx(panel_rect.end.x, bag_rect.end.x),
		"panel=%s bag=%s" % [panel_rect, bag_rect])
	var grid := panel.get_node_or_null("VBox/BagGrid") as GridContainer
	t.truthy("bag grid exists", grid)
	if grid != null:
		t.equal("bag panel has one slot per inventory slot",
			grid.get_child_count(), PlayerInventory.capacity())

	_click_at(t, panel.get_global_rect().get_center())
	await t.frames(2)
	t.equal("bag panel blocks clicks behind it", combat.energy, before)

	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	t.tree.root.push_input(esc, true)
	await t.frames(2)
	t.falsy("Esc closes the bag panel", panel.visible)

	_click(t, _visible_center(bag, combat))
	await t.frames(2)
	t.check("bag reopens the panel", panel.visible)
	_click(t, _visible_center(bag, combat))
	await t.frames(2)
	t.falsy("bag closes the panel", panel.visible)

	# --- cursor --------------------------------------------------------------------------------
	var at := Vector2(10, 10)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = at
	press.global_position = at
	t.tree.root.push_input(press, true)
	await t.frames(1)
	t.check("left press switches to the grabbing hand", HandCursor.is_grabbing())
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = at
	release.global_position = at
	t.tree.root.push_input(release, true)
	await t.frames(1)
	t.falsy("release restores the open hand", HandCursor.is_grabbing())

	t.discard(combat)

	# --- five hits: reward phase, then victory --------------------------------------------------
	PlayerInventory.reset()
	var fight: CombatScreen = packed.instantiate()
	t.tree.root.add_child(fight)
	await t.frames(3)

	var fight_slime := fight.get_node("%Slime") as AnimatedSprite2D
	var fight_claw := fight.get_node("%ClawMarks") as AnimatedSprite2D
	var fight_label := fight.get_node("%PhaseLabel") as Label
	var fight_overlay := fight.get_node("%EndOverlay") as Control
	var fight_sword := fight.get_node("Sword") as Control
	var attacks := [0]
	var deaths := [0]
	fight.slime_attack_started.connect(func() -> void: attacks[0] += 1)
	fight.slime_died.connect(func() -> void: deaths[0] += 1)

	t.check("a fresh fight rolls the slime hp in range",
		fight.slime_hp >= CombatScreen.SLIME_MIN_HP
			and fight.slime_hp <= CombatScreen.SLIME_MAX_HP,
		"hp=%d" % fight.slime_hp)
	fight.slime_hp = CombatScreen.SLIME_MAX_HP
	fight.slime_max_hp = CombatScreen.SLIME_MAX_HP
	t.equal("a fresh fight starts full", fight.energy, CombatScreen.START_ENERGY)

	await _drag(t, fight, fight.get_node("Lantern") as Control,
		fight.get_node("%DropZone") as Control)
	await fight.action_finished
	t.equal("the lantern buys two energy", fight.energy, CombatScreen.START_ENERGY + 2)

	var exchange_energy := CombatScreen.START_ENERGY + 2
	for hit in range(5):
		await _drag(t, fight, fight_sword, fight.get_node("%SwordDropZone") as Control)
		await fight.action_finished
		t.equal("hit %d leaves %d hp" % [hit + 1, 4 - hit], fight.slime_hp, 4 - hit)
		var expected := exchange_energy - 1
		if hit < 4:
			expected -= 1
		else:
			expected += CombatScreen.REWARD_ENERGY
		t.equal("hit %d leaves the expected energy" % (hit + 1), fight.energy, expected)
		exchange_energy = expected
		if hit < 4:
			t.equal("hit %d hands the turn back" % (hit + 1), fight.phase,
				CombatScreen.Phase.PLAYER)
			t.check("hit %d leaves the slime visible" % (hit + 1), fight_slime.visible)
			t.equal("hit %d lets the slime retaliate" % (hit + 1), attacks[0], hit + 1)
		else:
			t.equal("the fifth hit starts the reward phase", fight.phase,
				CombatScreen.Phase.REWARD)
			t.equal("the killing blow skips the slime turn", attacks[0], 4)
			t.equal("the slime dies once", deaths[0], 1)

	t.equal("the reward phase leaves the player locked", fight.busy, true)
	t.check("the reward phase fades the slime out", is_zero_approx(fight_slime.modulate.a),
		"alpha=%.3f" % fight_slime.modulate.a)
	t.falsy("the reward phase hides the slime", fight_slime.visible)
	t.falsy("the reward phase leaves no claw marks", fight_claw.visible)
	t.equal("phase label shows rewards", fight_label.text, "REWARDS")
	t.check("reward overlay appears", fight_overlay.visible)
	t.equal("reward title", (fight.get_node("%EndTitle") as Label).text, "REWARDS")
	t.equal("reward hint", (fight.get_node("%EndHint") as Label).text,
		"The slime is defeated. Claim your spoils.")
	t.equal("reward button continues", (fight.get_node("%ReturnButton") as Button).text,
		"CONTINUE")

	var reward_energy := fight.energy
	var continue_button := fight.get_node("%ReturnButton") as Button
	continue_button.pressed.emit()
	await t.frames(2)

	t.equal("continuing shows victory", fight.phase, CombatScreen.Phase.VICTORY)
	t.equal("phase label shows victory", fight_label.text, "VICTORY")
	t.equal("victory label is green", fight_label.get_theme_color("font_color"),
		CombatScreen.PLAYER_COLOR)
	t.check("victory overlay stays visible", fight_overlay.visible)
	t.equal("victory title", (fight.get_node("%EndTitle") as Label).text, "VICTORY")
	t.equal("victory hint", (fight.get_node("%EndHint") as Label).text,
		"The slime melts into the dark.")
	t.equal("victory button returns to the menu",
		(fight.get_node("%ReturnButton") as Button).text, "RETURN TO MENU")
	t.equal("victory keeps the reward energy", fight.energy, reward_energy)

	var locked_energy := fight.energy
	await _drag(t, fight, fight_sword, fight.get_node("%SwordDropZone") as Control)
	await t.frames(3)
	t.equal("victory ignores further sword drags", fight.energy, locked_energy)
	t.check("victory keeps input locked", fight.busy)

	t.discard(fight)
	await t.frames(2)

	# --- one swing at one energy: defeat --------------------------------------------------------
	PlayerInventory.reset()
	var loss: CombatScreen = packed.instantiate()
	t.tree.root.add_child(loss)
	await t.frames(3)

	var loss_label := loss.get_node("%PhaseLabel") as Label
	var loss_overlay := loss.get_node("%EndOverlay") as Control
	var loss_sword := loss.get_node("Sword") as Control
	var loss_attacks := [0]
	loss.slime_attack_started.connect(func() -> void: loss_attacks[0] += 1)

	t.equal("a fresh fight starts full", loss.energy, CombatScreen.START_ENERGY)
	loss.energy = 1
	loss.slime_hp = CombatScreen.SLIME_MAX_HP
	loss.slime_max_hp = CombatScreen.SLIME_MAX_HP

	await _drag(t, loss, loss_sword, loss.get_node("%SwordDropZone") as Control)
	await loss.action_finished
	t.equal("the last energy swing leaves the slime alive", loss.slime_hp, 4)
	t.equal("running out of energy ends in defeat", loss.phase, CombatScreen.Phase.DEFEAT)
	t.equal("the last swing skips the slime turn", loss_attacks[0], 0)
	t.equal("defeat leaves the player locked", loss.busy, true)
	t.equal("energy label shows zero", (loss.get_node("%EnergyCount") as Label).text, "0")
	t.equal("phase label shows defeat", loss_label.text, "DEFEAT")
	t.check("end overlay appears", loss_overlay.visible)
	t.equal("end overlay blocks input", loss_overlay.mouse_filter, Control.MOUSE_FILTER_STOP)
	t.equal("defeat title", (loss.get_node("%EndTitle") as Label).text, "DEFEAT")
	t.equal("defeat hint", (loss.get_node("%EndHint") as Label).text, "Your energy ran out.")

	var loss_panel := loss_overlay.get_node("EndPanel") as Control
	t.truthy("end panel exists", loss_panel)
	if loss_panel != null:
		t.check("end panel is centred",
			loss_panel.position.is_equal_approx((loss_overlay.size - loss_panel.size) * 0.5),
			"position=%s size=%s" % [loss_panel.position, loss_panel.size])

	var button := loss.get_node("%ReturnButton") as Button
	t.truthy("return button exists", button)
	if button != null:
		t.equal("return button label", button.text, "RETURN TO MENU")
		var connections := button.get_signal_connection_list("pressed")
		t.equal("return button has one handler", connections.size(), 1)
		if connections.size() == 1:
			var target: Callable = connections[0]["callable"]
			t.equal("return button calls _on_return_to_menu_pressed",
				target.get_method(), "_on_return_to_menu_pressed")
		button.pressed.emit()
		await t.frames(3)
		var current: Node = t.tree.current_scene
		t.truthy("return button opens a scene", current)
		if current != null:
			t.equal("return button opens the menu", current.scene_file_path, MENU_SCENE)
			t.tree.current_scene = null
			t.discard(current)

	t.discard(loss)
	await t.frames(2)

	# --- a dead sky ends the fight -------------------------------------------------------------
	PlayerInventory.reset()
	PlayerInventory.sky_health = 0
	CombatScreen.track_sky = true
	var sky_loss: CombatScreen = packed.instantiate()
	t.tree.root.add_child(sky_loss)
	await t.frames(3)

	sky_loss.energy = CombatScreen.START_ENERGY
	await _drag(t, sky_loss, sky_loss.get_node("Sword") as Control,
		sky_loss.get_node("%SwordDropZone") as Control)
	await sky_loss.action_finished
	t.equal("a collapsed sky ends the fight", sky_loss.phase, CombatScreen.Phase.DEFEAT)
	t.equal("the collapsed-sky title", (sky_loss.get_node("%EndTitle") as Label).text,
		"SKY COLLAPSED")
	t.equal("the collapsed-sky hint", (sky_loss.get_node("%EndHint") as Label).text,
		"The sky's energy reached zero.")
	await t.frames(2)
	t.discard(sky_loss)
	await t.frames(2)
	CombatScreen.track_sky = false
	PlayerInventory.reset()

	TestMode.set_mode(TestMode.Mode.COMBAT)


## Presses the control, centres it on the drop zone, then releases. Headless has no mouse
## position, so the intermediate move is applied to the control directly.
func _drag(t, combat: CombatScreen, control: Control, zone: Control) -> void:
	_press(t, _visible_center(control, combat))
	await t.frames(1)
	control.position = zone.position + zone.size * 0.5 - control.size * 0.5
	await t.frames(1)
	_release(t, zone.get_global_rect().get_center())


## A point inside the viewport: the lantern and sword run past the bottom edge.
func _visible_center(control: Control, combat: Control) -> Vector2:
	var rect := control.get_global_rect()
	return Vector2(rect.get_center().x, minf(rect.get_center().y, combat.size.y - 16.0))


func _wait_for(t, predicate: Callable, max_frames: int = 240) -> bool:
	for i in max_frames:
		if predicate.call():
			return true
		await t.frames(1)
	return false


func _click(t, at: Vector2) -> void:
	_click_at(t, at)


func _click_at(t, at: Vector2) -> void:
	_press(t, at)
	_release(t, at)


func _press(t, at: Vector2) -> void:
	var hover := InputEventMouseMotion.new()
	hover.position = at
	hover.global_position = at
	t.tree.root.push_input(hover, true)

	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = at
	press.global_position = at
	t.tree.root.push_input(press, true)


func _release(t, at: Vector2) -> void:
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = at
	release.global_position = at
	t.tree.root.push_input(release, true)
