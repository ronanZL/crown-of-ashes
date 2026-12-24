extends RefCounted

const Careers = preload("res://progression/careers.gd")
const Forge = preload("res://progression/forge.gd")
const Stories = preload("res://personal/stories.gd")
const EXTRA := {"item_key": "", "price": 400, "rune": "", "light_delta": 0, "bound": 0,
    "required": 0, "forge": 0, "magic": false}
const FIELDS := Careers.Weapons.FIELDS + ["personal_owner", "sellable", "enchantable",
    "price", "item_key", "light_delta", "bound", "required"]
# 威力、命中、重量。无相、金雀、赎罪按 Q158，其余暂定。前三把沿用试炼。
const TABLE := {
    1: ["sword", [7,95,4], [8,95,4], [10,95,4], [12,95,4]],
    2: ["sword", [6,90,5], [8,90,5], [10,95,5], [12,95,5]],
    3: ["lance", [7,90,6], [9,90,6], [11,90,5], [13,95,5]],
    10: ["magic", [3,95,3], [5,95,3], [7,95,3], [9,95,3]],
    14: ["fist", [5,90,3], [7,90,3], [9,95,3], [11,95,3]],
    16: ["bow", [7,85,5], [9,90,5], [11,90,4], [13,90,4]],
    18: ["staff", [5,100,3], [7,100,3], [9,100,3], [11,100,3]],
    19: ["magic", [5,95,3], [7,95,3], [9,95,3], [11,95,3]],
    20: ["axe", [12,70,15], [14,75,15], [16,80,14], [18,80,14]],
    21: ["lance", [10,80,9], [12,85,9], [14,85,8], [16,90,8]],
    25: ["lance", [15,80,10], [16,85,10], [17,85,9], [18,90,9]],
    26: ["dragon", [7,85,5], [9,85,5], [11,90,5], [13,90,5]],
}


static func owner(weapon: String) -> int:
    for id: int in TABLE:
        if title(id) == weapon:
            return id
    return 0


static func title(id: int) -> String:
    return Stories.ROWS[id].gear.get_slice("·", 0) if TABLE.has(id) else ""


static func slot(u: Dictionary) -> Dictionary:
    # 旧名册莉赛特有独立杖槽。Gear 行囊使用与攻击武器一致的平铺槽。
    if u.id == 18 and u.get("weapon") != title(18) and (
            not u.has("bag") or u.get("staff", {}).get("weapon") == title(18)):
        return u.get("staff", {})
    return u


static func equipped(u: Dictionary) -> bool:
    return TABLE.has(u.id) and slot(u).get("weapon", "") == title(u.id)


static func item(id: int, tier: int) -> Dictionary:
    if not TABLE.has(id):
        return {}
    var kind: String = TABLE[id][0]
    var values: Array = TABLE[id][clampi(tier, 0, 3) + 1]
    return {"weapon": title(id), "kind": kind, "mt": values[0], "hit": values[1],
        "wt": values[2], "crit": 0, "magic": kind == "magic", "personal_owner": id,
        "item_key": "", "price": 400, "rune": "", "light_delta": 0, "forge": 0, "bound": id, "required": 0,
        "sellable": false, "enchantable": false, "durability": 25, "max_durability": 25,
        "min_range": 2 if kind == "bow" else 1, "max_range": 2 if kind in ["bow", "magic"] else 1}


static func _replace(dest: Dictionary, source: Dictionary) -> Dictionary:
    var old := {}
    for key: String in FIELDS:
        if dest.has(key):
            old[key] = dest[key]
            dest.erase(key)
    var armor_weight: int = dest.get("gear_bonus", {}).get("wt", 0)
    if old.has("wt"):
        old.wt -= armor_weight
        old.merge(EXTRA)
    for key: String in FIELDS:
        if source.has(key):
            dest[key] = source[key]
    if dest.has("wt"):
        dest.wt += armor_weight
        dest.merge(EXTRA)
    return old


# 只保存位置查询结果到局部变量，避免将单位引用写入存档。
static func locate(u: Dictionary, camp: Dictionary) -> Array:
    var found := []
    if equipped(u):
        found.append({"where": "active", "w": slot(u)})
    var p: Dictionary = u.personal
    var pools := {"bag": u.get("bag", []), "spares": camp.get("spares", []),
        "reserve": u.get("career", {}).get("reserve", []), "stored": [p.get("stored", {})]}
    for name: String in pools:
        var items: Array = pools[name]
        for i in items.size():
            if items[i] is Dictionary and items[i].get("weapon", "") == title(u.id):
                found.append({"where": name, "w": items[i], "items": items, "index": i})
    return found


static func _belongs(u: Dictionary, w: Dictionary) -> bool:
    for key: String in ["bound", "owner", "personal_owner"]:
        if w.get(key, 0) not in [0, u.id]:
            return false
    return true


static func sync(u: Dictionary, chapter: int, camp: Dictionary = {}) -> void:
    if not TABLE.has(u.id):
        return
    var p: Dictionary = u.personal
    if not equipped(u) and u.get("personal_owner") == u.id:
        for key: String in ["personal_owner", "sellable", "enchantable"]:
            u.erase(key)
    var found := locate(u, camp)
    if not found.is_empty():
        p.claimed = true
    if not p.get("claimed", false):
        return
    var level: int = u.get("level", 1)
    var tier := int(p.done) + int(level >= 15) + int(level >= 25)
    if u.id == 1:
        tier = int(chapter >= 4) + int(chapter >= 8) + int(chapter >= 13)
    p.tier = maxi(p.get("tier", 0), tier)
    if found.size() != 1 or not _belongs(u, found[0].w):
        return
    var held: Dictionary = found[0].w
    var data := item(u.id, p.tier)
    # 在全新的阶段模板上重放强化，只覆盖阶段属性，保留实物耐久和暴击。
    for rank in clampi(held.get("forge", 0), 0, 5):
        Forge.upgrade(data)
    held.merge(data)
    for key: String in ["mt", "hit", "wt", "personal_owner", "sellable", "enchantable", "bound", "item_key"]:
        held[key] = data[key]
    if is_same(held, u):
        held.wt += u.get("gear_bonus", {}).get("wt", 0)
    if found[0].where == "spares":
        held.owner = u.id


