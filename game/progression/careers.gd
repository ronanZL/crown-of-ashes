extends RefCounted

const Roster = preload("res://progression/roster.gd")
const Data = preload("res://progression/career_data.gd")
const Weapons = preload("res://progression/career_weapons.gd")
const ATTRIBUTES := Roster.STATS + ["mov"]
const LABELS := ["HP", "力", "魔", "技", "速", "运", "防", "抗", "移"]
# 暂定首次晋升奖励与特殊证书。camp.certificates 使用中文名，camp.toby_fist 解锁隐藏适性。
# options 的 id 为职业名，chapter 传即将出战的章节。战斗中调用须标记 camp.in_battle。
const PROMOTION := {"max_hp": 2, "skl": 1}
const SPECIAL := {"破誓者": "失落的契约", "龙族战士": "龙血结晶"}
const CARRY := ["role", "career", "mounted", "flying", "armored", "dragon"]


static func _valid(u: Dictionary) -> bool:
    return u.get("team", 0) == 0 and not u.get("temporary", false) and Roster.Data.MEMBERS.has(u.get("id"))


static func prepare(u: Dictionary) -> void:
    if not _valid(u):
        return
    var initial: Dictionary = Roster.Data.MEMBERS[u.id]
    var role: String = u.get("role", initial.role)
    u.get_or_add("flying", _flying(role))
    u.get_or_add("mounted", role in Data.MOUNTED)
    Roster.fill_missing(u)
    if u.role == "流亡王子":
        u.role = "王族剑士"
    if Data.row(u.role).is_empty():
        return
    var career: Dictionary = u.get_or_add("career", {})
    career.merge({"overflow": {}, "specialty": "", "reserve": [], "loan_uses": {},
        "promoted": Data.ADVANCED.has(u.role), "changed": u.role != initial.role,
        "qualified": {}})
    if Data.ADVANCED.has(u.role):
        career.promoted = true
    if SPECIAL.has(u.role):
        career.qualified[u.role] = true
    u.get_or_add("armored", Data.row(u.role)[0] == "重甲")
    u.get_or_add("dragon", u.role in Data.WYVERN or u.id == 26)
    Weapons.prepare(u, initial.proficiency)


static func _flying(role: String) -> bool:
    return role in Data.PEGASUS or role in Data.GRIFFIN or role in Data.WYVERN


static func _snapshot(unit: Dictionary) -> Dictionary:
    if not _valid(unit):
        return {}
    var u := unit.duplicate(true)
    prepare(u)
    return {} if Data.row(u.role).is_empty() else u


static func train(u: Dictionary, kind: String, points: int) -> void:
    if points <= 0 or not _valid(u):
        return
    prepare(u)
    if Data.row(u.role).is_empty():
        return
    var key := Weapons.school(u.role, kind)
    if key not in Weapons.allowed(u.role):
        return
    u.mastery[u.role] = mini(150, u.mastery[u.role] + points)
    if not u.proficiency.has(key):
        return
    u.proficiency[key] = mini(600, u.proficiency[key] + points)
    if u.proficiency[key] == 600 and u.career.specialty.is_empty():
        u.career.specialty = key


static func rank(unit: Dictionary, kind: String) -> String:
    var u := _snapshot(unit)
    if u.is_empty():
        return ""
    var key := Weapons.school(u.role, kind)
    return Weapons.status(u, u.role).get(key, {}).get("rank", "")


# 界面读取当前职业或路线预览。rates、caps、attributes 按 LABELS 排列，移动无成长率。
static func details(unit: Dictionary) -> Dictionary:
    var u := _snapshot(unit)
    return {} if u.is_empty() else _details(u)


static func _details(u: Dictionary) -> Dictionary:
    var points: int = u.mastery[u.role]
    var values := []
    for key: String in ATTRIBUTES:
        values.append(u[key])
    return {"role": u.role, "family": Data.row(u.role)[0], "advanced": Data.ADVANCED.has(u.role),
        "mastery": Weapons.grade(points, Weapons.MILESTONES, Weapons.MASTER),
        "flying": u.flying, "mounted": u.mounted, "armored": u.armored, "dragon": u.dragon,
        "weapon": u.weapon, "loan": u.get("loan", false), "specialty": u.career.specialty,
        "mastery_points": points, "weapons": Weapons.status(u, u.role),
        "rates": Roster.rates_for(u.id, u.level, u.role), "caps": _caps(u.id),
        "attributes": values, "overflow": u.career.overflow.duplicate(),
        "provisional_growth": u.id != 29 and not Roster.Data.CLASSES.has(u.role)}


static func _caps(id: int) -> Array:
    var caps := Roster.caps_for(id)
    caps.append(12)
    return caps


# 只从当前基础职业晋升。升阶后可在本人适性树的上级职业之间横转。
static func _routes(u: Dictionary) -> Array:
    var initial: Dictionary = Roster.Data.MEMBERS[u.id]
    var roots := [initial.role]
    for token: String in initial.paths.split("、"):
        roots.append(Data.ALIAS.get(token, token))
    var routes := {}
    if Data.BASE.has(u.role):
        for target: String in Data.BRANCHES.get(u.role, []):
            routes[target] = true
        for root: String in roots:
            if Data.BASE.has(root):
                routes[root] = true
    else:
        for root: String in roots:
            if Data.ADVANCED.has(root):
                routes[root] = true
            for target: String in Data.BRANCHES.get(root, []):
                routes[target] = true
    routes.erase(u.role)
    return routes.keys()


