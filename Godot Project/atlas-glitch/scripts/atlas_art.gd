extends RefCounted

const ACCENTS := [Color("77f0ef"), Color("ffd397"), Color("c6ef97")]
const GOLD := Color("ffda9b")
const PAPER := Color("f3f8fa")
const MUTED := Color("a9c1d2")

static func write(c: Control, pos: Vector2, message: String, size: int, ink: Color, width := -1, align := HORIZONTAL_ALIGNMENT_LEFT):
	c.draw_string(ThemeDB.fallback_font, pos, message, align, width, size, ink)

static func box(c: Control, rect: Rect2, tint: Color, radius: int, stroke := Color.TRANSPARENT, weight := 1):
	var style := StyleBoxFlat.new()
	style.bg_color = tint
	style.set_corner_radius_all(radius)
	if stroke.a > 0:
		style.set_border_width_all(weight)
		style.border_color = stroke
	c.draw_style_box(style, rect)

static func star(c: Control, point: Vector2, radius: float, tint: Color):
	var tips := PackedVector2Array()
	for i in 8:
		tips.append(point + Vector2.from_angle(i * PI / 4) * (radius if i % 2 == 0 else radius * .29))
	c.draw_colored_polygon(tips, tint)

# Three elliptical orbits form a single seal. Each visited world lights its own ring.
static func seal(c: Control, center: Vector2, r: float, lit: Array, phase := 0.0):
	var full := not lit.has(false)
	var ink := GOLD if full else Color("628098")
	c.draw_circle(center, r, Color("0b1b2e"))
	c.draw_arc(center, r, 0, TAU, 96, ink, 1.4, true)
	for j in 36:
		var radial := Vector2.from_angle(j * TAU / 36)
		c.draw_line(center + radial*r*.89, center + radial*r*.95, Color(ink,.65), 1.0, true)
	for i in 3:
		var shade: Color = ACCENTS[i] if lit[i] else Color("405970")
		var path := PackedVector2Array()
		for j in 65:
			var a := j * TAU / 64
			path.append(center + Vector2(cos(a)*.8,sin(a)*.34).rotated(i*PI/3 + phase)*r)
		c.draw_polyline(path, shade, maxf(1.,r*.036), true)
		c.draw_circle(path[0],r*.072,shade,true,-1.,true)
	star(c, center, r*.29, GOLD if full else PAPER)

static func sky(c: Control, dim: bool):
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("05101ded") if dim else Color("05101d"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1213
	for i in 158:
		var point := Vector2(rng.randf(),rng.randf()) * c.size
		var shade := Color(.68,.87,1.,rng.randf_range(.12,.55))
		if i % 17 == 0: star(c,point,3.6,shade)
		else: c.draw_circle(point,rng.randf_range(.45,1.35),shade)
