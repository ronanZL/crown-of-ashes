extends SceneTree

const Hub = preload("res://camp/hub.gd")
const Trial = preload("res://core/contracts/trial.gd")
const Growth = preload("res://progression/growth.gd")
var hub := Hub.new()
var party := {}
var data := {}
var flags := {}
var signals: Array = []
var failures := 0
var checks := 0


func check(ok: bool, msg: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error(msg)


func make(id: int, pos: Vector2i) -> Dictionary:
    var u: Dictionary = Trial.roster()[mini(id-1,2)]
    Growth.prepare([u])
    u.id = id
    u.pos = pos
    if id == 7:
        u.name = "诺埃尔"
        u.kind = "magic"
    if id == 31:
        u.name = "莉蒂亚"
    return u


func pad(button: JoyButton) -> void:
    var event := InputEventJoypadButton.new()
    event.button_index = button
    event.pressed = true
    root.push_input(event,true)
    event.pressed = false
    root.push_input(event,true)


func key(code: Key) -> void:
    var event := InputEventKey.new()
    event.keycode = code
    event.pressed = true
    root.push_input(event,true)
    event.pressed = false
    root.push_input(event,true)


func click(pos: Vector2) -> void:
    var event := InputEventMouseButton.new()
    event.button_index = MOUSE_BUTTON_LEFT
    event.position = pos
    event.pressed = true
    root.push_input(event,true)
    event.pressed = false
    root.push_input(event,true)


func shot(name: String) -> void:
    await process_frame
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        var image := root.get_texture().get_image()
        check(image.get_size() == Vector2i(1280,720),"resolution")
        check(image.save_png("../tests/camp/"+name+".png") == OK,"image")


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    root.add_child(hub)
    hub.command.connect(func(k: String,id: int) -> void: signals.append([k,id]))
    for i in range(1,4):
        party[i] = make(i,Vector2i.ZERO)
    hub.open(3,party,data,flags,make)
    await shot("camp")
    key(KEY_DOWN)
    key(KEY_ENTER)
    pad(JOY_BUTTON_A)
    check(party.has(7) and hub.page == "home","recruit")
    key(KEY_UP)
    key(KEY_ENTER)
    key(KEY_ENTER)
    check(signals.size() == 1 and signals[0][0] == "depart","depart")
    hub.open(4,party,data,flags,make)
    pad(JOY_BUTTON_A)
    check(hub.page == "world","world")
    var motion := InputEventJoypadMotion.new()
    motion.axis = JOY_AXIS_LEFT_Y
    motion.axis_value = 0.9
    root.push_input(motion,true)
    motion.axis_value = 0
    root.push_input(motion,true)
    check(hub.selected == 1,"stick")
    await shot("world")
    pad(JOY_BUTTON_A)
    pad(JOY_BUTTON_A)
    pad(JOY_BUTTON_A)
    check(data.ap == 2 and hub.page == "partner","training")
    pad(JOY_BUTTON_B)
    pad(JOY_BUTTON_B)
    click(hub.marker(2).get_center())
    check(hub.page == "shop","map click")
    click(hub.slot(0).get_center())
    check(data.inventory.get("potion") == 1,"buy")
    key(KEY_ESCAPE)
    click(hub.marker(3).get_center())
    check(hub.page == "world" and signals.size() == 1,"locked")
    click(hub.marker(0).get_center())
    check(hub.page == "home","home")
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_A)
    pad(JOY_BUTTON_A)
    pad(JOY_BUTTON_A)
    check(data.order[1] == 1,"reorder")
    key(KEY_DOWN)
    key(KEY_DOWN)
    key(KEY_ENTER)
    check(signals.back() == ["skills",1],"skills")
    key(KEY_ESCAPE)
    key(KEY_ESCAPE)
    click(hub.slot(3).get_center())
    key(KEY_ENTER)
    key(KEY_DOWN)
    key(KEY_ENTER)
    check(party[2].forge == 1,"smith")
    await shot("smith")
    key(KEY_ESCAPE)
    key(KEY_ESCAPE)
    click(hub.slot(7).get_center())
    check(signals.back()[0] == "save","save")
    key(KEY_ESCAPE)
    key(KEY_ENTER)
    check(signals.back()[0] == "menu","menu")
    hub.hide()
    pad(JOY_BUTTON_B)
    key(KEY_ENTER)
    click(Vector2(900,152))
    check(signals.size() == 4 and hub.page == "menu","hidden")
    hub.last_playable = 5
    hub.open(4,party,data,flags,make)
    key(KEY_ENTER)
    click(hub.marker(3).get_center())
    key(KEY_ENTER)
    check(signals.size() == 5 and signals.back()[0] == "depart" and data.ap == 2,"chapter five")
    for i in range(10,22):
        party[i] = make(i,Vector2i.ZERO)
    hub.open(4,party,data,flags,make)
    key(KEY_DOWN)
    key(KEY_ENTER)
    for i in 10:
        key(KEY_DOWN)
    check(hub.first_row == 2 and hub.selected == 10,"scroll")
    var hovered := InputEventMouseMotion.new()
    hovered.position = hub.slot(9).get_center()
    root.push_input(hovered,true)
    click(hovered.position)
    check(hub.page == "unit" and hub.unit_id == data.order[9],"stable mouse target")
    print("camp view ",checks," checks, failures ",failures)
    quit(int(failures > 0))
