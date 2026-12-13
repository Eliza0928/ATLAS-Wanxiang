extends CanvasLayer

const ITEMS := {
	"lamp": ["暖光花灯", "Eden flower desk lamp", "灯具", "花瓣拢住一束暖光，适合放在书桌旁。", 80],
	"orb": ["云光晶球", "Eden light orb", "摆件", "把窗边的一点云光，收进掌心大小的晶球。", 120],
	"cup": ["枝间茶杯", "Eden cup", "茶具", "在枝叶间坐下，为自己留一杯茶。", 0]
}
const INITIAL := {"coins":300,"bought":[],"status":"草稿","title":"枝间茶杯","intro":"在枝叶间坐下，为自己留一杯茶。","price":60,"placed":""}
const SOURCE := "样例商品，取自已有素材"
var save_path := "user://garden_market_v001.cfg"
var data := INITIAL.duplicate(true)
var meshes := {}
var launcher := Button.new()
var backdrop := ColorRect.new()
var body := VBoxContainer.new()
var scroll := ScrollContainer.new()
var notice := Label.new()
var balance := Label.new()
var previous_mouse := Input.MOUSE_MODE_VISIBLE
var page := "集市"
var selected := "lamp"
var placed: MeshInstance3D
var preview_offer := {}
var room: Node3D

func _ready():
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	room = get_parent().eden_update
	for id in ITEMS:
		var source := room.find_child(ITEMS[id][1], true, false) as MeshInstance3D
		if source: meshes[id] = source.mesh
	add_child(launcher)
	launcher.text = "空间交易站   B"
	launcher.position = Vector2(24, 124)
	launcher.pressed.connect(open)
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color("f4efdf")
	backdrop.hide()
	var margin := MarginContainer.new()
	backdrop.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 24)
	var column := VBoxContainer.new()
	margin.add_child(column)
	column.add_theme_constant_override("separation", 12)
	var header := HBoxContainer.new()
	column.add_child(header)
	var heading := label(header,"云端花园 · 空间交易站",26)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(balance)
	style_label(balance,18)
	button(header,"返回房间",close)
	label(column,"本机交易演示   ·   模拟金币无现金价值",16)
	var tabs := HFlowContainer.new()
	column.add_child(tabs)
	for tab in ["集市","我的上架","我的收藏"]:
		button(tabs,tab,navigate.bind(tab))
	column.add_child(scroll)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(body)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",12)
	column.add_child(notice)
	style_label(notice,16)
	restore()
	place_saved()

func valid(s: Variant) -> bool:
	if not s is Dictionary: return false
	for k in INITIAL:
		if not s.has(k) or typeof(s[k]) != typeof(INITIAL[k]): return false
	if s.coins < 0 or s.price < 1 or s.price > 9999 or s.title.strip_edges().is_empty(): return false
	if s.status not in ["草稿","上架中","已下架","已售出"]: return false
	for id in s.bought:
		if id not in ["lamp","orb"] or s.bought.count(id) != 1: return false
	return s.placed in ["","cup"] or s.placed in s.bought

func restore():
	var cfg := ConfigFile.new()
	if not FileAccess.file_exists(save_path): return
	if cfg.load(save_path) == OK and cfg.has_section_key("market","state"):
		var s = cfg.get_value("market","state",null)
		if valid(s):
			data = s
			return
	notice.text = "演示存档损坏，本次已恢复初始数据。"

func commit(next: Dictionary, feedback: String) -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("market","state",next)
	if cfg.save(save_path+".tmp") != OK or DirAccess.rename_absolute(save_path+".tmp", save_path) != OK:
		notice.text = "存档写入失败，请检查可用空间后重试。"
		return false
	data = next
	notice.text = feedback
	return true

func open():
	if get_tree().paused or get_parent().world != 2 or get_parent().room_selector.visible: return
	previous_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	backdrop.show()
	launcher.hide()
	navigate("集市")

func close():
	backdrop.hide()
	launcher.show()
	get_tree().paused = false
	Input.mouse_mode = previous_mouse

func _input(e):
	if backdrop.visible and e is InputEventKey and e.keycode == KEY_ESCAPE:
		if e.pressed and not e.echo: close()
		get_viewport().set_input_as_handled()

func navigate(tab: String):
	page = tab
	preview_offer.clear()
	render()

func style_label(l: Label, size_px: int):
	l.add_theme_color_override("font_color",Color("3e4738"))
	l.add_theme_font_size_override("font_size",size_px)

func label(parent: Control, value: String, size_px: int) -> Label:
	var l := Label.new()
	l.text = value
	style_label(l,size_px)
	parent.add_child(l)
	return l

