extends Control

const Prompts = preload("res://ui/prompts.gd")

signal closed()
signal new_cycle(data: Dictionary)

const Book = preload("res://epilogue/book.gd")
const Cycle = preload("res://epilogue/cycle.gd")
const Horizon = preload("res://epilogue/horizon.gd")
const GOLD := Color("f5ce83")
const PALE := Color("fff2d9")
const MUTED := Color("afc7df")
const SEA := Color("87dbd2")
const DEEP := Color("0b1527")
const NAVY := Color("13253c")
const EDGE := Color("354865")
const BRASS := Color("947344")
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const VISIBLE := 8
const KEYS := {KEY_ENTER:"ok",KEY_KP_ENTER:"ok",KEY_SPACE:"ok",KEY_ESCAPE:"back",KEY_UP:"up",
    KEY_DOWN:"down",KEY_LEFT:"prev",KEY_RIGHT:"next",KEY_A:"prev",KEY_D:"next",KEY_W:"up",KEY_S:"down",KEY_TAB:"cycle"}
const PAD := {JOY_BUTTON_A:"ok",JOY_BUTTON_B:"back",JOY_BUTTON_DPAD_UP:"up",JOY_BUTTON_DPAD_DOWN:"down",
    JOY_BUTTON_DPAD_LEFT:"prev",JOY_BUTTON_DPAD_RIGHT:"next",JOY_BUTTON_LEFT_SHOULDER:"prev",
    JOY_BUTTON_RIGHT_SHOULDER:"next",JOY_BUTTON_Y:"cycle"}
var font := SystemFont.new()
var book: Dictionary
var legacy: Dictionary
var scenes := {}
var pages: Array = []
var selected := 0
var first := 0
var menu := -1
var confirm := false
var choices: Array[String] = []
var held := ""
var delay := 0.0
var note := ""


func _init() -> void:
    size = Vector2(1280,720)
    texture_filter = TEXTURE_FILTER_NEAREST
    font.font_names = PackedStringArray(["Microsoft YaHei","微软雅黑"])
    hide()


func _ready() -> void:
    visibility_changed.connect(release)
    get_window().focus_exited.connect(release)
    Input.joy_connection_changed.connect(func(_device: int,_connected: bool) -> void: release())


func open(members: Dictionary, camp: Dictionary, flags: Dictionary) -> void:
    book = Book.new().build(members,camp,flags)
    legacy = Cycle.collect(book,camp)
    pages = book.entries.duplicate(true)
    for entry: Dictionary in pages:
        entry.route = book.route
    pages.insert(1,summary(members,flags))
    for previous: Dictionary in legacy.pages:
        if not pages.any(func(entry: Dictionary) -> bool:
            return entry.route==previous.route and entry.title==previous.title and entry.text==previous.text and entry.label==previous.label):
            var old := previous.duplicate()
            old.group = "旧卷"
            pages.append(old)
    selected = 0
    first = 0
    menu = -1
    confirm = false
    choices.clear()
    note = ""
    release()
    show()
    queue_redraw()


