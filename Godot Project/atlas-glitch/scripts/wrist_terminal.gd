extends CanvasLayer

const ART = [
	preload("res://ui/atlas_wrist_abyss_v002.png"),
	preload("res://ui/atlas_wrist_orbit_v002.png"),
	preload("res://ui/atlas_wrist_eden_v002.png"),
]
const COLORS = [Color("#74f3de"), Color("#ffbe69"), Color("#e4d9a6")]
const ROOMS = ["深海共生舱", "轨道观星站", "云端花园"]
const FRAME := Vector2(1280, 720)
@onready var game = get_parent()
var canvas := Control.new()
var stage := Control.new()
var projection := Control.new()
var hand := Polygon2D.new()
var guide := Label.new()
var globe := preload("res://scripts/community_globe.gd").new()
const ROOM_INTROS := [
	"景观窗外是鱼群和鲸影。舱内注水后可以自由游动，在研究桌邀请海洋访客。",
	"在轨道上俯瞰地球。穿上磁力靴沿舱壁行走，进入驾驶舱清理陨石。",
	"云层之上的空中花园。切换天气，在交易站挑选藏品，摆到书桌上。"
]
var title := Label.new()
var detail := Label.new()
var primary := Button.new()
var secondary := Button.new()
var balance := Label.new()
var preview_tier := 0
var weapon_buttons: Array[Button] = []
var weapon_icons: Array[TextureRect] = []
var weapon_labels: Array[Label] = []
var garden_cards := VBoxContainer.new()
var garden_labels := {}
var garden_buttons := {}
var garden_item := "cup"
var garden_weather := Button.new()
var hourglass := Button.new()
var garden_paper := _surface("eee7d5",26,10)
var garden_tile := _surface("fff9e9",20,4)
var garden_mount := _surface("52694e",16,3)
var equipment := Control.new()
var tabs: Array[Button] = []
var illustration := Polygon2D.new()
var sweep := Line2D.new()
var active := false
var community := false
var confirming := false
var records := 0
var star_chart := false
var guiding := false
var saved_mouse: Input.MouseMode
var hidden_layers: Array[CanvasLayer] = []
var opening: Tween
var orbit_paper := StyleBoxFlat.new()
var orbit_tile := StyleBoxFlat.new()
var orbit_mount := StyleBoxFlat.new()
var phase := 0.0

