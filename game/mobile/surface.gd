extends Node2D

# 每块屏以同一组逻辑坐标绘制、命中。只采样原场景，不复制战局。
const FULL := Rect2(0,0,1280,720)
const Movement = preload("res://core/contracts/movement.gd")
const Portraits = preload("res://assets/portraits/atlas.gd")
const RED := Color("ff9485")
const BATTLE := ["idle","selected","moved","preview","busy"]
const GOLD := Color("f2c678")
const INK := Color("101b2b")
const BLUE := Color("7edfff")
const IVORY := Color("fff1d3")

var game: Node
var source: Texture2D
var role := "all"
var region := Rect2()
var available := Rect2()
var map_box := Rect2()
var page := Rect2()
var buttons: Dictionary = {}
var captions: Dictionary = {}
var vertical_forecast := false
var heading := ""
var note := ""


static func fit(content: Vector2, box: Rect2) -> Rect2:
    var extent := content * minf(box.size.x/content.x,box.size.y/content.y)
    return Rect2(box.get_center()-extent*0.5,extent)


func place(box: Rect2, kind: String) -> void:
    role = kind
    available = box
    visible = box.has_area()
    region = fit(FULL.size,box)
    position = region.position
    scale = region.size / FULL.size if visible else Vector2.ONE
    texture_filter = TEXTURE_FILTER_LINEAR if role == "panel" or scale.x < 1 else TEXTURE_FILTER_NEAREST


func button(key: String, caption: String, box: Rect2) -> void:
    buttons[key] = box
    captions[key] = caption


func compose() -> void:
    buttons.clear()
    captions.clear()
    page = FULL if role != "panel" else Rect2()
    map_box = Rect2()
    queue_redraw()
    var portrait: bool = role=="all" and available.size.y>=available.size.x*1.24 and game.mode=="preview" and game.hud.visible and game.hud.floating.cards.has("forecast")
    if portrait!=vertical_forecast or portrait:
        vertical_forecast = portrait
        if portrait:
            region = fit(Vector2(560,820),available)
            position = region.position
            scale = region.size/Vector2(560,820)
        else:
            place(available,role)
    if vertical_forecast:
        page = Rect2()
        button("cancel","取消",Rect2(15,712,175,82))
        button("attack","确认攻击",Rect2(202,712,343,82))
        if "weapon_prev" in game.hud.active:
            button("weapon_prev","上一把",Rect2(15,624,165,74))
            button("weapon_next","下一把",Rect2(380,624,165,74))
        if "assist" in game.hud.active:
            button("assist",game.hud.buttons.assist.text,Rect2(192,624,176,74))
        return
    if game.duel.visible:
        if role != "map":
            button("@speed","快速播放" if game.duel.speed < 1.5 else "普通播放",Rect2(48,646,234,64))
            button("@skip","跳过本次交战",Rect2(978,646,254,64))
        return
    if role != "panel":
        if game.mode in BATTLE and game.confirmation == "":
            map_box = FULL
            if game.zoom > 0 and game.mode != "busy":
                var reset := Rect2(16,648,142,56)
                for key: String in game.hud.active:
                    var control: Button = game.hud.buttons[key]
                    if control.visible and reset.intersects(control.get_global_rect()):
                        return
                button("@reset","地图复位",reset)
        return
    var v: Dictionary = game.hud.view
    heading = v.get("title","")
    note = game.message
    if not game.hud.visible:
        _camp()
        return
    var area := Rect2(40,175,1200,516)
    if game.confirmation != "":
        heading = "结束我方回合？" if game.confirmation == "end_turn" else "返回主菜单？"
        note = "放弃剩余行动，撤销尚未提交的移动。" if game.confirmation == "end_turn" else "本次未提交的操作将丢失。"
        if game.mode == "slots":
            heading = "覆盖已有存档？"
            note = v.slots.get(game.confirmation,"")
    elif game.mode in BATTLE:
        area = Rect2(648,112,600,538)
        heading += "    /    第 %d 回合    ·    %s" % [v.turn,"我方" if v.team == 0 else "敌方"]
        note = v.get("brief","")
        if v.chapter == 0:
            note = "王子抵达南门    ·    " + ("已救出平民" if v.flags.get("civilian_saved",false) else "可救平民")
        elif v.chapter == 1:
            note = "全灭山贼    ·    守住民居    ·    到访招募"
        elif note.is_empty():
            note = "全灭敌军    ·    艾德里安存活"
    elif game.mode == "menu":
        heading = "设置" if game.hud.settings else ("演武场" if game.hud.gallery else "灰 烬 王 冠")
        note = "选择指令"
    elif game.mode == "dialogue":
        heading = v.speech.speaker + "    ·    " + v.page
        note = v.speech.text
        area = Rect2(80,510,1120,148)
    elif game.mode == "choice":
        heading = v.prompt if v.prompt != "" else "军议    /    "+heading
    elif game.mode == "slots":
        heading = "保存战役" if v.saving else "读取战役"
    elif game.mode == "skills":
        heading = v.skill_unit.name + "    /    战技与被动"
    var keys: Array = game.hud.active
    var rows := maxi(1,ceili(keys.size()/2.0))
    var h := minf(118,floorf(area.size.y/rows))
    var w := area.size.x/2
    for i in keys.size():
        var key: String = keys[i]
        var label: String = game.hud.buttons[key].text
        if game.mode == "choice" and game.confirmation == "" and i < v.choices.size():
            label += "    "+v.choices[i].impact
        var y := area.get_center().y-rows*h/2+floori(i/2.0)*h
        var width := area.size.x if i == keys.size()-1 and i%2 == 0 else w
        button(key,label,Rect2(area.position.x+(i%2)*w,y,width-10,h-9))


