extends RefCounted

# 仅通过 Match 的公开字段和异步入口操作，不引入主控脚本依赖。
const Battle = preload("res://personal/commands.gd")
const Gear = preload("res://camp/gear.gd")
const Relics = preload("res://personal/relics.gd")
const Ledger = preload("res://camp/ledger.gd")
const Movement = preload("res://core/contracts/movement.gd")
const PAGE := 5
const HINT := {
    10:"净化两格内所有友军的可解除异常。",
    13:"与相邻友军交换位置，随后结束行动。",
    16:"本次行动可在仓库和行囊间存取物品。",
    18:"使三格内一名同伴抵抗下一次异常。",
    19:"三格内一处平地变为森林，持续三轮。",
    20:"本轮防御和魔防各提高 4。",
    21:"攻击后可再移动两格，不能连续再移动。",
    25:"本阶段两格内普通敌人无法反击。",
    26:"能量耗尽后额外龙化一轮。"
}


static func _entry(id: String, text: String, impact: String) -> Dictionary:
    return {"id":id,"text":text,"impact":impact}


static func _current(session: Variant, u: Dictionary) -> bool:
    return session.team == 0 and not u.is_empty() and is_same(session.selected,u) and (
        is_same(Battle.find(session.army,u.id),u) and session.campaign.contemporary())


static func _active(session: Variant, u: Dictionary) -> Dictionary:
    if not _current(session,u):
        return {}
    # 远程仓库在同一行动内可再次进入，仍须复核失能和阶段限制。
    if u.id == 16 and Battle.read(u).get("remote",false):
        var copy := u.duplicate(true)
        Battle.edit(copy).erase("star_used")
        return Battle.command(copy,u.id)
    return Battle.command(u,u.id)


# 与战斗行囊的条目同形。21 仅在交战结束时提供，避免在攻击前误用。
static func entry(session: Variant) -> Dictionary:
    var u: Dictionary = session.selected
    var info := _active(session,u)
    if info.is_empty() or u.id == 21:
        return {}
    var hint: String = info.get("description",HINT.get(u.id,""))
    if u.id == 16 and Battle.read(u).get("remote",false):
        hint = "本次行动仍可存取物品。"
    var item := _entry("personal","觉醒　"+info.name,info.reason if info.reason != "" else hint)
    item.reason = info.reason
    return item


static func _resume(session: Variant, mode: String, message: String) -> void:
    session.mode = mode
    session.message = message
    session.refresh()


# 限制每页按钮数，任何一页都能用 Esc / B 无消耗返回。
static func _pick(session: Variant, title: String, hint: String, options: Array,
        confirm: String = "") -> Dictionary:
    var offset := 0
    while true:
        var page := options.slice(offset,offset+PAGE)
        if not confirm.is_empty():
            page.push_front(_entry("use","确认共鸣",confirm))
        if options.size() > PAGE:
            page.append(_entry("next","下一页","第 %d / %d 页" % [
                1+floori(float(offset)/PAGE),ceili(float(options.size())/PAGE)]))
        page.append(_entry("return","返回","取消本次选择"))
        var answer: String = await session.ask(title,hint,page)
        if answer == "next" and options.size() > PAGE:
            offset += PAGE
            if offset >= options.size():
                offset = 0
            continue
        for option: Dictionary in page:
            if option.id == answer and answer != "return":
                return option
        return {}
    return {}


static func _inside(cell: Vector2i, rows: Array) -> bool:
    return cell.y >= 0 and cell.y < rows.size() and cell.x >= 0 and cell.x < rows[cell.y].length()


static func _can_swap(u: Dictionary, ally: Dictionary, rows: Array) -> bool:
    if Battle.distance(u,ally) != 1 or not _inside(u.pos,rows) or not _inside(ally.pos,rows):
        return false
    for unit: Dictionary in [u,ally]:
        if unit.get("fixed",false) or unit.get("building",false):
            return false
    return Movement.cost(u,rows[ally.pos.y][ally.pos.x]) > 0 and Movement.cost(
        ally,rows[u.pos.y][u.pos.x]) > 0