# 这页从战役快照推导，不进入永久图鉴。
func summary(members: Dictionary, flags: Dictionary) -> Dictionary:
    var c: Dictionary = book.counts
    var lines: Array[String] = []
    lines.append("军团留名 %d 人，阵亡 %d 人，负伤 %d 人，离队或失联 %d 人。" % [c.total,c.lost,c.hurt,c.away])
    lines.append("完成个人任务 %d 项，缔结 S 关系 %d 对、A★ 羁绊 %d 对。" % [c.tasks,c.lovers,c.stars])
    var side_count := 0
    for i in range(101,109):
        if flags.get("optional_done_%d" % i,false):
            side_count += 1
    if side_count>0:
        lines.append("军团纪事中记下了 %d 处支线战场的胜利。" % side_count)
    var high := 0
    var veteran := ""
    var joint := 0
    for id: int in book.states:
        var unit: Dictionary = members.get(id,{})
        if unit.get("kills",0)>high:
            high = unit.kills
            veteran = Book.Tales.PEOPLE[id][0]
            joint = 1
        elif unit.get("kills",0)==high:
            joint += 1
    if high>0:
        if joint>1:
            lines.append("现有战绩记录合计击破 %d 人，%d 位成员并列最高，各 %d 次。" % [c.kills,joint,high])
        else:
            lines.append("现有战绩记录合计击破 %d 人，%s以 %d 次击破居首。" % [c.kills,veteran,high])
    if flags.has("reputation"):
        lines.append("终战时民众信望　%d / 100" % flags.reputation)
    if flags.get("route_9","") in ["A","B"]:
        lines.append("第九章行军路线　"+("北境的铁蹄" if flags.route_9=="A" else "黄金的港口"))
    return {"group":"终局","title":"军团战报","text":"\n".join(lines),"route":book.route,"label":"通关总结"}


func release() -> void:
    held = ""
    delay = 0.0


func _process(delta: float) -> void:
    if not is_visible_in_tree() or held=="":
        return
    delay -= delta
    if delay<=0:
        delay = 0.13
        operate(held)


func select(index: int) -> void:
    selected = posmod(index,pages.size())
    first = clampi(first,maxi(0,selected-VISIBLE+1),selected)
    first = mini(first,maxi(0,pages.size()-VISIBLE))
    queue_redraw()


func section(step: int) -> void:
    var pos := selected
    for i in pages.size():
        pos = posmod(pos+step,pages.size())
        if pages[pos].group!=pages[selected].group:
            while pos>0 and pages[pos-1].group==pages[pos].group:
                pos -= 1
            select(pos)
            return


func close_panel() -> void:
    hide()
    closed.emit()


func operate(op: String) -> void:
    if not is_visible_in_tree() or pages.is_empty():
        return
    note = ""
    if menu>=0:
        if op in ["back","cycle"]:
            if confirm:
                confirm = false
                menu = 2
            else:
                menu = -1
        elif op in ["up","prev","down","next"]:
            menu = posmod(menu+(-1 if op in ["up","prev"] else 1),2 if confirm else 4)
        elif op=="ok":
            if confirm:
                if menu==0:
                    confirm = false
                    menu = 2
                else:
                    var payload := Cycle.prepare(legacy,choices)
                    if not payload.is_empty():
                        hide()
                        new_cycle.emit(payload)
                        return
            elif menu==3:
                menu = -1
            elif menu==2:
                confirm = true
                menu = 0
            else:
                var key: String = Cycle.OPTIONS.keys()[menu]
                if key in choices:
                    choices.erase(key)
                elif Cycle.cost(choices)+Cycle.OPTIONS[key][1] <= legacy.points:
                    choices.append(key)
                else:
                    note = "通关积分不足"
        queue_redraw()
        return
    match op:
        "up": select(selected-1)
        "down": select(selected+1)
        "prev": section(-1)
        "next": section(1)
        "ok": select(selected+1)
        "cycle":
            menu = 0
            queue_redraw()
        "back": close_panel()


func slot(i: int) -> Rect2:
    return Rect2(38,138+50*(i-first),304,46)


func button(i: int) -> Rect2:
    return Rect2(38,552+56*i,304,48)


func option(i: int) -> Rect2:
    return Rect2(342,302+i*62,596,54)


func mouse(event: InputEventMouse) -> void:
    if not event is InputEventMouseButton or not event.pressed:
        return
    var p: Vector2 = get_global_transform_with_canvas().affine_inverse()*event.position
    if event.button_index==MOUSE_BUTTON_RIGHT:
        operate("back")
    elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
        operate("up" if event.button_index==MOUSE_BUTTON_WHEEL_UP else "down")
    elif event.button_index==MOUSE_BUTTON_LEFT:
        if menu>=0:
            for i in (2 if confirm else 4):
                if option(i).has_point(p):
                    menu = i
                    operate("ok")
                    return
        else:
            for i in range(first,mini(first+VISIBLE,pages.size())):
                if slot(i).has_point(p):
                    select(i)
                    return
            if button(0).has_point(p):
                operate("cycle")
            elif button(1).has_point(p):
                operate("back")
            elif Rect2(384,92,856,560).has_point(p):
                operate("ok")


