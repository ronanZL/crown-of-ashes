extends RefCounted

const Growth = preload("res://progression/growth.gd")
const Forge = preload("res://progression/forge.gd")
const Gear = preload("res://camp/gear.gd")
const Catalog = preload("res://camp/catalog.gd")
const Desk = preload("res://camp/career_desk.gd")
const SPECIAL := [3,7,10,15]
const TITLES := ["王冠坠落之夜","无旗之军","断桥","北风的孩子","借来的旗帜","消失的名字",
    "叛国者","开门的人","仁王的墓碑","北境的铁蹄","白榆城的第四十七日","黑翼之下",
    "父亲的敌人","没有王冠的国王","母亲的敌人","第八位英雄","最后的议会","北境远征","冰封王座","复仇的王冠"]
const ENDINGS := {"B":["唯一的旗帜","昨日的同伴","染血的黎明"],"C":["无星之环","圣城陷落","无王之国"],
    "S":["被遗忘的第八人","七塔共鸣","群星之约"]}
const REGIONS := ["王都","边村","断桥","北境","灰旗要塞","修道院","废堡","西门","白榆城",
    "雪地要塞","白榆旧城","黑翼峡谷","边境使团","王都档案馆","翡翠古森林","古代圣塔","议会厅","远征前线","最后防线","终战"]
const INCOME := [0,1200,1200,0,1200,1800,1800,0,1800,1800,0,2500,2500,2500,2500,0,0,3200,3200,0]
const FORGE_COST := [150,300,500,800,1200]
const ORE_PRICE := 500
const FIELD_REPAIR := 5
var featured := ""
const FORGE_TEXT := ["威力 +1","命中 +5，耐久与上限 +5","威力 +1，重量 -1","威力 +1，斧重量 -1","威力 +1，命中与暴击 +5，耐久与上限 +5"]
var goods := Catalog.items()
# M2 独立运行时成长表还没有这些成员。合入正式名册后优先使用 Growth。
const EARLY_RATES := {
    6:[85,60,0,45,35,25,60,20], 7:[55,5,85,60,45,50,10,65],
    8:[55,5,75,65,45,35,15,45], 9:[100,60,0,40,10,20,85,0],
    31:[60,40,10,50,75,50,15,60], 32:[75,55,5,70,75,55,30,25]
}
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
        "rare":0, "stock":{}, "claims":{}, "activities":{}, "sessions":{}, "cycle":-1, "settled":-1, "spares":[], "journal":[]})
    Desk.supply(camp,index+1)
    camp.get_or_add("collection",{})
    var order := []
    var ids := members.keys()
    ids.sort()
    for id: int in camp.order + ids:
        if members.has(id) and id not in order and not flags.get("dead_%02d" % id, false):
            order.append(id)
            prepare_weapon(members[id])
    camp.order = order
    # 2、6、9 章后紧接历史视角，14 章后和议会前各有独立周期。
    var cycle := index-1 if index in [2,6,9,19] else index
    if cycle > camp.cycle:
        camp.cycle = cycle
        camp.ap = ap_limit()
        camp.activities = {}
        camp.sessions = {}
        camp.stock = {}
        camp.bounties = 0
    if index > camp.settled:
        camp.settled = index
        if index == 6:
            camp.inventory.promotion = camp.inventory.get("promotion",0) + 2
            camp.journal.append("出发前补给　晋升之证 +2")
        if INCOME[index] > 0:
            var deployed: Array = camp.get("deployed",order)
            var pay: int = INCOME[index]
            if 16 in deployed:
                pay = floori(pay*1.05)
            camp.gold += pay
            camp.ore += 3
            if index in [8,11,13,14,17,18]:
                camp.rare += 1
            for id: int in order:
                if id in deployed:
                    Gear.recover(party[id])
            camp.journal.append("%s　军饷 +%d 金　普通矿 +3" % [title(index),pay])
    if index == 3:
        recruit(31)
    record_collection()
    # 同周期的相邻章节共享特卖，不随收藏增长或买卖重抽。
    var offers: Array[String] = []
    for key: String in goods:
        if Catalog.requirement(key) > 0 and goods[key][2] <= camp.cycle:
            offers.append(key)
    featured = "" if offers.is_empty() else offers[camp.cycle % offers.size()]


