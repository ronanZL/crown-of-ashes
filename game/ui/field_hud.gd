extends RefCounted

const Forecast = preload("res://intel/forecast.gd")
const Cards = preload("res://ui/float_cards.gd")
const Prompts = preload("res://ui/prompts.gd")
const Orders = preload("res://campaign/orders.gd")
const Guide = preload("res://guide/handbook.gd")
const FULL := Rect2(0,0,1280,720)
const OUT := Vector2i(-1,-1)
const INK := Color("0c192af5")
const GOLD := Color("efc677")
const WEAPON_WIDTH := 374
const WEAPON_GAP := 12
var tray := false
var menu := Rect2()
var weapon_box := Rect2()
var command_step := 44
var cards := {}
var pins: Array[Vector2] = []
var radius := 25.0
var note_box := Rect2()
var tips_center := Vector2(640,686)
var last_page := ""
var since := 0.0
var quiet := 0.0
var card_start := {}
var last_places := {}
var preview_key: Array = []
var taught_art := false
var unlock_seconds := 0.0

func point(v: Dictionary, cell: Vector2i) -> Vector2:
    return v.board_pos+(Vector2(cell)+Vector2(0.5,0.5))*v.tile_size


func command_menu(h, entries: Array, anchor: Vector2) -> void:
    var v: Dictionary = h.view
    var touch: bool = h.controls=="touch" or v.get("mobile",false)
    var w := 202 if touch else 168
    var step := mini(58 if touch else 44, floori(540.0/entries.size()))
    command_step = step
    var height := entries.size()*step+12
    var size := Vector2(w,height)
    var gap := radius+16
    var limits := Rect2(Vector2(22,68),Vector2(1236,576)-size)
    if entries.any(func(row): return row.id in ["strike","weapons"]):
        limits.size.x -= WEAPON_WIDTH+WEAPON_GAP
    # 只按棋盘内容选址。鼠标移向按钮时，不因悬停格变化挪动菜单。
    var weights := {}
    for p: Vector2i in v.moves:
        weights[p] = 240
    for p: Vector2i in v.attacks:
        weights[p] = 750
    for u: Dictionary in v.units:
        if u.hp>0:
            weights[u.pos] = 50000 if u.pos in v.attacks else 3000
    for p: Vector2i in v.get("healing_cells",[]):
        weights[p] = 50000
    for p: Vector2i in v.get("markers",{}):
        weights[p] = 50000
    if not v.target.is_empty():
        weights[v.target.pos] = 100000
    var obstacles: Array[Vector3] = []
    for p: Vector2i in weights:
        var center := point(v,p)
        obstacles.append(Vector3(center.x,center.y,weights[p]))
    var best := INF
    var right := anchor.x+gap
    var left := minf(anchor.x-gap-w,limits.end.x)
    var middle := anchor-size*0.5
    # 优先贴身两侧；沿格边搜索空隙，拥挤时才退到外围。
    var stride := maxf(32,v.tile_size)
    var xs := [right,left,middle.x]
    var ys := [middle.y,anchor.y+gap,anchor.y-gap-height]
    for i in range(1,7):
        xs.append_array([right+i*stride,left-i*stride])
        ys.append_array([middle.y+i*stride,middle.y-i*stride])
    xs.append_array([limits.position.x,limits.end.x])
    ys.append_array([limits.position.y,limits.end.y])
    var positions := {}
    for x: float in xs:
        for y: float in ys:
            var pos := Vector2(x,y).clamp(limits.position,limits.end).round()
            if positions.has(pos):
                continue
            positions[pos] = true
            var rect := Rect2(pos,size)
            if rect.grow(radius+12).has_point(anchor):
                continue
            var score := pos.distance_to(middle)
            if score>=best:
                continue
            var padded := rect.grow(radius+5)
            for obstacle in obstacles:
                var at := Vector2(obstacle.x,obstacle.y)
                if padded.has_point(at):
                    # 先确保能点中合法格心，再为整格、地标和单位留白。
                    if rect.has_point(at):
                        score += 1000000.0
                    score += obstacle.z
                    if score>=best:
                        break
            if score<best:
                best = score
                menu = rect
    if v.get("weapon_order","")!="":
        return
    for i in entries.size():
        var row: Dictionary = entries[i]
        h.button(row.id,row.text,int(menu.position.x)+7,int(menu.position.y)+7+step*i,w-14,step-3,row.id=="strike")


