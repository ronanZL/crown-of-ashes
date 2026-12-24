extends Node2D

# 每块屏以同一组逻辑坐标绘制、命中。只采样原场景，不复制战局。
const FULL := Rect2(0,0,1280,720)
const FIELD := Rect2(18,22,838,676)
const INFO := Rect2(862,16,392,470)
const PANEL := Rect2(0,0,1000,800)
const TALL := Rect2(0,0,1000,1608)
const GOLD := Color("f2c678")
const INK := Color("101b2b")
const BLUE := Color("7edfff")
const IVORY := Color("fff1d3")

var game: Node
var source: Texture2D
var role := "all"
var region := Rect2()
var available := Rect2()
var canvas := FULL
var answers: Dictionary = {}
var header_y := 0
var map_box := Rect2()
var crop := FIELD
var page := Rect2()
var page_source := FULL
var buttons: Dictionary = {}
var captions: Dictionary = {}
var info_box := Rect2()
var details := false
var left := false
var show_transport := false


static func fit(content: Vector2, box: Rect2) -> Rect2:
    var extent := content * minf(box.size.x/content.x,box.size.y/content.y)
    return Rect2(box.get_center()-extent*0.5,extent)


func place(box: Rect2, kind: String) -> void:
    role = kind
    available = box
    _fit_canvas(FULL)
    visible = box.has_area()


func _fit_canvas(area: Rect2) -> void:
    canvas = area
    region = fit(area.size,available)
    position = region.position
    scale = region.size / area.size
    var smooth: bool = role == "panel" or area == TALL or (game and game.mode == "choice")
    texture_filter = TEXTURE_FILTER_LINEAR if smooth else TEXTURE_FILTER_NEAREST


func button(key: String, caption: String, box: Rect2) -> void:
    buttons[key] = box
    captions[key] = caption


func compose(zoom: float, center: Vector2, inspect: bool, mirrored: bool) -> void:
    buttons.clear()
    captions.clear()
    answers.clear()
    page = Rect2()
    page_source = FULL
    map_box = Rect2()
    info_box = Rect2()
    details = inspect
    left = mirrored
    queue_redraw()
    if game.duel.visible:
        _fit_canvas(FULL)
        if role != "panel":
            page = FULL
        if role != "map" or show_transport:
            button("@speed","快速播放" if game.duel.speed < 1.5 else "普通播放",Rect2(48,646,234,64))
            button("@skip","跳过本次交战",Rect2(978,646,254,64))
        return
    if field_choice(game):
        _choices()
        return
    if game.confirmation != "" or game.mode not in ["idle","selected","moved","preview","busy"]:
        _fit_canvas(FULL)
        if role == "panel":
            if game.confirmation != "":
                page_source = Rect2(362,226,556,268)
            elif game.mode in ["victory","defeat"]:
                page_source = Rect2(362,132,556,448)
        page = fit(page_source.size,FULL)
        if game.mode in ["camp","careers","personal","bonds","ending"]:
            page = fit(FULL.size,Rect2(0,0,1280,648))
            var labels := ["返回","上一项","下一项","确认"]
            for i in 4:
                button(["@back","@up","@down","@accept"][i],labels[i],Rect2(80+i*290,652,250,58))
        return

    var tall := role == "all" and available.size.y >= available.size.x*1.25
    var compact := tall or (role == "panel" and available.size.y >= available.size.x*0.69)
    var single := role == "all" and not tall
    if tall:
        _fit_canvas(TALL)
    elif compact:
        _fit_canvas(PANEL)
    elif role == "map":
        _fit_canvas(Rect2(Vector2.ZERO,FIELD.size))
    else:
        _fit_canvas(FULL)
    var map_x := 416 if left and single else 0
    var sidebar_x := 12 if left else 876
    if role != "panel":
        var space := PANEL if tall else canvas
        map_box = fit(FIELD.size,Rect2(map_x,0,864,654) if single else space)
        var extent := FIELD.size / zoom
        crop = Rect2(center.clamp(FIELD.position+extent/2,FIELD.end-extent/2)-extent/2,extent)
    if role == "map":
        return
    var keys: Array = game.hud.active.duplicate()
    var extra := {"@details":"点格查看" if details else "查看地形","@side":"指令换侧","@next":"切换角色","@reset":"地图复位"}
    if game.mode=="moved" and "strike" in keys and "handbook" not in keys:
        extra["handbook"] = "战场手册"
    if not single:
        if game.mode != "busy":
            keys.append_array(["@reset","@side"])
        if game.mode in ["idle","selected","moved"]:
            keys.append("@details")
        if game.mode in ["idle","selected"]:
            keys.append("@next")
        if extra.has("handbook"):
            keys.append("handbook")
    elif game.mode != "busy":
        if game.mode != "preview":
            button("@details",extra["@details"],Rect2(map_x+24,658,180,54))
        button("@side","指令换侧",Rect2(map_x+640,658,196,54))
        button("@reset","地图复位",Rect2(map_x+430,658,184,54))
        if game.mode in ["idle","selected"]:
            button("@next","切换角色",Rect2(map_x+224,658,184,54))
        elif extra.has("handbook"):
            button("handbook","战场手册",Rect2(map_x+224,658,184,54))
    if single:
        info_box = Rect2(sidebar_x,8,392,470)
        _grid(keys,extra,Rect2(sidebar_x,486,396,234),57,true)
    elif compact:
        var offset := 808 if tall else 0
        info_box = fit(INFO.size,Rect2(436 if left else 8,offset+8,556,784))
        _grid(keys,extra,Rect2(10 if left else 576,offset+10,420,780),112)
    else:
        info_box = fit(INFO.size,Rect2(684 if left else 32,20,564,680))
        _grid(keys,extra,Rect2(36 if left else 644,28,604,664),94)


