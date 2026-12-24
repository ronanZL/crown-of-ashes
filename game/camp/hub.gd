extends Control

signal command(key: String, unit_id: int)

const Ledger = preload("res://camp/ledger.gd")
const Atlas = preload("res://camp/atlas.gd")
const Nav = preload("res://ui/navigation.gd")
const GOLD := Color("#f2c678")
const PALE := Color("#ffefd0")
const SOFT := Color("#afc7d3")
const SEA := Color("#83e1cc")
const INK := Color("#111e30")
const BORDER := Color("#886d4e")
const NAMES := {"home":"行军营地", "world":"北境行路图", "party":"部署次序", "unit":"成员整备",
    "goods":"物资车", "shop":"市集商店", "smith":"铁匠铺", "walk":"营火散步", "meal":"食堂共餐",
    "train":"双人训练", "partner":"选择同伴", "journal":"军团纪事", "refuge":"难民营",
    "depart":"出征确认", "menu":"返回主菜单", "gear":"替换武器"}
const VISIBLE_ROWS := 9
var last_playable := 4
var ledger := Ledger.new()
var page := "home"
var rows: Array[Dictionary] = []
var selected := 0
var first_row := 0
var unit_id := 0
var history: Array = []
var activity := ""
var note := ""
var font := SystemFont.new()
var atlas: Texture2D
var stick := Vector2.ZERO
var held := ""
var delay := 0.0


func _init() -> void:
    size = Vector2(1280,720)
    texture_filter = TEXTURE_FILTER_NEAREST
    font.font_names = PackedStringArray(["Microsoft YaHei","微软雅黑"])
    hide()


func _ready() -> void:
    get_window().focus_exited.connect(release)
    Input.joy_connection_changed.connect(func(_id: int, _connected: bool) -> void: release())
    visibility_changed.connect(release)
    atlas = Atlas.new().build()


func open(cleared: int, members: Dictionary, camp: Dictionary, flags: Dictionary, make: Callable) -> void:
    ledger.start(cleared,members,camp,flags,make)
    history.clear()
    selected = 0
    page = "home"
    unit_id = 0 if camp.order.is_empty() else camp.order.front()
    note = ""
    if cleared == 3 and members.has(31):
        note = "莉蒂亚已归队。白羽飞马停在营门外。"
    release()
    show()
    refresh()


func row(label: String, key: String, hint: String = "", arg: Variant = null) -> void:
    rows.append({"label":label, "key":key, "hint":hint, "arg":arg})


func route() -> void:
    var chapter := ledger.cleared + 1
    var title: String = Ledger.TITLES[chapter] if chapter < Ledger.TITLES.size() else "下一章"
    var label := "第 %d 章　%s" % [chapter,title]
    if chapter <= last_playable:
        row(label, "depart", "查看出征目标，确认后前往下一章。")
    else:
        row(label, "", "修道院方向的主线尚未开放，可返回据点继续整备。")


func describe(u: Dictionary) -> String:
    return "%s　%s +%d　威力 %d　命中 %d　耐久 %d/%d" % [
        u.name,u.weapon,u.forge,u.mt,u.hit,u.durability,u.max_durability]


