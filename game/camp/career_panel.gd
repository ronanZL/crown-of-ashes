extends Control

const Prompts = preload("res://ui/prompts.gd")

signal closed()
signal promoted(before: Dictionary, after: Dictionary)

const Desk = preload("res://camp/career_desk.gd")
const Careers = Desk.Careers
const Nav = preload("res://ui/navigation.gd")
const Hub = preload("res://camp/hub.gd")
const ACTION := Rect2(898,562,344,54)
const BACK := Rect2(1070,650,172,48)
const VISIBLE_ROWS := 7
const RED := Color("#ffad90")
const SELECT := Color("#234553")
var font := SystemFont.new()
var unit: Dictionary
var camp: Dictionary
var chapter: int
var rows: Array = []
var current: Dictionary
var selected := 0
var first := 0
var confirming := false
var note := ""
var stick := false


func _init() -> void:
    size = Vector2(1280,720)
    texture_filter = TEXTURE_FILTER_NEAREST
    font.font_names = PackedStringArray(["Microsoft YaHei","微软雅黑"])
    hide()
    set_process_input(false)


func _ready() -> void:
    visibility_changed.connect(_visibility)
    get_window().focus_exited.connect(_release)
    Input.joy_connection_changed.connect(func(_id: int, _connected: bool) -> void: _release())
    _visibility()


func _release() -> void:
    stick = false
    confirming = false
    queue_redraw()


func _visibility() -> void:
    _release()
    set_process_input(is_visible_in_tree())


func open(member: Dictionary, data: Dictionary, next_chapter: int) -> void:
    unit = member
    camp = data
    chapter = next_chapter
    Desk.supply(camp,chapter)
    note = ""
    _refresh()
    show()


func _refresh() -> void:
    selected = 0
    first = 0
    confirming = false
    current = Careers.details(unit)
    rows = Desk.options(unit,camp,chapter) if not current.is_empty() else []
    queue_redraw()


func _select(index: int) -> void:
    if confirming or rows.is_empty():
        return
    selected = wrapi(index,0,rows.size())
    first = clampi(first,selected-VISIBLE_ROWS+1,selected)
    note = ""
    queue_redraw()


func _accept() -> void:
    if rows.is_empty() or rows[selected].reason != "":
        return
    note = ""
    if confirming:
        var before := unit.duplicate(true)
        var result := Desk.change(unit,camp,chapter,rows[selected].id)
        note = result.message
        _refresh()
        if result.ok:
            promoted.emit(before,unit.duplicate(true))
    else:
        confirming = true
        queue_redraw()


func _back() -> void:
    if confirming:
        _release()
    else:
        closed.emit()


func _slot(index: int) -> Rect2:
    return Rect2(898,135+(index-first)*48,344,44)


func _input(event: InputEvent) -> void:
    if not is_visible_in_tree():
        return
    get_viewport().set_input_as_handled()
    if event is InputEventMouse:
        var pos: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
        if event is InputEventMouseButton and event.pressed:
            match event.button_index:
                MOUSE_BUTTON_RIGHT: _back()
                MOUSE_BUTTON_WHEEL_DOWN: _select(selected+1)
                MOUSE_BUTTON_WHEEL_UP: _select(selected-1)
                MOUSE_BUTTON_LEFT:
                    if not confirming and BACK.has_point(pos):
                        _back()
                    elif ACTION.has_point(pos):
                        _accept()
                    elif not confirming:
                        for i in range(first,mini(first+VISIBLE_ROWS,rows.size())):
                            if _slot(i).has_point(pos):
                                _select(i)
                                _accept()
                                return
        elif event is InputEventMouseMotion and not confirming:
            for i in range(first,mini(first+VISIBLE_ROWS,rows.size())):
                if i != selected and _slot(i).has_point(pos):
                    _select(i)
        return
    var op := ""
    if event is InputEventKey and event.pressed and not event.echo:
        op = Nav.KEYS.get(event.keycode,"")
    elif event is InputEventJoypadButton and event.pressed:
        op = Nav.PAD.get(event.button_index,"")
    elif event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_Y:
        if absf(event.axis_value) < 0.4:
            stick = false
        elif not stick and absf(event.axis_value) > 0.6:
            stick = true
            op = "down" if event.axis_value > 0 else "up"
    match op:
        "up","left": _select(selected-1)
        "down","right": _select(selected+1)
        "accept": _accept()
        "back": _back()