# 武器表和原指令并排显示，只有右侧武器行接受输入。
func prepare_weapons(h) -> void:
    var v: Dictionary = h.view
    if not menu.has_area():
        command_menu(h,v.commands,point(v,v.selected.pos))
    var height: int = v.choices.size()*52+56
    var y := clampi(int(menu.position.y),22,650-height)
    weapon_box = Rect2(menu.end.x+WEAPON_GAP,y,WEAPON_WIDTH,height)
    for i in v.choices.size():
        var item: Dictionary = v.choices[i]
        h.button("answer_"+item.id,item.text,int(weapon_box.position.x)+12,y+10+i*52,350,44)
    if h.focused not in h.active:
        h.focus_action(h.active.front())


func draw_weapons(h) -> void:
    var v: Dictionary = h.view
    for rect: Rect2 in [menu,weapon_box]:
        h.draw_rect(rect.grow(4),Color("060c16bf"))
        h.draw_rect(rect,INK)
        h.draw_rect(rect,GOLD,false,2)
    for i in v.commands.size():
        var entry: Dictionary = v.commands[i]
        var y: int = int(menu.position.y)+7+i*command_step
        var active: bool = entry.id==v.weapon_order
        h.box(int(menu.position.x)+7,y,int(menu.size.x)-14,command_step-3,Color("544332") if active else Color("192940"))
        h.label(entry.text,int(menu.position.x),y+floori(command_step*0.5)+5,int(menu.size.x),17,GOLD if active else h.MUTED,h.CENTER,active)
    var index: int = maxi(0,h.active.find(h.focused))
    var x := int(weapon_box.position.x)
    var bottom := int(weapon_box.end.y)
    h.box(x+10,bottom-43,354,1,h.EDGE)
    h.label(v.choices[index].impact,x+8,bottom-16,358,16,h.IVORY,h.CENTER)


func _pointer(h: Variant, anchor: Vector2) -> void:
    var x := menu.position.x
    var direction := -1
    if anchor.x>menu.get_center().x:
        x = menu.end.x
        direction = 1
    var y := clampf(anchor.y,menu.position.y+14,menu.end.y-14)
    var vertical := anchor.x>=menu.position.x and anchor.x<=menu.end.x
    for key: String in h.active:
        var button: Button = h.buttons[key]
        if button.is_hovered() or key==h.focused:
            vertical = false
            y = button.get_rect().get_center().y
            if button.is_hovered():
                break
    var tip := Vector2(x,roundf(y))
    if vertical:
        direction = -1 if anchor.y<menu.position.y else 1
        tip.x = roundf(clampf(anchor.x,menu.position.x+14,menu.end.x-14))
        tip.y = menu.position.y if direction<0 else menu.end.y
    for i in 6:
        var offset := Vector2(direction*(i*2+2),0)
        var size := Vector2(2,18-i*3)
        if vertical:
            offset = Vector2(offset.y,offset.x)
            size = Vector2(size.y,size.x)
        h.draw_rect(Rect2((tip+offset-size*0.5).round(),size),Cards.GOLD if i<4 else Cards.PAPER)


func place(kind: String, size: Vector2, options: Array) -> Rect2:
    var best := INF
    var answer := Rect2()
    for candidate: Vector2 in options:
        var zone := Rect2(candidate,size)
        if not FULL.encloses(zone):
            continue
        var penalty := 0.0
        for r: Rect2 in cards.values():
            if zone.grow(6).intersects(r):
                penalty += 1000000.0
        if zone.grow(5).intersects(menu) and menu.has_area():
            penalty += 1000000.0
        for i in pins.size():
            if zone.grow(radius).has_point(pins[i]):
                penalty += 1000.0 if i<3 else 1.0
        if penalty<best:
            answer = zone
            best = penalty
        if penalty==0:
            break
    if best<1000000 and (best<1000 or kind=="forecast"):
        cards[kind] = answer
        if last_places.get(kind,Rect2())!=answer:
            card_start[kind] = Time.get_ticks_msec()
        last_places[kind] = answer
        return answer
    return Rect2()


