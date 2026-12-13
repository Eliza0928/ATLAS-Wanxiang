extends "res://scripts/atlas_ui.gd"
## The same terminal is available from a desk or as a portable overlay.
signal dismissed
signal travel(who: int)
signal locate(spot: int)
signal start_task
signal notice(message: String)
signal furniture_changed
signal view_room

const Preview = preload("res://scripts/atlas_preview.gd")
const Ledger = preload("res://scripts/atlas_ledger.gd")
const Residence = preload("res://scripts/atlas_residence.gd")
const Objects = preload("res://scripts/atlas_objects.gd")
const PEOPLE := Ledger.PEOPLE
const MENU := ["我的居所", "造物工作室", "我的收藏", "万象交易所", "邻里拜访", "钱包与来信"]
const TASK_NAMES := ["追踪鱼群", "清理陨石", "收集露水"]
enum Page { HOME, CREATE, COLLECTION, MARKET, NEIGHBORS, WALLET }

var ledger: Ledger
var factory: Objects
var residence
var page := Page.CREATE
var selected := -1
var board: Panel
var content: Control
var _modal: Control
var _balance: Label
var _task_button: Button
var _account_tab := 0
var _kind := 0
var _tint := 0
var _description := ""
var _custom_name := ""
var _level_text: Label
var _pending_refresh := false

func setup(bank: Ledger, models: Objects, place) -> void:
	ledger = bank
	factory = models
	residence = place
	var dim := ColorRect.new()
	dim.color = Color("02121b99")
	add_child(dim)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	board = pane(self, 0, 0, 1100, 618, SHEET, 20, LINE)
	resized.connect(_fit)
	_fit()

func _fit() -> void:
	if not board: return
	var ratio := minf(size.x / 1140.0, size.y / 716.0)
	board.scale = Vector2.ONE * ratio
	board.position = (size - board.size * ratio) * 0.5

func minute_changed() -> void:
	if visible:
		_level_text.text = PEOPLE[ledger.active].name + "    Lv." + str(ledger.level(ledger.active))
		_pending_refresh = page in [Page.HOME, Page.WALLET, Page.CREATE]

func _process(_delta: float) -> void:
	if not visible: return
	if _pending_refresh and not is_instance_valid(_modal) and not get_viewport().gui_get_focus_owner() is LineEdit:
		open(page, selected)
		return
	if is_instance_valid(_balance):
		_balance.text = "%d  居民金币" % ledger.profiles[ledger.active].coins
	if is_instance_valid(_task_button):
		var wait := ledger.task_wait()
		_task_button.disabled = wait != 0
		if wait == -1:
			_task_button.text = "今日任务已完成"
		elif wait > 0:
			_task_button.text = "%d 秒后可再玩" % wait
		else:
			_task_button.text = TASK_NAMES[ledger.active] + "    +15 金币"

func open(next: int, item_id := -1) -> void:
	show()
	clear_children(board)
	_modal = null
	_task_button = null
	_pending_refresh = false
	page = next
	selected = item_id
	var side := pane(board, 1, 1, 194, 616, INK, 19)
	label(side, "ATLAS", 24, 19, 156, 40, 28, TEXT, true)
	label(side, "万象居所    /    本地试玩", 25, 59, 168, 22, 12, MUTED)
	for idx in MENU.size():
		var b := button(side, MENU[idx], 16, 107 + idx * 54, 162, 44, open.bind(idx), idx == page, 16)
		if idx != page:
			b.add_theme_stylebox_override("normal", box(Color.TRANSPARENT))
			b.add_theme_color_override("font_color", MUTED)
	pane(side, 23, 451, 148, 1, LINE, 0)
	var me: Dictionary = PEOPLE[ledger.active]
	_level_text = label(side, me.name + "    Lv." + str(ledger.level(ledger.active)), 25, 465, 149, 30, 18, TEXT, true)
	label(side, me.room, 25, 498, 150, 24, 14, MUTED)
	button(side, "切换居民", 20, 542, 154, 43, _switch_menu)
	label(board, MENU[page], 225, 26, 270, 44, 27, TEXT, true)
	if residence.who != ledger.active:
		button(board, "回到自己家", 551, 28, 141, 40, _own_home)
	_balance = label(board, "", 703, 29, 201, 38, 18, GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT)
	button(board, "收起   Esc", 923, 25, 150, 44, dismissed.emit)
	pane(board, 224, 90, 848, 1, LINE, 0)
	content = Control.new()
	put(board, content, 225, 113, 846, 478)
	match page:
		Page.HOME: _home()
		Page.CREATE: _studio()
		Page.COLLECTION, Page.MARKET: _catalogue()
		Page.NEIGHBORS: _community()
		Page.WALLET: _wallet()
	_process(0.0)

