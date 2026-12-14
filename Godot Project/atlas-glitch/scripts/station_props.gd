extends RefCounted
## Keep the original mesh nodes as motion and visibility anchors. Shared meshes
## and collision shapes stay intact, including the cup used by the market.
const BEACON := "res://models/orbit_beacon_v001.glb"
const PASTRY := "res://models/abyss_butter_fold_v001.glb"
const POT := "res://models/eden_osmanthus_pot_v001.glb"
const CUP := "res://models/eden_osmanthus_cup_v001.glb"
const HOLDER := "StationProp"
# Angles in degrees around +Y. Offsets in metres, along the room axes when
# the prop is at rest. Size multiplies the original part's bounding box.
const FIT := {
	BEACON: [0.0, Vector3.ZERO, Vector3.ONE],
	PASTRY: [90.0, Vector3.ZERO, Vector3.ONE],
	POT: [0.0, Vector3.ZERO, Vector3.ONE],
	CUP: [0.0, Vector3.ZERO, Vector3.ONE],
}
# A small second pass leaves the authored PBR and metal caps intact. Height
# is measured in model space so the glow never slips during pickup or gravity.
const LIGHT := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D base_map : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec4 lamp_height = vec4(0.0,1.0,0.0,0.0);
varying float h;
varying vec3 axis;
void vertex() {
	h = dot(lamp_height, vec4(VERTEX,1.0));
	axis = VERTEX;
}
void fragment() {
	vec3 base = texture(base_map, UV).rgb;
	float mask = smoothstep(0.158,0.201,h)*(1.0-smoothstep(0.804,0.85,h));
	float glass = smoothstep(0.052,0.56,dot(base, vec3(0.42,0.47,0.11)));
	float pulse = 0.91+0.06*sin(TIME*1.5707963);
	float wave=atan(axis.z,axis.x)*40.0;
	float rib=smoothstep(.42,.96,cos(wave));
	float falloff=.60+.40*max(0.0,dot(VIEW,NORMAL));
	float body=mask*glass*falloff*pulse*(.91-.40*rib);
	ALBEDO=vec3(1.0,.51,.17)*body + mix(vec3(.013,.018,.026),vec3(.073,.075,.093),base.r)*(1.0-mask);
}
"""


static func install(game) -> int:
	var count := 0
	var sea := game.abyss_update as Node3D
	var garden := game.get_node_or_null("Eden/cloud_garden_v021") as Node3D
	if _fit(game.pieces[1].get("Beacon") as MeshInstance3D, BEACON):
		count += 1
	if sea and _fit(sea.find_child("ButterFold010", true, false) as MeshInstance3D, PASTRY):
		count += 1
	if garden:
		if _fit(garden.get_node_or_null("Eden teapot") as MeshInstance3D, POT):
			count += 1
		if _fit(garden.get_node_or_null("Eden cup") as MeshInstance3D, CUP):
			count += 1
	return count


static func _fit(anchor: MeshInstance3D, path: String) -> bool:
	if not anchor or not anchor.mesh:
		return false
	var attached := anchor.get_node_or_null(HOLDER) as Node3D
	if attached:
		return attached.get_meta("model_path", "") == path
	if not ResourceLoader.exists(path, "PackedScene"):
		return false
	var packed := load(path) as PackedScene
	if not packed:
		return false
	var instance := packed.instantiate()
	if not instance is Node3D:
		if instance: instance.free()
		return false
	var fit: Array = FIT[path]
	var holder := Node3D.new()
	holder.name = HOLDER
	anchor.add_child(holder)
	holder.global_transform = Transform3D.IDENTITY
	holder.add_child(instance)
	var root := instance as Node3D
	root.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(fit[0]))), Vector3.ZERO) * root.transform
	var parts := holder.find_children("*", "MeshInstance3D", true, false)
	var box := AABB()
	var first := true
	for part: MeshInstance3D in parts:
		if not part.mesh:
			continue
		var piece := part.global_transform * part.get_aabb()
		box = piece if first else box.merge(piece)
		first = false
	var target := anchor.global_transform * anchor.get_aabb()
	if not box.has_volume() or not target.has_volume() or not box.is_finite() or not target.is_finite():
		holder.free()
		return false
	var dims: Vector3 = target.size * fit[2]
	var centre: Vector3 = target.get_center() + fit[1]
	centre.y = target.position.y + dims.y * .5 + fit[1].y
	if path == CUP:
		# The brew's centre is fixed; the handle extends past the round bowl.
		centre.x += (dims.x-dims.z)*.5
	if path == BEACON:
		_glass(parts, box)
	var ratios := dims / box.size
	holder.global_transform = Transform3D(Basis.from_scale(ratios), centre - ratios*box.get_center())
	holder.set_meta("model_path",path)
	# The visible flag remains owned by habitats.gd. Mask only the original
	# triangles, leaving the fitted child visible through the normal layers.
	anchor.transparency = 1.0
	anchor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return true


static func _glass(parts: Array, box: AABB) -> void:
	var shader := Shader.new()
	shader.code = LIGHT
	for part: MeshInstance3D in parts:
		if not part.mesh:
			continue
		var t := part.global_transform
		var height := Vector4(t.basis.x.y,t.basis.y.y,t.basis.z.y,t.origin.y-box.position.y) / box.size.y
		for i in part.mesh.get_surface_count():
			var source := part.get_active_material(i) as BaseMaterial3D
			if not source:
				continue
			var glass := ShaderMaterial.new()
			glass.shader = shader
			glass.set_shader_parameter("lamp_height", height)
			if source.albedo_texture:
				glass.set_shader_parameter("base_map", source.albedo_texture)
			var paint := source.duplicate() as BaseMaterial3D
			paint.metallic *= .48
			paint.next_pass = glass
			part.set_surface_override_material(i, paint)
