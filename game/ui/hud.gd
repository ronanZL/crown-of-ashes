extends Control

const Arena = preload("res://arena/selector.gd")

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
var folio := preload("res://ui/folio.gd").new()
var arena: Arena
var mode := ""
var focused := ""
var controls := ""
const Prompts = preload("res://ui/prompts.gd")
var floating := preload("res://ui/field_hud.gd").new()
var screen := {"dual":false,"swap":false,"touch":true,"simulation":false,"detail":1}
var screen_page := false
var dual_active := false:
    set(value):
        if dual_active!=value:
            dual_active = value
            if not view.is_empty():
                refresh(view)



var pulse := 0.0
var speech_start := 0.0
var opening_time := 0.0
var tick := -1

func _process(delta: float) -> void:
    if visible and not view.is_empty() and not view.get("reduced",false):
        pulse += delta
        opening_time += delta
        if tick!=int(pulse*12) and (mode=="dialogue" or opening_time<0.20 or focused in active):
            tick = int(pulse*12)
            queue_redraw()
    if visible and not view.is_empty() and mode in ["idle","selected","moved","preview"]:
        if mode=="idle" and floating.unlock_seconds>0:
            floating.unlock_seconds -= delta
            if floating.unlock_seconds<=0:
                queue_redraw()
        floating.since += delta
        floating.quiet += delta
        if floating.since<0.21 or (floating.quiet>2.98 and floating.quiet<3.5) or floating.quiet<0.2:
            queue_redraw()


func _input(event: InputEvent) -> void:
    if event is InputEventMouse or event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventScreenTouch:
        floating.quiet = 0
        if event is InputEventScreenTouch:
            controls = "touch"
        queue_redraw()

func focus_action(key: String) -> void:
    focused = key
    queue_redraw()

