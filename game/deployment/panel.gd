extends Control

signal closed(note: String)

const Layout = preload("res://deployment/layout.gd")
const Catalog = preload("res://camp/catalog.gd")
const GOLD := Color("#f4cf83")
const INK := Color("#101c2b")
const PALE := Color("#e4edf1")
const MUTED := Color("#a7bcc9")
const AQUA := Color("#75dece")
const RED := Color("#ff9888")
const BUTTONS := ["存为常用","读取常用","恢复原位","确认部署","返回整备"]
const COUNT := 6
const COLORS := {".":"49564e","=":"887459","f":"245345","r":"29506a","b":"ab8858","#":"222939"}

var font := SystemFont.new()
var layout: Layout
var camp: Dictionary
var title := ""
var location := ""
var goal := ""
var markers: Dictionary
var enemies: Array[Dictionary] = []
var enemy := false
var cursor := 0
var button := -1
var picked := -1
var stick := false
var note := ""
var tile := 0
var origin := Vector2.ZERO


# 新开主线调用。所有校验完成后才提交坐标，不接触战役状态和章节模板。
static func apply(run, army: Array) -> void:
    var plan: Variant = run.company.camp.get("deployment")
    if not plan is Dictionary or not plan.get("map") is Dictionary or plan.map.get("chapter") != run.chapter:
        return
    if run.chapter < 1 or run.chapter > 19 or not run.mission.is_empty():
        return
    var board := Layout.new()
    board.setup(run,army)
    if board.restore(plan):
        for i in board.order.size():
            var u: Dictionary = board.allies[board.order[i]]
            if u.pos != board.cells[i]:
                u.pos = board.cells[i]
                # 七塔的支援、失守与药站判定使用所属战区，随出击格一起移交。
                if run.chapter == 18 and run.route() == "S" and u.has("tower_zone"):
                    u.tower_zone = floori(board.cells[i].y/6.0)


func _init() -> void:
    size = Vector2(1280,720)
    font.font_names = PackedStringArray(["Microsoft YaHei","微软雅黑"])
    hide()
    set_process_input(false)


func _ready() -> void:
    set_process_input(visible)


func open(game) -> void:
    var source = game.campaign
    if not source.at_camp or source.chapter < 0 or source.chapter >= 19 or not source.mission.is_empty():
        closed.emit("当前没有可预览的主线战役")
        return
    # 动态构造同类战役，避免 run.gd 反向 preload 时形成依赖环。
    var clone = source.get_script().new()
    var rng := RandomNumberGenerator.new()
    clone.apply(source.snapshot(game.army,game.turn,game.rng.state).duplicate(true),rng)
    clone.company.camp.erase("deployment")
    var army: Array = clone.begin(source.chapter+1,[],rng)
    camp = source.company.camp
    layout = Layout.new()
    layout.setup(clone,army)
    note = layout.reason
    if note == "" and camp.get("deployment") is Dictionary and camp.deployment.get("map") is Dictionary \
            and camp.deployment.map.get("chapter") == clone.chapter:
        if layout.restore(camp.deployment):
            note = "已载入本章部署"
        else:
            note = "地图或出击名单已变，沿用章节原位"
    title = clone.data.title
    location = clone.data.get("location","")
    goal = clone.data.objective
    markers = clone.markers()
    enemies.clear()
    for u: Dictionary in army:
        if u.team == 1 and u.hp > 0 and not u.get("hidden",false) and u.get("visible",true):
            enemies.append(u)
    tile = mini(floori(660.0 / layout.rows[0].length()),floori(450.0 / layout.rows.size()))
    origin = Vector2(363,333) - Vector2(layout.rows[0].length(),layout.rows.size())*tile/2
    enemy = false
    cursor = 0
    picked = -1
    button = -1
    stick = false
    show()
    set_process_input(true)
    queue_redraw()


func _close(message: String) -> void:
    hide()
    set_process_input(false)
    closed.emit(message)


