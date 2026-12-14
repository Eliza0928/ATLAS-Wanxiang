extends RefCounted
## Surface detail is local to the tested upholstery and bindings. Never edit
## shared imported materials, and never apply textile relief to baked trim.
const CLOTH := preload("res://textures/terlenka_nor_gl_1k.jpg")
const SHEEN := preload("res://textures/terlenka_rough_1k.jpg")
const BIND := preload("res://textures/book_pattern_nor_gl_1k.jpg")
const GRAIN := preload("res://textures/book_pattern_rough_1k.jpg")
const FABRICS := [
	"AbyssLounge_MintVelour","AbyssLounge_DeepBlueVelour","AbyssLab_Woven_turquoise",
	"Seat | inset weave","Graphite upholstery","Caramel cabin upholstery",
	"SP07 / gathered duvet","SP07 / pillow linen","SP07 / quilted cotton",
	"EDEN Refined Sofa Linen","V2FUN piped linen pillow v021","V2FUN petal quilt v021",
	"V021 ivory mattress ticking",
]
const COVERS := ["ObsLeather010","Seat | graphite leather","Slate blue-grey leather","Saddle leather"]


static func install(game) -> void:
	for room in game.rooms:
		var touched := 0
		for part in room.find_children("*","MeshInstance3D",true,false):
			var mesh := part as MeshInstance3D
			if not mesh.mesh or mesh.material_override: continue
			for slot in mesh.mesh.get_surface_count():
				var src := mesh.get_active_material(slot) as BaseMaterial3D
				if not src: continue
				if mesh.name=="Eden writing desk v021" and src.albedo_texture:
					var oak := ShaderMaterial.new()
					oak.shader = preload("res://shaders/atlas_desk_oak.gdshader")
					oak.set_shader_parameter("ground",src.albedo_texture)
					oak.set_shader_parameter("wood",preload("res://textures/oak_veneer_01_diff_1k.jpg"))
					oak.set_shader_parameter("relief",preload("res://textures/oak_veneer_01_nor_gl_1k.jpg"))
					oak.set_shader_parameter("grain",preload("res://textures/oak_veneer_01_rough_1k.jpg"))
					mesh.set_surface_override_material(slot,oak)
					touched+=1
					continue
				var binding := src.resource_name in COVERS
				if not binding and src.resource_name not in FABRICS: continue
				var finish := src.duplicate() as BaseMaterial3D
				if src.albedo_texture:
					# Keep the existing stitched UV artwork in UV1.
					finish.detail_enabled=true
					finish.detail_uv_layer=BaseMaterial3D.DETAIL_UV_2
					finish.uv2_triplanar=true
					finish.uv2_world_triplanar=true
					finish.uv2_scale=Vector3.ONE*1.7
					finish.detail_normal=CLOTH
				else:
					finish.uv1_triplanar=true
					finish.uv1_world_triplanar=true
					finish.uv1_scale=Vector3.ONE*(2.9 if binding else 1.9)
					finish.normal_enabled=true
					finish.normal_texture=BIND if binding else CLOTH
					finish.normal_scale=.55 if binding else .68
					finish.roughness_texture=GRAIN if binding else SHEEN
					finish.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
					finish.roughness=.94
					finish.metallic_specular=.26
				mesh.set_surface_override_material(slot,finish)
				touched+=1
		room.set_meta("surfaces_refined",touched)