func _input(event: InputEvent) -> void:
    if not is_visible_in_tree() or pages.is_empty():
        return
    if event is InputEventMouse:
        get_viewport().set_input_as_handled()
        if event is InputEventMouseButton:
            release()
        mouse(event)
        return
    var op := ""
    if event is InputEventKey:
        if event.echo or event.ctrl_pressed or event.meta_pressed or event.alt_pressed:
            return
        op = KEYS.get(event.keycode,"")
    elif event is InputEventJoypadButton:
        op = PAD.get(event.button_index,"")
    elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
        if absf(event.axis_value)<0.4:
            if (event.axis==JOY_AXIS_LEFT_X and held in ["prev","next"]) or (event.axis==JOY_AXIS_LEFT_Y and held in ["up","down"]):
                release()
            return
        if absf(event.axis_value)<0.6:
            return
        op = ("prev" if event.axis_value<0 else "next") if event.axis==JOY_AXIS_LEFT_X else ("up" if event.axis_value<0 else "down")
        if held==op:
            return
    if op=="":
        return
    get_viewport().set_input_as_handled()
    if not event is InputEventJoypadMotion and not event.pressed:
        if op==held:
            release()
        return
    held = op if op in ["up","down","prev","next"] else ""
    delay = 0.36
    operate(op)


