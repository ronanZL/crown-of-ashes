extends SceneTree

const PanelView = preload("res://camp/career_panel.gd")
const Roster = preload("res://progression/roster.gd")
var panel := PanelView.new()
var hub := PanelView.Hub.new()
var sent := []
var failed := 0


func check(valid: bool, label: String) -> void:
    if not valid:
        failed += 1
        push_error(label)


func press(code: Key) -> void:
    var e := InputEventKey.new()
    e.keycode = code
    e.pressed = true
    root.push_input(e,true)


func pad(code: JoyButton) -> void:
    var e := InputEventJoypadButton.new()
    e.button_index = code
    e.pressed = true
    root.push_input(e,true)


func click(pos: Vector2) -> void:
    var e := InputEventMouseButton.new()
    e.button_index = MOUSE_BUTTON_LEFT
    e.position = pos
    e.pressed = true
    root.push_input(e,true)


func entry(key: String) -> int:
    for i in hub.rows.size():
        if hub.rows[i].key == key:
            return i
    return -1


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    root.add_child(hub)
    root.add_child(panel)
    hub.command.connect(func(key: String,id: int) -> void: sent.append([key,id]))
    panel.closed.connect(func() -> void: panel.hide())
    var u := Roster.make(1,Vector2i.ZERO)
    u.level = 10
    var c := {}
    hub.open(7,{1:u},c,{},Callable())
    for page: String in ["home","unit"]:
        hub.page = page
        var keys := ["missions","visitors"] if page == "home" else ["personal","bonds"]
        hub.refresh()
        for key: String in keys:
            check(entry(key) == -1,"hidden "+key)
            c["has_"+key] = true
            hub.refresh()
            hub.selected = entry(key)
            hub.choose()
            check(sent.back() == [key,1],key)
    hub.hide()
    panel.open(u,c,8)
    await process_frame
    press(KEY_DOWN)
    pad(JOY_BUTTON_A)
    check(panel.confirming and panel.selected == 1,"confirmation")
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        var image := root.get_texture().get_image()
        check(image.get_size() == Vector2i(1280,720),"resolution")
        check(image.save_png("../tests/arsenal/panel.png")==OK,"snapshot")
    press(KEY_ESCAPE)
    check(not panel.confirming and c.inventory.royal == 1,"cancel")
    click(panel._slot(0).get_center())
    click(panel.ACTION.get_center())
    check(u.role == "誓约领主" and c.inventory.royal == 0,"promote")
    pad(JOY_BUTTON_B)
    press(KEY_DOWN)
    check(not panel.visible and not panel.is_processing_input() and panel.selected == 0,"hidden")
    panel.open(u,c,9)
    press(KEY_ENTER)
    check(not panel.confirming and c.inventory.royal == 0,"no refill")
    print("arsenal view failures ",failed)
    quit(int(failed != 0))
