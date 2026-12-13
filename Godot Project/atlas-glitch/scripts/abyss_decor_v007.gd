extends "res://scripts/abyss_ocean_v006.gd"
## Independent V2Fun preview. The original GLB, saves, and v006 scene stay intact.
const Furniture = preload("res://scripts/abyss_decor_base_v007.gd")
const PEARL_MODEL := "res://models/abyss_shell_lamp_v001.glb"
const CORAL_MODEL := "res://models/abyss_nautilus_v001.glb"
const Finish = preload("res://shaders/abyss_decor_v007.gdshader")
var finishes: Dictionary = {}
var contact_texture: GradientTexture2D
var decor := Node3D.new()
var changes: Array[Dictionary] = []
var upgraded := false

func _ready() -> void:
	if save_path == "user://abyss_growth_v005.json":
		save_path = "user://abyss_decor_v007.json"
	super._ready()
	decor.name = "OceanKeepsakes"
	add_child(decor)
	decor.hide()
	var lamp_scene := load(PEARL_MODEL) as PackedScene if ResourceLoader.exists(PEARL_MODEL) else null
	var pot_scene := load(CORAL_MODEL) as PackedScene if ResourceLoader.exists(CORAL_MODEL) else null
	if not lamp_scene and not pot_scene:
		readout.toast("摆件模型尚未导入，当前显示原版",3.2)
		return
	changes = Furniture.prepare($Layout,lamp_scene != null,pot_scene != null)
	if changes.is_empty():
		push_warning("The original props could not be identified. Keeping the room intact.")
		return
	if lamp_scene:
		_place(lamp_scene,"ShellLamp",Vector3(4.225,2.783,-1.72),Vector3(.34,.39,.42),-76.)
	if pot_scene:
		_place(pot_scene,"ShelfNautilus",Vector3(4.216,2.783,-.61),Vector3(.32,.37,.33),-81.)
		_place(pot_scene,"TableNautilus",Vector3(-4.082,.6435,-1.907),Vector3(.257,.304,.275),66.)
	set_decor(true)

func _place(model:PackedScene, label:String, seat:Vector3, limits:Vector3, yaw:float) -> void:
	var holder := Node3D.new()
	holder.name = label
	decor.add_child(holder)
	var prop := model.instantiate() as Node3D
	holder.add_child(prop)
	prop.rotate_y(deg_to_rad(yaw))
	var box:=AABB()
	var measured := false
	for part in prop.find_children("*","MeshInstance3D",true,false):
		var inst := part as MeshInstance3D
		var to_holder := holder.global_transform.affine_inverse() * inst.global_transform
		for i in inst.mesh.get_surface_count():
			var src := inst.get_active_material(i) as BaseMaterial3D
			_apply_glaze(inst, i, src, label == "ShellLamp")
			# The diagonal of the rotated box overestimates these curved shapes.
			var points: PackedVector3Array = inst.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for vertex in points:
				var point := to_holder * vertex
				box = box.expand(point) if measured else AABB(point,Vector3.ZERO)
				measured = true
	if not box.has_volume():
		changes.clear()
		push_warning("Invalid prop bounds. Retaining original furniture.")
		return
	var factor := limits / box.size
	holder.scale=Vector3.ONE * minf(factor.x,minf(factor.y,factor.z))
	var bottom:=box.get_center()
	bottom.y=box.position.y
	holder.position=seat-bottom*holder.scale
	holder.set_meta("fitted_bounds", AABB(holder.position+box.position*holder.scale,box.size*holder.scale))
	_add_contact(holder, bottom, .91 if label == "ShellLamp" else .68)
	if label == "ShellLamp":
		var light := OmniLight3D.new()
		light.name = "PearlBounce"
		decor.add_child(light)
		light.position = holder.position + prop.basis * Vector3(-.004,-.278,-.163) * holder.scale
		light.light_color = Color("#ffb679")
		light.omni_range = .56
		light.light_energy = .052
		light.light_specular = .11
		light.omni_attenuation = .65
		light.light_volumetric_fog_energy = 0.

func _add_contact(holder: Node3D, foot: Vector3, radius: float) -> void:
	# A small soft contact shadow, independent of the moving caustics on the desk.
	if not contact_texture:
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0., .48, .72, 1.])
		ramp.colors = PackedColorArray([Color(0.01,0.01,0.06,.76), Color(0.01,0.01,0.06,.55),
			Color(0.01,0.01,0.06,.18), Color(0.01,0.01,0.06,0.)])
		contact_texture = GradientTexture2D.new()
		contact_texture.gradient = ramp
		contact_texture.width = 128
		contact_texture.height = 128
		contact_texture.fill = GradientTexture2D.FILL_RADIAL
		contact_texture.fill_from = Vector2(.5,.5)
		contact_texture.fill_to = Vector2(1.,.5)
	var contact := Sprite3D.new()
	contact.name = "Contact"
	contact.texture = contact_texture
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	contact.pixel_size = 2. * radius / float(contact_texture.width)
	contact.rotation.x = -PI / 2.
	contact.position = foot + Vector3.UP * .006
	holder.add_child(contact)

func _apply_glaze(inst:MeshInstance3D, index:int, src:BaseMaterial3D, lamp:bool) -> void:
	if not src or not src.albedo_texture: return
	if not finishes.has(src):
		var shader_mat := ShaderMaterial.new()
		shader_mat.shader = Finish
		shader_mat.set_shader_parameter("glaze",src.albedo_texture)
		shader_mat.set_shader_parameter("orm",src.roughness_texture)
		shader_mat.set_shader_parameter("shell_lamp",lamp)
		finishes[src] = shader_mat
	inst.set_surface_override_material(index, finishes[src])

func set_decor(enabled: bool) -> void:
	if changes.is_empty(): return
	Furniture.apply(changes,enabled)
	decor.visible = enabled
	upgraded = enabled

func _unhandled_input(event:InputEvent) -> void:
	if initialized and rewards.book.visible: return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_P and not changes.is_empty():
		set_decor(not upgraded)
		readout.toast("珍珠灯与珊瑚盆栽" if upgraded else "原版摆件",1.6)
		get_viewport().set_input_as_handled()
		return
	super._unhandled_input(event)


