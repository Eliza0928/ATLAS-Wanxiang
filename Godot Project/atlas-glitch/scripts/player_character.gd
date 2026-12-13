extends Node3D

# Visual-root lift in metres, sampled from the skinned soles at equal swing angles.
const SOLE_LIFT := [0.2459,0.2869,0.3138,0.3261,0.3239,0.3196,0.3100,0.2873,0.2508]
const MAX_SWING := 0.55

func sole_lift(swing: float) -> float:
	var sample := clampf((swing/MAX_SWING+1.0)*4.0,0.0,8.0)
	var lower := mini(floori(sample),7)
	return lerpf(SOLE_LIFT[lower],SOLE_LIFT[lower+1],sample-lower)

var skeleton: Skeleton3D
var limbs := {}
var neutral := {}
var pitch_axes := {}

func _ready():
	var model := preload("res://models/player_character_v001.glb").instantiate()
	add_child(model)
	model.rotation.y = PI
	model.scale = Vector3.ONE * (1.74 / 1.80448)
	skeleton = model.find_children("*","Skeleton3D",true,false)[0]
	var animation: AnimationPlayer = model.find_children("*","AnimationPlayer",true,false)[0]
	animation.play("Armature")
	animation.seek(0,true)
	animation.pause()
	for limb in ["LeftUpLeg","RightUpLeg","LeftArm","RightArm"]:
		var index := skeleton.find_bone(limb)
		limbs[limb] = index
		neutral[limb] = skeleton.get_bone_pose_rotation(index)
		var parent_pose := skeleton.get_bone_global_pose(skeleton.get_bone_parent(index))
		pitch_axes[limb] = (parent_pose.basis.orthonormalized().inverse()*Vector3.RIGHT).normalized()

func set_stride(swing: float, carrying: bool):
	_pose("LeftUpLeg",swing)
	_pose("RightUpLeg",-swing)
	_pose("LeftArm",-swing)
	_pose("RightArm",1.05 if carrying else swing)

func _pose(limb: String, angle: float):
	skeleton.set_bone_pose_rotation(limbs[limb],Quaternion(pitch_axes[limb],angle)*neutral[limb])
