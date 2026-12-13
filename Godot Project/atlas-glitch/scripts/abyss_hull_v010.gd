extends RefCounted
## A separate pressure liner for the panoramic cabin. The base hull, doorway,
## furniture and v009 hanging fittings remain on their original transforms.
const FINISH := preload("res://shaders/abyss_hull_v010.gdshader")
enum Metal { GAP, CERAMIC, SATIN, EDGE, REVEAL, BRASS, ICE, WHITE, INK, SLATE, LAGOON, AMBER }
var root: Node3D
var _lining: MeshInstance3D
var _gate: MeshInstance3D
var _was_visible := [true, true]
var _coat := ShaderMaterial.new()
var _tool: SurfaceTool
var _elapsed := 0.


func advance(delta: float) -> void:
	_elapsed = fposmod(_elapsed+delta,TAU*20.)
	_coat.set_shader_parameter("lantern_time",_elapsed)


func setup(room: Node3D, parent: Node3D) -> bool:
	if is_instance_valid(root) or not is_instance_valid(room) or not is_instance_valid(parent):
		return false
	var layout := room.get_node_or_null("Layout")
	if not layout: return false
	_lining = layout.find_child("AbyssLining", true, false) as MeshInstance3D
	_gate = layout.find_child("AbyssGate", true, false) as MeshInstance3D
	if not _lining or not _gate or not _lining.mesh or not _gate.mesh: return false
	if _lining.mesh.get_surface_count() != 10 or _gate.mesh.get_surface_count() != 6: return false
	if _lining.mesh.surface_get_material(8).resource_name != "Abyss | pale brass": return false
	var surviving := _wayfinding(parent)
	if not surviving: return false
	_was_visible = [_lining.visible, _gate.visible]
	_coat.shader = FINISH
	root = Node3D.new()
	root.name = "PressureLiner010"
	parent.add_child(root)
	root.hide()
	root.add_child(surviving)
	for side in [-1., 1.]:
		_begin()
		_sidewall(side)
		_finish("Port010" if side < 0. else "Starboard010",
			Basis(Vector3.BACK * side, Vector3.UP, Vector3.LEFT * side),Vector3(4.5 * side, 0., 0.))
	_begin()
	_bulkhead()
	_finish("Airlock010", Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD),Vector3(0., 0., 4.5))
	return true


func set_enabled(enabled: bool) -> void:
	if not is_instance_valid(root): return
	root.visible = enabled
	_lining.visible = _was_visible[0] and not enabled
	_gate.visible = _was_visible[1] and not enabled


func _wayfinding(parent: Node3D) -> MeshInstance3D:
	# The original gold seal and one of the old wavy rails share a surface.
	# They are separated by a 64 cm gap in X. Keep both original signs intact.
	var src := _gate.mesh
	if src.surface_get_material(0).resource_name != "Abyss | brushed champagne" \
			or src.surface_get_material(1).resource_name != "Abyss | pearl": return null
	var arrays := src.surface_get_arrays(0)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		if positions[indices[i]].x > 1.3:
			keep.append(indices[i])
			keep.append(indices[i + 1])
			keep.append(indices[i + 2])
	if keep.size() != 900: return null
	arrays[Mesh.ARRAY_INDEX] = keep
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(1))
	for i in 2: mesh.surface_set_material(i, _gate.get_active_material(i))
	var signs := MeshInstance3D.new()
	signs.name = "OriginalMarkings010"
	signs.mesh = mesh
	signs.transform = parent.global_transform.affine_inverse() * _gate.global_transform
	return signs


# Each wall uses local X along the wall, Y upward and Z into the cabin.
# One mesh per wall batches the bevels, vents, inlays and curved headliner.
func _begin() -> void:
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tool.set_material(_coat)


func _finish(label: String, basis: Basis, at: Vector3) -> void:
	var item := MeshInstance3D.new()
	item.name = label
	item.transform = Transform3D(basis, at)
	_tool.index()
	item.mesh = _tool.commit()
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(item)
	_tool = null


