# Run from repo root: godot --path game --script ../tests/ui/check.gd
# Add --headless to skip user://ui-*.png captures.
extends SceneTree

const Trial = preload("res://core/contracts/trial.gd")
const Hud = preload("res://ui/hud.gd")
var hud := Hud.new()
var sent: Array[String] = []
var failures := 0
var board_hits := 0
var units := Trial.roster()
var data := {
    "mode":"menu","units":units,"rows":Trial.ROWS,"turn":12,"team":0,
    "selected":{},"target":{},"hover":{},"hover_cell":Vector2i(-1,-1),
    "preview":{},"moves":[],"attacks":[],"danger":[],"path":[],
    "message":"点击蓝方角色，再点击蓝色格子移动。右键或 Esc 可取消当前操作。",
    "fast":false,"threat":false,"tile_size":60.0,"board_pos":Vector2(190,0),"commands":[{"id":"wait","text":"待机"}],
    "compare":false,"can_assist":false,"report":"","art_name":"普通攻击","pending_weapon":-1,"chapter":-1,"markers":{}
}

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, detail: String) -> void:
    if not ok:
        failures += 1
        push_error(detail)

func click(key: String) -> void:
    var b: Button = hud.buttons[key]
    check(b.visible,key)
    var n := sent.size()
    for down in [true,false]:
        var e := InputEventMouseButton.new()
        e.button_index = MOUSE_BUTTON_LEFT
        e.position = b.get_rect().get_center()
        e.pressed = down
        root.push_input(e,true)
    if key in ["back","settings","gallery","audio"]:
        check(sent.size()==n,key)
    else:
        check(sent.size()==n+1 and sent.back()==key,key)

func capture(state: String, expected: Array, filename: String = "") -> void:
    data.mode = state
    var original := data.duplicate(true)
    hud.refresh(data)
    await process_frame
    check(data==original,"view changed")
    var modal := state in ["menu","victory","defeat"]
    check(hud.mouse_filter==(Control.MOUSE_FILTER_STOP if modal else Control.MOUSE_FILTER_IGNORE),state)
    board_hits = 0
    for point in [Vector2(4,4),Vector2(1275,4),Vector2(640,360),Vector2(4,715),Vector2(1275,715)]:
        for down in [true,false]:
            var mouse := InputEventMouseButton.new()
            mouse.position = point
            mouse.button_index = MOUSE_BUTTON_LEFT
            mouse.pressed = down
            root.push_input(mouse,true)
    check(board_hits==(0 if modal else 5),state+" board input")
    for key: String in hud.buttons:
        var b: Button = hud.buttons[key]
        check(b.visible==(key in expected),state+" "+key)
        if b.visible:
            check(Rect2(0,0,1280,720).encloses(b.get_rect()),key)
            check(modal or not b.get_rect().has_point(Vector2(640,360)),key+" 中央棋盘")
            for other: Button in hud.buttons.values():
                if other.visible and other!=b:
                    check(not other.get_rect().intersects(b.get_rect()),key)
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        var path := "user://ui-"+(state if filename.is_empty() else filename)+".png"
        check(root.get_texture().get_image().save_png(path)==OK,path)
        print(ProjectSettings.globalize_path(path))

func run() -> void:
    var board := Control.new()
    board.size = Vector2(1280,720)
    board.gui_input.connect(func(event: InputEvent) -> void:
        if event is InputEventMouseButton and event.pressed:
            board_hits += 1
    )
    root.add_child(board)
    root.add_child(hud)
    hud.action.connect(func(key: String) -> void: sent.append(key))
    await capture("menu",["campaign","load","start","settings","gallery","folio","quit"])
    click("gallery")
    await capture("menu",["demo_sword","demo_lance","demo_axe","demo_bow","demo_fist","back"],"gallery")
    click("back")
    click("settings")
    click("speed")
    data.fast = true
    click("threat")
    data.threat = true
    await capture("menu",["cinematic","speed","tactical","threat","auto_next","reduced","show_victory","audio","remap","bars","teach","layout","back"],"settings")
    click("bars")
    click("teach")
    click("audio")
    await capture("menu",["volume_master","volume_music","volume_ambient","volume_effects","back"],"audio")
    click("volume_master")
    click("back")
    click("back")
    click("quit")
    click("start")
    await capture("idle",["panel"])
    hud.choose("panel")
    check("end_turn" in hud.active and "menu" in hud.active,"战场菜单")
    click("end_turn")
    hud.refresh(data)
    hud.choose("panel")
    click("menu")
    data.selected = units[0]
    data.hover_cell = Vector2i(0,0)
    await capture("selected",["wait"])
    click("wait")
    data.hover = units[8]
    await capture("moved",["wait"])
    check("cancel" not in hud.active,"返回只用快捷键")
    data.target = units[8]
    data.preview = {
        "attacker":{"damage":12,"hit":100,"crit":12,"count":2,"follow_damage":10,"remaining_hp":20},
        "defender":{"damage":0,"hit":0,"crit":0,"count":0,"follow_damage":0,"remaining_hp":6}
    }
    data.message = "艾德里安准备攻击渡口守将。"
    await capture("preview",["attack"])
    click("attack")
    data.team = 1
    data.message = "渡口守将发动攻击，艾德里安闪避。"
    await capture("busy",[])
    for state in ["victory","defeat"]:
        await capture(state,["retry","menu"])
        click("retry")
        click("menu")
    print("HUD failures: ",failures)
    quit(int(failures>0))