static func _certificate(u: Dictionary, target: String) -> String:
    if SPECIAL.has(target) and not u.career.qualified.has(target):
        return SPECIAL[target]
    if Data.BASE.has(u.role) and Data.ADVANCED.has(target):
        return "王权之证" if u.id == 1 else "晋升之证"
    return "转业之证"


static func _reason(u: Dictionary, camp: Dictionary, chapter: int, target: String, cert: String) -> String:
    if chapter < 8:
        return "第 8 章开放职业柜台"
    if camp.get("in_battle", false):
        return "仅可在战前整备时转职"
    if u.hp <= 0:
        return "当前无法出战"
    if Data.BASE.has(u.role) and Data.ADVANCED.has(target) and u.level < 10:
        return "晋升需要 Lv.10"
    var identity: String = Roster.Data.MEMBERS[u.id].identity
    if target in Data.PEGASUS and not identity.ends_with("女"):
        return "飞马系限女性"
    if target in Data.GRIFFIN and not identity.ends_with("男"):
        return "狮鹫系限男性"
    if u.id == 12 and target in ["格斗士", "拳术大师", "武僧"] and not (
            u.career.qualified.has("格斗士") or camp.get("toby_fist", false)):
        return "需解锁托比的格斗士路线"
    if camp.get("certificates", {}).get(cert, 0) < 1:
        return "缺少" + cert
    return ""


static func _apply(u: Dictionary, target: String) -> void:
    var old: String = u.role
    var before := Data.row(old)
    var after := Data.row(target)
    var promote: bool = Data.ADVANCED.has(target) and not u.career.promoted
    var caps := _caps(u.id)
    for i in ATTRIBUTES.size():
        var key: String = ATTRIBUTES[i]
        var raw: int = u[key] + u.career.overflow.get(key, 0)
        if key == "mov":
            raw += after[2] - before[2]
        else:
            raw += after[3].get(key, 0) - before[3].get(key, 0)
        if promote:
            raw += PROMOTION.get(key, 0)
        u[key] = clampi(raw, 1 if key in ["max_hp", "mov"] else 0, caps[i])
        if raw == u[key]:
            u.career.overflow.erase(key)
        else:
            u.career.overflow[key] = raw - u[key]
    u.hp = mini(u.hp, u.max_hp)
    u.role = target
    u.career.changed = true
    u.career.promoted = u.career.promoted or promote
    u.career.qualified[target] = true
    if u.id == 12 and target in ["拳术大师", "武僧"]:
        u.career.qualified["格斗士"] = true
    Weapons.prepare(u, Roster.Data.MEMBERS[u.id].proficiency)
    u.flying = _flying(target)
    u.mounted = target in Data.MOUNTED
    u.armored = after[0] == "重甲"
    u.dragon = target in Data.WYVERN or u.id == 26
    Weapons.switch_weapon(u, old)


static func options(unit: Dictionary, camp: Dictionary, chapter: int) -> Array:
    var u := _snapshot(unit)
    var result := []
    if u.is_empty():
        return result
    for target: String in _routes(u):
        var cert := _certificate(u, target)
        var reason := _reason(u, camp, chapter, target, cert)
        var preview := u.duplicate(true)
        _apply(preview, target)
        var info := _details(preview)
        var changes := PackedStringArray()
        for i in ATTRIBUTES.size():
            var key: String = ATTRIBUTES[i]
            var delta: int = preview[key] - u[key]
            if delta != 0:
                changes.append("%s%+d" % [LABELS[i], delta])
        var weapons := PackedStringArray()
        for key: String in info.weapons:
            var w: Dictionary = info.weapons[key]
            weapons.append("%s%s/%s" % [Weapons.KINDS.find_key(key), w.rank, w.cap])
        var action := "晋升 Lv.10" if Data.BASE.has(u.role) and info.advanced else "同阶横转"
        var description := "%s · %s · %s×1\n%s　%s\n成长（HP力魔技速运防抗）%s%%" % [
            info.family, action, cert, "属性不变" if changes.is_empty() else " ".join(changes),
            " ".join(weapons), "/".join(info.rates)]
        if target in Data.PEGASUS:
            description += "　女性限定"
        elif target in Data.GRIFFIN:
            description += "　男性限定"
        if info.provisional_growth:
            description += "（暂计个人成长）"
        if preview.get("loan", false):
            description += "　借用" + preview.weapon
        result.append({"id": target, "name": target, "description": description,
            "reason": reason, "certificate": cert, "preview": info})
    return result


static func change(unit: Dictionary, camp: Dictionary, chapter: int, id: String) -> Dictionary:
    var u := _snapshot(unit)
    if u.is_empty() or id not in _routes(u):
        return {"ok": false, "message": "不符合职业路线或已在此职业"}
    var cert := _certificate(u, id)
    var reason := _reason(u, camp, chapter, id, cert)
    if not reason.is_empty():
        return {"ok": false, "message": reason}
    _apply(u, id)
    camp.certificates[cert] -= 1
    # 仅替换职业和武器字段，外部持有的特技、背包等引用保持可用。
    unit.merge(u)
    for key: String in ATTRIBUTES + CARRY + ["hp", "proficiency", "mastery"]:
        unit[key] = u[key]
    for key: String in Weapons.FIELDS:
        if u.has(key):
            unit[key] = u[key]
        else:
            unit.erase(key)
    return {"ok": true, "message": "%s已转为%s，消耗%s×1" % [unit.name, id, cert]}
