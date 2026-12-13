extends RefCounted
# Seconds, camera position, point of interest, vertical field of view.
const SHOTS := [
	[0.,Vector3(-.29,2.06,4.15),Vector3(.09,1.98,-3.84),62.],
	[3.,Vector3(-.32,1.98,3.66),Vector3(-.18,1.79,-3.46),59.],
	[10.,Vector3(-.78,1.79,-.24),Vector3(-2.54,1.24,-3.31),43.],
	[15.,Vector3(-1.46,1.64,-1.41),Vector3(-2.65,1.15,-3.35),43.],
	[22.,Vector3(-.92,1.78,1.83),Vector3(.05,1.54,.2),47.],
	[28.,Vector3(.66,1.64,1.94),Vector3(.05,1.54,.2),45.],
	[34.,Vector3(.94,2.03,-1.91),Vector3(1.98,3.48,-6.35),49.],
	[41.,Vector3(1.44,2.21,-3.03),Vector3(1.94,2.24,-5.91),44.],
	[46.,Vector3(1.06,2.11,-2.78),Vector3(2.04,2.19,-5.87),47.],
	[53.,Vector3(-.84,1.78,-.36),Vector3(-2.50,1.36,-3.30),49.],
	[60.,Vector3(-.29,2.06,4.15),Vector3(.09,1.98,-3.84),62.],
]
static func pose(camera: Camera3D, sec: float) -> void:
	for i in range(1, SHOTS.size()):
		var a: Array = SHOTS[i-1]
		var b: Array = SHOTS[i]
		if sec > b[0]: continue
		var f := smoothstep(a[0], b[0], sec)
		camera.position = a[1].lerp(b[1],f)
		camera.look_at(a[2].lerp(b[2],f))
		camera.fov = lerpf(a[3],b[3],f)
		return