func _vertex(p: Vector3, n: Vector3, code: int, edge: float, panel := Color(.5,.5,0.,0.)) -> void:
	_tool.set_normal(n)
	_tool.set_uv(Vector2(p.x, p.y))
	_tool.set_uv2(Vector2(code, edge))
	_tool.set_color(panel)
	_tool.add_vertex(p)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, code: int, edge := 0.) -> void:
	var n := (b - a).cross(d - a).normalized()
	_vertex(a,n,code,edge)
	_vertex(d,n,code,edge)
	_vertex(c,n,code,edge)
	_vertex(c,n,code,edge)
	_vertex(b,n,code,edge)
	_vertex(a,n,code,edge)


# Chamfered, stepped sheet. Front material, setback and edge colour are separate
# so the shadow line remains readable in the moonlight and violet light modes.
func _plate(x: float, y: float, w: float, h: float, cut: float, depth: float,
		code: int, bevel := .009, slant := 0.) -> void:
	var dx := w*.5
	var dy := h*.5
	var k := minf(cut, minf(dx,dy)*.96)
	var outline := PackedVector2Array([Vector2(-dx+k,-dy),Vector2(dx-k,-dy),Vector2(dx,-dy+k),
		Vector2(dx,dy-k),Vector2(dx-k,dy),Vector2(-dx+k,dy),Vector2(-dx,dy-k),Vector2(-dx,-dy+k)])
	var face := PackedVector3Array()
	var steps := PackedVector3Array()
	var panel := PackedColorArray()
	for corner in outline:
		var direction := Vector2(signf(corner.x),signf(corner.y))
		var p := corner + Vector2(x + corner.y*slant, y)
		face.append(Vector3(p.x,p.y,depth))
		p += direction * bevel
		steps.append(Vector3(p.x,p.y,depth-bevel*.85))
		# Local UV and dimensions in units of the 9 m room. This lets the shader
		# shade the joints on individual panels without extra material instances.
		panel.append(Color(.5 + corner.x/w, .5 + corner.y/h, w/9., h/9.))
	var center := Vector3(x,y,depth)
	for i in 8:
		var j := (i+1)%8
		_vertex(center,Vector3.BACK,code,0.,Color(.5,.5,w/9.,h/9.))
		_vertex(face[j],Vector3.BACK,code,0.,panel[j])
		_vertex(face[i],Vector3.BACK,code,0.,panel[i])
		if bevel>0.:
			_quad(steps[i],steps[j],face[j],face[i],code,1.)
			if bevel > .006:
				var drop := Vector3.FORWARD * minf(depth-.005, .08)
				_quad(steps[i]+drop,steps[j]+drop,steps[j],steps[i],Metal.REVEAL)


func _strip(x: float,y: float,w: float,h: float,depth: float,code: int) -> void:
	var a := Vector3(x-w*.5,y-h*.5,depth)
	var u := Vector3.RIGHT*w
	var v := Vector3.UP*h
	_quad(a,a+u,a+u+v,a+v,code)


func _arc(x: float,y: float,r: float,width: float,depth: float,code: int,first: float,last: float) -> void:
	var steps := maxi(5, ceili((last-first)*18.))
	for i in steps:
		var a := Vector2.from_angle(lerpf(first,last,float(i)/steps))
		var b := Vector2.from_angle(lerpf(first,last,float(i+1)/steps))
		var offset := Vector3(x,y,depth)
		var u := Vector3(a.x,a.y,0.)
		var v := Vector3(b.x,b.y,0.)
		_quad(offset+u*(r-width),offset+u*r,offset+v*r,offset+v*(r-width),code)


