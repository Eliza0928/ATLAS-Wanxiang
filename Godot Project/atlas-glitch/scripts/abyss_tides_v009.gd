extends "res://scripts/abyss_studio_v008.gd"
## Seven single-image V2Fun models. The original v008 pass remains active underneath.
var tides := Node3D.new()
var tides_enabled := false
var visitors := preload("res://scripts/abyss_fish_v009.gd").new()
var sleep_set := preload("res://scripts/abyss_sleep_v009.gd").new()
var ornaments := preload("res://scripts/abyss_mariner_v009.gd").new()
var _replaced: Array[Node3D] = []
var _installed := false


func _ready() -> void:
	if save_path == "user://abyss_growth_v005.json":
		save_path = "user://abyss_tides_v009.json"
	super._ready()
	tides.name = "Tides009"
	add_child(tides)
	tides.hide()
	visitors.set_enabled(false)
	visitors.setup(self)
	for label in ["AbyssShellBed", "AbyssPendulum"]:
		var original := $Layout.find_child(label,true,false) as Node3D
		if original: _replaced.append(original)
	_installed = studio_enabled and _replaced.size() == 2 and visitors.bodies.size() == 5 \
			and sleep_set.setup(tides) and ornaments.setup(tides)
	if not _installed:
		push_warning("Incomplete v009 model set. Keeping the v008 room visible.")
		readout.toast("新模型尚未全部导入，当前显示深海研究室 v008",3.2)
		return
	set_tides(true)


func set_tides(enabled: bool) -> void:
	if not _installed: return
	for original in _replaced:
		original.visible = not enabled
	tides.visible = enabled
	visitors.set_enabled(enabled)
	tides_enabled = enabled


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not initialized or not tides_enabled or rewards.book.visible: return
	ornaments.advance(delta)
	visitors.advance(delta)


func _unhandled_input(event: InputEvent) -> void:
	if initialized and rewards.book.visible: return
	if event is InputEventKey and event.pressed and event.keycode == KEY_P:
		if not event.echo and _installed:
			set_tides(not tides_enabled)
			readout.toast("潮汐卧舱 · v009" if tides_enabled else "深海研究室 · v008",1.6)
		get_viewport().set_input_as_handled()
		return
	super._unhandled_input(event)