func _action(index: int) -> void:
    if index == 4:
        _close("已返回整备，可调整装备、特技与行囊")
        return
    if layout.reason != "":
        note = layout.reason
        return
    picked = -1
    enemy = false
    cursor = 0
    match index:
        0:
            var ids: Array[int] = []
            for id: int in layout.order:
                if id not in layout.locked:
                    ids.append(id)
            camp.deployment_preset = ids
            note = "已保存常用编队 · 确认部署后本章生效"
        1:
            note = "已按共同人选排位 · 请确认部署" if layout.recall(camp.get("deployment_preset")) else "无可用编队或共同自由位不足"
        2:
            layout.order.assign(layout.original)
            note = "已恢复原位 · 请确认部署"
        3:
            if layout.accepts(layout.order):
                camp.deployment = {"map":layout.identity.duplicate(true),"ids":layout.order.duplicate()}
                _close("本章部署已确认 · 名单或地图改变后需重新部署")


func _count() -> int:
    return enemies.size() if enemy else layout.order.size()


func _tab(foes: bool) -> void:
    enemy = foes
    cursor = 0
    picked = -1
    button = -1
    note = "仅列出开战时已知敌军" if enemy else layout.reason


func _select() -> void:
    if button >= 0:
        _action(button)
    elif enemy or _count() == 0:
        return
    elif layout.reason != "":
        note = layout.reason
    elif layout.order[cursor] in layout.locked:
        note = "剧情固定位置，无法交换"
    elif picked == cursor:
        picked = -1
        note = ""
    elif picked < 0:
        picked = cursor
        note = "选中 %s · 再选一名自由位同伴" % layout.allies[layout.order[cursor]].name
    elif layout.exchange(picked,cursor):
        picked = -1
        note = "已交换位置 · 确认部署后生效"
    else:
        note = "目标地形无法通行"


func _button_box(i: int) -> Rect2:
    return Rect2(30+246*i,607,234,54)


func _row_box(i: int) -> Rect2:
    return Rect2(730,165+i*51,516,48)


func _page() -> int:
    return floori(float(cursor)/COUNT)*COUNT


func _point(p: Vector2) -> void:
    for i in BUTTONS.size():
        if _button_box(i).has_point(p):
            _action(i)
            return
    if Rect2(730,106,516,52).has_point(p):
        _tab(p.x >= 988)
        return
    if _count() > COUNT and (Rect2(730,478,150,46).has_point(p) or Rect2(1096,478,150,46).has_point(p)):
        _flip(-1 if p.x < 988 else 1)
        return
    for i in mini(COUNT,_count()-_page()):
        if _row_box(i).has_point(p):
            button = -1
            cursor = _page()+i
            _select()
            return
    var cell := Vector2i(((p-origin)/tile).floor())
    if cell in layout.cells:
        if enemy:
            _tab(false)
        cursor = layout.cells.find(cell)
        button = -1
        _select()
        return
    for i in enemies.size():
        if enemies[i].pos == cell:
            _tab(true)
            cursor = i
            return
    if markers.has(cell):
        note = "据点 · " + str(markers[cell])


func _flip(step: int) -> void:
    button = -1
    if _count():
        cursor = posmod(floori(float(cursor)/COUNT)+step,ceili(float(_count())/COUNT))*COUNT


func _move(dx: int, dy: int) -> void:
    if button >= 0:
        button = posmod(button+dx,BUTTONS.size())
        if dy != 0:
            button = -1
            cursor = maxi(0,_count()-1) if dy < 0 else 0
    elif dx != 0:
        _tab(not enemy)
    elif cursor+dy < 0 or cursor+dy >= _count():
        button = 3 if layout.reason == "" and not enemy else 4
    else:
        cursor += dy


