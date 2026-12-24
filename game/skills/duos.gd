extends RefCounted

const Arts = preload("res://skills/arts.gd")
const Bonds = preload("res://skills/bonds.gd")
const Catalog = preload("res://skills/catalog.gd")
const Book = preload("res://skills/bond_book.gd")

# 第一个参数为发起人。联击要求两人都够得到，咏唱与援护只检查发起人的射程。
const LINK := {"1-3":80,"2-3":75,"14-32":100,"24-25":90,"21-25":100}
const SELF := ["13-20","10-18","1-18"]
const EFFECT := {
    "1-3":"伙伴联击80%，命中后两人双防+3",
    "1-21":"攻击+4，命中后目标物防-4",
    "1-10":"攻击后治疗发起人周围两格友军10生命",
    "1-19":"攻击后在目标草地或道路上生长森林",
    "1-16":"命中后目标不能移动，夹击时另加5伤害",
    "2-3":"伙伴联击75%，命中后两人受伤-30%",
    "13-20":"发起人两格内友军受伤-25%",
    "4-6":"对建筑伤害+12，对重甲武器威力三倍",
    "14-32":"主攻两段各70%，伙伴联击100%",
    "7-8":"魔攻+5，目标相邻敌军承受60%魔法攻击",
    "10-18":"两格内友军恢复15生命并净化异常",
    "5-30":"命中后目标及相邻敌军移动上限1格",
    "27-32":"必中，物理穿透75%",
    "8-29":"魔攻+8，魔防穿透40%",
    "1-18":"两格内友军净化异常并获得魔防+6",
    "24-25":"双方物理穿透60%，伙伴联击90%",
    "1-25":"命中后目标及相邻敌军攻击-3",
    "21-25":"两人均须飞行，主攻+5，伙伴联击100%",
    "26-29":"龙息引导，按魔力攻击，额外伤害+8，必中",
    "28-34":"目标相邻敌军承受70%魔法攻击，命中降魔防5",
}


static func _cost(u: Dictionary) -> Dictionary:
    if u.kind == "dragon":
        return {"key":"energy","amount":1}
    return Arts._cost(u,2)


static func _enough(u: Dictionary) -> bool:
    return Arts._enough(u,_cost(u))


static func _reason(a: Dictionary, b: Dictionary, view: Dictionary) -> String:
    if not view.get("duo_ready",false):
        return "需双方在队并达成支援条件"
    for u: Dictionary in [a,b]:
        if u.team != 0 or not Catalog.ready(u) or u.get("battle",{}).get("absent",false):
            return "成员无法参战"
        if u.get("battle",{}).get("duos",[]).has(view.key):
            return "本战已发动"
        if u.get("strategic",false):
            return "战略法术不可参加"
        if not _enough(u):
            return u.name + "资源不足"
    if a.get("acted",false):
        return "发起人已行动"
    if b.get("battle",{}).get("assisted",false):
        return "伙伴协同次数已用"
    if Catalog.dist(a,b) > 3 or a.pos == b.pos:
        return "伙伴须在三格内"
    if view.key == "21-25" and not (a.get("flying",false) and b.get("flying",false)):
        return "须双龙升空"
    if view.key == "26-29" and (a if a.id == 26 else b).kind != "dragon":
        return "露弥娜须为龙形"
    return ""


static func options(a: Dictionary, army: Array, camp: Dictionary) -> Array:
    var out := []
    for b: Dictionary in army:
        var k := Bonds.key(a.id,b.id)
        if k not in Book.DUOS or b.team != 0:
            continue
        var view := Bonds.info(camp,a.id,b.id)
        if view.is_empty():
            continue
        out.append({"id":k,"name":Book.DUOS[k][0],"description":EFFECT[k],
            "partner":b.id,"self":k in SELF,"linked":k in LINK,"reason":_reason(a,b,view),
            "cost":_price(a,b)})
    return out


static func _price(a: Dictionary, b: Dictionary) -> String:
    return "%s%s，%s%s，协同-1" % [a.name,Arts._price(_cost(a)),b.name,Arts._price(_cost(b))]


static func movement(u: Dictionary) -> int:
    return mini(u.mov,u.get("battle",{}).get("move_limit",u.mov))


static func _reachable(u: Dictionary, target: Dictionary) -> bool:
    var dist := Catalog.dist(u,target)
    return dist >= u.min_range and dist <= u.max_range


