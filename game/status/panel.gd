extends Control

signal closed()

const Dossier = preload("res://status/dossier.gd")
const Faces = preload("res://assets/portraits/atlas.gd")
const Art = preload("res://assets/pixel_art.gd")
const Bindings = preload("res://remap/bindings.gd")
const TABS := ["能力", "装备", "技能", "支援", "履历"]
const GOLD := Color("#f1cb84")
const PALE := Color("#fff4df")
const DIM := Color("#abbfd1")
const BLUE := Color("#78dedb")
const RED := Color("#ff9784")
const LINE := Color("#425569")
const INK := Color("#101b2b")
const ROW := Color("#1b3044")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const COUNT := 8
const BRASS := Color("#a78350")
# 盾、剑、星、双环、书。每行九位。
const ICONS := [
    [511,273,273,511,273,146,146,68,56],
    [7,15,30,316,184,112,232,452,384],
    [16,16,56,124,511,124,56,16,16],
    [0,0,238,273,273,273,238,0,0],
    [198,313,273,273,273,273,313,198,16],
]

var detail := 0
var reduced := false
var pulse := 0

var font := SystemFont.new()
var bindings := Bindings.new()
var controller := false
var roster: Array = []
var original := 0
var index := 0
var page := 0
var offset := 0
var camp: Dictionary = {}
var initial: Array = []
var reasons: Array = []
var data: Dossier
var lines: Array = []
var buttons: Dictionary = {}
var hover := ""


func _init() -> void:
    hide()
    size = Vector2(1280,720)
    texture_filter = TEXTURE_FILTER_NEAREST
    font.font_names = PackedStringArray(["Microsoft YaHei","SimHei","Noto Sans CJK SC"])


func open(game: Node, unit: Dictionary) -> void:
    var duel: Variant = game.get("duel")
    reduced = duel != null and duel.get("reduced") == true
    var hud: Variant = game.get("hud")
    bindings = hud.bindings if hud and hud.get("bindings") is Bindings else Bindings.new()
    controller = hud != null and hud.get("controls") == "pad"
    var campaign: Variant = game.get("campaign")
    camp = campaign.company.camp if campaign and campaign.get("company") else {}
    initial = campaign.initial.get("army",[]) if campaign and campaign.get("initial") else []
    var disabled: Variant = game.get("status_reasons")
    reasons = disabled if disabled is Array else []
    roster = []
    original = -1
    var army: Variant = game.get("army")
    var hidden: Variant = game.get("hidden_ids")
    if army is Array and unit.has("team"):
        for u: Dictionary in army:
            if u.get("team") != unit.team or not u.has("id") or u.get("hp",1) <= 0:
                continue
            if hidden is Array and u.id in hidden:
                continue
            if u.id == unit.get("id"):
                original = roster.size()
            roster.append(u)
    if original < 0:
        original = roster.size()
        roster.append(unit)
    hover = ""
    page = 0
    _select(original)
    show()


func _select(i: int) -> void:
    index = posmod(i, roster.size())
    data = Dossier.new(roster[index], roster, camp, reasons if index == original else [])
    data.chapter_record(initial)
    _turn(page)