func refresh() -> void:
    rows.clear()
    var c := ledger.camp
    var party := ledger.members
    var u: Dictionary = party.get(unit_id,{})
    var stage := ledger.cleared
    match page:
        "home":
            if stage >= 4:
                row("北境行路图", "world", "在要塞、训练场、市集与主线之间自由往返。")
            else:
                route()
            if ledger.eligible(7):
                row("难民营　·　诺埃尔", "refuge", "有人在替孩子们誊抄课本。第四章是他最后的应征机会。")
            if not c.order.is_empty():
                row("编队与特技", "party", "调整部署优先次序、使用药品或选择特技。")
            row("物资车", "goods", "查看库存、补充基础药或出售物资。")
            if stage >= 4:
                row("铁匠铺", "smith", "修复武器或强化至 +2。")
                row("食堂", "meal", "两人共餐，支援 +5。每次消耗 1 整备点。")
            row("营火", "walk", "结伴散步，支援 +5。每次消耗 1 整备点。")
            row("军团纪事", "journal", "查阅各章经历、招募与活动记录。")
            row("保存进度", "save", "打开战役存档。")
            row("返回主菜单", "menu", "离开前请先保存进度。")
        "world":
            row("灰旗要塞　·　据点", "back", "返回据点，整备军团与武器。")
            row("林间训练场", "train", "两人武器熟练各 +5，支援 +5。低于参考等级者最多获 30 经验。")
            row("河畔市集", "shop", "购买常备物资和铁制武器，编队页可换装。")
            route()
        "party","smith","walk","train","meal","partner":
            for id: int in c.order:
                var member: Dictionary = party[id]
                var label := "%02d　%s　Lv.%d" % [c.order.find(id)+1,member.name,member.level]
                if page == "smith":
                    row(label, "service", describe(member), id)
                elif page == "party":
                    row(label, "unit", describe(member), id)
                elif page == "partner":
                    if id == unit_id:
                        continue
                    var why := ledger.reason(unit_id,id,activity)
                    var hint := "%s与%s　支援增量 %d　消耗 1 点，支援 +5" % [
                        u.name,member.name,c.bonds.get(ledger.pair_key(unit_id,id),0)]
                    if activity == "train":
                        hint = "武器熟练 %d / %d　各 +5　支援 +5　消耗 1 点" % [
                            u.proficiency[u.kind],member.proficiency[member.kind]]
                    row(label, "pair" if why == "" else "", hint if why == "" else why, id)
                else:
                    var hint := "选择%s的同伴，每对每项每期一次。" % member.name
                    if page == "train":
                        hint = "%s　熟练 %d　经验 %d/100　已训练 %d/2　选同伴后消耗 1 点" % [
                            member.weapon,member.proficiency[member.kind],member.xp,c.sessions.get(id,0)]
                    row(label, "partner", hint, id)
        "unit":
            var index: int = c.order.find(unit_id)
            if index > 0:
                row("部署顺序前移", "move", "与上一位成员交换次序。", -1)
            if index < c.order.size()-1:
                row("部署顺序后移", "move", "与下一位成员交换次序。", 1)
            row("配置特技", "skills", describe(u))
            if c.inventory.get("potion",0) > 0 and u.hp > 0 and u.hp < u.max_hp:
                row("使用基础药　×%d" % c.inventory.potion, "heal", "恢复 10 生命，最高至 %d。" % u.max_hp)
            if stage >= 4:
                row("替换武器", "gear", "使用同类铁制武器，原武器保留在个人行囊。")
        "gear":
            if c.inventory.get(u.kind,0) > 0 and Ledger.GOODS.has(u.kind):
                var item: Array = Ledger.GOODS[u.kind]
                row("装备%s　×%d" % [item[0],c.inventory[u.kind]], "swap", "威力 %d　命中 %d　重量 %d" % [item[3],item[4],item[5]], -1)
            for i in c.spares.size():
                var w: Dictionary = c.spares[i]
                if w.owner == unit_id:
                    row("换回%s +%d" % [w.weapon,w.forge], "swap", "威力 %d　命中 %d　耐久 %d/%d" % [w.mt,w.hit,w.durability,w.max_durability], i)
            if rows.is_empty():
                note = "没有可换的同类武器。"
        "service":
            var repair := ledger.cost(u,false)
            if repair > 0:
                row("修满耐久　%d 金" % repair, "repair", describe(u))
            else:
                row("耐久已满", "", describe(u))
            if u.forge < 2:
                row("强化 +%d　%d 金　%d 矿" % [u.forge+1,ledger.cost(u,true),u.forge+1],
                    "forge", "威力 +1" if u.forge == 0 else "命中 +5，当前耐久与上限各 +5")
            else:
                row("已达本阶段上限 +2", "", describe(u))
        "goods","shop":
            for key: String in Ledger.GOODS:
                var g: Array = Ledger.GOODS[key]
                var count: int = c.inventory.get(key,0)
                var price: int = ceili(g[1]*0.95) if 16 in c.order else g[1]
                if page == "shop" or key == "potion":
                    row("购入%s　%d 金　持有 %d" % [g[0],price,count], "buy", "每次购入一件，常备商品不限购。", key)
                if count > 0 and page == "goods" and stage >= g[2]:
                    row("售出%s　%d 金　持有 %d" % [g[0],floori(g[1]*0.4),count], "sell", "每次出售一件未使用的库存物资。", key)
        "journal":
            for i in range(mini(stage,Ledger.TITLES.size()-1),-1,-1):
                row("已完成　" + Ledger.TITLES[i], "", [
                    "王都失守，王子与近卫突围。","无旗的队伍穿过边村。","难民沿断桥南撤。",
                    "帝国北境的粮车穿过风雪。","八轮围攻后，要塞仍在军团手中。","修道院的调查告一段落。"][i])
            for i in c.journal.size():
                row(c.journal[-1-i], "", "军团行记　·　第 %d 条" % [c.journal.size()-i])
        "refuge":
            row("邀请诺埃尔加入", "join", "“这次，请让我把书里的东西用在真正的战场上。”")
        "depart":
            row("确认出征", "go", ["击退山贼，保护民居。","护送难民过桥。","帝国视角，护送粮车。当代编队留营。",
                "守住要塞八轮。诺埃尔最后可在此章应征。","深入修道院，营救囚犯。"][mini(stage,4)])
        "menu":
            row("确认返回主菜单", "quit", "未保存的进度将丢失。")
    if page != "home":
        row("返回", "back", "回到上一页。")
    selected = clampi(selected,0,rows.size()-1)
    first_row = maxi(0,selected-VISIBLE_ROWS+1)
    queue_redraw()


