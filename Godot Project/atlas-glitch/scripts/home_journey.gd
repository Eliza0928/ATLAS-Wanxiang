extends RefCounted

## Read the existing room saves through their owners. No separate journey save.
const STEPS := ["按 T 定位投喂点，再按 F 投喂", "在驾驶舱清理 1 颗陨石", "按 T 把茶杯摆到书桌上"]
const ROUTES := ["深海共生舱投喂鱼群", "轨道观星站清理陨石", "云端花园布置书桌"]
const FEEDER_SPECIES := 1 << 2


static func completed(game: Node, room: int) -> bool:
	match room:
		0:
			var wrist = game.wrist_terminal
			if wrist != null and (wrist.records > 0 or wrist.star_chart):
				return true
			# The daily catalogue can predate the wrist save. Its third bit is
			# the lionfish discovered at the feeder, even after a chart trade.
			var sea = game.abyss_update
			return sea != null and not sea.demo and (sea.caught() & FEEDER_SPECIES) != 0
		1:
			return game.orbit_cleanup != null and game.orbit_cleanup.total > 0
		2:
			return game.garden_market != null and not game.garden_market.data.placed.is_empty()
	return false


static func count(game: Node) -> int:
	var done := 0
	for room in STEPS.size():
		if completed(game, room):
			done += 1
	return done


static func detail(game: Node, room: int) -> String:
	if room < 0 or room >= STEPS.size():
		return ""
	if not completed(game, room):
		return STEPS[room]
	match room:
		0:
			var wrist = game.wrist_terminal
			if wrist != null and wrist.star_chart:
				return "已用观察记录换得居民星图"
			if wrist != null and wrist.records > 0:
				return "已投喂 · 观察记录 %d 份" % wrist.records
			return "已在投喂点发现狮子鱼"
		1:
			return "已清理 %d 颗陨石" % game.orbit_cleanup.total
		2:
			var market = game.garden_market
			return "书桌上摆着%s" % market.ITEMS[market.data.placed][0]
	return ""


static func hint(game: Node) -> String:
	var room: int = game.world
	if not completed(game, room):
		match room:
			0:
				if game.wrist_terminal != null and game.wrist_terminal.guiding:
					return "靠近并对准投喂点，按 F 投喂鱼群"
				return "按 T 定位投喂点，靠近后按 F 投喂鱼群"
			1:
				if game.seated:
					return "按 X 关闭舱盖，清理 1 颗陨石" if game.canopy_open else "清理 1 颗陨石"
				return "按 F 进入驾驶舱，按 X 关舱清理陨石" if game.canopy_open else "按 F 打开驾驶舱，再按 F 入座清理陨石"
			2:
				return "按 T 打开腕端，把枝间茶杯摆到书桌上"
	for offset in range(1, STEPS.size()):
		var next := (room + offset) % STEPS.size()
		if not completed(game, next):
			return "长按 Tab 前往" + ROUTES[next]
	return "长按 Tab 查看三境纪念章"