func _turn(i: int, view: int = 0) -> void:
    detail = view
    page = posmod(i, TABS.size())
    offset = 0
    lines.clear()
    var rows: Array = data.pages[page]
    if page == 4 and detail:
        rows = data.history_rows() if detail == 1 else data.routes(camp)
    for row: Array in rows:
        var title: String = row[0]
        var continuation := "续 · " + title if page == 4 and detail == 1 else ""
        var part := ""
        # 全角空格隔开完整数值组。长叙述和外部禁用原因仍可逐字折行。
        for group: String in row[1].split("　"):
            if part != "":
                if font.get_string_size(part+"　"+group,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x > 610:
                    lines.append([title,part,row[2]])
                    part = ""
                    title = continuation
                else:
                    part += "　"
            for ch: String in group:
                if ch == "\n" or font.get_string_size(part+ch,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x > 610:
                    lines.append([title,part,row[2]])
                    title = continuation
                    part = ""
                if ch != "\n":
                    part += ch
        lines.append([title,part,row[2]])
    _layout()
    queue_redraw()


func _layout() -> void:
    buttons = {"back":Rect2(1060,22,180,56)}
    if roster.size() > 1:
        buttons.prev = Rect2(40,633,168,62)
        buttons.next = Rect2(218,633,168,62)
    for i: int in TABS.size():
        buttons[str(i)] = Rect2(414+i*166,103,162,62)
    if page in [0,4] and not data.career.is_empty():
        buttons.accept = Rect2(690,633,218,62)
    if lines.size() > COUNT:
        buttons.up = Rect2(927,633,148,62)
        buttons.down = Rect2(1086,633,154,62)


func _act(op: String) -> void:
    match op:
        "accept":
            if buttons.has("accept"):
                _turn(page,(detail+1) % (3 if page == 4 else 2))
        "back":
            if detail:
                _turn(page)
                return
            hide()
            closed.emit()
        "prev": _select(index-1)
        "next": _select(index+1)
        "left": _turn(page-1)
        "right": _turn(page+1)
        "up","down": offset = clampi(offset + (1 if op == "down" else -1), 0, maxi(0,lines.size()-COUNT))
        _:
            if op.is_valid_int():
                _turn(op.to_int())
    queue_redraw()


func _hit(point: Vector2) -> String:
    for op: String in buttons:
        if buttons[op].has_point(point):
            return op
    return ""


# remap/panel.gd 已将物理键重投为逻辑键，只有提示读取用户绑定。
func _input(event: InputEvent) -> void:
    if not is_visible_in_tree():
        return
    if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion
            or event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag):
        return
    get_viewport().set_input_as_handled()
    if event is InputEventMouseMotion:
        var hit := _hit(make_input_local(event).position)
        if hover != hit:
            hover = hit
            queue_redraw()
        return
    if not event.is_pressed() or event.is_echo():
        return
    if event is InputEventKey or event is InputEventJoypadButton:
        controller = event is InputEventJoypadButton
        hover = ""
        var slot: int = Bindings.PAD.find(event.button_index) if controller else Bindings.KEYS.find(event.keycode)
        if slot >= 0:
            _act(Bindings.PAD_ACTIONS[slot] if controller else Bindings.ACTIONS[slot % 12])
    elif event is InputEventScreenTouch or event is InputEventMouseButton:
        if event is InputEventMouseButton:
            match event.button_index:
                MOUSE_BUTTON_RIGHT: _act("back")
                MOUSE_BUTTON_WHEEL_UP: _act("up")
                MOUSE_BUTTON_WHEEL_DOWN: _act("down")
                MOUSE_BUTTON_LEFT: _act(_hit(make_input_local(event).position))
        elif event.index == 0:
            _act(_hit(make_input_local(event).position))


func _text(value: String, x: int, y: int, width: int, px: int = 21, color: Color = PALE,
        align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
    while px > 14 and font.get_string_size(value,align,-1,px).x > width:
        px -= 1
    draw_string(font,Vector2(x,y),value,align,width,px,color)


func _hint(op: String) -> String:
    return bindings.hint(op,controller)


func _button(op: String, label: String, active: bool = false) -> void:
    var rect: Rect2 = buttons[op]
    draw_rect(rect, Color("#344864") if active or hover == op else ROW)
    draw_rect(rect.grow(-1), GOLD if active or hover == op else BRASS,false,2)
    var x := int(rect.position.x)
    var y := int(rect.position.y)
    var tab := op.is_valid_int()
    if tab:
        var bits: Array = ICONS[op.to_int()]
        for r: int in 9:
            for c: int in 9:
                if bits[r] & (256 >> c):
                    draw_rect(Rect2(x+34+c*3,y+17+r*3,3,3),GOLD if active else DIM)
    var inset := 42 if tab else 0
    _text(label,x+5+inset,y+38,int(rect.size.x)-10-inset,22,GOLD if active else PALE,CENTER)
    if active:
        draw_rect(Rect2(x+2,y+56,158,4),GOLD)
        for k: int in 5:
            draw_rect(Rect2(x+10+3*k+(0 if reduced else pulse),y+18+3*k,3,27-6*k),GOLD)


func _process(_delta: float) -> void:
    if visible and not reduced:
        var next := roundi(3+3*sin(Time.get_ticks_msec()*0.007))
        if next != pulse:
            pulse = next
            queue_redraw()


func _frame(rect: Rect2) -> void:
    draw_rect(rect,BRASS,false,2)
    draw_rect(rect.grow(-5),LINE,false,2)
    for x: float in [rect.position.x,rect.end.x]:
        for y: float in [rect.position.y,rect.end.y]:
            draw_rect(Rect2(x-6,y-6,12,12),GOLD)
            draw_rect(Rect2(x-3,y-3,6,6),INK)


func _draw() -> void:
    if not data:
        return
    draw_rect(Rect2(0,0,1280,720),INK)
    _frame(Rect2(14,14,1252,692))
    _frame(Rect2(406,177,842,444))
    draw_rect(Rect2(40,89,1200,2),BRASS)
    _text("◆   战 场 档 案",40,60,245,29,GOLD)
    _text("同阵营   %02d  /  %02d" % [index+1,roster.size()],290,58,240,20,DIM)
    var u: Dictionary = data.unit
    var tags: Array[String] = []
    if u.has("team"):
        tags.append({0:"我方",1:"敌方"}.get(u.team,"其他阵营"))
    if u.get("temporary",false):
        tags.append("临时参战")
    if u.get("flying",false):
        tags.append("飞行")
    elif u.get("mounted",false):
        tags.append("骑乘")
    if u.get("armored",false):
        tags.append("重甲")
    if u.has("weapon"):
        tags.append(u.weapon)
    _text("   /   ".join(tags),515,58,512,20,BLUE if u.get("team")==0 else RED,HORIZONTAL_ALIGNMENT_RIGHT)
    _button("back",_hint("back")+"   返回")
    _identity()
    for i: int in TABS.size():
        _button(str(i),TABS[i],page==i)
    if page == 0:
        _stats()
    else:
        _list()
    if roster.size() > 1:
        _button("prev",_hint("prev")+"   上一人")
        _button("next",_hint("next")+"   下一人")
    _text("%s  /  %s   翻页" % [_hint("left"),_hint("right")],424,672,258,19,DIM)
    if buttons.has("accept"):
        var labels := ["逐级回溯","转职路线","履历总览"] if page == 4 else ["属性来源","能力总览"]
        var label: String = labels[detail]
        _button("accept",_hint("accept")+"   "+label)
    if buttons.has("up"):
        _button("up",_hint("up")+"  上移")
        _button("down",_hint("down")+"  下移")


func _identity() -> void:
    var u: Dictionary = data.unit
    var accent := RED if u.get("team") == 1 else BLUE
    var card := Rect2(40,103,346,510)
    draw_rect(card,ROW)
    _frame(card)
    for i: int in 46:
        var half := 3*roundi(sqrt(529-(i-23)**2))
        draw_rect(Rect2(213-half*2,122+i*6,half*4,6),Color("#29435b").lerp(INK,i/46.0))
    if data.member:
        draw_texture_rect(Faces.portrait(u.id),Rect2(93,122,240,280),false)
    elif u.has_all(["sprite","team"]):
        draw_set_transform(Vector2(213,265),0,Vector2(6,6))
        Art.new().draw_unit(self,u,Vector2.ZERO,"idle",0)
        draw_set_transform(Vector2.ZERO)
    draw_rect(Rect2(47,402,332,50),INK)
    _text(u.get("name","暂无资料"),50,437,326,30,GOLD,CENTER)
    var role: String = u.get("role","")
    if u.has("level"):
        role += "    Lv. %d" % u.level
    _text(role,50,486,326,23,PALE,CENTER)
    if u.get("max_hp",0) > 0:
        _text("生命      %d / %d" % [u.get("hp",0),u.max_hp],65,526,294,21,accent)
        draw_rect(Rect2(65,538,296,7),INK)
        draw_rect(Rect2(65,538,296*clampf(float(u.get("hp",0))/u.max_hp,0,1),7),accent)
    var traits: Array[String] = []
    for pair: Array in [["mov","移动"],["con","体格"],["xp","经验"]]:
        if u.has(pair[0]):
            traits.append("%s %d" % [pair[1], u[pair[0]]])
    _text("　".join(traits),49,586,328,20,DIM,CENTER)


func _stats() -> void:
    var u: Dictionary = data.unit
    var info: Dictionary = data.career
    var headers := ["属性","现值","扣除装备","装备加成"]
    if not info.is_empty():
        headers.append_array(["固定积累" if u.id == 29 else "成长率","上限"])
    if detail:
        headers = ["属性","初始值","自身变化","个人成长","职业修正","基准＋个人"]
        if u.id == 29:
            headers[4] = "已积点数"
        elif u.id == 12:
            headers[4] = "职业＋良成长"
    for i: int in headers.size():
        _text(headers[i],421+136*i,207,122,19,DIM,CENTER)
    for i: int in COUNT:
        var key: String = Dossier.Careers.ATTRIBUTES[i]
        var y := 220+i*49
        draw_rect(Rect2(414,y,826,46),ROW if i%2==0 else Color("#172738"))
        _text(Dossier.STATS[i],421,y+31,122,22,PALE,CENTER)
        if not u.has(key):
            _text("—",557,y+31,122,21,DIM,CENTER)
            continue
        var bonus: int = u.get("gear_bonus",{}).get(key,0)
        if detail:
            var profile: Dictionary = Dossier.Careers.Roster.Data.MEMBERS[u.id]
            var base: int = profile.base[i+1]
            var cap: int = Dossier.Careers.Roster.REFERENCE_CAPS[i]
            var extra := "%+d%%" % (info.rates[i]-profile.personal[i])
            if u.id == 29:
                extra = "%d / 100" % u.get("growth_points",[0,0,0,0,0,0,0,0])[i]
            _text(str(base),557,y+31,122,21,GOLD,CENTER)
            _text("%+d" % (u[key]-bonus-base),693,y+31,122,21,PALE,CENTER)
            _text("%d%%" % profile.personal[i],829,y+31,122,21,BLUE,CENTER)
            _text(extra,965,y+31,122,21,BLUE,CENTER)
            _text("%d %+d" % [cap,info.caps[i]-cap],1101,y+31,122,21,GOLD,CENTER)
            continue
        _text(str(u[key]),557,y+32,122,26,GOLD,CENTER)
        _text(str(u[key]-bonus),693,y+31,122,22,PALE,CENTER)
        _text("%+d" % bonus if bonus else "—",829,y+31,122,21,RED if bonus<0 else (BLUE if bonus else DIM),CENTER)
        if not info.is_empty():
            _text("%d%%" % info.rates[i],965,y+31,122,21,BLUE,CENTER)
            _text(str(info.caps[i]),1101,y+31,122,21,DIM,CENTER)
            draw_rect(Rect2(557,y+38,122,6),LINE)
            draw_rect(Rect2(557,y+38,roundi(122*clampf(float(u[key])/info.caps[i],0,1)),6),GOLD if u[key]>=info.caps[i] else BLUE)


func _list() -> void:
    var headings := ["","随身装备与职业熟练度","已习得与装备中的技能","本场支援与协同","军团经历与成长记录"]
    if page == 4:
        headings[4] = ["军团经历 · 逐级回溯 · 转职路线","逐级回溯 · 升级时的数值，最新在前","转职路线 · 按当前整备条件预览"][detail]
    _text(headings[page],431,207,600,21,GOLD)
    if lines.is_empty():
        _text("暂无相关记录",414,417,826,24,DIM,CENTER)
        return
    if lines.size() > COUNT:
        _text("%d–%d  /  %d" % [offset+1,offset+COUNT,lines.size()],1030,207,188,19,DIM,HORIZONTAL_ALIGNMENT_RIGHT)
    for i: int in mini(COUNT,lines.size()):
        var row: Array = lines[i+offset]
        var y := 220+i*49
        draw_rect(Rect2(414,y,826,46),ROW if i%2==0 else Color("#172738"))
        draw_rect(Rect2(414,y,4,46),RED if row[2] else LINE)
        _text(row[0],433,y+31,151,20,RED if row[2] else BLUE)
        _text(row[1],599,y+31,625,21,RED if row[2] else PALE)