func title(index: int) -> String:
    if index == 9 and flags.get("route9",flags.get("route_9","A")) == "B":
        return "黄金的港口"
    var route: String = flags.get("route","A")
    if index >= 17 and ENDINGS.has(route):
        return ENDINGS[route][index-17]
    return TITLES[index]


func region(index: int) -> String:
    return "黄金港" if index == 9 and flags.get("route9",flags.get("route_9","A")) == "B" else REGIONS[index]


func ap_limit() -> int:
    return 5 if cleared >= 15 else (4 if cleared >= 10 else 3)


# 主控在真实战斗胜利后传入唯一战斗编号和开战时的周期。
func bounty(id: String, cycle: int) -> int:
    if cleared < 4 or cleared == 19 or id == "" or cycle != camp.cycle:
        return 0
    if camp.claims.has(id) or camp.get("bounties",0) >= 2:
        return 0
    var pay := 300 if camp.get("bounties",0) == 0 else 150
    camp.claims[id] = true
    camp.bounties = camp.get("bounties",0) + 1
    camp.gold += pay
    camp.ore += 2
    camp.journal.append("悬赏　+%d 金　普通矿 +2" % pay)
    return pay


func prepare_weapon(u: Dictionary) -> void:
    Gear.qualify(u)
    Gear.prepare(u)
    u.merge({"xp":0,"level":1})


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


# 旧档按现有实物补记。收藏只记录取得过的目录键，借用品与精锻等级不增加种数。
func record_collection() -> void:
    for key: String in camp.inventory:
        if camp.inventory[key] > 0 and goods.has(key):
            camp.collection[key] = true
    var items: Array = camp.spares.duplicate()
    for id: int in camp.order:
        var u: Dictionary = members[id]
        items.append(u)
        items.append_array(u.bag)
        items.append_array(u.get("career",{}).get("reserve",[]))
        for slot: String in Gear.SLOTS:
            if goods.has(u[slot]):
                camp.collection[u[slot]] = true
    for item: Dictionary in items:
        if item.get("loan",false):
            continue
        for field: String in ["supply","item_key","rune"]:
            var key: String = item.get(field,"")
            if goods.has(key):
                camp.collection[key] = true


func locked(key: String) -> String:
    if not goods.has(key):
        return "未知物资"
    if cleared < goods[key][2]:
        return "完成第 %d 章后开放" % goods[key][2]
    var required := Catalog.requirement(key)
    if required > camp.collection.size():
        return "需收集 %d 种（已有 %d）" % [required,camp.collection.size()]
    return ""


func available(key: String) -> int:
    if locked(key) != "":
        return 0
    var limit := Catalog.limit(key,cleared)
    return -1 if limit < 0 else maxi(0,limit-camp.stock.get(key,0))


func price(key: String) -> int:
    var value: int = goods[key][1]
    if key == featured:
        value -= 100
    return ceili(value*0.95) if 16 in camp.order else value


func buy_ore() -> bool:
    if cleared < 4 or camp.stock.has("@ore") or camp.gold < ORE_PRICE:
        return false
    camp.gold -= ORE_PRICE
    camp.ore += 1
    camp.stock["@ore"] = 1
    return true


func patch_cost(id: int) -> int:
    if cleared < 4 or id not in camp.order or camp.stock.has("@patch"):
        return 0
    var u: Dictionary = members[id]
    if cost(u,false) <= 0 or u.max_durability - u.durability < FIELD_REPAIR:
        return 0
    return ceili(u.price * (0.45 if 16 in camp.order else 0.5) * FIELD_REPAIR / u.max_durability)