func _input(event: InputEvent) -> void:
    if not is_visible_in_tree():
        return
    get_viewport().set_input_as_handled()
    if event is InputEventScreenTouch and event.pressed and event.index == 0:
        _point(event.position)
    elif event is InputEventMouseButton and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION:
        match event.button_index:
            MOUSE_BUTTON_LEFT: _point(event.position)
            MOUSE_BUTTON_WHEEL_UP: _flip(-1)
            MOUSE_BUTTON_WHEEL_DOWN: _flip(1)
    elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
        if absf(event.axis_value) < 0.3:
            stick = false
        elif not stick and absf(event.axis_value) > 0.65:
            stick = true
            var d := signi(roundi(event.axis_value))
            if event.axis == JOY_AXIS_LEFT_X:
                _move(d,0)
            else:
                _move(0,d)
    elif event.is_pressed() and (event is InputEventKey or event is InputEventJoypadButton):
        var key: int = event.keycode if event is InputEventKey else -1
        var pad: int = event.button_index if event is InputEventJoypadButton else -1
        if key in [KEY_W,KEY_UP] or pad == JOY_BUTTON_DPAD_UP:
            _move(0,-1)
        elif key in [KEY_S,KEY_DOWN] or pad == JOY_BUTTON_DPAD_DOWN:
            _move(0,1)
        elif key in [KEY_A,KEY_LEFT] or pad == JOY_BUTTON_DPAD_LEFT:
            _move(-1,0)
        elif key in [KEY_D,KEY_RIGHT] or pad == JOY_BUTTON_DPAD_RIGHT:
            _move(1,0)
        elif event.is_echo():
            return
        elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] or pad == JOY_BUTTON_A:
            _select()
        elif key == KEY_ESCAPE or pad == JOY_BUTTON_B:
            if picked >= 0:
                picked = -1
                note = ""
            else:
                _action(4)
        elif key == KEY_TAB or pad == JOY_BUTTON_START:
            button = -1 if button >= 0 else 3
        elif key == KEY_Q or pad == JOY_BUTTON_LEFT_SHOULDER:
            _flip(-1)
        elif key == KEY_E or pad == JOY_BUTTON_RIGHT_SHOULDER:
            _flip(1)
    else:
        return
    queue_redraw()


func _text(p: Vector2, s: String, width: float, color := PALE, px := 19, center := false) -> void:
    while px > 13 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > width:
        px -= 1
    draw_string(font,p,s,HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT,width,px,color)


func _box(rect: Rect2, s: String, active: bool, color: Color) -> void:
    draw_rect(rect,color if active else Color("#203447"))
    _text(rect.position+Vector2(0,rect.size.y/2+7),s,rect.size.x,INK if active else color,20,true)


func _map() -> void:
    for y in layout.rows.size():
        for x in layout.rows[y].length():
            var pos := Vector2i(x,y)
            var rect := Rect2(origin+Vector2(pos)*tile,Vector2.ONE*(tile-1))
            var terrain: String = layout.rows[y][x]
            draw_rect(rect,Color(COLORS.get(terrain,"49564e")))
            var c := rect.get_center()
            if terrain == "f":
                draw_colored_polygon(PackedVector2Array([c+Vector2(0,-7),c+Vector2(7,5),c+Vector2(-7,5)]),Color("#54826a"))
            elif terrain == "r":
                draw_line(c-Vector2(6,0),c+Vector2(6,0),Color("#5886a5"),2)
            if markers.has(pos):
                draw_rect(rect,GOLD,false,2)
                _text(rect.position+Vector2(0,tile*0.71),str(markers[pos]).left(1),tile,GOLD,16,true)
    for foes: bool in [true,false]:
        var n := enemies.size() if foes else layout.order.size()
        for i in n:
            var cell: Vector2i = enemies[i].pos if foes else layout.cells[i]
            var c := origin+(Vector2(cell)+Vector2.ONE*0.5)*tile
            var fixed: bool = not foes and (layout.order[i] in layout.locked or layout.reason != "")
            var color := RED if foes else (GOLD if fixed else AQUA)
            var radius := tile*0.41
            draw_circle(c,radius+1,INK)
            draw_circle(c,radius,color)
            _text(c+Vector2(-tile*0.5,5),str(i+1),tile,INK,mini(16,tile-7),true)
            if (enemy == foes and cursor == i) or (not foes and picked == i):
                draw_rect(Rect2(c-Vector2.ONE*tile/2,Vector2.ONE*tile),GOLD if picked == i and not foes else Color.WHITE,false,3)


