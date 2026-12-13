extends Area3D
## 生命留影001·与树相遇。FigureAnchor 位于脚底，可在场景中调整人物朝向和比例。
@export var figure_scene: PackedScene
@export var motion_library: AnimationLibrary
## GLB 内的动作使用完整名称；独立动作库使用库内名称。留空时选择第一个非 RESET 动作。
@export var motion_name: StringName
@export_range(0.1, 5.0) var fade_seconds := 1.4
@export_range(0.1, 120.0) var preview_seconds := 28.0

var visitor: CharacterBody3D
const MAX_ALPHA := 0.58
@onready var anchor: Node3D = $FigureAnchor
var tint := StandardMaterial3D.new()
var animator: AnimationPlayer
var figure: Node3D
var rig: Skeleton3D
var feet: Array[int] = []
# TreeEncounter mesh sole is 3.6 cm below the foot joint in bind pose.
const SOLE_OFFSET := .036
var clip_key: StringName
var playing := false
var transition: Tween

func _ready() -> void:
	anchor.hide()
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.roughness = 1.0
	tint.emission_enabled = true
	tint.emission = Color(0.21, 0.19, 0.16)
	tint.albedo_color = Color(1.0, 0.94, 0.85, 0.0)
	figure = figure_scene.instantiate() as Node3D
	if not figure:
		push_warning("生命留影人物需要 Node3D 根节点")
		return
	# Prepare imported components before they enter the physics world.
	var parts: Array[Node] = [figure]
	parts.append_array(figure.find_children("*", "", true, false))
	for part in parts:
		if part is GeometryInstance3D:
			part.material_override = tint
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part is CollisionObject3D:
			part.collision_layer = 0
			part.collision_mask = 0
			part.input_ray_pickable = false
		if part is CollisionShape3D or part is CollisionPolygon3D:
			part.disabled = true
		if part is RigidBody3D:
			part.freeze = true
		if part is AnimationTree:
			part.active = false
		if part is AnimationPlayer:
			part.autoplay = &""
	anchor.add_child(figure)
	var skeletons := figure.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		rig = skeletons.front()
		for joint in ["left_foot", "right_foot"]:
			var index := rig.find_bone(joint)
			if index >= 0: feet.append(index)
	process_priority = 5
	prepare_motion(figure)
	if animator:
		animator.animation_finished.connect(on_motion_finished)
	body_entered.connect(on_approach)

func _process(_dt: float):
	if not playing or feet.size() != 2: return
	# Offset the local instance only. Preserve the original horizontal steps
	# and the height difference between the planted and lifted feet.
	var lowest := INF
	for foot in feet:
		lowest = minf(lowest, rig.get_bone_global_pose(foot).origin.y)
	figure.position.y = SOLE_OFFSET - lowest

func prepare_motion(source_figure: Node3D) -> void:
	var players := source_figure.find_children("*", "AnimationPlayer", true, false)
	if motion_library and players.is_empty():
		var player := AnimationPlayer.new()
		source_figure.add_child(player)
		players.append(player)
	for player: AnimationPlayer in players:
		var source: Animation
		var names := Array(motion_library.get_animation_list()) if motion_library else Array(player.get_animation_list())
		for key: StringName in names:
			if (motion_name != &"" and key != motion_name) or String(key).get_file().to_upper() == "RESET":
				continue
			source = motion_library.get_animation(key) if motion_library else player.get_animation(key)
			break
		if source == null or source.length <= 0.0:
			continue
		# Keep the shared imported take intact even if its original playback loops.
		var once := source.duplicate() as Animation
		once.loop_mode = Animation.LOOP_NONE
		var library := AnimationLibrary.new()
		library.add_animation(&"Take", once)
		var library_name := &"EdenLifeEcho"
		while player.has_animation_library(library_name):
			library_name = StringName(String(library_name) + "_")
		player.add_animation_library(library_name, library)
		animator = player
		clip_key = StringName(String(library_name) + "/Take")
		return
	if motion_name != &"" or motion_library:
		push_warning("生命留影未找到指定动作，暂用静态预演")

func on_approach(body: Node3D) -> void:
	if body != visitor or playing:
		return
	replay()

func replay() -> void:
	if transition:
		transition.kill()
	playing = true
	anchor.show()
	if animator:
		animator.stop()
		animator.play(clip_key)
		animator.advance(0.0)
		animator.pause()
	transition = fade_to(MAX_ALPHA)
	if animator:
		transition.tween_callback(animator.play)
	else:
		transition.tween_interval(preview_seconds)
		transition.tween_callback(begin_disappear)

func on_motion_finished(key: StringName) -> void:
	if playing and key == clip_key:
		begin_disappear()

func begin_disappear() -> void:
	transition = fade_to(0.0)
	transition.tween_callback(finish_echo)

func finish_echo() -> void:
	anchor.hide()
	playing = false

func fade_to(alpha: float) -> Tween:
	var fade := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_property(tint, "albedo_color:a", alpha, fade_seconds)
	return fade

func stop_echo():
	if transition:
		transition.kill()
	if animator:
		animator.stop()
	tint.albedo_color.a = 0.0
	finish_echo()
