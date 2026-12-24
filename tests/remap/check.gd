extends SceneTree

const PanelScript = preload("res://remap/panel.gd")
const Start = preload("res://scenes/start.tscn")
const Display = preload("res://mobile/display.gd")

var panel := PanelScript.new()
var errors := 0
var closes := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        errors += 1
        push_error(label)


func press(code: int, controller: bool = false) -> void:
    for down: bool in [true, false]:
        var event: InputEvent
        if controller:
            event = InputEventJoypadButton.new()
            event.button_index = code
        else:
            event = InputEventKey.new()
            event.keycode = code
        event.pressed = down
        root.push_input(event, true)


func tap(index: int) -> void:
    for down: bool in [true, false]:
        var event := InputEventScreenTouch.new()
        event.position = panel._transform() * panel._box(index).get_center()
        event.pressed = down
        root.push_input(event, true)


func run() -> void:
    var path := "user://remap-test-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
    var start := Start.instantiate()
    root.add_child(start)
    var game: Node = start.session
    game.instant = true
    game.action("start")
    start.add_child(panel)
    panel.closed.connect(func() -> void: closes += 1)
    check(panel.configure(path) == OK, "fresh")
    await process_frame
    panel.open()
    if DisplayServer.get_name() != "headless":
        await process_frame
        await process_frame
        await RenderingServer.frame_post_draw
        check(root.get_texture().get_image().save_png(OS.get_environment("TEMP").path_join("coa_remap.png")) == OK, "capture")
    press(KEY_ENTER)
    press(KEY_DOWN)
    check(panel._mode == "swap" and panel.bindings.keys[0] == KEY_UP, "pending swap")
    press(KEY_ESCAPE)
    check(panel.visible and panel._mode == "", "single back")
    press(KEY_ENTER)
    press(KEY_DOWN)
    press(KEY_ENTER)
    check(panel.bindings.keys[0] == KEY_DOWN and panel.bindings.keys[1] == KEY_UP, "swap")
    tap(8)
    press(KEY_F)
    tap(4)
    press(KEY_J)
    tap(5)
    press(KEY_K)
    tap(panel.SWITCH)
    tap(8)
    press(JOY_BUTTON_BACK, true)
    check(panel._mode == "swap", "overview conflict")
    tap(panel.RESET)
    check(panel.bindings.pad[8] == JOY_BUTTON_BACK, "pad saved")
    tap(4)
    panel._connection(0, false)
    check(panel._mode == "", "disconnect")
    press(JOY_BUTTON_B, true)
    check(not panel.visible and closes == 1 and game.hud.focused == "", "modal closed")
    check(panel.configure(path) == OK and panel.bindings.keys[8] == KEY_F and panel.bindings.pad[8] == JOY_BUTTON_BACK, "round trip")
    press(KEY_TAB)
    check(game.hud.focused == "", "old key disabled")
    press(KEY_F)
    check(game.hud.focused != "", "desktop key")
    press(JOY_BUTTON_BACK, true)
    check(game.hud.focused == "", "desktop pad")
    press(KEY_SPACE)
    press(KEY_SPACE)
    press(KEY_J)
    check(game.mode == "selected", "remapped confirm")
    press(KEY_ESCAPE)
    check(game.mode == "selected", "old escape blocked")
    press(KEY_K)
    check(game.mode == "idle", "remapped back")
    var d := Display.new()
    start.add_child(d)
    d.attach(game)
    start.move_child(panel, -1)
    d.configure({"hinge":Rect2(0,348,1280,24)})
    await process_frame
    press(KEY_F)
    check(d.nav.panel, "fold key")
    press(JOY_BUTTON_BACK, true)
    check(not d.nav.panel and d._held.is_empty(), "fold pad release")
    panel.open(d.primary.region)
    tap(panel.RESET)
    tap(panel.EXIT)
    check(panel.visible and panel.bindings.keys[8] == KEY_F, "cancel reset")
    tap(panel.RESET)
    tap(panel.RESET)
    check(panel.configure(path) == OK and panel.bindings.keys == panel.Bindings.KEYS and panel.bindings.pad == panel.Bindings.PAD, "restore")
    tap(panel.EXIT)
    press(KEY_TAB)
    check(d.nav.panel and closes == 2, "default restored")
    var file := FileAccess.open(path, FileAccess.WRITE)
    file.store_string('{"keys": [1,1]}')
    file.close()
    check(panel.configure(path) == ERR_INVALID_DATA and panel.bindings.keys == panel.Bindings.KEYS, "bad file")
    DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
    start.queue_free()
    await process_frame
    print("remap errors = ", errors)
    quit(int(errors > 0))
