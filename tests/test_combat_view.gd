extends "res://tests/harness.gd"
## First-person combat staging scene: composition and HUD wiring.
##
## The checks pin the layout the user asked for: slime facing the viewer and dimmed, a 3D sword
## bottom-left with its tip angled inward toward the slime, a 3D lantern bottom-right with the
## bag outside it, energy top-right, a vignette that darkens the world without covering the
## HUD, drifting shadow motes, the two hidden drag-and-drop zones, a full-screen claw overlay,
## and the hidden end screen. Gameplay rules live in `test_combat_actions.gd`.

const COMBAT_SCENE := "res://src/scenes/combat_screen.tscn"
const COMBAT_SCRIPT := "res://src/scripts/combat_screen.gd"


func run(t) -> void:
	TestMode.set_mode(TestMode.Mode.COMBAT)
	PlayerInventory.reset()
	var packed: PackedScene = load(COMBAT_SCENE)
	t.truthy("combat_screen.tscn loads", packed)
	if packed == null:
		return

	var combat: Control = packed.instantiate()
	t.equal("combat root is named Combat", combat.name, "Combat")
	t.tree.root.add_child(combat)
	await t.frames(2)

	t.truthy("combat root carries combat_screen.gd",
		combat.get_script() != null and combat.get_script().resource_path == COMBAT_SCRIPT)
	var size := combat.size
	t.check("combat fills the viewport", size.x > 0.0 and size.y > 0.0, "size=%s" % size)

	# --- background and slime -----------------------------------------------------------------
	var background := combat.get_node_or_null("Background") as ColorRect
	t.truthy("background exists", background)
	if background != null:
		t.check("background is near-black", background.color.v < 0.1, "color=%s" % background.color)

	var slime := combat.get_node_or_null("%Slime") as AnimatedSprite2D
	t.truthy("slime exists", slime)
	if slime != null:
		var frames := slime.sprite_frames
		t.truthy("slime has sprite frames", frames)
		if frames != null:
			t.check("slime has an idle animation", frames.has_animation("idle"))
			t.equal("idle has 12 frames", frames.get_frame_count("idle"), 12)
			t.check("idle loops", frames.get_animation_loop("idle"))
			t.near("idle runs at 10 fps", frames.get_animation_speed("idle"), 10.0, 0.01)
			t.check("slime has a hurt animation", frames.has_animation("hurt"))
			t.equal("hurt has 8 frames", frames.get_frame_count("hurt"), 8)
			t.falsy("hurt does not loop", frames.get_animation_loop("hurt"))
			t.near("hurt runs at 12 fps", frames.get_animation_speed("hurt"), 12.0, 0.01)
			t.check("slime has an attack animation", frames.has_animation("attack"))
			t.equal("attack has 15 frames", frames.get_frame_count("attack"), 15)
			t.falsy("attack does not loop", frames.get_animation_loop("attack"))
			t.near("attack runs at 12 fps", frames.get_animation_speed("attack"), 12.0, 0.01)
		t.check("slime is playing idle", slime.is_playing() and slime.animation == "idle",
			"animation=%s playing=%s" % [slime.animation, slime.is_playing()])
		t.near("slime is horizontally centred", slime.position.x, size.x * 0.5)
		t.near("slime is vertically centred", slime.position.y, size.y * 0.5)
		t.check("slime is dimmed, not full bright", slime.modulate.v < 0.8,
			"modulate=%s" % slime.modulate)
		t.check("slime is scaled down", slime.scale.x <= 0.55 and slime.scale.y <= 0.55,
			"scale=%s" % slime.scale)

	# --- sword: 3D model bottom-left, tip angled inward ---------------------------------------
	var sword := combat.get_node_or_null("Sword") as Control
	t.truthy("sword exists", sword)
	if sword != null:
		var rect := sword.get_global_rect()
		t.check("sword sits bottom-left",
			rect.position.x < size.x * 0.25 and rect.position.y > size.y * 0.6
				and rect.end.x < size.x * 0.45 and rect.end.y > size.y * 0.9,
			"rect=%s" % rect)
		t.check("sword is tucked into the bottom edge", rect.end.y >= size.y - 1.0,
			"rect=%s size=%s" % [rect, size])
		t.check("sword runs past the bottom edge", rect.end.y > size.y + 1.0,
			"rect=%s size=%s" % [rect, size])
		t.check("sword is large enough to read", rect.size.x >= 260.0 and rect.size.y >= 260.0,
			"size=%s" % rect.size)
		t.check("sword is a 3D viewport", sword is SubViewportContainer)
		var sword_material := sword.material as ShaderMaterial
		t.truthy("sword has a pixelate material", sword_material)
		if sword_material != null:
			t.truthy("sword pixelate material has a shader", sword_material.shader)
			t.near("sword pixelate block is 3 px",
				sword_material.get_shader_parameter("block_size"), 3.0, 0.01)
		var sword_view := sword.get_node_or_null("SubViewport") as SubViewport
		t.truthy("sword viewport exists", sword_view)
		if sword_view != null:
			t.check("sword viewport is transparent", sword_view.transparent_bg)
			t.check("sword viewport owns its world", sword_view.own_world_3d)
			t.truthy("sword viewport has a camera",
				sword_view.get_node_or_null("Camera3D") is Camera3D)
			var trail := sword_view.get_node_or_null("SwordTrail") as SwordTrail
			t.truthy("sword trail exists", trail)
			if trail != null:
				t.check("sword trail lives in the sword's world", trail.get_parent() == sword_view)
				t.falsy("sword trail starts hidden", trail.visible)
				t.falsy("sword trail starts inactive", trail.is_active())
			var sword_pivot := sword_view.get_node_or_null("SwordPivot") as Node3D
			t.truthy("sword pivot exists", sword_pivot)
			if sword_pivot != null:
				t.near("sword pivot sits at the pommel (x)", sword_pivot.position.x, -0.505, 0.01)
				t.near("sword pivot sits at the pommel (y)", sword_pivot.position.y, -0.976, 0.01)
				t.check("sword pivot yaws around Y", absf(sword_pivot.rotation.y) > 0.01,
					"rotation=%s" % sword_pivot.rotation)
				var sword_flip := sword_pivot.get_node_or_null("SwordFlip") as Node3D
				t.truthy("sword flip exists", sword_flip)
				if sword_flip != null:
					var sword_roll := sword_flip.get_node_or_null("SwordRoll") as Node3D
					t.truthy("sword roll exists", sword_roll)
					if sword_roll != null:
						t.near("sword roll turns the blade 50 degrees", sword_roll.rotation.y, -0.872665, 0.001)
						var sword_model := sword_roll.get_node_or_null("SwordModel") as Node3D
						t.truthy("sword model hangs off the roll", sword_model)
						if sword_model != null:
							t.truthy("sword model has a mesh",
								not sword_model.find_children("*", "MeshInstance3D", true, false).is_empty())
							var tip: Vector3 = sword_model.global_transform.basis * Vector3.DOWN
							t.check("sword points up and inward, toward the slime",
								tip.x > 0.1 and tip.y > 0.1, "tip=%s" % tip)

	# --- lantern: 3D model bottom-right, bag outside it ---------------------------------------
	var lantern := combat.get_node_or_null("Lantern") as Control
	t.truthy("lantern exists", lantern)
	if lantern != null:
		var rect := lantern.get_global_rect()
		t.check("lantern sits bottom-right, inside the bag",
			rect.position.x > size.x * 0.5 and rect.end.x < size.x * 0.9
				and rect.end.y > size.y * 0.9,
			"rect=%s" % rect)
		t.check("lantern is tucked into the bottom edge", rect.end.y >= size.y - 1.0,
			"rect=%s size=%s" % [rect, size])
		t.truthy("lantern keeps its glow", lantern.get_node_or_null("Glow"))
		t.check("lantern is a 3D viewport", lantern is SubViewportContainer)
		var lantern_material := lantern.material as ShaderMaterial
		t.truthy("lantern has a pixelate material", lantern_material)
		if lantern_material != null:
			t.truthy("lantern pixelate material has a shader", lantern_material.shader)
			t.near("lantern pixelate block is 3 px",
				lantern_material.get_shader_parameter("block_size"), 3.0, 0.01)
		var highlight := lantern.get_node_or_null("%LanternHighlight") as TextureRect
		t.truthy("lantern has a highlight halo", highlight)
		if highlight != null:
			t.check("lantern highlight starts transparent", is_zero_approx(highlight.modulate.a),
				"modulate=%s" % highlight.modulate)
			t.check("lantern highlight draws behind the model", highlight.show_behind_parent)
		var lantern_view := lantern.get_node_or_null("SubViewport") as SubViewport
		t.truthy("lantern viewport exists", lantern_view)
		if lantern_view != null:
			t.check("lantern viewport is transparent", lantern_view.transparent_bg)
			t.check("lantern viewport owns its world", lantern_view.own_world_3d)
			t.truthy("lantern viewport has a camera",
				lantern_view.get_node_or_null("Camera3D") is Camera3D)
			t.truthy("lantern viewport has a light",
				lantern_view.get_node_or_null("GlowLight") is OmniLight3D)
			var lantern_model := lantern_view.get_node_or_null("LanternModel") as Node3D
			t.truthy("lantern model is instanced", lantern_model)
			if lantern_model != null:
				t.truthy("lantern model has a mesh",
					not lantern_model.find_children("*", "MeshInstance3D", true, false).is_empty())
				t.near("lantern rolls 50 degrees on its base", lantern_model.rotation.y, -0.872665, 0.001)
				t.check("lantern pivots at its base",
					absf(lantern_model.position.x) < 0.01
						and absf(lantern_model.position.y) < 0.05
						and absf(lantern_model.position.z) < 0.01,
					"position=%s" % lantern_model.position)
		t.equal("lantern starts clickable", lantern.mouse_filter, Control.MOUSE_FILTER_STOP)
		t.check("lantern starts undimmed", is_equal_approx(lantern.modulate.a, 1.0),
			"modulate=%s" % lantern.modulate)

	var bag := combat.get_node_or_null("Bag") as Control
	t.truthy("bag exists", bag)
	if bag != null and lantern != null:
		var rect := bag.get_global_rect()
		t.check("bag sits bottom-right, outside the lantern",
			rect.position.x > size.x * 0.8 and rect.end.x > size.x * 0.95
				and rect.end.y > size.y * 0.9,
			"rect=%s" % rect)
		t.check("bag does not overlap the lantern",
			lantern.get_global_rect().end.x <= rect.position.x + 1.0,
			"bag=%s lantern=%s" % [rect, lantern.get_global_rect()])
		t.check("bag stays close to the lantern",
			rect.position.x - lantern.get_global_rect().end.x <= 60.0,
			"gap=%.1f" % (rect.position.x - lantern.get_global_rect().end.x))

	# --- drop zones ---------------------------------------------------------------------------
	for zone_name in ["DropZone", "SwordDropZone"]:
		var zone := combat.get_node_or_null("%" + zone_name) as Control
		t.truthy("%s exists" % zone_name, zone)
		if zone == null:
			continue
		t.falsy("%s starts hidden" % zone_name, zone.visible)
		t.check("%s starts transparent" % zone_name, is_zero_approx(zone.modulate.a),
			"modulate=%s" % zone.modulate)
		t.equal("%s ignores mouse input" % zone_name, zone.mouse_filter,
			Control.MOUSE_FILTER_IGNORE)
		var zone_rect := zone.get_global_rect()
		t.near("%s is a 360 px circle" % zone_name, zone_rect.size.x, 360.0, 0.5)
		t.near("%s is a 360 px circle (height)" % zone_name, zone_rect.size.y, 360.0, 0.5)
		t.check("%s sits above the hotbar" % zone_name,
			zone_rect.position.y < size.y * 0.5, "rect=%s" % zone_rect)

	var sword_zone := combat.get_node_or_null("%SwordDropZone") as Control
	var lantern_zone := combat.get_node_or_null("%DropZone") as Control
	if sword_zone != null and lantern_zone != null:
		t.check("the sword zone sits at or left of centre",
			sword_zone.get_global_rect().get_center().x <= size.x * 0.5 + 0.5)
		t.check("the lantern zone is right of centre",
			lantern_zone.get_global_rect().get_center().x > size.x * 0.5)
		t.check("the drop zones straddle the centre",
			sword_zone.get_global_rect().get_center().x
				< lantern_zone.get_global_rect().get_center().x)

	# --- energy counter -----------------------------------------------------------------------
	var energy := combat.get_node_or_null("Energy") as Control
	t.truthy("energy counter exists", energy)
	if energy != null:
		var rect := energy.get_global_rect()
		t.check("energy counter sits top-right",
			rect.position.x > size.x * 0.8 and rect.end.y < size.y * 0.2, "rect=%s" % rect)
		var flame := energy.get_node_or_null("Flame") as TextureRect
		t.truthy("energy flame icon exists", flame)
		if flame != null:
			t.truthy("energy flame has a texture", flame.texture)
		var count := combat.get_node_or_null("%EnergyCount") as Label
		t.truthy("energy count label exists", count)
		if count != null:
			t.equal("energy count shows the starting energy", count.text,
				str(CombatScreen.START_ENERGY))

	var phase_label := combat.get_node_or_null("%PhaseLabel") as Label
	t.truthy("phase label exists", phase_label)
	if phase_label != null:
		t.equal("phase label starts on the player turn", phase_label.text, "YOUR TURN")

	var bag_panel := combat.get_node_or_null("%BagPanel") as Control
	t.truthy("bag panel exists", bag_panel)
	if bag_panel != null:
		t.falsy("bag panel starts hidden", bag_panel.visible)

	t.falsy("placeholder slime timer is gone", combat.get_node_or_null("SlimeTurnTimer"))
	t.check("hand cursor is installed", HandCursor.is_installed())

	# --- darkness -----------------------------------------------------------------------------
	var vignette := combat.get_node_or_null("Vignette") as Control
	t.truthy("vignette exists", vignette)
	if vignette != null:
		var rect := vignette.get_global_rect()
		t.check("vignette covers the screen",
			rect.position.is_equal_approx(Vector2.ZERO) and rect.size.is_equal_approx(size),
			"rect=%s size=%s" % [rect, size])
		t.check("vignette is a gradient", (vignette as TextureRect).texture is GradientTexture2D)
		if slime != null:
			t.check("vignette draws over the slime", vignette.get_index() > slime.get_index())
		if sword != null:
			t.check("HUD draws over the vignette", sword.get_index() > vignette.get_index())

	# --- drifting shadow motes ----------------------------------------------------------------
	var motes := combat.get_node_or_null("ShadowMotes") as Control
	t.truthy("shadow motes exist", motes)
	if motes != null:
		var rect := motes.get_global_rect()
		t.check("shadow motes cover the screen",
			rect.position.is_equal_approx(Vector2.ZERO) and rect.size.is_equal_approx(size),
			"rect=%s size=%s" % [rect, size])
		t.truthy("shadow motes carry their own script", motes.get_script() != null)
		t.equal("shadow motes ignore mouse input", motes.mouse_filter,
			Control.MOUSE_FILTER_IGNORE)
		if vignette != null:
			t.check("shadow motes draw over the vignette",
				motes.get_index() > vignette.get_index())

	# --- claw overlay -------------------------------------------------------------------------
	var claw := combat.get_node_or_null("%ClawMarks") as AnimatedSprite2D
	t.truthy("claw overlay exists", claw)
	if claw != null:
		t.falsy("claw overlay starts hidden", claw.visible)
		var claw_frames := claw.sprite_frames
		t.truthy("claw has sprite frames", claw_frames)
		if claw_frames != null:
			t.check("claw has a claw animation", claw_frames.has_animation("claw"))
			t.equal("claw has 6 frames", claw_frames.get_frame_count("claw"), 6)
			t.falsy("claw does not loop", claw_frames.get_animation_loop("claw"))
			t.near("claw runs at 12 fps", claw_frames.get_animation_speed("claw"), 12.0, 0.01)
			var claw_texture := claw_frames.get_frame_texture("claw", 0)
			t.truthy("claw frame loads", claw_texture)
			if claw_texture != null:
				var frame_size := claw_texture.get_size()
				t.check("claw covers the screen",
					claw.scale.x * frame_size.x >= size.x - 1.0
						and claw.scale.y * frame_size.y >= size.y - 1.0,
					"scale=%s frame=%s size=%s" % [claw.scale, frame_size, size])
		t.check("claw is centred", claw.position.is_equal_approx(size * 0.5),
			"position=%s size=%s" % [claw.position, size])
		var claw_material := claw.material as ShaderMaterial
		t.truthy("claw has a tint material", claw_material)
		if claw_material != null:
			t.truthy("claw material has a shader", claw_material.shader)
			t.check("claw tint is a colour",
				claw_material.get_shader_parameter("tint") is Color)
		if vignette != null and sword != null:
			t.check("claw draws over the vignette", claw.get_index() > vignette.get_index())
			t.check("HUD draws over the claw", sword.get_index() > claw.get_index())

	# --- end overlay --------------------------------------------------------------------------
	var end_overlay := combat.get_node_or_null("%EndOverlay") as Control
	t.truthy("end overlay exists", end_overlay)
	if end_overlay != null:
		t.falsy("end overlay starts hidden", end_overlay.visible)
		t.equal("end overlay blocks input", end_overlay.mouse_filter, Control.MOUSE_FILTER_STOP)
		var last_control_index := -1
		for child in combat.get_children():
			if child is Control:
				last_control_index = child.get_index()
		t.equal("end overlay draws last among controls", end_overlay.get_index(),
			last_control_index)
		t.equal("end title defaults to defeat", (combat.get_node("%EndTitle") as Label).text,
			"DEFEAT")
		t.equal("end hint defaults to the energy message",
			(combat.get_node("%EndHint") as Label).text, "Your energy ran out.")
		var end_panel := end_overlay.get_node_or_null("EndPanel") as Control
		t.truthy("end panel exists", end_panel)
		if end_panel != null:
			t.check("end panel is centred",
				end_panel.position.is_equal_approx((end_overlay.size - end_panel.size) * 0.5),
				"position=%s size=%s" % [end_panel.position, end_panel.size])
		var return_button := combat.get_node_or_null("%ReturnButton") as Button
		t.truthy("return button exists", return_button)
		if return_button != null:
			t.equal("return button label", return_button.text, "RETURN TO MENU")
			t.equal("return button has one handler",
				return_button.get_signal_connection_list("pressed").size(), 1)

	for hud_name in ["Sword", "Bag", "Lantern"]:
		var hud := combat.get_node_or_null(hud_name) as Control
		if hud != null:
			t.equal("'%s' accepts mouse input" % hud_name, hud.mouse_filter,
				Control.MOUSE_FILTER_STOP)
	for hud_name in ["Energy", "PhaseLabel"]:
		var hud := combat.get_node_or_null(hud_name) as Control
		if hud != null:
			t.equal("'%s' ignores mouse input" % hud_name, hud.mouse_filter,
				Control.MOUSE_FILTER_IGNORE)

	t.discard(combat)
