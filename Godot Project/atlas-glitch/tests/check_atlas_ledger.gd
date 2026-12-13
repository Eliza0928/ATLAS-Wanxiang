extends SceneTree

class TestLedger:
	extends "res://scripts/atlas_ledger.gd"

	var time := 2000000000
	var day := "2026-12-13"
	var simulate_full_disk := false

	func _today() -> String:
		return day

	func _now() -> int:
		return time

	func _replace(path: String, contents: String) -> bool:
		return not simulate_full_disk and super._replace(path, contents)


var path := "user://test_atlas_ledger_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var checks := 0
var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, name: String) -> void:
	checks += 1
	if not ok:
		errors.append(name)
		print("FAIL ", name)


func _run() -> void:
	var ledger := TestLedger.new()
	check(ledger.open(path) == "" and ledger.active == 0 and ledger.items.size() == 6, "new residents")
	check(ledger.profiles[0].history.is_empty() and ledger.profiles[0].mail.is_empty(), "no simulated activity")
	check(not ledger.switch_user(-1).is_empty() and not ledger.switch_user(3).is_empty(), "reject unknown resident")
	check(not ledger.create_item(0, "  ", "", 2).is_empty() and not ledger.create_item(6, "x", "", 1).is_empty(), "reject empty title / unknown kind")
	check(not ledger.create_item(0, "X", "x".repeat(513), 0).is_empty(), "limit prompt")
	check(not ledger.create_item(1, "鸢尾灯", "", 4).is_empty(), "early glaze stays locked")
	var lock := path + ".lock"
	var marker := lock.path_join("pid_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(marker)
	check(ledger.switch_user(1) != "" and ledger.active == 0, "active writer cannot be displaced")
	DirAccess.remove_absolute(marker)
	DirAccess.make_dir_absolute(lock.path_join("pid_2000000000"))
	check(ledger.visit(2) == "" and not DirAccess.dir_exists_absolute(lock), "restart after writer crash")
	check(ledger.create_item(2, " 雾气里的沙漏 ", "乳白的细沙", 3) == "", "create from model")
	check(ledger.items.size() == 7 and ledger.profiles[0].coins == 90 and ledger.find_item(7).author == 0, "single cost and authorship")
	check(ledger.place(7, 1, -15) == "" and ledger.find_item(7).angle == 345 and ledger.find_item(6).spot == -1, "replace occupied slot")
	check(ledger.place(7, -1, 360) == "" and ledger.find_item(7).spot == -1, "store a work")
	check(ledger.place(7, 2, 90, -12, 12) == "" and not ledger.place(7, 3, 0).is_empty(), "legal placement only")
	check(ledger.place(7, 2, 0, 13, -3) != "" and ledger.find_item(7).dx == -12 and ledger.find_item(7).dz == 12, "centimetre offsets")
	check(ledger.list_item(7, 121) == "" and not ledger.buy(7).is_empty(), "cannot buy own listing")
	check(not ledger.gift(7, 1).is_empty() and not ledger.list_item(7, -1).is_empty(), "listed gift and negative price rejected")
	check(ledger.switch_user(1) == "" and not ledger.buy(7).is_empty(), "insufficient balance")
	check(not ledger.place(7, 0, 0).is_empty() and not ledger.list_item(7, 0).is_empty(), "visitor cannot touch listing")
	check(ledger.switch_user(0) == "" and ledger.list_item(7, 45) == "" and ledger.switch_user(1) == "", "change price and resident")

	var stale := TestLedger.new()
	check(stale.open(path) == "" and stale.active == 1, "second view")
	ledger.simulate_full_disk = true
	check(not ledger.buy(7).is_empty() and ledger.profiles[1].coins == 120 and ledger.find_item(7).owner == 0, "failed payment rolled back")
	ledger.simulate_full_disk = false
	check(ledger.buy(7) == "", "purchase")
	check(ledger.profiles[0].coins == 135 and ledger.profiles[1].coins == 75, "two-sided settlement")
	check(ledger.find_item(7).author == 0 and ledger.find_item(7).owner == 1 and ledger.find_item(7).price == 0 and ledger.find_item(7).spot == -1, "ownership changes, author retained")
	check(ledger.find_item(7).dx == 0 and ledger.find_item(7).dz == 0 and ledger.find_item(7).angle == 0, "buyer receives unplaced item")
	check(not ledger.buy(7).is_empty() and not stale.buy(7).is_empty(), "repeated and outdated purchases both fail")
	check(stale.open(path) == "" and stale.profiles[1].coins == 75 and stale.find_item(7).owner == 1, "reload settlement")
	check(ledger.visit(0) == "" and ledger.profiles[0].visits == 1 and not ledger.visit(1).is_empty(), "visit another resident")
	check(not ledger.send_note(0, " ").is_empty() and not ledger.send_note(0, "哈".repeat(121)).is_empty(), "note length")
	check(ledger.send_note(0, "  谢谢你的沙漏  ") == "" and "谢谢你的沙漏" in ledger.profiles[0].mail[0], "delivery")
	check(ledger.gift(7, 2) == "" and ledger.find_item(7).owner == 2 and ledger.find_item(7).author == 0, "gift preserves creator")
	check(not ledger.gift(7, 2).is_empty() and not ledger.list_item(7, 3).is_empty(), "previous owner loses access")
	check(ledger.switch_user(2) == "" and ledger.list_item(7, 20) == "" and ledger.list_item(7, 0) == "" and ledger.find_item(7).price == 0, "delist")
	check(not ledger.earn("orbit").is_empty() and ledger.earn("garden") == "", "resident-specific task")
	check(ledger.task_wait() == 20 and not ledger.earn("garden").is_empty(), "reward cooldown")
	var reopened := TestLedger.new()
	check(reopened.open(path) == "" and reopened.task_wait() == 20 and reopened.profiles[2].coins == 135, "cooldown survives restart")
	for i in 11:
		reopened.time += 20
		check(reopened.earn("garden") == "", "repeat task %d" % i)
	check(reopened.task_wait() == -1 and not reopened.earn("garden").is_empty() and reopened.level(2) == 5, "daily cap and max level")
	var designs := TestLedger.new()
	check(designs.open(path + ".glazes") == "", "open separate progression profile")
	check(designs.earn_activity(1) == "" and designs.profiles[0].coins == 135 and designs.profiles[1].coins == 120, "native visitor earns in own wallet")
	for i in range(1, 12):
		designs.time += 21
		check(designs.earn("observe") == "", "progress task %d" % i)
		if (i + 1) % 3 == 0:
			var tint := designs.level(0) + 2
			check(designs.create_item(0, "海灯", "", tint) == "", "unlock glaze %d" % tint)
	reopened.day = "2026-12-14"
	reopened.time += 86400
	check(reopened.earn("garden") == "" and reopened.profiles[2].tasks_today == 1, "daily reset")
	var before: int = reopened.profiles[2].coins
	var ticks_ok := true
	for i in 135:
		if reopened.tick_minute() != "":
			ticks_ok = false
		if i == 13:
			check(reopened.profiles[2].coins == before, "no early stay reward")
		if i == 14:
			check(reopened.profiles[2].coins == before + 10, "quarter-hour reward")
	check(ticks_ok and reopened.profiles[2].coins == before + 80 and reopened.profiles[2].minutes == 135, "stay cap")
	check(reopened.switch_user(0) == "" and reopened.earn("observe") == "", "independent cooldowns and wallet")
	check(reopened.switch_user(1) == "" and reopened.earn("orbit") == "", "remaining resident task")
	var recovered := TestLedger.new()
	_write("broken")
	check(recovered.open(path) == "" and recovered.find_item(7).owner == 2 and recovered.profiles[1].coins == 90, "recover from backup")
	check(recovered.place(7, 0, 0) != "" and recovered.visit(2) == "", "commit after recovery")
	var snapshot: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	DirAccess.remove_absolute(path + ".bak")
	var duplicate := snapshot.duplicate(true)
	duplicate.items[2].spot = duplicate.items[4].spot
	_write(JSON.stringify(duplicate))
	check(recovered.open(path) != "", "reject overlapping display positions")
	for change in [{"price": -1}, {"owner": 3}, {"kind": 7}, {"id": 3}, {"spot": 3}, {"angle": true}, {"dx": 13}]:
		var invalid := snapshot.duplicate(true)
		invalid.items[0].merge(change, true)
		_write(JSON.stringify(invalid))
		check(recovered.open(path) != "", "reject malformed object " + JSON.stringify(change))
	snapshot.items[0].erase("dx")
	snapshot.items[0].erase("dz")
	_write(JSON.stringify(snapshot))
	check(recovered.open(path) == "" and recovered.find_item(1).dx == 0 and recovered.find_item(1).dz == 0, "legacy item offsets")
	snapshot.profiles[0].coins += 1
	_write(JSON.stringify(snapshot))
	check(recovered.open(path) != "" and recovered.profiles[0].coins == 150, "reject invented balance, keep last good state")
	for suffix in ["", ".bak", ".tmp", ".bak.tmp", ".glazes", ".glazes.bak"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
	print("AGENT_RESULT ", JSON.stringify({"success": errors.is_empty(), "count": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _write(contents: String, output := "") -> void:
	var file := FileAccess.open(path if output.is_empty() else output, FileAccess.WRITE)
	file.store_string(contents)
	file.close()
