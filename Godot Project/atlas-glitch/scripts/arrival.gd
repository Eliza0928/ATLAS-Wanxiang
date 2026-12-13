extends Control

const Art = preload("res://scripts/atlas_art.gd")
const HABITATS := "res://scenes/habitats.tscn"
var progress := 0.0
var phase := 0.0
var failed := false

# Load compiled art first, keeping it alive until the live scene takes ownership.
# Construct script and scene resources on the main thread.
const ART_PATHS := [
	"res://models/cloud_garden_v021.glb",
	"res://models/abyss_v002.glb",
	"res://models/orbit_v002.glb",
	"res://models/orbit_flight_simulator_v006.glb",
	"res://models/orbit_sleep_pod_v006.glb",
	"res://models/spaceship_colaid1_source.glb",
	"res://models/player_character_v001.glb",
]
var loaded: Array[Resource] = []
var next := 0
var waiting := false

func _ready():
	if not ResourceLoader.exists(ART_PATHS[0]): fail_load()

func fail_load():
	push_error("ATLAS 居所加载失败，请检查运行资源。")
	failed = true
	set_process(false)
	queue_redraw()

func _process(delta):
	phase += delta
	queue_redraw()
	if next == ART_PATHS.size():
		set_process(false)
		if get_tree().change_scene_to_file(HABITATS) != OK: fail_load()
		return
	var path: String = ART_PATHS[next]
	if not waiting:
		if ResourceLoader.load_threaded_request(path, "PackedScene") != OK:
			fail_load()
			return
		waiting = true
	var status := []
	var state := ResourceLoader.load_threaded_get_status(path,status)
	if not status.is_empty(): progress = (next + float(status[0])) / (ART_PATHS.size() + 1.)
	if state == ResourceLoader.THREAD_LOAD_LOADED:
		var resource := ResourceLoader.load_threaded_get(path)
		if resource == null:
			fail_load()
			return
		loaded.append(resource)
		waiting = false
		next += 1
	elif state != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		fail_load()

func _draw():
	Art.sky(self,false)
	var here := size * .5
	for i in 4:
		draw_arc(here, 270.0+i*56.0, 0, TAU, 172, Color("18304a80"), 1., true)
	Art.seal(self, here + Vector2(0,-87), 61., [true,true,true], phase*.35)
	Art.write(self, Vector2(0,here.y+16), "A  T  L  A  S", 18, Art.GOLD, size.x, HORIZONTAL_ALIGNMENT_CENTER)
	Art.write(self, Vector2(0,here.y+76), "万 象 居 所", 42, Art.PAPER, size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var start := here + Vector2(-145,120)
	draw_line(start,start+Vector2(290,0),Color("263f56"),2.)
	draw_line(start,start+Vector2(290*progress,0),Art.GOLD,2.)
	var message := "正在准备居所   %d%%" % int(progress * 100)
	if failed: message = "居所载入失败，请检查运行资源包是否完整"
	Art.write(self,Vector2(0,here.y+158), message,16,Art.MUTED,size.x,HORIZONTAL_ALIGNMENT_CENTER)