func back() -> void:
    note = ""
    if history.is_empty():
        enter("menu")
        return
    var previous: Array = history.pop_back()
    page = previous[0]
    selected = previous[1]
    if page == "party":
        selected = ledger.camp.order.find(unit_id)
    refresh()


func enter(target: String) -> void:
    history.append([page,selected])
    page = target
    selected = 0
    refresh()


func choose() -> void:
    var r: Dictionary = rows[selected]
    var c := ledger.camp
    note = ""
    match r.key:
        "": return
        "back":
            back()
            return
        "save","skills","go","quit":
            if r.key == "go" and ledger.cleared >= last_playable:
                return
            release()
            command.emit({"go":"depart","quit":"menu"}.get(r.key,r.key),unit_id)
            return
        "unit","service","partner":
            unit_id = r.arg
            activity = page
            enter(r.key)
            return
        "move":
            var index: int = c.order.find(unit_id)
            c.order.remove_at(index)
            c.order.insert(index+r.arg,unit_id)
            note = "已调整至第 %d 位" % [index+r.arg+1]
        "join":
            var ok := ledger.recruit(7)
            back()
            note = "诺埃尔加入军团。" if ok else "无法招募。"
        "buy","sell":
            note = "交易完成，库存已更新。" if ledger.trade(r.arg,r.key=="buy") else "金币或库存不足。"
        "heal":
            note = "已使用基础药。" if ledger.heal(unit_id) else "无法使用。"
        "swap":
            note = "已更换武器。" if ledger.swap_weapon(unit_id,r.arg) else "无法换装。"
        "repair","forge":
            note = "武器已更新。" if ledger.smith(unit_id,r.key=="forge") else "金币或矿石不足。"
        "pair":
            if ledger.activity(unit_id,r.arg,activity):
                note = "训练完成，双方武器熟练 +5，支援 +5。" if activity == "train" else "活动结束，两人支援 +5。"
        _:
            enter(r.key)
            return
    refresh()

func release() -> void:
    held = ""
    stick = Vector2.ZERO


func _process(delta: float) -> void:
    if not is_visible_in_tree() or held == "":
        return
    delay -= delta
    if delay <= 0:
        delay = 0.11
        step(held)


func step(op: String) -> void:
    selected = posmod(selected + (-1 if op in ["left","up"] else 1), rows.size())
    note = ""
    first_row = clampi(first_row,maxi(0,selected-VISIBLE_ROWS+1),selected)
    queue_redraw()


func slot(i: int) -> Rect2:
    return Rect2(864,136+(i-first_row)*54,380,48)


func marker(i: int) -> Rect2:
    var p: Vector2 = Vector2(Atlas.POINTS[i])*2 + Vector2(36,136)
    return Rect2(p-Vector2(74,68),Vector2(148,110))


func _input(event: InputEvent) -> void:
    if not is_visible_in_tree() or rows.is_empty():
        return
    if event is InputEventMouse:
        release()
        var click: bool = event is InputEventMouseButton and event.pressed
        var pos: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
        get_viewport().set_input_as_handled()
        if click and event.button_index == MOUSE_BUTTON_RIGHT:
            back()
            return
        if click and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            step("up" if event.button_index == MOUSE_BUTTON_WHEEL_UP else "down")
            return
        if not event is InputEventMouseMotion and not (click and event.button_index == MOUSE_BUTTON_LEFT):
            return
        for i in rows.size():
            var over := i >= first_row and i < first_row+VISIBLE_ROWS and slot(i).has_point(pos)
            if over or (page == "world" and i < 4 and marker(i).has_point(pos)):
                if selected != i:
                    selected = i
                    note = ""
                    queue_redraw()
                if click:
                    choose()
                return
        return
    var op := ""
    if event is InputEventKey:
        if event.echo or event.alt_pressed or event.ctrl_pressed or event.meta_pressed:
            return
        op = Nav.KEYS.get(event.keycode,"")
    elif event is InputEventJoypadButton:
        op = Nav.PAD.get(event.button_index,"")
    elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
        stick[event.axis] = event.axis_value
        if stick.length() <= 0.40:
            release()
        if stick.length() < 0.60:
            return
        if absf(stick.x) > absf(stick.y):
            op = "right" if stick.x > 0 else "left"
        else:
            op = "down" if stick.y > 0 else "up"
        if held == op:
            return
    if op == "":
        return
    get_viewport().set_input_as_handled()
    if not event is InputEventJoypadMotion and not event.pressed:
        if held == op:
            release()
        return
    held = op if Nav.DIR.has(op) else ""
    delay = 0.32
    if held != "":
        step(op)
    elif op == "accept":
        choose()
    elif op == "back":
        back()


