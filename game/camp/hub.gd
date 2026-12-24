extends Control

const Prompts = preload("res://ui/prompts.gd")

signal command(key: String, unit_id: int)

const Gear = preload("res://camp/gear.gd")
const Catalog = preload("res://camp/catalog.gd")
const Ledger = preload("res://camp/ledger.gd")
const Atlas = preload("res://camp/atlas.gd")
const Nav = preload("res://ui/navigation.gd")
const GOLD := Color("#f2c678")
const PALE := Color("#ffefd0")
const SOFT := Color("#afc7d3")
const SEA := Color("#83e1cc")
const INK := Color("#111e30")
const BORDER := Color("#886d4e")
const NAMES := {"home":"行军营地", "world":"大陆行路图", "party":"部署次序", "unit":"成员整备",
    "goods":"物资车", "shop":"市集商店", "smith":"铁匠铺", "walk":"营火散步", "meal":"食堂共餐",
    "train":"双人训练", "partner":"选择同伴", "journal":"军团纪事", "refuge":"难民营",
    "depart":"出征确认", "menu":"返回主菜单", "gear":"装备库","pack":"随身行囊",
    "wear":"防具与饰品","mount":"坐骑调配","stable":"军团马厩","arms":"武器商","armors":"防具商",
    "supplies":"行商","weapons":"更换武器","reserve":"携带备用武器"}
const VISIBLE_ROWS := 9
var collection := preload("res://camp/collection.gd").new()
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
    add_child(collection)
    collection.closed.connect(refresh)
    get_window().focus_exited.connect(release)
    Input.joy_connection_changed.connect(func(_id: int, _connected: bool) -> void: release())
    visibility_changed.connect(release)
    atlas = Atlas.new().build(ledger.cleared)


func open(cleared: int, members: Dictionary, camp: Dictionary, flags: Dictionary, make: Callable) -> void:
    var redraw_map := (ledger.cleared >= 10) != (cleared >= 10) or (ledger.cleared >= 14) != (cleared >= 14)
    ledger.start(cleared,members,camp,flags,make)
    if redraw_map and is_node_ready():
        atlas = Atlas.new().build(cleared)
    collection.hide()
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
    if chapter > 19:
        row("终章已完成","","可继续查看纪事、保存进度或返回主菜单。")
        return
    var title := ledger.title(chapter)
    var label := "第 %d 章　%s" % [chapter,title]
    if chapter <= last_playable:
        row(label, "depart", "查看出征目标，确认后前往下一章。")
    else:
        row(label, "", "下一章尚未开放，可返回据点继续整备。")


func describe(u: Dictionary) -> String:
    return "%s　%s +%d　威力 %d　命中 %d　耐久 %d/%d" % [
        u.name,u.weapon,u.forge,u.mt,u.hit,u.durability,u.max_durability]


func weapon_text(w: Dictionary) -> String:
    return "威力 %d　命中 %d　重量 %d　射程 %d–%d　耐久 %d/%d" % [
        w.mt,w.hit,w.wt,w.min_range,w.max_range,w.durability,w.max_durability]


func weapon_row(u: Dictionary, w: Dictionary, index: int) -> void:
    var why := Gear.reason(u,w)
    var text := "%s +%d　%s" % [w.weapon,w.forge,why]
    if why == "" and page == "reserve" and u.bag.size() >= 4:
        why = "行囊已满"
        text += why
    row(text,"swap" if why == "" else "",weapon_text(w),[index,w.item_key])


