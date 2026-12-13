extends RefCounted
## One catalogue drives the studio preview, the market and the furnished rooms.
## Only instantiate shipped assets. A resident's text never becomes a file path.

const NAMES := ["回游灯", "贝壳夜灯", "沙漏", "珊瑚盆景", "贝瓷杯", "水母标本"]
const TINT_NAMES := ["原色", "青釉", "玫瑰", "琥珀", "鸢尾", "海蓝", "蜜桃", "月金"]
const COLORS: Array[Color] = [
	Color("#e4e9ea"), Color("#3ec7cd"), Color("#ff8da6"), Color("#ffb552"),
	Color("#bf8cff"), Color("#5098ff"), Color("#ff8670"), Color("#ffe78a"),
]
const MODELS := [
	"res://models/abyss_return_lamp_v001.glb",
	"res://models/abyss_shell_lamp_v001.glb",
	"res://models/eden_hourglass_v001.glb",
	"res://models/abyss_nautilus_v001.glb",
	"res://models/abyss_scallop_cup_v001.glb",
	"res://models/abyss_specimen_v001.glb",
]
const BEACON := preload("res://shaders/abyss_beacon_v014.gdshader")
const PORCELAIN := preload("res://shaders/abyss_decor_v007.gdshader")
const SPECIMEN := preload("res://shaders/abyss_studio_v008.gdshader")
const KEYWORDS := {
	2: ["时间", "时钟", "沙漏", "时砂", "hourglass", "clock"],
	4: ["茶", "瓷杯", "咖啡", "杯", "coffee", "cup", "mug"],
	5: ["标本", "水母", "玻璃瓶", "jelly", "specimen"],
	3: ["盆", "植物", "珊瑚", "海螺", "coral", "plant", "nautilus"],
	0: ["回游", "海玻璃", "海浪", "涟漪", "beacon", "sea glass"],
	1: ["贝壳", "珍珠", "扇贝", "夜灯", "pearl", "shell"],
}

# Keep each surface's finish alive while the renderer releases old views.
var _finishes: Dictionary = {}


func suggest(prompt: String) -> int:
	var text := prompt.to_lower()
	for kind in KEYWORDS:
		for word in KEYWORDS[kind]:
			if text.contains(word):
				return kind
	return 0


func build(item: Dictionary, span: float) -> Node3D:
	var kind := int(item.kind)
	var tint := int(item.tint)
	if kind < 0 or kind >= MODELS.size() or tint < 0 or tint >= COLORS.size() or span <= 0:
		return null
	var scene := load(MODELS[kind]) as PackedScene
	if not scene:
		return null
	var prop := scene.instantiate() as Node3D
	var holder := Node3D.new()
	holder.name = "AtlasArtwork"
	holder.add_child(prop)
	var parts := prop.find_children("*", "MeshInstance3D", true, false)
	if prop is MeshInstance3D:
		parts.append(prop)
	# The GLBs use different pivot conventions. Measure the nested fit nodes
	# in holder coordinates, including when called before entering the tree.
	var box := AABB()
	for part: MeshInstance3D in parts:
		if not part.mesh:
			continue
		var local := part.transform
		var parent := part.get_parent() as Node3D
		while parent and parent != holder:
			local = parent.transform * local
			parent = parent.get_parent() as Node3D
		var section := local * part.get_aabb()
		box = box.merge(section) if box.has_surface() else section
		for surface in part.mesh.get_surface_count():
			var original := part.get_active_material(surface) as BaseMaterial3D
			if original:
				var key := "%d:%d:%s:%d" % [kind, tint, part.name, surface]
				if not _finishes.has(key):
					_finishes[key] = _finish(original, kind, tint, part.mesh.get_aabb())
				part.set_surface_override_material(surface, _finishes[key])
	if not box.has_volume():
		holder.free()
		return null
	var ratio := span / box.size[box.size.max_axis_index()]
	var foot := box.get_center()
	foot.y = box.position.y
	prop.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * ratio), -foot * ratio) * prop.transform
	holder.set_meta("height", box.size.y * ratio)
	return holder


func _finish(source: BaseMaterial3D, kind: int, tint: int, bounds: AABB) -> Material:
	# Preserve the game's glass, pearl and specimen shaders where possible.
	var finish := ShaderMaterial.new()
	if kind == 0:
		finish.shader = BEACON
		var radiance := [Color("#69ffcf"), Color("#159cfa"), Color("#ff367b"), Color("#ff790b"),
			Color("#9e51ff"), Color("#2371ff"), Color("#ff5741"), Color("#ffe653")]
		finish.set_shader_parameter("tint", radiance[tint])
	elif kind == 5:
		finish.shader = SPECIMEN
		finish.set_shader_parameter("kind", 1)
		finish.set_shader_parameter("low_y", bounds.position.y)
		finish.set_shader_parameter("height", bounds.size.y)
		var dye := Color.WHITE if tint == 0 else COLORS[tint].srgb_to_linear()
		finish.set_shader_parameter("variation", Vector3(dye.r, dye.g, dye.b))
	elif (kind == 1 or kind == 3) and tint == 0:
		finish.shader = PORCELAIN
		finish.set_shader_parameter("shell_lamp", kind == 1)
	else:
		# Copies in the same room can use different finishes on a shared mesh.
		var glaze := source.duplicate() as BaseMaterial3D
		var dye := Color.WHITE if tint == 0 else COLORS[tint]
		glaze.metallic *= 0.52 if kind == 2 else 0.16
		glaze.albedo_color *= dye
		glaze.emission_enabled = true
		glaze.emission_texture = source.albedo_texture
		glaze.emission = glaze.albedo_color
		glaze.emission_energy_multiplier = 0.39 if kind == 1 else 0.17
		glaze.clearcoat_enabled = true
		glaze.clearcoat = 0.35
		glaze.clearcoat_roughness = 0.24
		return glaze
	finish.set_shader_parameter("glaze", source.albedo_texture)
	finish.set_shader_parameter("orm", source.roughness_texture)
	return finish
