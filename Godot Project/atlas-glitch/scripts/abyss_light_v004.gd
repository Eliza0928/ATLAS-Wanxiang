extends "res://scripts/abyss_light_v003.gd"
## Swap the colony before the original feeding logic collects its material references.
const POLYPS := preload("res://shaders/abyss_rose_coral_v001.gdshader")
var sheen: ShaderMaterial
const ROSE_CORAL := preload("res://models/abyss_rose_coral_v001.glb")

func _ready() -> void:
	var source := ROSE_CORAL.instantiate()
	var template := source.find_child("CoralRose",true,false) as MeshInstance3D
	if source is MeshInstance3D:
		template = source as MeshInstance3D
	if template != null and template.mesh != null:
		var plant := coral as MeshInstance3D
		plant.mesh = template.mesh
		plant.position.y -= .005
		_clear_centre()
	else:
		push_error("Missing rose coral mesh")
	source.free()
	super._ready()
	# Preserve the existing colour gradient while the whole colony responds to F.
	for i in coral_materials.size():
		var mat := coral_materials[i]
		mat.vertex_color_use_as_albedo = true
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		mat.emission = Color(1.0,.88,.88)
		mat.emission_energy_multiplier = [.49,.31,.39,.47,.03][i]
		coral_base[i] = mat.emission_energy_multiplier
		mat.rim_enabled = true
		mat.rim = .19
		mat.rim_tint = .63
	sheen = ShaderMaterial.new()
	sheen.shader = POLYPS
	(coral as MeshInstance3D).material_overlay = sheen
	$CoralLight.position = coral.position + Vector3(.15,.58,.63)
	$CoralLight.light_color = Color("#e78771")
	$CoralLight.omni_attenuation = .36
	$CoralLight.light_specular = .13
	$CoralLight.light_volumetric_fog_energy = .19
	$CoralLight.omni_range = 1.68

func animate_room(delta: float) -> void:
	super.animate_room(delta)
	if sheen != null:
		sheen.set_shader_parameter("bloom",smoothstep(0.0,1.0,response))
		sheen.set_shader_parameter("seconds",clock)

func _clear_centre() -> void:
	# Discard only the old lettuce leaves intersecting the new colony.
	var bowl := $Layout.find_child("AbyssNursery",true,false) as MeshInstance3D
	var base := bowl.mesh as ArrayMesh
	var pot := ArrayMesh.new()
	for i in base.get_surface_count():
		var mat := base.surface_get_material(i)
		if mat and mat.resource_name == "Ocean | kelp":
			continue
		pot.add_surface_from_arrays(base.surface_get_primitive_type(i),base.surface_get_arrays(i))
		pot.surface_set_material(pot.get_surface_count()-1,mat)
	bowl.mesh = pot

