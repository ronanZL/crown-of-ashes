extends RefCounted

const Frontier := preload("res://core/contracts/frontier.gd")
const RANKS := ["","C","B","A","A★","S"]


static func rank(context: Dictionary, id: int) -> int:
    return maxi(0,RANKS.find(context.get("ranks",{}).get(id,"")))


static func fieldable(id: int, flags: Dictionary, selected: Array = []) -> bool:
    for prefix: String in ["dead_","left_","absent_","missing_","refuse_duty_"]:
        if flags.get(prefix+"%02d" % id,false):
            return false
    if id in [24,25] and (49-id) in selected:
        return flags.get("joint_escort",false) and flags.get("coexist",false)
    return true


# 只落在战斗副本。记录实际扣除值，力魔不足 2 时也能精确恢复。
static func prepare(index: int, army: Array, flags: Dictionary) -> void:
    if index in Frontier.SPECIAL or index == 16:
        return
    for u: Dictionary in army:
        if u.team != 0 or not flags.get("recovering_%02d" % u.id,false):
            continue
        var battle: Dictionary = u.get_or_add("battle",{})
        if battle.has("injury_cost"):
            continue
        var costs := {}
        for stat: String in ["str","mag"]:
            if u.has(stat):
                costs[stat] = mini(2,maxi(0,u[stat]))
                u[stat] -= costs[stat]
        battle.injury_cost = costs


static func _restore(u: Dictionary) -> void:
    var battle: Dictionary = u.get("battle",{})
    var costs: Dictionary = battle.get("injury_cost",{})
    for stat: String in costs:
        u[stat] += costs[stat]
    battle.erase("injury_cost")


static func _return_item(item: Variant, camp: Dictionary, kept: Array) -> void:
    if item == null or item is bool or item is int:
        return
    if item is String and item.is_empty():
        return
    if item is Dictionary:
        if item.is_empty():
            return
        if item.get("temporary",false):
            return
        if item.get("personal",false) or item.get("unique",false) or not item.get("detachable",true):
            kept.append(item.duplicate(true))
            return
    var inventory: Variant = camp.get_or_add("inventory",{})
    if inventory is Array:
        inventory.append(item.duplicate(true) if item is Dictionary else item)
    elif item is String:
        inventory[item] = int(inventory.get(item,0))+1
    else:
        # 计数仓库不能无损表示耐久、锻造和符文实例，单独交接。
        camp.get_or_add("returned_items",[]).append(item.duplicate(true))


static func _strip(unit: Dictionary, camp: Dictionary) -> void:
    var known := {}
    for key: String in ["bag","items","equipment","mount","runes"]:
        if not unit.has(key):
            continue
        var value: Variant = unit[key]
        var slots := key == "equipment" and value is Dictionary
        var entries: Array = value.keys() if slots else (range(value.size()) if value is Array else [0])
        var kept := []
        var equipped := {}
        for slot: Variant in entries:
            var item: Variant = value[slot] if slots or value is Array else value
            if item is Dictionary and item.has("uid"):
                if known.has(item.uid):
                    continue
                known[item.uid] = true
            var before := kept.size()
            _return_item(item,camp,kept)
            if slots and kept.size() > before:
                equipped[slot] = kept.back()
        if slots:
            unit[key] = equipped
        elif value is Array:
            unit[key] = kept
        elif not kept.is_empty():
            unit[key] = kept[0]
        elif value is String or value is Dictionary:
            unit.erase(key)


static func _speaker(id: int, members: Dictionary, flags: Dictionary, context: Dictionary) -> int:
    var best := 0
    var priority := 0
    var family: Array = context.get("family",{}).get(id,[])
    var bonds: Dictionary = context.get("bonds",{}).get(id,{})
    for other: int in members:
        if other == id or flags.get("dead_%02d" % other,false) or flags.get("left_%02d" % other,false):
            continue
        var score := RANKS.find(bonds.get(other,""))
        if score == 5:
            flags["widowed_%02d" % other] = true
            score = 7
        elif other in family:
            score = 6
        if score > priority or (score > 0 and score == priority and other < best):
            priority = score
            best = other
    return best


static func depart(id: int, kind: String, reason: String, members: Dictionary, camp: Dictionary,
        flags: Dictionary, context: Dictionary = {}) -> void:
    if not members.has(id):
        return
    var frozen: Dictionary = members[id].duplicate(true)
    _restore(frozen)
    frozen.erase("battle")
    _strip(frozen,camp)
    var records: Dictionary = camp.get_or_add("departures",{})
    var step: int = camp.get("battle_count",0)
    var record := {"unit":frozen,"kind":kind,"reason":reason,"since":step,"until":step+2,
        "chapter":camp.get("last_cleared",0),"remedied":false}
    records[id] = record
    members.erase(id)
    if camp.has("order"):
        camp.order.erase(id)
    flags["support_off_%02d" % id] = true
    if kind == "dead":
        flags["dead_%02d" % id] = true
        var speaker := _speaker(id,members,flags,context)
        var entry := {"id":id,"name":frozen.name,"role":frozen.get("role",""),
            "joined":camp.get("joined_at",{}).get(id,0),"chapter":record.chapter,
            "location":context.get("location","第%d章" % record.chapter),
            "record":context.get("records",{}).get(id,{}).duplicate(true),
            "speaker":speaker,"message":context.get("tributes",{}).get(id,"你的名字会留在军团的名册上。"),
            "mourned":false}
        camp.get_or_add("memorial",{})[id] = entry
    else:
        flags["left_%02d" % id] = true
        if kind == "missing":
            flags["missing_%02d" % id] = true
        if kind in ["rebel","defector"]:
            flags["hostile_%02d" % id] = true