func prepare(h) -> void:
    var v: Dictionary = h.view
    var mode: String = v.mode
    if mode=="idle" and v.get("chapter",-1)==2 and not taught_art and v.get("teaching",true):
        taught_art = true
        unlock_seconds = 6.0
    var now := mode+str(v.get("chapter",-1))+str(tray)
    if last_page!=now:
        since = 0
        quiet = 0
        last_page = now
    if mode!="preview":
        preview_key.clear()
    menu = Rect2()
    cards.clear()
    note_box = Rect2()
    pins.clear()
    radius = ceilf(v.tile_size*0.5)
    if v.get("overview",false):
        h.button("overview","返回战场",1100,656,160,46)
        return
    if mode=="busy":
        return
    for cell: Vector2i in [v.hover_cell,v.selected.get("pos",OUT),v.target.get("pos",OUT)]:
        pins.append(point(v,cell))
    for cell: Vector2i in v.path:
        pins.append(point(v,cell))
    for u: Dictionary in v.units:
        if u.hp>0:
            pins.append(point(v,u.pos))
    if mode=="preview":
        var key := [v.selected.id,v.target.id,v.selected.weapon,v.get("pending_weapon",-1),
            v.get("art_id",""),v.preview.get("attacker",{}),v.preview.get("defender",{})]
        if key!=preview_key:
            preview_key = key.duplicate(true)
            since = 0
        var spots := [Vector2(14,136),Vector2(736,136),Vector2(375,192),Vector2(375,64)]
        var rect := place("forecast",Vector2(530,436 if v.compare else 378),spots)
        var x := int(rect.position.x)
        var y := int(rect.position.y)
        h.button("attack","确认攻击",x+308,int(rect.end.y)-53,210,42,true)
        if v.can_assist:
            h.button("assist","协攻  "+("开" if v.assist else "关"),x+12,int(rect.end.y)-53,164,42)
        if v.compare:
            h.button("weapon_prev","‹ 上一把  "+v.get("weapon_prev",""),x+12,y+10,166,42)
            h.button("weapon_next","下一把  "+v.get("weapon_next","")+" ›",x+352,y+10,166,42)
        tips_center = Vector2(640,686)
        return
    var story: bool = v.get("chapter",-1)>=0
    if mode=="idle":
        if tray:
            var list := []
            if story:
                list.append({"id":"save","text":"保存进度"})
                if v.can_undo and v.remaining>0:
                    list.append({"id":"undo","text":"回溯  %d"%v.remaining})
            if not v.get("pins",[]).is_empty():
                list.append({"id":"unpin","text":"清除敌军标记"})
            list.append({"id":"end_turn","text":"结束回合"})
            list.append({"id":"overview","text":"战场全览"})
            list.append({"id":"threat","text":"威胁  "+("开" if v.threat else "关")})
            list.append({"id":"speed","text":"动画  "+("快速" if v.fast else "普通")})
            if story:
                list.append({"id":"handbook","text":"战场手册"})
                if not v.get("recent",[]).is_empty():
                    list.append({"id":"journal","text":"战场记录"})
            list.append({"id":"menu","text":"回主菜单"})
            list.append({"id":"panel","text":"返回战场"})
            command_menu(h,list,Vector2(1260,360))
        else:
            h.button("panel","战场菜单",1102,650,162,50)
            if story:
                h.button("handbook","战场手册",1102,597,162,46)
    elif not v.get("aiming",false):
        command_menu(h,v.commands,point(v,v.selected.pos))
    var shown: Dictionary = v.hover if not v.hover.is_empty() else v.selected
    if not shown.is_empty():
        place("unit",Vector2(300,104),[Vector2(14,14),Vector2(966,14),Vector2(14,532),Vector2(490,14)])
    place("phase",Vector2(278,66),[Vector2(988,14),Vector2(14,14),Vector2(501,14),Vector2(14,120)])
    if v.hover_cell!=OUT or not v.selected.is_empty():
        place("tile",Vector2(222,64),[Vector2(14,642),Vector2(14,572),Vector2(528,14),Vector2(14,128)])
    tips_center = Vector2(643,684)
    if Rect2(257,660,772,48).grow(radius).has_point(pins[0]):
        tips_center.y = 38
    note_box = place("notice",Vector2(506,42),[Vector2(387,14),Vector2(387,606),Vector2(387,124)])
    if tips_center.y==38:
        for kind in ["phase","tile","unit"]:
            if Rect2(326,14,634,50).intersects(cards.get(kind,Rect2())):
                tips_center.y = 92
                break