func hover_weapon(key: String) -> void:
    if view.get("weapon_order","")!="" and key in active:
        focus_action(key)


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
            return Portraits.display(id,mood)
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
    s.set_corner_radius_all(0)
    s.anti_aliasing = false
    s.shadow_size = 0 if pressed else 2
    s.shadow_color = Color("04091188")
    s.shadow_offset = Vector2(0,2)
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
        if key.begins_with("answer_w"):
            b.mouse_entered.connect(hover_weapon.bind(key))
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
    if mode=="menu" and (key=="folio" or folio.opened):
        if key=="folio_play":
            action.emit(key)
            return
        folio.opened = key!="back"
        folio.select(key)
        refresh(view)
        return
    if gallery and arena and key.begins_with("arena_"):
        if key=="arena_play":
            action.emit("demo_"+arena.KINDS[arena.weapon])
        else:
            arena.select(key)
            refresh(view)
        return
    if key=="panel" and mode=="idle":
        floating.tray = not floating.tray
        refresh(view)
        focus_action(active.front() if floating.tray and controls!="" else "")
        return
    if floating.tray:
        floating.tray = false
        focus_action("")
    if key=="layout" or (key=="back" and screen_page):
        screen_page = not screen_page
        refresh(view)
        return
    if key.begins_with("screen_"):
        var flag := key.trim_prefix("screen_")
        if flag=="detail":
            screen[flag] = (screen[flag]+1)%3
        else:
            screen[flag] = not screen[flag]
        action.emit("display_options")
        refresh(view)
        return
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
    var arrived: bool = data.mode=="moved" and mode!="moved"
    if data.mode=="dialogue" and (mode!="dialogue" or view.get("page")!=data.get("page")):
        speech_start = pulse
    if mode!=data.mode:
        opening_time = 0.0
    if mode!=data.mode or data.get("confirmation","")!="":
        floating.tray = false
        floating.since = 0.0
    view = data
    mode = view.mode
    var confirming: bool = view.get("confirmation","") != ""
    var modal := mode in ["menu","victory","defeat","slots","dialogue","choice","skills"] or confirming
    var story: bool = view.get("chapter",-1) >= 0
    mouse_filter = MOUSE_FILTER_STOP if modal else MOUSE_FILTER_IGNORE
    if mode != "menu":
        settings = false
        audio_page = false
        screen_page = false
        gallery = false
        folio.opened = false
    var speed := "动画   快速" if view.fast else "动画   普通"
    var threat := "威胁范围   开" if view.threat else "威胁范围   关"
    # Preserve pressed buttons when the board updates its hover cell.
    active.clear()
    if mode == "menu":
        if not vista:
            vista = Dusk.new().render()
        if folio.opened:
            folio.prepare(self)
        elif gallery and arena:
            arena.prepare(self)
        elif gallery:
            var kinds := ["sword","lance","axe","bow","fist"]
            var names := ["剑    突刺","枪    挺枪","斧    重劈","弓    贯射","拳套    震击"]
            for i in 5:
                button("demo_" + kinds[i],names[i],152,308+i*46,300,40)
            button("back","返　回",152,538,300,42,true)
        elif screen_page:
            button("screen_dual","双屏显示　"+("开" if screen.dual else "关"),152,304,300,42)
            button("screen_simulation","上下分区模拟　"+("开" if screen.simulation else "关"),152,354,300,42)
            if screen.dual or screen.simulation:
                button("screen_swap","上下屏交换　"+("开" if screen.swap else "关"),152,404,300,42)
                button("screen_touch","下屏触控　"+("开" if screen.touch else "关"),152,454,300,42)
                button("screen_detail","上屏信息　"+["隐藏","精简","完整"][screen.detail],152,504,300,42)
            button("back","返回设置",152,560,300,44,true)
        elif audio_page:
            var labels := {"master":"总音量","music":"音乐","ambient":"环境","effects":"音效"}
            var i := 0
            for key: String in labels:
                button("volume_"+key,"%s    %d%%    ›" % [labels[key],view.get("levels",{}).get(key,0)],152,310+i*53,300,44)
                i += 1
            button("back","返回设置",152,528,300,46,true)
        elif settings:
            button("cinematic","战斗演出   " + ("特写" if view.get("cinematic",true) else "地图"),152,304,300,36)
            button("speed",speed,152,344,146,36)
            button("tactical","敌军  "+("战术" if view.get("tactical",false) else "经典"),306,344,146,36)
            button("threat",threat,152,384,146,36)
            button("auto_next","自动定位  "+("开" if view.get("auto_next",false) else "关"),306,384,146,36)
            button("reduced","减动  " + ("开" if view.get("reduced",false) else "关"),152,424,146,36)
            button("show_victory","收招  " + ("开" if view.get("show_victory",true) else "关"),306,424,146,36)
            button("audio","声音设置",152,464,300,36)
            button("remap","键盘与手柄",152,504,300,36)
            button("bars","血条　"+("常显" if view.get("show_bars",false) else "按需"),152,544,146,36)
            button("teach","教学　"+("开" if view.get("teaching",true) else "关"),306,544,146,36)
            button("layout","双屏设置",152,584,146,36)
            button("back","返　回",306,584,146,36,true)
        else:
            button("campaign","开启战役",152,307,300,49,true)
            button("load","读取存档",152,364,300,40)
            button("start","白榆河试炼",152,410,300,40)
            button("settings","设　置",152,456,300,40)
            button("gallery","演 武 场",152,502,300,40)
            button("folio","人物画廊",152,548,165,40)
            button("quit","退　出",326,548,126,40)
    elif confirming:
        var caption := "覆盖存档" if mode=="slots" else ("结束回合" if view.confirmation=="end_turn" else "返回主菜单")
        button("confirm",caption,530,403,220,52,true)
    elif mode=="choice" and view.get("weapon_order","")!="":
        floating.prepare_weapons(self)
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
        if view.get("review",false):
            button("reading_resume","回到当前",758,590,172,52)
        else:
            button("skip_lines","跳过本段",758,590,172,52)
            button("reading_auto","自动　"+("开" if view.get("auto_read",false) else "关"),415,590,148,52)
            if view.get("already_read",false):
                button("reading_skip","跳过已读",580,590,155,52)
        if view.get("history",false):
            button("reading_back","回看上句",250,590,148,52)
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
        if mode=="defeat" and not view.get("recent",[]).is_empty():
            button("journal","查看战场记录",519,588,242,46)
    else:
        floating.prepare(self)
        if arrived and not view.get("aiming",false) and story and "wait" in active:
            focus_action("strike" if "strike" in active else "wait")
        if floating.tray:
            mouse_filter = MOUSE_FILTER_STOP
    if gallery and arena and mode=="menu":
        button("study_motion","动作研究   X",106,59,211,46,true)
        active.erase("study_motion")
    for key: String in buttons:
        if key=="study_motion" and gallery and mode=="menu": continue
        if key not in active:
            buttons[key].hide()
        elif dual_active and screen.detail<2 and not modal and not view.get("overview",false):
            buttons[key].modulate.a = 0.0
            buttons[key].mouse_filter = MOUSE_FILTER_IGNORE
        else:
            buttons[key].modulate.a = 1.0
            buttons[key].mouse_filter = MOUSE_FILTER_STOP
    queue_redraw()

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
    if folio.opened:
        folio.draw(self)
        return
    if gallery and arena:
        arena.draw(self)
        return
    crown(302,79)
    for i in 4:
        var ch := "灰烬王冠"[i]
        label(ch,122+i*90,246,90,78,Color("080d20"),CENTER,true)
        label(ch,122+i*90,241,90,78,EDGE,CENTER,true)
        label(ch,122+i*90,238,90,78,IVORY,CENTER,true)
    box(122,279,50,1,GOLD)
    box(432,279,50,1,GOLD)
    var heading := "双 屏 设 置" if screen_page else "游 戏 设 置" if settings else "C R O W N   O F   A S H E S"
    label("演 武 场" if gallery else heading,172,286,260,17,GOLD,CENTER,true)
    if not settings or audio_page:
        label("点按增大音量，满格后静音" if audio_page else ("普通命中  →  暴击" if gallery else "王 冠 坠 落 之 夜"),152,620,300,19,IVORY,CENTER,true)
    label(("副屏可用" if dual_active else "无独立副屏时保持单屏") if screen_page else "固定演示  ·  不影响实战" if gallery else "序章 至 终章    ·    战役试玩",152,651,300,16,MUTED,CENTER)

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