func patch_weapon(id: int) -> bool:
    var charge := patch_cost(id)
    if charge <= 0 or camp.gold < charge:
        return false
    camp.gold -= charge
    members[id].durability += FIELD_REPAIR
    camp.stock["@patch"] = 1
    return true


func trade(key: String, buy: bool) -> bool:
    if not goods.has(key) or cleared < goods[key][2]:
        return false
    var count: int = camp.inventory.get(key,0)
    if buy:
        if available(key) == 0 or camp.gold < price(key):
            return false
        camp.gold -= price(key)
        if available(key) > 0:
            camp.stock[key] = camp.stock.get(key,0)+1
        camp.inventory[key] = count+1
        camp.collection[key] = true
    elif count > 0:
        camp.collection[key] = true
        camp.inventory[key] = count-1
        camp.gold += floori(goods[key][1]*0.4)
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


func swap_weapon(id: int, spare: int, key: String = "", pack: bool = false) -> bool:
    if cleared < 4 or id not in camp.order:
        return false
    var u: Dictionary = members[id]
    if pack and u.bag.size() >= 4:
        return false
    var w: Dictionary
    if spare == -1:
        if key == "":
            key = u.kind
        if not goods.has(key) or goods[key].size() <= 3 or camp.inventory.get(key,0) < 1:
            return false
        w = Gear.build(key,goods[key])
    elif spare >= 0 and spare < camp.spares.size():
        w = camp.spares[spare].duplicate()
        if w.get("owner",0) not in [0,id]:
            return false
        if not w.has("kind"):
            # 旧版个人行囊未记录武器类型，沿用原主武器类别。
            w.merge(Gear.current(u))
            w.item_key = ""
            w.bound = id
    else:
        return false
    if Gear.reason(u,w) != "":
        return false
    if spare == -1:
        camp.inventory[key] -= 1
    else:
        camp.spares.remove_at(spare)
    if pack:
        u.bag.append(w)
    else:
        store_weapon(u,Gear.current(u))
        Gear.wield(u,w)
    return true


func store_weapon(u: Dictionary, w: Dictionary) -> void:
    if w.item_key == "career_loan":
        u.career.loan_uses[w.kind] = w.durability
        return
    if w.item_key == "loan" or w.get("loan",false):
        return
    w.owner = u.id if w.item_key == "" or w.bound != 0 else 0
    camp.spares.append(w)


func resale(w: Dictionary) -> int:
    if w.get("item_key","") in ["","loan","career_loan"] or w.get("loan",false) or w.get("bound",0) != 0 or w.get("rune","") != "":
        return 0
    return floori(w.price*0.4*w.durability/maxi(1,w.max_durability))


func sell_spare(index: int) -> bool:
    if index < 0 or index >= camp.spares.size() or resale(camp.spares[index]) <= 0:
        return false
    camp.gold += resale(camp.spares.pop_at(index))
    return true


func pack_item(id: int, key: String) -> bool:
    if id not in camp.order or key not in Gear.SUPPLIES or camp.inventory.get(key,0) < 1:
        return false
    if members[id].bag.size() >= 4:
        return false
    camp.inventory[key] -= 1
    members[id].bag.append({"supply":key})
    return true


func unpack(id: int, index: int) -> bool:
    if id not in camp.order or index < 0 or index >= members[id].bag.size():
        return false
    var u: Dictionary = members[id]
    var item: Dictionary = u.bag[index]
    if item.get("loan",false):
        return false
    u.bag.remove_at(index)
    if item.has("weapon"):
        store_weapon(u,item)
    else:
        camp.inventory[item.supply] = camp.inventory.get(item.supply,0)+1
    return true


func study(id: int, key: String) -> bool:
    if id not in camp.order or key not in Catalog.BOOKS or camp.inventory.get(key,0) < 1:
        return false
    var u: Dictionary = members[id]
    var school := key.trim_suffix("_text") if key.ends_with("_text") else Gear.Weapons.school(u.role,u.kind)
    if school not in Gear.Weapons.allowed(u.role) or not u.proficiency.has(school) or u.proficiency[school] >= 600:
        return false
    camp.inventory[key] -= 1
    Gear.Careers.train(u,school,20 if key.ends_with("_text") else (10 if key=="book" else 40))
    Gear.qualify(u)
    return true