func _vent(x: float,y: float,depth: float,count: int) -> void:
	var w := count*.052+.095
	_plate(x,y,w,.188,.052,depth,Metal.REVEAL,.005)
	_plate(x,y,w-.021,.165,.045,depth+.003,Metal.INK,.002)
	for i in count:
		var u := x + (float(i) - (count-1)*.5)*.052
		_plate(u,y,.021,.128,.008,depth+.008,Metal.EDGE,.002,.26)
	_plate(x+w*.5-.055,y-.103,.064,.008,.003,depth+.006,Metal.AMBER,0.)


func _cove(a: float,b: float) -> void:
	var front := Vector3(a+.008,5.075,.084)
	var right := Vector3.RIGHT*(b-a-.016)
	var normal := Vector3.BACK
	for i in 12:
		var t := float(i+1)*PI/24.
		var top := Vector3(front.x,5.075+.907*sin(t),.084+.684*(1.-cos(t)))
		var next := Vector3(0.,-.684*sin(t),.907*cos(t)).normalized()
		_vertex(front,normal,Metal.SLATE,0.)
		_vertex(top,next,Metal.SLATE,0.)
		_vertex(top+right,next,Metal.SLATE,0.)
		_vertex(top+right,next,Metal.SLATE,0.)
		_vertex(front+right,normal,Metal.SLATE,0.)
		_vertex(front,normal,Metal.SLATE,0.)
		front = top
		normal = next


func _sidewall(side: float) -> void:
	_plate(0.,2.996,8.936,5.98,.002,.011,Metal.GAP,0.)
	var stations: Array = [-4.395,-3.675,-1.825,1.825,3.675,4.395] if side<0. else [-4.395,-3.65,-2.49,.56,2.48,3.675,4.395]
	for i in stations.size()-1:
		var a: float = stations[i]
		var b: float = stations[i+1]
		var x := (a+b)*.5
		var w := b-a
		var principal := w > 2.8
		var skin := Metal.CERAMIC if principal else (Metal.SATIN if w>1. else Metal.SLATE)
		_plate(x,2.37,w-.049,3.91,.147,.059 if principal else .071,skin,.015)
		_plate(x,4.695,w-.049,.663,.102,.079,Metal.SLATE,.014)
		_plate(x,.238,w-.046,.29,.042,.088,Metal.SLATE,.012)
		_cove(a,b)
		if principal:
			for sign_value in [-1.,1.]:
				_vent(x+sign_value*w*.33,4.714,.09,9)
			_plate(x,4.693,w*.31,.074,.034,.092,Metal.GAP,.005)
			_plate(x,4.696,w*.295,.021,.01,.095,Metal.WHITE,.003)
		elif w>1.:
			_vent(x,4.706,.09,11)
		else:
			_plate(x,2.52,.245,3.19,.11,.091,Metal.CERAMIC,.012)
			_plate(x,2.66,.067,2.386,.03,.102,Metal.INK,.006)
			_plate(x,2.83,.024,1.84,.011,.108,Metal.ICE,.002)
			_plate(x,1.682,.025,.178,.01,.108,Metal.BRASS,.002)
		if w>1.:
			_plate(x,.275,w-.24,.017,.008,.097,Metal.LAGOON,.002)
			for q in 3:
				_plate(a+.168+q*.050,4.146,.019,.077,.006,.082,Metal.BRASS if q==0 else Metal.EDGE,.002,.34)
		if i>0:
			_plate(a,2.25,.052,3.98,.02,.046,Metal.REVEAL,.007)
			_plate(a,3.47,.018,1.16,.007,.058,Metal.ICE,.002)
			_plate(a,2.753,.018,.17,.006,.058,Metal.BRASS,.002)
			_plate(a,1.015,.016,.39,.006,.058,Metal.LAGOON,.002)
	_plate(0.,.07,8.80,.12,.02,.134,Metal.GAP,.009)
	_strip(0.,.112,8.748,.013,.146,Metal.ICE)
	_plate(0.,4.346,8.77,.043,.015,.072,Metal.REVEAL,.006)
	for s in [-1.,1.]:
		_plate(s*2.748,4.346,2.46,.017,.008,.078,Metal.ICE,.002)
		_plate(s*1.364,4.346,.215,.015,.005,.078,Metal.BRASS,.002)
	if side<0.:
		# A shallow matte recess behind the brass compass, clear of all six charms.
		_arc(.025,3.14,.68,.679,.062,Metal.SLATE,0.,TAU)
		_arc(.025,3.14,.697,.027,.066,Metal.REVEAL,0.,TAU)
		_arc(.025,3.14,.683,.006,.069,Metal.BRASS,0.,TAU)
		for s in [0.,PI]:
			_arc(.025,3.14,.724,.012,.067,Metal.LAGOON,s+.43,s+2.71)
	else:
		_plate(-1.026,2.40,2.588,2.48,.212,.073,Metal.SLATE,.012)
		_plate(-1.026,2.40,2.529,2.42,.193,.078,Metal.CERAMIC,.006)
		_plate(-1.026,3.555,.682,.009,.004,.086,Metal.BRASS,.002)


