extends Control

const Handbook = preload("res://guide/handbook.gd")
const Orders = preload("res://campaign/orders.gd")
const Movement = preload("res://core/contracts/movement.gd")

signal action(key: String)

const Portraits = preload("res://assets/portraits/atlas.gd")
const Cast = preload("res://progression/cast_data.gd")
const Dusk = preload("res://ui/dusk.gd")
const GOLD := Color("#f2c678")
const IVORY := Color("#fff1d3")
const MUTED := Color("#b7c7da")
const BLUE := Color("#7edfff")
const RED := Color("#ff9485")
const NIGHT := Color("#101b2b")
const EDGE := Color("#856343")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT
const HINT := {
    "idle": "点击蓝方单位，查看移动与攻击范围",
    "selected": "点蓝格移动，或点射程内敌军预览攻击",
    "moved": "点敌军预览攻击，或待机结束行动",
    "preview": "确认攻击后无法撤销",
    "busy": "行动中，请稍候",
}
const TERRAIN := {
    ".": "草地    移动消耗 1", "=": "道路    移动消耗 1", "b": "桥梁    移动消耗 1",
    "r": "河流    不可通行", "#": "石墙    不可通行",
    "f": "树林    步 / 骑 2 / 3    防御 +1    回避 +20",
}

var regular := SystemFont.new()
var bold := SystemFont.new()
var vista: Texture2D
var view: Dictionary
var buttons: Dictionary = {}
var active: Array[String] = []
var bindings := preload("res://remap/bindings.gd").new()
var layout_name := ""
var audio_page := false
var settings := false
var gallery := false
var mode := ""
var focused := ""
var controls := ""
var quick := Rect2()

func focus_action(key: String) -> void:
    focused = key
    queue_redraw()

func face(speaker: String, line: String) -> Texture2D:
    var mood := "neutral"
    if "！" in line:
        mood = "angry" if "杀" in line else "tense"
    elif "死" in line or "哭" in line or "遗" in line:
        mood = "grief"
    elif "誓" in line or "必须" in line or "守住" in line:
        mood = "resolve"
    elif "谢谢" in line or "太好" in line or "平安" in line:
        mood = "smile"
    for id: int in Cast.MEMBERS:
        if speaker == Cast.MEMBERS[id].name:
            return Portraits.portrait(id,mood)
    return null


func _init() -> void:
    texture_filter = TEXTURE_FILTER_NEAREST
    size = Vector2(1280,720)
    mouse_filter = MOUSE_FILTER_IGNORE
    regular.font_names = PackedStringArray(["Microsoft YaHei","微软雅黑"])
    bold.font_names = regular.font_names
    bold.font_weight = 700

func style(bg: Color, edge: Color, pressed: bool = false) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = bg
    s.border_color = edge
    s.set_border_width_all(1)
    s.border_width_bottom = 1 if pressed else 3
    s.content_margin_top = 4 if pressed else 0
    s.set_corner_radius_all(3)
    return s

func button(key: String, caption: String, x: int, y: int, w: int, h: int, primary: bool = false) -> void:
    var b: Button = buttons.get(key)
    if b == null:
        b = Button.new()
        b.name = key
        b.icon = preload("res://ui/order_icons.gd").make(key)
        b.add_theme_constant_override("h_separation",6)
        b.focus_mode = FOCUS_NONE
        b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
        b.pressed.connect(choose.bind(key))
        b.add_theme_font_override("font",bold if primary else regular)
        b.add_theme_color_override("font_color", NIGHT if primary else IVORY)
        b.add_theme_color_override("font_hover_color", NIGHT if primary else Color.WHITE)
        b.add_theme_color_override("font_pressed_color", NIGHT if primary else GOLD)
        b.add_theme_stylebox_override("normal",style(GOLD if primary else Color("192940"),Color("bf9253") if primary else EDGE))
        b.add_theme_stylebox_override("hover",style(IVORY if primary else Color("304969"),GOLD))
        b.add_theme_stylebox_override("pressed",style(Color("d49c56") if primary else Color("0c1527"),EDGE,true))
        if b.icon:
            for state in ["normal","hover","pressed"]:
                b.get_theme_stylebox(state).content_margin_left = 9
        add_child(b)
        buttons[key] = b
    active.append(key)
    var font_size := 21 if h>=52 else 17
    while font_size>12 and bold.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>w-12-(36 if b.icon else 0):
        font_size -= 1
    b.add_theme_font_size_override("font_size",font_size)
    b.text = caption
    b.position = Vector2(x,y)
    b.size = Vector2(w,h)
    b.show()

