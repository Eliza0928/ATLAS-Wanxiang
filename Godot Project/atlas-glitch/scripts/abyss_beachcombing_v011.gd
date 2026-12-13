extends Node3D
## Both finds move from the window to the cabinet. The journal owns their progress.
const Curios := preload("res://scripts/abyss_tide_curios_v011.gd")
const Room := preload("res://scripts/abyss_journal_v011.gd")
const FINDS: Array[Vector3] = [Vector3(-1.94, 0.007, -2.78), Vector3(2.19, 0.007, -3.02)]
# The existing pearl-and-shell centrepiece leaves a 0.22 m strip along the front.
const CABINET := Vector3(-3.688, 0.941, 2.81)
const TITLES := ["三道浪纹的海玻璃", "珍珠扇贝"]
const TRAY := 2
var room: Room
var tray: Node3D
var items: Array[Node3D] = []


func _ready() -> void:
	room = get_parent() as Room
	room.ready.connect(_set_up)


func _set_up() -> void:
	if not room._active: return
	tray = Curios.make_tray()
	add_child(tray)
	tray.position = CABINET
	tray.rotation.y = PI * 0.5
	tray.scale.z = 0.62
	for i in FINDS.size():
		var item := Curios.make_item(i)
		add_child(item)
		items.append(item)
	sync_view()


func sync_view() -> void:
	if items.is_empty(): return
	visible = room.lumen_enabled
	for i in items.size():
		var bit := 1 << i
		var displayed := (room.journal.curios_on_tray & bit) != 0
		items[i].visible = displayed or (room.journal.found_curios & bit) == 0
		if displayed:
			items[i].position = tray.transform * Vector3(-0.156 if i == 0 else 0.156, 0.035, 0.0)
			items[i].rotation.y = tray.rotation.y
		else:
			items[i].position = FINDS[i]
			items[i].rotation.y = 0.32 if i == 0 else -0.35


func _within_reach(point: Vector3) -> bool:
	var offset := point - room.camera.global_position
	return offset.length_squared() <= 2.30 * 2.30 and (-room.camera.global_basis.z).dot(offset.normalized()) > 0.85


func _target() -> int:
	if _within_reach(CABINET): return TRAY
	for i in FINDS.size():
		if (room.journal.found_curios & (1 << i)) == 0 and _within_reach(FINDS[i]):
			return i
	return -1


func prompt() -> String:
	if not visible or items.is_empty(): return ""
	var target := _target()
	if target == TRAY:
		if room.journal.found_curios != room.journal.curios_on_tray: return "F   把随身的潮汐藏品摆上柜"
		return "F   查看床旁柜上的潮汐收藏"
	if target >= 0: return "F   拾起" + TITLES[target]
	return ""


func _clue() -> String:
	if room.journal.found_curios != room.journal.curios_on_tray:
		return "带着藏品回左墙床旁柜，面对珍珠灯和书之间的托盘按 J"
	if (room.journal.found_curios & 1) == 0: return "窗前左侧，珊瑚基座旁的地板上有一块青绿海玻璃"
	if (room.journal.found_curios & 2) == 0: return "窗前右侧，投喂器旁的地板上落着一枚珍珠扇贝"
	return "潮汐收藏  2 / 2    ·    浪纹海玻璃与珍珠扇贝已归架"


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or event.keycode != KEY_J or not event.pressed or event.echo: return
	if items.is_empty() or not visible or room.rewards.book.visible or room.journal_ui.is_desk_open(): return
	interact_curio()
	get_viewport().set_input_as_handled()

func interact_curio() -> void:
	room.touring = false
	var target := _target()
	var message: String
	if target == TRAY and room.journal.place_curios():
		message = "潮汐收藏  2 / 2    ·    两件藏品已归架" if room.journal.curios_on_tray == 3 else "藏品已归架    ·    继续寻找下一件藏品"
	elif target >= 0 and target < TRAY and room.journal.pick_up_curio(target):
		message = "拾起" + TITLES[target] + "    ·    可带回左墙床旁柜"
	else:
		room.journal_ui.feedback(_clue())
		return
	sync_view()
	room._next_hint = 0.0
	room.journal_ui.feedback(message)
	room._persist()