func _bulkhead() -> void:
	# Rear local X is reversed. Keep the jambs and the full 1.5 x 2.5 m opening clear.
	for limits in [[-4.422,-3.169],[-1.331,4.422]]:
		var a: float = limits[0]
		var b: float = limits[1]
		_plate((a+b)*.5,2.99,b-a,5.98,.004,.012,Metal.GAP,0.)
		_plate((a+b)*.5,.12,b-a-.06,.195,.028,.11,Metal.SLATE,.012)
		_strip((a+b)*.5,.186,b-a-.12,.013,.124,Metal.ICE)
	_plate(-2.25,4.34,1.91,3.30,.01,.014,Metal.GAP,0.)
	var bays := [-4.385,-3.188,-1.312,-.69,2.214,3.637,4.385]
	for i in bays.size()-1:
		var a: float = bays[i]
		var b: float = bays[i+1]
		var x := (a+b)*.5
		var w := b-a
		var bottom := 2.683 if i==1 else .257
		_plate(x,(bottom+4.317)*.5,w-.045,4.317-bottom,.145,.069,Metal.CERAMIC if i in [1,3] else Metal.SATIN,.014)
		_plate(x,4.699,w-.046,.66,.089,.084,Metal.SLATE,.014)
		_plate(x,5.529,w-.05,.914,.06,.059,Metal.SATIN,.013)
		if w>1.1: _vent(x,4.711,.097,9 if w<1.6 else 14)
		if w>1.: _plate(x,4.345,w-.36,.016,.006,.068,Metal.ICE,.002)
	# Recessed door casing, vertical guide lights and a three-point status key.
	for s in [-1.,1.]:
		var x: float = -2.25+s*.956
		_plate(x,1.456,.182,2.884,.056,.114,Metal.SLATE,.014)
		_plate(x,1.569,.044,2.46,.022,.131,Metal.INK,.004)
		_plate(x,1.682,.018,2.17,.008,.14,Metal.WHITE,.002)
		_plate(x,.471,.018,.125,.008,.14,Metal.BRASS,.002)
		_plate(-2.25+s*.595,3.19,.427,.016,.007,.091,Metal.BRASS,.002)
	_plate(-2.25,2.91,1.77,.331,.104,.098,Metal.SLATE,.01)
	for i in 3: _plate(-2.334+i*.084,3.19,.046,.019,.007,.091,Metal.ICE if i==1 else Metal.LAGOON,.002)
	_plate(.80,1.99,1.63,.325,.11,.096,Metal.SLATE,.011)
	_plate(.80,2.19,1.21,.011,.005,.086,Metal.BRASS,.002)
	for x in [-.81,3.61]:
		_plate(x,2.543,.024,2.77,.01,.091,Metal.LAGOON,.002)
		_plate(x,4.023,.024,.102,.01,.092,Metal.BRASS,.002)