func _ready():
	orbit_paper = _surface("ccd4dc",26,12)
	orbit_tile = _surface("edf1f4",20,6)
	orbit_mount = _surface("283440",18,5)
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 55
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(stage)
	stage.size = FRAME
	canvas.resized.connect(_fit)
	_fit()
	var shade := ColorRect.new()
	shade.color = Color(.008,.018,.035,.78)
	canvas.add_child(shade)
	canvas.move_child(shade,0)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(hand)
	hand.texture = ART[0]
	var outline := PackedVector2Array([Vector2(0,819),Vector2(112,747),Vector2(151,707),Vector2(229,671),Vector2(279,675),Vector2(338,658),Vector2(396,663),Vector2(452,682),Vector2(490,706),Vector2(508,743),Vector2(497,782),Vector2(472,787),Vector2(447,812),Vector2(405,797),Vector2(381,825),Vector2(324,820),Vector2(279,835),Vector2(224,867),Vector2(170,890),Vector2(98,941),Vector2(0,941)])
	hand.uv = outline
	hand.polygon = outline
	hand.scale = FRAME / Vector2(1672,941)
	stage.add_child(projection)
	projection.size = FRAME
	projection.mouse_filter = Control.MOUSE_FILTER_IGNORE
	projection.pivot_offset = Vector2(180,555)
	projection.draw.connect(_draw_projection)
	projection.add_child(illustration)
	projection.add_child(sweep)
	sweep.position = Vector2(455,387)
	sweep.points = PackedVector2Array([Vector2.ZERO,Vector2(201,0)])
	sweep.width = 2
	sweep.default_color = Color(.54,1.,.87,.5)
	_place(balance,Vector2(929,68),Vector2(270,52))
	balance.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	balance.add_theme_font_size_override("font_size",24)
	balance.modulate = Color("#ffce7a")
	_place(equipment,Vector2(280,213),Vector2(350,350))
	equipment.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var previews := [preload("res://ui/orbit_pulse_v001.png"),preload("res://ui/orbit_ion_v001.png"),preload("res://ui/orbit_corona_v001.png")]
	var grayscale := preload("res://shaders/locked_equipment.gdshader")
	var selection := ButtonGroup.new()
	var resting_card := _surface("30445485",18,2)
	var hovered_card := _surface("496477da",18,4)
	var selected_card := _surface("354f65ec",18,5)
	selected_card.set_border_width_all(2)
	selected_card.border_color = Color("#b9e5ff")
	for i in previews.size():
		var background := Button.new()
		background.position = Vector2(-30,127*i-9)
		background.size = Vector2(397,119)
		background.toggle_mode = true
		background.button_group = selection
		background.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		background.add_theme_stylebox_override("normal",resting_card)
		background.add_theme_stylebox_override("hover",hovered_card)
		background.add_theme_stylebox_override("pressed",selected_card)
		background.add_theme_stylebox_override("hover_pressed",selected_card)
		background.pressed.connect(_select_weapon.bind(i))
		weapon_buttons.append(background)
		equipment.add_child(background)
		var card := TextureRect.new()
		card.texture = previews[i]
		var tint := ShaderMaterial.new()
		tint.shader = grayscale
		card.material = tint
		weapon_icons.append(card)
		card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		card.position = Vector2(-4,127*i)
		card.size = Vector2(350,78)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		equipment.add_child(card)
		var caption := Label.new()
		weapon_labels.append(caption)
		caption.position = Vector2(-4,127*i+76)
		caption.size.x = 350
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.modulate = Color.WHITE
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption.add_theme_constant_override("outline_size",2)
		caption.add_theme_color_override("font_outline_color",Color("#354656"))
		equipment.add_child(caption)
	_place(garden_cards,Vector2(249,203),Vector2(398,368))
	garden_cards.add_theme_constant_override("separation",12)
	_place(garden_weather,Vector2(717,153),Vector2(325,43))
	garden_weather.pressed.connect(func(): game.eden_update.weather.cycle(); _refresh())
	_place(globe,Vector2(271,205),Vector2(358,358))
	globe.selected.connect(_select_residence)
	_place(title, Vector2(715,237),Vector2(370,50))
	title.add_theme_font_size_override("font_size",34)
	_place(detail,Vector2(718,312),Vector2(345,120))
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_font_size_override("font_size",21)
	for i in 2:
		var tab := Button.new()
		_place(tab,Vector2(363+i*258,68),Vector2(248,52))
		tab.text = ["我的房间","社区与交易"][i]
		tab.pressed.connect(_page.bind(i==1))
		tabs.append(tab)
	_place(primary,Vector2(716,447),Vector2(326,56))
	primary.pressed.connect(_act)
	_place(secondary,Vector2(716,518),Vector2(326,44))
	secondary.pressed.connect(_secondary)
	_place(hourglass,Vector2(470,630),Vector2(340,46))
	hourglass.add_theme_stylebox_override("normal",_surface("18372f",14,3))
	hourglass.add_theme_stylebox_override("hover",_surface("2e584a",14,3))
	hourglass.add_theme_color_override("font_color", Color("c5ff94"))
	hourglass.pressed.connect(func():
		close()
		game.use_hourglass()
	)
	var close_button := Button.new()
	_place(close_button,Vector2(1050,630),Vector2(145,43))
	close_button.text = "T   收起"
	close_button.pressed.connect(close)
	var resident_hub := Button.new()
	_place(resident_hub, Vector2(821,630), Vector2(216,43))
	resident_hub.text = "O   造物与邻里"
	resident_hub.pressed.connect(_open_residents)
	canvas.hide()
	add_child(guide)
	guide.add_theme_constant_override("outline_size",6)
	guide.hide()
	game.abyss_update.feeder_used.connect(_observed)
	var save := ConfigFile.new()
	if save.load(game.wrist_save_path) == OK:
		records = maxi(0,int(save.get_value("resident","records",0)))
		star_chart = save.get_value("resident","star_chart",false)

