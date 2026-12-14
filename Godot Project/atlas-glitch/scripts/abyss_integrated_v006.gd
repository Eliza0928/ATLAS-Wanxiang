extends "res://scripts/abyss_journal_v011.gd"
signal feeder_used
var window_rays: ShaderMaterial

## Main game owns camera, locomotion, pickup, room switching and interaction.
func _ready():
	super._ready()
	_enter_daily()
	# Add the window scatter after the gallery lights and reef exist. Its depth
	# cap keeps the rays behind opaque foreground details, even from a chair.
	var pane := MeshInstance3D.new()
	pane.name = "WindowRays"
	var quad := QuadMesh.new()
	quad.size = Vector2(2.,2.)
	pane.mesh = quad
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pane.extra_cull_margin = 24.
	window_rays = ShaderMaterial.new()
	window_rays.shader = preload("res://shaders/abyss_window_veil_v014.gdshader")
	window_rays.render_priority = -1
	pane.material_override = window_rays
	add_child(pane)
	update_water(0.0)
	touring = false
	$Camera3D.current = false
	camera = host.camera
	$HUD/Controls.hide()
	$HUD/Reticle.hide()
	$HUD/Prompt.hide()
	readout.hide()
	journal_ui.shared_hud = true
	journal_ui.field_feedback.connect(host.info)
	$MarineDesk.shared_hud = true
	set_process_unhandled_input(false)

func set_look(mode: int) -> void:
	super.set_look(mode)
	# The base scenes also call set_look while building their lights in _ready().
	if host and $WorldEnvironment.has_meta("sea_environment"):
		preload("res://scripts/abyss_atmosphere.gd").apply_palette(host)

func update_water(delta: float) -> void:
	super.update_water(delta)
	# This clock advances both in free movement and while observing from a seat.
	if window_rays:
		window_rays.set_shader_parameter("seconds",t)
		window_rays.set_shader_parameter("violet",float(mood))
		giants.light_surface(self)

func _physics_process(delta):
	if host.world != 0: return
	carrying = host.held == "Beacon"
	super._physics_process(delta)
	readout.ribbon.hide()
	if readout.status_left > 0 and not readout.status.is_empty():
		host.info(readout.status.replace("按 G", "按 F"))
		readout.status_left = 0
func _update_labels(delta):
	super._update_labels(delta)
	if initialized: readout.ribbon.hide()
func interact_site() -> bool:
	if not $Beachcombing.prompt().is_empty():
		$Beachcombing.interact_curio()
		return true
	if _at_desk():
		_enter_desk()
		return true
	var site := _target_site()
	if site < 0 and _at_window():
		if pending_visit: _start_visit()
		elif tracking: _stop_focus()
		else: _start_focus()
		return true
	if site < 0: return false
	if site == 1 and (host.focus == "Beacon" or host.held == "Beacon"):
		if (caught() & 2)==0: _observe()
		return false
	if site == 2: food_until = clock + 9.0
	_observe()
	if site == 2: feeder_used.emit()
	return true
func interaction_hint() -> String:
	var curio: String = $Beachcombing.prompt()
	if not curio.is_empty(): return curio
	var site := _target_site()
	if _at_desk(): return "F 翻阅手记 / N 海洋访客名册"
	if site < 0 and _at_window(): return "F 窗前观察"
	if site < 0: return ""
	if site == 1:
		if host.focus != "Beacon": return "F 观察水母灯 / 召回黄吊鱼"
		return "F 拾取水母 / 发现黄吊鱼" if (caught()&2)==0 else "F 拾取水母"
	if site == 2: return "F 投喂 / 召回狮子鱼"
	return "F 观察珊瑚 / 召回鹦嘴鱼"
func toggle_book():
	if rewards.book.visible: _close_catalog()
	else: _show_catalog()
func menu_open() -> bool:
	return rewards.book.visible or journal_ui.is_desk_open() or $MarineDesk.is_roster_open()

func close_book_for_room():
	$MarineDesk._close_register(false)
	$MarineDesk._hint.hide()
	if journal_ui.is_desk_open(): _leave_desk()
	if rewards.book.visible: _close_catalog()