func shop_rows() -> void:
    var c := ledger.camp
    for key: String in ledger.goods:
        var g: Array = ledger.goods[key]
        var count: int = c.inventory.get(key,0)
        if ledger.cleared < g[2]:
            if page == "goods" and count > 0:
                row("%s　持有 %d" % [g[0],count],"","尚未开放交易。")
            continue
        if page == "goods" and key == "potion":
            row("购入基础药　%d 金　持有 %d" % [ledger.price(key),count],"buy",Catalog.summary(key,g),key)
        if page == "goods" and count > 0:
            row("售出%s　%d 金　持有 %d" % [g[0],floori(g[1]*0.4),count],"sell",Catalog.summary(key,g),key)
        if page == "goods" or Catalog.requirement(key) > 0:
            continue
        var category := "supplies"
        if key == "potion":
            category = "shop"
        elif g.size() > 3:
            category = "arms"
        elif Catalog.MOUNTS.has(key):
            category = "stable"
        elif Catalog.WEAR.has(key):
            category = "armors"
        if page == category:
            var left := ledger.available(key)
            var stock := "常备" if left < 0 else ("余 %d" % left if left > 0 else "售罄")
            row("%s　%d 金　%s　持有 %d" % [g[0],ledger.price(key),stock,count],
                "buy" if left != 0 else "",Catalog.summary(key,g),key)
    if page == "shop":
        row("收藏图鉴","collection","分类查阅、比较装备与购买。")
        row("远行商队","caravan","查看限定货源与解锁条件。")
        row("武器商","arms","按职业与熟练度选购。")
        row("防具与饰品","armors","防具和饰品各占一格。")
        row("行商","supplies","钥匙、火把、修理包及训练书。")
    if page == "goods":
        for title: String in Ledger.Desk.ITEMS:
            var item: String = Ledger.Desk.ITEMS[title]
            if not ledger.goods.has(item) and c.inventory.get(item,0) > 0:
                row("%s　持有 %d" % [title,c.inventory[item]],"","特殊转职材料，不可出售。")
        for i in c.spares.size():
            var w: Dictionary = c.spares[i]
            var sale := ledger.resale(w)
            row(("售出%s +%d　%d 金" % [w.weapon,w.forge,sale]) if sale > 0 else w.weapon+"　不可售",
                "sell_spare" if sale > 0 else "",weapon_text(w) if w.has("kind") else "个人武器",i)