func choose(key: String) -> void:
    if key=="audio" or (key=="back" and audio_page):
        audio_page = not audio_page
        refresh(view)
    elif key in ["settings","gallery","back"]:
        settings = key == "settings"
        gallery = key == "gallery"
        refresh(view)
    else:
        action.emit(key)

func refresh(data: Dictionary) -> void:
    view = data
    mode = view.mode
    var confirming: bool = view.get("confirmation","") != ""
    var modal := mode in ["menu","victory","defeat","slots","dialogue","choice","skills"] or confirming
    var story: bool = view.get("chapter",-1) >= 0
    mouse_filter = MOUSE_FILTER_STOP if modal else MOUSE_FILTER_IGNORE
    if mode != "menu":
        settings = false
        audio_page = false
        gallery = false
    var speed := "动画   快速" if view.fast else "动画   普通"
    var threat := "威胁范围   开" if view.threat else "威胁范围   关"
    # Preserve pressed buttons when the board updates its hover cell.
    active.clear()
    quick = Rect2()
    if mode == "menu":
        if not vista:
            vista = Dusk.new().render()
        if gallery:
            var kinds := ["sword","lance","axe","bow","fist"]
            var names := ["剑    斜斩","枪    突刺","斧    重劈","弓    贯射","拳套    震击"]
            for i in 5:
                button("demo_" + kinds[i],names[i],152,308+i*46,300,40)
            button("back","返　回",152,538,300,42,true)
        elif audio_page:
            var labels := {"master":"总音量","music":"音乐","ambient":"环境","effects":"音效"}
            var i := 0
            for key: String in labels:
                button("volume_"+key,"%s    %d%%    ›" % [labels[key],view.get("levels",{}).get(key,0)],152,310+i*53,300,44)
                i += 1
            button("back","返回设置",152,528,300,46,true)
        elif settings:
            button("cinematic","战斗演出   " + ("特写" if view.get("cinematic",true) else "地图"),152,304,300,36)
            button("speed",speed,152,344,300,36)
            button("threat",threat,152,384,300,36)
            button("reduced","减弱晃动与闪光   " + ("开" if view.get("reduced",false) else "关"),152,424,300,36)
            button("audio","声音设置",152,464,300,36)
            button("remap","键盘与手柄",152,504,300,36)
            button("bars","血条　"+("常显" if view.get("show_bars",false) else "按需"),152,544,146,36)
            button("teach","教学　"+("开" if view.get("teaching",true) else "关"),306,544,146,36)
            if layout_name!="":
                button("layout","屏幕　"+layout_name,152,584,146,36)
                button("back","返　回",306,584,146,36,true)
            else:
                button("back","返　回",152,584,300,36,true)
        else:
            button("campaign","开启战役",152,307,300,49,true)
            button("load","读取存档",152,364,300,40)
            button("start","白榆河试炼",152,410,300,40)
            button("settings","设　置",152,456,300,40)
            button("gallery","演 武 场",152,502,300,40)
            button("quit","退　出",152,548,300,40)
    elif confirming:
        button("dismiss","取消" if mode == "slots" else "继续作战",449,403,182,52)
        button("confirm","确认",649,403,182,52,true)
    elif mode == "choice":
        var count: int = view.choices.size()
        for i in count:
            var item: Dictionary = view.choices[i]
            button("answer_"+item.id,item.text,265,choice_top(count)+133+i*choice_step(count),260,48)
    elif mode == "skills":
        for i in 8:
            var index: int = 8*view.skill_page+i
            if index >= view.options.size():
                break
            var opt: Dictionary = view.options[index]
            button("equip_"+opt.id,("◆  " if opt.equipped else "◇  ")+opt.name,154,150+i*51,218,43)
        button("earlier","上一页",154,605,166,46)
        button("later","下一页",334,605,166,46)
        button("presets","战技预设",514,605,166,46)
        button("study","选修法术",694,605,166,46)
        button("close_skills","返回整备",905,605,210,46,true)
    elif mode == "slots":
        var i := 0
        var half := 6 if view.saving else 8
        for slot: String in view.slots:
            button(slot,view.slots[slot],246+int(i >= half)*404,150+(i%half)*55,384,44)
            i += 1
        if view.get("archive",false) and not view.saving:
            button("archive","周目记录",325,611,280,47)
            button("close_slots","返回",675,611,280,47)
        else:
            button("close_slots","返回",515,611,250,47)
    elif mode == "dialogue":
        button("advance","继续   ›",954,590,190,52,true)
        button("skip_lines","跳过本段",758,590,172,52)
    elif modal:
        if mode == "victory" and story:
            button("progress","前往第一章" if view.chapter==0 else ("查看后日谈" if view.chapter==19 else ("返回据点" if view.chapter>=100 else "进入整备")),449,436,182,52,true)
            if view.chapter > 0:
                button("retry","重新挑战",519,505,242,44)
        else:
            button("retry","重新挑战",449,436,182,52,true)
        button("menu","回主菜单",649,436,182,52)
        if mode == "defeat" and view.get("chapter",-1)>=100:
            button("withdraw","撤回据点",649,505,182,44)
            if view.can_undo:
                button("undo","回溯上次行动",449,505,182,44)
        elif mode == "defeat" and story and view.can_undo:
            button("undo","回溯上次行动",519,505,242,44)
    elif story and view.has("skills") and mode in ["selected","moved","preview"]:
        battle_buttons()
    elif mode != "busy":
        if mode in ["selected","moved","preview"]:
            button("cancel","取消",882,494,170,46)
            if mode == "preview":
                button("attack","确认攻击",1064,494,170,46,true)
            else:
                var site: String = view.get("markers",{}).get(view.selected.get("pos",Vector2i(-1,-1)),"")
                if site == "南门" and view.selected.id != 1:
                    site = ""
                button("wait","待机" if site.is_empty() or site == "民居" else "行动 · "+site,1064,494,170,46,true)
        if mode == "idle" and story:
            button("save","保存进度",882,494,170,46)
            button("undo","回溯  %d" % view.remaining,1064,494,170,46)
        if view.get("chapter",-1) >= 2 and mode in ["selected","moved"]:
            button("art","切换 · " + view.art_name,882,550,170,44)
            button("end_turn","结束回合",1064,550,170,44)
        elif mode == "preview" and view.get("chapter",-1) >= 2 and view.art_name == "普通攻击":
            button("assist","允许协攻    " + ("开" if view.assist else "关"),882,550,352,44)
        elif mode != "preview":
            button("end_turn","结束回合",882,550,352,44)
        button("speed",speed,882,604,170,40)
        button("threat",threat,1064,604,170,40)
        if view.get("chapter",-1)>=2 and mode in ["selected","moved"]:
            button("bag","行囊 / 治疗",882,652,170,38)
            button("menu","回主菜单",1064,652,170,38)
        else:
            button("menu","回主菜单",882,652,352,38)
    if story and mode=="idle" and view.has("skills") and not confirming:
        button("handbook","战场手册",882,652,170,38)
        buttons.menu.position.x = 1064
        buttons.menu.size.x = 170
    for key: String in buttons:
        if key not in active:
            buttons[key].hide()
    queue_redraw()