func _camp() -> void:
    var hub: Node = game.hub
    heading = {"careers":"职业","personal":"个人资料","bonds":"支援","ending":"后日谈"}.get(game.mode,"行军营地")
    note = "在主画面查看详情"
    if game.mode=="reward":
        heading = "成长记录"
        button("@accept","跳过",Rect2(390,480,500,84))
        return
    if game.mode=="status":
        heading = "战场档案"
        note = "横向翻页，上下滚动长文"
        for i in 7:
            button(["@prev","@next","@left","@right","@up","@down","@back"][i],
                ["上一人","下一人","上一页","下一页","向上滚动","向下滚动","返回"][i],
                Rect2(56+(i%2)*592,180+floori(i/2.0)*112,576,92))
        return
    if game.mode == "camp" and not hub.collection.visible:
        heading = hub.NAMES.get(hub.page,"行军营地")
        if not hub.rows.is_empty():
            note = hub.note if hub.note != "" else hub.rows[hub.selected].hint
        for i in range(hub.first_row,mini(hub.rows.size(),hub.first_row+hub.VISIBLE_ROWS)):
            var n: int = i-hub.first_row
            if hub.rows[i].label == "返回" and hub.rows[i].key == "back":
                continue
            button("@row"+str(i),hub.rows[i].label,Rect2(40+(n%2)*610,168+floori(n/2.0)*86,590,76))
    for i in 4:
        button(["@back","@up","@down","@accept"][i],["返回","上一项","下一项","确认"][i],Rect2(40+i*305,614,285,78))


func local_point(p: Vector2) -> Vector2:
    return (p-position)/scale


func target(p: Vector2) -> String:
    for key: String in buttons:
        if buttons[key].has_point(p):
            return key
    if page.has_point(p) and game.hud.visible:
        for key: String in game.hud.active:
            var b: Button = game.hud.buttons[key]
            if b.visible and b.modulate.a>0 and b.get_global_rect().has_point(p):
                return "@page"
    if map_box.has_point(p):
        return "@map"
    if page.has_point(p) and not game.duel.visible:
        return "@page"
    return ""


func text_line(value: String, box: Rect2, px: int, color: Color) -> void:
    var font: Font = game.hud.bold
    while px > 13 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > box.size.x-10:
        px -= 1
    draw_string(font,Vector2(box.position.x,box.get_center().y+px*0.34),value,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,px,color)


