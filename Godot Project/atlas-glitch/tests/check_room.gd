extends SceneTree

func _initialize() -> void:
    run.call_deferred()

func run() -> void:
    var room = load("res://scenes/room.tscn").instantiate()
    root.add_child(room)
    await process_frame
    var click := InputEventMouseButton.new()
    click.position = root.get_visible_rect().get_center()
    click.pressed = true
    click.button_index = MOUSE_BUTTON_LEFT
    root.push_input(click, true)
    await create_timer(1.4).timeout
    if room.progress != 1.0:
        push_error("Door failed to open")
        quit(1)
        return
    var key := InputEventKey.new()
    key.keycode = KEY_E
    key.pressed = true
    root.push_input(key, true)
    await create_timer(1.4).timeout
    if room.progress != 0.0:
        push_error("Door failed to close")
        quit(1)
        return
    print("PASS: click opens, E closes")
    quit()
