extends Control
## Draw the same entry as the interactive reader onto the original curved pages.
## Both copies share a single mipmapped impression. No live render target remains.
const Notes = preload("res://scripts/atlas_field_notes.gd")
const Plates = preload("res://scripts/atlas_journal_plates.gd")
const Paint = preload("res://shaders/atlas_eden_pages.gdshader")
const PAGE := Vector2i(1536,1024)
const INK := Color("314637")
const RED := Color("a3473a")
var regular := SystemFont.new()
var heading := SystemFont.new()
var targets: Array[MeshInstance3D] = []


static func install(game) -> void:
	var garden: Node3D = game.eden_update.room
	if garden.has_meta("eden_book_setup"):
		return
	garden.set_meta("eden_book_setup",true)
	# Face the reader and bring the sofa copy clear of both cushions.
	var sofa := garden.find_child("Eden open book",true,false) as MeshInstance3D
	if sofa:
		sofa.basis = Basis(Vector3.UP, PI * .5) * sofa.basis.scaled(Vector3.ONE * .89)
		sofa.position += Vector3(0.,-.005,.14)
	if DisplayServer.get_name() == "headless":
		return
	var copies: Array[MeshInstance3D] = []
	for label in ["Eden desk book","Eden open book"]:
		var book := garden.find_child(label,true,false) as MeshInstance3D
		if not book or not book.mesh or book.has_meta("eden_illustrated"):
			continue
		var paper := book.get_active_material(0) as BaseMaterial3D
		if paper and paper.albedo_texture:
			copies.append(book)
	if copies.is_empty():
		return
	var press := SubViewport.new()
	press.name = "JournalPress"
	press.disable_3d = true
	press.gui_disable_input = true
	press.size = PAGE
	press.render_target_update_mode = SubViewport.UPDATE_ONCE
	garden.add_child(press)
	var layout := new()
	layout.targets = copies
	layout.size = Vector2(PAGE)
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	press.add_child(layout)
	RenderingServer.frame_post_draw.connect(layout._transfer,CONNECT_ONE_SHOT)


func _transfer() -> void:
	var press := get_parent() as SubViewport
	var scan := press.get_texture().get_image()
	press.queue_free()
	if not scan or scan.is_empty():
		return
	scan.generate_mipmaps()
	var impression := ImageTexture.create_from_image(scan)
	for copy in targets:
		if not is_instance_valid(copy):
			continue
		var source := copy.get_active_material(0) as BaseMaterial3D
		if not source:
			continue
		var paint := ShaderMaterial.new()
		paint.shader = Paint
		paint.set_shader_parameter("original",source.albedo_texture)
		paint.set_shader_parameter("print_map",impression)
		copy.material_override = paint
		copy.set_meta("eden_illustrated",true)


func _draw() -> void:
	var entry: Array = Notes.ENTRIES[2][0]
	regular.font_names = PackedStringArray(["KaiTi","Kaiti SC","Microsoft YaHei UI","Noto Sans CJK SC"])
	heading.font_names = regular.font_names
	heading.font_weight = 700
	draw_rect(Rect2(Vector2.ZERO,size),Color.WHITE)
	# Finely speckled fibres, reproducible without touching the room RNG.
	var grain := RandomNumberGenerator.new()
	grain.seed = 121421
	for i in 1100:
		var p := Vector2(grain.randf()*size.x,grain.randf()*size.y)
		draw_line(p,p+Vector2(grain.randf_range(1.,5.),.6),Color("956b3b29"),1.5)
	draw_string(heading,Vector2(50,127),entry[0],HORIZONTAL_ALIGNMENT_LEFT,620,87,INK)
	draw_string(regular,Vector2(55,193),entry[1],HORIZONTAL_ALIGNMENT_LEFT,620,36,RED)
	draw_line(Vector2(53,217),Vector2(694,217),Color("ae7355"),4.,true)
	var rows := str(entry[2]).split("\n")
	var y := 306.
	for row in rows:
		if row.is_empty():
			y += 44.
			continue
		draw_line(Vector2(49,y+16),Vector2(689,y+16),Color("96a693"),2.5,true)
		draw_string(regular,Vector2(53,y),row,HORIZONTAL_ALIGNMENT_LEFT,649,42,INK)
		y += 87.
	# A pressed sprig and Miu's initial at the bottom of the ruled page.
	Plates._stroke(self,[44,973, 147,933,164,893,286,925],INK,5.)
	Plates._leaf(self,Vector2(113,940),Vector2(46,855),29.,Plates.JADE,INK)
	Plates._leaf(self,Vector2(149,926),Vector2(272,973),31.,Plates.MINT,INK)
	Plates._leaf(self,Vector2(207,915),Vector2(248,831),22.,Plates.JADE,INK)
	Plates._flower(self,159,901,48.)
	draw_set_transform(Vector2(480,949),-.15)
	draw_string(heading,Vector2.ZERO,"Miu",HORIZONTAL_ALIGNMENT_LEFT,220,91,RED)
	draw_set_transform(Vector2(793,138),0.,Vector2(2.05,3.15))
	Plates.draw_plate(self,2,0)
	draw_set_transform(Vector2.ZERO)
	draw_string(heading,Vector2(800,849),entry[3],HORIZONTAL_ALIGNMENT_CENTER,700,67,INK)
	draw_string(regular,Vector2(800,929),entry[4],HORIZONTAL_ALIGNMENT_CENTER,700,38,RED)
	draw_colored_polygon(PackedVector2Array([Vector2(1354,0),Vector2(1423,0),Vector2(1423,184),Vector2(1389,150),Vector2(1354,184)]),RED)