func combat_log() -> void:
    var duel: Node = game.duel
    text_line("交 战 记 录",Rect2(0,146,1280,56),32,GOLD)
    var resolved := 0
    var lines: Array[String] = []
    for i in duel.records.size():
        if duel.elapsed < duel.beats[i].start:
            break
        var e: Dictionary = duel.records[i]
        var outcome := "出招中"
        if duel.elapsed >= duel.beats[i].contact:
            resolved = i+1
            outcome = ("暴击  " if e.crit else "") + "−%d" % e.damage if e.hit else "闪避"
        lines.append("第 %d 击      %s   →   %s       %s" % [i+1,duel.actors[e.source].name,duel.actors[e.target].name,outcome])
    for side: int in duel.units.size():
        var unit: Dictionary = duel.units[side]
        var hp := maxi(0,duel.hp_before(resolved,unit))
        var x := 56 + side*668
        var color := BLUE if side == 0 else RED
        text_line("%s    ·    %s      %d / %d" % [unit.name,unit.weapon,hp,unit.max_hp],Rect2(x,24,500,56),26,color)
        draw_rect(Rect2(x,90,500,12),Color("34475d"))
        draw_rect(Rect2(x,90,500.0*hp/unit.max_hp,12),color)
    var first := maxi(0,lines.size()-5)
    for i in range(first,lines.size()):
        text_line(lines[i],Rect2(40,228+74*(i-first),1200,68),30,BLUE if i == lines.size()-1 else IVORY)


func _battle(v: Dictionary) -> void:
    draw_rect(Rect2(32,114,576,568),Color("172a40"))
    text_line(note,Rect2(44,125,552,56),25,GOLD)
    var u: Dictionary = v.selected if not v.selected.is_empty() else v.hover
    if game.mode == "preview":
        for i in 2:
            var actor: Dictionary = u if i == 0 else v.target
            var forecast: Dictionary = v.preview.attacker if i == 0 else v.preview.defender
            var x := 42+i*278
            var damage := str(forecast.damage)
            if forecast.count == 2:
                damage += " + %d" % forecast.follow_damage
            var values := [actor.name,actor.weapon,"生命  %d → %d" % [actor.hp,forecast.remaining_hp]]
            if forecast.count == 0:
                values.append("无法反击")
            else:
                values.append_array(["伤害  "+damage,"命中  %d%%" % forecast.hit,"暴击  %d%%" % forecast.crit])
            for j in values.size():
                text_line(values[j],Rect2(x,198+j*51,274,48),26,(BLUE if i == 0 else RED) if j == 0 else IVORY)
    elif not u.is_empty():
        var icon := Portraits.portrait(u.id,"neutral") if u.team == 0 else null
        if icon:
            draw_texture_rect(icon,Rect2(70,218,144,168),false)
        var area := Rect2(225 if icon else 60,210,358 if icon else 520,54)
        for line: String in [u.name+"    "+u.role,"生命  %d / %d" % [u.hp,u.max_hp],u.weapon]:
            text_line(line,area,30,BLUE if u.team == 0 else RED)
            area.position.y += 62
        text_line("力 %d    技 %d    速 %d    防 %d    移 %d" % [u.str,u.skl,u.spd,u.def,u.mov],Rect2(48,420,544,60),24,IVORY)
    else:
        for team in 2:
            var count := 0
            for unit: Dictionary in v.units:
                count += int(unit.team == team and unit.hp > 0)
            text_line(("我方" if team == 0 else "敌军")+"    %d 人" % count,Rect2(50,230+team*85,540,68),34,BLUE if team == 0 else RED)
    var cell: Vector2i = v.hover_cell if v.hover_cell.x >= 0 else u.get("pos",Vector2i(-1,-1))
    var terrain := "长按地图查看地形"
    if cell.y >= 0 and cell.y < v.rows.size() and cell.x >= 0 and cell.x < v.rows[cell.y].length():
        var tile: String = v.rows[cell.y][cell.x]
        var cost := Movement.cost(u,tile)
        terrain = {".":"草地","=":"道路","b":"桥梁","r":"河流","#":"石墙","f":"树林"}.get(tile,tile)
        terrain += "    移动消耗 %d" % cost if cost > 0 else "    不可通行"
        if tile == "f" and not u.get("flying",false):
            terrain += "    防御 +1    回避 +20"
    text_line(terrain,Rect2(44,514,552,58),23,GOLD)
    var hint: String = game.message
    if v.get("picking",false):
        hint = "先选途经点，再选落点"
    elif v.get("risk",{}).get("count",0)>0:
        hint = v.risk.text
    if game.mode == "preview":
        hint = v.preview.get("note","")
        if hint.is_empty():
            hint = "生命按全部命中、无暴击估算"
    text_line(hint,Rect2(44,587,552,70),22,IVORY)


