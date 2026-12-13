extends RefCounted
## Local replacements for the decorative reef. The continental shelf, floor,
## marine snow and the indoor growth coral keep their original resources.
const ROSE := preload("res://models/abyss_rose_coral_v001.glb")
# Position, width/height/depth, yaw, colour family. The middle stays open.
const COLONIES := [
	[Vector3(-4.41,.76,-7.32), Vector3(1.43,1.29,1.26), 2.65, 0],
	[Vector3(-3.82,.59,-6.68), Vector3(1.08,1.10,.99), -.62, 1],
	[Vector3(-3.11,.46,-5.91), Vector3(.78,.65,.66), 1.31, 2],
	[Vector3(-2.52,.32,-5.70), Vector3(.95,.78,.91), -.48, 0],
	[Vector3(-2.12,.23,-5.42), Vector3(.47,.37,.41), .80, 1],
	[Vector3(2.17,.29,-5.73), Vector3(.76,.56,.64), -2.13, 1],
	[Vector3(2.76,.39,-5.95), Vector3(.88,.86,.72), .57, 2],
	[Vector3(3.46,.57,-6.58), Vector3(1.39,1.07,1.09), 2.87, 0],
	[Vector3(4.29,.72,-7.22), Vector3(1.17,1.41,1.04), -.24, 1],
	[Vector3(3.02,.36,-5.37), Vector3(.40,.34,.38), -1.10, 0]
]

func setup(room: Node) -> void:
	var layout := room.get_node("Layout") as Node3D
	if layout.has_node("WindowReef"):
		return
	for label in ["AbyssReef", "AbyssTideGarden"]:
		var patch := layout.find_child(label, true, false) as MeshInstance3D
		if patch != null:
			_prune(patch)
	var root := Node3D.new()
	root.name = "WindowReef"
	layout.add_child(root)
	var source := ROSE.instantiate()
	var template := source as MeshInstance3D
	if template == null:
		template = source.find_child("CoralRose", true, false) as MeshInstance3D
	var variants: Array[ArrayMesh] = []
	for kind in 3:
		variants.append(_colony_mesh(template.mesh as ArrayMesh, kind))
	source.free()
	for item in COLONIES:
		var coral := MeshInstance3D.new()
		coral.mesh = variants[item[3]]
		coral.position = item[0]
		coral.rotation.y = item[2]
		coral.scale = item[1]
		coral.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(coral)

func _prune(patch: MeshInstance3D) -> void:
	var original := patch.mesh as ArrayMesh
	var trimmed := ArrayMesh.new()
	for surface in original.get_surface_count():
		var label := original.surface_get_material(surface).resource_name
		if label in ["Reef | red tips", "Reef | cloud coral", "Ocean | sea fan"]:
			continue
		var arrays := original.surface_get_arrays(surface)
		if label in ["Abyss | tide green", "Ocean | shelf"]:
			# The distant fans share one surface with the kelp and boulders.
			# Their planes are rotated 0.18 radians in the layout source.
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var keep := PackedInt32Array()
			for j in range(0, indices.size(), 3):
				var a := indices[j]
				var b := indices[j+1]
				var c := indices[j+2]
				var p := (points[a] + points[b] + points[c]) / 3.0
				var x := absf(p.x)
				if label == "Abyss | tide green":
					if x < 1.5:
						continue
				elif p.y > .61 and x > 3.56:
					var plane := p.z + (x - 4.86) * .18197
					if absf(plane + 8.42) < .047 or absf(plane + 10.3834) < .055:
						continue
				keep.append(a)
				keep.append(b)
				keep.append(c)
			if keep.is_empty():
				continue
			arrays[Mesh.ARRAY_INDEX] = keep
		trimmed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		trimmed.surface_set_material(trimmed.get_surface_count()-1, patch.get_active_material(surface))
	# Overrides are addressed by surface index, which changes after filtering.
	for surface in original.get_surface_count():
		patch.set_surface_override_material(surface, null)
	patch.mesh = trimmed

func _colony_mesh(source: ArrayMesh, kind: int) -> ArrayMesh:
	var out := ArrayMesh.new()
	for i in source.get_surface_count():
		# Skip the isolated apricot beads. Retain the cups and basalt base.
		if i == 3:
			continue
		var arrays := source.surface_get_arrays(i)
		if i == 0:
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			for k in colors.size():
				var c := colors[k]
				match kind:
					0: colors[k] = Color(.47*c.g, .48*c.r+.36*c.g, .67*c.r+.28*c.b)
					1: colors[k] = Color(.72*c.r, .68*c.g+.12*c.r, .64*c.r+.26*c.b)
					2: colors[k] = Color(.96*c.r, .92*c.g+.10*c.r, .62*c.b+.09*c.r)
			arrays[Mesh.ARRAY_COLOR] = colors
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.roughness = .79
		paint.emission_enabled = true
		paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		paint.emission = Color.WHITE
		paint.emission_energy_multiplier = [.27, .32, .44][kind] if i == 0 else .11
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count()-1, paint)
	return out