func draw(h) -> void:
    var v: Dictionary = h.view
    var mode: String = v.mode
    if v.get("overview",false):
        return
    if mode=="busy":
        if v.team==1:
            h.draw_rect(Rect2(538,14,204,36),Color("441c2be8"))
            h.label("敌 方 阶 段",538,39,204,18,h.RED,h.CENTER,true)
            if h.controls in ["keys","pad"]:
                h.draw_rect(Rect2(526,656,228,40),INK)
                h.label("长按 "+h.bindings.hint("next",h.controls=="pad")+" 加速",526,683,228,16,GOLD,h.CENTER,true)
        return
    var detail: int = h.screen.detail if h.dual_active else 2
    var frame_time := Time.get_ticks_msec()
    var card_view := v.duplicate()
    card_view.card_unit = v.hover if not v.hover.is_empty() else v.selected
    for kind: String in cards:
        if kind=="notice" or (detail<2 and (detail==0 or kind!="phase")):
            continue
        var box: Rect2 = cards[kind]
        var progress := 1.0 if v.get("reduced",false) else clampf((frame_time-card_start.get(kind,0))/135.0,0,1)
        if kind=="forecast":
            h.draw_rect(box,INK)
            h.draw_rect(box,GOLD,false,2)
            if v.compare:
                h.label(v.selected.weapon,int(box.position.x)+182,int(box.position.y)+38,166,21,GOLD,h.CENTER,true)
                box.position.y += 58
            if not v.can_assist:
                h.label("本次攻击将结束行动",int(box.position.x)+18,int(cards.forecast.end.y)-25,266,16,h.MUTED)
            box.size.y = 316
            card_view.forecast_detail = true
            card_view.loss_progress = smoothstep(0.0,0.16,since)
            Forecast.draw(h,box,card_view)
            continue
        elif progress<1:
            box.position.x += roundf((-15 if box.position.x<600 else 15)*(1-progress)*(1-progress))
        Cards.draw(h,kind,box,card_view)
    if detail<2:
        return
    if menu.has_area():
        h.draw_rect(menu.grow(3),Color("060c16b5"))
        h.draw_rect(menu,INK)
        h.draw_rect(menu,GOLD,false,2)
        if not tray:
            _pointer(h,point(v,v.selected.pos))
    var message := ""
    if mode!="preview":
        message = Orders.path_info(v)
        if v.get("aiming",false):
            message = "%s   ›   %s    ·    选择攻击目标" % [v.selected.weapon,v.hover.get("name","")]
        elif v.get("picking",false):
            message = "选一格作为途经点，再选落点"
        elif mode=="idle" and v.hover.get("team",-1)==1:
            message = "再次选择可解除锁定" if v.hover.id in v.get("pins",[]) else "选择敌军可锁定其移动与攻击范围"
            if v.get("intent","")!="":
                message = v.intent+"　·　"+("解除锁定" if v.hover.id in v.get("pins",[]) else "选择锁定")
        elif v.get("risk",{}).get("count",0)>0:
            message = (message+"　" if message!="" else "")+v.risk.text
        elif mode=="selected" and v.get("waypoint",OUT)!=OUT and message=="":
            message = "已设途经点，选择落点或取消"
        if v.get("risk",{}).get("lethal",false) and not v.get("picking",false) and not v.get("aiming",false):
            message = "危险  "+message
        if message=="" and mode=="idle" and unlock_seconds>0 and v.chapter==2 and (v.report=="" or v.report=="已保存章前进度"):
            message = "战技已开放　装备主动战技后，射程内有目标时可选用"
        if message=="" and mode=="idle" and v.report!="":
            message = v.report
        if message=="" and mode in ["moved","selected"] and v.get("special",false):
            message = v.art_name+"  ·  "+v.selected.weapon+"　选择目标"
        if message=="" and v.get("teaching",true):
            message = Guide.tip(v)
        if message!="" and note_box.has_area() and tips_center.y>100:
            var rect := note_box
            if h.regular.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x>482:
                rect.size.y = 74
                h.draw_rect(rect,INK)
                h.draw_multiline_string(h.regular,rect.position+Vector2(12,20),message,h.CENTER,482,15,3,GOLD,TextServer.BREAK_GRAPHEME_BOUND)
            else:
                h.draw_rect(rect,Color("622331f5") if v.get("risk",{}).get("lethal",false) else Color("081524e8"))
                h.label(message,int(rect.position.x)+9,int(rect.position.y)+28,488,17,GOLD,h.CENTER)
    if h.controls=="touch":
        return
    var pad: bool = h.controls!="keys"
    var pairs := [["accept","确定"]]
    if mode!="idle" or tray:
        pairs.append(["back","返回"])
    if mode=="preview":
        if v.compare:
            pairs.append_array([["prev","上一把"],["next","下一把"]])
    elif v.get("aiming",false):
        pairs.append_array([["prev","上个目标"],["next","下个目标"]])
    elif not tray:
        if pad and ("inspect" in h.active or (mode=="idle" and not v.hover.is_empty())):
            pairs.append(["inspect","详情"])
        pairs.append(["threat","威胁"])
        pairs.append(["panel","菜单" if mode=="idle" else "指令"])
        if mode=="idle":
            pairs.append(["prev","上一人"])
            pairs.append(["next","下一人"])
            if pad:
                pairs.append(["overview","全览"])
    var strip := Prompts.strip(h,h.bold,h.bindings,pad,pairs,tips_center,26,630 if tips_center.y<100 else 780)
    if h.bindings and not v.get("reduced",false) and quiet>3.0:
        h.draw_rect(strip,Color(0.03,0.07,0.13,smoothstep(3.0,3.45,quiet)*0.46))