func _text(value: String, x: int, y: int, width: int, px: int, color: Color,
        align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
    while px > 14 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > width:
        px -= 1
    draw_string(font,Vector2(x,y),value,align,width,px,color)


func _box(rect: Rect2, fill: Color, edge: Color) -> void:
    draw_rect(rect,fill)
    draw_rect(rect,edge,false,2)


func _weapons(d: Dictionary, x: int, accent: Color) -> void:
    _box(Rect2(x,135,414,202),Hub.INK,Hub.BORDER)
    _text(d.family+"　"+d.role,x+18,173,258,25,accent)
    _text("上级" if d.advanced else "基础",x+306,171,88,18,Hub.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
    _text(("借用 " if d.loan else "")+d.weapon,x+18,206,180,19,Hub.PALE)
    _text("%s　%d / 150" % [d.mastery,d.mastery_points],x+196,206,198,18,Hub.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
    var y := 243
    for kind: String in d.weapons:
        var w: Dictionary = d.weapons[kind]
        _text(Careers.Weapons.KINDS.find_key(kind),x+18,y,32,19,Hub.PALE)
        _text("%s / %s" % [w.rank,w.cap],x+60,y,100,18,accent)
        if w.cap != "专用":
            draw_rect(Rect2(x+165,y-13,151,9),Color("#364759"))
            draw_rect(Rect2(x+165,y-13,roundi(151.0*w.points/600.0),9),accent)
            _text(str(w.points),x+318,y,76,18,Hub.PALE,HORIZONTAL_ALIGNMENT_RIGHT)
        y += 35


func _stats(target: Dictionary) -> void:
    _box(Rect2(36,353,846,263),Hub.INK,Hub.BORDER)
    var labels := ["属性","当前","转职后","上限","成长 %","转职后 %"]
    for j in labels.size():
        _text(labels[j],54,390+j*40,100,18,Hub.SOFT)
    for i in Careers.LABELS.size():
        var x := 160+i*79
        var values := [Careers.LABELS[i],current.attributes[i],target.attributes[i],current.caps[i],
            current.rates[i] if i<8 else "—",target.rates[i] if i<8 else "—"]
        for j in values.size():
            var color := Hub.GOLD if j == 0 else Hub.PALE
            if j == 3:
                color = Hub.SOFT
            elif j in [2,5] and values[j] != values[j-1]:
                color = Hub.SEA if values[j] > values[j-1] else RED
            _text(str(values[j]),x,390+j*40,78,20,color,HORIZONTAL_ALIGNMENT_CENTER)


func _draw() -> void:
    draw_rect(Rect2(0,0,1280,720),Color("#0c1524"))
    draw_rect(Rect2(0,0,1280,76),Hub.INK)
    draw_rect(Rect2(0,75,1280,2),Hub.BORDER)
    _text("灰 烬 王 冠",36,49,184,26,Hub.GOLD)
    _text("军团整备    /    职业与成长",242,48,360,21,Hub.PALE)
    _text("%s　Lv.%d　　第 %d 章出征前" % [unit.get("name",""),unit.get("level",1),chapter],
        610,48,632,21,Hub.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
    if not confirming:
        _box(BACK,Hub.INK,Hub.BORDER)
        _text("返回营地",1070,681,172,19,Hub.PALE,HORIZONTAL_ALIGNMENT_CENTER)
    var pairs := [["back","取消" if confirming else "返回"]]
    if not rows.is_empty():
        if rows[selected].reason == "":
            pairs.push_front(["accept","确认" if confirming else "选择"])
        if not confirming:
            pairs.append_array([["up","上一项"],["down","下一项"]])
    Prompts.footer(self,font,pairs,Vector2(538,660),1004.0)
    if current.is_empty():
        _text("此成员没有可用的职业资料。",36,118,700,22,Hub.SOFT)
        return
    var row: Dictionary = rows[selected] if not rows.is_empty() else {}
    var target: Dictionary = row.get("preview",current)
    _text("当前职业",36,117,150,22,Hub.GOLD)
    _text("熟练等级 / 上限　·　累计点数",164,116,285,17,Hub.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
    _text("转职预览",468,117,150,22,Hub.SEA)
    if target.provisional_growth or current.provisional_growth:
        _text("未定职业修正按个人成长计",600,116,282,17,Hub.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
    _weapons(current,36,Hub.GOLD)
    _weapons(target,468,Hub.SEA)
    _stats(target)
    _text("职业路线",898,117,230,22,Hub.GOLD)
    if row.is_empty():
        _text("暂无可选路线",898,175,344,21,Hub.SOFT)
    else:
        _text("%d / %d" % [selected+1,rows.size()],1140,116,102,18,Hub.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
        for i in range(first,mini(first+VISIBLE_ROWS,rows.size())):
            var rect := _slot(i)
            var y := int(rect.position.y)+29
            _box(rect,SELECT if i==selected else Hub.INK,Hub.GOLD if i==selected else Hub.INK)
            _text(rows[i].id,916,y,180,20,Hub.PALE)
            var promote: bool = rows[i].preview.advanced and not current.advanced
            _text("晋升 Lv.10" if promote else "同阶横转",1100,y,124,17,
                Hub.SEA if rows[i].reason == "" else Hub.SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
        _text("%s × 1　　持有 %d" % [row.certificate,row.count],898,499,344,20,Hub.GOLD)
        _text(row.reason if row.reason != "" else ("确认后立即消耗材料" if confirming else "已满足转职条件"),
            898,535,344,19,RED if row.reason != "" else Hub.SEA)
        _box(ACTION,SELECT if row.reason == "" else Hub.INK,Hub.GOLD if confirming else Hub.BORDER)
        var action: String = ("确认转为" if confirming else "选择")+row.id
        _text(action if row.reason == "" else "暂不可转职",898,597,344,21,Hub.PALE,HORIZONTAL_ALIGNMENT_CENTER)
    var hint := ""
    if not row.is_empty() and not row.returned.is_empty():
        hint = "归库："+"、".join(row.returned)
    _text(note if note != "" else hint,36,703,1004,19,Hub.SEA if note != "" else Hub.SOFT)