func back() -> void:
	if is_instance_valid(_modal):
		_remove_dialog()
	else:
		dismissed.emit()

func _remove_dialog() -> void:
	if not is_instance_valid(_modal): return
	board.remove_child(_modal)
	_modal.queue_free()
	_modal = null

func _dialog(title: String, h: int) -> Panel:
	_remove_dialog()
	_modal = ColorRect.new()
	_modal.color = Color("02131fe6")
	put(board, _modal, 0, 0, 1100, 618)
	var panel := pane(_modal, 305, (618 - h) * .5, 490, h, SHEET, 18, LINE)
	label(panel, title, 24, 18, 339, 38, 20, TEXT, true)
	button(panel, "取消", 385, 18, 80, 36, _remove_dialog)
	return panel

func _confirm(title: String, body: String, action: String, commit: Callable) -> void:
	var panel := _dialog(title, 224)
	var words := label(panel, body, 25, 65, 430, 77, 16, MUTED)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button(panel, action, 24, 154, 441, 46, _confirm_once.bind(commit), true)

func _confirm_once(commit: Callable) -> void:
	if not is_instance_valid(_modal): return
	_remove_dialog()
	commit.call()

func _valid(error: String) -> bool:
	if error.is_empty(): return true
	notice.emit(error)
	return false

func _switch_menu() -> void:
	var panel := _dialog("切换本地居民", 313)
	for i in PEOPLE.size():
		var p: Dictionary = PEOPLE[i]
		var txt := "%s      %s       %s 金币" % [p.name, p.room, ledger.profiles[i].coins]
		var b := button(panel, txt, 24, 72 + i * 61, 441, 50, _switch_to.bind(i))
		b.disabled = i == ledger.active
	label(panel, "各自保存钱包、藏品和来信。串门请用「邻里拜访」。", 24, 256, 445, 32, 14, MUTED)

func _switch_to(who: int) -> void:
	if not _valid(ledger.switch_user(who)): return
	_custom_name = ""
	_description = ""
	_kind = 0
	_tint = 0
	_account_tab = 0
	travel.emit(who)
	notice.emit("已切换为 " + PEOPLE[who].name)

func _own_home() -> void:
	travel.emit(ledger.active)

func _image(parent: Control, who: int, w: int, h: int) -> void:
	var path := "res://ui/journey_%s_v002.png" % ["abyss", "orbit", "eden"][who]
	if not ResourceLoader.exists(path): return
	var image := TextureRect.new()
	image.texture = load(path)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	put(parent, image, 0, 0, w, h)

func _home() -> void:
	var who := ledger.active
	var p: Dictionary = ledger.profiles[who]
	var home := pane(content, 0, 0, 510, 478, CARD)
	_image(home, who, 510, 263)
	label(home, PEOPLE[who].room, 23, 276, 470, 38, 23, TEXT, true)
	label(home, PEOPLE[who].tagline, 23, 319, 462, 28, 16, MUTED)
	label(home, "入住 %s 分钟      来访 %s 次      成长 %s" % [p.minutes, p.visits, p.xp], 23, 359, 466, 28, 15, MINT)
	button(home, "布置我的家", 23, 409, 224, 46, open.bind(Page.COLLECTION), true)
	button(home, "查看来信", 260, 409, 225, 46, _account.bind(1))
	var tasks := pane(content, 527, 0, 319, 478, CARD)
	label(tasks, "房间任务", 22, 17, 270, 39, 20, TEXT, true)
	label(tasks, ["跟随鱼群，记录窗前的访客。","观察轨迹，清理碎裂的陨石。","在古树下收集飘落的露水。"][who], 22, 63, 281, 31, 15, MUTED)
	_task_button = button(tasks, "", 22, 111, 275, 47, start_task.emit, true)
	label(tasks, "每次获得 10 成长，每日最多 12 次", 22, 165, 280, 29, 14, MUTED)
	pane(tasks, 22, 218, 275, 1, LINE, 0)
	label(tasks, "日常居住", 22, 236, 265, 35, 19, TEXT, true)
	label(tasks, "每满 15 分钟，获得 10 金币和 5 成长", 22, 278, 289, 27, 14, MUTED)
	label(tasks, "每日最多 8 次  ·  每 30 成长升一级", 22, 309, 282, 28, 14, MUTED)
	label(tasks, "本轮已住 %d / 15 分钟" % (int(p.minutes) % 15), 22, 350, 277, 30, 16, GOLD)
	button(tasks, "查看家中摆件", 22, 409, 275, 46, view_room.emit)

