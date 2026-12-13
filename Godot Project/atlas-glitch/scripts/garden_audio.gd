extends Node
const WIND = preload("res://audio/garden_wind_v001.wav")
const LEAVES = preload("res://audio/garden_leaves_v001.wav")
const RAIN = preload("res://audio/garden_rain_v001.wav")
const WOOD = preload("res://audio/garden_step_wood_v001.wav")
const GRASS = preload("res://audio/garden_step_grass_v001.wav")
const CUE = preload("res://audio/garden_weather_v001.wav")
var weather
var wind := AudioStreamPlayer.new()
var leaves := AudioStreamPlayer3D.new()
var rain := AudioStreamPlayer3D.new()
var foot := AudioStreamPlayer.new()
var cue := AudioStreamPlayer.new()
var master_level := .7
var muted := false
var step_clock := 0.0
var last_mode := 0
var step_count := 0
var foot_surface := ""
var rain_mix := 0.0
const BUS = "Garden"

func setup(controller):
	name = "GardenAudio"
	weather = controller
	if AudioServer.get_bus_index(BUS)<0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count-1,BUS)
	var config := ConfigFile.new()
	if config.load("user://garden_audio.cfg")==OK:
		master_level = clampf(float(config.get_value("audio","volume",.7)),0,1)
		muted = bool(config.get_value("audio","muted",false))
	for player in [wind,leaves,rain,foot,cue]:
		add_child(player)
		player.bus=BUS
	for pair in [[wind,WIND],[leaves,LEAVES],[rain,RAIN]]:
		var stream: AudioStreamWAV = pair[1].duplicate()
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = stream.data.size()/2
		pair[0].stream = stream
	wind.volume_db=-16
	leaves.position=Vector3(-2,2,-2)
	leaves.unit_size=3
	leaves.max_distance=12
	leaves.volume_db=-15
	rain.position=Vector3(0,2,-5)
	rain.unit_size=5
	rain.max_distance=18
	rain.volume_db=-80
	foot.volume_db=-10
	cue.stream=CUE
	cue.volume_db=-9
	apply_volume()

func set_active(enabled: bool):
	for player in [wind, leaves, rain]:
		if enabled and DisplayServer.get_name() != "headless":
			player.play()
		else:
			player.stop()
	if not enabled:
		foot.stop()
		cue.stop()
		step_clock = 0.0

func apply_volume():
	var index:=AudioServer.get_bus_index(BUS)
	AudioServer.set_bus_volume_db(index,linear_to_db(maxf(master_level,.0001)))
	AudioServer.set_bus_mute(index,muted or master_level<=0)

func save_settings():
	var config:=ConfigFile.new()
	config.set_value("audio","volume",master_level)
	config.set_value("audio","muted",muted)
	config.save("user://garden_audio.cfg")

func set_volume(value:float):
	master_level=clampf(value,0,1)
	apply_volume()
	save_settings()

func set_muted(value:bool):
	muted=value
	apply_volume()
	save_settings()

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_M:set_muted(not muted)
		elif event.keycode in [KEY_EQUAL,KEY_KP_ADD]:set_volume(master_level+.05)
		elif event.keycode in [KEY_MINUS,KEY_KP_SUBTRACT]:set_volume(master_level-.05)

func update_steps(dt:float,position:Vector3,grounded:bool,speed:float):
	if not grounded or speed < .3:
		step_clock = 0
		return
	step_clock+=dt
	if step_clock<(.30 if speed>4.3 else .44):return
	step_clock=0
	step_count+=1
	var grass:=pow(position.x/3.5,2)+pow(position.z/3.25,2)<1
	foot_surface="grass" if grass else "wood"
	foot.stream=GRASS if grass else WOOD
	foot.pitch_scale=1.0+sin(step_count*2.3)*.065
	if DisplayServer.get_name() != "headless": foot.play()

func _process(dt):
	var wet:=clampf(weather.blend-1,0,1)
	rain_mix=move_toward(rain_mix,wet,dt*.7)
	rain.volume_db=linear_to_db(maxf(.0001,rain_mix))-10
	wind.volume_db=lerpf(-16,-19,wet)
	if weather.mode!=last_mode:
		last_mode = weather.mode
		if DisplayServer.get_name() != "headless": cue.play()

func _exit_tree():
	for player in [wind, leaves, rain, foot, cue]:
		player.stop()
		player.stream = null