func _draw() -> void:
    if not layout:
        return
    draw_rect(Rect2(Vector2.ZERO,size),INK)
    _text(Vector2(30,44),"战前部署",150,GOLD,28)
    _text(Vector2(192,44),title,700,PALE,25)
    var detail := "%s　%d × %d" % [location,layout.rows[0].length(),layout.rows.size()]
    draw_string(font,Vector2(916,42),detail,HORIZONTAL_ALIGNMENT_RIGHT,330,18,MUTED)
    draw_line(Vector2(30,56),Vector2(1246,56),Color("#455466"),1)
    _text(Vector2(30,83),"目标　"+goal,1210,PALE,20)
    draw_rect(Rect2(24,105,678,456),Color("#0a1420"))
    _map()
    _text(Vector2(35,588),"● 自由位",104,AQUA)
    _text(Vector2(150,588),"● 固定位",106,GOLD)
    _text(Vector2(266,588),"● 敌军",95,RED)
    _text(Vector2(370,588),"□ 据点　▲ 森林　─ 水域",322,MUTED)
    _box(Rect2(730,106,256,52),"我方出击   %d" % layout.order.size(),not enemy,AQUA)
    _box(Rect2(990,106,256,52),"已知敌军   %d" % enemies.size(),enemy,RED)
    for i in mini(COUNT,_count()-_page()):
        var j := i+_page()
        var u: Dictionary = enemies[j] if enemy else layout.allies[layout.order[j]]
        var box := _row_box(i)
        var color := RED if enemy else (GOLD if u.id in layout.locked or layout.reason != "" else AQUA)
        draw_rect(box,Color("#304c5a") if j == cursor else Color("#192b3d"))
        if (j == cursor and button < 0) or picked == j:
            draw_rect(box,GOLD if picked == j else PALE,false,2)
        var p := box.position+Vector2(11,31)
        _text(p,"%02d" % (j+1),28,color)
        _text(p+Vector2(39,0),u.name,150)
        _text(p+Vector2(198,0),"Lv.%d" % u.get("level",1),59,MUTED,17)
        _text(p+Vector2(263,0),u.get("weapon","无"),160,PALE,18)
        var label := "敌军" if enemy else ("固定" if color == GOLD else "自由")
        _text(p+Vector2(437,0),"选中" if j == picked else label,59,color,18)
    if _count() > COUNT:
        _box(Rect2(730,478,150,46),"‹  上页",false,MUTED)
        _box(Rect2(1096,478,150,46),"下页  ›",false,MUTED)
        _text(Vector2(880,508),"%d / %d" % [floori(float(cursor)/COUNT)+1,ceili(float(_count())/COUNT)],216,PALE,19,true)
    else:
        draw_line(Vector2(730,498),Vector2(1246,498),Color("#455466"),1)
    if _count():
        var u: Dictionary = enemies[cursor] if enemy else layout.allies[layout.order[cursor]]
        var gear := PackedStringArray([u.get("weapon","无")])
        if u.get("forge",0) > 0:
            gear[0] += " +%d" % u.forge
        for slot: String in ["armor","accessory","mount"]:
            var item: String = u.get(slot,"")
            if Catalog.WEAR.has(item):
                gear.append(Catalog.WEAR[item][0])
        _text(Vector2(730,552),"%s　%s" % [u.get("role","")," · ".join(gear)],516,GOLD)
        _text(Vector2(730,582),"威力 %d　命中 %d　射程 %d–%d　生命 %d　重量 %d" % [
            u.get("mt",0),u.get("hit",0),u.get("min_range",1),u.get("max_range",1),u.hp,u.get("wt",0)],516,MUTED)
    else:
        _text(Vector2(730,552),"暂无已知单位",500,MUTED)
    for i in BUTTONS.size():
        var color := GOLD if i == 3 else PALE
        if layout.reason != "" and i != 4:
            color = MUTED
        _box(_button_box(i),BUTTONS[i],button == i,color)
    _text(Vector2(30,697),note if note != "" else "依次选择两名自由位同伴交换位置",548,GOLD)
    _text(Vector2(589,697),"左右切队　上下选人",205,MUTED,17)
    preload("res://ui/prompts.gd").footer(self,font,[["accept","确认"],["panel","操作"],["back","返回"]],Vector2(1020,691),450)
