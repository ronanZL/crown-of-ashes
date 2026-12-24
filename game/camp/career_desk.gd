extends RefCounted

const Gear = preload("res://camp/gear.gd")
const Careers = Gear.Careers
const Weapons = Gear.Weapons
const ITEMS := {"晋升之证":"promotion", "转业之证":"transfer", "王权之证":"royal",
    "龙血结晶":"dragon_crystal", "失落的契约":"lost_contract"}


static func supply(camp: Dictionary, chapter: int) -> void:
    var inventory: Dictionary = camp.get_or_add("inventory",{})
    var legacy: Dictionary = camp.get("certificates",{})
    for name: String in ITEMS:
        var key: String = ITEMS[name]
        if legacy.has(name) or inventory.has(name):
            inventory.get_or_add(key,inventory.get(name,legacy.get(name,0)))
            legacy.erase(name)
            inventory.erase(name)
    if chapter >= 8 and not camp.get("royal_issued",false):
        camp.royal_issued = true
        if inventory.get("royal",0) < 1:
            inventory.royal = 1
            camp.get_or_add("journal",[]).append("王室信物　王权之证 +1")


static func _context(camp: Dictionary) -> Dictionary:
    var counts := {}
    for name: String in ITEMS:
        counts[name] = camp.inventory.get(ITEMS[name],0)
    return {"certificates":counts, "in_battle":camp.get("in_battle",false),
        "toby_fist":camp.get("toby_fist",false)}


static func _base(unit: Dictionary) -> Dictionary:
    var u := unit.duplicate(true)
    Gear.qualify(u)
    Gear.prepare(u)
    Gear.strip(u)
    return u


# Careers 负责切换和暂存。把装备库专用字段附在同一份暂存记录上，避免生成可再次出售的副本。
static func _equip(before: Dictionary, after: Dictionary, inventory: Dictionary) -> Array:
    var allowed := Weapons.allowed(after.role)
    var school := Weapons.school(before.role,before.kind)
    if not before.get("loan",false) and school not in allowed:
        after.career.reserve[0].merge(Gear.current(before),true)
    if after.get("loan",false):
        after.merge({"item_key":"career_loan","price":0,"required":0,"bound":after.id,
            "light_delta":0,"forge":0,"rune":""},true)
    elif before.get("loan",false) or school not in allowed:
        for saved: Dictionary in before.career.reserve:
            if saved.school in allowed:
                # 早期存档的暂存武器没有商品信息，按不可售的个人武器还原。
                after.merge({"item_key":"","price":400,"required":0,"bound":0,"light_delta":0},true)
                for key: String in Gear.WEAPON:
                    if saved.has(key):
                        after[key] = saved[key]
                break
    Gear.prepare(after)
    Gear.qualify(after)
    after.natural_mounted = after.mounted
    after.natural_flying = after.flying
    var returned := []
    for slot: String in Gear.SLOTS:
        var key: String = after[slot]
        if key != "" and not Gear.can_wear(after,key):
            inventory[key] = inventory.get(key,0) + 1
            returned.append(Gear.Catalog.items()[key][0])
            after[slot] = ""
    Gear.apply(after)
    return returned


static func options(unit: Dictionary, camp: Dictionary, chapter: int) -> Array:
    var base := _base(unit)
    var rows := Careers.options(base,_context(camp),chapter)
    for row: Dictionary in rows:
        var preview := base.duplicate(true)
        Careers._apply(preview,row.id)
        row.returned = _equip(base,preview,{})
        row.preview = Careers.details(preview)
        row.count = camp.inventory.get(ITEMS[row.certificate],0)
    return rows


static func change(unit: Dictionary, camp: Dictionary, chapter: int, target: String) -> Dictionary:
    var base := _base(unit)
    var after := base.duplicate(true)
    var context := _context(camp)
    var result := Careers.change(after,context,chapter,target)
    if not result.ok:
        return result
    _equip(base,after,camp.inventory)
    for name: String in ITEMS:
        var key: String = ITEMS[name]
        if context.certificates[name] < camp.inventory.get(key,0):
            camp.inventory[key] -= 1
            break
    # 保留外部持有的行囊与特技引用。
    for key: String in Careers.Weapons.FIELDS:
        unit.erase(key)
    unit.merge(after)
    for key: String in Careers.ATTRIBUTES + Careers.CARRY + Gear.WEAPON + Gear.SLOTS + [
            "hp","proficiency","mastery","gear_bonus","natural_mounted","natural_flying",
            "rank_caps","allowed_kinds","allowed_mounts","qualified_role","con"]:
        unit[key] = after[key]
    camp.get_or_add("journal",[]).append(result.message)
    return result
