extends RefCounted

const Catalog = preload("res://skills/catalog.gd")
const Bonds = preload("res://skills/bonds.gd")
const Combat = preload("res://core/combat/combat.gd")
const Loadout = preload("res://skills/loadout.gd")
const Later = preload("res://skills/later.gd")
const KINDS = Loadout.KINDS
const START = Loadout.START
const LABEL := {"durability":"耐久", "spell_uses":"法术次数", "mana":"法力", "energy":"龙能"}


static func prepare(army: Array, chapter: int) -> void:
    for u: Dictionary in army:
        if not u.has("battle"):
            u.battle = {}
        u.battle.chapter = chapter
        if chapter < 2 or u.team != 0 or u.id < 1 or u.id > 34:
            continue
        repair(u,chapter)
        if not u.battle.has("mana"):
            u.battle.mana = 8


static func reset_phase(army: Array, team: int) -> void:
    for u: Dictionary in army:
        if not u.has("battle"):
            u.battle = {}
        if u.team == team:
            u.battle.assisted = false
            u.battle.covered = false
            u.battle.moved = 0
            u.battle.erase("duo_bonus")
        else:
            u.battle.erase("defended")
            u.battle.erase("ailments")
            u.battle.erase("move_limit")


static func _equipped(u: Dictionary) -> Array:
    var ids: Array = []
    if u.get("arts") is Dictionary and u.arts.get("equipped") is Array:
        for id: Variant in u.arts.equipped:
            if id is String and id not in ids and not Catalog.entry(id).is_empty():
                ids.append(id)
    return ids


static func _chapter(u: Dictionary) -> int:
    return u.get("battle", {}).get("chapter", 0)


static func _pool(chapter: int) -> Array:
    if chapter < 2:
        return []
    var ids := Catalog.BRIDGE.keys()
    if chapter >= 3:
        ids.append_array(Catalog.KEEP.keys())
    if chapter >= 5:
        for id: String in Later.BOOK:
            if Catalog.unlocked(id,chapter):
                ids.append(id)
    return ids


static func repair(u: Dictionary,chapter: int) -> Array:
    return Loadout.repair(u,chapter)


static func save_preset(u: Dictionary,slot: int,chapter: int) -> String:
    return Loadout.preset(u,slot,chapter,true)


static func load_preset(u: Dictionary,slot: int,chapter: int) -> String:
    return Loadout.preset(u,slot,chapter,false)


static func presets(u: Dictionary,chapter: int) -> Array:
    var result := []
    var saved: Variant = u.get("arts",{}).get("presets",{}) if u.get("arts") is Dictionary else {}
    for slot in range(1,4):
        var ids: Variant = saved.get(str(slot)) if saved is Dictionary else null
        var reason := "空预设" if ids == null else Loadout.validate(u,chapter,ids)
        if u.get("battle",{}).get("locked",false):
            reason = "战斗中无法调整"
        result.append({"slot":slot,"saved":ids != null,"ids":ids.duplicate() if ids is Array else [],"reason":reason})
    return result


static func _slots(u: Dictionary, active: bool) -> int:
    return Loadout.slots(u,active)


static func _reason(u: Dictionary, id: String, chapter: int, equipped: bool) -> String:
    if u.get("battle", {}).get("locked", false):
        return "战斗中无法调整"
    return "" if equipped else Loadout.check_add(u,id,chapter,_equipped(u))


static func _cost(u: Dictionary, amount: int, support: bool = false) -> Dictionary:
    var battle: Dictionary = u.get("battle", {})
    if support and u.kind == "dragon":
        return {}
    if battle.has("spell_uses"):
        return {"key":"spell_uses", "amount":amount}
    if u.kind == "magic" and not support:
        return {"key":"mana", "amount":amount}
    if u.get("infinite", false) or not u.has("durability"):
        return {}
    return {"key":"durability", "amount":amount}


static func _price(cost: Dictionary) -> String:
    return "免费" if cost.is_empty() else "%s-%d" % [LABEL[cost.key], cost.amount]


static func _enough(u: Dictionary, cost: Dictionary, reserve: int = 0) -> bool:
    if cost.is_empty():
        return true
    var wallet: Dictionary = u if cost.key == "durability" else u.get("battle", {})
    return wallet.get(cost.key, 0) >= cost.amount + maxi(0, reserve)


