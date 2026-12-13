extends RefCounted
## Daily mode only. The caller supplies Unix seconds and decides when to save.

const DURATION := 3600.0
const BONUS := 300.0

var elapsed := 0.0
var seen := 0
var unlocked := false
var selection := 0
var warning := ""

var _path := ""
var _stamp := 0.0
var _notice := ""


func open(path: String, now: float) -> void:
	elapsed = 0.0
	seen = 0
	unlocked = false
	selection = 0
	_notice = ""
	warning = ""
	_path = path
	_stamp = now
	if path.is_empty() or not is_finite(now) or now < 0.0:
		_path = ""
		warning = "存档路径或系统时间异常，本次进度无法保存。"
		return

	var data := _read(path)
	var backup := _read(path + ".bak")
	var repair := data.is_empty() or backup.is_empty()
	# Preserve invalid files before writing either copy, including an unknown version.
	for file: String in [path, path + ".bak"]:
		var record := data if file == path else backup
		if record.is_empty() and FileAccess.file_exists(file):
			if not _preserve(file):
				_path = ""
				warning = "无法保留异常存档，已暂停保存。请检查存档目录权限。"
			else:
				_notice = "已保留异常存档，开始新的成长记录。"
	if data.is_empty() and not backup.is_empty():
		data = backup
		_notice = "已从备份恢复成长记录。"
	elif not data.is_empty() and not _notice.is_empty():
		_notice = "备份异常，已保留原文件并使用主存档。"
	if not data.is_empty():
		elapsed = clampf(data.elapsed, 0.0, DURATION)
		seen = int(data.seen)
		unlocked = data.unlocked
		selection = int(data.selection)
		_stamp = data.stamp
		sync(now)
	if repair and not _path.is_empty():
		save()


func sync(now: float) -> void:
	# Never move the reference time backwards, even across a save and restart.
	if is_finite(now) and now > _stamp:
		elapsed = minf(DURATION, elapsed + (now - _stamp))
		_stamp = now


func observe(index: int) -> bool:
	if index < 0 or index >= 3 or (seen & (1 << index)) != 0:
		return false
	seen |= 1 << index
	elapsed = minf(DURATION, elapsed + BONUS)
	return true


func unlock() -> void:
	unlocked = true


func select(index: int) -> bool:
	if index < 0 or index > 2 or (index != 0 and not unlocked):
		return false
	selection = index
	return true


func save() -> bool:
	if _path.is_empty():
		return false
	var text := JSON.stringify({
		"version": 1, "stamp": _stamp, "elapsed": elapsed, "seen": seen,
		"unlocked": unlocked, "selection": selection,
	}, "", true, true)
	# Keep a second copy of the latest unlock and selection, even on the first save.
	if not _replace(_path, text):
		warning = "进度未保存，请检查磁盘空间和存档目录权限。"
		return false
	if not _replace(_path + ".bak", text):
		warning = "进度已保存，但备份更新失败。请检查磁盘空间和目录权限。"
		return false
	warning = _notice
	return true


func _replace(path: String, text: String) -> bool:
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.flush()
	var written := file.get_error() == OK and file.get_position() == text.to_utf8_buffer().size()
	file.close()
	return written and DirAccess.rename_absolute(temp, path) == OK


func _preserve(path: String) -> bool:
	var suffix := 0
	while FileAccess.file_exists(path + ".corrupt.%d" % suffix):
		suffix += 1
	return DirAccess.rename_absolute(path, path + ".corrupt.%d" % suffix) == OK


func _read(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 65536:
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	for key in ["version", "stamp", "elapsed", "seen", "selection"]:
		if typeof(data.get(key)) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(data[key]):
			return {}
	if data.version != 1 or data.stamp < 0.0 or not data.get("unlocked") is bool:
		return {}
	if data.elapsed < 0.0 or data.elapsed > DURATION:
		return {}
	if data.seen < 0 or data.seen > 7 or data.seen != floorf(data.seen):
		return {}
	if data.selection not in [0.0, 1.0, 2.0] or (not data.unlocked and data.selection != 0):
		return {}
	return data
