extends RefCounted
## Two submerged rock shelves behind the swim paths. Coordinates are in the
## metre scale of the panoramic layout. The existing ocean card is at Z = -16.
const REEF_SHADER := preload("res://shaders/abyss_reef_v003.gdshader")
const WIDTH := 18.0
const SEGMENTS := 432
const ROWS := 23
const NEAR_HEIGHT := 1.0
const FAR_HEIGHT := 1.0

# x, height. Keep a broad, low saddle across the whale's path.
const INNER := [
	Vector2(-18, 4.1), Vector2(-10, 4.6), Vector2(-8.1, 4.45), Vector2(-7.55, 3.48),
	Vector2(-6.62, 3.36), Vector2(-6.27, 2.05), Vector2(-5.43, 1.84),
	Vector2(-5.1, 1.16), Vector2(-4.22, 1.05), Vector2(-3.33, .23),
	Vector2(-1.95, .01), Vector2(-.2, -.31), Vector2(1.65, -.19),
	Vector2(3.12, .32), Vector2(4.36, .46), Vector2(4.91, 1.42),
	Vector2(5.63, 1.68), Vector2(6.28, 2.66), Vector2(7.57, 2.78),
	Vector2(8.66, 3.95), Vector2(11.4, 3.45), Vector2(18, 4.9)
]
const OUTER := [
	Vector2(-18, 5.25), Vector2(-9.4, 5.83), Vector2(-8.33, 4.81),
	Vector2(-7.12, 4.68), Vector2(-6.85, 3.73), Vector2(-5.44, 3.51),
	Vector2(-4.9, 2.12), Vector2(-4.16, 2.07), Vector2(-3.47, 1.33),
	Vector2(-2, .79), Vector2(-1.33, .41), Vector2(.45, .25),
	Vector2(1.91, .75), Vector2(3.4, .91), Vector2(4.29, 1.72),
	Vector2(5.67, 2.19), Vector2(6.07, 3.63), Vector2(7.21, 3.87),
	Vector2(7.75, 5.15), Vector2(9.83, 5.7), Vector2(12.9, 4.1), Vector2(18, 5.5)
]

static func apply(layout: Node3D) -> void:
	if layout.has_node("AbyssContinentalShelf"):
		return
	var relief := FastNoiseLite.new()
	relief.seed = 83117
	relief.frequency = 1.36
	relief.fractal_octaves = 4
	relief.fractal_gain = .52
	var points := PackedVector3Array()
	var data := PackedVector2Array()
	var indices := PackedInt32Array()
	for layer in 2:
		var profile: Array = INNER if layer == 0 else OUTER
		var segment := 0
		for i in SEGMENTS + 1:
			var x := lerpf(-WIDTH, WIDTH, float(i) / SEGMENTS)
			while segment + 2 < profile.size() and x > profile[segment + 1].x:
				segment += 1
			var a: Vector2 = profile[segment]
			var b: Vector2 = profile[segment + 1]
			var side := smoothstep(1.5, 7.8, absf(x))
			var y := lerpf(a.y, b.y, smoothstep(a.x, b.x, x))
			y *= NEAR_HEIGHT if layer == 0 else FAR_HEIGHT
			y += (.15 + .42 * side) * relief.get_noise_2d(x, layer * 101.0)
			var lean := relief.get_noise_2d(x * .45, layer * 32.0 + 9.0)
			for j in ROWS + 1:
				var v := float(j) / ROWS
				var rough := relief.get_noise_2d(x * 1.22, v * 4.9 + layer * 23.0)
				var face := sin(v * PI)
				var z := lerpf(-11.82, -13.54, pow(v, 2.9)) if layer == 0 else lerpf(-14.26, -15.56, v * v)
				# Sloping floor turns into a steep shelf with a weathered lip.
				if layer == 0:
					z += 4.6 * pow(1.0 - v, 9.0)
				z += (.35 * lean + .29 * rough) * (.54 + .46 * face)
				var h := lerpf(-1.65, y, v) + rough * face * (.14 + .23 * side)
				var k := points.size()
				points.append(Vector3(x + face * (.27 * lean + .095 * rough), h, z))
				data.append(Vector2(float(layer), v))
				if i and j:
					var left := k - ROWS - 1
					indices.append_array(PackedInt32Array([left-1, left, k, left-1, k, k-1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = data
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := ShaderMaterial.new()
	mat.shader = REEF_SHADER
	var shelf := MeshInstance3D.new()
	shelf.name = "AbyssContinentalShelf"
	shelf.mesh = mesh
	shelf.material_override = mat
	shelf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layout.add_child(shelf)

