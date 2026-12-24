extends RefCounted

const Catalog = preload("res://skills/catalog.gd")
const KINDS := {"sword":"剑","lance":"枪","axe":"斧","bow":"弓","magic":"法术","fist":"拳"}
const START := {"sword":"aim","lance":"pierce","axe":"split","bow":"snipe","magic":"flare"}


static func slots(u: Dictionary,active: bool) -> int:
    var level: int = u.get("level",1)
    return (1 if active else 2 + int(level >= 30)) + int(level >= 10) + int(level >= 20)


static func eligible(u: Dictionary,id: String,chapter: int) -> String:
    if not Catalog.unlocked(id,chapter):
        return "尚未解锁"
    var item := Catalog.entry(id)
    if not Catalog.matches(u,item):
        return "需要"+KINDS[item[3]]
    return Catalog.Later.gate(u,id)


static func check_add(u: Dictionary,id: String,chapter: int,selected: Array) -> String:
    var reason := eligible(u,id,chapter)
    if reason != "":
        return reason
    if id in selected:
        return "重复特技"
    if (id == "intercept" and "ambush" in selected) or (id == "ambush" and "intercept" in selected):
        return "先制特技冲突"
    var active := Catalog.entry(id).size() == 5
    var free := slots(u,active)
    for other: Variant in selected:
        if other is String and (Catalog.entry(other).size() == 5) == active:
            free -= 1
    return "" if free > 0 else ("先卸下一个战技" if active else "先卸下一个被动")


static func validate(u: Dictionary,chapter: int,ids: Variant) -> String:
    if not ids is Array:
        return "配置格式错误"
    var selected := []
    for id: Variant in ids:
        if not id is String:
            return "未知特技"
        var reason := check_add(u,id,chapter,selected)
        if reason != "":
            return reason
        selected.append(id)
    return ""


static func repair(u: Dictionary,chapter: int) -> Array:
    var removed := []
    if not u.get("arts") is Dictionary:
        u.arts = {}
    var arts: Dictionary = u.arts
    if not arts.get("equipped") is Array:
        arts.equipped = [START.get(u.kind,"guard"), "wisdom" if Catalog.magic(u) else "power","fresh"] if chapter >= 2 else []
    var selected := []
    for id: Variant in arts.equipped:
        if id is String and check_add(u,id,chapter,selected) == "":
            selected.append(id)
        else:
            removed.append(str(id))
    arts.equipped = selected
    # 其他武器、职业的预设可暂时不可用。只清除结构损坏、未知或重复的存档项。
    if arts.has("presets"):
        var saved := {}
        if arts.presets is Dictionary:
            for raw: Variant in arts.presets:
                var key := str(raw)
                if key not in ["1","2","3"] or not arts.presets[raw] is Array:
                    continue
                var ids := []
                for id: Variant in arts.presets[raw]:
                    if id is String and not Catalog.entry(id).is_empty() and id not in ids:
                        ids.append(id)
                if not ids.is_empty() or arts.presets[raw].is_empty():
                    saved[key] = ids
        arts.presets = saved
    return removed


static func preset(u: Dictionary,slot: int,chapter: int,save: bool) -> String:
    if slot < 1 or slot > 3:
        return "请选择预设一至三"
    if u.get("battle",{}).get("locked",false):
        return "战斗中无法调整"
    if not u.get("arts") is Dictionary:
        return "尚未配置特技"
    var saved: Variant = u.arts.get("presets",{})
    if not saved is Dictionary:
        return "预设格式错误"
    var ids: Variant = u.arts.get("equipped") if save else saved.get(str(slot))
    if ids == null:
        return "空预设"
    var reason := validate(u,chapter,ids)
    if reason != "":
        return reason
    if save:
        saved[str(slot)] = ids.duplicate()
        u.arts.presets = saved
    else:
        u.arts.equipped = ids.duplicate()
    return ""
