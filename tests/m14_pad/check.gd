extends SceneTree

const PadPanel = preload("res://remap/panel.gd")
const Bindings = preload("res://remap/bindings.gd")
var panel := PadPanel.new()
var errors := 0
var path := "user://pad-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]


class Receiver extends Node:
    var events: Array[int] = []

    func _input(event: InputEvent) -> void:
        if event is InputEventJoypadButton:
            events.append(event.button_index * 2 + int(event.pressed))


func check(ok: bool, test: String) -> void:
    if not ok:
        errors += 1
        push_error(test)


func press(code: JoyButton) -> void:
    for down: bool in [true, false]:
        var event := InputEventJoypadButton.new()
        event.button_index = code
        event.pressed = down
        root.push_input(event, true)


func capture(tag: String) -> void:
    if DisplayServer.get_name() != "headless":
        await process_frame
        await RenderingServer.frame_post_draw
        var file := OS.get_environment("TEMP").path_join("m14_pad_" + tag + ".png")
        check(root.get_texture().get_image().save_png(file) == OK, "capture " + tag)


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    var sink := Receiver.new()
    root.add_child(sink)
    root.add_child(panel)
    var b := panel.bindings
    check(panel.configure(path) == OK and b.preset == "xbox", "fresh")
    check(b.hint("wait", false) == "X" and b.hint("wait", true) == "", "keyboard wait")
    check(b.hint("inspect", true) == "X" and b.hint("overview", true) == "Select", "new actions")
    check(b.hint("panel", true) == "START" and b.pad[9] == JOY_BUTTON_X, "menu and details")
    panel.controller = true
    panel.open()
    for i in 4:
        press(JOY_BUTTON_DPAD_DOWN)
    check(panel.selected == PadPanel.PRESET, "preset navigation")
    await capture("xbox")
    press(JOY_BUTTON_A)
    check(panel.configure(path) == OK and b.preset == "nintendo", "preset round trip")
    check(b.hint("prev", true) == "L" and b.hint("overview", true) == "−", "Nintendo labels")
    await capture("nintendo")
    press(JOY_BUTTON_A)
    check(not panel.visible and sink.events.is_empty(), "Nintendo back")
    for button: int in range(4):
        var target: int = Bindings.FLIP[button]
        sink.events.clear()
        press(button as JoyButton)
        check(sink.events == [target * 2 + 1, target * 2], "route %d" % button)
        check(b.label(true, b.pad.find(button)) == Bindings.BUTTONS[target], "cap %d" % button)
    panel.open()
    panel._choose(9)
    press(JOY_BUTTON_Y)
    check(panel._mode == "" and b.hint("inspect", true) == "X", "same cap cancels")
    panel._choose(9)
    press(JOY_BUTTON_LEFT_SHOULDER)
    check(panel._mode == "swap" and panel._notice.contains("详情"), "swap prompt")
    await capture("swap")
    press(JOY_BUTTON_B)
    check(b.hint("inspect", true) == "L" and b.hint("prev", true) == "X", "custom hints")
    check(b.set_preset("xbox") == OK and b.hint("inspect", true) == "LB" and b.pad[6] == JOY_BUTTON_X, "custom preserved")
    panel._choose(9)
    press(JOY_BUTTON_LEFT_STICK)
    check(panel.configure(path) == OK and b.hint("inspect", true) == "LS", "free remap")
    check(b.canonical(true, JOY_BUTTON_LEFT_SHOULDER) == -1, "unbound")
    var old := Bindings.PAD.slice(0, 11)
    var file := FileAccess.open(path, FileAccess.WRITE)
    file.store_string(JSON.stringify({"keys": Bindings.KEYS, "pad": old}))
    file.close()
    check(panel.configure(path) == OK and b.pad == Bindings.PAD, "legacy default")
    old[8] = JOY_BUTTON_BACK
    var keys := Bindings.KEYS.duplicate()
    keys[9] = KEY_F
    file = FileAccess.open(path, FileAccess.WRITE)
    file.store_string(JSON.stringify({"keys": keys, "pad": old}))
    file.close()
    check(panel.configure(path) == OK and b.pad.slice(0, 11) == old and b.keys == keys, "legacy")
    check(b.canonical(true, JOY_BUTTON_START) == JOY_BUTTON_BACK and b.hint("overview", true) == "START", "legacy conflict")
    panel._choose(PadPanel.SWITCH)
    await capture("keyboard")
    panel._choose(PadPanel.SWITCH)
    panel._choose(PadPanel.PRESET)
    panel._choose(PadPanel.RESET)
    panel._choose(PadPanel.RESET)
    check(panel.configure(path) == OK and b.preset == "xbox" and b.pad == Bindings.PAD, "reset")
    var duplicate := b.pad.duplicate()
    duplicate[9] = JOY_BUTTON_BACK
    check(b.commit(b.keys, duplicate) == ERR_INVALID_DATA and b.pad == Bindings.PAD, "reject duplicate")
    check(b.set_preset("unknown") == ERR_INVALID_PARAMETER and b.preset == "xbox", "reject invalid layout")
    b.path = path.path_join("missing.json")
    check(b.set_preset("nintendo") != OK and b.preset == "xbox" and b.pad == Bindings.PAD, "write failure rollback")
    DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
    print("M14 pad errors = ", errors)
    quit(int(errors > 0))
