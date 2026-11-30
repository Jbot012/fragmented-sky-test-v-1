extends "res://tests/harness.gd"
## Hand cursor helper: texture size, hotspots and the grabbing toggle.

const CURSOR_SIZE := 96


func run(t) -> void:
	HandCursor.restore()
	HandCursor.install()
	t.check("hand cursor installs", HandCursor.is_installed())
	t.falsy("hand cursor starts open", HandCursor.is_grabbing())

	for grabbing in [false, true]:
		var label := "grabbing" if grabbing else "open"
		var texture := HandCursor.texture(grabbing)
		t.truthy("%s cursor texture loads" % label, texture)
		if texture != null:
			t.equal("%s cursor is 96 px wide" % label, texture.get_width(), CURSOR_SIZE)
			t.equal("%s cursor is 96 px tall" % label, texture.get_height(), CURSOR_SIZE)
		var spot := HandCursor.hotspot(grabbing)
		t.check("%s cursor hotspot is inside the image" % label,
			spot.x >= 0.0 and spot.y >= 0.0 and spot.x < CURSOR_SIZE and spot.y < CURSOR_SIZE,
			"hotspot=%s" % spot)

	HandCursor.set_grabbing(true)
	t.check("hand cursor can grab", HandCursor.is_grabbing())
	HandCursor.set_grabbing(false)
	t.falsy("hand cursor can release", HandCursor.is_grabbing())

	HandCursor.restore()
	t.falsy("restore clears the installed state", HandCursor.is_installed())
