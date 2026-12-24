extends Node2D

# 每块屏以同一组逻辑坐标绘制、命中。只采样原场景，不复制战局。
const FULL := Rect2(0,0,1280,720)
const FIELD := Rect2(18,22,838,676)
const INFO := Rect2(862,16,392,470)
const GOLD := Color("f2c678")
const INK := Color("101b2b")
const BLUE := Color("7edfff")
const IVORY := Color("fff1d3")

var game: Node
var source: Texture2D
var role := "all"
var region := Rect2()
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
    region = fit(FULL.size,box)
    position = region.position
    scale = region.size / FULL.size
    visible = box.has_area()
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func button(key: String, caption: String, box: Rect2) -> void:
    buttons[key] = box
    captions[key] = caption


func compose(zoom: float, center: Vector2, inspect: bool, mirrored: bool) -> void:
    buttons.clear()
    captions.clear()
    page = Rect2()
    page_source = FULL
    map_box = Rect2()
    info_box = Rect2()
    details = inspect
    left = mirrored
    queue_redraw()
    if game.duel.visible:
        if role != "panel":
            page = FULL
        if role != "map" or show_transport:
            button("@speed","快速播放" if game.duel.speed < 1.5 else "普通播放",Rect2(48,646,234,64))
            button("@skip","跳过本次交战",Rect2(978,646,254,64))
        return
    if game.confirmation != "" or game.mode not in ["idle","selected","moved","preview","busy"]:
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

    var single := role == "all"
    var map_x := 416 if left and single else 0
    var sidebar_x := 12 if left else 876
    if role != "panel":
        map_box = fit(FIELD.size,Rect2(map_x,0,864,654) if single else FULL)
        var extent := FIELD.size / zoom
        crop = Rect2(center.clamp(FIELD.position+extent/2,FIELD.end-extent/2)-extent/2,extent)
    if role == "map":
        return
    info_box = Rect2(sidebar_x,8,392,470) if single else fit(INFO.size,Rect2(32,20,564,680))
    var keys: Array = game.hud.active.duplicate()
    if role == "panel":
        if game.mode != "busy":
            keys.append_array(["@reset","@side"])
        if game.mode in ["idle","selected","moved"]:
            keys.append("@details")
        if game.mode in ["idle","selected"]:
            keys.append("@next")
        if left:
            info_box.position.x += 652
    elif game.mode != "busy":
        if game.mode != "preview":
            button("@details","点格查看" if details else "详情",Rect2(map_x+24,658,180,54))
        button("@side","指令换侧",Rect2(map_x+640,658,196,54))
        button("@reset","地图复位",Rect2(map_x+430,658,184,54))
        if game.mode in ["idle","selected"]:
            button("@next","切换角色",Rect2(map_x+224,658,184,54))
    var extra := {"@details":"点格查看" if details else "详情","@side":"指令换侧","@next":"切换角色","@reset":"地图复位"}
    var rows := ceili(keys.size()/2.0)
    for i in keys.size():
        var key: String = keys[i]
        var label: String = extra[key] if extra.has(key) else game.hud.buttons[key].text
        var x := sidebar_x if single else (36 if left else 644)
        var w := 198 if single else 302
        var h := mini(57, floori(234.0/rows)) if single else mini(94, floori(664.0/rows))
        var y := 486 if single else 360-floori(rows*h/2.0)
        button(key,label,Rect2(x+(i%2)*w,y+floori(i/2.0)*h,w-6,h-6))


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


func _draw() -> void:
    draw_rect(FULL,INK)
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
        var primary := key == "attack" or (key == "@details" and details)
        var focused: bool = game.hud.focused == key
        draw_rect(rect,GOLD if primary else Color("192940"))
        draw_rect(rect,BLUE if focused else GOLD,false,4 if focused else 1)
        text_line(captions[key],rect,26 if rect.size.y > 70 else 20,INK if primary else IVORY)