func refresh() -> void:
    rows.clear()
    var c := ledger.camp
    var party := ledger.members
    var u: Dictionary = party.get(unit_id,{})
    var stage := ledger.cleared
    match page:
        "home":
            if stage >= 4:
                row("大陆行路图", "world", "在要塞、训练场、市集与主线之间自由往返。")
            else:
                route()
            if ledger.eligible(7):
                row("难民营　·　诺埃尔", "refuge", "有人在替孩子们誊抄课本。第四章是他最后的应征机会。")
            if not c.order.is_empty():
                row("编队与特技", "party", "调整部署优先次序、使用药品或选择特技。")
            row("物资车", "goods", "查看库存、补充基础药或出售物资。")
            if stage >= 4:
                row("铁匠铺", "smith", "修复武器或强化至 +%d。" % ledger.forge_cap())
                row("食堂", "meal", "两人共餐，支援 +5。每次消耗 1 整备点。")
            row("营火", "walk", "结伴散步，支援 +5。每次消耗 1 整备点。")
            if c.get("has_missions",false):
                row("军团任务","missions","查看可承接的任务与悬赏。")
            if c.get("has_visitors",false):
                row("营地访客","visitors","会见到访营地的人。")
            if c.get("has_hearing",false):
                row("军团听证","hearing","处理政治分歧、任命、失联与归队。")
            row("军团纪事", "journal", "查阅各章经历、招募与活动记录。")
            row("保存进度", "save", "打开战役存档。")
            row("返回主菜单", "menu", "离开前请先保存进度。")
            row("收藏图鉴","collection","浏览全部物品及来源，切换成员预览换装。")
        "world":
            row("灰旗要塞　·　据点", "back", "返回据点，整备军团与武器。")
            row("林间训练场", "train", "两人武器熟练各 +5，支援 +5。低于参考等级者最多获 30 经验。")
            row("河畔市集", "shop", "购买物资、防具与武器，在编队的装备库中换装。")
            route()
            if stage >= 10:
                row("军团马厩","stable","购买坐骑。在编队的装备库里分配坐骑。")
        "party","smith","walk","train","meal","partner":
            for id: int in c.order:
                var member: Dictionary = party[id]
                var label := "%02d　%s　Lv.%d" % [c.order.find(id)+1,member.name,member.level]
                if page == "smith":
                    if member.get("loan",false) or member.item_key == "loan":
                        row(label, "", "借用武器无法修理、强化或镶嵌符文。")
                    else:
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
                            Gear.points(u,u.kind),Gear.points(member,member.kind)]
                    row(label, "pair" if why == "" else "", hint if why == "" else why, id)
                else:
                    var hint := "选择%s的同伴，每对每项每期一次。" % member.name
                    if page == "train":
                        hint = "%s　熟练 %d　经验 %d/100　已训练 %d/2　选同伴后消耗 1 点" % [
                            member.weapon,Gear.points(member,member.kind),member.xp,c.sessions.get(id,0)]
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
                row("装备库","gear","更换武器、防具、饰品，整理随身行囊。")
            else:
                row("随身行囊","pack","武器与随身物品共用五格。")
            row("职业与成长","careers","查看职业、转职条件与培养方向。")
            if c.get("has_personal",false):
                row("个人任务","personal","查看所选成员的个人任务。")
            if c.get("has_bonds",false):
                row("支援关系","bonds","查看成员间的支援关系。")
        "gear":
            row("更换武器","weapons",describe(u))
            row("随身行囊　%d / 5" % [1+u.bag.size()],"pack","随身武器和物资共用五格。")
            row("携带备用武器","reserve","在战场上可换用随身武器。")
            row("防具与饰品","wear","防具与饰品各一格，卸下后归还军团仓库。")
            if stage >= 10:
                row("坐骑调配","mount","一只坐骑只能分配给一人。战败回库。")
            row("收藏图鉴","collection","查看本人的装备资格与换装预览。")
            for key: String in Catalog.BOOKS:
                if c.inventory.get(key,0) > 0:
                    row("研读%s　×%d" % [ledger.goods[key][0],c.inventory[key]],"study",Catalog.summary(key,[]),key)
        "weapons","reserve":
            for key: String in ledger.goods:
                var g: Array = ledger.goods[key]
                if g.size() > 3 and c.inventory.get(key,0) > 0:
                    weapon_row(u,Gear.build(key,g),-1)
            for i in c.spares.size():
                var w: Dictionary = c.spares[i]
                if w.get("owner",0) in [0,unit_id]:
                    if w.has("kind"):
                        weapon_row(u,w,i)
                    else:
                        row(w.weapon,"swap","个人行囊的旧武器。",[i,""])
            if rows.is_empty() and note == "":
                note = "仓库中没有备用武器。"
        "wear","mount":
            for slot_name: String in (["mount"] if page=="mount" else ["armor","accessory"]):
                var old: String = u[slot_name]
                if old != "":
                    row("卸下"+str(ledger.goods[old][0]),"wear_item",Catalog.summary(old,[]),[slot_name,""])
                var options: Dictionary = Catalog.MOUNTS if slot_name == "mount" else Catalog.WEAR
                for key: String in options:
                    if key == old or c.inventory.get(key,0) <= 0 or (page == "wear" and options[key][3] != slot_name):
                        continue
                    var valid := Gear.can_wear(u,key)
                    row(("装备" if valid else "职业不符　")+str(options[key][0]),"wear_item" if valid else "",
                        Catalog.summary(key,[]),[slot_name,key])
            if rows.is_empty() and note == "":
                note = "尚无装备，请先前往马厩。" if page=="mount" else "尚无装备，请先前往市集。"
        "pack":
            for i in u.bag.size():
                var item: Dictionary = u.bag[i]
                if item.has("weapon"):
                    row("换用"+str(item.weapon),"switch",weapon_text(item),i)
                if item.get("supply","") in Catalog.REMEDIES and not item.get("loan",false):
                    row("使用"+str(ledger.goods[item.supply][0]),"use_supply",Catalog.summary(item.supply,[]),i)
                if not item.get("loan",false):
                    var name_text: String = item.weapon if item.has("weapon") else ledger.goods[item.supply][0]
                    row("入库　"+name_text,"unpack","将此物品放回仓库。",i)
            for key: String in Gear.SUPPLIES:
                if c.inventory.get(key,0) > 0:
                    row("携带%s　库存 %d" % [ledger.goods[key][0],c.inventory[key]],"pack_item",Catalog.summary(key,[]),key)
            if note == "":
                note = "随身物品（含当前武器）　%d / 5" % [1+u.bag.size()]
        "service":
            var repair := ledger.cost(u,false)
            if repair > 0:
                row("修满耐久　%d 金%s" % [repair,"　1 稀有矿" if ledger.rare_cost(u,false) else ""],"repair",describe(u))
            else:
                row("耐久已满","",describe(u))
            if u.forge < ledger.forge_cap():
                row("强化 +%d　%d 金　%d 矿%s" % [u.forge+1,ledger.cost(u,true),u.forge+1,
                    "　1 稀有矿" if ledger.rare_cost(u,true) else ""],"forge",Ledger.FORGE_TEXT[u.forge])
            else:
                row("已达本阶段上限 +%d" % ledger.forge_cap(),"",describe(u))
            for key: String in ledger.branches(u):
                var target := Gear.build(key,ledger.goods[key])
                var why := Gear.reason(u,target)
                row("改锻%s +1　600 金　3 矿" % target.weapon,"branch" if why=="" else "",
                    "%s　威力 %d　命中 %d　暴击 %d　重量 %d　射程 %d–%d　保留耐久比例" % [
                        "魔法" if target.magic else "物理",target.mt+1,target.hit,target.crit,target.wt,target.min_range,target.max_range] if why=="" else why,key)
            if stage >= 10:
                if u.rune != "":
                    row("拆下%s　150 金" % ledger.goods[u.rune][0],"rune","符文将回到物资车。","")
                else:
                    for key: String in Catalog.RUNES:
                        if c.inventory.get(key,0) > 0:
                            row("镶嵌"+str(ledger.goods[key][0]),"rune",Catalog.summary(key,[]),key)
        "goods","shop","arms","armors","supplies","stable":
            shop_rows()
        "journal":
            for i in range(stage,-1,-1):
                row("已完成　"+ledger.title(i),"","第 %d 章　%s　%s" % [i,ledger.region(i),
                    "特殊视角" if i in Ledger.SPECIAL else "当代军团"])
            for i in c.journal.size():
                row(c.journal[-1-i], "", "军团行记　·　第 %d 条" % [c.journal.size()-i])
        "refuge":
            row("邀请诺埃尔加入", "join", "“这次，请让我把书里的东西用在真正的战场上。”")
        "depart":
            var next := stage+1
            var text := ledger.title(next)+"　·　"+ledger.region(next)
            if next in Ledger.SPECIAL:
                text += "　特殊视角，当代军团留营。"
            elif next == 4:
                text += "　守城八轮，诺埃尔最后可在此章应征。"
            elif next in [9,16,19]:
                text += "　即将进入重要抉择，请先保存进度。"
            row("确认出征","go",text)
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
        "collection","caravan":
            release()
            collection.open(ledger,unit_id,r.key=="caravan")
            return
        "use_supply":
            note = "已使用补给。" if Gear.use(ledger.members[unit_id],r.arg) else "当前无需补给。"
        "save","skills","careers","bonds","missions","hearing","visitors","personal","go","quit":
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
        "swap","switch","wear_item","unpack","pack_item","sell_spare","study","rune","branch":
            var ok := false
            var u: Dictionary = ledger.members.get(unit_id,{})
            match r.key:
                "swap": ok = ledger.swap_weapon(unit_id,r.arg[0],r.arg[1],page=="reserve")
                "switch": ok = Gear.switch_weapon(u,r.arg)
                "wear_item": ok = ledger.wear(unit_id,r.arg[0],r.arg[1])
                "unpack": ok = ledger.unpack(unit_id,r.arg)
                "pack_item": ok = ledger.pack_item(unit_id,r.arg)
                "sell_spare": ok = ledger.sell_spare(r.arg)
                "study": ok = ledger.study(unit_id,r.arg)
                "rune": ok = ledger.rune(unit_id,r.arg)
                "branch": ok = ledger.branch(unit_id,r.arg)
            note = "整备完成，物资已更新。" if ok else "请检查职业、熟练度、库存、费用或行囊空位。"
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


