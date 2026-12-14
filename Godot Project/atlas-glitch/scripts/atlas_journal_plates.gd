extends RefCounted
## Nine pen-and-wash studies for the resident's notebook. All coordinates are
## local to the caller's 350 by 200 plate. Leave the paper and transform intact.

const CREAM := Color("fff1cf")
const HONEY := Color("d39339")
const FOAM := Color("a7d8ce")
const BLUE := Color("318a99")
const SEA := Color("16546a")
const DEEP := Color("173f51")
const INK := Color("303958")
const INDIGO := Color("535d89")
const SKY := Color("97abc3")
const RUST := Color("bd5a3b")
const PINE := Color("345d50")
const JADE := Color("609980")
const MINT := Color("b4cca4")
const ROSE := Color("c8656e")
const BLUSH := Color("edaa9d")


static func draw_plate(c: Control, room: int, page: int) -> void:
	if room < 0 or room > 2 or page < 0 or page > 2:
		return
	var primary: Color = [BLUE, INDIGO, JADE][room]
	var accent: Color = [HONEY, RUST, ROSE][room]
	_wash(c, primary, accent, room * 3 + page)
	match room:
		0:
			match page:
				0: _reef(c)
				1: _whale(c)
				2: _pearl(c)
		1:
			match page:
				0: _saturn(c)
				1: _satellite(c)
				2: _record(c)
		2:
			match page:
				0: _chime(c)
				1: _tea(c)
				2: _rain(c)


# Cubic strokes share endpoints. Each additional six numbers give the two
# control points and endpoint of one segment.
static func _curve(coords: Array) -> PackedVector2Array:
	var start := Vector2(coords[0], coords[1])
	var path := PackedVector2Array([start])
	for i in range(2, coords.size(), 6):
		var a := Vector2(coords[i], coords[i + 1])
		var b := Vector2(coords[i + 2], coords[i + 3])
		var end := Vector2(coords[i + 4], coords[i + 5])
		for j in range(1, 13):
			path.append(start.bezier_interpolate(a, b, end, j / 12.0))
		start = end
	return path


static func _stroke(c: Control, coords: Array, color: Color, width := 1.2) -> void:
	c.draw_polyline(_curve(coords), color, width, true)


static func _line(c: Control, x: float, y: float, u: float, v: float, color: Color, width := 1.2) -> void:
	c.draw_line(Vector2(x, y), Vector2(u, v), color, width, true)


static func _dot(c: Control, x: float, y: float, r: float, color: Color) -> void:
	c.draw_circle(Vector2(x, y), r, color, true, -1.0, true)


static func _fill(c: Control, path: PackedVector2Array, paint: Color, edge := Color.TRANSPARENT, width := 1.2) -> void:
	if path[0].is_equal_approx(path[-1]):
		path.remove_at(path.size() - 1)
	c.draw_colored_polygon(path, paint)
	if edge.a > 0.0:
		path.append(path[0])
		c.draw_polyline(path, edge, width, true)


static func _shape(c: Control, coords: Array, paint: Color, edge := Color.TRANSPARENT, width := 1.2) -> void:
	_fill(c, _curve(coords), paint, edge, width)


static func _ellipse(x: float, y: float, rx: float, ry: float, angle := 0.0, start := 0.0, end := 360.0) -> PackedVector2Array:
	var path := PackedVector2Array()
	var n := clampi(ceili(maxf(rx, ry) * absf(end - start) / 350.0), 16, 80)
	for i in n + 1:
		var t := deg_to_rad(lerpf(start, end, float(i) / n))
		path.append(Vector2(x, y) + Vector2(cos(t) * rx, sin(t) * ry).rotated(deg_to_rad(angle)))
	return path


static func _oval(c: Control, x: float, y: float, rx: float, ry: float, angle: float, color: Color, edge := Color.TRANSPARENT) -> void:
	_fill(c, _ellipse(x, y, rx, ry, angle), color, edge)


