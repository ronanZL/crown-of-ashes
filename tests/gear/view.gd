extends SceneTree

const Hub = preload("res://camp/hub.gd")
const Trial = preload("res://core/contracts/trial.gd")
const Growth = preload("res://progression/growth.gd")
var hub := Hub.new()
var party := {}
var c := {"gold":50000,"ore":20,"has_bonds":true}
var flags := {"route_9":"B","route":"S"}
var sent: Array = []
var count := 0
var failures := 0


func check(ok: bool, label: String) -> void:
    count += 1
    if not ok:
        failures += 1
        push_error(label)


func pad(key: JoyButton) -> void:
    var e := InputEventJoypadButton.new()
    e.button_index = key
    e.pressed = true
    root.push_input(e,true)
    e.pressed = false
    root.push_input(e,true)


func pick(key: String, arg: Variant = null) -> void:
    for i in hub.rows.size():
        var r: Dictionary = hub.rows[hub.selected]
        if r.key == key and (arg == null or (typeof(arg)==typeof(r.arg) and r.arg==arg)):
            pad(JOY_BUTTON_A)
            return
        pad(JOY_BUTTON_DPAD_DOWN)
    check(false,"missing "+key+" at "+hub.page)


func snap(file: String) -> void:
    await process_frame
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        var frame := root.get_texture().get_image()
        check(frame.get_size()==Vector2i(1280,720),"size")
        check(frame.save_png("../tests/gear/"+file+".png")==OK,"png")


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    root.add_child(hub)
    hub.last_playable = 19
    hub.command.connect(func(key: String,id: int) -> void: sent.append([key,id]))
    var army := Trial.roster().slice(0,3)
    Growth.prepare(army)
    party = {1:army[0],2:army[1],3:army[2]}
    hub.open(14,party,c,flags,Callable())
    pick("world")
    await snap("world")
    var e := InputEventMouseButton.new()
    e.position = hub.marker(4).get_center()
    e.pressed = true
    e.button_index = MOUSE_BUTTON_LEFT
    root.push_input(e,true)
    e.pressed = false
    root.push_input(e,true)
    check(hub.page == "stable","map stable")
    pick("buy","wolf")
    await snap("stable")
    pad(JOY_BUTTON_B)
    pick("shop")
    pick("arms")
    pick("buy","steel_sword")
    await snap("arms")
    pad(JOY_BUTTON_B)
    pick("armors")
    pick("buy","shield")
    pad(JOY_BUTTON_B)
    pad(JOY_BUTTON_B)
    pad(JOY_BUTTON_B)
    pick("party")
    pick("unit",2)
    pick("careers")
    pick("bonds")
    check(sent == [["careers",2],["bonds",2]],"commands")
    pick("gear")
    pick("mount")
    pick("wear_item",["mount","wolf"])
    pad(JOY_BUTTON_B)
    pick("wear")
    pick("wear_item",["armor","shield"])
    pad(JOY_BUTTON_B)
    pick("weapons")
    pick("swap",[-1,"steel_sword"])
    pad(JOY_BUTTON_B)
    check(party[2].mount=="wolf" and party[2].def==16 and party[2].wt==12,"equipped")
    await snap("loadout")
    for chapter in range(4,20):
        var other := {}
        hub.open(chapter,party,other,flags,Callable())
        pick("journal")
        check(hub.rows.size() >= chapter+2,"journal %d" % chapter)
        pad(JOY_BUTTON_B)
        pick("world")
        if chapter == 8:
            check(hub.rows[3].label.contains("黄金的港口"),"port")
        if chapter == 18:
            check(hub.rows[3].label.contains("群星之约"),"ending")
        if chapter < 19:
            pick("depart")
            pick("go")
            check(sent.back()[0]=="depart","dispatch")
        else:
            check(hub.rows[3].key=="" and sent.size()==17,"no chapter 20")
    print("gear UI ",count," checks, failures ",failures)
    quit(int(failures > 0))
