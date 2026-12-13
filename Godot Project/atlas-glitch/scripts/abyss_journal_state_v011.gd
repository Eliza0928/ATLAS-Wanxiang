extends RefCounted
## Daily mode saves this journal. The tour uses a separate in-memory instance.

const SPECIES_COUNT := 3
const DISPLAY_COUNT := 2
const RECORD_REWARD := 3
const DISPLAY_PRICE := 3
const ALL_SPECIES := (1 << SPECIES_COUNT) - 1

var coins: int = 0
var records: int = 0
var owned: int = 0
var placed: int = -1
var visit_seen: bool = false
var found_curios := 0
var curios_on_tray := 0
var dates: Array[String] = ["", "", ""]


func record_species(i: int, date: String) -> bool:
	if i < 0 or i >= SPECIES_COUNT or (records & (1 << i)) != 0:
		return false
	var stamp := date.strip_edges()
	if stamp.is_empty() or stamp.length() > 64:
		return false
	records |= 1 << i
	dates[i] = stamp
	coins += RECORD_REWARD
	return true


func exchange(i: int) -> bool:
	if i < 0 or i >= DISPLAY_COUNT:
		return false
	if (owned & (1 << i)) == 0:
		if coins < DISPLAY_PRICE:
			return false
		coins -= DISPLAY_PRICE
		owned |= 1 << i
	placed = i
	return true


func can_visit() -> bool:
	return records == ALL_SPECIES and not visit_seen


func finish_visit() -> bool:
	if not can_visit():
		return false
	visit_seen = true
	return true


func pick_up_curio(index: int) -> bool:
	if index < 0 or index >= 2 or (found_curios & (1 << index)) != 0:
		return false
	found_curios |= 1 << index
	return true


func place_curios() -> bool:
	if found_curios == curios_on_tray:
		return false
	curios_on_tray = found_curios
	return true


func write_file(path: String) -> bool:
	if path.is_empty():
		return false
	var contents := JSON.stringify({
		"version": 1, "records": records, "coins": coins, "dates": dates,
		"owned": owned, "placed": placed, "visit_seen": visit_seen,
		"found_curios": found_curios, "curios_on_tray": curios_on_tray
	})
	if not _replace(path, contents):
		return false
	# The purchase is already committed even if the backup cannot be refreshed.
	_replace(path + ".bak", contents)
	return true


func _replace(path: String, contents: String) -> bool:
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(contents)
	file.flush()
	var complete := file.get_error() == OK and file.get_position() == contents.to_utf8_buffer().size()
	file.close()
	if complete and DirAccess.rename_absolute(temp, path) == OK:
		return true
	DirAccess.remove_absolute(temp)
	return false


func read_file(path: String) -> bool:
	if path.is_empty():
		return false
	var data := _read_valid(path)
	if data.is_empty():
		data = _read_valid(path + ".bak")
	if data.is_empty():
		return false
	records = int(data.records)
	coins = int(data.coins)
	owned = int(data.owned)
	placed = int(data.placed)
	visit_seen = data.visit_seen
	found_curios = int(data.get("found_curios", 0))
	curios_on_tray = int(data.get("curios_on_tray", 0))
	dates.assign(data.dates)
	return true


func _read_valid(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 4096:
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	if not _integer_in(data.get("version"), 1, 1) or not _integer_in(data.get("records"), 0, ALL_SPECIES):
		return {}
	if not _integer_in(data.get("owned"), 0, (1 << DISPLAY_COUNT) - 1) or not _integer_in(data.get("placed"), -1, DISPLAY_COUNT - 1):
		return {}
	if not _integer_in(data.get("coins"), 0, SPECIES_COUNT * RECORD_REWARD):
		return {}
	var found = data.get("found_curios", 0)
	var on_tray = data.get("curios_on_tray", 0)
	if not _integer_in(found, 0, 3) or not _integer_in(on_tray, 0, 3):
		return {}
	if (int(on_tray) & ~int(found)) != 0:
		return {}
	if not data.get("dates") is Array or data.dates.size() != SPECIES_COUNT or not data.get("visit_seen") is bool:
		return {}
	var record_bits := int(data.records)
	var owned_bits := int(data.owned)
	var slot := int(data.placed)
	if data.visit_seen and record_bits != ALL_SPECIES:
		return {}
	if (slot == -1 and owned_bits != 0) or (slot >= 0 and (owned_bits & (1 << slot)) == 0):
		return {}
	# Cross-check the saved balance against all possible rewards and purchases.
	var balance := 0
	for i in SPECIES_COUNT:
		var stamp: Variant = data.dates[i]
		if not stamp is String:
			return {}
		if (record_bits & (1 << i)) != 0:
			if stamp.strip_edges().is_empty() or stamp.length() > 64:
				return {}
			balance += RECORD_REWARD
		elif not stamp.is_empty():
			return {}
	for i in DISPLAY_COUNT:
		if (owned_bits & (1 << i)) != 0:
			balance -= DISPLAY_PRICE
	return data if balance == int(data.coins) else {}


func _integer_in(value: Variant, minimum: int, maximum: int) -> bool:
	return (typeof(value) in [TYPE_INT, TYPE_FLOAT] and value >= minimum and value <= maximum
		and value == int(value))
