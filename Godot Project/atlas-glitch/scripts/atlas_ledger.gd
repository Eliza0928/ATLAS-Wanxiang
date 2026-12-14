extends RefCounted
## All three local residents share one snapshot. A transfer moves a single object
## between homes and updates both wallets in the same commit.

const PEOPLE: Array[Dictionary] = [
	{"name": "Luna", "room": "深海共生舱", "tagline": "今晚等鲸鱼经过，再关灯。"},
	{"name": "Orion", "room": "轨道观星站", "tagline": "欢迎来窗边看下一次日出。"},
	{"name": "Miu", "room": "云端花园", "tagline": "树下有空位，来听雨吧。"},
]
const CREATE_COST := 30
const INITIAL_COINS := 120
const TASKS := ["observe", "orbit", "garden"]
const TASK_TITLES := ["深海观察", "轨道任务", "花园探索"]
const TASK_REWARD := 15
const TASK_WAIT := 20
const TASK_LIMIT := 12
const ROOM_GOAL := 3
const DISCOVERY_REWARD := 12
const CLEAN_REWARD := 18
const STAY_REWARD := 10
const STAY_LIMIT := 8
const MAX_PRICE := 9999
const MAX_ITEMS := 1000
const LOG_LIMIT := 80
const STARTERS := [
	["潮汐回游灯", 0, 0, 48],
	["贝壳夜灯", 2, 0, 45],
	["星海沙漏", 1, 0, 55],
	["鹿角珊瑚盆景", 2, 1, 0],
	["贝瓷咖啡杯", 1, 1, 0],
	["月亮水母标本", 0, 1, 0],
]

var _path := ""
var _data: Dictionary
var active: int:
	get: return _data.active
var profiles: Array:
	get: return _data.profiles
var items: Array:
	get: return _data.items


func _init() -> void:
	_data = _initial_data()


func _initial_data() -> Dictionary:
	var residents := []
	for person in PEOPLE:
		residents.append({
			"coins": INITIAL_COINS, "history": [], "mail": [], "visits": 0,
			"minutes": 0, "xp": 0, "day": "", "next_task": 0,
			"tasks_today": 0, "stays_today": 0, "tasks": 0, "stays": 0,
			"room_jobs": _new_jobs(),
		})
	var objects := []
	for kind in STARTERS.size():
		var obj: Array = STARTERS[kind]
		objects.append(_object(kind + 1, kind, obj[0], "", 0, obj[1], obj[2], obj[3]))
	return {"version": 1, "revision": 0, "active": 0, "profiles": residents, "items": objects}


func _object(id: int, kind: int, title: String, prompt: String, tint: int, owner: int,
		spot: int, price: int) -> Dictionary:
	return {"id": id, "kind": kind, "title": title, "prompt": prompt, "tint": tint,
		"author": owner, "owner": owner, "price": price, "spot": spot, "angle": 0,
		"dx": 0, "dz": 0}


func find_item(id: int) -> Dictionary:
	# Items are never deleted. IDs stay stable across transfers and reloads.
	return items[id - 1] if id > 0 and id <= items.size() else {}


func level(who: int) -> int:
	if not _resident(who):
		return 0
	return mini(5, 1 + floori(float(profiles[who].xp) / 30.0))


func _resident(who: int) -> bool:
	return who >= 0 and who < PEOPLE.size()


static func glaze_level(tint: int) -> int:
	return maxi(1, tint - 2)


func switch_user(who: int) -> String:
	if not _resident(who):
		return "找不到这位居民"
	if who == active:
		return ""
	var next := _data.duplicate(true)
	next.active = who
	return _commit(next)


func _log_to(lines: Array, body: String) -> void:
	var stamp := Time.get_datetime_string_from_system(false, true).substr(5, 11)
	lines.push_front(stamp + "   " + body)
	if lines.size() > LOG_LIMIT:
		lines.pop_back()


func _credit(person: Dictionary, amount: int, reason: String) -> void:
	person.coins += amount
	_log_to(person.history, "%+d   %s" % [amount, reason])