static func _spark(c: Control, x: float, y: float, r: float, tint: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		var radial := Vector2.from_angle(PI * .25 * i) * (r if i % 2 == 0 else r * .24)
		points.append(Vector2(x + radial.x * .73, y + radial.y))
	_fill(c, points, tint)


static func _wash(c: Control, base: Color, accent: Color, index: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6137 + 131 * index
	for layer in 3:
		var path := PackedVector2Array()
		for i in 72:
			var t := TAU * (i / 72.0)
			var r := rng.randf_range(.975, 1.025) + .034 * sin(t * 5.0 + layer)
			var v := Vector2(112.0 * cos(t) * r, 63.0 * sin(t) * r)
			path.append(Vector2(159 + layer * 16, 103 - layer * 3) + v.rotated(-.20 + .13 * layer))
		_fill(c, path, Color(accent if layer == 0 else base, .075))
	# Scattered dry-brush specks, stable across redraws.
	for i in 54:
		var t := rng.randf_range(0.0, TAU)
		var x := 175.0 + cos(t) * rng.randf_range(101.0, 153.0)
		var y := 101.0 + sin(t) * rng.randf_range(52.0, 87.0)
		_dot(c, x, y, rng.randf_range(.55, 1.65), Color(accent if i % 3 else base, rng.randf_range(.30, .72)))


static func _bubbles(c: Control, bubbles: Array) -> void:
	for v: Vector3 in bubbles:
		c.draw_circle(Vector2(v.x, v.y), v.z, BLUE, false, 1.0, true)
		_dot(c, v.x - .35 * v.z, v.y - .40 * v.z, v.z * .25, CREAM)


static func _leaf(c: Control, a: Vector2, b: Vector2, width: float, pigment: Color, ink: Color) -> void:
	var u := b - a
	var v := u.normalized().orthogonal() * width
	var points := PackedVector2Array()
	for i in 13:
		points.append(a.bezier_interpolate(a + u * .16 + v, a + u * .59 + v * 1.32, b, i / 12.0))
	for i in range(1, 12):
		points.append(b.bezier_interpolate(a + u * .68 - v * .55, a + u * .21 - v, a, i / 12.0))
	_fill(c, points, pigment, ink, 1.0)
	c.draw_line(a, a + u * .81 + v * .08, ink, .85, true)


static func _reef(c: Control) -> void:
	_oval(c, 153, 172, 121, 5, 0, Color(BLUE, .13))
	for v in [Vector2(38, 126), Vector2(49, 99), Vector2(63, 121), Vector2(111, 100), Vector2(139, 139)]:
		_leaf(c, Vector2(80, 170), v, 9, FOAM, BLUE)
	for v in [Vector2(310, 103), Vector2(277, 115), Vector2(321, 139), Vector2(245, 132)]:
		_leaf(c, Vector2(277, 164), v, 8, FOAM, BLUE)
	var coral := [
		[87,169, 90,130,65,114,91,60], [80,122, 80,99,49,106,50,77],
		[66,99, 65,92,71,85,67,69], [79,133, 119,130,92,81,119,74],
		[105,106, 119,105,127,93,135,87], [83,83, 94,76,102,65,102,51],
		[106,95, 107,84,99,83,99,75], [86,148, 63,139,59,129,60,117],
		[85,150, 108,147,127,125,128,116]]
	for k in 2:
		for i in coral.size():
			var col := RUST if k == 0 else Color("e69155")
			var w := (11.0 if i == 0 else 6.2) - 2.1 * k
			var branch: Array = coral[i]
			_stroke(c, branch, col, w)
			_dot(c, branch[-2], branch[-1], w * .5, col)
	for i in 8:
		_oval(c, 56 + i * 11, 168 + i % 3, 13, 7 - i % 3, -i * 3, FOAM if i % 2 else BLUE, SEA)
	# Pennant butterflyfish in profile.
	_shape(c, [230,87, 253,84,267,64,279,62, 275,77,272,99,284,116, 265,115,249,99,230,99], HONEY, SEA)
	for i in 5:
		_line(c, 246, 92, 273, 72 + i * 8, CREAM, 1.0)
	_shape(c, [176,71, 183,47,218,27,246,25, 224,41,224,59,233,79], BLUE, SEA)
	_shape(c, [178,111, 187,123,199,136,209,142, 209,130,230,114,235,106], HONEY, SEA)
	_shape(c, [144,94, 166,77,169,56,202,57, 223,58,238,81,249,90, 232,118,194,135,166,112, 156,104,154,98,144,94], CREAM, SEA, 1.8)
	_shape(c, [171,71, 181,59,198,56,211,60, 192,71,189,103,201,122, 180,125,158,99,171,71], HONEY)
	_shape(c, [183,62, 179,76,177,96,187,120, 170,115,161,84,173,70], SEA)
	_shape(c, [210,60, 219,62,224,69,228,70, 217,83,215,105,215,117, 208,120,201,123,198,121, 191,97,198,73,210,60], SEA)
	_shape(c, [187,93, 196,83,211,86,218,93, 209,94,195,109,187,93], FOAM, SEA)
	_dot(c, 173, 87, 6, CREAM)
	_dot(c, 173, 87, 4, DEEP)
	_dot(c, 172, 86, 1.5, Color.WHITE)
	_stroke(c, [146,95, 150,94,154,97,157,95], SEA)
	for i in 3:
		var x := 154 + i * 33
		var y := 154 + (i % 2) * 9
		_oval(c, x, y, 10, 3.5, -7, BLUE)
		_fill(c, PackedVector2Array([Vector2(x+7,y-1), Vector2(x+16,y-6), Vector2(x+16,y+3)]), BLUE)
		_dot(c, x-6, y, 1, CREAM)
	_bubbles(c, [Vector3(132,62,4),Vector3(146,50,6),Vector3(143,32,2.6),Vector3(287,50,3)])
	_spark(c, 56, 50, 9, HONEY)
	_spark(c, 244, 130, 7, HONEY)


static func _whale(c: Control) -> void:
	_dot(c, 113, 69, 42, Color(HONEY, .40))
	for i in 5:
		_line(c, 70, 64 + i * 6, 151, 64 + i * 6, Color(CREAM, .85), 1.4)
	for i in 4:
		var y := 145 + i * 8
		var x := 38 + i * 9
		_stroke(c, [x,y, x+48,y+10,x+80,y-14,x+127,y, x+185,y+13,x+212,y-13,312-i*8,y], Color(BLUE, .70), 1.4)
	_shape(c, [166,90, 182,81,177,60,183,61, 193,62,199,80,210,84], SEA, DEEP)
	_shape(c, [46,116, 48,85,90,68,145,78, 206,90,241,103,259,54,
		250,46,227,59,213,21, 232,34,255,20,266,44, 277,23,306,40,320,26,
		311,52,286,52,272,57, 251,114,221,130,162,142, 110,155,47,147,46,116], BLUE, DEEP, 1.8)
	_shape(c, [47,117, 65,102,114,121,162,107, 218,92,243,113,270,58,
		249,121,202,143,138,146, 88,148,48,142,47,117], SEA)
	_shape(c, [47,118, 97,123,96,148,157,127, 186,118,222,121,246,98,
		220,133,163,150,106,146, 72,144,53,138,47,118], FOAM, DEEP)
	for i in 5:
		_stroke(c, [56+i*7,121+i*2, 74+i*7,140,109+i*5,151,148+i*6,134-i], Color(SEA, .68), .95)
	_shape(c, [140,110, 168,111,187,150,217,152, 192,170,146,137,140,110], BLUE, SEA, 1.6)
	_stroke(c, [149,118, 166,139,188,149,203,153], FOAM, 2.1)
	_stroke(c, [57,99, 74,81,103,78,141,84], FOAM, 1.8)
	_dot(c, 104, 111, 4.6, DEEP)
	_dot(c, 103, 110, 1.6, CREAM)
	for i in 12:
		_dot(c, 153 + i * 6, 93 + sin(i * 2.4) * 3.0, 1.0 + (i%3) * .4, FOAM)
	_stroke(c, [114,70, 106,35,82,35,77,45], BLUE, 2)
	_stroke(c, [115,67, 121,40,139,38,147,44], BLUE, 2)
	_stroke(c, [115,63, 112,42,116,31,123,21], SEA)
	_bubbles(c, [Vector3(47,78,5),Vector3(59,63,3),Vector3(77,32,3),Vector3(170,49,3),Vector3(285,111,5),Vector3(298,96,3)])
	_spark(c, 275, 122, 9, HONEY)


static func _pearl(c: Control) -> void:
	_oval(c, 178, 170, 114, 7, 0, Color(SEA, .13))
	for k in [-1,1]:
		for i in 4:
			_leaf(c, Vector2(175 + 63*k, 157), Vector2(175 + k*(89+i*16), 88+i*19), 7.5, FOAM, BLUE)
	# Separate flutes give the two valves their scalloped edge.
	var hub := Vector2(175, 137)
	for i in 11:
		var a := (i - 5) * .212
		var tip := hub + Vector2(sin(a), -cos(a)) * (114.0 - absf(i - 5) * 3.0)
		var side := (tip - hub).normalized().orthogonal() * 19.0
		var outer := tip + (tip - hub).normalized() * 4.0
		_shape(c, [hub.x,hub.y, tip.x+side.x,tip.y+side.y,outer.x+side.x,outer.y+side.y,tip.x,tip.y,
			outer.x-side.x,outer.y-side.y,tip.x-side.x,tip.y-side.y,hub.x,hub.y], FOAM if i % 2 else Color("79b8b9"), SEA, 1.1)
		c.draw_line(hub, tip.lerp(hub, .09), CREAM, 1.7, true)
		c.draw_line(hub, tip.lerp(hub, .19) + side * .20, Color(BLUE,.7), 1.0, true)
	_shape(c, [81,125, 94,163,137,173,175,169, 216,173,255,160,269,124, 235,118,117,118,81,125], SEA, DEEP)
	_oval(c, 175, 126, 95, 26, 0, HONEY, DEEP)
	_oval(c, 175, 126, 90, 22, 0, CREAM, SEA)
	_oval(c, 175, 128, 72, 15, 0, FOAM)
	_oval(c, 175, 132, 35, 7, 0, Color(SEA,.42))
	for i in 9:
		var x := (i-4)*17
		_line(c,175+x,154-.0019*x*x,175+x*.85,166-.0018*x*x,FOAM)
	_dot(c, 175, 110, 28, SEA)
	_dot(c, 175, 110, 26.5, Color("cabcc3"))
	_dot(c, 172, 106, 23, CREAM)
	_dot(c, 164, 98, 7, Color.WHITE)
	_dot(c, 182, 102, 2.4, Color.WHITE)
	_spark(c, 195, 88, 12, HONEY)
	_spark(c, 265, 50, 10, HONEY)
	_spark(c, 65, 105, 6, HONEY)
	_bubbles(c, [Vector3(54,70,6),Vector3(65,56,3),Vector3(85,44,4),Vector3(283,76,4),Vector3(294,62,6)])


static func _stars(c: Control) -> void:
	for v in [Vector3(39,82,6), Vector3(52,137,9), Vector3(108,37,7), Vector3(193,17,4),
			Vector3(304,54,6), Vector3(284,150,8), Vector3(316,111,5), Vector3(73,47,10), Vector3(101,163,5)]:
		_spark(c, v.x, v.y, v.z, RUST if v.z > 7 else INDIGO)


static func _saturn(c: Control) -> void:
	_stars(c)
	var o := Vector2(175, 101)
	for i in 84:
		var angle := i * TAU / 84.0
		var v := o + Vector2(cos(angle) * 142, sin(angle) * 54).rotated(-.36)
		_dot(c, v.x, v.y, 1.05 if i % 4 else 1.85, Color(INK,.60))
	var ring := _ellipse(175, 101, 121, 33, -19)
	c.draw_polyline(ring, INK, 18, true)
	c.draw_polyline(ring, RUST, 14, true)
	c.draw_polyline(ring, CREAM, 2.2, true)
	_dot(c, 175, 101, 62, INK)
	_dot(c, 175, 101, 60.2, SKY)
	# Latitudes follow the same axial tilt as the orbit.
	for pair in [[-54,6,INDIGO],[-44,4,CREAM],[-38,2,INK],[-28,9,INDIGO],[-19,3,CREAM],[-3,20,INDIGO],[14,8,RUST],[21,3,CREAM],[36,15,INDIGO],[49,6,INK]]:
		var y: float = pair[0]
		var r := 59.0 - float(pair[1]) * .5
		var half := sqrt(r * r - y * y)
		var lat := PackedVector2Array()
		for i in 31:
			var t := (i - 15) / 15.0
			lat.append(o + Vector2(half * t, y + (1.0 - t*t) * 9.0).rotated(-.332))
		c.draw_polyline(lat, pair[2], pair[1], true)
	var shadow := PackedVector2Array()
	for i in 49:
		var t := PI * i / 48
		shadow.append(o + Vector2(60 * sin(t), -60 * cos(t)).rotated(.59))
	for i in 47:
		var t := PI * (47 - i) / 48
		shadow.append(o + Vector2(19 * sin(t), -60 * cos(t)).rotated(.59))
	_fill(c, shadow, Color(INK, .37))
	for spec in [[18,INK],[14,RUST],[2.2,CREAM]]:
		c.draw_polyline(_ellipse(175,101,121,33,-19,0,180), spec[1], spec[0], true)
	c.draw_polyline(_ellipse(175,101,106,23,-19,0,180), INK, 1.3, true)
	_dot(c, 78, 77, 13.4, INK)
	_dot(c, 77, 76, 11, RUST)
	_dot(c, 73, 72, 3, BLUSH)
	_dot(c, 81, 80, 2, BLUSH)
	_dot(c, 277, 121, 7, INK)
	_dot(c, 275, 119, 4.5, HONEY)
	_spark(c, 130, 65, 6, CREAM)


static func _satellite(c: Control) -> void:
	_stars(c)
	c.draw_polyline(_ellipse(176,105,142,47,17,118,320),Color(INDIGO,.55),1.1,true)
	c.draw_polyline(_ellipse(176,105,142,47,17,336,453),Color(INDIGO,.55),1.1,true)
	var center := Vector2(172, 108)
	var axis := Vector2(1.0, -.22).normalized()
	var up := axis.orthogonal()
	for k: int in [-1,1]:
		var along := axis * k
		var a := center + along * 30
		var b := center + along * 119
		c.draw_line(center, b, INK, 9, true)
		c.draw_line(center, b, HONEY, 4, true)
		a += along * 16
		_fill(c, PackedVector2Array([a-up*24, b-up*24,b+up*24,a+up*24]), INDIGO, INK, 3.0)
		for j in 6:
			c.draw_line(a.lerp(b,j*.20)-up*23,a.lerp(b,j*.20)+up*23,CREAM,1.1,true)
		for j in 3:
			c.draw_line(a+up*(j-1)*12,b+up*(j-1)*12,SKY,1.1,true)
		c.draw_line(a+up*24,b+up*24,HONEY,3.4,true)
		c.draw_line(b-up*24,b+up*24,RUST,4,true)
	_stroke(c, [158,140, 160,155,146,158,145,172], INK, 4)
	_stroke(c, [188,135, 192,149,204,147,206,161], INK, 4)
	_dot(c, 145, 172, 5,RUST)
	_dot(c, 206, 161, 5,RUST)
	_oval(c, 172, 109, 38, 34, -13, RUST, INK)
	_oval(c, 170, 104, 36, 29, -13, CREAM, INK)
	_oval(c, 172, 105, 27, 21, -13, SKY, INK)
	_oval(c, 172, 105, 23, 18, -13, INK)
	_oval(c, 164, 106, 3.0, 6.5, -9, CREAM)
	_oval(c, 180, 102, 3.0, 6.5, -9, CREAM)
	_stroke(c,[168,115, 172,117,175,116,177,112],SKY)
	_line(c,163,78,153,56,INK,6)
	_shape(c,[132,67, 149,80,173,73,180,40, 166,50,153,53,132,67], HONEY, INK)
	_oval(c,156,53,28,6,-29, CREAM, INK)
	_line(c,156,54,145,35,INK,2.4)
	_dot(c,145,35,4.4,RUST)
	for i in 3:
		c.draw_arc(Vector2(145,35),9+i*6,deg_to_rad(194),deg_to_rad(272),20, RUST,1.8,true)
	for i in 4:
		_dot(c, 165+i*7,135-i*1.4,1.45,CREAM)
	_spark(c,251,127,11,HONEY)


static func _record(c: Control) -> void:
	_stars(c)
	var center := Vector2(145,100)
	_dot(c, 149, 105, 76, Color(INK,.15))
	_dot(c, 145, 100, 76, INK)
	for i in 12:
		c.draw_arc(center, 32 + 3.65*i, 0, TAU, 96, Color(SKY,.48), 1.0, true)
	for angle in [-.82,2.32]:
		for i in 4:
			c.draw_arc(center, 35 + 10*i,angle-.31,angle+.31,22,Color(SKY,.38),9.0,true)
			c.draw_arc(center, 36 + 10*i,angle-.10,angle+.05,12,Color(CREAM,.44),6.0,true)
	_dot(c, 145, 100, 30, CREAM)
	_dot(c, 145, 100, 28, RUST)
	c.draw_arc(center,22,0,TAU,48,CREAM,1,true)
	_spark(c, 145, 100, 19, HONEY)
	_dot(c, 145, 100, 5, INK)
	_dot(c, 145, 100, 2.8, CREAM)
	_dot(c, 241, 59, 15, INK)
	_dot(c, 241, 59, 12, SKY)
	var arm := PackedVector2Array([Vector2(241,59),Vector2(241,112),Vector2(203,141)])
	c.draw_polyline(arm, INK, 9, true)
	c.draw_polyline(arm, CREAM, 5, true)
	_dot(c, 241, 59, 6, INDIGO)
	_fill(c, PackedVector2Array([Vector2(207,129),Vector2(214,139),Vector2(193,154),Vector2(185,143)]),RUST,INK,1.6)
	_line(c,193,143,205,135,CREAM,2.0)
	for i in 4:
		_stroke(c,[224,149+i*6, 258,133+i*6,284,137+i*6,311,104+i*6],Color(RUST,.54),1)
	for n: Vector3 in [Vector3(264,123,1),Vector3(292,114,1),Vector3(62,65,.70)]:
		var x := n.x
		var y := n.y
		_oval(c,x,y,n.z*9,n.z*6,-21,RUST,INK)
		_line(c,x+n.z*8,y,x+n.z*8,y-n.z*34,INK,2.4)
	_fill(c,PackedVector2Array([Vector2(271,89),Vector2(301,80),Vector2(301,87),Vector2(271,96)]),INK)
	_stroke(c,[68,42, 68,50,80,45,79,56],INK,2.0)


static func _flower(c: Control, x: float, y: float, r: float) -> void:
	for i in 5:
		var angle := -90.0 + i * 72.0
		var center := Vector2(x,y) + Vector2.from_angle(deg_to_rad(angle)) * r * .53
		_oval(c, center.x, center.y, r*.51, r*.33, angle, BLUSH if i%2 else Color("f6c5ae"), ROSE)
	_dot(c,x,y,r*.29,HONEY)
	_dot(c,x-r*.08,y-r*.08,r*.13,CREAM)


static func _chime(c: Control) -> void:
	for v in [[73,65,54,33],[84,58,101,20],[107,51,134,18],[227,38,240,12],
			[254,48,294,29],[265,52,308,56],[273,57,296,88],[220,38,241,78],[84,60,59,100]]:
		_leaf(c,Vector2(v[0],v[1]),Vector2(v[2],v[3]),9,JADE if v[0]%2 else MINT,PINE)
	_stroke(c,[31,96, 77,51,117,48,153,39, 239,19,270,68,314,61],PINE,5.5)
	_stroke(c,[31,94, 77,49,117,46,153,37, 239,17,270,66,314,59],HONEY,1.2)
	_stroke(c,[102,51, 121,60,103,82,82,87],PINE,1.7)
	_stroke(c,[255,50, 263,67,239,87,251,98],PINE,1.7)
	_flower(c,89,54,13)
	_flower(c,114,50,9)
	_flower(c,256,49,14)
	_flower(c,250,88,9)
	_line(c,174,34,174,68,PINE,1.8)
	_dot(c,174,40,4,ROSE)
	_dot(c,174,65,6,HONEY)
	_shape(c,[133,110, 136,83,148,67,174,67, 200,67,213,84,215,110,
		198,121,146,121,133,110],FOAM,PINE,1.9)
	_shape(c,[174,68, 196,67,213,85,214,107, 211,107,204,102,198,104, 198,85,190,73,174,68], JADE)
	_oval(c,174,110,41,8,0,JADE,PINE)
	_oval(c,174,111,35,4,0,PINE)
	_stroke(c,[143,97, 145,85,149,81,157,76],CREAM,3.2)
	_flower(c,181,88,11)
	_flower(c,163,94,6)
	_line(c,174,109,174,136,HONEY,1.6)
	_dot(c,174,120,6,PINE)
	_dot(c,174,119,4.8,HONEY)
	_shape(c,[166,133, 167,152,144,153,140,176, 152,177,155,178,163,181,
		167,160,189,161,185,136],BLUSH,ROSE,1.4)
	_stroke(c,[175,134, 177,151,158,157,152,170],CREAM,2.1)
	for i in 3:
		_stroke(c,[41+i*5,126+i*8, 89,111+i*8,102,148+i*8,134,131+i*8],Color(JADE,.60),1.3)
		_stroke(c,[200,136+i*7, 250,155+i*7,272,108+i*7,313-i*5,121+i*7],Color(JADE,.60),1.3)
	_spark(c,117,100,7,HONEY)
	_spark(c,228,111,8,HONEY)
	_oval(c,230,155,7,3,-22,ROSE)
	_oval(c,77,158,8,3,22,ROSE)


static func _tea(c: Control) -> void:
	_oval(c,172,161,131,8,0,Color(PINE,.14))
	for v in [Vector2(284,119),Vector2(310,125),Vector2(317,147),Vector2(245,130)]:
		_leaf(c,Vector2(268,160),v,9,MINT,PINE)
	# Handle, pouring lip, then a celadon body over both joins.
	_stroke(c,[233,86, 297,26,305,133,241,127], PINE,15)
	_stroke(c,[233,86, 297,26,305,133,241,127], MINT,11)
	_stroke(c,[246,79, 282,47,295,97,268,113], CREAM,2)
	_shape(c,[166,91, 137,110,137,62,105,76, 102,81,106,83,115,84,
		126,84,114,133,160,131],MINT,PINE,1.7)
	_stroke(c,[106,81, 93,86,88,101,87,128],HONEY,3.7)
	_stroke(c,[107,79, 92,86,86,101,85,129],CREAM,1.2)
	_oval(c,201,151,43,8,0,JADE,PINE)
	_shape(c,[169,69, 132,80,122,133,161,149, 184,157,218,157,239,149,
		278,131,264,83,230,69],MINT,PINE,2)
	_shape(c,[231,72, 269,92,265,134,235,147, 208,155,178,153,157,145,
		211,155,259,121,231,72],JADE)
	_stroke(c,[145,114, 144,100,150,88,163,85],CREAM,3.4)
	_stroke(c,[153,138, 176,148,222,148,247,136],PINE,1.1)
	_oval(c,200,71,41,8,0,HONEY,PINE)
	_shape(c,[161,70, 171,44,229,44,239,70, 221,75,175,75,161,70],JADE,PINE,1.8)
	_stroke(c,[172,64, 185,54,204,53,220,60],MINT,2)
	_oval(c,200,50,10,7,0,HONEY,PINE)
	_stroke(c,[168,131, 178,126,211,109,213,89],PINE,1.6)
	_leaf(c,Vector2(185,121),Vector2(169,104),6,JADE,PINE)
	_leaf(c,Vector2(194,115),Vector2(220,125),6,JADE,PINE)
	_flower(c,200,104,13)
	_flower(c,219,91,8)
	_flower(c,266,149,13)
	_flower(c,286,151,9)
	_oval(c,87,157,51,7,0,CREAM,PINE)
	_oval(c,87,155,36,3,0,JADE)
	_stroke(c,[58,127, 33,117,35,148,62,144],PINE,7)
	_stroke(c,[58,127, 33,117,35,148,62,144],MINT,4)
	_shape(c,[51,123, 53,161,119,168,122,123],CREAM,PINE,1.8)
	_oval(c,86.5,123,35.5,7,0,CREAM,PINE)
	_oval(c,86.5,124,30,4,0,HONEY)
	_stroke(c,[60,139, 81,148,99,148,114,139],JADE,2)
	_flower(c,86,142,7)
	for i in 3:
		var x := 55+i*13
		var y := 82-i*9
		_stroke(c,[x,112, x+14,96,x-10,y,x+2,y-13],Color(JADE,.76),1.5)
	_spark(c,147,48,7,HONEY)
	_spark(c,258,47,8,HONEY)


static func _rain(c: Control) -> void:
	var sun := Vector2(216,74)
	for i in 32:
		var radial := Vector2.from_angle(i*TAU/32.0)
		c.draw_line(sun+radial*41,sun+radial*(61 if i%2 else 51),HONEY,1.6,true)
	_dot(c,216,74,35,HONEY)
	_dot(c,216,74,32,Color("f8cd75"))
	for i in 4:
		_line(c,192,75+i*5,240,75+i*5,Color(CREAM,.8),1.2)
	_shape(c,[63,109, 44,110,41,92,65,88, 63,63,94,58,105,71,
		104,39,150,33,168,71, 190,49,227,81,216,92, 252,76,265,110,237,112,
		193,121,108,116,63,109],CREAM,PINE,1.8)
	_shape(c,[60,103, 93,97,98,89,108,91, 147,110,176,80,202,97,
		213,101,232,94,247,101, 251,124,76,116,60,103],Color(FOAM,.90))
	_stroke(c,[104,74, 117,65,128,70,133,77],JADE,1.5)
	_stroke(c,[190,102, 207,94,221,110,232,103],BLUE,1.3)
	for i in 9:
		var x := 81 + i*18
		var y := 121 + (i*13)%22
		_shape(c,[x,y, x+9,y+21,x-17,y+18,x,y],BLUE if i%3 else JADE)
		_line(c,x-1,y+6,x-3,y+10,CREAM,1.1)
		if i%2:
			_oval(c,x-5,y+31,15,2.4,0,Color(FOAM,.4),JADE)
	for side: int in [-1,1]:
		var x := 175+side*105
		for i in 5:
			var tip := Vector2(x+side*(i*18-23), 163-sin(PI*i/5)*38)
			_leaf(c,Vector2(x,174),tip,7.2,MINT if i%2 else JADE,PINE)
		_flower(c,x,154,11)
		_flower(c,x+side*19,162,8)
	for v in [Vector2(271,72), Vector2(298,61), Vector2(277,89)]:
		_stroke(c,[v.x-11,v.y-4, v.x-4,v.y-4,v.x-1,v.y,v.x,v.y+2,
			v.x+2,v.y-4,v.x+6,v.y-5,v.x+11,v.y-6],PINE,1.9)
	_spark(c,65,54,9,HONEY)
	_spark(c,92,39,5,ROSE)
