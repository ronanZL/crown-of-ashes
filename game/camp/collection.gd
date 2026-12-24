extends Control

const Prompts = preload("res://ui/prompts.gd")

signal closed()

const Ledger = preload("res://camp/ledger.gd")
const Catalog = Ledger.Catalog
const Gear = Ledger.Gear
const Nav = preload("res://ui/navigation.gd")
const GOLD := Color("#f2c678")
const PALE := Color("#ffefd0")
const SEA := Color("#83e1cc")
const SOFT := Color("#afc7d3")
const INK := Color("#111e30")
const BORDER := Color("#886d4e")
const SELECT := Color("#244657")
const RED := Color("#ffad90")
const PAGE := 9
const PREV := Rect2(290,572,114,43)
const NEXT := Rect2(526,572,114,43)
const MEMBER := Rect2(688,351,534,49)
const BUY := Rect2(687,552,536,54)
const BACK := Rect2(1090,650,155,48)

var ledger: Ledger
var font := SystemFont.new()
var groups := {}
var category := 0
var selected := 0
var member := 0
var confirming := false
var note := ""
var stick := Vector2.ZERO


func _init() -> void:
    size = Vector2(1280,720)
    font.font_names = PackedStringArray(["Microsoft YaHei","微软雅黑"])
    hide()


func _ready() -> void:
    get_window().focus_exited.connect(_release)
    Input.joy_connection_changed.connect(func(_id: int, _connected: bool) -> void: _release())
    visibility_changed.connect(_release)


func _release() -> void:
    stick = Vector2.ZERO
    confirming = false
    set_process_input(is_visible_in_tree())
    queue_redraw()


func open(data: Ledger, id: int, caravan: bool) -> void:
    ledger = data
    ledger.record_collection()
    groups.clear()
    for kind: String in Catalog.CATEGORIES:
        groups[kind] = []
    groups.caravan = []
    for key: String in ledger.goods:
        groups[Catalog.category(key,ledger.goods[key])].append(key)
        if Catalog.requirement(key) > 0:
            groups.caravan.append(key)
    member = maxi(0,ledger.camp.order.find(id))
    category = groups.size()-1 if caravan else 0
    selected = 0
    note = ""
    show()
    queue_redraw()


func entries() -> Array:
    return groups[groups.keys()[category]]


func _page() -> int:
    return floori(float(selected)/PAGE)


func _change_page(step: int) -> void:
    var total := ceili(float(entries().size())/PAGE)
    selected = wrapi(_page()+step,0,total)*PAGE


func _buy() -> void:
    var key: String = entries()[selected]
    if confirming:
        confirming = false
        note = "已购入%s，送至物资车。" % ledger.goods[key][0] if ledger.trade(key,true) else "购买失败，请检查金币与库存。"
    elif ledger.available(key) != 0 and ledger.camp.gold >= ledger.price(key):
        confirming = true
    else:
        note = ledger.locked(key)
        if note == "":
            note = "本期已售罄。" if ledger.available(key) == 0 else "金币不足。"


func _operate(op: String) -> void:
    if op == "back":
        if confirming:
            _release()
        else:
            hide()
            closed.emit()
        return
    if confirming and op != "accept":
        return
    note = ""
    match op:
        "left","right":
            category = wrapi(category+(-1 if op=="left" else 1),0,groups.size())
            selected = 0
        "up","down": selected = wrapi(selected+(-1 if op=="up" else 1),0,entries().size())
        "prev","next": _change_page(-1 if op=="prev" else 1)
        "panel","threat":
            if not ledger.camp.order.is_empty():
                member = (member+1)%ledger.camp.order.size()
        "accept": _buy()
    queue_redraw()


func _tab(i: int) -> Rect2:
    return Rect2(34,95+i*35,229,33)


func _slot(i: int) -> Rect2:
    return Rect2(290,96+i*52,350,48)


func _click(pos: Vector2) -> void:
    if not confirming and BACK.has_point(pos):
        _operate("back")
    elif BUY.has_point(pos):
        _operate("accept")
    elif not confirming:
        if MEMBER.has_point(pos):
            _operate("panel")
        elif PREV.has_point(pos) or NEXT.has_point(pos):
            _operate("prev" if PREV.has_point(pos) else "next")
        else:
            for i in groups.size():
                if _tab(i).has_point(pos):
                    category = i
                    selected = 0
            for i in PAGE:
                var index := i+_page()*PAGE
                if _slot(i).has_point(pos) and index < entries().size():
                    selected = index
            note = ""
            queue_redraw()