static func reason(a: Dictionary,b: Dictionary,d: Dictionary,rows: Array,army: Array,camp: Dictionary) -> String:
    for u: Dictionary in [a,b,d]:
        if u.is_empty() or not army.has(u) or not Arts.Combat._on_board(u.pos,rows):
            return "单位不在战场"
    var view := Bonds.info(camp,a.id,b.id)
    if a.has("tower_zone") and (a.tower_zone!=b.get("tower_zone",-1) or floori(d.pos.y/6.0)!=a.tower_zone):
        return "七塔分区无法跨区支援"
    var blocked := _reason(a,b,view)
    if blocked != "":
        return blocked
    var k: String = view.key
    if k in SELF:
        return "" if a.id == d.id else "以发起人为中心"
    if d.team == a.team or d.hp <= 0 or d.get("rescued",false) or not _reachable(a,d):
        return "请选择射程内的敌人"
    if k in LINK and not _reachable(b,d):
        return "超出伙伴武器射程"
    if k == "1-19" and rows[d.pos.y][d.pos.x] not in [".","="]:
        return "只能在草地或道路生长森林"
    return ""


static func _attack(k: String,a: Dictionary,b: Dictionary,d: Dictionary) -> Dictionary:
    var mods := {}
    var extra := {}
    match k:
        "1-21": mods = {"atk":4,"status":"broken"}
        "1-16":
            var left: Vector2i = a.pos-d.pos
            var right: Vector2i = b.pos-d.pos
            if left.x*right.x + left.y*right.y < 0:
                mods.flat = 5
        "4-6":
            mods.armor = 1
            if d.get("building",false):
                mods.flat = 12
        "14-32": mods = {"double":1,"scale":70}
        "7-8": mods.atk = 5
        "27-32": mods = {"sure":1,"pierce":75}
        "8-29": mods = {"atk":8,"shred":40}
        "24-25":
            mods.pierce = 60
            extra.pierce = 60
        "21-25": mods.atk = 5
        "26-29": mods = {"sure":1,"flat":8}
        "28-34": mods.status = "curse"
    var ctx := {"mods":mods,"partner":b.id}
    if k in LINK:
        ctx.merge({"helper":b,"scale":LINK[k],"extra":extra})
    return ctx


static func _area(events: Array,k: String,a: Dictionary,b: Dictionary,d: Dictionary,
        rows: Array,army: Array,rng: RandomNumberGenerator) -> void:
    var hp := {}
    for u: Dictionary in army:
        hp[u.id] = u.hp
    var landed := false
    var initiated := k in SELF
    for e: Dictionary in events:
        hp[e.target] -= e.damage
        if e.source in [a.id,b.id]:
            initiated = true
            if e.hit and e.target == d.id and not d.get("battle",{}).get("immune",false):
                landed = true
    if not initiated:
        return
    if k == "1-19":
        events.append({"source":a.id,"target":d.id,"damage":0,"terrain":d.pos,"effect":true})
    var alive := []
    for u: Dictionary in army:
        if hp[u.id] > 0:
            alive.append(u)
    for u: Dictionary in army:
        if hp[u.id] <= 0 or u.get("rescued",false) or u.get("battle",{}).get("absent",false):
            continue
        if not Arts.Combat._on_board(u.pos,rows):
            continue
        var side := {"source":a.id,"target":u.id,"damage":0}
        if u.team == a.team:
            if k in ["1-3","2-3"] and landed and u.id in [a.id,b.id]:
                side.bonus = {"def":3,"res":3} if k == "1-3" else {"reduce":30}
            if Catalog.dist(a,u) <= 2:
                if k == "13-20":
                    side.bonus = {"reduce":25}
                if k == "1-18":
                    side.bonus = {"res":6}
                if k in ["1-18","10-18"]:
                    side.cleanse = true
                if k in ["10-18","1-10"]:
                    var heal: int = (15 if k == "10-18" else 10) + Bonds.aura(u,alive,[]).get("heal",0)
                    side.heal = mini(heal,maxi(0,u.max_hp-hp[u.id]))
        elif Catalog.dist(d,u) <= 1 and not u.get("battle",{}).get("immune",false):
            if k in ["7-8","28-34"] and u.id != d.id:
                var caster := a.duplicate(true)
                caster.min_range = 1
                caster.max_range = Catalog.dist(a,u)
                var splash := {"scale":60 if k == "7-8" else 70,"silence":1,"safe":1}
                if k == "28-34":
                    splash.status = "curse"
                else:
                    splash.atk = 5
                var hits := []
                Arts._run(caster,u,rows,army,rng,"",false,hits,{"mods":splash,"partner":b.id})
                events.append_array(hits)
            if landed:
                match k:
                    "5-30": side.limit = 1
                    "1-16":
                        if u.id == d.id:
                            side.limit = 0
                    "1-25": side.status = "weak"
        if side.size() > 3:
            side.effect = true
            events.append(side)


