extends SceneTree

const SupportPanel = preload("res://skills/support_panel.gd")
const Bonds = preload("res://skills/bonds.gd")
var panel := SupportPanel.new()
var camp := {"ap":3}
var members := {}
var closes := 0
var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool,label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error(label)


func key(code: Key) -> void:
    var e := InputEventKey.new()
    e.keycode = code
    e.pressed = true
    root.push_input(e,true)


func joy(code: JoyButton) -> void:
    var e := InputEventJoypadButton.new()
    e.button_index = code
    e.pressed = true
    root.push_input(e,true)


func click(x: int,y: int) -> void:
    var e := InputEventMouseButton.new()
    e.position = Vector2(x,y)
    e.button_index = MOUSE_BUTTON_LEFT
    e.pressed = true
    root.push_input(e,true)


func select(id: String) -> void:
    for i in panel.actions.size():
        if panel.actions[i].id == id:
            click(513,362+47*i)
            return
    check(false,"缺失指令 "+id)


func picture(tag: String) -> void:
    await process_frame
    if DisplayServer.get_name() == "headless":
        return
    await RenderingServer.frame_post_draw
    var im := root.get_texture().get_image()
    check(im.get_size() == Vector2i(1280,720),"渲染尺寸")
    var path := ProjectSettings.globalize_path("res://../tests/bonds/screen_"+tag+".png")
    check(im.save_png(path) == OK,"截图")


func run() -> void:
    root.add_child(panel)
    panel.closed.connect(func() -> void:
        closes += 1
        panel.hide())
    for id in range(1,35):
        members[id] = {"id":id,"name":Bonds.Book.NAMES[id]}
    Bonds.prepare(camp,members,2)
    for i in 10:
        Bonds.award(camp,1,3,"story",str(i),20)
    Bonds.choose(camp,1,3,"read")
    panel.open(members[1],members,camp,12)
    await picture("main")
    check(panel.peers.size() == 33 and panel.peers[0].b == 3,"伙伴列表")
    key(KEY_RIGHT)
    key(KEY_ENTER)
    check(Bonds.info(camp,1,3).level == 3 and panel.modal != "","阅读 A")
    await picture("dialogue")
    joy(JOY_BUTTON_A)
    select("walk")
    joy(JOY_BUTTON_B)
    check(camp.ap == 3,"取消不消费")
    select("meal")
    joy(JOY_BUTTON_A)
    joy(JOY_BUTTON_A)
    panel.open(members[1],members,camp,12)
    select("meal")
    key(KEY_ENTER)
    check(camp.ap == 2 and Bonds.info(camp,1,3).points == 235,"重开不重复消费")
    select("single")
    check(panel.actions[0].id == "star","单身路线")
    select("single")
    select("court")
    key(KEY_ENTER)
    select("ask")
    key(KEY_ENTER)
    select("accept")
    check(Bonds.info(camp,1,3).level == 3,"告白未确认")
    key(KEY_ENTER)
    key(KEY_ENTER)
    check(Bonds.info(camp,1,3).level == 5,"确认 S")
    joy(JOY_BUTTON_RIGHT_SHOULDER)
    joy(JOY_BUTTON_A)
    var e := InputEventJoypadMotion.new()
    e.axis = JOY_AXIS_LEFT_Y
    e.axis_value = 0.8
    root.push_input(e,true)
    root.push_input(e,true)
    check(panel.focus == 1,"摇杆阈值")
    e.axis_value = 0.0
    root.push_input(e,true)
    joy(JOY_BUTTON_A)
    joy(JOY_BUTTON_DPAD_DOWN)
    joy(JOY_BUTTON_A)
    var t := Bonds.tactics(members[1])
    check(not t.assist and t.priority == [3] and t.guard == "danger","协同设置")
    await picture("settings")
    click(1060,110)
    click(530,360)
    check(panel.modal.contains("王宫"),"鼠标回看")
    key(KEY_ESCAPE)
    joy(JOY_BUTTON_B)
    joy(JOY_BUTTON_B)
    check(closes == 1 and not panel.visible,"主控关闭")
    var before := [camp,members,panel.index].duplicate(true)
    key(KEY_DOWN)
    joy(JOY_BUTTON_A)
    click(520,360)
    check(before == [camp,members,panel.index],"隐藏不响应")
    Bonds.set_state(camp,3,"dead")
    panel.open(members[1],members,camp,12)
    select("mourn")
    check(panel.modal != "" and Bonds.info(camp,1,3).memorial != "","免费悼念")
    key(KEY_ENTER)
    key(KEY_LEFT)
    key(KEY_DOWN)
    check(panel.index == 1,"键盘选择伙伴")
    click(1173,50)
    check(closes == 2,"鼠标关闭")
    var friend := {"ap":1}
    panel.open(members[1],{1:members[1],3:members[3]},friend,4)
    for i in 10:
        Bonds.award(friend,1,3,"story",str(i),20)
    panel.open(members[1],{1:members[1],3:members[3]},friend,4)
    key(KEY_RIGHT)
    for i in 2:
        key(KEY_ENTER)
        key(KEY_ENTER)
    select("friend")
    key(KEY_ENTER)
    key(KEY_ENTER)
    select("star")
    key(KEY_ENTER)
    check(Bonds.info(friend,1,3).level == 4,"至交选择")
    print("panel: %d checks, %d failures" % [checks,failures])
    quit(int(failures > 0))