func _today() -> String:
	return Time.get_date_string_from_system()


func _now() -> int:
	return int(Time.get_unix_time_from_system())


func _new_jobs() -> Dictionary:
	return {"explored": 0, "cleaned": 0, "found": [[], [], []], "swept": [[], [], []]}


func _roll_day(person: Dictionary) -> void:
	var today := _today()
	if person.day < today:
		person.day = today
		person.tasks_today = 0
		person.stays_today = 0
		for room in PEOPLE.size():
			person.room_jobs.found[room].clear()
			person.room_jobs.swept[room].clear()


func discoveries(room: int) -> Array:
	return _progress(room, "found")


func cleaned(room: int) -> Array:
	return _progress(room, "swept")


func _progress(room: int, key: String) -> Array:
	var person: Dictionary = profiles[active]
	# Reading a fresh day must not mutate the saved snapshot. The next write
	# clears every room in one transaction, just like the existing daily limits.
	if not _resident(room) or person.day < _today():
		return []
	return person.room_jobs[key][room].duplicate()


func _valid_target(target: String) -> bool:
	if target.is_empty() or target.length() > 64:
		return false
	for ch in target:
		if ch not in "abcdefghijklmnopqrstuvwxyz0123456789_":
			return false
	return true


func record_discovery(room: int, target: String) -> String:
	if not _valid_target(target):
		return "找不到这件摆件"
	return _mark_room(room, "found", target)


func record_clean(room: int, spot: int) -> String:
	if spot < 0 or spot >= ROOM_GOAL:
		return "找不到这处灰尘"
	return _mark_room(room, "swept", spot)


func _mark_room(room: int, key: String, target: Variant) -> String:
	if not _resident(room):
		return "找不到这间居所"
	var next := _data.duplicate(true)
	var person: Dictionary = next.profiles[active]
	_roll_day(person)
	var marks: Array = person.room_jobs[key][room]
	if target in marks or marks.size() >= ROOM_GOAL:
		return ""
	marks.append(target)
	if marks.size() == ROOM_GOAL:
		# Daily room jobs count towards lifetime tasks, not the arcade limit.
		person.tasks += 1
		person.xp += 10
		if key == "found":
			person.room_jobs.explored += 1
			_credit(person, DISCOVERY_REWARD, "探索 · " + PEOPLE[room].room)
		else:
			person.room_jobs.cleaned += 1
			_credit(person, CLEAN_REWARD, "打扫 · " + PEOPLE[room].room)
	return _commit(next)


func task_wait() -> int:
	var person: Dictionary = profiles[active]
	if person.day >= _today() and person.tasks_today >= TASK_LIMIT:
		return -1
	return maxi(0, int(person.next_task) - _now())


func earn(task: String) -> String:
	if task != TASKS[active]:
		return "请在自己的房间完成任务"
	return earn_activity(active)


# Native activities belong to the room being explored. Credit the visitor
# who did the work without changing the homeowner or the legacy game balance.
func earn_activity(room: int) -> String:
	if not _resident(room):
		return "找不到这间居所"
	var wait := task_wait()
	if wait == -1:
		return "今天的任务金币已领完，明天再来吧"
	if wait > 0:
		return "再过 %d 秒就能领取下次奖励" % wait
	var next := _data.duplicate(true)
	var person: Dictionary = next.profiles[active]
	_roll_day(person)
	person.next_task = _now() + TASK_WAIT
	person.tasks_today += 1
	person.tasks += 1
	person.xp += 10
	_credit(person, TASK_REWARD, TASK_TITLES[room])
	return _commit(next)


func tick_minute() -> String:
	var next := _data.duplicate(true)
	var person: Dictionary = next.profiles[active]
	_roll_day(person)
	person.minutes += 1
	if person.minutes % 15 == 0 and person.stays_today < STAY_LIMIT:
		person.stays_today += 1
		person.stays += 1
		person.xp += 5
		_credit(person, STAY_REWARD, "居住满 15 分钟")
	return _commit(next)


