extends Control

const Prompts = preload("res://ui/prompts.gd")

signal closed()

const Bonds = preload("res://skills/bonds.gd")
const Duos = preload("res://skills/duos.gd")
const Dusk = preload("res://ui/dusk.gd")
const GOLD := Color("f2c678")
const IVORY := Color("fff1d3")
const MUTED := Color("abbed3")
const CYAN := Color("7edfff")
const EDGE := Color("435772")
const PANEL := Color("101c30")
const TABS := ["支援交流","协同设置","往事回看"]
const PAGES := 6
const KEYS := {KEY_UP:"up",KEY_W:"up",KEY_DOWN:"down",KEY_S:"down",KEY_LEFT:"left",KEY_A:"left",
    KEY_RIGHT:"right",KEY_D:"right",KEY_ENTER:"ok",KEY_KP_ENTER:"ok",KEY_SPACE:"ok",KEY_ESCAPE:"back",
    KEY_TAB:"next",KEY_Q:"prev",KEY_E:"next"}
const PAD := {JOY_BUTTON_DPAD_UP:"up",JOY_BUTTON_DPAD_DOWN:"down",JOY_BUTTON_DPAD_LEFT:"left",
    JOY_BUTTON_DPAD_RIGHT:"right",JOY_BUTTON_A:"ok",JOY_BUTTON_B:"back",
    JOY_BUTTON_LEFT_SHOULDER:"prev",JOY_BUTTON_RIGHT_SHOULDER:"next"}
var unit: Dictionary
var camp: Dictionary
var cleared: int
var peers := []
var actions := []
var index := 0
var page := 0
var focus := 0
var right := false
var modal := ""
var pending := ""
var hover := ""
var stick := Vector2.ZERO
var latched := false
var regular := SystemFont.new()
var bold := SystemFont.new()
var sky: Texture2D


func _init() -> void:
    size = Vector2(1280,720)
    mouse_filter = MOUSE_FILTER_STOP
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    regular.font_names = PackedStringArray(["Microsoft YaHei","微软雅黑"])
    bold.font_names = regular.font_names
    bold.font_weight = 700
    hide()


func open(actor: Dictionary,members: Dictionary,storage: Dictionary,chapter: int) -> void:
    unit = actor
    camp = storage
    cleared = chapter
    Bonds.prepare(camp,members,chapter)
    index = 0
    page = 0
    focus = 0
    right = false
    modal = ""
    pending = ""
    hover = ""
    stick = Vector2.ZERO
    latched = false
    if not sky:
        sky = Dusk.new().render(false)
    peers.clear()
    for id in range(1,35):
        var v := Bonds.info(camp,unit.id,id)
        if not v.is_empty():
            peers.append(v)
    peers.sort_custom(func(x: Dictionary,y: Dictionary) -> bool:
        if (x.type == "common") != (y.type == "common"):
            return x.type != "common"
        return x.level > y.level if x.level != y.level else x.b < y.b)
    _refresh()
    show()


func _add(id: String,title: String,detail: String = "",reason: String = "") -> void:
    actions.append({"id":id,"title":title,"detail":detail if reason.is_empty() else reason,"reason":reason})


func _cycle() -> String:
    return str(camp.get("cycle",cleared))


