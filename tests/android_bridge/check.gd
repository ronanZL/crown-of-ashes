extends SceneTree

const Display = preload("res://mobile/display.gd")
const Bridge = preload("res://mobile/android_bridge.gd")
const Start = preload("res://scenes/start.tscn")
var failed := false


func check(ok: bool, label: String) -> void:
    if not ok:
        push_error(label)
        failed = true


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
    root.size = Vector2i(1280,720)
    var start := Start.instantiate()
    root.add_child(start)
    await process_frame
    var display: Display = start.display
    if display == null:
        display = Display.new()
        start.add_child(display)
        display.attach(start.session)
    display.preferences(true,false,true,false,1)
    var bridge := Bridge.new()
    start.add_child(bridge)
    await process_frame
    var old := display.generation
    check(not bridge.attach(display),"desktop fallback")
    bridge._display = display
    bridge._dispatch(PackedInt32Array([0]))
    check(display.generation == old,"no external screen")
    bridge._dispatch(PackedInt32Array([1]))
    check(display.layout == "external" and display.primary.role == "all","monitor without touch")
    display.preferences(true,false,false,false,1)
    bridge._dispatch(PackedInt32Array([1,display.generation,0,1,300,430]))
    check(not bridge._touchable and display._contacts.is_empty(),"touch disabled")
    display.preferences(true,false,true,false,1)
    var token := display.generation
    bridge._dispatch(PackedInt32Array([1,old,0,1,300,430]))
    check(display._contacts.is_empty(),"old token")
    var pos: Vector2 = display.secondary.buttons.start.get_center()
    bridge._dispatch(PackedInt32Array([1,token,0,1,int(pos.x),int(pos.y)]))
    check(display.primary.role == "map" and display._contacts.has(65537),"first touch")
    bridge._dispatch(PackedInt32Array([1,token,1,1,int(pos.x),int(pos.y)]))
    check(start.session.mode == "idle" and display._contacts.is_empty(),"first tap")
    display.set_layout(false,true)
    token = display.generation
    bridge._dispatch(PackedInt32Array([1,token,0,0,500,300,token,0,1,600,300,token,2,1,740,300]))
    check(display._contacts.size() == 2 and start.session.zoom > 0,"pinch on swapped screen")
    bridge._dispatch(PackedInt32Array([1,token,3,0,0,0]))
    check(display._contacts.is_empty(),"cancel")
    bridge._dispatch(PackedInt32Array([1,token,0,0,500,300]))
    bridge._dispatch(PackedInt32Array([0]))
    check(display.layout == "single" and display._contacts.is_empty(),"disconnect")
    bridge._dispatch(PackedInt32Array([2,token,1,0,500,300]))
    check(display.primary.role == "all" and start.session.mode == "idle","reconnect")
    if not failed:
        print("ANDROID_BRIDGE_OK")
    quit(1 if failed else 0)