func _preview(item: Dictionary, target: Control, w: int, h: int) -> void:
	var studio := Preview.new()
	put(target, studio, 0, 0, w, h)
	studio.display(factory, item)

func _studio() -> void:
	var product := pane(content, 0, 0, 429, 478, Color("102e3f"), 14, LINE)
	_preview({"kind": _kind, "tint": _tint}, product, 429, 376)
	label(product, "ATLAS  CREATE", 20, 13, 295, 25, 13, MINT, true)
	label(product, Objects.NAMES[_kind] + "  /  " + Objects.TINT_NAMES[_tint], 23, 378, 392, 38, 23, TEXT, true)
	label(product, "拖动旋转   ·   滚轮缩放", 23, 426, 380, 29, 14, MUTED)
	var form := Control.new()
	put(content, form, 456, 0, 390, 478)
	label(form, "你想做一件什么摆件？", 0, 0, 390, 35, 18, TEXT, true)
	var field := entry(form, "例如，放在床头的琥珀色贝壳夜灯", _description, 0, 44, 288, 160)
	field.text_changed.connect(func(value: String): _description = value)
	field.text_submitted.connect(func(_value: String): _match_model())
	button(form, "匹配款式", 296, 44, 94, 44, _match_model)
	label(form, "V2Fun 预生成模型  ·  本地搭配", 0, 105, 382, 24, 14, MUTED)
	for i in Objects.NAMES.size():
		button(form, Objects.NAMES[i], (i % 3) * 133, 139 + floori(i / 3.0) * 49, 124, 40, _style.bind(i, _tint), _kind == i)
	var level := ledger.level(ledger.active)
	var tip := "全部釉色已解锁" if level == 5 else "再获 %d 成长解锁%s" % [level * 30 - ledger.profiles[ledger.active].xp, Objects.TINT_NAMES[level + 3]]
	label(form, "选择釉色   ·   " + tip, 0, 232, 390, 25, 14, MUTED)
	for i in Objects.TINT_NAMES.size():
		var required := Ledger.glaze_level(i)
		var caption: String = Objects.TINT_NAMES[i] if level >= required else "Lv.%d" % required
		var choice := button(form, "    " + caption, (i % 4) * 100, 259 + floori(i / 4.0) * 37, 90, 33, _style.bind(_kind, i), false, 14)
		choice.tooltip_text = Objects.TINT_NAMES[i] + "   ·   Lv.%d" % required
		var swatch := pane(choice, 10, 10, 14, 14, Objects.COLORS[i], 7)
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _tint == i: choice.add_theme_stylebox_override("normal", box(SOFT, 9, MINT))
	label(form, "作品名", 0, 331, 390, 23, 14, MUTED)
	var name_field := entry(form, _default_name(), _custom_name, 0, 360, 390, 32)
	name_field.text_changed.connect(func(value: String): _custom_name = value)
	var make := button(form, "制作并收藏    ·    %d 金币" % Ledger.CREATE_COST, 0, 427, 390, 51, _save_design, true, 17)
	if level < Ledger.glaze_level(_tint):
		make.text = "升至 Lv.%d 可制作%s款" % [Ledger.glaze_level(_tint), Objects.TINT_NAMES[_tint]]
		make.disabled = true

func _default_name() -> String:
	return (Objects.TINT_NAMES[_tint] if _tint != 0 else "") + Objects.NAMES[_kind]