func _refresh() -> void:
    actions.clear()
    hover = ""
    queue_redraw()
    if peers.is_empty():
        return
    var id: int = peers[index].b
    var v := Bonds.info(camp,unit.id,id)
    peers[index] = v
    var t := Bonds.tactics(unit)
    if page == 0:
        for opt: Dictionary in v.choices:
            _add(opt.id,opt.name,"",opt.reason)
        if v.active:
            var pair := Bonds._pair(camp.relationships,v.key)
            for act: String in ["walk","meal"]:
                var reason := ""
                if pair.seen.has(act+"/"+_cycle()):
                    reason = "本期已完成"
                elif act == "meal" and cleared < 4:
                    reason = "第4章后开放"
                elif camp.get("ap",0) < 1:
                    reason = "行动点不足"
                _add(act,"营地散步" if act == "walk" else "共同用餐","行动点 −1",reason)
            for who: int in [unit.id,id]:
                var r: Dictionary = camp.relationships
                var record: Dictionary = r.memories.get(str(who),{})
                if r.joined[str(who)] >= 14 and record.get("partner",unit.id+id-who) == unit.id+id-who and not record.has("2"):
                    _add("memory"+str(who),Bonds.Book.NAMES[who]+"的回忆","支援 +20")
        elif v.states[1] == "阵亡" and v.states[0] == "在队" and v.level > 0 and v.memorial == "":
            _add("mourn","献上悼词","免费")
        _add("single","单身模式（全军）","开启" if camp.relationships.get("single",false) else "关闭")
    elif page == 1:
        var available := "" if v.active else "当前不可用"
        var order: int = t.priority.find(id)
        _add("priority","优先伙伴","第%d位 · 移除" % (order+1) if order >= 0 else "设为首选",available)
        _add("assist","参与协攻","允许" if t.assist else "禁止")
        _add("guard","协防策略",Bonds.POLICIES[t.guard])
        _add("reserve","保留资源","至少 %d" % t.reserve)
        _add("advanced","高级法术协攻","允许" if unit.get("arts",{}).get("advanced",false) else "禁止")
        if unit.id == 2:
            _add("cover","代承危急友军","允许" if t.cover else "禁止")
    else:
        var history := Bonds.replay(camp,unit.id,id)
        for i in history.size():
            var line: String = history[i].get_slice("\n",0)
            _add("log"+str(i),line.left(16)+("…" if line.length() > 16 else ""),"%02d" % (i+1))
    focus = clampi(focus,0,maxi(0,actions.size()-1))


func _do(id: String) -> void:
    var v: Dictionary = peers[index]
    var t := Bonds.tactics(unit)
    match id:
        "walk","meal":
            if camp.get("ap",0) > 0:
                var gain := Bonds.award(camp,unit.id,v.b,id,_cycle())
                if gain > 0:
                    camp.ap -= 1
                    modal = ("散步归来" if id == "walk" else "共进晚餐") + "，两人的支援增加了 %d 点。" % gain
        "single":
            Bonds.single(camp,not camp.relationships.get("single",false))
        "mourn":
            modal = Bonds.mourn(camp,unit.id,v.b)
        "advanced":
            var settings: Dictionary = unit.get_or_add("arts",{})
            settings.advanced = not settings.get("advanced",false)
        "priority","guard","assist","reserve","cover":
            if id == "priority":
                if v.b in t.priority:
                    t.priority.erase(v.b)
                else:
                    t.priority.push_front(v.b)
                    t.priority = t.priority.slice(0,2)
            elif id == "guard":
                var policies := Bonds.POLICIES.keys()
                t.guard = policies[(policies.find(t.guard)+1)%policies.size()]
            elif id == "reserve":
                t.reserve = (t.reserve+1)%11
            else:
                t[id] = not t[id]
            if not Bonds.configure(camp,unit,t.priority,t.guard,t.assist,t.reserve,t.cover):
                modal = "当前成员无法配置协同。"
        _:
            if id.begins_with("log"):
                modal = Bonds.replay(camp,unit.id,v.b)[int(id.substr(3))]
            elif id.begins_with("memory"):
                var who := int(id.substr(6))
                var rec: Dictionary = camp.relationships.memories.get(str(who),{})
                if Bonds.award(camp,who,unit.id+v.b-who,"memory","2" if rec.has("1") else "1") > 0:
                    modal = Bonds.Book.NAMES[who] + ("：那次并肩守夜，我已知道可以把后背交给你。" if rec.has("2") else "：你给我让出火边的座位。那是我第一次觉得，自己也是军团的一员。") + "\n支援 +20"
            else:
                modal = Bonds.choose(camp,unit.id,v.b,id).text
                focus = 0
    _refresh()


func _activate() -> void:
    if actions.is_empty():
        return
    var action: Dictionary = actions[focus]
    if action.reason != "":
        modal = action.reason
    elif action.id in ["friend","accept","star","walk","meal"]:
        pending = action.id
        modal = {"friend":"只保留友情？本周目将无法与这位伙伴恋爱。","accept":"确认建立 S？双方本周目将不再与其他人建立恋爱关系。",
            "star":"确认缔结 A★？双方各占用一个至交名额。","walk":"花费 1 行动点一起散步？","meal":"花费 1 行动点一起用餐？"}[pending]
    else:
        _do(action.id)
    queue_redraw()