func _input(event: InputEvent) -> void:
    if not is_visible_in_tree():
        return
    get_viewport().set_input_as_handled()
    var op := ""
    if event is InputEventMouseButton and event.pressed:
        match event.button_index:
            MOUSE_BUTTON_LEFT: _click(get_global_transform_with_canvas().affine_inverse()*event.position)
            MOUSE_BUTTON_RIGHT: op = "back"
            MOUSE_BUTTON_WHEEL_UP: op = "prev"
            MOUSE_BUTTON_WHEEL_DOWN: op = "next"
    elif event is InputEventKey and event.pressed:
        op = {KEY_Q:"prev",KEY_E:"next",KEY_PAGEUP:"prev",KEY_PAGEDOWN:"next"}.get(
            event.keycode,Nav.KEYS.get(event.keycode,""))
        if event.echo and op not in Nav.DIR:
            return
    elif event is InputEventJoypadButton and event.pressed:
        op = Nav.PAD.get(event.button_index,"")
    elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
        var old := stick.length()
        stick[event.axis] = event.axis_value
        if old < 0.65 and stick.length() >= 0.65:
            op = ("right" if stick.x>0 else "left") if absf(stick.x)>absf(stick.y) else ("down" if stick.y>0 else "up")
    if op != "":
        _operate(op)


# 在副本上走与换装相同的属性撤销、重算与资格逻辑，包含现有防具负重。
static func preview(u: Dictionary, key: String, item: Array) -> Array:
    var kind := Catalog.category(key,item)
    var next := u.duplicate(true)
    var reason := ""
    var fields := ["mov","str","mag","skl","spd","luck","def","res","con","wt"]
    if item.size() > 3:
        var w := Gear.build(key,item)
        reason = Gear.reason(u,w)
        Gear.wield(next,w)
        fields = ["mt","hit","crit","wt"]
    elif kind in Gear.SLOTS:
        if not Gear.can_wear(u,key):
            reason = "职业不符"
        elif u[kind] == key:
            reason = "已装备"
        next[kind] = key
        Gear.apply(next)
    elif kind == "rune":
        if u.get("loan",false) or u.item_key == "loan":
            return ["借用武器不可镶嵌",""]
        if u.rune != "":
            return ["须先拆下当前符文","拆卸费用 150 金"]
        return ["铁匠铺镶嵌，每把武器限一枚",Catalog.summary(key,item)]
    elif kind == "book":
        var school := key.trim_suffix("_text") if key.ends_with("_text") else Gear.Weapons.school(u.role,u.kind)
        if school not in Gear.Weapons.allowed(u.role) or not u.proficiency.has(school):
            return ["职业不符",""]
        var gain := 20 if key.ends_with("_text") else (10 if key=="book" else 40)
        var before: int = u.proficiency[school]
        return ["已达上限" if before >= 600 else "可研读", "%s熟练　%d → %d" % [
            Gear.Weapons.KINDS.find_key(school),before,mini(600,before+gain)]]
    else:
        return ["职业与成长页面使用" if key in ["promotion","transfer"] else "可装入行囊",Catalog.summary(key,item)]
    var changes := PackedStringArray()
    for stat: String in fields:
        if u[stat] != next[stat]:
            changes.append("%s %d→%d" % [Catalog.STAT[stat],u[stat],next[stat]])
    return [reason if reason != "" else "可装备", "属性不变" if changes.is_empty() else "　".join(changes)]


func _text(s: String,x: int,y: int,w: int,px: int,color: Color,align: HorizontalAlignment=HORIZONTAL_ALIGNMENT_LEFT) -> void:
    while px>14 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>w:
        px -= 1
    draw_string(font,Vector2(x,y),s,align,w,px,color)


func _button(rect: Rect2,title: String,active: bool=false) -> void:
    draw_rect(rect,SELECT if active else INK)
    draw_rect(rect,GOLD if active else BORDER,false,2)
    _text(title,int(rect.position.x),int(rect.get_center().y)+7,int(rect.size.x),19,GOLD if active else PALE,HORIZONTAL_ALIGNMENT_CENTER)


