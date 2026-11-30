extends "res://tests/harness.gd"
## Acceptance test for vertical panning on the map screen: real input events against the
## real scene, headless. Behaviour-level companion to test_scroll_container.gd.
##
## Run just this suite:
##     ./scripts/test.sh --filter=map_pan

const MAP_SCENE := "res://src/scenes/map_screen.tscn"
const DRAG_DELTA := 200.0

var _sc: ScrollContainer


func run(t) -> void:
	TestMode.set_mode(TestMode.Mode.MAP)
	var packed: PackedScene = load(MAP_SCENE)
	if not t.truthy("scene loads", packed):
		return

	var map: Control = packed.instantiate()
	t.tree.root.add_child(map)
	_sc = map.find_child("ScrollContainer", true, false) as ScrollContainer
	if not t.truthy("ScrollContainer present", _sc):
		t.discard(map)
		return

	# Let containers sort out their layout before measuring.
	await t.frames(3)

	var viewport_size: Vector2 = t.tree.root.get_visible_rect().size
	var sc_rect: Rect2 = _sc.get_global_rect()
	var bar: VScrollBar = _sc.get_v_scroll_bar()

	t.check("container fills the viewport",
		absf(sc_rect.size.x - viewport_size.x) < 2.0 and absf(sc_rect.size.y - viewport_size.y) < 2.0,
		"container=%s viewport=%s" % [sc_rect.size, viewport_size])

	var scroll_range: float = bar.max_value - bar.page
	t.check("content overflows vertically (scroll range > 0)", scroll_range > 1.0,
		"range=%.1f (max=%.1f page=%.1f)" % [scroll_range, bar.max_value, bar.page])

	if scroll_range <= 1.0:
		# Everything below depends on there being somewhere to scroll to.
		t.skip("opens at the bottom of the map", "no scroll range to test")
		t.skip("drag upward pans the map", "no scroll range to test")
		t.skip("horizontal scroll stays locked at zero", "no scroll range to test")
		t.skip("overdrag clamps at the maximum", "no scroll range to test")
	else:
		var start_scroll: int = _sc.scroll_vertical
		t.check("opens at the bottom of the map", absf(float(start_scroll) - scroll_range) < 2.0,
			"scroll_vertical=%d expected=%.1f" % [start_scroll, scroll_range])

		# Drag upward by DRAG_DELTA and expect the content to follow.
		var press_pos: Vector2 = _visible_point(t, sc_rect, 0.5)
		var expected: float = minf(float(start_scroll) + DRAG_DELTA, scroll_range)
		_drag(t, press_pos, press_pos - Vector2(0.0, DRAG_DELTA))
		await t.frames(1)

		t.check("drag upward pans the map", absf(float(_sc.scroll_vertical) - expected) < 2.0,
			"scroll_vertical=%d expected=%.1f" % [_sc.scroll_vertical, expected])

		# Horizontal movement must be ignored entirely.
		t.check("horizontal scroll stays locked at zero", _sc.scroll_horizontal == 0,
			"scroll_horizontal=%d" % _sc.scroll_horizontal)

		# Overdrag must clamp at the range instead of overshooting.
		_drag(t, _visible_point(t, sc_rect, 0.2),
			_visible_point(t, sc_rect, 0.2) - Vector2(0.0, 4000.0))
		await t.frames(1)
		t.check("overdrag clamps at the maximum", _sc.scroll_vertical <= int(scroll_range) + 1,
			"scroll_vertical=%d range=%.1f" % [_sc.scroll_vertical, scroll_range])

		# Wheel scrolling relies on ScrollContainer's built-in handling, not our script.
		var wheel_at: Vector2 = _visible_point(t, sc_rect, 0.5)
		_motion(t, wheel_at)
		var before_wheel: int = _sc.scroll_vertical
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel.pressed = true
		wheel.position = wheel_at
		wheel.global_position = wheel_at
		t.tree.root.push_input(wheel, true)
		await t.frames(1)
		t.check("mouse wheel scrolls the map", _sc.scroll_vertical < before_wheel,
			"scroll_vertical=%d -> %d" % [before_wheel, _sc.scroll_vertical])

	# A release outside the window must not leave the map stuck to the cursor.
	_press(t, _visible_point(t, sc_rect, 0.5))
	_sc.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	await t.frames(1)
	var before: int = _sc.scroll_vertical
	_motion(t, _visible_point(t, sc_rect, 0.5) + Vector2(0.0, 250.0))
	await t.frames(1)
	t.check("focus loss cancels an active drag", _sc.scroll_vertical == before,
		"scroll moved %d -> %d while unfocused" % [before, _sc.scroll_vertical])

	t.discard(map)


## A point inside `rect` that is also on screen, expressed as a fraction of it.
func _visible_point(t, rect: Rect2, fraction_y: float) -> Vector2:
	var screen: Rect2 = t.tree.root.get_visible_rect()
	var usable := rect.intersection(screen)
	if usable.size.y <= 0.0:
		usable = screen
	return Vector2(usable.get_center().x, usable.position.y + usable.size.y * fraction_y)


func _press(t, pos: Vector2) -> void:
	_motion(t, pos)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = pos
	ev.global_position = pos
	t.tree.root.push_input(ev, true)


func _motion(t, pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	t.tree.root.push_input(ev, true)


func _drag(t, from: Vector2, to: Vector2) -> void:
	_press(t, from)
	_motion(t, to)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = to
	release.global_position = to
	t.tree.root.push_input(release, true)