static func _friends(session: Variant, u: Dictionary, links: Array) -> Array:
    var options := []
    for ally: Dictionary in session.army:
        if ally.team != u.team or ally.hp <= 0 or Battle.distance(u,ally) > 3 or (
                ally.get("rescued",false) or ally.get("battle",{}).get("absent",false)):
            continue
        if u.id != 1 and ally.id == u.id:
            continue
        if u.id == 13 and not _can_swap(u,ally,session.rows):
            continue
        if u.id == 18 and Battle.read(ally).get("immunity",false):
            continue
        var order := links.find(ally.id)
        if order == -1 and links.size() >= 4:
            continue
        var label: String = ally.name if order == -1 else "%d　%s" % [order+1,ally.name]
        var option := _entry("unit_%d" % ally.id,label,"%s　生命 %d / %d　距离 %d" % [
            "移除" if order >= 0 else "选择",ally.hp,ally.max_hp,Battle.distance(u,ally)])
        option.target = ally.id
        options.append(option)
    return options


static func _cell(cell: Vector2i, start: Vector2i, effect: String) -> Dictionary:
    var delta := cell-start
    var label := ""
    if delta.y != 0:
        label += ("上" if delta.y < 0 else "下") + str(absi(delta.y))
    if delta.x != 0:
        label += ("左" if delta.x < 0 else "右") + str(absi(delta.x))
    var item := _entry("cell_%d_%d" % [cell.x,cell.y],"所在格" if label.is_empty() else label,
        "第 %d 列　第 %d 行　%s" % [cell.x+1,cell.y+1,effect])
    item.cell = cell
    return item


static func _terrain(session: Variant, u: Dictionary) -> Array:
    var options := []
    var marks: Dictionary = session.campaign.markers()
    for y in range(u.pos.y-3,u.pos.y+4):
        for x in range(u.pos.x-3,u.pos.x+4):
            var cell := Vector2i(x,y)
            if not _inside(cell,session.rows) or absi(x-u.pos.x)+absi(y-u.pos.y) > 3:
                continue
            if session.rows[y][x] != "." or marks.has(cell):
                continue
            var occupant: Dictionary = session.at(cell)
            options.append(_cell(cell,u.pos,occupant.get("name","平地")))
    options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        var delta_a: Vector2i = (a.cell-u.pos).abs()
        var delta_b: Vector2i = (b.cell-u.pos).abs()
        return delta_a.x+delta_a.y < delta_b.x+delta_b.y)
    return options


# 主控在 Battle.phase 后调用。只移除本指令添加的那一项，保留双人技的地形。
static func sync_terrain(session: Variant) -> void:
    var flags: Dictionary = session.campaign.flags
    var previous: Array = flags.get("personal_forest",[])
    var current := []
    for member: Dictionary in session.army:
        if member.id == 19 and member.team == 0:
            var p := Battle.read(member)
            if p.get("terrain_turns",0) > 0 and p.get("terrain") is Vector2i:
                current = [p.terrain.x,p.terrain.y]
    if current == previous:
        return
    var forests: Array = flags.get_or_add("pair_forests",[])
    if not previous.is_empty():
        forests.erase(previous)
        flags.erase("personal_forest")
    if not current.is_empty() and current not in forests:
        forests.append(current)
        flags.personal_forest = current
    session.update_terrain()


# 仅供寻路使用。留在原地图上的森林仍提供攻防修正。
static func movement_rows(u: Dictionary, rows: Array) -> Array:
    if not Battle.read(u).get("command_c",false):
        return rows
    var result := []
    for row: String in rows:
        result.append(row.replace("f","."))
    return result