func wear(id: int, slot: String, key: String) -> bool:
    if id not in camp.order or cleared < (10 if slot == "mount" else 4):
        return false
    return Gear.change(members[id],camp,slot,key)


func forge_cap() -> int:
    if cleared < 4:
        return 0
    return 5 if cleared >= 14 else (4 if cleared >= 10 else (3 if cleared >= 8 else 2))


func cost(u: Dictionary, forge: bool) -> int:
    if u.get("loan",false) or u.item_key == "loan":
        return 0
    if forge:
        return FORGE_COST[u.forge] if u.forge < forge_cap() else 0
    var rate := 0.45 if 16 in camp.order else 0.5
    return ceili(u.price*rate*(u.max_durability-u.durability)/u.max_durability)


func rare_cost(u: Dictionary, forge: bool) -> int:
    return int(u.forge >= 3) if forge else int(u.price >= 1600)


func smith(id: int, forge: bool) -> bool:
    if cleared < 4 or id not in camp.order:
        return false
    var u: Dictionary = members[id]
    var charge := cost(u,forge)
    var rare := rare_cost(u,forge)
    if charge <= 0 or camp.gold < charge or camp.rare < rare:
        return false
    if forge:
        if camp.ore < u.forge+1:
            return false
        Forge.upgrade(u)
        camp.ore -= u.forge
    else:
        u.durability = u.max_durability
    camp.gold -= charge
    camp.rare -= rare
    return true


func branches(u: Dictionary) -> Array:
    if cleared < 8 or u.forge < 3 or u.item_key not in Catalog.KINDS or u.rune != "":
        return []
    return Catalog.REFORGE[u.item_key].duplicate()


func branch(id: int, key: String) -> bool:
    if id not in camp.order or camp.gold < 600 or camp.ore < 3:
        return false
    var u: Dictionary = members[id]
    if key not in branches(u):
        return false
    var w := Gear.build(key,goods[key])
    w.bound = u.bound
    if Gear.reason(u,w) != "":
        return false
    w.forge = 1
    w.mt += 1
    w.durability = floori(float(u.durability)*w.max_durability/u.max_durability)
    Gear.wield(u,w)
    camp.collection[key] = true
    camp.gold -= 600
    camp.ore -= 3
    return true


func rune(id: int, key: String) -> bool:
    if cleared < 10 or id not in camp.order:
        return false
    var u: Dictionary = members[id]
    if u.get("loan",false) or u.item_key == "loan":
        return false
    if key == "":
        if u.rune == "" or camp.gold < 150:
            return false
        camp.gold -= 150
        camp.inventory[u.rune] = camp.inventory.get(u.rune,0)+1
        if u.rune != "light":
            for stat: String in Catalog.RUNES[u.rune]:
                u[stat] -= Catalog.RUNES[u.rune][stat]
        else:
            u.wt += u.light_delta
            u.light_delta = 0
    else:
        if key not in Catalog.RUNES or u.rune != "" or camp.inventory.get(key,0) <= 0:
            return false
        camp.inventory[key] -= 1
        if key != "light":
            for stat: String in Catalog.RUNES[key]:
                u[stat] += Catalog.RUNES[key][stat]
        else:
            u.light_delta = clampi(u.wt-u.gear_bonus.get("wt",0)-1,0,2)
            u.wt -= u.light_delta
    u.rune = key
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
            Gear.Careers.train(u,u.kind,5)
            Gear.qualify(u)
            if u.level < average:
                u.xp += 30
                if u.xp >= 100:
                    u.xp = 0 if u.level + 1 == average else u.xp - 100
                    level_up(u)
    camp.journal.append("%s与%s　%s　支援 +5" % [members[a].name, members[b].name,
        {"walk":"散步","train":"训练","meal":"共餐"}[action]])
    return true
