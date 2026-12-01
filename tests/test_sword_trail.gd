extends "res://tests/harness.gd"
## Sword trail: the fading ribbon drawn behind a swing.
##
## The trail is a plain MeshInstance3D so it can be checked without the combat scene:
## start it, feed it blade positions, read the ribbon back, then let it expire.

const TRAIL_SCRIPT := "res://src/scripts/sword_trail.gd"


func run(t) -> void:
	var script: GDScript = load(TRAIL_SCRIPT)
	t.truthy("sword trail script loads", script)
	if script == null:
		return

	var trail: MeshInstance3D = script.new()
	t.check("trail is a mesh instance", trail is MeshInstance3D)
	t.tree.root.add_child(trail)

	t.falsy("trail starts inactive", trail.is_active())
	t.falsy("trail starts hidden", trail.visible)
	t.truthy("trail has no mesh at rest", trail.mesh == null)

	var material := trail.material_override as StandardMaterial3D
	t.truthy("trail has a material", material)
	if material != null:
		t.equal("trail is unshaded", material.shading_mode,
			BaseMaterial3D.SHADING_MODE_UNSHADED)
		t.equal("trail fades through alpha", material.transparency,
			BaseMaterial3D.TRANSPARENCY_ALPHA)
		t.check("trail reads vertex colours", material.vertex_color_use_as_albedo)
		t.check("trail keeps both faces", material.cull_mode == BaseMaterial3D.CULL_DISABLED)
	t.equal("trail casts no shadow", trail.cast_shadow,
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	trail.start()
	t.check("start activates the trail", trail.is_active())
	trail.sample(Vector3.ZERO, Vector3(0, 0.5, 0))
	t.truthy("one sample draws nothing", trail.mesh == null)
	t.falsy("one sample stays hidden", trail.visible)

	trail.sample(Vector3(0.2, 0, 0), Vector3(0.2, 0.5, 0))
	t.truthy("two samples build a ribbon", trail.mesh != null)
	t.check("the ribbon becomes visible", trail.visible)
	if trail.mesh != null:
		t.equal("ribbon has one surface", trail.mesh.get_surface_count(), 1)
		t.equal("ribbon has five vertices per pose", trail.mesh.surface_get_array_len(0), 10)
		t.equal("ribbon has one swept segment plus core", trail.mesh.surface_get_array_index_len(0), 18)
		var colors: PackedColorArray = trail.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		t.check("ribbon is brightest at the cutting edge",
			colors[3].a >= colors[2].a and colors[2].a > colors[1].a and colors[1].a > colors[0].a)
		t.check("bright core is whiter than the body", colors[3].r > colors[2].r)
		var verts_before: PackedVector3Array = trail.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var span_before := verts_before[0].distance_to(verts_before[2])
		trail._process(SwordTrail.LIFETIME * 0.5)
		var verts_after: PackedVector3Array = trail.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		t.check("older poses taper toward the tip",
			verts_after[0].distance_to(verts_after[2]) < span_before)

	trail.stop()
	t.falsy("stop deactivates the trail", trail.is_active())
	trail.sample(Vector3(1, 0, 0), Vector3(1, 0.5, 0))
	t.equal("inactive samples are ignored", trail.mesh.surface_get_array_len(0), 10)

	trail._process(SwordTrail.LIFETIME + 0.01)
	t.falsy("samples expire after their lifetime", trail.visible)
	t.truthy("an expired trail drops its mesh", trail.mesh == null)

	trail.start()
	trail.sample(Vector3.ZERO, Vector3(0, 0.5, 0))
	trail.sample(Vector3(0.2, 0, 0), Vector3(0.2, 0.5, 0))
	trail.clear()
	t.falsy("clear hides the trail", trail.visible)
	t.truthy("clear drops the mesh", trail.mesh == null)

	t.discard(trail)
