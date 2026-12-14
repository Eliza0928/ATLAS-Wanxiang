extends Node3D
## A single, reusable physical postcard. No player inventory or save data.

const PRESS := preload("res://models/abyss_fish_press_v001.glb")
const METAL := preload("res://shaders/abyss_press_v015.gdshader")
const DESK := preload("res://scripts/abyss_marine_desk.gd")
const FEED_END := 1.02
const READ_START := 1.72
const SETTLE := 5.60
const END := 6.54
const CARD_SIZE := Vector2(0.113, 0.071)
const TRAY := Vector3(-0.032, 0.0515, 0.036)
const TILT := -1.465
const ABOVE_TRAY := Vector3(-0.032, 0.21, 0.095)

var metal := ShaderMaterial.new()
var printed := ""
var elapsed := -1.0
var reading_point := ABOVE_TRAY
var card := MeshInstance3D.new()
var paper := StandardMaterial3D.new()
var glow := OmniLight3D.new()
var plate := SubViewport.new()
var design := Postcard.new()


class Postcard extends Control:
	const INK := Color("#143b47")
	const JADE := Color("#167c7c")
	const FOIL := Color("#b38542")
	const SHELL := Color("#fff2d5")
	const RUST := Color("#bd5742")
	var face := SystemFont.new()
	var key := ""

	func _ready() -> void:
		face.font_names = PackedStringArray(["Microsoft YaHei UI", "PingFang SC", "Noto Sans CJK SC"])
		face.font_weight = 650

	func _draw() -> void:
		if key.is_empty():
			return
		var index := DESK.SPECIES.keys().find(key)
		draw_rect(Rect2(0, 0, 720, 452), SHELL)
		draw_rect(Rect2(12, 12, 696, 428), INK, false, 4.0)
		draw_rect(Rect2(20, 20, 680, 412), FOIL, false, 2.0)
		draw_rect(Rect2(30, 30, 660, 57), INK)
		draw_string(face, Vector2(48, 71), "ATLAS   /   ABYSS", HORIZONTAL_ALIGNMENT_LEFT, 430, 35, SHELL)
		draw_string(face, Vector2(422, 69), "海洋来信", HORIZONTAL_ALIGNMENT_RIGHT, 245, 32, SHELL)
		draw_rect(Rect2(30, 95, 660, 241), Color("#d5e7dc"))
		for i in 9:
			var line := PackedVector2Array()
			for x in range(30, 691, 6):
				line.append(Vector2(x, 114 + i * 25 + 6 * sin(x * .034 + i * .43)))
			draw_polyline(line, Color("#92c6b8"), 2.0, true)
		var tile := Rect2((index % 5) * 240, floori(index / 5.0) * 132, 240, 132)
		draw_texture_rect_region(DESK.PORTRAITS, Rect2(145, 96, 430, 236.5), tile)
		draw_line(Vector2(30, 345), Vector2(690, 345), FOIL, 3.0)
		draw_string(face, Vector2(42, 409), str(DESK.SPECIES[key]), HORIZONTAL_ALIGNMENT_LEFT, 460, 55, INK)
		draw_string(face, Vector2(461, 402), "No. %02d" % (index + 1), HORIZONTAL_ALIGNMENT_RIGHT, 126, 33, JADE)
		var seal := Vector2(642, 388)
		draw_arc(seal, 33.0, 0.0, TAU, 48, RUST, 4.0, true)
		for i in range(-3, 4):
			var tip := seal + Vector2(0, -19).rotated(.35 * i)
			draw_line(seal + Vector2(0, 14), tip, RUST, 3.2, true)
			draw_circle(tip, 3.8, RUST)


