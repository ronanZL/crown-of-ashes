extends SceneTree

const Hub = preload("res://camp/hub.gd")
const Roster = Hub.Gear.Careers.Roster
var hub := Hub.new()
var panel := hub.collection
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
    e.pressed = false
    root.push_input(e,true)


func pad(code: JoyButton) -> void:
    var e := InputEventJoypadButton.new()
    e.button_index = code
    e.pressed = true
    root.push_input(e,true)
    e.pressed = false
    root.push_input(e,true)


func click(rect: Rect2) -> void:
    var e := InputEventMouseButton.new()
    e.button_index = MOUSE_BUTTON_LEFT
    e.position = rect.get_center()
    e.pressed = true
    root.push_input(e,true)


func snap(file: String) -> void:
    await process_frame
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        var image := root.get_texture().get_image()
        check(image.get_size()==Vector2i(1280,720),"size")
        check(image.save_png("../tests/collection/"+file+".png")==OK,"png")


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    root.add_child(hub)
    var c := {"gold":50000}
    hub.open(12,{1:Roster.make(1,Vector2i.ZERO),3:Roster.make(3,Vector2i.ZERO)},c,{},Callable())
    press(KEY_UP)
    press(KEY_ENTER)
    check(panel.visible,"open")
    var index := hub.selected
    var seen := {}
    for i in Hub.Catalog.CATEGORIES.size():
        for key: String in panel.entries():
            check(not seen.has(key),"duplicate category")
            seen[key] = true
        pad(JOY_BUTTON_DPAD_RIGHT)
    check(seen.size()==hub.ledger.goods.size() and panel.groups.keys()[panel.category]=="caravan","all groups")
    await snap("caravan")
    press(KEY_ENTER)
    check(not panel.confirming,"locked")
    pad(JOY_BUTTON_DPAD_RIGHT)
    pad(JOY_BUTTON_RIGHT_SHOULDER)
    check(panel.selected==9,"next page")
    click(panel.PREV)
    check(panel.selected==0,"prev page")
    click(panel._tab(3))
    click(panel._slot(1))
    pad(JOY_BUTTON_Y)
    check(panel.member==1 and panel.selected==1,"member")
    press(KEY_ENTER)
    check(panel.confirming,"confirm")
    var copy: Dictionary = c.duplicate(true)
    press(KEY_DOWN)
    pad(JOY_BUTTON_B)
    check(c==copy and not panel.confirming and panel.selected==1,"cancel")
    click(panel.BUY)
    pad(JOY_BUTTON_A)
    check(c.collection.has("bow") and c.inventory.bow==1 and hub.selected==index,"buy")
    click(panel._tab(0))
    await snap("weapons")
    click(panel._tab(10))
    click(panel.NEXT)
    await snap("mounts")
    click(panel.BACK)
    check(not panel.visible and hub.page=="home" and hub.selected==index,"closed")
    hub.enter("shop")
    for i in hub.rows.size():
        if hub.rows[i].key=="caravan":
            hub.selected = i
            hub.choose()
            break
    check(panel.visible and panel.category==14,"merchant")
    hub.hide()
    press(KEY_DOWN)
    check(panel.selected==0 and not panel.is_processing_input(),"hidden")
    print("collection view failures ",failed)
    quit(int(failed!=0))