func _match_model() -> void:
	if _description.strip_edges().is_empty():
		notice.emit("先输入想要的款式，也可以直接选择下方模型。")
		return
	var tint := 0
	for i in Objects.TINT_NAMES.size():
		if _description.contains(Objects.TINT_NAMES[i]): tint = i
	_style(factory.suggest(_description), tint)

func _style(kind: int, tint: int) -> void:
	_kind = kind
	_tint = tint
	open(Page.CREATE)

func _save_design() -> void:
	var title := _custom_name.strip_edges()
	if title.is_empty(): title = _default_name()
	if not _valid(ledger.create_item(_kind, title, _description, _tint)): return
	_custom_name = ""
	_description = ""
	open(Page.COLLECTION, ledger.items.back().id)
	notice.emit("已收藏「%s」  ·  选择摆放位置，让它住进家里" % title)

func _catalogue() -> void:
	var market := page == Page.MARKET
	var available := []
	for piece in ledger.items:
		if (piece.price > 0 if market else piece.owner == ledger.active):
			available.push_front(piece)
	var title := "在售作品" if market else "全部藏品"
	label(content, title + "    " + str(available.size()), 0, 0, 274, 32, 17, TEXT, true)
	if available.is_empty():
		label(content, "现在还没有作品，先去做一件吧。", 0, 64, 584, 46, 18, MUTED)
		button(content, "前往造物工作室", 0, 136, 224, 46, open.bind(Page.CREATE), true)
		return
	var item := ledger.find_item(selected)
	if item.is_empty() or not available.has(item):
		item = available.front()
		selected = item.id
	var list := scroll_list(content, 0, 47, 258, 430)
	for obj in available:
		var info: String = PEOPLE[obj.owner].name if market else Objects.NAMES[obj.kind]
		if obj.price > 0:
			info += "   ·   %d 金币" % obj.price
		else:
			info += "   ·   " + ("已摆放" if obj.spot >= 0 else "已收起")
		var row := button(list, "", 0, 0, 239, 78, open.bind(page, obj.id))
		row.custom_minimum_size.y = 78
		var active: bool = obj.id == selected
		row.add_theme_stylebox_override("normal", box(SOFT if active else CARD, 10, MINT if active else Color.TRANSPARENT))
		label(row, obj.title, 16, 10, 210, 28, 16, TEXT, true)
		label(row, info, 16, 40, 210, 27, 14, GOLD if obj.price > 0 else MUTED)
		if active:
			list.get_parent().call_deferred("ensure_control_visible", row)
	var detail := pane(content, 276, 0, 570, 478, CARD, 14, LINE)
	_preview(item, detail, 570, 249)
	label(detail, item.title, 21, 242, 380, 39, 22, TEXT, true)
	var status := "在售  ·  %d 金币" % item.price if item.price > 0 else "未上架"
	label(detail, status, 382, 243, 166, 37, 16, GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT)
	label(detail, "设计  %s     /     持有  %s     /     %s · %s" % [PEOPLE[item.author].name, PEOPLE[item.owner].name, Objects.NAMES[item.kind], Objects.TINT_NAMES[item.tint]], 22, 285, 524, 28, 15, MUTED)
	var desc: String = item.prompt if not item.prompt.is_empty() else "V2Fun 预生成模型"
	label(detail, desc, 22, 313, 524, 28, 14, MUTED).tooltip_text = desc
	if item.owner == ledger.active:
		_mine(detail, item)
	else:
		_others(detail, item)

func _mine(detail: Control, item: Dictionary) -> void:
	var b := button(detail, "布置位置与朝向", 22, 352, 254, 45, _arrange.bind(item.id), true)
	if item.spot < 0: b.text = "摆进我的房间"
	var shelf := "修改售价" if item.price > 0 else "上架交易所"
	button(detail, shelf, 288, 352, 259, 45, _offer.bind(item.id))
	var secondary := "下架" if item.price > 0 else "送给朋友"
	var action := _list.bind(item.id, 0) if item.price > 0 else _give.bind(item.id)
	button(detail, secondary, 22, 409, 254, 45, action)
	if item.spot >= 0:
		button(detail, "收回收藏", 288, 409, 259, 45, _store.bind(item.id))
	else:
		label(detail, "已收在个人收藏", 288, 410, 259, 42, 15, MUTED, false, HORIZONTAL_ALIGNMENT_CENTER)

