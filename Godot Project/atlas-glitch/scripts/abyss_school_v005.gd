extends RefCounted
## The room owns movement and separation. Only the visible fish on each path changes.
const SPECIES := [
	preload("res://models/abyss_pearl_yellowtang_v003.glb"),
	preload("res://models/abyss_pearl_bluetang_v003.glb"),
	preload("res://models/abyss_pearl_butterflyfish_v003.glb"),
	preload("res://models/abyss_pearl_clownfish_v003.glb")
]
# The two currents alternate in the layout. Give each one all four species.
const MIX := [0, 1, 3, 2, 1, 0, 2, 3, 0]
const COLOURS := {
	"YellowTang_Main": Color("#ffda45"), "YellowTang_Fins": Color("#f1a733"),
	"BlueTang_Main": Color("#438de1"), "BlueTang_Fins": Color("#ffcb57"),
	"Butterfly_Main": Color("#e0e5e8"), "Butterfly_Light": Color("#ffcd50"),
	"Clownfish_Main": Color("#ff8240"), "Clownfish_Light": Color("#ffeede")
}

class Slot:
	var anchor: MeshInstance3D
	var original: Mesh
	var surfaces: Array[Material] = []
	var yaw: float
	var pivot: Node3D

	func _init(body: MeshInstance3D, direction: float) -> void:
		anchor = body
		original = body.mesh
		for i in original.get_surface_count():
			surfaces.append(body.get_surface_override_material(i))
		# Quaternius rigs face +Z. The original schools face opposite ways along X.
		yaw = signf(direction) * PI * 0.5

	func restore() -> void:
		if pivot:
			pivot.free()
			pivot = null
		anchor.mesh = original
		for i in surfaces.size():
			anchor.set_surface_override_material(i, surfaces[i])

var selection := 0
var partial := false
var players: Array[AnimationPlayer] = []
var _slots: Array[Slot] = []
var _libraries := {}
var _paints := {}

func setup(room: Node) -> void:
	choose(0)
	_slots.clear()
	for fish in room.school:
		_slots.append(Slot.new(fish.body, fish.forward.x))

func choose(index: int, upper_current_only := false) -> void:
	var subset: bool = index == 1 and upper_current_only
	if (index == selection and subset == partial) or index < 0 or index > 2 or _slots.is_empty():
		return
	# During the tour, the upper current turns gold first. Keep its phase when the rest join.
	var completing: bool = index == 1 and partial and not subset
	partial = subset
	selection = index
	if not completing:
		players.clear()
	for i in _slots.size():
		var slot := _slots[i]
		if index == 0 or (subset and i % 2 == 0):
			slot.restore()
			continue
		if completing and i % 2 == 1:
			continue
		if slot.pivot:
			slot.pivot.free()
		var species: int = 0 if index == 1 else MIX[i]
		_fit(slot, SPECIES[species], i)

func _fit(slot: Slot, scene: PackedScene, i: int) -> void:
	slot.anchor.mesh = null
	slot.pivot = Node3D.new()
	slot.pivot.name = "Swimmer"
	slot.pivot.rotation.y = slot.yaw
	slot.anchor.add_child(slot.pivot)
	var model := scene.instantiate() as Node3D
	slot.pivot.add_child(model)
	var skin := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var bounds := (slot.pivot.global_transform.affine_inverse() * skin.global_transform) * skin.get_aabb()
	var factor := slot.original.get_aabb().size.x / bounds.size.z
	model.scale = Vector3.ONE * factor
	model.position = -bounds.get_center() * factor
	skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skin.extra_cull_margin = 0.06
	# Single-sided fins need to be visible from both currents, including dark trim.
	for s in skin.mesh.get_surface_count():
		var source := skin.mesh.surface_get_material(s) as BaseMaterial3D
		var key := source.resource_name
		if key == "Eyes":
			continue
		if not _paints.has(key):
			var paint := source.duplicate() as BaseMaterial3D
			paint.cull_mode = BaseMaterial3D.CULL_DISABLED
			if COLOURS.has(key):
				paint.albedo_color = COLOURS[key]
				paint.emission_enabled = true
				paint.emission = paint.albedo_color
				paint.emission_energy_multiplier = 0.56 if key.ends_with("_Main") else 0.38
			_paints[key] = paint
		skin.set_surface_override_material(s, _paints[key])
	var player := model.get_node("AnimationPlayer") as AnimationPlayer
	if not _libraries.has(scene):
		var clip := player.get_animation("Fish_Armature|Swimming_Normal").duplicate() as Animation
		clip.loop_mode = Animation.LOOP_LINEAR
		var library := AnimationLibrary.new()
		library.add_animation("Swim", clip)
		_libraries[scene] = library
	player.add_animation_library("Abyss", _libraries[scene])
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.speed_scale = 0.74 + 0.045 * ((i * 3) % 5)
	player.play("Abyss/Swim")
	player.seek(fposmod(0.382 * i, 1.0) * player.current_animation_length, true)
	players.append(player)

func advance(delta: float) -> void:
	for player in players:
		player.advance(delta)
