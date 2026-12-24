extends RefCounted

const Data = preload("res://progression/career_data.gd")
const KINDS := {"剑": "sword", "枪": "lance", "斧": "axe", "弓": "bow", "拳": "fist",
    "理": "reason", "光": "light", "暗": "dark", "杖": "staff", "龙": "dragon", "古": "ancient"}
const GRADES := ["E", "D", "C", "B", "A", "S", "SS"]
const POINTS := [0, 30, 80, 150, 250, 400, 600]
const MASTER := ["未入门", "入门", "熟练", "精通", "大师"]
const MILESTONES := [0, 1, 30, 80, 150]
const FIELDS := ["weapon", "kind", "magic", "mt", "hit", "wt", "crit", "min_range",
    "max_range", "durability", "max_durability", "forge", "forge_level", "rune", "loan"]
const MAGIC := ["reason", "light", "dark", "ancient"]


static func prepare(u: Dictionary, initial: String) -> void:
    if u.get("proficiency") is String:
        initial = u.proficiency
        u.proficiency = {}
    var points: Dictionary = u.get_or_add("proficiency", {})
    if points.has("magic"):
        var key := school(u.role, "magic")
        if key in ["reason", "light", "dark"] and not points.has(key):
            points[key] = points.magic
            points.erase("magic")
    var text := initial.replace("格斗", "拳")
    for symbol: String in KINDS:
        var kind: String = KINDS[symbol]
        if kind in ["dragon", "ancient"]:
            continue
        var index := text.find(symbol)
        var grade := GRADES.find(text.substr(index + 1, 1)) if index >= 0 else -1
        points.get_or_add(kind, POINTS[maxi(grade, 0)])
        if points[kind] is String:
            points[kind] = POINTS[maxi(0, GRADES.find(points[kind]))]
        if points[kind] >= 600 and u.career.specialty.is_empty():
            u.career.specialty = kind
    var mastery: Dictionary = u.get_or_add("mastery", {})
    mastery.get_or_add(u.role, 0)
    if mastery[u.role] is String:
        mastery[u.role] = MILESTONES[maxi(0, MASTER.find(mastery[u.role]))]


static func allowed(role: String) -> Array:
    var result := []
    for symbol: String in Data.row(role)[1]:
        result.append(KINDS[symbol])
    return result


static func school(role: String, kind: String) -> String:
    if kind == "magic":
        for key: String in allowed(role):
            if key in MAGIC:
                return key
    return kind


static func grade(points: int, thresholds: Array, names: Array) -> String:
    for i in range(names.size() - 1, -1, -1):
        if points >= thresholds[i]:
            return names[i]
    return names[0]


static func status(u: Dictionary, role: String) -> Dictionary:
    var result := {}
    for key: String in allowed(role):
        var points: int = u.proficiency.get(key, 0)
        var limit := 600 if Data.ADVANCED.has(role) else 250
        if key in ["dragon", "ancient"]:
            result[key] = {"rank": "专用", "cap": "专用", "points": 0}
            continue
        if not u.career.specialty.is_empty() and u.career.specialty != key:
            limit = mini(limit, 400)
        result[key] = {"rank": grade(mini(points, limit), POINTS, GRADES),
            "cap": grade(limit, POINTS, GRADES), "points": points}
    return result


# Q261。仅当现有武器不适用时借用训练武器，原装备独立保管。借用品不能出售。
static func switch_weapon(u: Dictionary, old_role: String) -> void:
    var kinds := allowed(u.role)
    var reserve: Array = u.career.reserve
    var current := school(old_role, u.kind)
    if u.get("loan", false):
        u.career.loan_uses[u.kind] = u.durability
    elif current in kinds:
        return
    else:
        var saved := {"school": current}
        for key: String in FIELDS:
            if u.has(key):
                saved[key] = u[key]
        reserve.push_front(saved)
    for key: String in FIELDS:
        u.erase(key)
    for i in reserve.size():
        if reserve[i].school in kinds:
            var restored: Dictionary = reserve.pop_at(i)
            restored.erase("school")
            u.merge(restored)
            return
    var target: String = kinds[0] if kinds[0] != "staff" else kinds[1]
    var magic := target in MAGIC
    var kind := "magic" if magic else target
    var names := {"sword": "木剑", "axe": "训练斧", "lance": "训练枪", "bow": "训练弓",
        "fist": "训练拳套", "magic": "训练法器"}
    u.merge({"weapon": names[kind], "kind": kind, "magic": magic, "loan": true,
        "mt": 2, "hit": 100, "wt": 2, "crit": 0, "min_range": 2 if kind == "bow" else 1,
        "max_range": 2 if magic or kind == "bow" else 1, "max_durability": 30,
        "durability": u.career.loan_uses.get(kind, 30)})