func _command(op: String) -> void:
    if modal != "":
        if op in ["ok","back"]:
            var confirm := pending
            pending = ""
            modal = ""
            if op == "ok" and confirm != "":
                _do(confirm)
            queue_redraw()
        return
    if op == "close" or (op == "back" and not right):
        closed.emit()
        return
    if peers.is_empty():
        return
    var step := -1 if op in ["up","prev"] else 1
    match op:
        "back","left": right = false
        "right": right = true
        "prev","next":
            page = posmod(page+step,3)
            focus = 0
            right = true
            _refresh()
        "up","down":
            if right:
                if not actions.is_empty():
                    focus = posmod(focus+step,actions.size())
            else:
                index = posmod(index+step,peers.size())
                focus = 0
                _refresh()
        "ok":
            if right:
                _activate()
            else:
                right = true
    queue_redraw()


func _row(i: int) -> Rect2:
    return Rect2(52,154+i*65,303,60)


func _action(i: int) -> Rect2:
    return Rect2(412,343+i*47,452,42)


func _tab(i: int) -> Rect2:
    return Rect2(392+i*283,91,280,50)


func _hit(p: Vector2) -> String:
    if modal != "":
        if Rect2(560 if pending == "" else 662,435,160,44).has_point(p):
            return "ok"
        if pending != "" and Rect2(458,435,160,44).has_point(p):
            return "back"
        return ""
    if Rect2(1125,22,115,47).has_point(p):
        return "close"
    for i in 3:
        if _tab(i).has_point(p):
            return "tab"+str(i)
    for i in 7:
        if _row(i).has_point(p) and _offset(index,7)+i < peers.size():
            return "peer"+str(_offset(index,7)+i)
    for i in PAGES:
        if _action(i).has_point(p) and _offset(focus,PAGES)+i < actions.size():
            return "act"+str(_offset(focus,PAGES)+i)
    for i in 2:
        if actions.size() > PAGES and Rect2(762+i*48,624,43,28).has_point(p):
            return "earlier" if i == 0 else "later_page"
        if Rect2(260+i*48,611,43,35).has_point(p):
            return "up" if i == 0 else "down"
    return ""


func _offset(selected: int,count: int) -> int:
    return floori(float(selected)/count)*count


func _mouse(event: InputEventMouse) -> void:
    var p := get_global_transform_with_canvas().affine_inverse()*event.position
    var hit := _hit(p)
    if hover != hit:
        hover = hit
        queue_redraw()
    if not event is InputEventMouseButton or not event.pressed:
        return
    if event.button_index == MOUSE_BUTTON_RIGHT:
        _command("back")
    elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and modal == "":
        right = p.x > 380
        _command("up" if event.button_index == MOUSE_BUTTON_WHEEL_UP else "down")
    elif event.button_index == MOUSE_BUTTON_LEFT:
        if hit.begins_with("peer"):
            index = int(hit.substr(4))
            right = false
            focus = 0
            _refresh()
        elif hit.begins_with("tab"):
            page = int(hit.substr(3))
            focus = 0
            right = true
            _refresh()
        elif hit.begins_with("act"):
            focus = int(hit.substr(3))
            right = true
            _activate()
        elif hit in ["earlier","later_page"]:
            right = true
            var pages := ceili(float(actions.size())/PAGES)
            focus = posmod(floori(float(focus)/PAGES)+(1 if hit == "later_page" else -1),pages)*PAGES
            queue_redraw()
        elif hit != "":
            if hit in ["up","down"]:
                right = false
            _command(hit)


func _input(event: InputEvent) -> void:
    if not is_visible_in_tree():
        return
    var op := ""
    if event is InputEventMouse:
        _mouse(event)
        get_viewport().set_input_as_handled()
        return
    if event is InputEventKey and event.pressed and not (event.alt_pressed or event.ctrl_pressed or event.meta_pressed):
        op = KEYS.get(event.keycode,"")
        if event.echo and op not in ["up","down"]:
            return
    elif event is InputEventJoypadButton and event.pressed:
        op = PAD.get(event.button_index,"")
    elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
        stick[event.axis] = event.axis_value
        if stick.length() < 0.4:
            latched = false
        if latched or stick.length() < 0.6:
            return
        latched = true
        if absf(stick.x) > absf(stick.y):
            op = "right" if stick.x > 0 else "left"
        else:
            op = "down" if stick.y > 0 else "up"
    if op != "":
        hover = ""
        get_viewport().set_input_as_handled()
        _command(op)