func _others(detail: Control, item: Dictionary) -> void:
	if item.price > 0:
		button(detail, "购买  ·  %d 金币" % item.price, 22, 351, 255, 46, _ask_buy.bind(item.id), true)
	else:
		label(detail, "主人暂未出售", 22, 351, 252, 46, 16, MUTED)
	button(detail, "去 %s 家看看" % PEOPLE[item.owner].name, 289, 351, 258, 46, _visit.bind(item.owner, item.spot))
	button(detail, "给主人留言", 22, 410, 255, 44, _message.bind(item.owner))
	if item.author != item.owner and item.author != ledger.active:
		button(detail, "拜访设计者", 289, 410, 258, 44, _visit.bind(item.author, -1))

func inspect_item(id: int) -> void:
	var item := ledger.find_item(id)
	if item.is_empty(): return
	if item.owner == ledger.active:
		open(Page.COLLECTION, id)
	elif item.price > 0:
		open(Page.MARKET, id)
	else:
		open(Page.NEIGHBORS)
		clear_children(content)
		label(content, PEOPLE[item.owner].name + " 的收藏", 0, 0, 250, 42, 21, TEXT, true)
		button(content, "返回邻里", 0, 64, 222, 46, open.bind(Page.NEIGHBORS))
		var card := pane(content, 276, 0, 570, 478)
		_preview(item, card, 570, 249)
		label(card, item.title, 23, 251, 516, 40, 21, TEXT, true)
		label(card, "设计者   " + PEOPLE[item.author].name, 23, 300, 515, 30, 16, MUTED)
		_others(card, item)

func _store(id: int) -> void:
	if not _valid(ledger.place(id, -1, 0)): return
	furniture_changed.emit()
	open(page, id)
	notice.emit("已从房间收回")

func _offer(id: int) -> void:
	var obj := ledger.find_item(id)
	var dialog := _dialog("设定售价", 254)
	label(dialog, "「%s」  ·  1 ～ 9999 金币" % obj.title, 25, 64, 438, 36, 15, MUTED)
	var amount := entry(dialog, "输入整数金额", str(obj.price if obj.price else 45), 24, 108, 441, 4)
	button(dialog, "确认上架", 24, 180, 441, 47, func():
		if not amount.text.is_valid_int() or int(amount.text) <= 0:
			notice.emit("请输入 1 到 9999 之间的整数")
			return
		_list(id, int(amount.text)), true)

func _list(id: int, price: int) -> void:
	if not _valid(ledger.list_item(id, price)): return
	open(Page.COLLECTION, id)
	notice.emit("已上架  ·  %d 金币" % price if price > 0 else "作品已下架")

func _give(id: int) -> void:
	var dialog := _dialog("送给哪位朋友？", 225)
	var row := 0
	for i in PEOPLE.size():
		if i == ledger.active: continue
		button(dialog, PEOPLE[i].name + "   /   " + PEOPLE[i].room, 24, 77 + row * 61, 441, 48, _confirm.bind(
			"确认赠送", "将「%s」送给 %s，对方将成为这件作品的新主人。" % [ledger.find_item(id).title, PEOPLE[i].name],
			"送出礼物", _send_gift.bind(id, i)))
		row += 1

func _send_gift(id: int, who: int) -> void:
	if not _valid(ledger.gift(id, who)): return
	furniture_changed.emit()
	open(Page.COLLECTION)
	notice.emit("礼物已送达 " + PEOPLE[who].name)

func _ask_buy(id: int) -> void:
	var piece := ledger.find_item(id)
	var balance: int = ledger.profiles[ledger.active].coins
	if balance < piece.price:
		notice.emit("还差 %d 金币，可以回家完成房间任务" % (piece.price - balance))
		return
	_confirm("确认购买", "向 %s 购买「%s」\n本次支付 %d 金币，购买后余额 %d。" % [
		PEOPLE[piece.owner].name, piece.title, piece.price, balance - piece.price], "支付并收藏", _buy.bind(id))

func _buy(id: int) -> void:
	if not _valid(ledger.buy(id)): return
	furniture_changed.emit()
	open(Page.COLLECTION, id)
	notice.emit("交易成功，作品已放入你的收藏")

