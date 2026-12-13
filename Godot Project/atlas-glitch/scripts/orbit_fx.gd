extends Node3D
## Orbit table hologram. H toggles the display.
var game: Node3D
var enabled := true
var elapsed := 0.0
var chart: Node3D
func _ready():
	game = get_parent()
	name = "OrbitFX"
	_build_chart()
func _build_chart():
	chart = Node3D.new()
	chart.name = "TableFlightHologram"
	add_child(chart)
	var table = game.get_node("Orbit/OrbitFurnishings/CoffeeTable")
	var top := 0.0
	for n in table.find_children("*","MeshInstance3D",true,false):
		var box: AABB = n.global_transform * n.get_aabb()
		top = maxf(top,box.end.y)
	chart.position = Vector3(table.global_position.x,top+.12,table.global_position.z)
	var source: Node3D = game.get_node("Orbit/OrbitFurnishings/FlightSimulator")
	var model := Node3D.new()
	model.name = "FlightModel"
	chart.add_child(model)
	var surface := ShaderMaterial.new()
	surface.shader = load("res://shaders/orbit_hologram.gdshader")
	var wire := ShaderMaterial.new()
	wire.shader = load("res://shaders/orbit_hologram_wire.gdshader")
	surface.next_pass = wire
	var bounds := AABB()
	var first := true
	for original in source.find_children("*","MeshInstance3D",true,false):
		if not original.is_visible_in_tree() or original.mesh == null: continue
		var copy := MeshInstance3D.new()
		copy.mesh = original.mesh
		copy.transform = source.global_transform.affine_inverse() * original.global_transform
		copy.material_override = surface
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.add_child(copy)
		var box: AABB = copy.transform * copy.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	var factor := .82 / maxf(bounds.size.x,maxf(bounds.size.y,bounds.size.z))
	model.scale = Vector3.ONE * factor
	model.position = -Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*factor
func _unhandled_key_input(event):
	if game.world != 1 or not event.is_pressed() or event.is_echo(): return
	if event.keycode == KEY_H:
		enabled = not enabled
		game.info("飞行舱全息展示已开启" if enabled else "飞行舱全息展示已关闭")
func _process(delta):
	visible = game.world == 1 and enabled
	if not visible: return
	elapsed += delta
	chart.rotation.y = -2.15 + elapsed*.09