func battle_buttons() -> void:
    var u: Dictionary = view.selected
    if mode=="preview":
        button("cancel","取消",882,494,170,46)
        button("attack","确认攻击",1064,494,170,46,true)
        if view.art_name=="普通攻击":
            button("weapon_prev","‹   上一把",882,546,170,40)
            button("weapon_next","下一把   ›",1064,546,170,40)
            if view.chapter>=2:
                button("assist","允许协攻    " + ("开" if view.assist else "关"),882,592,352,40)
        button("speed","动画  "+("快速" if view.fast else "普通"),882,644,170,44)
        button("menu","回主菜单",1064,644,170,44)
        return
    var site: String = view.markers.get(u.pos,"")
    if (site=="南门" and u.id!=1) or site=="民居":
        site = ""
    var action_name := "待机" if site=="" else "行动 · "+site
    var title: String = "战技 · 第二章" if view.chapter<2 else ("战技 · 切换" if view.art_name=="普通攻击" else view.art_name)
    # 移动后把同一组指令移到人物侧面，避让活着的单位、地标和攻击格。
    if mode=="moved" and not view.mobile:
        quick = find_room(u.pos)
    var names := ["strike","art","weapons","bag","inspect","wait"]
    var captions := ["攻击" if view.art_name=="普通攻击" else "普通攻击",title,"武器","行囊 / 治疗","角色详情",action_name]
    for i in 6:
        if quick.has_area():
            button(names[i],captions[i],int(quick.position.x)+7,int(quick.position.y)+7+i*40,142,37,i==0)
        else:
            button(names[i],captions[i],882+(i%2)*182,490+floori(i/2.0)*41,170,36,i==0)
    if quick.has_area():
        button("handbook","战场手册",882,524,170,44)
        button("speed","动画  "+("快速" if view.fast else "普通"),1064,524,170,44)
    button("cancel","撤销移动" if mode=="moved" else "取消",882,613,170,36)
    button("threat","威胁范围  "+("开" if view.threat else "关"),1064,613,170,36)
    button("end_turn","结束回合",882,654,170,36)
    button("menu","回主菜单",1064,654,170,36)


