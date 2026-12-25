extends SceneTree

const Match = preload("res://campaign/match.gd")
const Scene = preload("res://scenes/start.tscn")
const Display = preload("res://mobile/display.gd")
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, context: String) -> void:
    if not ok:
        failures += 1
        push_error(context)


func pad(code: JoyButton) -> void:
    for down in [true,false]:
        var event := InputEventJoypadButton.new()
        event.button_index = code
        event.pressed = down
        root.push_input(event,true)


func click(button: Button) -> void:
    for down in [true,false]:
        var event := InputEventMouseButton.new()
        event.position = button.get_rect().get_center()
        event.button_index = MOUSE_BUTTON_LEFT
        event.pressed = down
        root.push_input(event,true)


func run() -> void:
    var main := Scene.instantiate()
    root.add_child(main)
    await process_frame
    var game: Match = main.session
    var hud := game.hud
    click(hud.buttons.gallery)
    await create_timer(0.3).timeout
    pad(JOY_BUTTON_X)
    check(game.lab.visible and game.duel.visible,"手柄入口")
    pad(JOY_BUTTON_X)
    check(game.duel.lab_paused,"暂停")
    pad(JOY_BUTTON_RIGHT_SHOULDER)
    check(game.duel.elapsed>0,"下一帧")
    pad(JOY_BUTTON_B)
    check(game.mode=="menu" and hud.gallery,"返回")
    var display := Display.new()
    main.add_child(display)
    display.attach(game)
    display.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
    display.preferences(false,false,true,false,1)
    await process_frame
    for control: Button in [hud.buttons.study_motion,game.lab.buttons.pause,game.lab.buttons.exit]:
        var p := display.primary.transform*control.get_global_rect().get_center()
        for down in [true,false]:
            var tap := InputEventScreenTouch.new()
            tap.position = p
            tap.pressed = down
            display.touch(tap)
        await process_frame
        if control==hud.buttons.study_motion: check(game.lab.visible,"触屏入口")
        if control==game.lab.buttons.pause: check(game.duel.lab_paused,"触屏暂停")
    check(game.mode=="menu" and hud.gallery and not game.duel.visible,"触屏退出")
    print("LAB_INPUT failures=",failures)
    quit(int(failures>0))