func _touch_footer() -> bool:
    var hud: Variant = get_parent().get("hud")
    return hud != null and hud.controls == "touch"


func _touch_slot(i: int) -> Rect2:
    return Rect2(866+i*127,650,120,50)


func _input(event: InputEvent) -> void:
    if collection.visible or not is_visible_in_tree() or rows.is_empty():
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
        if click and _touch_footer():
            for i in 3:
                if _touch_slot(i).has_point(pos):
                    if i == 2:
                        back()
                    else:
                        step("up" if i == 0 else "down")
                    return
        for i in rows.size():
            var over := i >= first_row and i < first_row+VISIBLE_ROWS and slot(i).has_point(pos)
            if over or (page == "world" and i < (5 if ledger.cleared >= 10 else 4) and marker(i).has_point(pos)):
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
    label("整备点 %d / %d　 金币 %d　 普通矿 %d　 稀有矿 %d" % [c.ap,ledger.ap_limit(),c.gold,c.ore,c.rare],565,48,21,GOLD,679,HORIZONTAL_ALIGNMENT_RIGHT)
    var title: String = NAMES.get(page,"武器工坊")
    label(title,36,118,27,PALE,264)
    var info := "当代军团　%d 人" % c.order.size()
    if page in ["unit","service","partner","gear","pack","weapons","reserve","wear","mount"]:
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
        var destination := ledger.region(mini(19,ledger.cleared+1))
        if ledger.cleared == 19:
            destination = "终章已完成"
        elif ledger.cleared >= last_playable:
            destination += " · 待开放"
        for i in (5 if ledger.cleared >= 10 else 4):
            var rect := marker(i)
            var tag := Rect2(rect.position+Vector2(0,74),Vector2(148,36))
            panel(tag,INK,GOLD if i == selected else BORDER)
            label(["灰旗要塞","训练场","河畔市集",destination,"军团马厩"][i],int(tag.position.x),int(tag.position.y)+25,
                19,GOLD if i == selected else PALE,148,HORIZONTAL_ALIGNMENT_CENTER)
            if i == selected:
                draw_rect(rect,GOLD,false,3)
    else:
        var lines: Array[String] = []
        if page in ["service","unit","gear","partner"]:
            var member: Dictionary = ledger.members[unit_id]
            lines.append(describe(member))
            lines.append("%s　经验 %d/100　武器熟练 %d" % [member.role,member.xp,Gear.points(member,member.kind)])
            if page in ["gear","wear","mount","pack"]:
                lines[0] = "移动 %d　体格 %d　总重 %d　防御 %d　魔防 %d" % [member.mov,member.con,member.wt,member.def,member.res]
                lines[1] = "　·　".join(Gear.SLOTS.map(func(slot: String) -> String:
                    return ledger.goods[member[slot]][0] if member[slot] != "" else {"armor":"无防具","accessory":"无饰品","mount":"基础坐骑" if member.mounted or member.flying else "步行"}[slot]))
        elif page in ["arms","stable","armors","supplies","shop","goods"]:
            lines.append(current.label)
            lines.append(current.hint)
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
    var hint: String = current.hint
    if current.key == "buy":
        hint = "确认购买一件，物资送入军团仓库。限购商品仅在下个整备周期补货。"
    elif current.key in ["sell","sell_spare"]:
        hint = "确认出售一件。强化费用与材料不退还。"
    label(hint,36,667,19,PALE,850)
    label(note,36,699,18,SEA,850)
    if _touch_footer():
        for i in 3:
            var rect := _touch_slot(i)
            panel(rect,INK,BORDER)
            label(["上一项","下一项","返回"][i],int(rect.position.x),682,18,PALE,120,HORIZONTAL_ALIGNMENT_CENTER)
    else:
        Prompts.footer(self,font,[["up","上一项"],["down","下一项"]],Vector2(1060,660),360.0)
        Prompts.footer(self,font,[["accept","确认"],["back","返回"]],Vector2(1060,695),360.0)