func find_room(cell: Vector2i) -> Rect2:
    var t: float = view.tile_size
    var center: Vector2 = view.board_pos + (Vector2(cell)+Vector2(0.5,0.5))*t
    var blocked := []
    for unit: Dictionary in view.units:
        if unit.hp>0:
            blocked.append(unit.pos)
    blocked.append_array(view.markers.keys())
    blocked.append_array(view.attacks)
    for shift in [0,1,-1,2,-2,3,-3,4,-4]:
        for side in [1.0,-1.0,1.32,-1.32]:
            var origin := Vector2(center.x+side*(1.85*t+78),clampf(center.y+shift*t,167,553))
            var rect := Rect2(origin.round()-Vector2(78,126),Vector2(156,252))
            if rect.position.x<34 or rect.end.x>840:
                continue
            var open := true
            for point: Vector2i in blocked:
                var pos: Vector2 = view.board_pos+(Vector2(point)+Vector2(0.5,0.5))*t
                if rect.grow(t*0.7).has_point(pos):
                    open = false
                    break
            if open:
                return rect
    return Rect2()


func label(t: String, x: int, y: int, w: int, px: int, color: Color = IVORY, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, heavy: bool = false) -> void:
    var f: Font = bold if heavy else regular
    while px>12 and f.get_string_size(t,align,-1,px).x>w:
        px -= 1
    draw_string(f,Vector2(x,y),t,align,w,px,color)

func box(x: int, y: int, w: int, h: int, c: Color) -> void:
    draw_rect(Rect2(x,y,w,h),c)

func frame(r: Rect2, c: Color) -> void:
    draw_rect(r,c,false,2)
    draw_rect(r.grow(4),EDGE,false,1)
    for x in [r.position.x,r.end.x]:
        for y in [r.position.y,r.end.y]:
            draw_set_transform(Vector2(x,y),PI/4)
            box(-6,-6,12,12,NIGHT)
            box(-4,-4,8,8,GOLD)
            box(-2,-2,4,4,EDGE)
    draw_set_transform(Vector2.ZERO)

func crown(cx: int, y: int) -> void:
    for side in [-1,1]:
        for i in 7:
            var p := Vector2(cx+side*(48+i*8),y+44-i*i*0.6)
            draw_set_transform(p,side*(-0.35-i*0.1))
            box(-4,-2,14,3,GOLD)
            box(-2,-8,4,5,EDGE)
    draw_set_transform(Vector2.ZERO)
    for x in range(-10,11):
        var top := 3+mini(absi(x)*2,(10-absi(x))+2)
        var h := 13-top
        box(cx+x*4-2,y+top*4,4,h*4,EDGE)
        box(cx+x*4-2,y+top*4,4,(h-1)*4,GOLD)
        box(cx+x*4-2,y+top*4,4,4,IVORY)
    box(cx-38,y+55,76,5,GOLD)
    for x in [-40,0,40]:
        draw_set_transform(Vector2(cx+x,y+(4 if x==0 else 12)),PI/4)
        box(-4,-4,8,8,IVORY)
    draw_set_transform(Vector2(cx,y+36),PI/4)
    box(-8,-8,16,16,NIGHT)
    box(-5,-5,10,10,Color("e5483a"))
    box(-5,-5,4,4,IVORY)
    draw_set_transform(Vector2.ZERO)

func menu() -> void:
    draw_texture_rect(vista,Rect2(0,0,1280,720),false)
    frame(Rect2(20,20,1240,680),Color("ad8354"))
    crown(302,79)
    for i in 4:
        var ch := "灰烬王冠"[i]
        label(ch,122+i*90,246,90,78,Color("080d20"),CENTER,true)
        label(ch,122+i*90,241,90,78,EDGE,CENTER,true)
        label(ch,122+i*90,238,90,78,IVORY,CENTER,true)
    box(122,279,50,1,GOLD)
    box(432,279,50,1,GOLD)
    var heading := "游 戏 设 置" if settings else "C R O W N   O F   A S H E S"
    label("演 武 场" if gallery else heading,172,286,260,17,GOLD,CENTER,true)
    if not settings or audio_page:
        label("点按增大音量，满格后静音" if audio_page else ("普通命中  →  暴击" if gallery else "王 冠 坠 落 之 夜"),152,620,300,19,IVORY,CENTER,true)
    label("固定演示  ·  不影响实战" if gallery else "序章 至 终章    ·    战役试玩",152,651,300,16,MUTED,CENTER)

