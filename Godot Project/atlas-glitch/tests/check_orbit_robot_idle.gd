extends SceneTree

var failed := false
func verify(ok: bool, message: String) -> void:
	if ok: print("PASS ", message)
	else:
		failed = true
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game = load("res://scenes/habitats.tscn").instantiate()
	root.add_child(game)
	for i in 5: await physics_frame
	game.process_mode = Node.PROCESS_MODE_DISABLED
	var robot = game.get_node("Orbit/OrbitFurnishings/Robot")
	var face: MeshInstance3D = robot.find_child("FaceDisplay", true, false)
	var status: Material
	var status_slot := -1
	for i in face.mesh.get_surface_count():
		if "status" in face.get_active_material(i).resource_name.to_lower():
			status_slot = i
			status = face.get_active_material(i)
	robot._rng.seed = 42
	robot.resume_idle()
	var closed_frames := 0
	var open_frames := 0
	var gaze_moves := false
	var expressions: Dictionary = {}
	for i in 1440:
		robot._process(1.0/60.0)
		var mat: StandardMaterial3D = face.get_active_material(robot._slot)
		if mat.uv1_scale.y > 10.0: closed_frames += 1
		if mat.uv1_scale.y < 1.01: open_frames += 1
		if absf(mat.uv1_offset.x) > .002: gaze_moves = true
		expressions[robot.current_expression] = true
	verify(closed_frames >= 6 and closed_frames < 120 and open_frames > 1100, "brief blinks separated by long open-eye pauses")
	verify(gaze_moves and expressions.has("smile") and expressions.has("calm"), "idle glance and friendly expression variation")
	verify(status_slot >= 0 and status == face.get_active_material(status_slot), "system strip unchanged throughout idle")
	verify(robot._base.uv1_scale == Vector3.ONE, "imported source material remains unchanged")
	var age: float = robot._expression_age
	game.switch_to(0)
	robot._process(20.0)
	verify(robot._expression_age == age, "hidden-room animation pauses")
	game.switch_to(1)
	robot._process(.016)
	verify(robot._expression_age > age, "animation resumes on return")
	for state in ["off", "sleep", "focused"]:
		robot.set_expression(state)
		for i in 900: robot._process(1.0/60.0)
		verify(robot.current_expression == state, "manual "+state+" is not replaced by idle")
		if state in ["off", "sleep"]:
			verify(face.get_active_material(robot._slot).uv1_scale == Vector3.ONE, state+" remains still")
	robot.resume_idle()
	verify(robot.current_expression == "smile", "explicit idle resume restores friendly face")
	quit(1 if failed else 0)