func create_item(kind: int, title: String, prompt: String, tint: int) -> String:
	title = title.strip_edges()
	prompt = prompt.strip_edges()
	if kind < 0 or kind >= STARTERS.size() or tint < 0 or tint > 7:
		return "请选择可用的模型和配色"
	if level(active) < glaze_level(tint):
		return "升至 Lv.%d 后解锁这款釉色" % glaze_level(tint)
	if title.is_empty() or title.length() > 32 or prompt.length() > 512:
		return "作品名需 1～32 字，设计描述最多 512 字"
	if profiles[active].coins < CREATE_COST:
		return "余额不足，完成房间任务可以赚取金币"
	if items.size() >= MAX_ITEMS:
		return "本地作品数量已达上限"
	var next := _data.duplicate(true)
	next.items.append(_object(items.size() + 1, kind, title, prompt, tint, active, -1, 0))
	_credit(next.profiles[active], -CREATE_COST, "造物 · " + title)
	return _commit(next)


func _owned(id: int) -> bool:
	return find_item(id).get("owner", -1) == active


func place(id: int, spot: int, angle: int, dx: int = 0, dz: int = 0) -> String:
	if not _owned(id):
		return "只能摆放自己的藏品"
	if spot < -1 or spot > 2:
		return "请选择有效的展示位"
	if dx < -12 or dx > 12 or dz < -12 or dz > 12:
		return "展示位可向四周微调 12 厘米"
	var next := _data.duplicate(true)
	if spot >= 0:
		for other in next.items:
			if other.owner == active and other.spot == spot:
				other.spot = -1
	var piece: Dictionary = next.items[id - 1]
	piece.spot = spot
	piece.angle = posmod(angle, 360)
	piece.dx = dx
	piece.dz = dz
	return _commit(next)


func list_item(id: int, price: int) -> String:
	if not _owned(id):
		return "只有主人能修改售价"
	if price < 0 or price > MAX_PRICE:
		return "售价需在 1～9999 金币之间"
	var next := _data.duplicate(true)
	next.items[id - 1].price = price
	return _commit(next)


func _transfer(piece: Dictionary, to: int) -> void:
	piece.owner = to
	piece.spot = -1
	piece.price = 0
	piece.angle = 0
	piece.dx = 0
	piece.dz = 0


func buy(id: int) -> String:
	var offer := find_item(id)
	if offer.is_empty() or offer.price <= 0:
		return "这件作品已经下架"
	if offer.owner == active:
		return "这是你自己的作品"
	if profiles[active].coins < offer.price:
		return "金币不足，暂时无法购买"
	var next := _data.duplicate(true)
	var seller: Dictionary = next.profiles[offer.owner]
	_credit(next.profiles[active], -offer.price, "购入 · " + offer.title)
	_credit(seller, offer.price, "售出 · " + offer.title)
	_log_to(seller.mail, "%s 买走了「%s」，到账 %d 金币" % [
		PEOPLE[active].name, offer.title, offer.price])
	_transfer(next.items[id - 1], active)
	return _commit(next)


func gift(id: int, to: int) -> String:
	if not _owned(id) or not _resident(to) or to == active:
		return "请选择自己的作品和另一位居民"
	var piece := find_item(id)
	if piece.price > 0:
		return "请先将作品下架，再送给朋友"
	var next := _data.duplicate(true)
	_transfer(next.items[id - 1], to)
	_log_to(next.profiles[to].mail, "%s 送了你「%s」" % [PEOPLE[active].name, piece.title])
	_log_to(next.profiles[active].mail, "你送给 %s 一件「%s」" % [PEOPLE[to].name, piece.title])
	return _commit(next)


func visit(who: int) -> String:
	if not _resident(who) or who == active:
		return "请选择另一位居民"
	var next := _data.duplicate(true)
	next.profiles[who].visits += 1
	_log_to(next.profiles[who].mail, PEOPLE[active].name + " 来过你的家")
	return _commit(next)