func landmarks() -> void:
    var pixels: float = view.tile_size
    var origin: Vector2 = view.board_pos
    for cell: Vector2i in view.markers:
        var center := origin + (Vector2(cell) + Vector2.ONE*0.5) * pixels
        if not Rect2(0,0,1280,720).grow(-pixels*0.5).has_point(center):
            continue
        var shade := RED if view.markers[cell] == "民居" else GOLD
        draw_rect(Rect2(center-Vector2.ONE*(pixels/2-2),Vector2.ONE*(pixels-4)),shade,false,3)
        var y := roundi(center.y - pixels/2)
        var x := roundi(center.x)
        if y<23:
            y += roundi(pixels)+22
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
    if mode in ["choice","victory","defeat","slots","dialogue","menu","skills"] or view.get("confirmation","")!="":
        if controls!="touch":
            var actions := [["accept","确定"]]
            if mode=="dialogue":
                actions.append(["back","选中跳过"])
            elif view.get("confirmation","")!="" or (mode=="menu" and (settings or gallery or folio.opened)) or mode in ["slots","skills"] or (mode=="choice" and view.get("can_back",false)):
                actions.append(["back","返回"])
            Prompts.strip(self,bold,bindings,controls!="keys",actions,Vector2(1056,655) if mode=="menu" else Vector2(640,694),24,402)
    if focused in active and buttons[focused].modulate.a>0:
        var b: Button = buttons[focused]
        var border := b.get_rect().grow(3)
        draw_rect(border,Color("81d8ef"),false,2)
        for corner in [border.position,border.end,Vector2(border.position.x,border.end.y),Vector2(border.end.x,border.position.y)]:
            draw_rect(Rect2(corner-Vector2(3,3),Vector2(6,6)),GOLD)
        if mode in ["choice","victory","defeat","slots","dialogue","menu","skills"]:
            var dx := 0 if view.get("reduced",false) else roundi(2*sin(pulse*6))
            var arrow := Vector2(border.position.x-9+dx,roundf(border.get_center().y))
            for i in 5:
                draw_rect(Rect2(arrow-Vector2(2*i,2*i+1),Vector2(2,4*i+2)),GOLD)
    if not view.get("reduced",false) and view.get("weapon_order","")=="" and opening_time<0.16 and mode in ["dialogue","menu","skills","choice","slots","victory","defeat"]:
        var edge := roundi(80*(1.0-opening_time/0.16))
        box(0,0,1280,edge,NIGHT)
        box(0,720-edge,1280,edge,NIGHT)

func choice_step(n: int) -> int:
    return mini(76,floori(502.0/maxi(n,1)))


func choice_top(n: int) -> int:
    return floori((553-n*choice_step(n))/2.0)


func draw_page() -> void:
    if mode.is_empty():
        return
    if mode=="menu":
        menu()
        return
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
    if mode=="choice" and view.get("weapon_order","")!="":
        floating.draw_weapons(self)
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
        preload("res://direction/story.gd").draw(self,view,pulse,pulse-speech_start)
        return
    if mode in ["victory","defeat"]:
        result()
        return
    if view.get("chapter",-1)>=0:
        landmarks()
    floating.draw(self)
