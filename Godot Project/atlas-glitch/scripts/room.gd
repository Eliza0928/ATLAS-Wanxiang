extends Node3D

@export var start_open := false
var opened := false
var progress := 0.0

func _ready() -> void:
    opened = start_open
    progress = float(opened)
    apply_pose()

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_E, KEY_SPACE]:
        opened = not opened
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        var origin: Vector3 = $Camera3D.project_ray_origin(event.position)
        var ray: Vector3 = $Camera3D.project_ray_normal(event.position)
        for target in [$Left, $Right, $Water]:
            var local_origin: Vector3 = target.to_local(origin)
            var local_ray: Vector3 = target.global_basis.inverse() * ray
            var bounds := AABB(Vector3(0,-1.16,-0.07), Vector3(0.99,2.32,0.23))
            if target == $Right:
                bounds.position.x = -0.99
            if target == $Water:
                bounds = AABB(Vector3(-0.91,-1.16,-0.1),Vector3(1.82,2.32,0.12))
            if bounds.intersects_ray(local_origin,local_ray) != null:
                opened = not opened
                break

func _process(delta: float) -> void:
    var next := move_toward(progress,float(opened),delta / 0.95)
    if next != progress:
        progress = next
        apply_pose()

func apply_pose() -> void:
    var amount := smoothstep(0.0,1.0,progress)
    $Left.rotation_degrees.y = -110.0 * amount
    $Right.rotation_degrees.y = 110.0 * amount
    $Glow.light_energy = amount * 2.1
    $Hint.text = "E   /   CLOSE" if opened else "E   /   OPEN"