func result() -> void:
    var won := mode == "victory"
    var color := GOLD if won else RED
    box(0,0,1280,720,Color("05091acc"))
    box(368,138,544,436,NIGHT)
    frame(Rect2(368,138,544,436),color)
    crown(640,180)
    label("战 斗 胜 利" if won else "战 斗 失 败",370,315,540,42,color,CENTER,true)
    label("%s    /    第 %d 回合" % [view.get("title","白榆河渡口"),view.turn],370,360,540,18,MUTED,CENTER)
    var note := "敌军已全灭，艾德里安生还" if won else "艾德里安倒下了"
    if view.get("chapter",-1) >= 0:
        note = view.message
        if won and view.chapter == 0:
            note = "南门撤离成功   ·   " + ("平民已获救" if view.flags.get("civilian_saved",false) else "未救出平民")
        elif won and view.chapter == 1:
            note = "民居安全   ·   招募 %d / 2" % (int(view.flags.get("bruno_recruited",false))+int(view.flags.get("lia_recruited",false)))
    label(note,384,400,512,20,IVORY,CENTER)

func unit_info() -> void:
    var u: Dictionary = view.selected if not view.selected.is_empty() else view.hover
    if u.is_empty():
        label("部 队 状 况",882,189,352,18,GOLD)
        for team in 2:
            var alive := 0
            var ready := 0
            for member: Dictionary in view.units:
                if member.team == team and member.hp>0:
                    alive += 1
                    ready += int(not member.acted)
            var y := 230+team*46
            var color := BLUE if team==0 else RED
            label("我方" if team==0 else "敌军",882,y,80,20,color)
            label("%d 人" % alive,970,y,80,20)
            if team==0:
                label("%d 人可行动" % ready,1080,y,154,17,MUTED,RIGHT)
        label("悬停查看角色与地形",882,325,352,16,MUTED)
    else:
        var color := BLUE if u.team==0 else RED
        var mood := "grief" if u.hp*4<=u.max_hp else ("resolve" if mode in ["selected","moved"] else "neutral")
        var icon := Portraits.portrait(u.get("id",0),mood) if u.team==0 else null
        var dx := 104 if icon else 0
        if icon:
            box(882,155,96,112,Color("233953"))
            draw_texture_rect(icon,Rect2(882,155,96,112),false)
            draw_rect(Rect2(882,155,96,112),EDGE,false,1)
        label(u.name,882+dx,180,245 if icon else 352,23,color,HORIZONTAL_ALIGNMENT_LEFT,true)
        label(u.role+"    Lv.%d"%u.get("level",1),882+dx,205,175,16,IVORY)
        label("已行动" if u.acted else ("我方" if u.team==0 else "敌军"),1170,205,64,15,color,RIGHT)
        for i in 2:
            if i==1 and u.team!=0:
                continue
            var n: int = u.hp if i==0 else u.get("xp",0)
            var cap: int = u.max_hp if i==0 else 100
            var y := 220+i*26
            label("生命" if i==0 else "经验",882+dx,y+11,40,14,MUTED)
            box(923+dx,y,225-dx,8,Color("34475d"))
            box(923+dx,y,int((225-dx)*n/maxf(1,cap)),8,(RED if n*4<=cap else color) if i==0 else GOLD)
            label("%d / %d"%[n,cap],1150,y+11,84,15,IVORY,RIGHT)
        box(882,275,352,1,EDGE)
        label(u.weapon,882,301,139,19,GOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
        label("威力 %d    射程 %d–%d"%[u.mt,u.get("min_range",1),u.max_range],1010,301,154,15,IVORY,RIGHT)
        if u.has("durability"):
            label("%d/%d"%[u.durability,u.max_durability],1169,301,65,15,GOLD,RIGHT)
        label("力 %d    技 %d    速 %d    防 %d    幸 %d    移 %d"%[u.str,u.skl,u.spd,u.def,u.luck,u.mov],882,328,352,16,IVORY)
        if not view.selected.is_empty():
            label(view.get("skills",""),882,352,352,14,MUTED)
    var cell: Vector2i = view.hover_cell
    if cell.x<0 and not u.is_empty():
        cell = u.pos
    if cell.y>=0 and cell.y<view.rows.size() and cell.x>=0 and cell.x<view.rows[cell.y].length():
        var tile: String = view.rows[cell.y][cell.x]
        var info: String = TERRAIN[tile]
        if not view.selected.is_empty() and tile in ["r","f"]:
            var cost := Movement.cost(view.selected,tile)
            if cost > 0:
                info = ("河流" if tile=="r" else "树林") + "　移动消耗 %d" % cost
                if tile=="f" and not view.selected.get("flying",false):
                    info += "　防御 +1　回避 +20"
        label(info,882,372,352,16,GOLD)
    else:
        label("地形    —",882,372,352,16,MUTED)

func forecast() -> void:
    for i in 2:
        var u: Dictionary = view.selected if i==0 else view.target
        var p: Dictionary = view.preview.attacker if i==0 else view.preview.defender
        var x := 878+i*220
        var color := BLUE if u.team==0 else RED
        label(u.name,x,184,140,21,color,CENTER,true)
        label(u.weapon,x,211,140,16,MUTED,CENTER)
        var capacity := maxi(1,u.get("max_hp",u.hp))
        box(x+6,219,128,5,Color("#34475c"))
        box(x+6,219,roundi(128.0*u.hp/capacity),5,GOLD)
        box(x+6,219,roundi(128.0*maxi(0,p.remaining_hp)/capacity),5,color)
        var values := ["%d → %d" % [u.hp,p.remaining_hp],str(p.damage),"%d%%" % p.hit,"%d%%" % p.crit]
        if p.count==2:
            values[1] += " + %d" % p.follow_damage
        for j in 4:
            label("—" if j>0 and p.count==0 else values[j],x,250+j*31,140,18,RED if j==0 and p.remaining_hp<=0 else IVORY,CENTER)
        label(["无法反击","先攻" if i==0 else "反击","可追击"][p.count],x,375,140,16,color,CENTER)
    label("预测",1020,192,76,17,GOLD,CENTER,true)
    for j in 4:
        label(["生命","伤害","命中","暴击"][j],1020,250+j*31,76,16,MUTED,CENTER)

func landmarks() -> void:
    var dims := Vector2(view.rows[0].length(), view.rows.size())
    var pixels := minf(810.0/dims.x,648.0/dims.y)
    pixels = view.get("tile_size",pixels)
    var origin: Vector2 = view.get("board_pos",Vector2(437,360)-dims*pixels*0.5)
    for cell: Vector2i in view.markers:
        var center := origin + (Vector2(cell) + Vector2.ONE*0.5) * pixels
        if not Rect2(30,34,814,652).grow(-pixels*0.5).has_point(center):
            continue
        var shade := RED if view.markers[cell] == "民居" else GOLD
        draw_rect(Rect2(center-Vector2.ONE*(pixels/2-2),Vector2.ONE*(pixels-4)),shade,false,3)
        var y := roundi(center.y - pixels/2)
        var x := roundi(center.x)
        box(x-32,y-22,64,22,Color("101629e0"))
        label(view.markers[cell],x-32,y-5,64,15,shade,CENTER,true)

func chapter_card() -> void:
    var palace: bool = view.chapter == 0
    box(877,44,350,352,NIGHT)
    frame(Rect2(877,44,350,352),EDGE)
    crown(1052,76)
    if view.chapter >= 2:
        label(view.location,900,182,304,18,GOLD,CENTER,true)
        label(view.title,900,231,304,29,IVORY,CENTER,true)
        box(932,253,240,1,EDGE)
        label(view.brief if view.opening else "作战结束",896,301,312,21,BLUE,CENTER,true)
        label("在地标处结束行动触发事件" if view.opening else "第 %d 回合" % view.turn,896,344,312,17,MUTED,CENTER)
        return
    label("序 章" if palace else "第 一 章",900,182,304,18,GOLD,CENTER,true)
    label("王冠坠落之夜" if palace else "无旗之军",900,231,304,32,IVORY,CENTER,true)
    box(932,253,240,1,EDGE)
    if view.opening:
        label("护送王子至南门" if palace else "守住民居，全灭山贼",896,301,312,21,BLUE,CENTER,true)
        label("可选   ·   营救西侧平民" if palace else "招募   ·   到访铁匠铺与猎屋",896,344,312,17,MUTED,CENTER)
    else:
        label("全队撤离" if palace else "民居安全",896,301,312,21,BLUE,CENTER,true)
        label("第 %d 回合   ·   作战结束" % view.turn,896,344,312,17,MUTED,CENTER)

func _draw() -> void:
    draw_page()
    if focused in active:
        var b: Button = buttons[focused]
        draw_rect(b.get_rect().grow(4),BLUE,false,3)

func choice_step(n: int) -> int:
    return mini(76,floori(502.0/maxi(n,1)))


func choice_top(n: int) -> int:
    return floori((553-n*choice_step(n))/2.0)


func draw_page() -> void:
    if mode.is_empty():
        return
    if mode=="menu":
        menu()
        label("选择    %s / %s 确认    %s / %s 返回" % [bindings.hint("accept",false),bindings.hint("accept",true),bindings.hint("back",false),bindings.hint("back",true)],654,661,560,17,IVORY,RIGHT)
        return
    if mode != "slots":
        frame(Rect2(23,27,828,666),GOLD)
    if view.get("confirmation","") != "":
        var ending: bool = view.confirmation == "end_turn"
        box(0,0,1280,720,Color("05091acc"))
        box(368,232,544,256,NIGHT)
        frame(Rect2(368,232,544,256),GOLD)
        var question := "结束我方回合？" if ending else "返回主菜单？"
        label("覆盖已有存档？" if mode == "slots" else question,380,301,520,30,GOLD,CENTER,true)
        var note := "离开后，本场战斗的进度将丢失。"
        if ending:
            note = "将撤销本次移动，并放弃剩余行动。" if mode == "moved" else "仍有同伴可以行动。确认放弃剩余行动？"
        elif mode == "slots":
            note = view.slots[view.confirmation]
        elif view.get("chapter",-1) >= 0:
            note = "将覆盖中断存档并返回，未提交的移动会撤销。"
        label(note,380,359,520,19,IVORY,CENTER)
        return
    if mode == "choice":
        box(0,0,1280,720,Color("040c1cb0"))
        var count: int = view.choices.size()
        var step := choice_step(count)
        var top := choice_top(count)
        var height := 167+count*step
        box(217,top,846,height,NIGHT)
        frame(Rect2(217,top,846,height),GOLD)
        label("军 议    /    "+view.title if view.prompt=="" else view.prompt,265,top+50,750,20,GOLD)
        label(view.message,265,top+98,750,22)
        for i in count:
            label(view.choices[i].impact,554,top+164+i*step,460,18,RED if view.choices[i].get("reason","") != "" else MUTED)
        return
    if mode == "skills":
        box(0,0,1280,720,NIGHT)
        frame(Rect2(114,43,1052,634),GOLD)
        label(view.skill_unit.name + "    /    战技与被动",154,103,580,28,GOLD)
        label("◆ 已装备     ·     第 %d / %d 页" % [view.skill_page+1,ceili(view.options.size()/8.0)],765,104,350,18,MUTED,RIGHT)
        box(154,124,961,1,EDGE)
        for i in 8:
            var index: int = view.skill_page*8+i
            if index >= view.options.size():
                break
            var opt: Dictionary = view.options[index]
            var y := 178+i*51
            label("战技" if opt.active else "被动",398,y,60,17,GOLD if opt.active else BLUE)
            label(opt.description,465,y,480,17)
            label("已装备" if opt.equipped else opt.reason,950,y,165,16,BLUE if opt.equipped else MUTED,RIGHT)
        label(view.message,155,584,960,17,GOLD)
        return
    if mode == "slots":
        box(0,0,1280,720,Color("070d1be8"))
        box(211,47,858,632,NIGHT)
        frame(Rect2(211,47,858,632),GOLD)
        label("保存战役" if view.saving else "读取战役",233,112,814,32,GOLD,CENTER,true)
        label(view.message,233,555 if view.saving else 601,814,16,RED,CENTER)
        return
    if mode == "dialogue":
        box(0,0,1280,720,Color("06092360"))
        chapter_card()
        box(90,432,1100,238,NIGHT)
        frame(Rect2(90,432,1100,238),GOLD)
        var portrait := face(view.speech.speaker,view.speech.text)
        var start := 134
        if portrait:
            box(118,452,170,200,Color("1d3545"))
            draw_texture_rect(portrait,Rect2(119,456,168,196),false)
            frame(Rect2(118,452,170,200),EDGE)
            start = 320
        label(view.speech.speaker,start,492,380,28,GOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
        label(view.location if view.chapter >= 2 else ("王都  ·  庆典之夜" if view.chapter == 0 else "边境  ·  无名村落"),654,489,488,20,MUTED,RIGHT)
        draw_multiline_string(regular,Vector2(start,532),view.speech.text,HORIZONTAL_ALIGNMENT_LEFT,1140-start,22,3,IVORY,TextServer.BREAK_GRAPHEME_BOUND)
        label(view.page,start,623,260,18,MUTED)
        return
    if mode in ["victory","defeat"]:
        result()
        return
    var chapter: int = view.get("chapter",-1)
    if chapter >= 0:
        landmarks()
    if quick.has_area():
        draw_rect(quick,NIGHT)
        draw_rect(quick,GOLD,false,2)
    box(862,16,392,688,NIGHT)
    frame(Rect2(862,16,392,688),EDGE)
    label(view.get("title","白榆河渡口"),882,59,230,26,GOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
    label("第 %d 回合" % view.turn,1092,58,142,19,IVORY,RIGHT)
    var goal := "全灭敌军  ·  艾德里安存活"
    if chapter == 0:
        goal = "王子抵达南门  ·  " + ("已救出平民" if view.flags.get("civilian_saved",false) else "可救平民")
    elif chapter == 1:
        goal = "全灭山贼  ·  守住民居  ·  到访招募"
    elif chapter >= 2:
        goal = view.brief
        if chapter == 2:
            goal += "  ·  余 %d 队" % view.flags.get("refugee_groups",3)
        if chapter == 3:
            goal += "  ·  粮 %d / 3" % view.flags.get("cart_hp",3)
        if chapter == 4:
            goal += "  ·  %d / 8" % view.flags.get("round_4",0)
    label(goal,882,96,352,17)
    box(882,112,352,32,Color("1a334e") if view.team==0 else Color("492739"))
    label("我 方 阶 段" if view.team==0 else "敌 军 阶 段",882,134,352,17,BLUE if view.team==0 else RED,CENTER,true)
    if mode=="preview":
        forecast()
    else:
        unit_info()
    box(882,391,352,1,EDGE)
    var hint: String = HINT[mode]
    if controls != "" and mode != "busy":
        var pad := controls=="pad"
        hint = "%s 确认  %s 返回" % [bindings.hint("accept",pad),bindings.hint("back",pad)]
        if mode!="preview":
            hint += "  %s 侧栏  %s 待机" % [bindings.hint("panel",pad),bindings.hint("wait",pad)]
    if mode in ["selected","moved"] and chapter>=0 and view.has("skills"):
        if view.get("teaching",true) and controls=="":
            hint = "点蓝格移动，点敌军预览攻击" if mode=="selected" else "点敌军攻击，或选择行动指令"
        elif controls=="":
            hint = "当前指令　"+view.art_name
        var info := Orders.path_info(view)
        if info!="":
            hint = info
    if chapter>=0 and view.get("teaching",true) and controls=="" and view.get("path",[]).is_empty():
        var tip_text := Handbook.tip(view)
        if tip_text!="":
            hint = tip_text
    if mode == "idle" and chapter >= 0 and view.report != "":
        hint = view.report
    if mode == "preview" and chapter >= 2:
        hint = view.art_name + "    ·    全中无暴击估算"
    if mode=="preview" and chapter>=0 and view.art_name=="普通攻击" and not view.get("teaching",true):
        hint = "左右切换随身武器　·　预计全中且无暴击"
    if mode=="idle" and regular.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x>352:
        var size := 16
        while size>12 and regular.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>1000:
            size -= 1
        draw_multiline_string(regular,Vector2(882,415),hint,HORIZONTAL_ALIGNMENT_LEFT,352,size,4,GOLD,TextServer.BREAK_GRAPHEME_BOUND)
        return
    label(hint,882,421,352,17,GOLD)
    var msg: String = view.message.strip_edges().replace("\n"," ")
    if mode == "preview" and view.preview.get("note","") != "":
        msg = view.preview.note
    var px := 16
    while px>12 and regular.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>695:
        px -= 1
    draw_multiline_string(regular,Vector2(882,450),msg,HORIZONTAL_ALIGNMENT_LEFT,352,px,3,MUTED,TextServer.BREAK_GRAPHEME_BOUND)
    if mode=="idle" and chapter < 0:
        var tip := "蓝格  移动     /     红格  攻击"
        if controls != "":
            tip = "LB / RB 切人    Y 威胁范围" if controls == "pad" else "空格 切人    T 威胁范围    E 结束回合"
        label(tip,882,522,352,16,MUTED,CENTER)
    elif mode=="preview" and (chapter < 0 or view.art_name != "普通攻击"):
        label("预计生命按全部命中、无暴击计算",882,579,352,16,MUTED,CENTER)
