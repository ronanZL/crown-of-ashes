extends RefCounted

const Catalog = preload("res://camp/catalog.gd")
const Careers = preload("res://progression/careers.gd")
const Weapons = Careers.Weapons
const Data = Careers.Data
const WEAPON := ["weapon","kind","mt","hit","wt","crit","min_range","max_range","magic",
    "durability","max_durability","forge","price","item_key","rune","light_delta","bound","required"]
const SLOTS := ["armor","accessory","mount"]
const SUPPLIES := ["potion","kit","key","torch","salve","tonic","elixir","whetstone","oil","resin"]


static func prepare(u: Dictionary) -> void:
    u.merge({"kind":"sword","weapon":"","mt":0,"hit":0,"wt":0})
    u.merge({"bag":[],"armor":"","accessory":"","mount":"","gear_bonus":{},"item_key":"",
        "price":400,"rune":"","light_delta":0,"bound":0,"required":0,"forge":0,"crit":0,
        "min_range":1,"max_range":1,"max_durability":25,"proficiency":{},"flying":false,
        "mounted":false,"magic":u.kind == "magic",
        "natural_mounted":u.get("mounted",false),"natural_flying":u.get("flying",false)})
    u.max_durability = maxi(1,u.max_durability)
    u.durability = clampi(u.get("durability",u.max_durability),0,u.max_durability)


# 仅同步资格，熟练度仍由 Careers 保存。法器在战场用 magic，在培养时按学派取值。
static func qualify(u: Dictionary) -> void:
    Careers.prepare(u)
    if not Careers._valid(u) or not u.has("career") or Data.row(u.role).is_empty():
        return
    var caps := {}
    var status := Weapons.status(u,u.role)
    for kind: String in status:
        var limit: String = status[kind].cap
        caps[kind] = 0 if limit == "专用" else Catalog.RANK.find_key(limit)
        if kind in Weapons.MAGIC:
            caps.magic = caps[kind]
    u.rank_caps = caps
    u.allowed_kinds = caps.keys()
    u.allowed_mounts = []
    u.qualified_role = u.role
    for key: String in Catalog.MOUNTS:
        if _mount_allowed(u.role,key):
            u.allowed_mounts.append(key)


static func _mount_allowed(role: String, key: String) -> bool:
    if role in Data.PEGASUS:
        return key in Catalog.FAMILIES["飞马"]
    if role in Data.GRIFFIN:
        return key in Catalog.FAMILIES["狮鹫"]
    if role in Data.WYVERN:
        return key in Catalog.FAMILIES["飞龙"]
    if key in Catalog.AIR:
        return false
    if role in ["战狼统帅","战狼骑兵"]:
        return key in Catalog.FAMILIES["战狼"]
    if role == "灵术师":
        return key in Catalog.FAMILIES["巨鹿"]
    for tag: String in Catalog.MOUNTS[key][4]:
        if role.contains(tag):
            return true
    return false


static func points(u: Dictionary, kind: String) -> int:
    var school := Weapons.school(u.role,kind) if u.has("career") else kind
    return u.proficiency.get(school,0)


static func build(key: String, item: Array) -> Dictionary:
    return {"item_key":key,"weapon":item[0],"price":item[1],"kind":item[3],"required":item[4],
        "durability":item[5],"max_durability":item[5],"mt":item[6],"hit":item[7],"wt":item[8],
        "crit":item[9],"min_range":item[10],"max_range":item[11],"magic":item[3]=="magic" or key in Catalog.ARCANE,
        "forge":0,"bound":0,"rune":"","light_delta":0}


static func current(u: Dictionary) -> Dictionary:
    var w := {}
    for key: String in WEAPON:
        w[key] = u[key]
    w.wt -= u.gear_bonus.get("wt",0)
    return w


static func wield(u: Dictionary, w: Dictionary) -> void:
    for key: String in WEAPON:
        u[key] = w[key]
    if w.item_key == "career_loan":
        u.loan = true
    else:
        u.erase("loan")
    u.wt += u.gear_bonus.get("wt",0)