static func reinstate(id: int, members: Dictionary, camp: Dictionary, flags: Dictionary) -> void:
    var record: Dictionary = camp.departures[id]
    var unit: Dictionary = record.unit.duplicate(true)
    unit.hp = unit.max_hp
    unit.acted = false
    members[id] = unit
    if camp.has("order") and id not in camp.order:
        camp.order.append(id)
    camp.departures.erase(id)
    for prefix: String in ["left_","missing_","support_off_","hostile_","refuse_duty_"]:
        flags.erase(prefix+"%02d" % id)
    if camp.has("disputes"):
        camp.disputes.erase(id)


static func _mode(flags: Dictionary, context: Dictionary) -> String:
    var mode: String = context.get("death_mode",flags.get("death_mode",""))
    if mode == "":
        mode = context.get("difficulty",flags.get("difficulty","normal"))
    if mode in ["classic","经典","经典挑战"]:
        return "classic"
    if mode in ["injury","wounded","负伤"]:
        return "injury"
    return "casual"


static func _rest(camp: Dictionary, flags: Dictionary, summary: Dictionary) -> void:
    var wounds: Dictionary = camp.get_or_add("wounds",{})
    for id: int in wounds:
        var wound: Dictionary = wounds[id]
        if wound.remaining <= 0:
            continue
        wound.remaining -= 1
        if wound.remaining == 0:
            flags.erase("absent_%02d" % id)
            if wound.severe:
                flags["recovering_%02d" % id] = true
            summary.ready.append(id)


static func _wound(id: int, camp: Dictionary, flags: Dictionary) -> void:
    var previous: Dictionary = camp.wounds.get(id,{})
    var severe: bool = camp.battle_count - int(previous.get("last",-10)) < 3
    camp.wounds[id] = {"last":camp.battle_count,"severe":severe,"remaining":2 if severe else 1}
    flags["absent_%02d" % id] = true


# 调用方先将胜利后的当代队员成长写回 members。仅主线胜利消耗一次战损结算。
static func settle(index: int, army: Array, members: Dictionary, camp: Dictionary,
        flags: Dictionary, context: Dictionary = {}) -> Dictionary:
    var result := {"applied":false,"mode":_mode(flags,context),"dead":[],"wounded":[],"retreated":[],
        "left":[],"missing":[],"ready":[],"reason":""}
    if index < 0 or index in Frontier.SPECIAL or context.get("training",false):
        result.reason = "历史视角与训练不结算当代战损。"
        return result
    if context.get("result",flags.get("result_%d" % index,"victory")) != "victory":
        result.reason = "未胜利，不写入战损。"
        return result
    if camp.get("settled",{}).has(index):
        result.reason = "本章已经结算。"
        return result
    var deployed := {}
    for u: Dictionary in army:
        if u.id == 1 and u.hp <= 0:
            result.reason = "王子倒下，须重试。"
            return result
        if u.team == 0 and u.id >= 1 and u.id <= 34:
            deployed[u.id] = u
    var joined: Dictionary = camp.get_or_add("joined_at",{})
    for id: int in members:
        joined.get_or_add(id,context.get("joined_at",{}).get(id,index))
    camp.last_cleared = index
    if index != 16:
        camp.battle_count = int(camp.get("battle_count",0))+1
        _rest(camp,flags,result)
    for id: int in deployed:
        if not members.has(id):
            continue
        var unit: Dictionary = members[id]
        # 常驻名册在提交成长时已移除 battle，从战场单位读取复出扣值。
        if not unit.has("battle") and deployed[id].get("battle",{}).has("injury_cost"):
            unit.battle = {"injury_cost":deployed[id].battle.injury_cost}
            _restore(unit)
            unit.erase("battle")
        else:
            _restore(unit)
        if index == 16 or id in result.ready or flags.get("absent_%02d" % id,false):
            continue
        flags.erase("recovering_%02d" % id)
        if deployed[id].hp <= 0:
            if flags.get("dead_%02d" % id,false) or result.mode == "classic":
                flags["dead_%02d" % id] = true
            elif result.mode == "injury":
                _wound(id,camp,flags)
                result.wounded.append(id)
            else:
                result.retreated.append(id)
            if not flags.get("dead_%02d" % id,false):
                unit.hp = unit.max_hp
    # 全员先标记死亡，再选留言者，避免同一场的死者互相悼念。
    for id: int in members.keys():
        var key := "%02d" % id
        if flags.get("dead_"+key,false):
            depart(id,"dead","剧情牺牲" if id == 2 and flags.get("roland_sacrifice",false) else "阵亡",members,camp,flags,context)
            result.dead.append(id)
        elif flags.get("left_"+key,false):
            var kind := "rebel" if id == 18 or (id == 2 and flags.get("roland_departure") == "rebel") else "permanent"
            depart(id,kind,"议会决裂" if index == 16 else "离队",members,camp,flags)
            result.left.append(id)
        elif id in context.get("missing",[]) and id != 1:
            depart(id,"missing","失联",members,camp,flags)
            result.missing.append(id)
    result.applied = true
    camp.get_or_add("settled",{})[index] = result.duplicate(true)
    return result
