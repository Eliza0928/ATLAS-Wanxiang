extends RefCounted
## Local, UV-independent finishes for the three large furniture meshes.
const FINISH = preload("res://shaders/abyss_furnish_v003.gdshader")
const DUVET := 0
const CLOTH := 1
const SHELL := 2
const DRAWER := 3
const BRASS := 4
const DESK := 5

# Material names belong to the original GLB. Leave the lamp, screen, glass,
# small accessories and existing illuminated strips on their own materials.
const FINISHES := {
	"AbyssShellBed": {
		"AbyssShell_Lagoon": DUVET, "AbyssShell_SeaGlass": CLOTH,
		"AbyssShell_Cotton": CLOTH, "AbyssShell_Mist": CLOTH,
		"AbyssShell_BlushNacre": SHELL, "AbyssShell_Nacre": SHELL,
		"AbyssShell_Champagne": BRASS
	},
	"AbyssPearlCabinet": {
		"AbyssShell_Nacre": DRAWER, "AbyssShell_Seafoam": DRAWER,
		"AbyssShell_Champagne": BRASS, "AbyssShell_Verdigris": SHELL
	},
	"AbyssDesk": {
		"AbyssLab_Brushed_brass": BRASS, "AbyssLab_Porcelain": DESK,
		"AbyssLab_Woven_turquoise": CLOTH
	}
}

static func apply(layout: Node3D) -> void:
	for node_name in FINISHES:
		var item := layout.find_child(String(node_name), true, false) as MeshInstance3D
		if item == null or item.mesh == null:
			continue
		var selections: Dictionary = FINISHES[node_name]
		for index in item.mesh.get_surface_count():
			var base := item.get_active_material(index) as BaseMaterial3D
			if base == null or base.emission_enabled or base.albedo_texture != null:
				continue
			var label := base.resource_name
			if not selections.has(label):
				continue
			var material := ShaderMaterial.new()
			material.shader = FINISH
			material.resource_name = label + " V003"
			material.set_shader_parameter("finish", int(selections[label]))
			material.set_shader_parameter("base_color", base.albedo_color)
			material.set_shader_parameter("base_roughness", base.roughness)
			material.set_shader_parameter("base_metallic", base.metallic)
			item.set_surface_override_material(index, material)

