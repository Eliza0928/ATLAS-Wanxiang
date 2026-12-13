extends Node3D
## Clear pressure glazing must not show analytic light discs over the vista.

func _ready() -> void:
	for pane: MeshInstance3D in find_children("*PressureGlass*", "MeshInstance3D", true, false):
		for surface in pane.mesh.get_surface_count():
			var original := pane.get_active_material(surface) as StandardMaterial3D
			if original == null: continue
			var glass := original.duplicate() as StandardMaterial3D
			glass.albedo_color = Color(.04,.09,.16,.045)
			glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			pane.set_surface_override_material(surface, glass)
