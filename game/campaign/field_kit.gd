extends RefCounted

const Gear = preload("res://camp/gear.gd")
const Careers = preload("res://progression/careers.gd")


static func options(u: Dictionary, army: Array, chapter: int, flags: Dictionary) -> Array:
    var entries := []
    for i in u.get("bag",[]).size():
        var item: Dictionary = u.bag[i]
        var reason := ""
        var label := ""
        var hint := ""
        if item.has("weapon"):
            label = "换装　" + item.weapon
            hint = "威力 %d　命中 %d　耐久 %d　不耗行动" % [item.mt,item.hit,item.durability]
            reason = Gear.reason(u,item)
        else:
            label = Gear.Catalog.STOCK[item.supply][0]
            hint = Gear.Catalog.summary(item.supply,Gear.Catalog.STOCK[item.supply]) + "　消耗行动"
            match item.supply:
                "potion":
                    if u.hp == u.max_hp:
                        reason = "当前生命已满"
                "kit":
                    if u.durability == u.max_durability:
                        reason = "当前武器耐久已满"
                "key":
                    if chapter != 5 or u.pos != Vector2i(9,7) or flags.get("abbey_open",false):
                        reason = "需站在修道院未开启的铁锁处"
                    elif flags.get("abbey_key",false):
                        reason = "已有地牢钥匙，在此待机即可开锁"
                "torch":
                    reason = "当前战场没有迷雾"
                _:
                    if Gear.Catalog.REMEDIES.has(item.supply):
                        var delta: Array = Gear.Catalog.REMEDIES[item.supply]
                        if (delta[0]==0 or u.hp>=u.max_hp) and (delta[1]==0 or u.durability>=u.max_durability):
                            reason = "当前无需恢复"
                    else:
                        reason = "仅整备时使用"
        entries.append({"id":"bag%d" % i,"text":label,"impact":reason if reason != "" else hint,"reason":reason,"weapon":item.has("weapon")})
    if u.has("staff") or u.kind == "staff":
        var staff: Dictionary = u if u.kind == "staff" else u.staff
        for ally: Dictionary in army:
            if ally.team != u.team or ally.hp <= 0 or ally.hp >= ally.max_hp:
                continue
            if (u.pos-ally.pos).length_squared() != 1:
                continue
            var heal: int = mini(ally.max_hp-ally.hp,8+int(u.mag/2.0))
            var reason := "" if staff.durability > 0 else "治疗杖耐久不足"
            entries.append({"id":"heal%d" % ally.id,"text":"治疗　"+ally.name,
                "impact":"生命 +%d　杖耐久 %d → %d　消耗行动" % [heal,staff.durability,maxi(0,staff.durability-1)] if reason == "" else reason,
                "reason":reason,"target":ally,"heal":heal})
    entries.append({"id":"return","text":"返回","impact":"不消耗行动"})
    return entries


static func apply(u: Dictionary, entry: Dictionary, flags: Dictionary) -> String:
    if entry.has("target"):
        var staff: Dictionary = u if u.kind == "staff" else u.staff
        if Gear.spend_staff(staff):
            entry.target.hp += entry.heal
            Careers.train(u,"staff",3)
            return "%s 恢复 %d 生命。" % [entry.target.name,entry.heal]
        return ""
    var index: int = entry.id.trim_prefix("bag").to_int()
    var item: Dictionary = u.bag[index]
    if item.has("weapon"):
        return "已换装 " + item.weapon if Gear.switch_weapon(u,index) else ""
    if not Gear.use(u,index):
        return ""
    if item.supply == "key":
        flags.abbey_open = true
        return "铁锁开启，东廊已可通行。"
    return "已使用" + entry.text + "。"