func label(s: String, x: int, y: int, px: int, color: Color, width: int, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
    var points := px
    while points > 14 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x > width:
        points -= 1
    draw_string(font,Vector2(x,y),s,align,width,points,color)


func panel(rect: Rect2, bg: Color, edge: Color) -> void:
    draw_rect(rect,bg)
    draw_rect(rect,edge,false,2)


func _draw() -> void:
    if rows.is_empty():
        return
    var c := ledger.camp
    var current: Dictionary = rows[selected]
    draw_rect(Rect2(0,0,1280,720),Color("#0c1524"))
    draw_rect(Rect2(0,0,1280,76),INK)
    draw_rect(Rect2(0,75,1280,2),BORDER)
    label("灰 烬 王 冠",36,49,26,GOLD,184)
    label("军团整备    /    " + ("序章" if ledger.cleared == 0 else "第 %d 章" % ledger.cleared) + " 后",242,48,21,PALE,360)
    label("整备点  %d / 3       金币  %d       普通矿  %d" % [c.ap,c.gold,c.ore],650,48,22,GOLD,594,HORIZONTAL_ALIGNMENT_RIGHT)
    var title: String = NAMES.get(page,"武器工坊")
    label(title,36,118,27,PALE,264)
    var info := "当代军团　%d 人" % c.order.size()
    if page in ["unit","service","partner","gear"]:
        var u: Dictionary = ledger.members[unit_id]
        info = "%s　Lv.%d　生命 %d/%d　%s +%d" % [u.name,u.level,u.hp,u.max_hp,u.weapon,u.forge]
    label(info,285,116,19,SEA,551,HORIZONTAL_ALIGNMENT_RIGHT)
    label("选 择",865,116,20,GOLD,132)
    label("%02d  /  %02d" % [selected+1,rows.size()],1098,116,18,SOFT,144,HORIZONTAL_ALIGNMENT_RIGHT)
    panel(Rect2(33,133,806,482),INK,BORDER)
    draw_texture_rect(atlas,Rect2(36,136,800,476),false)
    if rows.size() > VISIBLE_ROWS:
        var height := 480.0 / rows.size()
        draw_rect(Rect2(1252,136,4,480),INK)
        draw_rect(Rect2(1252,136+first_row*height,4,VISIBLE_ROWS*height),GOLD)
    if page == "world":
        for i in 4:
            var rect := marker(i)
            var tag := Rect2(rect.position+Vector2(0,74),Vector2(148,36))
            panel(tag,INK,GOLD if i == selected else BORDER)
            label(["灰旗要塞","训练场","河畔市集","修道院 · 待开放" if ledger.cleared >= last_playable else "修道院"][i],int(tag.position.x),int(tag.position.y)+25,
                19,GOLD if i == selected else PALE,148,HORIZONTAL_ALIGNMENT_CENTER)
            if i == selected:
                draw_rect(rect,GOLD,false,3)
    else:
        var lines: Array[String] = []
        if page in ["service","unit","gear","partner"]:
            var member: Dictionary = ledger.members[unit_id]
            lines.append(describe(member))
            lines.append("%s　经验 %d/100　武器熟练 %d" % [member.role,member.xp,member.proficiency[member.kind]])
        elif page == "journal":
            lines.append(current.label)
            lines.append(current.hint)
        else:
            lines.append("军团驻地    /    " + ("灰旗要塞" if ledger.cleared >= 4 else "边境营地"))
            lines.append("部署    " + "  ·  ".join(c.order.slice(0,6).map(func(id: int) -> String: return ledger.members[id].name)))
        draw_rect(Rect2(36,510,800,102),Color("#0f1b2cf2"))
        label(lines[0],56,549,22,GOLD,759)
        label(lines[1],56,586,19,PALE,759)
    for i in range(first_row,mini(rows.size(),first_row+VISIBLE_ROWS)):
        var rect := slot(i)
        var active := i == selected
        panel(rect,Color("#244657") if active else INK,GOLD if active else Color("#334456"))
        if active:
            draw_rect(Rect2(rect.position,Vector2(6,48)),GOLD)
        label(rows[i].label,885,int(rect.position.y)+32,21,SOFT if rows[i].key == "" else (GOLD if active else PALE),345)
    draw_rect(Rect2(36,634,1208,1),BORDER)
    label(current.hint,36,667,19,PALE,850)
    label(note,36,699,18,SEA,850)
    label("方向键 / 左摇杆　选择",898,667,17,SOFT,346,HORIZONTAL_ALIGNMENT_RIGHT)
    label("回车 / A　确认　　 Esc / B　返回",898,699,17,SOFT,346,HORIZONTAL_ALIGNMENT_RIGHT)