func draw_forecast() -> void:
    draw_rect(Rect2(0,0,560,820),INK)
    var card: Rect2 = game.hud.floating.cards.forecast
    var v: Dictionary = game.hud.view
    # 从场景纹理采样同一张预测卡，保留武器差量和协防顺序。
    draw_texture_rect_region(source,Rect2(15,284,530,316),Rect2(card.position,Vector2(530,316)))
    var center := Vector2.ZERO
    for actor: Dictionary in [v.selected,v.target]:
        center += v.board_pos+(Vector2(actor.pos)+Vector2(0.5,0.5))*v.tile_size*0.5
    var origin := center-Vector2(265,122)
    origin.x = clampf(origin.x,0,750)
    origin.y = clampf(origin.y,0,476)
    if card.position.x<30:
        origin.x = maxf(origin.x,card.end.x+3)
    elif card.position.x>720:
        origin.x = minf(origin.x,card.position.x-533)
    elif card.position.y>100:
        origin.y = 0
    else:
        origin.y = 476
    draw_texture_rect_region(source,Rect2(15,20,530,244),Rect2(origin.round(),Vector2(530,244)))
    draw_rect(Rect2(15,20,530,244),GOLD,false,2)


func _draw() -> void:
    if not visible:
        return
    if vertical_forecast:
        draw_forecast()
    elif role != "panel":
        draw_texture_rect(source,FULL,false)
    elif game.duel.visible:
        draw_rect(FULL,INK)
        combat_log()
    else:
        draw_rect(FULL,INK)
        text_line(heading,Rect2(40,12,1200,76),35,GOLD)
        draw_line(Vector2(40,92),Vector2(1240,92),GOLD,2)
        if game.mode in BATTLE and game.confirmation == "":
            _battle(game.hud.view)
            if game.hud.controls!="touch" and game.mode!="busy":
                var prompts := [["accept","确定"]]
                if game.mode!="idle" or game.hud.floating.tray:
                    prompts.append(["back","取消"])
                if "weapon_next" in game.hud.active:
                    prompts.append_array([["prev","上一把"],["next","下一把"]])
                elif game.mode!="preview":
                    prompts.append(["panel","指令"])
                preload("res://ui/prompts.gd").strip(self,game.hud.bold,game.hud.bindings,game.hud.controls!="keys",prompts,Vector2(944,676),30,588)
        elif game.mode == "dialogue":
            draw_multiline_string(game.hud.regular,Vector2(104,202),note,HORIZONTAL_ALIGNMENT_LEFT,1072,36,6,IVORY,TextServer.BREAK_GRAPHEME_BOUND)
        else:
            text_line(note,Rect2(40,98,1200,62),26,IVORY)
    for key: String in buttons:
        var rect: Rect2 = buttons[key]
        var primary := key in ["attack","strike"]
        var focused: bool = game.hud.focused == key or key == "@row"+str(game.hub.selected)
        draw_rect(rect,GOLD if primary else Color("192940"))
        draw_rect(rect,BLUE if focused else GOLD,false,4 if focused else maxf(1,1.1/scale.x))
        var icon: Texture2D = game.hud.buttons[key].icon if game.hud.buttons.has(key) else null
        if icon:
            var side := minf(rect.size.y-10,rect.size.x*0.18)
            draw_texture_rect(icon,Rect2(rect.position.x+6,rect.get_center().y-side/2,side,side),false)
            rect = rect.grow_individual(-side-8,0,0,0)
        text_line(captions[key],rect,30 if rect.size.y > 70 else 20,INK if primary else IVORY)
