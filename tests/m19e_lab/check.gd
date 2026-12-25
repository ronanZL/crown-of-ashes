extends SceneTree

const Lab = preload("res://battle/duel/lab.gd")
var panel := Lab.new()
var failures := 0
var starts := 0
var exits := 0

class FakeDuel extends Node2D:
    var lab_paused := false
    var lab_marks := false
    var lab_hidden := false
    var preview_speed := 0.75
    var speed := 2.0
    var frame := 0

    func lab_info() -> String:
        return "普攻 第 %d 帧 · 接触" % frame

    func lab_seek(delta: int) -> void:
        frame += delta

    func skip() -> void:
        hide()

var duel := FakeDuel.new()


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, title: String) -> void:
    if not ok:
        failures += 1
        push_error(title)


func start(left: Dictionary, right: Dictionary, events: Array) -> void:
    check(not duel.visible and left.team==0 and right.team==1 and not events.is_empty(),"请求重叠或演员无效")
    starts += 1
    duel.speed = duel.preview_speed
    duel.frame = 0
    duel.show()


func press(event: InputEvent) -> void:
    for down: bool in [true,false]:
        event.set("pressed",down)
        root.push_input(event,true)


func pad(code: JoyButton) -> void:
    var event := InputEventJoypadButton.new()
    event.button_index = code
    press(event)


func keyboard(code: Key) -> void:
    var event := InputEventKey.new()
    event.keycode = code
    press(event)


func run() -> void:
    root.add_child(duel)
    duel.hide()
    root.add_child(panel)
    panel.requested.connect(start)
    panel.closed.connect(func() -> void: exits += 1)
    panel.open(duel)
    await process_frame
    await process_frame
    check(starts==1 and panel.info.text.contains("接触"),"打开与帧信息")
    if DisplayServer.get_name()!="headless":
        keyboard(KEY_F12)
        await process_frame
        await process_frame
        check(panel.notice.begins_with("已保存") and FileAccess.file_exists(panel.notice.trim_prefix("已保存 ")),"截图写入")
    for i in 10:
        var actor: Dictionary = panel.sample().left
        check(actor.id==Lab.Arena.HEROES[i] and actor.on_foot,"步战选角")
        check(actor.kind==Lab.Arena.Prince.LOADOUT.get(actor.id,"sword"),"步战武器")
        panel.buttons.hero.pressed.emit()
    var mouse := InputEventMouseButton.new()
    mouse.button_index = MOUSE_BUTTON_LEFT
    mouse.position = panel.buttons.mount.get_global_rect().get_center()
    press(mouse)
    for i in 4:
        var rider: Dictionary = panel.sample().left
        check(rider.mounted and rider.mount=="courier" and rider.id==[1,3,4,5][i] and rider.kind==Lab.KINDS[i],"骑手联动")
        panel.buttons.weapon.pressed.emit()
    for i in 6:
        for j in 4:
            var enemy: Dictionary = panel.sample().right
            check(enemy.lab_rank==j and enemy.role==Lab.ROLES[i] and enemy.kind==Lab.KINDS[i],"敌军职业等级")
            check(i!=5 or (enemy.armored and enemy.kind=="sword"),"重甲剑")
            panel.buttons.rank.pressed.emit()
        panel.buttons.enemy.pressed.emit()
    for reverse: bool in [false,true]:
        for i in 8:
            var pair := panel.sample()
            var first: Dictionary = pair.events[0]
            check(first.source==(pair.right.id if reverse else pair.left.id),"出手顺序")
            match Lab.Arena.SCENE_KEYS[panel.action]:
                "pair": check(pair.events[1].crit,"连续暴击")
                "normal": check(first.hit and not first.crit and first.damage>0,"普攻")
                "critical": check(first.crit,"暴击")
                "block": check(first.hit and first.damage==0,"格挡")
                "dodge": check(not first.hit,"闪避")
                "counter": check(pair.events[1].source==first.target,"反击")
                "follow": check(pair.events[1].source==first.source,"追击")
                "defeat": check(first.damage==(pair.left.hp if reverse else pair.right.hp),"击倒")
            panel.buttons.action.pressed.emit()
        panel.buttons.swap.pressed.emit()
    for rate: float in [1.5,0.25,0.5,1.0]:
        panel.buttons.speed.pressed.emit()
        check(duel.preview_speed==rate and duel.speed==rate,"即时调速")
    panel.buttons.play.grab_focus()
    pad(JOY_BUTTON_DPAD_RIGHT)
    pad(JOY_BUTTON_A)
    check(duel.speed==1.5,"手柄导航与确认")
    pad(JOY_BUTTON_RIGHT_SHOULDER)
    check(duel.lab_paused and duel.frame==1,"逐帧")
    keyboard(KEY_COMMA)
    keyboard(KEY_SPACE)
    keyboard(KEY_M)
    pad(JOY_BUTTON_Y)
    check(not duel.lab_paused and duel.frame==0 and duel.lab_hidden and duel.lab_marks and not panel.info.visible,"快捷键")
    keyboard(KEY_H)
    var before := starts
    duel.skip()
    await process_frame
    check(starts==before+1,"循环")
    keyboard(KEY_L)
    duel.skip()
    await process_frame
    check(starts==before+1,"停止循环")
    keyboard(KEY_R)
    pad(JOY_BUTTON_B)
    check(exits==1 and not panel.visible and not duel.visible and not duel.lab_marks and duel.preview_speed==0.75 and duel.speed==2.0,"关闭恢复")
    print("M19E lab failures=",failures," requests=",starts)
    quit(int(failures>0))
