extends Node3D

# The same composition is projected in orbit and printed underwater.
func panel(p: Vector3, size: Vector3, color: Color, angle := 0.0):
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	part.mesh = box
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = color
	part.material_override = ink
	add_child(part)
	part.position = p
	part.rotation.z = angle
	return part

func stroke(a:Vector2,b:Vector2,width:float,color:Color):
	var mid := (a+b)*.5
	panel(Vector3(mid.x,mid.y,.045),Vector3(a.distance_to(b),width,.01),color,(b-a).angle())

func build(photo:bool):
	var ink := Color("623f30") if photo else Color("62f6ff")*1.55
	ink.a = 1
	var roof := Color("a44f32") if photo else Color("ff8564")
	panel(Vector3.ZERO,Vector3(2.14,1.29,.035),Color("ffe8bb") if photo else Color("082538"))
	panel(Vector3(0,.04,.022),Vector3(2.01,1.1,.008),Color("dfb579") if photo else Color("123952"))
	for side in [-1,1]:
		stroke(Vector2(0,.5),Vector2(.9*side,.19),.042,roof)
		stroke(Vector2(.81*side,.2),Vector2(.81*side,-.42),.027,roof)
	for i in range(-1,2):
		var x := i*.45
		var y := .09 if i==0 else .015
		var head = panel(Vector3(x,y,.047),Vector3.ONE*.2,ink)
		var sphere := SphereMesh.new()
		sphere.radius=.098
		sphere.height=.196
		head.mesh=sphere
		head.scale.z=.12
		stroke(Vector2(x,y-.1),Vector2(x,-.29),.097,ink)
		for side in [-1,1]:
			stroke(Vector2(x,y-.14),Vector2(x+.225*side,-.2),.035,ink)
			stroke(Vector2(x,-.27),Vector2(x+.093*side,-.44),.046,ink)
	if not photo:
		panel(Vector3(0,0,.07),Vector3(1.98,.012,.005),Color("77ddff")).name="Scan"
	else:
		panel(Vector3(0,0,-.03),Vector3(2.14,1.29,.025),Color("ffedca"))
		var note := Label3D.new()
		add_child(note)
		note.text="等我们长大了，\n要一起住在这里。"
		note.font_size=54
		note.pixel_size=.0041
		note.outline_size=0
		note.modulate=Color("573a2d")
		note.position.z=-.05
		note.rotation.y=PI