static func _allowed(u: Dictionary, w: Dictionary) -> bool:
    if not _belongs(u, w) or w.get("loan", false) or not w.has("kind"):
        return false
    if u.has("allowed_kinds") and w.kind not in u.allowed_kinds:
        return false
    var rank := Careers.rank(u, w.kind)
    if rank.is_empty():
        return false
    var grades := {"E": 0, "D": 30, "C": 80, "B": 150, "A": 250, "S": 400, "SS": 600, "专用": 600}
    var cap: int = mini(grades[rank], u.get("rank_caps", {}).get(w.kind, 600))
    return w.get("required", 0) <= mini(cap, u.get("proficiency", {}).get(w.kind, cap))


static func replacement(u: Dictionary) -> int:
    var bag: Array = u.get("bag", [])
    for i in bag.size():
        if not bag[i] is Dictionary:
            continue
        var w: Dictionary = bag[i]
        if w.has_all(["weapon", "kind", "mt", "hit", "wt", "crit", "min_range", "max_range",
                "durability", "max_durability"]) and owner(w.weapon) == 0 and _allowed(u, w):
            return i
    return -1


static func reason(u: Dictionary, action: String, camp: Dictionary = {}) -> String:
    if not TABLE.has(u.id):
        return "没有专属装备"
    var p: Dictionary = u.personal
    var found := locate(u, camp)
    if found.size() > 1:
        return "存在同名专武，请先核对装备记录"
    if not found.is_empty() and not _belongs(u, found[0].w):
        return "装备绑定记录冲突"
    if action == "claim":
        if p.get("claimed", false) or not found.is_empty():
            return "已领取"
        return "" if p.done else "完成个人任务后领取"
    if action == "equip":
        if equipped(u):
            return "已装备"
        if found.is_empty() or found[0].where == "reserve":
            return "尚未领取或由转职柜台保管"
        if not _allowed(u, found[0].w):
            return "职业或熟练度不符"
        if u.get("loan", false):
            return "请先归还借用武器"
        if found[0].where == "stored" and p.has("spare"):
            return "已有备用武器，请先整理行囊"
        return ""
    if action == "remove" and equipped(u):
        if p.has("spare"):
            return "" if _allowed(u, p.spare) else "当前职业无法使用备用装备"
        return "" if replacement(u) >= 0 else "请先将可用的替换武器放入行囊"
    return "未知装备操作"


static func perform(u: Dictionary, action: String, chapter: int, camp: Dictionary = {}) -> void:
    if not reason(u, action, camp).is_empty():
        return
    var p: Dictionary = u.personal
    match action:
        "claim":
            p.claimed = true
            p.stored = item(u.id, 0)
        "equip":
            var source: Dictionary = locate(u, camp)[0]
            var old := _replace(slot(u), source.w)
            if source.where == "stored":
                p.spare = old
                p.erase("stored")
            else:
                if source.where == "spares":
                    old.owner = u.id if old.item_key == "" or old.bound != 0 else 0
                source.items[source.index] = old
        "remove":
            if p.has("spare"):
                p.stored = _replace(slot(u), p.spare)
                p.erase("spare")
            else:
                var i := replacement(u)
                u.bag[i] = _replace(slot(u), u.bag[i])
    sync(u, chapter, camp)


# 前三人初始即持有专武。由外部背包转入一把普通、已通过物品资格检查的替换武器。
static func store_with_replacement(u: Dictionary, bag: Array, index: int) -> bool:
    if not equipped(u) or u.id > 3 or not u.has("personal") or u.personal.has("spare") or (
            u.personal.has("stored") or locate(u, {}).size() != 1):
        return false
    if index < 0 or index >= bag.size() or not bag[index] is Dictionary:
        return false
    var w: Dictionary = bag[index]
    if not w.has_all(["weapon", "kind", "mt", "hit", "wt", "crit", "min_range", "max_range",
            "durability", "max_durability"]) or owner(w.weapon) != 0 or w.get("loan", false):
        return false
    if not _allowed(u, w):
        return false
    var values := {}
    for key: String in FIELDS:
        if w.has(key):
            values[key] = w[key]
    u.personal.stored = _replace(u, values)
    bag.remove_at(index)
    return true


# 提供给主动战技目录，命中、次数、费用统一由战斗层执行。特殊战技不触发速度追击。
static func art(u: Dictionary) -> Dictionary:
    if not equipped(u) or u.get("personal", {}).get("tier", 0) != 3:
        return {}
    var result := {"durability": 4, "min_range": 1, "max_range": 1, "hits": 1,
        "attack": 0, "hit": 0, "follow": false}
    match u.id:
        14: result.merge({"name": "无相连掌", "hits": 2, "attack": -3}, true)
        16: result.merge({"name": "金雀远射", "min_range": 3, "max_range": 3, "hit": 10}, true)
        20: result.merge({"name": "赎罪重击", "attack": 6, "hit": -5}, true)
        _: return {}
    result.reason = "耐久不足" if u.get("durability", 0) < result.durability else ""
    return result