func _grid(keys: Array, extra: Dictionary, area: Rect2, limit: int, align_top: bool = false) -> void:
    var rows := maxi(1,ceili(keys.size()/2.0))
    var w := area.size.x/2
    var h := mini(limit,floori(area.size.y/rows))
    var y := area.position.y if align_top else area.get_center().y-floori(rows*h/2.0)
    for i in keys.size():
        var key: String = keys[i]
        var label: String = extra[key] if extra.has(key) else game.hud.buttons[key].text
        button(key,label,Rect2(area.position.x+(i%2)*w,y+floori(i/2.0)*h,w-6,h-6))


static func field_choice(session: Node) -> bool:
    if session.mode != "choice" or session.confirmation != "":
        return false
    for key: String in session.hud.active:
        if key in ["answer_w-1","answer_stats","answer_guide_0"] or (key=="answer_close" and "answer_next" in session.hud.active):
            return true
    return false


func _choices() -> void:
    if available.size.y >= available.size.x*1.25:
        _fit_canvas(TALL)
    elif available.size.y >= available.size.x*0.69:
        _fit_canvas(PANEL)
    else:
        _fit_canvas(FULL)
    var count: int = game.choices.size()
    var top := 360 if canvas == TALL else 146
    var step := mini(148 if canvas == TALL else 100,floori((canvas.size.y-top-16)/count))
    header_y = floori((canvas.size.y-top-count*step)*0.5)
    var y := top + header_y
    for item: Dictionary in game.choices:
        var key: String = "answer_"+item.id
        answers[key] = item
        button(key,item.text,Rect2(26,y,canvas.size.x-52,step-8))
        y += step


func local_point(p: Vector2) -> Vector2:
    return (p-position)/scale


func target(p: Vector2) -> String:
    for key: String in buttons:
        if buttons[key].has_point(p):
            return key
    if map_box.has_point(p):
        return "@map"
    if page.has_point(p) and not game.duel.visible:
        return "@page"
    return ""


func original(p: Vector2) -> Vector2:
    if map_box.has_point(p):
        return crop.position+(p-map_box.position)*crop.size/map_box.size
    return page_source.position+(p-page.position)*page_source.size/page.size