func _ready() -> void:
	var model := PRESS.instantiate() as Node3D
	add_child(model)
	var body := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var original := body.get_active_material(0) as BaseMaterial3D
	metal.shader = METAL
	metal.set_shader_parameter("pigment", original.albedo_texture)
	metal.set_shader_parameter("finish", original.roughness_texture)
	body.material_override = metal
	body.extra_cull_margin = 0.32
	glow.name = "InkLight"
	add_child(glow)
	glow.position = Vector3(-.032, .126, .060)
	glow.light_color = Color("#ffdda4")
	glow.light_energy = 0.0
	glow.omni_range = .29
	glow.light_specular = .32
	glow.light_volumetric_fog_energy = 0.0
	# The card's texture is drawn once per impression, never every frame.
	plate.name = "Impression"
	plate.disable_3d = true
	plate.size = Vector2i(720, 452)
	plate.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(plate)
	plate.add_child(design)
	design.size = plate.size
	var face := QuadMesh.new()
	face.size = CARD_SIZE
	paper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paper.albedo_texture = plate.get_texture()
	paper.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	face.material = paper
	card.name = "VisitorPostcard"
	card.mesh = face
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.hide()
	add_child(card)


func in_reach(eye: Camera3D) -> bool:
	var offset := to_global(Vector3(-.032, .067, 0.0)) - eye.global_position
	return is_visible_in_tree() and offset.y < 0.0 and offset.length() < 1.65 and offset.normalized().dot(-eye.global_basis.z) > .90


func imprint(key: String, eye: Camera3D) -> bool:
	if not DESK.SPECIES.has(key) or (elapsed >= 0.0 and elapsed < READ_START):
		return false
	# The desk collision keeps a swimming player at least 1.32 m away.
	# Let the paper float into reach. Fix the destination on the key press,
	# so moving away leaves the card in the room and the camera stays free.
	var distance := eye.global_position.distance_to(to_global(ABOVE_TRAY))
	var target := to_local(eye.global_position - eye.global_basis.z * .416 + eye.global_basis.y * .11)
	target.y = maxf(target.y, .17)
	reading_point = ABOVE_TRAY.lerp(target, smoothstep(.60, .98, distance))
	printed = key
	design.key = key
	design.queue_redraw()
	plate.render_target_update_mode = SubViewport.UPDATE_ONCE
	elapsed = 0.0
	card.hide()
	return true


func advance(delta: float, eye: Camera3D) -> void:
	if elapsed < 0.0 or elapsed >= END:
		return
	elapsed = minf(END, elapsed + delta)
	var spin := smoothstep(0.0, FEED_END, elapsed)
	var flare := sin(PI * spin)
	metal.set_shader_parameter("turn", TAU * spin if spin < 1.0 else 0.0)
	metal.set_shader_parameter("light", 0.62 * flare)
	glow.light_energy = .21 * flare
	var feed := smoothstep(.12, FEED_END, elapsed)
	if feed < .002:
		return
	card.show()
	var lift := smoothstep(FEED_END, READ_START, elapsed) * (1.0 - smoothstep(SETTLE, END, elapsed))
	var viewer := to_local(eye.global_position) - reading_point
	var yaw := clampf(atan2(viewer.x, maxf(.05, viewer.z)), -.95, .95)
	var pitch := clampf(atan2(viewer.y, maxf(.07, Vector2(viewer.x, viewer.z).length())), -.45, 1.42)
	# The paper emerges from under the roller, floats up to read, then lands
	# on the sloping platen. Reveal successive rows rather than squashing the art.
	var guide := TRAY + Vector3(0, .0038, -.0353) * (1.0 - feed)
	var raised := reading_point + Vector3.UP * (.006 * sin(3.0 * elapsed))
	card.position = guide.lerp(raised, lift) + Vector3.BACK * .045 * sin(PI * lift)
	card.rotation = Vector3(lerpf(TILT, -pitch, lift), yaw * lift, 0.0)
	# The press body is scaled to fit between the timer and player artwork.
	# Restore postcard reading size only when it rises from the roller.
	card.scale = Vector3(1.0, feed, 1.0) * lerpf(1.0, 1.54 / scale.x, lift)
	paper.uv1_scale = Vector3(1.0, feed, 1.0)
	paper.uv1_offset = Vector3(0, 1.0 - feed, 0.0)