static func _portable(item: Dictionary) -> bool:
    if item.get("loan",false) or item.get("item_key","") in ["loan","career_loan"]:
        return false
    if item.has("weapon"):
        return item.get("bound",0) == 0 and item.get("owner",0) == 0 and (
            Relics.owner(item.weapon) == 0 and item.has_all(Gear.WEAPON))
    return item.get("supply","") in Gear.SUPPLIES


static func _stock(session: Variant, u: Dictionary) -> Array:
    var camp: Dictionary = session.campaign.company.camp
    var options := []
    var inventory: Dictionary = camp.get("inventory",{})
    var goods := Gear.Catalog.items()
    if u.bag.size() < 4:
        for key: String in inventory:
            if inventory[key] <= 0 or not goods.has(key):
                continue
            var supply := key in Gear.SUPPLIES
            if not supply and (goods[key].size() < 12 or Gear.reason(u,Gear.build(key,goods[key])) != ""):
                continue
            var take := _entry("take_"+key,"取出　"+goods[key][0],"仓库剩余 %d 件" % inventory[key])
            take.key = key
            take.supply = supply
            options.append(take)
        for i in camp.get("spares",[]).size():
            var spare: Dictionary = camp.spares[i]
            if not spare.has("weapon") or not _portable(spare) or Gear.reason(u,spare) != "":
                continue
            var take := _entry("spare_%d" % i,"取出　"+spare.weapon,"耐久 %d / %d" % [
                spare.durability,spare.max_durability])
            take.spare = i
            take.item = spare.duplicate(true)
            options.append(take)
    for i in u.bag.size():
        var item: Dictionary = u.bag[i]
        if not _portable(item):
            continue
        var label: String = item.weapon if item.has("weapon") else goods[item.supply][0]
        var put := _entry("put_%d" % i,"存入　"+label,"行囊第 %d 格" % (i+1))
        put.index = i
        put.item = item.duplicate(true)
        options.append(put)
    return options


# 仅借用整备的存取规则。在副本中预检，取消、失败和陈旧选择均不扣库存或次数。
static func _transfer(session: Variant, u: Dictionary, option: Dictionary) -> Dictionary:
    var ledger := Ledger.new()
    var camp: Dictionary = session.campaign.company.camp
    var copy := u.duplicate(true)
    ledger.members = {u.id:copy}
    ledger.camp = {"inventory":camp.get("inventory",{}).duplicate(),
        "spares":camp.get("spares",[]).duplicate(true),"order":[u.id]}
    ledger.cleared = session.campaign.chapter-1
    var ok: bool
    if option.has("index"):
        ok = ledger.unpack(u.id,option.index)
    elif option.get("supply",false):
        ok = ledger.pack_item(u.id,option.key)
    else:
        ok = ledger.swap_weapon(u.id,option.get("spare",-1),option.get("key",""),true)
    if not ok:
        return {}
    return {"bag":copy.bag,"inventory":ledger.camp.inventory,"spares":ledger.camp.spares}


static func _options(session: Variant, u: Dictionary, info: Dictionary, links: Array) -> Array:
    if info.id == "S" or u.id in [13,18]:
        return _friends(session,u,links)
    if u.id == 19:
        return _terrain(session,u)
    if u.id == 16:
        return _stock(session,u)
    return [_entry("use",info.name,"本场一次，不消耗行动")]