func text_line(value: String, box: Rect2, px: int, color: Color) -> void:
    var font: Font = game.hud.bold
    while px > 13 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > box.size.x-10:
        px -= 1
    draw_string(font,Vector2(box.position.x,box.get_center().y+px*0.34),value,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,px,color)


func combat_log() -> void:
    var duel: Node = game.duel
    # 与原演出共用血条像素和接触时间，未命中的结果也等到接触点才揭晓。
    draw_texture_rect_region(source,Rect2(0,0,1280,114),Rect2(0,0,1280,114))
    text_line("交 战 记 录",Rect2(0,146,1280,56),32,GOLD)
    var lines: Array[String] = []
    for i in duel.records.size():
        if duel.elapsed < duel.beats[i].start:
            break
        var e: Dictionary = duel.records[i]
        var outcome := "出招中"
        if duel.elapsed >= duel.beats[i].contact:
            outcome = ("暴击  " if e.crit else "") + "−%d" % e.damage if e.hit else "闪避"
        lines.append("第 %d 击      %s   →   %s       %s" % [i+1,duel.actors[e.source].name,duel.actors[e.target].name,outcome])
    var first := maxi(0,lines.size()-5)
    for i in range(first,lines.size()):
        text_line(lines[i],Rect2(40,228+74*(i-first),1200,68),30,BLUE if i == lines.size()-1 else IVORY)


func _choice_header() -> void:
    var tall := canvas == TALL
    var w := canvas.size.x
    text_line(game.prompt,Rect2(24,header_y,w-48,100 if tall else 58),44 if tall else 34,GOLD)
    if tall:
        var body: String = game.message
        var split := body.find("。")+1
        if body.length()>25 and split>0 and split<body.length():
            body = body.insert(split,"\n")
        draw_multiline_string(game.hud.regular,Vector2(46,header_y+162),body,
            HORIZONTAL_ALIGNMENT_CENTER,w-92,36,3,IVORY,
            TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE)
    else:
        text_line(game.message,Rect2(26,header_y+60,w-52,54),26,IVORY)
    var y := header_y+(318 if tall else 125)
    draw_line(Vector2(26,y),Vector2(w-26,y),GOLD,2)


func _draw() -> void:
    draw_rect(canvas,INK)
    if not answers.is_empty():
        _choice_header()
    if page.has_area():
        draw_texture_rect_region(source,page,page_source)
    if map_box.has_area():
        draw_texture_rect_region(source,map_box,crop)
    if info_box.has_area():
        draw_texture_rect_region(source,info_box,INFO)
    if role == "panel" and game.duel.visible:
        combat_log()
    for key: String in buttons:
        var rect: Rect2 = buttons[key]
        var primary := key in ["attack","strike"] or (key == "@details" and details)
        var focused: bool = game.hud.focused == key
        draw_rect(rect,GOLD if primary else Color("192940"))
        draw_rect(rect,BLUE if focused else GOLD,false,4 if focused else maxf(1,1.1/scale.x))
        if answers.has(key):
            var item: Dictionary = answers[key]
            var title := rect
            var note := rect
            if canvas == TALL:
                title.size.y *= 0.5
                note.size.y *= 0.5
                note.position.y += title.size.y
            else:
                title.size.x *= 0.35
                note.position.x += title.size.x
                note.size.x -= title.size.x
            text_line(item.text,title,40 if canvas == TALL else 28,GOLD)
            text_line(item.impact,note,34 if canvas == TALL else 25,IVORY if item.get("reason","")=="" else Color("ff9285"))
            continue
        var icon: Texture2D = game.hud.buttons[key].icon if game.hud.buttons.has(key) else null
        if icon:
            var side := minf(rect.size.y-10,rect.size.x*0.18)
            draw_texture_rect(icon,Rect2(rect.position.x+6,rect.get_center().y-side/2,side,side),false)
            rect = rect.grow_individual(-side-8,0,0,0)
        text_line(captions[key],rect,30 if rect.size.y > 70 else 20,INK if primary else IVORY)