func _arrange(id: int) -> void:
	var piece := ledger.find_item(id)
	var dialog := _dialog("放到哪里？", 327)
	var names: Array = Residence.SPOT_NAMES[ledger.active]
	for spot in names.size():
		var tip := "空位"
		for other in ledger.items:
			if other.owner == ledger.active and other.spot == spot:
				tip = "已在这里" if other.id == id else "将收起「%s」" % other.title
		button(dialog, names[spot] + "      " + tip, 24, 70 + spot * 60, 442, 48, _start_position.bind(piece.id, spot))
	label(dialog, "选好位置后，在房间里微调方向和距离。", 24, 257, 437, 46, 15, MUTED)

signal arrange_item(id: int, spot: int)

func _start_position(id: int, spot: int) -> void:
	arrange_item.emit(id, spot)

func _community() -> void:
	for i in PEOPLE.size():
		var p: Dictionary = PEOPLE[i]
		var person: Dictionary = ledger.profiles[i]
		var home := pane(content, i * 287, 0, 272, 478, CARD, 14)
		_image(home, i, 272, 165)
		label(home, p.name + ("  ·  我" if i == ledger.active else ""), 17, 180, 204, 34, 22, TEXT, true)
		label(home, "Lv." + str(ledger.level(i)), 188, 184, 66, 27, 15, GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT)
		label(home, p.room, 17, 219, 242, 29, 16, MINT)
		label(home, p.tagline, 17, 256, 241, 30, 14, TEXT)
		label(home, "%d 次来访" % person.visits, 17, 296, 230, 28, 14, MUTED)
		if i == ledger.active:
			button(home, "回到家里", 17, 348, 238, 45, _own_home, true)
			button(home, "查看来信", 17, 405, 238, 45, _account.bind(1))
		else:
			button(home, "进门拜访", 17, 348, 238, 45, _visit.bind(i, -1), true)
			button(home, "留下明信片", 17, 405, 238, 45, _message.bind(i))

func _visit(who: int, spot: int) -> void:
	if not _valid(ledger.visit(who)): return
	travel.emit(who)
	if spot >= 0: locate.emit(spot)
	notice.emit("正在拜访 " + PEOPLE[who].name + "   ·   按 Home 键回家")

func _message(who: int) -> void:
	var card := _dialog("寄给 " + PEOPLE[who].name, 241)
	var note := entry(card, "写一句想对主人说的话…", "", 24, 82, 441, 120)
	button(card, "寄出明信片", 24, 166, 441, 49, func():
		if not _valid(ledger.send_note(who, note.text)): return
		_remove_dialog()
		notice.emit("明信片已送到 " + PEOPLE[who].name + " 的信箱"), true)
	note.grab_focus()

func _account(idx: int) -> void:
	_account_tab = idx
	open(Page.WALLET)

func _wallet() -> void:
	var account: Dictionary = ledger.profiles[ledger.active]
	var band := pane(content, 0, 0, 846, 110, CARD)
	var counts := [str(account.coins), str(account.tasks), str(account.minutes), str(account.visits)]
	for i in 4:
		label(band, ["可用金币", "完成任务", "居住分钟", "来访次数"][i], 24 + 207 * i, 13, 178, 29, 14, MUTED)
		label(band, counts[i], 24 + 207 * i, 44, 182, 48, 28, GOLD if i == 0 else TEXT, true)
	button(content, "金币流水", 0, 130, 129, 41, _account.bind(0), _account_tab == 0)
	button(content, "我的来信", 140, 130, 129, 41, _account.bind(1), _account_tab == 1)
	label(content, "居民金币   ·   最近 80 条", 641, 135, 198, 34, 14, MUTED, false, HORIZONTAL_ALIGNMENT_RIGHT)
	var logs: Array = account.mail if _account_tab == 1 else account.history
	if logs.is_empty():
		label(content, "这里会收到留言、礼物与拜访消息。" if _account_tab else "居民金币用于造物和居民间交易。房间内的装备、手记和花园集市仍各自记账。", 4, 202, 838, 38, 16, MUTED)
		return
	var column := scroll_list(content, 0, 191, 846, 284)
	for message in logs:
		var line := label(column, message, 0, 0, 810, 32, 15, TEXT)
		line.clip_text = false
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		line.custom_minimum_size.y = 38
