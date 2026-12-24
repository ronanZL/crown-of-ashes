extends RefCounted

const Data = preload("res://progression/cast_data.gd")
const STATS := ["max_hp", "str", "mag", "skl", "spd", "luck", "def", "res"]
const BASE_FIELDS := ["level"] + STATS + ["con", "mov"]
const REFERENCE_CAPS := [80, 40, 40, 40, 40, 40, 40, 40]
const FLYING := [15, 21, 25, 31]
const MOUNTED := [2, 3, 6, 16, 19, 22, 23, 30]
const SPRITES := ["prince", "roland", "elena", "bruno", "lia"]
const STAFF_USERS := [10, 18, 19, 28]

# 按 ID 索引。前五沿用试炼和第一章实值（布鲁诺铁斧威力 10）。
const EQUIPPED := [
    "", "晨誓", "守誓者", "白蔷薇", "铁斧", "铁弓",
    "铁枪", "见习法器", "理之法器", "钢枪", "光之法器",
    "铁剑", "青铜斧", "铁枪", "钢拳套", "钢剑",
    "钢弓", "铁剑", "光之法器", "理之法器", "银枪",
    "钢枪", "银斧", "理之法器", "银枪", "银枪",
    "龙石", "黑曜剑", "暗之法器", "钢拳套", "银枪",
    "铁枪", "青铜剑", "钢剑", "暗之法器",
]
# 类别、威力、命中、重量、耐久、暴击。法器普攻使用无限次魔弹。
const WEAPONS := {
    "晨誓": ["sword", 7, 95, 4, 25, 0],
    "守誓者": ["sword", 6, 90, 5, 25, 0],
    "白蔷薇": ["lance", 7, 90, 6, 25, 0],
    "铁斧": ["axe", 10, 75, 11, 25, 0],
    "铁弓": ["bow", 6, 85, 5, 25, 0],
    "铁枪": ["lance", 7, 80, 8, 25, 0],
    "钢枪": ["lance", 11, 75, 12, 20, 0],
    "铁剑": ["sword", 5, 90, 5, 25, 0],
    "青铜斧": ["axe", 7, 75, 9, 30, 0],
    "钢拳套": ["fist", 8, 85, 6, 20, 0],
    "钢剑": ["sword", 9, 80, 9, 20, 0],
    "钢弓": ["bow", 10, 75, 9, 20, 0],
    "银枪": ["lance", 15, 80, 10, 20, 0],
    "银斧": ["axe", 17, 75, 13, 20, 0],
    "黑曜剑": ["sword", 16, 75, 11, 15, 5],
    "青铜剑": ["sword", 4, 95, 3, 30, 0],
    "见习法器": ["magic", 3, 95, 2, 25, 0],
    "理之法器": ["magic", 4, 90, 4, 25, 0],
    "光之法器": ["magic", 3, 95, 3, 25, 0],
    "暗之法器": ["magic", 5, 85, 5, 25, 0],
    "龙石": ["dragon", 7, 85, 5, 25, 0],
}


static func make(id: int, pos: Vector2i) -> Dictionary:
    if not Data.MEMBERS.has(id):
        return {}
    var row: Dictionary = Data.MEMBERS[id]
    var weapon: String = EQUIPPED[id]
    var w: Array = WEAPONS[weapon]
    var u := {
        "id": id, "team": 0, "name": row.name, "role": row.role, "pos": pos,
        "sprite": SPRITES[id - 1] if id <= 5 else "hero_%02d" % id,
        "rank": "normal", "xp": 0, "acted": false,
        "mounted": id in MOUNTED, "flying": id in FLYING,
        "weapon": weapon, "kind": w[0], "mt": w[1], "hit": w[2], "wt": w[3],
        "durability": w[4], "max_durability": w[4], "crit": w[5],
        "min_range": 2 if w[0] == "bow" else 1,
        "max_range": 2 if w[0] in ["bow", "magic"] else 1,
        "magic": w[0] == "magic",
    }
    for i in BASE_FIELDS.size():
        u[BASE_FIELDS[i]] = row.base[i]
    u.hp = u.max_hp
    if id in STAFF_USERS:
        u.staff = {"weapon": "治疗杖", "kind": "staff", "durability": 25, "max_durability": 25}
    if id == 29:
        u.core_slots = 1
        u.growth_points = [0, 0, 0, 0, 0, 0, 0, 0]
    return u


# level 为本次升级前的等级。未列逐项职业修正时只用个人值。
static func rates_for(id: int, level: int, role: String) -> Array:
    var rates: Array = Data.MEMBERS[id].personal.duplicate()
    if id == 29:
        return rates
    if Data.CLASSES.has(role):
        for i in STATS.size():
            rates[i] += Data.CLASSES[role][i]
    if id == 12:
        var unlock := [5, 5, 41, 5, 5, 25, 15, 35]
        for i in STATS.size():
            if i != 2 and level >= unlock[i]:
                rates[i] += 5
    return rates


static func core_slots(level: int) -> int:
    return 1 + int(level >= 5) + int(level >= 15) + int(level >= 25) + int(level >= 35)


# 职业界面和战场可能先后读取旧档，两个入口必须补出相同的永久数据。
static func fill_missing(u: Dictionary) -> void:
    var template := make(u.id, u.get("pos", Vector2i.ZERO))
    if u.id == 29:
        var level: int = u.get("level", 1)
        template.core_slots = core_slots(level)
        for i in STATS.size():
            template.growth_points[i] = ((level - 1) * Data.MEMBERS[29].personal[i]) % 100
    template.hp = u.get("max_hp", template.max_hp)
    template.durability = u.get("max_durability", template.max_durability)
    u.merge(template)


static func caps_for(id: int) -> Array:
    var caps := REFERENCE_CAPS.duplicate()
    for i in STATS.size():
        caps[i] += Data.MEMBERS[id].cap_modifiers[i]
    return caps


static func profile(id: int) -> Dictionary:
    if not Data.MEMBERS.has(id):
        return {}
    var p: Dictionary = Data.MEMBERS[id].duplicate(true)
    p.id = id
    p.category = "常规" if id <= 19 or id >= 31 else ("条件" if id <= 25 else "隐藏")
    p.stat_keys = STATS.duplicate()
    p.initial = make(id, Vector2i.ZERO)
    p.rates = rates_for(id, p.initial.level, p.role)
    p.fixed = id == 29
    p.class_rates = Data.CLASSES.get(p.role, []).duplicate()
    p.caps = caps_for(id)
    p.pending = ["职业上限暂按 HP 80、其余 40 加个人修正。", "初始配装暂定。"]
    if p.class_rates.is_empty() and not p.fixed:
        p.pending.append("职业逐项成长未定，暂只计个人成长。")
    if id in [26, 29]:
        p.pending.append("独立上限未定，暂用通用参考值。")
    if id <= 3 or id == 12 or p.initial.kind in ["magic", "dragon"]:
        p.pending.append("专用武器或青铜斧耐久、法器魔弹与龙石参数暂定。")
    if id in STAFF_USERS:
        p.pending.append("治疗杖耐久暂定，默认装备法器用于攻击。")
    return p