static func _run(a: Dictionary,b: Dictionary,d: Dictionary,rows: Array,army: Array,
        camp: Dictionary,rng: RandomNumberGenerator,events: Array) -> Dictionary:
    if reason(a,b,d,rows,army,camp) != "":
        return {}
    var k := Bonds.key(a.id,b.id)
    var result := {"note":""}
    var source := a.duplicate(true)
    if k not in SELF:
        if k in ["7-8","8-29","26-29","28-34"]:
            source.magic = true
        result = Arts._run(source,d,rows,army,rng,"",false,events,_attack(k,a,b,d))
        if result.is_empty():
            return {}
    _area(events,k,source,b,d,rows,army,rng)
    if events.is_empty():
        return {}
    var remaining := {}
    for u: Dictionary in army:
        remaining[u.id] = u.hp
    var success := false
    for e: Dictionary in events:
        remaining[e.target] += e.get("heal",0)-e.damage
        if e.get("assist",false):
            e.linked = true
            e.erase("assist")
        if e.source in [a.id,b.id] and (e.get("hit",false) or e.has("bonus") or e.get("heal",0) > 0):
            success = true
    events[0].duo = {"id":k,"lead":a.id,"ally":b.id,"lead_cost":_cost(a),"ally_cost":_cost(b),"success":success}
    result.remaining = remaining
    if result.has("attacker"):
        result.attacker.remaining_hp = remaining[a.id]
        result.defender.remaining_hp = remaining[d.id]
    result.note = "%s · %s · %s %s" % [Book.DUOS[k][0],EFFECT[k],_price(a,b),result.note]
    result.steps = events
    return result


static func preview(a: Dictionary,b: Dictionary,d: Dictionary,rows: Array,army: Array,camp: Dictionary) -> Dictionary:
    return _run(a,b,d,rows,army,camp,null,[])


static func resolve(a: Dictionary,b: Dictionary,d: Dictionary,rows: Array,army: Array,camp: Dictionary,
        rng: RandomNumberGenerator) -> Array:
    var events := []
    _run(a,b,d,rows,army,camp,rng,events)
    return events


# 主控先按真实 target 扣 damage。此处包含 Arts.commit，先保留阵亡单位以确保正确付费。
static func commit(army: Array, events: Array, rows: Array) -> void:
    if events.is_empty() or not events[0].has("duo") or events[0].get("committed",false):
        return
    var pair: Dictionary = events[0].duo
    var units := {}
    for u: Dictionary in army:
        units[u.id] = u
        if u.id not in [pair.lead,pair.ally]:
            continue
        Arts._pay(u,pair.lead_cost if u.id == pair.lead else pair.ally_cost)
        u.battle.get_or_add("duos",[]).append(pair.id)
        if u.id == pair.lead:
            u.acted = true
        else:
            u.battle.assisted = true
    for e: Dictionary in events:
        if e.has("terrain"):
            var cell: Vector2i = e.terrain
            rows[cell.y][cell.x] = "f"
        if not units.has(e.target):
            continue
        var u: Dictionary = units[e.target]
        if u.hp <= 0:
            continue
        if e.has("heal"):
            u.hp = mini(u.max_hp,u.hp+e.heal)
        if e.has("cleanse"):
            u.battle.erase("ailments")
            u.battle.erase("move_limit")
        if e.has("limit"):
            u.battle.move_limit = mini(u.battle.get("move_limit",u.mov),e.limit)
        if e.has("bonus"):
            var bonus: Dictionary = u.battle.get_or_add("duo_bonus",{})
            for stat: String in e.bonus:
                bonus[stat] = maxi(bonus.get(stat,0),e.bonus[stat])
    Arts.commit(army,events)