func send_note(to: int, body: String) -> String:
	if not _resident(to) or to == active:
		return "请选择另一位居民"
	body = body.strip_edges()
	if body.is_empty() or body.length() > 120:
		return "请写下 1～120 字的留言"
	var next := _data.duplicate(true)
	_log_to(next.profiles[to].mail, PEOPLE[active].name + " 留言 · " + body)
	return _commit(next)


func open(path: String = "user://atlas_residents_v001.json") -> String:
	if path.is_empty():
		return "未指定本地档案位置"
	var disk := _read_snapshot(path)
	if disk.is_empty():
		return "本地档案和备份均不可用，请检查存档"
	_path = path
	_data = disk
	return ""


func _read_snapshot(path: String) -> Dictionary:
	var exists := false
	for source in [path, path + ".bak"]:
		if not FileAccess.file_exists(source):
			continue
		exists = true
		var file := FileAccess.open(source, FileAccess.READ)
		if not file or file.get_length() > 5 * 1024 * 1024:
			continue
		var json := JSON.new()
		var result := json.parse(file.get_as_text())
		file.close()
		if result == OK and json.data is Dictionary and _valid(json.data):
			return json.data
	return {} if exists else _initial_data()


func _commit(next: Dictionary) -> String:
	if _path.is_empty():
		return "请先打开本地档案"
	# Directory creation is exclusive. A second window must check its revision
	# inside this lock, before replacing another resident's newer transaction.
	var lock := _path + ".lock"
	if DirAccess.make_dir_absolute(lock) != OK:
		_release_dead_writer(lock)
		if DirAccess.make_dir_absolute(lock) != OK:
			return "本地档案暂时无法写入，请稍后重试"
	var marker := lock.path_join("pid_%d" % OS.get_process_id())
	if DirAccess.make_dir_absolute(marker) != OK:
		DirAccess.remove_absolute(lock)
		return "本地档案暂时无法写入，请稍后重试"
	var error := _write_locked(next)
	DirAccess.remove_absolute(marker)
	DirAccess.remove_absolute(lock)
	return error


func _release_dead_writer(lock: String) -> void:
	# A crash during a transaction leaves the process marker behind. Only
	# reclaim that exact marker, never a live or unidentified writer's lock.
	var directory := DirAccess.open(lock)
	if not directory:
		return
	var writers := directory.get_directories()
	if writers.size() != 1 or not writers[0].begins_with("pid_"):
		return
	var pid := writers[0].trim_prefix("pid_")
	if not pid.is_valid_int() or int(pid) <= 0 or OS.is_process_running(int(pid)):
		return
	if directory.remove(writers[0]) == OK:
		DirAccess.remove_absolute(lock)


func _write_locked(next: Dictionary) -> String:
	var disk := _read_snapshot(_path)
	if disk.is_empty() or disk != _data:
		return "档案已在其他窗口更改或损坏，请重新打开"
	next.revision += 1
	if not _valid(next):
		return "档案校验失败，未保存本次操作"
	var serialized := JSON.stringify(next)
	if not _replace(_path, serialized):
		return "写入失败，余额和物品已恢复"
	_data = next
	# The main file is already committed. A backup refresh cannot undo it.
	if not _replace(_path + ".bak", serialized):
		push_warning("ATLAS: 备份刷新失败，主档案已保存")
	return ""


func _replace(path: String, contents: String) -> bool:
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return false
	file.store_string(contents)
	file.flush()
	var ok := file.get_error() == OK and file.get_position() == contents.to_utf8_buffer().size()
	file.close()
	if ok and DirAccess.rename_absolute(temp, path) == OK:
		return true
	DirAccess.remove_absolute(temp)
	return false


# JSON parses numbers as floats. Validate and normalize integer fields before
# they are used as array indices, prices or timers.
func _integers(record: Dictionary, fields: Dictionary) -> bool:
	for key in fields:
		var number = record.get(key)
		if typeof(number) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(number):
			return false
		var minimum := -1 if key == "spot" else 0
		if key in ["dx", "dz"]:
			minimum = -12
		if number < minimum or number > fields[key] or number != int(number):
			return false
		record[key] = int(number)
	return true