static func options(u: Dictionary, chapter: int) -> Array:
    var result: Array = []
    for id: String in _pool(chapter):
        var item := Catalog.entry(id)
        var active := item.size() == 5
        var equipped := id in _equipped(u)
        var desc: String = item[1]
        if active:
            desc += "，" + _price(_cost(u, item[4]))
        if item.size() >= 4 and item[3] != "":
            desc = "【%s】%s" % [KINDS[item[3]], desc]
        result.append({"id":id, "name":item[0], "description":desc, "active":active,
            "equipped":equipped, "reason":_reason(u,id,chapter,equipped)})
    return result


static func toggle(u: Dictionary, id: String, chapter: int) -> String:
    for opt: Dictionary in options(u, chapter):
        if opt.id != id:
            continue
        if opt.reason != "":
            return opt.reason
        if not u.get("arts") is Dictionary:
            u.arts = {}
        if not u.arts.get("equipped") is Array:
            u.arts.equipped = []
        if opt.equipped:
            u.arts.equipped.erase(id)
        else:
            u.arts.equipped.append(id)
        return ""
    return "尚未解锁"


static func actions(u: Dictionary) -> Array:
    var result: Array = []
    for id: String in _equipped(u):
        var item := Catalog.entry(id)
        if item.size() != 5 or not Catalog.unlocked(id,_chapter(u)):
            continue
        var cost := _cost(u, item[4])
        var reason := Loadout.eligible(u,id,_chapter(u))
        if reason == "" and not _enough(u, cost):
            reason = LABEL[cost.key] + "不足"
        elif not Catalog.ready(u):
            reason = "无法行动"
        result.append({"id":id, "name":item[0], "description":item[1] + "，" + _price(cost), "reason":reason})
    return result


static func range_for(u: Dictionary, art_id: String) -> Vector2i:
    var r := Vector2i(u.min_range, u.max_range)
    if art_id == "":
        return r
    for action: Dictionary in actions(u):
        if action.id == art_id and action.reason == "":
            if art_id == "point_blank":
                r.x = 1
            r.y += Catalog.entry(art_id)[2].get("reach", 0)
            return r
    return Vector2i.ZERO


static func _add(mods: Dictionary, values: Dictionary) -> void:
    for key: String in values:
        if key == "reduce":
            mods.factor = mods.get("factor", 1.0) * (100 - values[key]) / 100.0
        elif key == "status":
            mods.status = values.status
        else:
            mods[key] = mods.get(key, 0) + values[key]