func label(text: String, x: int, y: int, px: int, tint: Color, width: int, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
    var points := px
    while points>18 and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x>width:
        points -= 1
    draw_string(font,Vector2(x,y),text,align,width,points,tint)


func frame(rect: Rect2, fill: Color, line: Color) -> void:
    draw_rect(rect,fill)
    draw_rect(rect,line,false,2)


func body_lines(text: String) -> Array[String]:
    var lines: Array[String] = []
    for paragraph: String in text.split("\n"):
        var rest := paragraph
        while font.get_string_size(rest,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x>794:
            var cut := mini(35,rest.length()-6)
            for i in range(cut-1,16,-1):
                if "，。！？；".contains(rest[i]):
                    cut = i+1
                    break
            while cut>1 and "，。！？、」”".contains(rest[cut]):
                cut -= 1
            lines.append(rest.left(cut))
            rest = rest.substr(cut)
        lines.append(rest)
    return lines


func _draw() -> void:
    if pages.is_empty():
        return
    var entry: Dictionary = pages[selected]
    var c: Dictionary = book.counts
    draw_rect(Rect2(0,0,1280,720),DEEP)
    draw_rect(Rect2(0,0,1280,72),NAVY)
    draw_rect(Rect2(0,72,1280,2),BRASS)
    label("灰 烬 王 冠",38,49,28,GOLD,175)
    label("通关回顾　 /　"+book.name,239,48,23,PALE,470)
    label("终章完成　·　路线 "+book.route+"　　 通关积分  %d" % legacy.points,758,47,20,GOLD,482,RIGHT)
    label("后日谈",39,115,24,PALE,142)
    label("%02d  /  %02d" % [selected+1,pages.size()],178,115,19,MUTED,162,RIGHT)
    for i in range(first,mini(first+VISIBLE,pages.size())):
        var rect := slot(i)
        var active := selected==i
        frame(rect,Color("25465b") if active else NAVY,GOLD if active else EDGE)
        if active:
            draw_rect(Rect2(rect.position,Vector2(5,46)),GOLD)
        label(pages[i].group,52,int(rect.position.y)+30,18,GOLD if active else SEA,51)
        label(pages[i].title,109,int(rect.position.y)+31,20,PALE,224)
    if pages.size()>VISIBLE:
        var scale_y := 396.0/pages.size()
        draw_rect(Rect2(350,138,4,396),EDGE)
        draw_rect(Rect2(350,138+first*scale_y,4,maxf(5,VISIBLE*scale_y)),GOLD)
    for i in 2:
        frame(button(i),NAVY,BRASS if i==0 else EDGE)
        label(["开启新周目","结束回顾"][i],38,int(button(i).position.y)+32,21,GOLD if i==0 else MUTED,304,CENTER)
    frame(Rect2(381,95,862,562),NAVY,BRASS)
    if not scenes.has(entry.route):
        scenes[entry.route] = Horizon.new().render(entry.route)
    draw_texture_rect(scenes[entry.route],Rect2(384,98,856,188),false)
    draw_rect(Rect2(384,286,856,2),BRASS)
    label(entry.title,415,338,32,GOLD,453)
    label(("旧卷 "+entry.route+"  " if entry.group=="旧卷" else "")+entry.label,875,335,18,SEA,331,RIGHT)
    var lines := body_lines(entry.text)
    var spacing := mini(34,floori(229.0/maxi(1,lines.size())))
    for i in lines.size():
        label(lines[i],416,383+i*spacing,22,PALE,796)
    draw_rect(Rect2(415,596,794,1),EDGE)
    label("本周目 %d 人　 阵亡 %d　 负伤 %d　 离队 %d　 个人任务 %d　 S %d　 A★ %d" % [
        c.total,c.lost,c.hurt,c.away,c.tasks,c.lovers,c.stars],415,632,19,MUTED,794,CENTER)
    if menu>=0:
        draw_menu()
        return
    # 键盘左右换章、侧栏键开新周目，手柄则用肩键和威胁键。
    var hud: Variant = get_parent().get("hud")
    var keyboard: bool = hud != null and hud.controls == "keys"
    var pairs := [["accept","下一页"],["back","返回"],["panel" if keyboard else "threat","新周目"],
        ["up","上一页"],["down","下一页"],["left" if keyboard else "prev","上一章"],
        ["right" if keyboard else "next","下一章"]]
    Prompts.footer(self,font,pairs,Vector2(640,690),1180.0)


func draw_menu() -> void:
    draw_rect(Rect2(0,0,1280,720),Color("060d19de"))
    frame(Rect2(303,135,674,450),NAVY,GOLD)
    label("确认开启新周目" if confirm else "周目继承",342,193,30,GOLD,410)
    label("剩余 %d 积分" % [legacy.points-Cycle.cost(choices)],718,191,20,SEA,220,RIGHT)
    label("保留已开放的剧情、音乐、支援对话、世界资料和后日谈。",342,238,20,PALE,596)
    label("军团、等级、财物、战损和剧情决定从头开始。",342,272,20,MUTED,596)
    var captions := ["返回调整","确认开始"] if confirm else ["","","继续","取消"]
    if not confirm:
        for i in 2:
            var key: String = Cycle.OPTIONS.keys()[i]
            var row: Array = Cycle.OPTIONS[key]
            captions[i] = "%s　%s　%d 点　%s" % ["已选" if key in choices else "未选",row[0],row[1],row[2]]
    for i in captions.size():
        frame(option(i),Color("28485d") if i==menu else DEEP,GOLD if i==menu else EDGE)
        label(captions[i],351,int(option(i).position.y)+35,20,GOLD if i==menu else PALE,578,CENTER)
    if confirm:
        label("本次使用 %d 积分。开始后由主菜单接管新旅程。" % Cycle.cost(choices),342,480,20,PALE,596,CENTER)
    label(note,342,565,18,SEA,596,CENTER)
    Prompts.footer(self,font,[["accept","确认"],["back","返回调整" if confirm else "取消"],
        ["up","上一项"],["down","下一项"]],Vector2(640,690),800.0)
