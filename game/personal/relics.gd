extends RefCounted

const Careers = preload("res://progression/careers.gd")
const Stories = preload("res://personal/stories.gd")
const FIELDS := Careers.Weapons.FIELDS + ["personal_owner", "sellable", "enchantable"]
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
    return u.get("staff", {}) if u.id == 18 else u


static func equipped(u: Dictionary) -> bool:
    return TABLE.has(u.id) and slot(u).get("weapon", "") == title(u.id)


static func item(id: int, tier: int) -> Dictionary:
    if not TABLE.has(id):
        return {}
    var kind: String = TABLE[id][0]
    var values: Array = TABLE[id][clampi(tier, 0, 3) + 1]
    return {"weapon": title(id), "kind": kind, "mt": values[0], "hit": values[1],
        "wt": values[2], "crit": 0, "magic": kind == "magic", "personal_owner": id,
        "sellable": false, "enchantable": false, "durability": 25, "max_durability": 25,
        "min_range": 2 if kind == "bow" else 1, "max_range": 2 if kind in ["bow", "magic"] else 1}


static func _replace(dest: Dictionary, source: Dictionary) -> Dictionary:
    var old := {}
    for key: String in FIELDS:
        if dest.has(key):
            old[key] = dest[key]
            dest.erase(key)
    dest.merge(source)
    return old


# 实物仅在当前槽、转职保管栏或个人保管栏之一。切换不会刷新耐久。
static func _reserve(u: Dictionary) -> Dictionary:
    for w: Dictionary in u.get("career", {}).get("reserve", []):
        if w.get("weapon") == title(u.id):
            return w
    return {}


static func sync(u: Dictionary, chapter: int) -> void:
    if not TABLE.has(u.id):
        return
    var p: Dictionary = u.personal
    if not equipped(u) and u.get("personal_owner") == u.id:
        for key: String in ["personal_owner", "sellable", "enchantable"]:
            u.erase(key)
    var held := slot(u) if equipped(u) else _reserve(u)
    if not held.is_empty() or p.has("stored"):
        p.claimed = true
    if not p.get("claimed", false):
        return
    var level: int = u.get("level", 1)
    var tier := int(p.done) + int(level >= 15) + int(level >= 25)
    if u.id == 1:
        tier = int(chapter >= 4) + int(chapter >= 8) + int(chapter >= 13)
    p.tier = maxi(p.get("tier", 0), tier)
    if held.is_empty():
        held = p.get("stored", {})
    if not held.is_empty():
        var data := item(u.id, p.tier)
        for key: String in ["mt", "hit", "wt", "personal_owner", "sellable", "enchantable"]:
            held[key] = data[key]


static func reason(u: Dictionary, action: String) -> String:
    if not TABLE.has(u.id):
        return "没有专属装备"
    var p: Dictionary = u.personal
    if action == "claim":
        if p.get("claimed", false):
            return "已领取"
        return "" if p.done else "完成个人任务后领取"
    if action == "equip":
        if equipped(u):
            return "已装备"
        if not p.has("stored"):
            return "尚未领取或由转职柜台保管"
        if Careers.rank(u, TABLE[u.id][0]).is_empty():
            return "职业不允许此武器"
        return ""
    if action == "remove":
        if p.has("spare") and p.spare.has("kind") and Careers.rank(u, p.spare.kind).is_empty():
            return "当前职业无法使用备用装备"
        return "" if equipped(u) and p.has("spare") else "请先在整备中选择替换装备"
    return "未知装备操作"


static func perform(u: Dictionary, action: String, chapter: int) -> void:
    var p: Dictionary = u.personal
    match action:
        "claim":
            p.claimed = true
            p.stored = item(u.id, 0)
        "equip":
            if u.id == 18:
                u.get_or_add("staff", {})
            p.spare = _replace(slot(u), p.stored)
            p.erase("stored")
        "remove":
            p.stored = _replace(slot(u), p.spare)
            p.erase("spare")
    sync(u, chapter)


# 前三人初始即持有专武。由外部背包转入一把普通、已通过物品资格检查的替换武器。
static func store_with_replacement(u: Dictionary, bag: Array, index: int) -> bool:
    if not equipped(u) or u.id > 3 or not u.has("personal") or u.personal.has("spare"):
        return false
    if index < 0 or index >= bag.size() or not bag[index] is Dictionary:
        return false
    var w: Dictionary = bag[index]
    if not w.has_all(["weapon", "kind", "mt", "hit", "wt", "crit", "min_range", "max_range",
            "durability", "max_durability"]) or owner(w.weapon) != 0 or w.get("loan", false):
        return false
    if Careers.rank(u, w.kind).is_empty():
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