func button(parent: Control, value: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size.y = 38
	for state in ["normal","hover","pressed","disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("52684e") if state == "normal" else Color("705b43")
		box.set_corner_radius_all(7)
		box.content_margin_left = 14
		box.content_margin_right = 14
		b.add_theme_stylebox_override(state,box)
	parent.add_child(b)
	b.pressed.connect(action)
	return b

func render():
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	scroll.scroll_vertical = 0
	balance.text = "   %d 模拟金币   " % data.coins
	label(body,page,24)
	match page:
		"集市","我的收藏":
			var flow := HFlowContainer.new()
			body.add_child(flow)
			flow.add_theme_constant_override("h_separation",20)
			for id in ITEMS:
				if page == "集市" and id == "cup" and data.status != "上架中": continue
				if page == "我的收藏" and id != "cup" and id not in data.bought: continue
				var card := VBoxContainer.new()
				flow.add_child(card)
				preview(card,id,Vector2i(320,224))
				var name_label := label(card,item_title(id),20)
				name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				label(card,origin(id),14)
				if page == "集市": label(card,"%d 金币 · %s" % [price(id),status(id)],16)
				button(card,"查看物品",detail.bind(id))
		"物品详情":
			preview(body,selected,Vector2i(320,210))
			label(body,item_title(selected)+"   ·   "+ITEMS[selected][2],22)
			label(body,data.intro if selected=="cup" else ITEMS[selected][3],16).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label(body,origin(selected)+"   ·   %d 模拟金币" % price(selected),16)
			label(body,"交付至本机演示收藏。素材商业售卖授权待核对。",16).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			var buy_button := button(body,"模拟购买" if status(selected)=="可购买" else status(selected),buy.bind(selected))
			buy_button.disabled = status(selected)!="可购买"
			if selected=="cup" or selected in data.bought: button(body,"摆放到书桌",place.bind(selected))
		"我的上架": listing_form()

func origin(id: String) -> String:
	if page == "我的收藏" and id != "cup": return "模拟购买所得 · 已有素材"
	return "我的生成物品 · 演示素材" if id=="cup" else SOURCE

func item_title(id: String) -> String:
	return data.title if id=="cup" else ITEMS[id][0]

func price(id: String) -> int:
	return data.price if id=="cup" else ITEMS[id][4]

func status(id: String) -> String:
	if id=="cup": return "我的上架" if data.status=="上架中" else "本人商品"
	if id in data.bought: return "已购买"
	return "可购买" if data.coins >= price(id) else "余额不足"

func detail(id: String):
	selected = id
	navigate("物品详情")

func buy(id: String):
	if status(id)!="可购买": return
	var next := data.duplicate(true)
	next.coins -= price(id)
	next.bought.append(id)
	commit(next,"模拟购买成功，已加入我的收藏。")
	render()

func listing_form():
	label(body,"我的生成物品   ·   "+data.status,18)
	var picker := OptionButton.new()
	picker.add_item("枝间茶杯")
	body.add_child(picker)
	preview(body,"cup",Vector2i(200,130))
	if data.status=="上架中":
		label(body,"%s   ·   %d 金币" % [data.title,data.price],18)
		button(body,"下架",change_listing.bind(false))
		button(body,"模拟他人购买",change_listing.bind(true))
	elif data.status=="已售出": label(body,"模拟成交已完成，金币已到账。",18)
	elif preview_offer.is_empty():
		var title := field("商品名称",data.title,24)
		var intro := field("简短介绍",data.intro,100)
		var cost := field("模拟金币价格（1–9999）",str(data.price),5)
		button(body,"预览上架",func():
			var n := cost.text
			if title.text.strip_edges().is_empty() or intro.text.strip_edges().is_empty() or not n.is_valid_int() or n.to_int()<1 or n.to_int()>9999:
				notice.text = "请填写名称、介绍和 1–9999 之间的整数价格。"
				return
			preview_offer = {"title":title.text.strip_edges(),"intro":intro.text.strip_edges(),"price":n.to_int(),"status":"上架中"}
			render())
	else:
		label(body,"%s   ·   %d 金币" % [preview_offer.title,preview_offer.price],20)
		label(body,preview_offer.intro,16).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button(body,"确认上架",publish)
		button(body,"取消",navigate.bind("我的上架"))

func field(caption: String, value: String, limit: int) -> LineEdit:
	label(body,caption,15)
	var edit := LineEdit.new()
	edit.text = value
	edit.max_length = limit
	body.add_child(edit)
	return edit

func publish():
	if preview_offer.is_empty() or data.status not in ["草稿","已下架"]: return
	var next := data.duplicate(true)
	next.merge(preview_offer,true)
	if commit(next,"已上架，可在集市查看。"): navigate("我的上架")

func change_listing(sold: bool):
	if data.status!="上架中": return
	var next := data.duplicate(true)
	next.status = "已售出" if sold else "已下架"
	if sold: next.coins += next.price
	commit(next,"模拟成交，金币已到账。" if sold else "已下架，原件保留在收藏中。")
	render()

func model(id: String, extent: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = meshes[id]
	var bounds := m.get_aabb()
	var scale_factor := extent / bounds.size[bounds.size.max_axis_index()]
	m.scale = Vector3.ONE * scale_factor
	m.position = -Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*scale_factor
	return m

func preview(parent: Control,id: String,dimensions: Vector2i,allow_rotation := true):
	if not meshes.has(id):
		label(parent,"物品模型缺失",16)
		return
	var frame := SubViewportContainer.new()
	frame.custom_minimum_size = dimensions
	frame.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(frame)
	var v := SubViewport.new()
	v.size = dimensions
	v.own_world_3d = true
	frame.add_child(v)
	var pivot := Node3D.new()
	v.add_child(pivot)
	pivot.add_child(model(id,1.2))
	if allow_rotation and page == "物品详情":
		button(parent,"旋转预览 ↻",func(): pivot.rotate_y(PI/6))
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("e1d9c5")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.8
	var cam := Camera3D.new()
	v.add_child(cam)
	cam.environment = environment
	cam.position = Vector3(1.5,1.35,2)
	cam.look_at(Vector3(0,0.51,0))
	cam.fov = 38
	var light := DirectionalLight3D.new()
	v.add_child(light)
	light.rotation_degrees = Vector3(-45,-30,0)

func place(id: String):
	if not meshes.has(id) or (id!="cup" and id not in data.bought): return
	var next := data.duplicate(true)
	next.placed = id
	if commit(next,"已摆放在书桌前缘。"):
		place_saved()
		if backdrop.visible: close()

func place_saved():
	if not meshes.has(data.placed): return
	if is_instance_valid(placed): placed.free()
	placed = model(data.placed,0.22)
	room.add_child(placed)
	placed.position += Vector3(2.40,0.80,-1.32)
