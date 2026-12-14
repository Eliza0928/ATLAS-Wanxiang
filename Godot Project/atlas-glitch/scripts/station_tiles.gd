extends RefCounted
## Install on top of the original visual hierarchy. Never touch the cabin's
## physics bodies, station chart, interactable props or magnetic surfaces.
const FLOOR := "res://models/orbit_floor_v001.glb"
const WALL := "res://models/orbit_wall_v001.glb"
const PAINT := preload("res://shaders/station_tiles.gdshader")
const PREFIX := "AR_OrbitInterior_"

static func _model(file:String) -> Mesh:
	var scene:=load(file) as PackedScene
	if scene==null:return null
	var holder:=scene.instantiate()
	var model:=holder.find_child("*",true,false) as MeshInstance3D
	var children:=holder.find_children("*","MeshInstance3D",true,false)
	if holder is MeshInstance3D: model=holder
	elif children.size()==1:model=children[0]
	var mesh:Mesh = model.mesh if model else null
	holder.free()
	return mesh

static func _paint(mesh:Mesh, kind:int)->ShaderMaterial:
	if not mesh or mesh.get_surface_count()!=1: return null
	var src:=mesh.surface_get_material(0) as StandardMaterial3D
	if not src or not src.albedo_texture or not src.roughness_texture:return null
	var paint:=ShaderMaterial.new()
	paint.shader=PAINT
	paint.set_shader_parameter("pigment",src.albedo_texture)
	paint.set_shader_parameter("finish_map",src.roughness_texture)
	paint.set_shader_parameter("kind",kind)
	return paint

static func install(game)->Node3D:
	var shell:=game.rooms[1].get_node("OrbitShell/Visuals") as Node3D
	var previous:=shell.get_node_or_null("StationFinish") as Node3D
	if previous:return previous
	var floor_mesh:=_model(FLOOR)
	var wall_mesh:=_model(WALL)
	var paints:=[_paint(floor_mesh,0),_paint(wall_mesh,1),_paint(wall_mesh,2)]
	if paints.has(null):return null
	var panels: Array[MeshInstance3D]=[]
	for k in ["FloorDeck","RightPanel0","RightPanel1","RightPanel2","RightPanel3","RightPanel4","LeftLower0","LeftLower1","LeftLower2","LeftLower3","LeftLower4"]:
		var panel:=shell.find_child(PREFIX+k,true,false) as MeshInstance3D
		if not panel or not panel.mesh or panel.mesh.get_surface_count()!=1:return null
		var paint:=panel.get_active_material(0)
		if not paint or paint.resource_name!="MoonGray":return null
		panels.append(panel)
	var deck:=panels[0].global_transform*panels[0].get_aabb()
	if absf(deck.size.x-9.0)>.02 or absf(deck.size.z-9.0)>.02:return null
	var layer:=Node3D.new()
	layer.name="StationFinish"
	shell.add_child(layer)
	layer.global_transform=Transform3D.IDENTITY
	for kind in 3:
		var mesh:Mesh=floor_mesh if kind==0 else wall_mesh
		var plate:=mesh.get_aabb()
		var stamp:=MultiMesh.new()
		stamp.transform_format=MultiMesh.TRANSFORM_3D
		stamp.mesh=mesh
		stamp.instance_count=64 if kind==0 else 5
		var transforms:Array[Transform3D]=[]
		for j in stamp.instance_count:
			var pose:=Basis.IDENTITY
			var point:=Vector3.ZERO
			if kind==0:
				# The top of each tile sits 6 mm below the original inlay.
				var grid:=Vector3(float(j%8)+.5,0.0,float(j>>3)+.5)
				var cell:=Vector3(deck.size.x*.125,0.0,deck.size.z*.125)
				pose=Basis.from_scale(Vector3((cell.x-.0015)/plate.size.x,1.0,(cell.z-.0015)/plate.size.z))
				point=deck.position+cell*grid
				point.y=deck.end.y-.006-plate.size.y*.5
			else:
				var original:=panels[1+j+5*(kind-1)]
				var rect:=original.global_transform*original.get_aabb()
				var scale:=Vector3(rect.size.z/plate.size.x,rect.size.y/plate.size.y,rect.size.x/plate.size.z)
				pose=Basis(Vector3.UP,-PI/2 if kind==1 else PI/2)*Basis.from_scale(scale)
				point=rect.get_center()
			var mount:=Transform3D(pose,point-pose*plate.get_center())
			stamp.set_instance_transform(j,mount)
			# The headless dummy renderer returns identity transforms.
			if DisplayServer.get_name()=="headless":transforms.append(mount)
		if not transforms.is_empty(): stamp.set_meta("mounts",transforms)
		var batch:=MultiMeshInstance3D.new()
		batch.name=["Deck","Starboard","Port"][kind]
		batch.multimesh=stamp
		batch.material_override=paints[kind]
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layer.add_child(batch)
	for original in panels:original.hide()
	return layer
