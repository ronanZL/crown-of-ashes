extends RefCounted

const Growth = preload("res://progression/growth.gd")
const GOODS := {
    "potion": ["基础药", 60, 0], "key": ["钥匙", 80, 4], "torch": ["火把", 60, 4],
    "sword": ["铁剑", 400, 4, 5, 90, 5], "lance": ["铁枪", 400, 4, 7, 80, 8],
    "axe": ["铁斧", 400, 4, 9, 75, 11], "bow": ["铁弓", 400, 4, 6, 85, 5]
}
const TITLES := ["王冠坠落之夜", "无旗之军", "断桥", "北风的孩子", "借来的旗帜", "消失的名字"]
# M2 独立运行时成长表还没有这些成员。合入正式名册后优先使用 Growth。
const EARLY_RATES := {
    6:[85,60,0,45,35,25,60,20], 7:[55,5,85,60,45,50,10,65],
    8:[55,5,75,65,45,35,15,45], 9:[100,60,0,40,10,20,85,0],
    31:[60,40,10,50,75,50,15,60], 32:[75,55,5,70,75,55,30,25]
}
const BASE_SKILL := {1:30, 2:250, 3:30, 4:30, 5:30, 6:80, 8:80, 9:80, 31:30}
var members: Dictionary
var camp: Dictionary
var flags: Dictionary
var make: Callable
var cleared: int


func start(index: int, party: Dictionary, data: Dictionary, decisions: Dictionary, factory: Callable) -> void:
    members = party
    camp = data
    flags = decisions
    make = factory
    cleared = index
    camp.merge({"gold":1500, "ore":0, "ap":0, "order":[], "inventory":{}, "bonds":{},
        "activities":{}, "sessions":{}, "cycle":-1, "settled":-1, "spares":[], "journal":[]})
    var order := []
    var ids := members.keys()
    ids.sort()
    for id: int in camp.order + ids:
        if members.has(id) and id not in order and not flags.get("dead_%02d" % id, false):
            order.append(id)
            prepare_weapon(members[id])
    camp.order = order
    # 断桥后先看帝国视角，返回当代才刷新一次。
    var cycle := 1 if index == 2 else index
    if cycle > camp.cycle:
        camp.cycle = cycle
        camp.ap = 3
        camp.activities = {}
        camp.sessions = {}
    if index > camp.settled:
        camp.settled = index
        if index in [1, 2, 4, 5]:
            var deployed: Array = camp.get("deployed", order)
            var pay := 1800 if index == 5 else 1200
            if 16 in deployed:
                pay = floori(pay * 1.05)
            camp.gold += pay
            camp.ore += 3
            for id: int in order:
                if id in deployed:
                    var u: Dictionary = party[id]
                    u.durability = mini(u.max_durability, u.durability + ceili(u.max_durability * 0.3))
            camp.journal.append("%s　军饷 +%d 金　普通矿 +3" % [TITLES[index], pay])
    if index == 3:
        recruit(31)


func prepare_weapon(u: Dictionary) -> void:
    u.merge({"max_durability":25, "forge":0, "xp":0, "level":1, "proficiency":{}})
    u.max_durability = maxi(1, u.max_durability)
    u.durability = clampi(u.get("durability", u.max_durability), 0, u.max_durability)
    u.proficiency.get_or_add(u.kind, BASE_SKILL.get(u.id, 0))


func eligible(id: int) -> bool:
    if cleared != 3 or id not in [7, 31] or members.has(id):
        return false
    for prefix: String in ["joined_", "dead_", "refused_"]:
        if flags.get(prefix + ("%02d" % id), false):
            return false
    return make.is_valid()


func recruit(id: int) -> bool:
    if not eligible(id):
        return false
    var u: Dictionary = make.call(id, Vector2i.ZERO)
    if u.get("id") != id:
        return false
    prepare_weapon(u)
    if id == 7:
        while u.level < 3:
            level_up(u)
    members[id] = u
    camp.order.append(id)
    flags["joined_%02d" % id] = true
    camp.journal.append(("难民营相遇　" if id == 7 else "白羽归营　") + u.name + "加入军团")
    return true


func level_up(u: Dictionary) -> void:
    u.level += 1
    var seed_value: int = camp.get("seed_value", 0)
    var probe := u.duplicate(true)
    probe.hp = probe.max_hp
    if EARLY_RATES.has(u.id) and Growth.prepare([probe]) == 0:
        var rates: Array = EARLY_RATES[u.id]
        var rng := RandomNumberGenerator.new()
        rng.seed = seed_value ^ (int(u.id) * 73856093) ^ (int(u.level) * 19349663)
        var changes: Array[int] = []
        for i in rates.size():
            if rng.randi_range(0, 99) < rates[i]:
                changes.append(i)
        if changes.is_empty():
            changes.append(rng.rand_weighted(PackedFloat32Array(rates)))
        for i in changes:
            var key: String = ["max_hp","str","mag","skl","spd","luck","def","res"][i]
            u[key] = u.get(key,0) + 1
            if i == 0 and u.hp > 0:
                u.hp += 1
    else:
        Growth._grow(u, seed_value, {})