static func reason(u: Dictionary, w: Dictionary) -> String:
    if w.get("bound",0) not in [0,u.id]:
        return "个人绑定"
    if w.kind not in u.get("allowed_kinds",[u.kind]):
        return "职业不符"
    var school: String = Catalog.SCHOOLS.get(w.get("item_key",""),"")
    if school != "" and school != Weapons.school(u.role,"magic"):
        return "需要%s系法器资格" % Catalog.SCHOOL_NAMES[school]
    if points(u,w.kind) < w.required or u.get("rank_caps",{}).get(w.kind,600) < w.required:
        return "需 %s 级熟练" % Catalog.RANK[w.required]
    return ""


static func switch_weapon(u: Dictionary, index: int) -> bool:
    if index < 0 or index >= u.bag.size():
        return false
    var w: Dictionary = u.bag[index]
    if not w.has("weapon") or reason(u,w) != "":
        return false
    if u.get("loan",false) and u.has("career"):
        u.career.loan_uses[u.kind] = u.durability
        u.bag.remove_at(index)
    else:
        u.bag[index] = current(u)
    wield(u,w)
    return true


static func use(u: Dictionary, index: int) -> bool:
    if index < 0 or index >= u.bag.size() or u.hp <= 0:
        return false
    var item: Dictionary = u.bag[index]
    var key: String = item.get("supply","")
    if Catalog.REMEDIES.has(key):
        var pair: Array = Catalog.REMEDIES[key]
        var hp := mini(u.max_hp,u.hp+pair[0])
        var uses := mini(u.max_durability,u.durability+pair[1])
        if hp == u.hp and uses == u.durability:
            return false
        u.hp = hp
        u.durability = uses
    elif key not in ["key","torch"]:
        return false
    # 门锁、照明仍由战场验证目标后提交消耗。
    u.bag.remove_at(index)
    return true


static func spend_staff(u: Dictionary) -> bool:
    if u.kind != "staff" or u.get("durability",0) <= 0:
        return false
    u.durability -= 1
    return true


static func recover(u: Dictionary) -> void:
    for w: Dictionary in [u] + u.bag:
        if w.has("weapon"):
            w.durability = mini(w.max_durability,w.durability+ceili(w.max_durability*0.3))


static func can_wear(u: Dictionary, key: String) -> bool:
    if Catalog.MOUNTS.has(key):
        if u.has("allowed_mounts") and (not u.has("qualified_role") or u.qualified_role == u.get("role","")):
            return key in u.allowed_mounts
        return _mount_allowed(u.get("role",""),key)
    if not Catalog.WEAR.has(key):
        return false
    if Catalog.WEAR[key][3] == "accessory":
        return true
    if u.has("allowed_armor"):
        return key in u.allowed_armor
    if key in Catalog.HEAVY:
        return u.get("armored",false) or str(u.role).contains("重") or str(u.role).contains("装甲")
    var caster: bool = "magic" in u.get("allowed_kinds",[u.kind]) or "staff" in u.get("allowed_kinds",[u.kind])
    if key in Catalog.ROBES:
        return caster or u.flying
    return (not caster and not u.flying) or Catalog.WEAR[key][4].get("wt",0) <= 2


static func strip(u: Dictionary) -> void:
    for stat: String in u.get("gear_bonus",{}):
        u[stat] -= u.gear_bonus[stat]
    u.gear_bonus = {}
    u.mounted = u.natural_mounted
    u.flying = u.natural_flying