func _text(x: float,y: float,message: String,px: int = 18,ink: Color = IVORY,
        width: int = -1,align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,strong: bool = false) -> void:
    draw_string(bold if strong else regular,Vector2(x,y),message,align,width,px,ink)


func _box(rect: Rect2,fill: Color,edge: Color) -> void:
    draw_rect(rect,fill)
    draw_rect(rect,edge,false,1)


func _gem(at: Vector2,r: float,ink: Color) -> void:
    draw_colored_polygon(PackedVector2Array([at+Vector2.UP*r,at+Vector2.RIGHT*r,
        at+Vector2.DOWN*r,at+Vector2.LEFT*r]),ink)


func _panel_header() -> void:
    draw_rect(Rect2(0,0,1280,720),Color("091322"))
    draw_texture_rect_region(sky,Rect2(0,0,1280,720),Rect2(0,0,640,360),Color(0.32,0.39,0.56,0.38))
    draw_rect(Rect2(0,0,1280,79),Color("0d192be8"))
    draw_line(Vector2(0,78),Vector2(1280,78),Color("8f754f"))
    for x in [56,76]:
        draw_arc(Vector2(x,40),16,0,TAU,48,GOLD,2,true)
    _gem(Vector2(66,40),5,IVORY)
    _text(108,53,"支援纪事",30,GOLD,-1,HORIZONTAL_ALIGNMENT_LEFT,true)
    _text(255,50,"／   "+unit.name,23)
    _text(750,48,"整备行动点",17,MUTED)
    for i in maxi(3,camp.get("ap",0)):
        _gem(Vector2(865+i*19,41),7,GOLD if i < camp.get("ap",0) else EDGE)
    _text(961,49,"第 %02d 章后" % cleared,17,MUTED,130,HORIZONTAL_ALIGNMENT_CENTER)
    _box(Rect2(1125,22,115,47),Color("20344f"),GOLD if hover == "close" else EDGE)
    _text(1125,52,"返  回",19,IVORY,115,HORIZONTAL_ALIGNMENT_CENTER)
    draw_rect(Rect2(0,666,1280,54),Color("0c1627"))
    if modal.is_empty():
        var pairs := [["back","返回"]]
        if not peers.is_empty():
            # 键盘空格用于确认，此页用侧栏键翻到下一页。
            var hud: Variant = get_parent().get("hud")
            var next_page := "panel" if hud != null and hud.controls == "keys" else "next"
            pairs.push_front(["accept","确认" if right else "进入"])
            pairs.append_array([["prev","上一页"],[next_page,"下一页"],["left","伙伴"],["right","操作"],
                ["up","上一项"],["down","下一项"]])
        Prompts.footer(self,regular,pairs,Vector2(539,693),1010.0)
    _text(930,700,"单身模式  " + ("开" if camp.relationships.get("single",false) else "关"),17,GOLD,306,HORIZONTAL_ALIGNMENT_RIGHT)


func _roster() -> void:
    _box(Rect2(39,91,329,565),PANEL,EDGE)
    _text(60,130,"同行伙伴",21,GOLD,-1,HORIZONTAL_ALIGNMENT_LEFT,true)
    _text(188,129,"%d 人" % peers.size(),17,MUTED,156,HORIZONTAL_ALIGNMENT_RIGHT)
    draw_line(Vector2(54,142),Vector2(353,142),EDGE)
    var start := _offset(index,7)
    for i in mini(7,peers.size()-start):
        var v: Dictionary = peers[start+i]
        var rect := _row(i)
        var y := rect.position.y
        var selected := index == start+i
        var color := GOLD if selected else (CYAN if v.level > 0 else MUTED)
        var hot := hover == "peer"+str(start+i)
        _box(rect,Color("2a405c") if selected or hot else Color("172840"),
            GOLD if (selected and not right) or hot else Color("253951"))
        if selected:
            draw_rect(Rect2(52,y,4,60),GOLD)
        _text(66,y+38,v.rank,17 if v.level == 0 else 20,color,52,HORIZONTAL_ALIGNMENT_CENTER,true)
        draw_line(Vector2(123,y+11),Vector2(123,y+49),EDGE)
        _text(138,y+26,v.names[1],19,IVORY,-1,HORIZONTAL_ALIGNMENT_LEFT,true)
        _text(138,y+49,v.states[1] if not v.active else v.category,15,MUTED)
        _text(271,y+37,str(v.points),17,color,65,HORIZONTAL_ALIGNMENT_RIGHT)
    _text(62,636,"%02d  /  %02d" % [index+1,peers.size()],17,MUTED)
    for i in 2:
        _box(Rect2(260+i*48,611,43,35),Color("20344f"),GOLD if hover == ["up","down"][i] else EDGE)
        _text(260+i*48,636,"▲" if i == 0 else "▼",16,GOLD,43,HORIZONTAL_ALIGNMENT_CENTER)