static func choose(session: Variant) -> void:
    var prior: String = session.mode
    var u: Dictionary = session.selected
    if prior not in ["selected","moved"] or not _current(session,u):
        return
    var info := _active(session,u)
    if info.is_empty() or info.reason != "":
        _resume(session,prior,info.get("reason","没有可用的觉醒指令。"))
        return
    if u.id == 21:
        _resume(session,prior,HINT[21])
        return
    var title: String = u.name+"　/　"+info.name
    var hint: String = info.get("description",HINT.get(u.id,""))
    var links := []
    var picked := {}
    while true:
        var options := _options(session,u,info,links)
        if options.is_empty() or (info.id == "S" and options.size() < 2):
            _resume(session,prior,"没有可以存取的物品。" if u.id == 16 else "没有合适的目标。")
            return
        var confirm := ""
        if info.id == "S":
            hint = "依次选择二至四人，再选可移除。已选 %d 人。" % links.size()
            if links.size() >= 2:
                confirm = "连接 %d 人，分担 30%% 伤害" % links.size()
        picked = await _pick(session,title,hint,options,confirm)
        if not _current(session,u):
            if is_same(session.selected,u) and session.mode == "busy":
                _resume(session,prior,"当前无法行动。")
            return
        if picked.is_empty():
            _resume(session,prior,"已取消，未消耗觉醒次数。")
            return
        if _active(session,u) != info or (picked.id != "use" and picked not in _options(session,u,info,links)):
            _resume(session,prior,"目标或指令已变化，请重新选择。")
            return
        if info.id != "S" or picked.id == "use":
            break
        if picked.target in links:
            links.erase(picked.target)
        else:
            links.append(picked.target)
    if picked.has("target"):
        links.append(picked.target)
    var transfer := {}
    if u.id == 16:
        transfer = _transfer(session,u,picked)
        if transfer.is_empty():
            _resume(session,prior,"物品无法存取。")
            return
    var context := {"swap_legal":u.id == 13,"terrain_legal":u.id == 19,"cell":picked.get("cell")}
    var remote: bool = u.id == 16 and Battle.read(u).get("remote",false)
    if not remote:
        var check := Battle.use(session.army.duplicate(true),u.id,links,context)
        if not check.ok:
            _resume(session,prior,check.message)
            return
    session.record_action()
    var result := {"message":info.name} if remote else Battle.use(session.army,u.id,links,context)
    if u.id == 16:
        var camp: Dictionary = session.campaign.company.camp
        camp.inventory = transfer.inventory
        camp.spares = transfer.spares
        u.bag = transfer.bag
        result.message = "远程仓库　"+picked.text
    if u.id == 19:
        sync_terrain(session)
    session.campaign.report = result.message
    if not info.free:
        session.mode = "busy"
        await session.finish_unit()
        return
    session.path = []
    if prior == "selected" and (info.id == "C" or u.id in [10,19]):
        var scout := u.duplicate()
        scout.mov = mini(u.mov,u.battle.get("move_limit",u.mov))
        session.moves = session.board_script.reachable(scout,session.army,movement_rows(u,session.rows))
    session.update_range()
    _resume(session,prior,result.message)


static func _destinations(session: Variant, u: Dictionary) -> Array:
    var scout := u.duplicate()
    scout.mov = mini(2,u.battle.get("move_limit",2))
    var options := []
    for dest: Vector2i in session.board_script.reachable(scout,session.army,movement_rows(u,session.rows)):
        if dest != u.pos and session.at(dest).is_empty():
            options.append(_cell(dest,u.pos,"折返"))
    return options


# 复用主动攻击的快照。折返不额外消耗行动，由主控统一结束。
static func after_attack(session: Variant) -> void:
    var u: Dictionary = session.selected
    if u.get("id") != 21 or not _current(session,u) or u.get("fixed",false):
        return
    var info := _active(session,u)
    if info.is_empty() or info.reason != "":
        return
    var options := _destinations(session,u)
    if options.is_empty():
        return
    var prior: String = session.mode
    var picked := await _pick(session,info.name,"选择落点，返回则保留觉醒次数。",options)
    if not _current(session,u):
        return
    session.mode = prior
    if picked.is_empty() or _active(session,u) != info or picked not in _destinations(session,u):
        session.refresh()
        return
    var result := Battle.use(session.army,u.id)
    if not result.ok:
        _resume(session,prior,result.message)
        return
    var moved: int = session.moved
    session.mode = "busy"
    await session.travel(u,picked.cell)
    session.moved = moved
    session.campaign.report = result.message
    _resume(session,prior,result.message)