static func _effects(u: Dictionary, foe: Dictionary, attack: bool, rows: Array,
        army: Array, notes: Array[String]) -> Dictionary:
    var mods := {}
    var friends := 0
    var threats := 0
    var wounded := false
    var flank := false
    var allies := []
    var nearest := 999
    var battle: Dictionary = u.get("battle", {})
    for ally: Dictionary in army:
        if ally.id == u.id or ally.get("battle",{}).get("absent",false) or not Catalog.ready(ally) or not Combat._on_board(ally.pos, rows):
            continue
        var distance := Catalog.dist(u, ally)
        if ally.team != u.team:
            threats += int(distance == 1)
            continue
        allies.append(ally)
        nearest = mini(nearest, distance)
        if distance == 1:
            friends += 1
            wounded = wounded or ally.hp * 2 <= ally.max_hp
        flank = flank or ally.pos == foe.pos * 2 - u.pos
        if _chapter(u) < 2 or u.team != 0:
            continue
        var level: int = ally.get("level", 1)
        if ally.id == 2 and distance == 1 and level >= 5:
            mods.guard = 3 if level >= 15 else 2
            notes.append("最后的守护者·受伤-%d" % mods.guard)
        if ally.id == 1 and level >= 5 and distance <= 1 + int(level >= 15) + int(level >= 35):
            var bonus := 10 if level >= 15 else 5
            _add(mods, {"hit":bonus,"avoid":bonus})
            if level >= 25:
                _add(mods, {"atk":2,"def":2})
            notes.append("王之誓约·命避+%d" % bonus)
    _add(mods, Bonds.aura(u,allies,notes))
    var passive := {}
    var names: Array[String] = []
    for id: String in _equipped(u):
        var item := Catalog.entry(id)
        if item.size() == 5 or Loadout.eligible(u,id,_chapter(u)) != "":
            continue
        if Later.BOOK.has(id):
            var effects := Later.passive(id,u,foe,attack,rows,allies,army,friends)
            if not effects.is_empty():
                _add(passive,effects)
                names.append(item[0])
        elif Catalog.applies(id, u, foe, attack, rows, friends, threats, wounded, flank):
            _add(passive, item[2])
            names.append(item[0])
    for key: String in ["hit","avoid","crit"]:
        passive[key] = mini(passive.get(key, 0), {"hit":30,"avoid":20,"crit":25}[key])
    if passive.has("factor"):
        mods.factor = passive.factor
        passive.erase("factor")
    _add(mods, passive)
    if u.team == 0 and _chapter(u) >= 2:
        var level: int = u.get("level", 1)
        if level >= 5 and u.id == 3 and nearest <= (2 if level >= 25 else 1):
            _add(mods, {"def":2, "res":2 if level >= 15 else 0})
            if level >= 35:
                _add(mods, {"hit":5,"avoid":5})
            names.append("不离之誓")
        if level >= 5 and u.id == 4:
            _add(mods, {"weight":3 if level >= 15 else 2})
            if level >= 25 and u.wt >= 10:
                _add(mods, {"hit":5})
            if level >= 35 and u.wt >= 12:
                _add(mods, {"atk":2})
            names.append("锻铁之心")
        if level >= 5 and u.id == 6 and battle.get("moved", 0) == 0:
            _add(mods, {"def":2,"res":2 if level >= 15 else 0})
            names.append("寸步不让")
        if level >= 5 and u.id == 8 and u.get("element", "") == "fire":
            _add(mods, {"hit":10,"atk":2 if level >= 15 else 0})
            if level >= 25 and foe.get("battle", {}).get("burning", false):
                _add(mods, {"flat":3})
            names.append("燃烧理论")
        if level >= 5 and u.id == 21 and attack:
            _add(mods, {"hit":10})
            if level >= 15 and battle.get("moved", 0) >= 3:
                _add(mods, {"atk":3})
            if level >= 25 and battle.get("moved", 0) >= 5:
                _add(mods, {"crit":10})
            names.append("苍穹霸主")
    if not names.is_empty():
        notes.append(u.name + "·" + "、".join(names))
    for status: String in battle.get("ailments", []):
        if (mods.has("ignore_aim") and status in ["blind","brand"]) or (mods.has("ignore_power") and status in ["weak","slow"]):
            continue
        if status == "mute" and not attack:
            mods.disabled = 1
        _add(mods, Catalog.STATUS.get(status, {}))
    _add(mods,battle.get("duo_bonus",{}))
    if battle.get("immune", false):
        mods.immune = 1
    if not Catalog.ready(u):
        mods.disabled = 1
    if battle.has("spell_uses"):
        mods.uses = battle.spell_uses
        mods.cost = _cost(u, 1)
    return mods


static func _support(a: Dictionary, d: Dictionary, rows: Array, army: Array, ctx: Dictionary) -> void:
    var best: int = -1
    var preferred: int = a.get("battle",{}).get("helper_id",0)
    for u: Dictionary in army:
        var rank := Bonds.rank_of(a,u)
        if rank < 2 or Catalog.dist(a,u) > mini(3,rank) or not Combat._on_board(u.pos,rows):
            continue
        var battle: Dictionary = u.get("battle", {})
        var settings: Dictionary = u.get("arts", {})
        if battle.get("assisted", false) or not settings.get("assist", true):
            continue
        if u.get("strategic", false) or (u.get("advanced", false) and not settings.get("advanced", false)):
            continue
        var dist := Catalog.dist(u, d)
        var cost := _cost(u, 1, true)
        if dist < u.min_range or dist > u.max_range or not _enough(u, cost, settings.get("reserve", 0)):
            continue
        var support := _effects(u, d, true, rows, army, [])
        support.assist = [0,0,30,40,50,50][rank]
        support.cost = cost
        support.partner = a.id
        if rank >= 4 and Bonds._tag(Bonds.key(a.id,u.id)) == "挚友":
            _add(support,{"hit":5})
        var source := Combat.Combatant.new(u,rows,support)
        source.prepare(Combat.Combatant.new(d,rows,ctx.defend),dist,false)
        var expected := mini(d.hp, source.damage(false,false))
        var score: int = int(preferred == u.id)*100000000 + Bonds.priority(a,u.id)*10000000
        score += expected*1000 + rank*100 - u.id
        if score > best:
            best = score
            ctx.helper = u
            ctx.support = support
            ctx.grade = Bonds.RANK[rank]