func _banner(v: Dictionary) -> void:
    for i in 3:
        var chosen := page == i
        var r := _tab(i)
        _box(r,Color("293e56") if chosen or hover == "tab"+str(i) else PANEL,GOLD if chosen else EDGE)
        if chosen:
            draw_rect(Rect2(r.position.x,138,280,3),GOLD)
        _text(r.position.x,124,TABS[i],20,GOLD if chosen else MUTED,280,HORIZONTAL_ALIGNMENT_CENTER,chosen)
    var area := Rect2(392,151,846,117)
    draw_texture_rect_region(sky,area,Rect2(0,36,640,89))
    for i in 282:
        draw_rect(Rect2(392+i*3,151,3,117),Color(0.04,0.09,0.17,0.92-0.69*smoothstep(60,236,i)))
    draw_rect(area,EDGE,false)
    _text(420,192,v.title,26,IVORY,-1,HORIZONTAL_ALIGNMENT_LEFT,true)
    _text(420,235,unit.name+"   ×   "+v.names[1],20,GOLD)
    _text(811,192,v.rank,24,GOLD,96,HORIZONTAL_ALIGNMENT_CENTER,true)
    _text(771,235,"%d 支援点" % v.points,18,IVORY,176,HORIZONTAL_ALIGNMENT_CENTER)
    var tiers := ["C","B","A"]
    if v.type not in ["common","story"]:
        tiers.append("A★ / S" if v.type == "love" and v.level < 4 and not camp.relationships.get("single",false) and v.path not in ["friend","refused"] else ("S" if v.level == 5 else "A★"))
    var spacing := 578.0/(tiers.size()-1)
    draw_line(Vector2(432,294),Vector2(1010,294),EDGE,3)
    for i in tiers.size():
        var x: float = 432 + i*spacing
        var need: int = Bonds.NEED[i+1]
        if i > 0:
            var len := clampf(float(v.points-Bonds.NEED[i])/(need-Bonds.NEED[i]),0,1)
            draw_line(Vector2(x-spacing,294),Vector2(x-spacing+spacing*len,294),GOLD,3)
        var ink := GOLD if v.level > i else (CYAN if v.points >= need else MUTED)
        _gem(Vector2(x,294),8,ink)
        if v.level <= i:
            _gem(Vector2(x,294),5,PANEL)
        _text(x-46,322,"%s  %d" % [tiers[i],need],15,ink,96,HORIZONTAL_ALIGNMENT_CENTER)
    _text(1067,306,"已达终段" if v.next == 0 else ("可交流" if v.points >= v.next else "还需 %d 点" % (v.next-v.points)),17,CYAN,146,HORIZONTAL_ALIGNMENT_RIGHT)