func trade(key: String, buy: bool) -> bool:
    if not GOODS.has(key) or cleared < GOODS[key][2]:
        return false
    var price: int = GOODS[key][1]
    var count: int = camp.inventory.get(key, 0)
    if buy:
        if 16 in camp.order:
            price = ceili(price * 0.95)
        if camp.gold < price:
            return false
        camp.gold -= price
        camp.inventory[key] = count + 1
    elif count > 0:
        camp.inventory[key] = count - 1
        camp.gold += floori(price * 0.4)
    else:
        return false
    return true


func heal(id: int) -> bool:
    if id not in camp.order or camp.inventory.get("potion", 0) < 1:
        return false
    var u: Dictionary = members[id]
    if u.hp <= 0 or u.hp >= u.max_hp:
        return false
    camp.inventory.potion -= 1
    u.hp = mini(u.max_hp, u.hp + 10)
    return true


func swap_weapon(id: int, spare: int) -> bool:
    if cleared < 4 or id not in camp.order:
        return false
    var u: Dictionary = members[id]
    var old := {}
    for key: String in ["weapon", "mt", "hit", "wt", "crit", "durability", "max_durability", "forge", "price"]:
        old[key] = u.get(key, 400 if key == "price" else 0)
    old.owner = id
    var replacement: Dictionary
    if spare == -1 and GOODS.has(u.kind) and camp.inventory.get(u.kind, 0) > 0:
        var item: Array = GOODS[u.kind]
        replacement = {"weapon":item[0], "mt":item[3], "hit":item[4], "wt":item[5], "crit":0,
            "durability":25, "max_durability":25, "forge":0, "price":item[1]}
        camp.inventory[u.kind] -= 1
    elif spare >= 0 and spare < camp.spares.size() and camp.spares[spare].owner == id:
        replacement = camp.spares.pop_at(spare)
        replacement.erase("owner")
    else:
        return false
    camp.spares.append(old)
    u.merge(replacement, true)
    return true


func cost(u: Dictionary, forge: bool) -> int:
    if forge:
        return [150, 300, 0][mini(2, u.forge)]
    var rate := 0.45 if 16 in camp.order else 0.5
    return ceili(u.get("price", 400) * rate * (u.max_durability - u.durability) / u.max_durability)


func smith(id: int, forge: bool) -> bool:
    if cleared < 4 or id not in camp.order:
        return false
    var u: Dictionary = members[id]
    var price := cost(u, forge)
    if price <= 0 or camp.gold < price:
        return false
    if forge:
        if camp.ore < u.forge + 1:
            return false
        u.forge += 1
        camp.ore -= u.forge
        if u.forge == 1:
            u.mt += 1
        else:
            u.hit += 5
            u.max_durability += 5
            u.durability += 5
    else:
        u.durability = u.max_durability
    camp.gold -= price
    return true


func pair_key(a: int, b: int) -> String:
    return "%02d_%02d" % [mini(a,b), maxi(a,b)]


func reason(a: int, b: int, activity: String) -> String:
    if a == b or a not in camp.order or b not in camp.order:
        return "请选择另一名成员"
    if activity != "walk" and (cleared < 4 or activity not in ["train", "meal"]):
        return "设施未开放"
    if camp.ap < 1:
        return "整备点不足"
    if camp.activities.has(activity + pair_key(a,b)):
        return "本期两人已参加"
    if activity == "train" and maxi(camp.sessions.get(a,0), camp.sessions.get(b,0)) >= 2:
        return "本期训练已满两次"
    return ""


func activity(a: int, b: int, action: String) -> bool:
    if reason(a,b,action) != "":
        return false
    var pair := pair_key(a,b)
    camp.ap -= 1
    camp.activities[action + pair] = true
    camp.bonds[pair] = camp.bonds.get(pair,0) + 5
    if action == "train":
        var levels: Array[int] = []
        for id: int in camp.order:
            levels.append(members[id].level)
        levels.sort()
        var count := mini(8, levels.size())
        var total := 0
        for i in count:
            total += levels[-1-i]
        var average := floori(float(total) / count)
        for id: int in [a,b]:
            var u: Dictionary = members[id]
            camp.sessions[id] = camp.sessions.get(id,0) + 1
            u.proficiency[u.kind] += 5
            if u.level < average:
                u.xp += 30
                if u.xp >= 100:
                    u.xp = 0 if u.level + 1 == average else u.xp - 100
                    level_up(u)
    camp.journal.append("%s与%s　%s　支援 +5" % [members[a].name, members[b].name,
        {"walk":"散步","train":"训练","meal":"共餐"}[action]])
    return true