static func _protections(a: Dictionary, d: Dictionary, army: Array, rows: Array) -> Dictionary:
    var plans := {}
    var available := []
    for u: Dictionary in army:
        if Combat._on_board(u.pos,rows) and (_chapter(u) >= 2 or u.get("battle",{}).has("bonds")):
            available.append(u)
    for target: Dictionary in [a,d]:
        var plan := Bonds.defense(target,available)
        plans[target.id] = plan
        if plan.has("cover"):
            var ally: Dictionary = plan.cover
            var mods := _effects(ally,d if target.id == a.id else a,false,rows,army,[])
            if ally.get("level",1) >= 35:
                _add(mods,{"reduce":30})
            plan.body = Combat.Combatant.new(ally,rows,mods)
            plans[ally.id] = Bonds.defense(ally,available)
            if ally.get("arts",{}).get("awakened",false) and not ally.get("battle",{}).get("saved",false):
                plans[ally.id].save = ally.id
    return plans


static func _run(a: Dictionary, d: Dictionary, rows: Array, army: Array, rng: RandomNumberGenerator,
        art_id: String, assist: bool, events: Array, duo: Dictionary = {}) -> Dictionary:
    if a.is_empty() or d.is_empty() or not Catalog.ready(a) or d.get("rescued", false):
        return {}
    if not Combat._on_board(a.pos, rows) or not Combat._on_board(d.pos, rows) or a.pos == d.pos:
        return {}
    if a.get("battle",{}).get("absent",false) or d.get("battle",{}).get("absent",false):
        return {}
    var actor := Later.source(a,d,art_id) if Later.BOOK.has(art_id) and a.has("battle") else a
    var notes: Array[String] = []
    var attack := _effects(actor, d, true, rows, army, notes)
    var defend := _effects(d, actor, false, rows, army, notes)
    if "chain" in a.get("battle",{}).get("ailments",[]) and art_id != "clean_cut":
        defend.block = 1
    if "chain" in d.get("battle",{}).get("ailments",[]):
        attack.block = 1
    var ctx := {"attack":attack, "defend":defend, "plans":_protections(a,d,army,rows)}
    var fee := {}
    if not duo.is_empty():
        _add(attack,duo.mods)
        attack.active = true
        attack.erase("cost")
        for plan: Dictionary in ctx.plans.values():
            for guard: Dictionary in plan.guards.duplicate():
                if guard.id == duo.partner:
                    plan.guards.erase(guard)
        if duo.has("helper"):
            ctx.helper = duo.helper
            ctx.support = _effects(ctx.helper,d,true,rows,army,[])
            ctx.support.erase("cost")
            ctx.support.partner = a.id
            ctx.support.assist = duo.scale
            _add(ctx.support,duo.extra)
    elif art_id != "":
        if range_for(a, art_id) == Vector2i.ZERO:
            return {}
        var item := Catalog.entry(art_id)
        _add(attack, Later.active(art_id,a,d,rows,army) if Later.BOOK.has(art_id) else item[2])
        if art_id == "charge":
            _add(attack, {"flat":clampi(a.battle.get("moved", 0), 0, 6)})
        attack.active = true
        attack.erase("cost")
        fee = _cost(a, item[4])
        notes.push_front("%s·%s %s，双方不追击，无协攻" % [item[0], item[1], _price(fee)])
    elif assist:
        _support(a, d, rows, army, ctx)
    else:
        notes.push_front("协攻关闭")
    var result := Combat.exchange(actor, d, rows, rng, events, ctx)
    if result.is_empty():
        return {}
    if maxi(_chapter(a),_chapter(d)) >= 5:
        events[0].defended = d.id
        for e: Dictionary in events:
            if e.damage > 0:
                e.mark_attacker = true
            if e.source != a.id:
                continue
            if art_id == "clean_cut":
                e.cleanse_self = true
            if e.hit and e.target == d.id and not defend.has("immune"):
                if art_id == "ice_lock":
                    e.move_limit = 0
                if art_id == "root_song" or (art_id == "dismount" and attack.get("status","") == "weak"):
                    e.move_limit = 1
    if not fee.is_empty():
        events[0].art_fee = fee
        events[0].payer = a.id
    if result.has("assist") and not duo.is_empty():
        notes.push_front("%s联击 伤害%d 命中%d%%" % [
            ctx.helper.name,result.assist.damage,result.assist.hit])
    elif result.has("assist"):
        notes.push_front("%s %s协攻 伤害%d 命中%d%% %s" % [
            ctx.helper.name, ctx.grade, result.assist.damage, result.assist.hit, _price(ctx.support.cost)])
    elif ctx.has("helper"):
        notes.push_front("预计无法协攻")
    for u: Dictionary in [a, d]:
        if u.get("battle", {}).has("spell_uses") and (u.id != a.id or (art_id == "" and duo.is_empty())):
            notes.append(u.name + "每击消耗1次法术")
    for e: Dictionary in events:
        if e.has("covered"):
            notes.push_front("罗兰代承%d伤害" % e.damage)
        if e.has("guard_id"):
            notes.push_front("%s协防·减伤%d" % [Bonds.Book.NAMES[e.guard_id],e.prevented])
        if e.has("save_id"):
            notes.push_front("致命保护·保留1生命")
    for branch: Dictionary in result.get("branches",[]):
        if branch.critical.has("guard_id"):
            notes.append("若暴击，%s协防后伤害%d" % [
                Bonds.Book.NAMES[branch.critical.guard_id],branch.critical.damage])
    result.note = " · ".join(notes)
    result.steps = events
    return result