func _valid_jobs(person: Dictionary) -> bool:
	# Old v1 snapshots have no room jobs. Migrate in memory before comparing
	# the on-disk revision so an existing player can still save their first tap.
	if not person.has("room_jobs"):
		person.room_jobs = _new_jobs()
	if not person.room_jobs is Dictionary:
		return false
	var jobs: Dictionary = person.room_jobs
	if not _integers(jobs, {"explored": person.tasks, "cleaned": person.tasks}):
		return false
	for key in ["found", "swept"]:
		if not jobs.get(key) is Array or jobs[key].size() != PEOPLE.size():
			return false
		var completed := 0
		for marks in jobs[key]:
			if not marks is Array or marks.size() > ROOM_GOAL:
				return false
			if not marks.is_empty() and person.day.is_empty():
				return false
			for i in marks.size():
				var value = marks[i]
				if key == "found":
					if not value is String or not _valid_target(value):
						return false
				else:
					if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(value):
						return false
					if value < 0 or value >= ROOM_GOAL or value != int(value):
						return false
					marks[i] = int(value)
				if marks.find(marks[i]) != i:
					return false
			if marks.size() == ROOM_GOAL:
				completed += 1
		if completed > (jobs.explored if key == "found" else jobs.cleaned):
			return false
	return true


func _valid(data: Dictionary) -> bool:
	if not _integers(data, {"version": 1, "revision": 1e12, "active": PEOPLE.size() - 1}) or data.version != 1:
		return false
	if not data.get("profiles") is Array or data.profiles.size() != PEOPLE.size():
		return false
	if not data.get("items") is Array or data.items.size() < STARTERS.size() or data.items.size() > MAX_ITEMS:
		return false
	var expected: int = INITIAL_COINS * PEOPLE.size() - (data.items.size() - STARTERS.size()) * CREATE_COST
	var balance := 0
	for person in data.profiles:
		if not person is Dictionary or not _integers(person, {
			"coins": 1e12, "xp": 1e12, "minutes": 1e12, "visits": 1e12, "next_task": 1e12,
			"tasks": 1e12, "stays": 1e12, "tasks_today": TASK_LIMIT, "stays_today": STAY_LIMIT,
		}):
			return false
		if not person.get("day") is String or person.day.length() > 10:
			return false
		if person.xp != 10 * person.tasks + 5 * person.stays or person.stays * 15 > person.minutes:
			return false
		if not _valid_jobs(person):
			return false
		var jobs: Dictionary = person.room_jobs
		var regular_tasks: int = person.tasks - jobs.explored - jobs.cleaned
		if person.tasks_today > regular_tasks or person.stays_today > person.stays:
			return false
		for key in ["mail", "history"]:
			if not person.get(key) is Array or person[key].size() > LOG_LIMIT:
				return false
			for line in person[key]:
				if not line is String or line.length() > 256:
					return false
		expected += TASK_REWARD * regular_tasks + STAY_REWARD * person.stays
		expected += DISCOVERY_REWARD * jobs.explored + CLEAN_REWARD * jobs.cleaned
		balance += person.coins
	if balance != expected:
		return false
	var occupied := {}
	for index in data.items.size():
		var piece = data.items[index]
		if not piece is Dictionary:
			return false
		piece.merge({"dx": 0, "dz": 0})
		if not _integers(piece, {
			"id": MAX_ITEMS, "kind": STARTERS.size() - 1, "tint": 7, "price": MAX_PRICE,
			"author": PEOPLE.size() - 1, "owner": PEOPLE.size() - 1, "spot": 2, "angle": 359,
			"dx": 12, "dz": 12,
		}):
			return false
		if piece.id != index + 1 or not piece.get("title") is String or not piece.get("prompt") is String:
			return false
		if piece.title.strip_edges().is_empty() or piece.title.length() > 32 or piece.prompt.length() > 512:
			return false
		if piece.spot != -1:
			var slot: int = piece.owner * 3 + piece.spot
			if occupied.has(slot):
				return false
			occupied[slot] = true
	return true
