extends "res://tests/harness.gd"
## Unit-level contract for src/scripts/scroll_container.gd and its wiring in map_screen.tscn.
##
## Complements test_map_pan.gd, which drives real input events. Here we only check the
## snap-to-bottom rule and the scene configuration that makes panning vertical-only.

const SCRIPT_PATH := "res://src/scripts/scroll_container.gd"
const MAP_SCENE := "res://src/scenes/map_screen.tscn"


func run(t) -> void:
	TestMode.set_mode(TestMode.Mode.MAP)
	var script: GDScript = load(SCRIPT_PATH)
	t.truthy("scroll_container.gd loads", script)

	# --- tall content snaps to the bottom ----------------------------------------------------
	var tall := await _scroll_with(t, Vector2(838, 4000))
	if tall != null:
		var bar := tall.get_v_scroll_bar()
		var range := bar.max_value - bar.page
		t.check("tall content overflows", range > 1.0, "range=%.1f" % range)
		t.near("tall content opens scrolled to the bottom", float(tall.scroll_vertical), range, 2.0)

		# Calling the snap again must not move past the valid range.
		tall.call("_snap_to_bottom")
		t.near("re-snapping is idempotent", float(tall.scroll_vertical), minf(range, range), 2.0)
		t.discard(tall)

	# --- content shorter than the viewport clamps at zero ------------------------------------
	var short := await _scroll_with(t, Vector2(200, 100))
	if short != null:
		var short_range := short.get_v_scroll_bar().max_value - short.get_v_scroll_bar().page
		t.check("short content does not overflow", short_range <= 1.0, "range=%.1f" % short_range)
		t.equal("short content stays at the top", short.scroll_vertical, 0)
		t.discard(short)

	# --- map_screen.tscn configuration ------------------------------------------------------
	var packed: PackedScene = load(MAP_SCENE)
	t.truthy("map_screen.tscn loads", packed)
	if packed == null:
		return

	var map: Control = packed.instantiate()
	t.tree.root.add_child(map)
	await t.frames(3)

	var sc := map.find_child("ScrollContainer", true, false) as ScrollContainer
	t.truthy("map screen has a ScrollContainer", sc)
	if sc != null:
		t.check("ScrollContainer runs scroll_container.gd",
			sc.get_script() != null and sc.get_script().resource_path == SCRIPT_PATH,
			"script=%s" % [sc.get_script()])
		t.equal("horizontal scrolling is disabled",
			sc.horizontal_scroll_mode, ScrollContainer.SCROLL_MODE_DISABLED)

		var bars_range := sc.get_v_scroll_bar().max_value - sc.get_v_scroll_bar().page
		t.near("map screen opens at the bottom", float(sc.scroll_vertical), bars_range, 2.0)

	t.discard(map)


## Build a throwaway ScrollContainer running the real script, with content of `content_size`.
func _scroll_with(t, content_size: Vector2) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.set_script(load(SCRIPT_PATH))
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.tree.root.add_child(sc)

	var content := Control.new()
	content.custom_minimum_size = content_size
	sc.add_child(content)

	await t.frames(3)
	return sc
