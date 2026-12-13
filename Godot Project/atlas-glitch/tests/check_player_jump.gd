extends SceneTree
var failed := false
func check(ok: bool, message: String):
 if ok: print("PASS ",message)
 else:
  failed=true
  push_error(message)
func frames(count:int):
 for i in count:await physics_frame
func tap_space(game, echo_value:=false):
 var event:=InputEventKey.new()
 event.keycode=KEY_SPACE
 event.pressed=true
 event.echo=echo_value
 game._unhandled_input(event)
func _initialize():run.call_deferred()
func run():
 var game=load("res://scenes/habitats.tscn").instantiate()
 root.add_child(game)
 await frames(5)
 for room in [1,2]:
  game.switch_to(room)
  game.player.position=Vector3(2.25,.90,3.4)
  game.player.velocity=Vector3.ZERO
  await frames(25)
  check(game.player.is_on_floor(),"grounded before jump in room %d"%room)
  var floor_y:float=game.player.position.y
  tap_space(game)
  await frames(3)
  check(game.player.velocity.y>3.0,"space launches player upward")
  var before:float=game.player.velocity.y
  tap_space(game)
  await frames(2)
  check(game.player.velocity.y<before,"no air jump")
  var peak:float=game.player.position.y
  for i in 75:
   tap_space(game,true)
   await frames(1)
   peak=maxf(peak,game.player.position.y)
  check(peak-floor_y>.7 and peak-floor_y<1.0,"controlled jump height")
  check(game.player.is_on_floor() and absf(game.player.position.y-floor_y)<.03,"lands without hold-to-repeat")
 game.seated=true
 tap_space(game)
 check(not game._jump_requested,"no jump while seated")
 game.seated=false
 game.resting=true
 tap_space(game)
 check(not game._jump_requested,"no jump while resting")
 quit(1 if failed else 0)