static func preview(a: Dictionary, d: Dictionary, rows: Array, army: Array,
        art_id: String = "", assist: bool = true) -> Dictionary:
    return _run(a, d, rows, army, null, art_id, assist, [])


static func resolve(a: Dictionary, d: Dictionary, rows: Array, army: Array,
        rng: RandomNumberGenerator, art_id: String = "", assist: bool = true) -> Array:
    var events: Array = []
    _run(a, d, rows, army, rng, art_id, assist, events)
    return events


static func _pay(u: Dictionary, cost: Dictionary) -> void:
    if cost.is_empty():
        return
    var wallet: Dictionary = u if cost.key == "durability" else u.battle
    wallet[cost.key] = maxi(0, wallet[cost.key] - cost.amount)


static func commit(army: Array, events: Array) -> void:
    var units := {}
    for u: Dictionary in army:
        units[u.id] = u
    for e: Dictionary in events:
        if e.get("committed", false):
            continue
        if e.has("defended") and units.has(e.defended):
            units[e.defended].get_or_add("battle",{}).defended = true
        if e.has("mark_attacker") and units.has(e.target):
            units[e.target].get_or_add("battle",{}).last_attacker = e.source
        if e.has("move_limit") and units.has(e.target):
            var state: Dictionary = units[e.target].get_or_add("battle",{})
            state.move_limit = mini(e.move_limit,state.get("move_limit",e.move_limit))
        if e.has("cleanse_self") and units.has(e.source):
            units[e.source].battle.erase("ailments")
            units[e.source].battle.erase("move_limit")
        if e.has("art_fee") and units.has(e.payer):
            _pay(units[e.payer], e.art_fee)
        if units.has(e.source):
            var source: Dictionary = units[e.source]
            _pay(source, e.get("cost", {}))
            if e.get("assist", false):
                source.battle.assisted = true
        if e.has("guard_id") and units.has(e.guard_id):
            units[e.guard_id].battle.assisted = true
        if e.has("covered") and units.has(e.target):
            units[e.target].battle.covered = true
        if e.has("save_id") and units.has(e.save_id):
            units[e.save_id].battle.saved = true
        if e.has("status") and units.has(e.target):
            var target: Dictionary = units[e.target]
            if target.hp > 0:
                if not target.battle.has("ailments"):
                    target.battle.ailments = []
                if e.status not in target.battle.ailments:
                    target.battle.ailments.append(e.status)
        e.committed = true