func _details(v: Dictionary) -> void:
    _box(Rect2(886,343,332,277),Color("14253b"),EDGE)
    var title := "羁绊记录"
    var desc := ""
    var tail := ""
    if page == 1:
        title = unit.name + "的协同"
        var t := Bonds.tactics(unit)
        var labels: Array[String] = []
        for id: int in t.priority:
            labels.append(Bonds.Book.NAMES[id])
        desc = "优先伙伴   "+("自动" if labels.is_empty() else "、".join(labels))
        tail = {"active":"只要受到伤害就保护。","normal":"单击达到最大生命的两成时保护。",
            "danger":"受击后生命低于三成时保护。","lethal":"仅抵挡致命攻击。","off":"不参与协防。"}[t.guard]
        tail += "\n协攻与协防每个己方阶段共用一次。"
    else:
        desc = "本战支援  %d / %d      收益  %d%%" % [v.earned,v.limit,v.rate]
        if not v.active:
            desc = "当前状态   %s  /  %s" % [v.states[0],v.states[1]]
        if not v.duo.is_empty():
            tail = v.duo[0]+"   ·   "+("已解锁" if v.duo_ready else v.duo[2])+"\n"+Duos.EFFECT[v.key]
        elif v.type == "common":
            tail = "普通默契随点数自动提升，最高 A 级。只提供支援加成。"
        else:
            tail = "B 级起可协攻和协防。协攻须双方射程覆盖同一目标，协防须相邻。"
    _text(904,379,title,20,GOLD,-1,HORIZONTAL_ALIGNMENT_LEFT,true)
    _text(904,413,desc,16,IVORY,304)
    _text(904,445,"至交余位 %d    恋爱余位 %d   %s" % [v.star_free,v.s_free,v.tag],16,MUTED,302)
    draw_line(Vector2(904,464),Vector2(1200,464),EDGE)
    draw_multiline_string(regular,Vector2(904,497),tail,HORIZONTAL_ALIGNMENT_LEFT,292,17,5,IVORY)
    if v.token != "":
        _text(904,601,"信物  "+v.token,16,GOLD)


func _draw() -> void:
    if unit.is_empty() or not sky:
        return
    _panel_header()
    if peers.is_empty():
        _text(0,360,"暂时没有可交流的伙伴",26,MUTED,1280,HORIZONTAL_ALIGNMENT_CENTER)
        return
    _roster()
    _box(Rect2(392,151,846,505),PANEL,EDGE)
    _banner(peers[index])
    _details(peers[index])
    var start := _offset(focus,PAGES)
    for i in mini(PAGES,actions.size()-start):
        var r := _action(i)
        var action: Dictionary = actions[start+i]
        var hot := (right and focus == start+i) or hover == "act"+str(start+i)
        var enabled: bool = action.reason == ""
        var color := IVORY if enabled else MUTED
        _box(r,Color("324760") if hot else Color("1c3049"),GOLD if hot else EDGE)
        _text(428,r.position.y+28,action.title,17,color,420 if action.detail == "" else 315)
        _text(620,r.position.y+28,action.detail,16,GOLD if enabled else MUTED,228,HORIZONTAL_ALIGNMENT_RIGHT)
    if actions.is_empty():
        _text(414,396,"还没有可回看的往事",19,MUTED)
    if actions.size() > PAGES:
        _text(415,645,"上下翻阅   %d / %d" % [focus+1,actions.size()],15,MUTED)
        for i in 2:
            _box(Rect2(762+i*48,624,43,28),Color("20344f"),EDGE)
            _text(762+i*48,644,"▲" if i == 0 else "▼",15,GOLD,43,HORIZONTAL_ALIGNMENT_CENTER)
    if modal != "":
        draw_rect(Rect2(0,0,1280,720),Color("030817cf"))
        _box(Rect2(236,205,808,305),PANEL,GOLD)
        _text(276,251,"确认选择" if pending != "" else peers[index].title,23,GOLD)
        draw_line(Vector2(276,268),Vector2(1004,268),EDGE)
        draw_multiline_string(regular,Vector2(276,307),modal,HORIZONTAL_ALIGNMENT_LEFT,726,20,5,IVORY)
        if pending != "":
            _box(Rect2(458,435,160,44),Color("223751"),GOLD if hover == "back" else EDGE)
            _text(458,464,"取消",18,IVORY,160,HORIZONTAL_ALIGNMENT_CENTER)
        var x := 560 if pending == "" else 662
        _box(Rect2(x,435,160,44),IVORY if hover == "ok" else GOLD,GOLD)
        _text(x,464,"确认" if pending != "" else "继续",18,PANEL,160,HORIZONTAL_ALIGNMENT_CENTER,true)
        Prompts.footer(self,regular,[["accept","确认" if pending != "" else "继续"],
            ["back","取消" if pending != "" else "返回"]],Vector2(640,693),740.0)
