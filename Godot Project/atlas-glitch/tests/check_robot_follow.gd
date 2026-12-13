extends SceneTree
var failed := false
func check(ok:bool,message:String):
 if ok:print("PASS ",message)
 else:
  failed=true
  push_error(message)
func frames(n:int):
 for i in n:await physics_frame
func _initialize():run.call_deferred()
func run():
 var game=load("res://scenes/habitats.tscn").instantiate()
 root.add_child(game)
 await frames(5)
 game.set_physics_process(false)
 var c=game.robot_companion
 var robot=c.model
 var old=robot.global_position
 await frames(900)
 var distance:float=Vector2(robot.position.x-game.player.position.x,robot.position.z-game.player.position.z).length()
 check(robot.global_position.distance_to(old)>1.5,"robot follows from original placement")
 check(distance>=1.7 and distance<2.5,"stops about two metres from player")
 var stopped:Vector3=robot.global_position
 await frames(120)
 check(robot.global_position.distance_to(stopped)<.06,"settles without stop/start jitter")
 check(absf(robot.global_position.y)<.006,"feet root remains on floor")
 game.switch_to(0)
 var paused:Vector3=robot.global_position
 await frames(60)
 check(robot.global_position==paused and c.collision_layer==0,"hidden-room companion pauses and releases collision")
 game.switch_to(1)
 check(c.collision_layer==1,"collision restored on return")
 game.player.position=Vector3(2.25,3.0,3.5)
 await frames(90)
 paused=robot.global_position
 await frames(60)
 check(robot.global_position.distance_to(paused)<.02,"waits on floor for elevated player")
 # A temporary obstacle directly across the route forces a detour.
 robot.global_position=Vector3(-2.1,0,2.1)
 c.velocity=Vector3.ZERO
 c.following=false
 c.route.clear()
 c._plan_in=0.0
 game.player.position=Vector3(2.35,.87,2.1)
 var block=game.solid("FollowTestObstacle",Vector3(0,.75,2.1),Vector3(.55,1.5,1.2))
 await frames(3)
 var detoured:=false
 var safe:=true
 for i in 1800:
  await frames(1)
  if absf(robot.position.z-2.1)>.75:detoured=true
  var d:=Vector2(robot.position.x-game.player.position.x,robot.position.z-game.player.position.z).length()
  if d<1.65:safe=false
 distance=Vector2(robot.position.x-game.player.position.x,robot.position.z-game.player.position.z).length()
 check(detoured and distance<2.5,"routes around an obstructing piece of furniture")
 check(safe,"does not crowd player during detour")
 block.queue_free()
 await frames(3)
 # Approaching a stationary robot prompts it to yield when space is available.
 robot.global_position=Vector3(-1.0,0,2.6)
 c.velocity=Vector3.ZERO
 c.route.clear()
 c._plan_in=0.0
 game.player.position=Vector3(.25,.87,2.6)
 await frames(420)
 distance=Vector2(robot.position.x-game.player.position.x,robot.position.z-game.player.position.z).length()
 check(distance>1.7,"backs away from an approaching player when route is clear")
 # Neutral and swing poses must retain the authored joint origins.
 c.pose_walk(0,0)
 for bone in [c._body_bone,c._left_bone,c._right_bone]:
  check(c.skeleton.get_bone_pose_position(bone).is_equal_approx(c.skeleton.get_bone_rest(bone).origin),"neutral pose preserves joint origin")
 c.pose_walk(PI/2,1)
 var l:Vector3=c.skeleton.get_bone_pose_position(c._left_bone)-c.skeleton.get_bone_rest(c._left_bone).origin
 var r:Vector3=c.skeleton.get_bone_pose_position(c._right_bone)-c.skeleton.get_bone_rest(c._right_bone).origin
 check(absf(l.y)<.001 and r.y>.04,"one planted foot and one lifted foot")
 quit(1 if failed else 0)
