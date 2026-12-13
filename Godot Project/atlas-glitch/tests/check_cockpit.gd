extends SceneTree

const COCKPIT_MODEL := "res://models/orbit_flight_simulator_v006.glb"

var game
var failed := false

func _initialize():
	run.call_deferred()

func frames(count: int):
	for i in count:
		await physics_frame

func press(code: Key):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	game._unhandled_input(event)

func check(ok: bool, description: String):
	if ok:
		print("PASS ", description)
	else:
		push_error(description)
		failed = true

func run():
	game = load("res://scenes/habitats.tscn").instantiate()
	root.add_child(game)
	await frames(4)
	check(game.world == 1, "start in Orbit")
	check(game.cockpit.scene_file_path == COCKPIT_MODEL, "playable room uses v006")
	var preview = load("res://scenes/orbit_preview.tscn").instantiate()
	check(preview.get_node("Furniture/OrbitFlightSimulator").scene_file_path == COCKPIT_MODEL, "furniture preview uses v006")
	preview.free()
	game.player.position = game.cockpit.to_global(Vector3(1.55,.90,0))
	game.third = false
	game.yaw = PI/2
	game.pitch = -.07
	await frames(5)
	check(game.focus == "Cockpit", "player can target real cockpit")
	var hinge = game.cockpit.find_child("CanopyHinge",true,false)
	press(KEY_F)
	press(KEY_F)
	check(not game.seated, "boarding waits for cover travel")
	await frames(90)
	check(hinge.rotation.x > deg_to_rad(70) and game.focus == "Cockpit", "open hinge and target accessible seat")
	press(KEY_F)
	await frames(5)
	check(game.seated and game.eye.distance_to(game.cockpit.to_global(Vector3(0,1.44,-.1))) < .025, "first person seated inside")
	press(KEY_X)
	await frames(90)
	check(absf(hinge.rotation.x) < .01 and game.seated, "canopy closes around pilot")
	press(KEY_F)
	await frames(90)
	press(KEY_F)
	await frames(6)
	check(not game.seated and game.player.collision_mask == 1 and game.player.is_on_floor(), "open and disembark onto free floor")
	var aim: Vector3 = game.eye.direction_to(game.canopy_body.position)
	game.yaw = atan2(-aim.x,-aim.z)
	game.pitch = asin(aim.y)
	await frames(3)
	press(KEY_F)
	check(game.seated, "repeat boarding")
	press(KEY_TAB)
	var release_tab=InputEventKey.new()
	release_tab.keycode=KEY_TAB
	release_tab.pressed=false
	game._unhandled_input(release_tab)
	await frames(4)
	check(not game.seated and game.world == 2 and game.canopy_body.collision_layer == 0, "room swap releases seat and Orbit collision")
	quit(1 if failed else 0)