func _place(control: Control, pos: Vector2, extent: Vector2):
	projection.add_child(control)
	control.position = pos
	control.size = extent
	if control is Button:
		control.add_theme_font_size_override("font_size",20)

func _fit():
	var factor := minf(canvas.size.x/FRAME.x,canvas.size.y/FRAME.y)
	stage.scale = Vector2.ONE * factor
	stage.position = (canvas.size-FRAME*factor)*.5

func _surface(tint: String, radius: int, depth: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(tint)
	style.set_corner_radius_all(radius)
	style.set_border_width_all(1)
	style.border_color = style.bg_color.lightened(.27)
	style.shadow_color = Color(.04,.07,.11,.21)
	style.shadow_size = depth
	style.shadow_offset = Vector2(0,depth*.66)
	return style

func _build_garden_cards():
	var market = game.garden_market
	var group := ButtonGroup.new()
	for id in ["cup","lamp","orb"]:
		var card := Button.new()
		card.custom_minimum_size.y = 113
		card.toggle_mode = true
		card.button_group = group
		card.add_theme_stylebox_override("normal",garden_tile)
		card.add_theme_stylebox_override("hover",_surface("e2e9d4",16,4))
		card.add_theme_stylebox_override("pressed",_surface("cbd9bb",16,4))
		card.add_theme_stylebox_override("hover_pressed",_surface("cbd9bb",16,4))
		garden_cards.add_child(card)
		var art := Control.new()
		card.add_child(art)
		art.position = Vector2(12,9)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		market.preview(art,id,Vector2i(130,95),false)
		var caption := Label.new()
		card.add_child(caption)
		caption.position = Vector2(158,24)
		caption.add_theme_font_size_override("font_size",20)
		caption.modulate = Color("#394b37")
		garden_labels[id] = caption
		garden_buttons[id] = card
		card.pressed.connect(func(): garden_item = id; _refresh())

func _garden_status(id: String) -> String:
	var data: Dictionary = game.garden_market.data
	if data.placed == id: return "展示中"
	if id == "cup" or id in data.bought: return "已收藏"
	return "%d 模拟金币" % game.garden_market.price(id)

func _terminal_buttons():
	for button in [tabs[0],tabs[1],primary,secondary]:
		for state in ["normal","hover","pressed","disabled","focus"]:
			button.remove_theme_stylebox_override(state)
		for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_disabled_color"]:
			button.remove_theme_color_override(state)
		button.modulate = Color.WHITE
		var selected: bool = button == primary or button == tabs[int(community)]
		var mount := garden_mount if game.world == 2 else orbit_mount
		var tile := garden_tile if game.world == 2 else orbit_tile
		button.add_theme_stylebox_override("normal",mount if selected else tile)
		button.add_theme_stylebox_override("hover",_surface("526477",16,3))
		button.add_theme_stylebox_override("pressed",mount)
		button.add_theme_stylebox_override("disabled",_surface("cdd5dc",16,0))
		var focus_box := _surface("647a90",16,0)
		focus_box.draw_center = false
		focus_box.set_border_width_all(2)
		button.add_theme_stylebox_override("focus",focus_box)
		var fg := Color.WHITE if selected else Color("#273542")
		button.add_theme_color_override("font_color",fg)
		button.add_theme_color_override("font_focus_color",fg)
		button.add_theme_color_override("font_hover_color",Color.WHITE)
		button.add_theme_color_override("font_pressed_color",Color.WHITE)
		button.add_theme_color_override("font_disabled_color",Color("#445360"))

func _draw_projection():
	if game.world == 2:
		projection.draw_style_box(garden_paper,Rect2(208,38,980,580))
		projection.draw_string(ThemeDB.fallback_font,Vector2(243,101),"ATLAS",HORIZONTAL_ALIGNMENT_LEFT,-1,25,Color("#596d50"))
		projection.draw_line(Vector2(249,141),Vector2(1147,141),Color("#c6bea9"),1)
		projection.draw_string(ThemeDB.fallback_font,Vector2(249,181),("社区房间" if community else "云端花园  /  本机交易演示"),HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color("#52654d"))
		projection.draw_style_box(garden_tile,Rect2(680,203,408,380))
		return
	projection.draw_style_box(orbit_paper,Rect2(208,38,910,580))
	projection.draw_string(ThemeDB.fallback_font,Vector2(237,99),"ATLAS",HORIZONTAL_ALIGNMENT_LEFT,-1,27,Color("#293745"))
	projection.draw_line(Vector2(238,148),Vector2(1084,148),Color("#a5b1be"),1)
	var station := "ABYSS   /   深海共生舱" if game.world == 0 else "ORBIT   /   轨道观星站"
	projection.draw_string(ThemeDB.fallback_font,Vector2(250,185),("社区房间" if community else station),HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("#435564"))
	projection.draw_style_box(orbit_tile,Rect2(680,204,403,380))

func _art():
	var source := [Vector2(845,470),Vector2(841,400),Vector2(1490,180)][game.world] as Vector2
	var radius: float = [325.,264.,145.][game.world]
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 96:
		var a := TAU*i/96
		var direction := Vector2.from_angle(a)
		var length_scale := 1.0 if game.world != 2 else .62+.38*absf(direction.x)
		points.append(Vector2(455,387)+direction*202*length_scale)
		if community:
			uv.append(Vector2(1020,413)+direction*127)
		else:
			uv.append(source+direction*radius)
	illustration.texture = ART[2] if community else ART[game.world]
	illustration.polygon = points
	illustration.uv = uv

func _open_residents():
	close()
	game.residents.open_studio()

func _input(event):
	if get_tree().paused and not active: return
	if active and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_O:
		_open_residents()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.keycode == KEY_T:
		if event.pressed and not event.echo:
			if active: close()
			else: open()
		get_viewport().set_input_as_handled()
	elif active and event is InputEventKey and event.keycode == KEY_ESCAPE:
		if event.pressed: close()
		get_viewport().set_input_as_handled()

func open():
	if active or get_tree().paused: return
	if game.room_selector.visible: game.room_selector.close()
	game.room_selector.down = false
	game.abyss_update.close_book_for_room()
	active = true
	saved_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for node in game.find_children("*","CanvasLayer",true,false):
		if node != self and node.visible:
			hidden_layers.append(node)
			node.hide()
	get_tree().paused = true
	guide.hide()
	canvas.show()
	preview_tier = game.orbit_cleanup.equipped
	_page(false)
	projection.queue_redraw()
	if opening: opening.kill()
	projection.scale = Vector2(.07,.04)
	projection.modulate.a = .1
	hand.position.y = 108
	opening = create_tween().set_parallel()
	opening.tween_property(hand,"position:y",0.,.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	opening.tween_property(projection,"scale",Vector2.ONE,.38).set_delay(.07).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	opening.tween_property(projection,"modulate:a",1.,.26).set_delay(.08)
	primary.grab_focus()

func close():
	if not active: return
	active = false
	canvas.hide()
	for node in hidden_layers:
		if is_instance_valid(node): node.show()
	hidden_layers.clear()
	Input.mouse_mode = saved_mouse
	get_tree().paused = false

func _exit_tree():
	if active: close()

func _page(shared: bool):
	if shared and not community: globe.current = game.world
	community = shared
	globe.visible = shared
	for site in globe.sites: site.queue_redraw()
	sweep.visible = game.world == 0 and not shared
	confirming = false
	_art()
	_refresh()

func _select_residence(_room: int):
	confirming = false
	_refresh()

func _select_weapon(index: int):
	preview_tier = index
	_refresh()

func _refresh():
	var ink: Color = COLORS[game.world]
	for i in tabs.size():
		tabs[i].modulate = ink if (i==1)==community else Color.WHITE
	primary.modulate = ink
	_terminal_buttons()
	var station: bool = game.world != 2
	title.modulate = Color("#1c2935") if station else Color.WHITE
	detail.modulate = Color("#364956") if station else Color.WHITE
	balance.modulate = Color("#293a49") if station else Color("#ffce7a")
	hourglass.visible = not community
	hourglass.disabled = game.seated or game.resting
	hourglass.text = "荧光沙漏    /    " + game.glass_action()
	secondary.hide()
	var cleanup = game.orbit_cleanup
	balance.text = "金币  %d" % cleanup.coins
	if game.world == 0:
		balance.text = "手记金币  %d" % game.abyss_update.journal.coins
	equipment.visible = game.world == 1 and not community
	garden_cards.visible = game.world == 2 and not community
	garden_weather.visible = garden_cards.visible
	if game.world == 2:
		balance.text = "%d 模拟金币" % game.garden_market.data.coins
		title.modulate = Color("#3c4b36")
		detail.modulate = Color("#515645")
		balance.modulate = Color("#73552f")
	illustration.visible = not community and not equipment.visible and not garden_cards.visible
	primary.disabled = false
	if community:
		title.text = ROOMS[globe.current]
		detail.text = ROOM_INTROS[globe.current] + "\n观察记录 %d  ·  1 份可换星图" % records
		primary.text = "确认交换" if confirming else "查看交换"
		primary.disabled = records == 0 or star_chart
		if star_chart: primary.text = "已交换 · 星图已收藏"
		elif records == 0: primary.text = "在深海投喂获取记录"
		if confirming:
			secondary.text = "取消"
			secondary.show()
		elif game.world == 2:
			secondary.text = "空间交易站"
			secondary.show()
		return
	title.text = ROOMS[game.world]
	match game.world:
		0:
			detail.text = "生态照料\n在投喂点观察鱼群，留下观察记录。"
			primary.text = "定位投喂点"
			secondary.text = "海洋图鉴"
			secondary.show()
		1:
			title.text = "陨石清理装备"
			for i in weapon_icons.size():
				var locked: bool = i > cleanup.tier
				weapon_icons[i].material.set_shader_parameter("locked",locked)
				var state := "未解锁" if locked else ("已装备" if i==cleanup.equipped else "已解锁")
				weapon_labels[i].text = "%s   /   %s   ·   %s" % [["I","II","III"][i],cleanup.WEAPONS[i],state]
			weapon_buttons[preview_tier].button_pressed = true
			title.text = cleanup.WEAPONS[preview_tier]
			var descriptions := ["第一发击裂陨石，再次命中同一颗即可击碎。","高能脉冲一击即可击碎完整陨石。","直击粉碎目标，爆炸震裂周围陨石，并击碎已有裂纹的陨石。"]
			detail.text = "%s\n每击碎一颗 +%d 金币" % [descriptions[preview_tier],cleanup.COINS_PER_TARGET]
			primary.disabled = true
			if preview_tier == cleanup.equipped: primary.text = "已装备"
			elif preview_tier <= cleanup.tier:
				primary.text = "装备"+title.text
				primary.disabled = false
			elif preview_tier == cleanup.tier+1:
				var price: int = cleanup.PRICES[preview_tier]
				primary.text = "解锁并装备 · %d 金币" % price
				primary.disabled = cleanup.coins < price
				if primary.disabled: primary.text += "（差 %d）" % (price-cleanup.coins)
			else: primary.text = "需先解锁"+str(cleanup.WEAPONS[preview_tier-1])
			secondary.text = "恢复舱内照明" if game.dim else "舱内照明 · 切至节能"
			secondary.show()
		2:
			var market = game.garden_market
			if garden_buttons.is_empty(): _build_garden_cards()
			for id in garden_labels:
				garden_labels[id].text = market.ITEMS[id][0]+"\n"+_garden_status(id)
			garden_buttons[garden_item].button_pressed = true
			title.text = market.ITEMS[garden_item][0]
			detail.text = market.ITEMS[garden_item][3]+"\n书桌陈列 · "+_garden_status(garden_item)
			var owned: bool = garden_item == "cup" or garden_item in market.data.bought
			primary.text = "摆放到书桌" if owned else "模拟购买 · "+_garden_status(garden_item)
			if market.data.placed == garden_item:
				primary.text = "正在书桌展示"
				primary.disabled = true
			elif not owned and market.status(garden_item)=="余额不足":
				primary.text = "模拟金币不足"
				primary.disabled = true
			garden_weather.text = "天气 · "+str(game.eden_update.weather.TITLES[game.eden_update.weather.mode])+"   切换"
			secondary.text = "空间交易站"
			secondary.show()
	if star_chart: detail.text += "\n已收藏 · 居民星图"

func _act():
	if community:
		if star_chart or records < 1: return
		if not confirming:
			confirming = true
		elif _save(records-1,true):
			confirming = false
		else:
			detail.text = "交换保存失败，请重试。"
			return
	elif game.world == 0:
		guiding = true
		close()
		return
	elif game.world == 1:
		var cleanup = game.orbit_cleanup
		var ok: bool = cleanup.equip(preview_tier) if preview_tier <= cleanup.tier else (preview_tier == cleanup.tier+1 and cleanup.purchase_upgrade())
		if not ok:
			detail.text = "升级未完成，请检查余额与存档。"
			return
	else:
		var market = game.garden_market
		if garden_item == "cup" or garden_item in market.data.bought:
			market.place(garden_item)
		else:
			market.buy(garden_item)
		_refresh()
		detail.text += "\n"+market.notice.text
		return
	_refresh()

func _secondary():
	if game.world == 2 and not confirming:
		close()
		game.garden_market.open()
	elif community: _page(true)
	elif game.world == 1:
		game.dim = not game.dim
		game.animate(0.)
		_refresh()
	else:
		close()
		game.abyss_update.toggle_book()

func _save(count: int, chart: bool) -> bool:
	var state := ConfigFile.new()
	state.set_value("resident","records",count)
	state.set_value("resident","star_chart",chart)
	var path: String = game.wrist_save_path
	if state.save(path+".tmp") != OK: return false
	if DirAccess.rename_absolute(path+".tmp",path) != OK: return false
	records = count
	star_chart = chart
	return true

func _observed():
	if game.world != 0: return
	clear_guide()
	if _save(records+1,star_chart): game.info("投喂完成 · 获得观察记录")
	else: game.info("观察记录保存失败")

func clear_guide():
	guiding = false
	guide.hide()

func _process(delta):
	if active:
		phase = fmod(phase + delta*.85,TAU)
		sweep.rotation = phase
		projection.queue_redraw()
	if not guiding or active or game.world != 0: return
	var target: Vector3 = game.abyss_update.feeder.global_position
	var viewport_size := get_viewport().get_visible_rect().size
	var screen: Vector2 = game.camera.unproject_position(target)
	var in_view: bool = not game.camera.is_position_behind(target) and Rect2(Vector2.ZERO,viewport_size).has_point(screen)
	guide.text = ("%s  ·  %.1f m" % ["投喂点" if in_view else "转身寻找投喂点",game.player.global_position.distance_to(target)])
	guide.reset_size()
	guide.position = screen.clamp(Vector2.ZERO,(viewport_size-guide.size).max(Vector2.ZERO)) if in_view else Vector2(viewport_size.x*.4,viewport_size.y*.22)
	guide.visible = not game.room_selector.visible and not game.abyss_update.menu_open()
