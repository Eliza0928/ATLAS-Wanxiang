extends "res://scripts/abyss_tides_v009.gd"
## The v009 room is also the comparison view. Keep its save and input bindings independent.
var lumen := Node3D.new()
var lumen_enabled := false
var library := preload("res://scripts/abyss_library_v010.gd").new()
var observatory := preload("res://scripts/abyss_observatory_v010.gd").new()
var starlight := preload("res://scripts/abyss_starlight_v010.gd").new()
var hull := preload("res://scripts/abyss_hull_v010.gd").new()
var teahouse := preload("res://scripts/abyss_tea_v010.gd").new()
var _prior_furniture: Array[Node3D] = []
var _lumen_ready := false


func _ready() -> void:
	if save_path == "user://abyss_growth_v005.json":
		save_path = "user://abyss_lumen_v010.json"
	super._ready()
	lumen.name = "Lumen010"
	add_child(lumen)
	lumen.hide()
	for label in ["Gallery008","Desk008","Tea008"]:
		var prior := studio.find_child(label,true,false) as Node3D
		if prior: _prior_furniture.append(prior)
	_lumen_ready = tides_enabled and _prior_furniture.size() == 3 and hull.setup(self,lumen) \
			and library.setup(self,lumen) and observatory.setup(self,lumen) \
			and starlight.setup(self,lumen) and teahouse.setup(self,lumen)
	if not _lumen_ready:
		push_warning("Incomplete v010 pass. Keeping the entire v009 room active.")
		readout.toast("舱内新陈设尚未全部导入，当前显示 v009",3.)
		return
	set_lumen(true)


func set_lumen(enabled: bool) -> void:
	if not _lumen_ready: return
	for item in _prior_furniture: item.visible = not enabled
	hull.set_enabled(enabled)
	library.set_enabled(enabled)
	observatory.set_enabled(enabled)
	starlight.set_enabled(enabled)
	teahouse.set_enabled(enabled)
	lumen.visible = enabled
	lumen_enabled = enabled


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not initialized or not lumen_enabled or rewards.book.visible: return
	teahouse.advance(delta)
	starlight.advance(delta)
	hull.advance(delta)


func _unhandled_input(event: InputEvent) -> void:
	if initialized and rewards.book.visible: return
	if event is InputEventKey and event.pressed and event.keycode == KEY_P:
		if not event.echo and _lumen_ready:
			set_lumen(not lumen_enabled)
			readout.toast("星海卧舱 · v010" if lumen_enabled else "潮汐卧舱 · v009",1.6)
		get_viewport().set_input_as_handled()
		return
	super._unhandled_input(event)