func _details(key: String) -> void:
    var item: Array = ledger.goods[key]
    var kind := Catalog.category(key,item)
    var c := ledger.camp
    var owned: bool = c.collection.has(key)
    var stock := ledger.available(key)
    draw_rect(Rect2(664,95,581,526),INK)
    draw_rect(Rect2(664,95,581,526),BORDER,false,2)
    _text(item[0],689,142,350,29,GOLD)
    _text("已收藏" if owned else "未收藏",1080,140,140,20,SEA if owned else SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
    var title: String = Catalog.CATEGORIES[kind]
    if item.size()>3:
        title += "　·　"+("魔力对魔防" if item[3]=="magic" or key in Catalog.ARCANE else "力量对防御")
        if Catalog.SCHOOLS.has(key):
            title += "　·　"+str(Catalog.SCHOOL_NAMES[Catalog.SCHOOLS[key]])+"系限定"
    elif kind=="mount":
        for family: String in Catalog.FAMILIES:
            if key in Catalog.FAMILIES[family]:
                title += "　·　"+family+("　·　飞行" if key in Catalog.AIR else "　·　地面")
    elif key in Catalog.HEAVY:
        title += "　·　重甲限定"
    elif key in Catalog.ROBES:
        title += "　·　施法或飞行职业"
    _text(title,689,182,533,20,SEA)
    _text(Catalog.summary(key,item),689,222,533,19,PALE)
    draw_rect(Rect2(688,244,532,1),BORDER)
    var source := Catalog.source(key,item)
    source += "　·　第 %d 章后" % item[2] if item[2]>0 else "　·　开局"
    if item.size()>3 and key in Catalog.REFORGE.get(kind,[]):
        source += "　·　铁%s +3 可改锻" % Catalog.KINDS[kind]
    if Catalog.requirement(key)>0:
        source += "　·　收藏 %d 种" % Catalog.requirement(key)
    if key == ledger.featured:
        source += "　·　本期减 100 金"
    _text(source,689,282,533,19,GOLD)
    var supply := "常备" if stock<0 else "本期剩余 %d" % stock
    if ledger.locked(key)!="":
        supply = ledger.locked(key)
    _text("单价 %d 金　　库存 %d　　%s" % [ledger.price(key),c.inventory.get(key,0),supply],689,321,533,19,SOFT)
    if not c.order.is_empty():
        var u: Dictionary = ledger.members[c.order[member]]
        _button(MEMBER,"%s　·　%s　　 切换成员" % [u.name,u.role])
        var info := preview(u,key,item)
        _text(info[0],689,444,533,21,RED if str(info[0]).begins_with("需") or info[0]=="职业不符" else SEA)
        _text(info[1],689,485,533,19,PALE)
        if item.size()>3:
            _text("现用　%s +%d　　射程 %d–%d　　%s" % [u.weapon,u.forge,u.min_range,
                u.max_range,"魔力对魔防" if u.magic else "力量对防御"],689,527,533,17,SOFT)
    var action := "购入一件　·　%d 金" % ledger.price(key)
    if stock == 0:
        action = "尚未解锁" if ledger.locked(key)!="" else "本期售罄"
    elif ledger.price(key)>c.gold:
        action = "金币不足"
    _button(BUY,"确认购买"+str(item[0])+"？" if confirming else action,confirming)


func _draw() -> void:
    if groups.is_empty():
        return
    var c := ledger.camp
    draw_rect(Rect2(0,0,1280,720),Color("#0c1524"))
    draw_rect(Rect2(0,0,1280,76),INK)
    draw_rect(Rect2(0,75,1280,2),BORDER)
    _text("军团收藏图鉴",34,49,240,28,GOLD)
    _text("已收集　%d / %d" % [c.collection.size(),ledger.goods.size()],290,48,340,22,SEA)
    _text("第 %d 章后　　金币 %d" % [ledger.cleared,c.gold],680,48,560,21,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
    for i in groups.size():
        var rect := _tab(i)
        var group: String = groups.keys()[i]
        var count := 0
        for key: String in groups[group]:
            count += int(c.collection.has(key))
        if i==category:
            draw_rect(rect,SELECT)
            draw_rect(Rect2(34,rect.position.y,4,33),GOLD)
        _text(Catalog.CATEGORIES.get(group,"远行商队"),48,int(rect.position.y)+23,122,18,GOLD if i==category else PALE)
        _text("%d / %d" % [count,groups[group].size()],168,int(rect.position.y)+23,86,17,SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
    var items := entries()
    for i in PAGE:
        var index := _page()*PAGE+i
        if index>=items.size():
            break
        var key: String = items[index]
        var rect := _slot(i)
        var active := index==selected
        draw_rect(rect,SELECT if active else INK)
        if active:
            draw_rect(rect,GOLD,false,2)
        _text(ledger.goods[key][0],306,int(rect.position.y)+31,200,21,GOLD if active else PALE)
        var status := "已收藏" if c.collection.has(key) else ("未解锁" if ledger.locked(key)!="" else "可购入")
        _text(status,510,int(rect.position.y)+31,112,17,SEA if c.collection.has(key) else SOFT,HORIZONTAL_ALIGNMENT_RIGHT)
    _button(PREV,"上一页")
    _button(NEXT,"下一页")
    _text("%d / %d" % [_page()+1,ceili(float(items.size())/PAGE)],404,601,122,19,SOFT,HORIZONTAL_ALIGNMENT_CENTER)
    _details(items[selected])
    draw_rect(Rect2(34,634,1210,1),BORDER)
    var pairs := [["accept","确认购买" if confirming else "购买"],["back","取消" if confirming else "返回"]]
    if not confirming:
        if not c.order.is_empty():
            var host := get_parent().get_parent()
            var hud: Variant = host.get("hud") if host else null
            pairs.append(["panel" if hud != null and hud.controls == "keys" else "threat","切换成员"])
        pairs.append_array([["prev","上一页"],["next","下一页"],["left","上类"],["right","下类"],
            ["up","上一项"],["down","下一项"]])
    Prompts.footer(self,font,pairs,Vector2(551,661),1034.0)
    _text(note if note!="" else "购入后送至军团仓库。售出物品仍保留收藏记录。",34,702,1010,17,SEA)
    if not confirming:
        _button(BACK,"返回")
