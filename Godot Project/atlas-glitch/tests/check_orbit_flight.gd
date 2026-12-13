extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var game=load("res://scenes/habitats.tscn").instantiate()
	game.abyss_save_path="user://flight8_review.json"
	root.add_child(game)
	for i in 5: await process_frame
	var ship=game.get_node("Orbit/WindowSpaceship")
	var earth_clear=999.0
	var moon_clear=999.0
	var mars_clear=999.0
	var vista = game.get_node("Orbit/OrbitWindowVista")
	var surface_radius: float = vista.get_node("Earth").scale.x * 100.
	var moon_radius: float = vista.get_node("Moon").scale.x * 100.
	var maxz=-999.0
	for i in 2000:
		var p=ship.sample_path(i*ship.PERIOD/2000.0)
		earth_clear=minf(earth_clear,p.distance_to(ship.earth_center)-surface_radius-1.8)
		moon_clear=minf(moon_clear,p.distance_to(ship.moon_center)-moon_radius-1.8)
		mars_clear=minf(mars_clear,p.distance_to(vista.get_node("Mars").position)-.65625-1.8)
		maxz=maxf(maxz,p.z)
	if minf(earth_clear,minf(moon_clear,mars_clear)) <= .3 or maxz >= -4.5 or ship.sample_path(0).distance_to(ship.sample_path(ship.PERIOD)) >= .001:
		push_error("Flight clearance or closed loop failed: %s" % [[earth_clear,moon_clear,mars_clear,maxz]])
		quit(1)
		return
	print("PASS closed figure eight; hull clearance Earth=",earth_clear," Moon=",moon_clear," maxZ=",maxz)
	game.queue_free()
	for i in 3: await process_frame
	quit()