static func apply(u: Dictionary) -> void:
    strip(u)
    var bonus: Dictionary = u.gear_bonus
    for slot: String in SLOTS:
        var key: String = u[slot]
        if key == "":
            continue
        var mods: Dictionary
        if slot == "mount":
            var breed: Array = Catalog.MOUNTS[key]
            mods = breed[3]
            bonus.mov = bonus.get("mov",0) + breed[2] - u.mov
            u.mounted = true
            u.flying = key in Catalog.AIR
        else:
            mods = Catalog.WEAR[key][4]
        for stat: String in mods:
            bonus[stat] = bonus.get(stat,0) + mods[stat]
    for stat: String in bonus:
        bonus[stat] = maxi(bonus[stat],-int(u.get(stat,0)))
        u[stat] = u.get(stat,0) + bonus[stat]


static func change(u: Dictionary, camp: Dictionary, slot: String, key: String) -> bool:
    if slot not in SLOTS or u[slot] == key:
        return false
    if key != "":
        if not can_wear(u,key) or camp.inventory.get(key,0) <= 0:
            return false
        if slot != ("mount" if Catalog.MOUNTS.has(key) else Catalog.WEAR[key][3]):
            return false
        camp.inventory[key] -= 1
    var old: String = u[slot]
    if old != "":
        camp.inventory[old] = camp.inventory.get(old,0) + 1
    u[slot] = key
    apply(u)
    return true


# 在 Growth.carry 后调用。默认属性已复制，包含上章装备增量。
static func carry(previous: Dictionary, fresh: Dictionary, includes_bonus: bool = true) -> void:
    if previous.id != fresh.id or previous.get("team",0) != 0:
        return
    var old := previous.duplicate(true)
    prepare(old)
    prepare(fresh)
    if includes_bonus:
        for stat: String in old.gear_bonus:
            if stat != "wt":
                fresh[stat] = fresh.get(stat,0) - old.gear_bonus[stat]
    fresh.gear_bonus = {}
    for slot: String in SLOTS:
        fresh[slot] = old[slot]
    fresh.bag = old.bag.duplicate(true)
    fresh.proficiency = old.proficiency.duplicate(true)
    fresh.natural_mounted = old.natural_mounted
    fresh.natural_flying = old.natural_flying
    wield(fresh,current(old))
    qualify(fresh)
    apply(fresh)


static func return_mount(u: Dictionary, camp: Dictionary) -> bool:
    return change(u,camp,"mount","") if u.get("mount","") != "" else false


static func loan(army: Array, camp: Dictionary) -> void:
    var need := true
    for key: String in Catalog.REMEDIES:
        if Catalog.REMEDIES[key][0] > 0 and camp.inventory.get(key,0) > 0:
            need = false
    for u: Dictionary in army:
        if u.team != 0 or u.hp <= 0:
            continue
        prepare(u)
        if u.weapon == "":
            var allowed: Array = u.get("allowed_kinds",[u.kind])
            if not allowed.is_empty():
                var kind: String = allowed[0]
                if kind in Weapons.MAGIC:
                    kind = "magic"
                var range_min := 2 if kind=="bow" else 1
                var range_max := 2 if kind in ["bow","magic"] else 1
                u.loan_weapon = current(u)
                wield(u,build("loan",["训练"+str(Catalog.KINDS.get(kind,"武器")),0,0,kind,0,30,
                    2,100,2,0,range_min,range_max]))
        if u.get("aid_issued",false):
            need = false
        for item: Dictionary in u.bag:
            if Catalog.REMEDIES.get(item.get("supply",""),[0])[0] > 0:
                need = false
    if not need:
        return
    var left := 2
    for u: Dictionary in army:
        if u.team != 0 or u.hp <= 0:
            continue
        while left > 0 and u.bag.size() < 4:
            u.aid_issued = true
            u.bag.append({"supply":"potion","loan":true})
            left -= 1


static func finish(u: Dictionary, camp: Dictionary) -> void:
    if u.hp <= 0:
        return_mount(u,camp)
    u.erase("aid_issued")
    if u.has("loan_weapon"):
        if u.item_key == "loan":
            wield(u,u.loan_weapon)
        u.erase("loan_weapon")
    for item: Dictionary in u.get("bag",[]).duplicate():
        if item.get("loan",false) or item.get("item_key","") == "loan":
            u.bag.erase(item)
