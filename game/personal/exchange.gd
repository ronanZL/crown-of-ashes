extends RefCounted

# 一次交战独占临时状态。预测省略掷骰，和实战使用同一结算顺序。
const Combat = preload("res://core/combat/combat.gd")
const Catalog = preload("res://skills/catalog.gd")
const Bonds = preload("res://skills/bonds.gd")
const Effects = preload("res://personal/effects.gd")
const Battle = preload("res://personal/commands.gd")

var army: Array = []
var rows: Array
var units := {}
var base := {}
var ledger := {"plans":{}, "lost":{}, "spent":{}}
var rng: RandomNumberGenerator
var events: Array
var notes: Array[String]
var branches := []
var attacker: Dictionary
var defender: Dictionary
var distance: int
var art: String
var next_counter := {}
var panels := {}
var extra_hp := {}


static func _available(u: Dictionary, field: Array) -> bool:
    return Catalog.ready(u) and not u.get("battle",{}).get("absent",false) and Combat._on_board(u.pos,field)


static func cover_for(all: Array, field: Array) -> Dictionary:
    for u: Dictionary in all:
        if u.id == 2 and Battle.stage(u) >= 3 and _available(u,field) and (
                not u.get("battle",{}).get("covered",false) and u.get("arts",{}).get("cover",true)):
            return u
    return {}


static func _magic(u: Dictionary) -> bool:
    return u.kind == "magic" or u.get("magic",false)


func _context(u: Dictionary, foe: Dictionary) -> Dictionary:
    var b: Dictionary = u.get("battle",{})
    var forest: bool = rows[u.pos.y][u.pos.x] == "f" or b.get("brush",false)
    var natural: bool = forest or b.get("natural",false)
    var avenging: bool = b.get("avenging",false)
    for ally: Dictionary in army:
        if Battle.read(ally).get("terrain") == u.pos:
            natural = true
        if ally.team != u.team or ally.id == u.id or ally.hp <= 0:
            continue
        if u.id == 12 and foe.id in Battle.read(ally).get("previous_damage",[]):
            avenging = true
        if u.id == 13 and Battle.distance(u,ally) <= 2:
            if foe.id in Battle.read(ally).get("previous_attackers",[]):
                avenging = true
    var debuffs: Dictionary = foe.get("battle",{})
    var active: bool = u.id == attacker.id
    var tags := {"active":active,"counter":u.id == defender.id,"enemy_phase":attacker.team != 0,
        "active_art":base[attacker.id].has("active"),"art":art if active else "",
        "distance":distance if u.id in [attacker.id,defender.id] else Battle.distance(u,foe),
        "moved":b.get("moved",0),"straight":b.get("straight",0),"avenging":avenging,
        "magic":_magic(u),"incoming_magic":_magic(foe),
        "element":u.get("element","dark" if u.get("weapon") == "暗之法器" else ""),
        "original_weight":maxi(0,u.wt-u.get("gear_bonus",{}).get("wt",0)),
        "building":foe.get("building",false),"burning":debuffs.get("burning",false),
        "debuffed":not debuffs.get("ailments",[]).is_empty() or not debuffs.get("cleansable",{}).is_empty()
            or debuffs.get("burning",false) or Battle.read(foe).get("exposed",false),
        "forest":forest,"natural":natural,"cover":natural,"weather":b.get("weather",""),
        "canto":b.get("canto",false),"push_legal":b.get("push_legal",false),
        "advanced":u.get("advanced",false),"ordinary":u.get("ordinary",false),
        "strategic":u.get("strategic",false)}
    if u.has("spell") or b.has("spell"):
        tags.spell = b.get("spell",u.get("spell",""))
    if u.id == defender.id:
        tags.merge(next_counter)
    return tags


func _fighter(u: Dictionary, foe: Dictionary, tags: Dictionary) -> Combat.Combatant:
    var mods: Dictionary = base[u.id].duplicate()
    var bonus := Effects.modifiers(u,foe,army,tags)
    for key: String in ["hit","avoid","crit","def","res"]:
        mods[key] = mods.get(key,0) + bonus[key]
    # 旧战场沿用原装备规则。无相与新战场共用一次拳套回避。
    if u.kind == "fist" and foe.kind != "fist" and (Battle.read(u).has("battle_id") or Effects.Gear.equipped(u)):
        mods.avoid += 15
    mods.atk = mods.get("atk",0) + bonus.attack + (bonus.mag if _magic(u) else bonus.get("str",0))
    mods.weight = mods.get("weight",0) - bonus.wt + bonus.get("con",0)
    mods.speed = mods.get("speed",0) + bonus.get("spd",0)
    mods.guard = mods.get("guard",0) + bonus.flat
    mods.flat = mods.get("flat",0) + bonus.damage
    mods.factor = mods.get("factor",1.0) * (100-bonus.reduction)/100.0
    mods.pierce = mods.get("pierce",0) + bonus.ignore_def
    mods.threshold = mini(mods.get("threshold",4),bonus.get("follow_gap",4))
    if bonus.has("crit_factor"):
        mods.helm = 1
    if bonus.no_counter and tags.counter:
        mods.disabled = 1
    if bonus.has("parry_chance"):
        mods.parry = bonus.parry_chance
        mods.parry_pct = bonus.parry_pct
    if bonus.has("might_factor") and not mods.has("armor"):
        mods.atk += u.mt * (bonus.might_factor-1)
    if bonus.has("skl"):
        var actor := u.duplicate()
        actor.skl += bonus.skl
        u = actor
    return Combat.Combatant.new(u,rows,mods)


func _pair(u: Dictionary, v: Dictionary, first: bool = true, guarded: bool = false) -> Array:
    var tags := _context(u,v)
    var target_tags := _context(v,u)
    target_tags.guarded = guarded
    var target := _fighter(v,u,target_tags)
    var source := _fighter(u,v,tags)
    if u.id in [32,33] and Battle.stage(u) > 0:
        tags.faster = source.speed > target.speed
        tags.first = first
        tags.can_follow = source.speed-target.speed >= source.mods.threshold and not target.mods.has("block") \
            and not tags.active_art and source.mods.get("uses",2) >= 2
        source = _fighter(u,v,tags)
        if u.id == 32 and source.speed-target.speed >= source.mods.threshold:
            tags.speed_follow = true
            source.mods.follow = source.mods.get("follow",0) + Effects.modifiers(u,v,army,tags).damage
    if not (tags.counter and base[attacker.id].has("silence")):
        source.prepare(target,tags.distance,tags.active)
    if tags.counter and tags.active_art:
        source.count = mini(source.count,1)
    return [source,target,tags]


# 协攻择优也用相同的攻防转换，不触发事件、不消耗次数。
func estimate(a: Dictionary, d: Dictionary, helper: Dictionary, field: Array, all: Array,
        ctx: Dictionary, support: Dictionary) -> int:
    attacker = a
    defender = d
    rows = field
    distance = Catalog.dist(a,d)
    base[a.id] = ctx.attack
    base[d.id] = ctx.defend
    base[helper.id] = support
    for u: Dictionary in all:
        if _available(u,field):
            army.append(u)
    var source: Combat.Combatant = _pair(helper,d)[0]
    return mini(d.hp,source.damage(false,false))


func _protect(target: Dictionary, amount: int, guarded: bool, e: Dictionary) -> int:
    var split := Battle.split(target,army,amount)
    for id: int in split.shares:
        units[id].hp -= split.shares[id]
        extra_hp[id] = true
    if not split.shares.is_empty():
        e.shares = split.shares
        notes.append("群星共鸣·分担%d" % (amount-split.damage))
    var elena := Battle.find(army,3)
    var rank := 0 if elena.is_empty() else maxi(0,Bonds.rank_of(target,elena))
    var tags := {"guarded":guarded,"elena_support":Bonds.RANK[rank]}
    var saved := Battle.lethal(target,army,split.damage,tags,true)
    if saved.get("chance",0) > 0:
        e.save_chance = saved.chance
        if rng != null:
            tags.roll = rng.randi_range(0,99)
            saved = Battle.lethal(target,army,split.damage,tags,true)
        else:
            notes.append("命运偏爱·%d%%保留1生命" % saved.chance)
    if saved.source != 0:
        e.save_id = saved.source
    return mini(target.hp,saved.damage)


func _impact(u: Dictionary, v: Dictionary, tags: Dictionary, e: Dictionary) -> void:
    v.hp -= e.damage
    if e.damage > 0:
        Effects.event("hurt",v,u,army)
        if u.team != 0:
            var sources: Array = Battle.edit(v).get_or_add("damage_sources",[])
            if u.id not in sources:
                sources.append(u.id)
    tags.damage = e.damage
    var before: int = u.hp
    e.merge(Effects.event("hit",u,v,army,tags))
    if v.hp <= 0:
        ledger.lost[v.id] = true
        e.merge(Effects.event("kill",u,v,army,tags))
        var mage := Battle.find(army,28)
        if not mage.is_empty():
            Effects.event("death",mage,v,army)
    if u.hp != before:
        extra_hp[u.id] = true
        e.recovery = u.hp-before
        notes.append("%s恢复%d生命" % [u.name,e.recovery])


func _strike(u: Dictionary, original: Dictionary, follow: bool = false, previous: int = -1) -> void:
    if u.hp <= 0 or original.hp <= 0:
        return
    var v := original
    if ledger.has("can_cover") and not ledger.has("covered") and Battle.guard(v,army) != v.id:
        v = units[2]
    var guarded: bool = v.id != original.id
    var pair := _pair(u,v,previous < 0 and not follow,guarded)
    var source: Combat.Combatant = pair[0]
    var target: Combat.Combatant = pair[1]
    var tags: Dictionary = pair[2]
    if source.count == 0:
        return
    if tags.counter:
        next_counter.clear()
    var rate := source.hit_rate(follow)
    var hit := rng == null or Combat._hits(rng.randi_range(0,99),rng.randi_range(0,99),rate)
    var e := {"source":u.id,"target":v.id,"damage":0,"hit":hit,"crit":false}
    if guarded:
        e.covered = original.id
        e.hit_rate = rate
        e.crit_rate = source.crit
        if hit:
            ledger.covered = true
            Battle.guard(original,army,true)
    if tags.counter and (tags.get("dodged",false) or tags.get("parried",false)):
        e.hit_rate = rate
        e.crit_rate = source.crit
    if not hit and v.id == defender.id:
        next_counter.dodged = true
    if source.mods.has("assist"):
        e.assist = true
        e.partner = source.mods.partner
        ledger.spent[u.id] = true
    if source.mods.has("cost"):
        e.cost = source.mods.cost
        if e.cost.get("key") == "spell_uses" and Effects.event("cast",u,v,army,tags).get("free_cast",false):
            e.erase("cost")
            e.free_cast = true
    if not panels.has(u.id):
        panels[u.id] = source.forecast()
    elif follow or previous >= 0:
        panels[u.id].follow_damage = source.damage(follow,false,previous)
    if hit:
        if target.mods.get("parry",0) > 0 and not target.mods.has("immune"):
            e.parry_chance = target.mods.parry
            if rng == null:
                notes.append("招架·%s%%" % str(e.parry_chance))
            elif rng.randi_range(0,99) < e.parry_chance:
                target.mods.factor *= (100-target.mods.parry_pct)/100.0
                e.parried = true
                if v.id == defender.id:
                    next_counter.parried = true
        e.crit = rng != null and not e.has("assist") and rng.randi_range(0,99) < source.crit
        var choice := Combat._guard(ledger,target,source,follow,e.crit,previous)
        if rng == null:
            var critical := Combat._guard(ledger,target,source,follow,true,previous) if source.crit > 0 else {}
            branches.append({"target":v.id,"normal":choice,"critical":critical})
        if choice.has("guard_id"):
            ledger.guarded = true
            ledger.spent[choice.guard_id] = true
            e.guard_id = choice.guard_id
            e.prevented = choice.prevented
        e.damage = _protect(v,choice.damage,guarded,e)
        _impact(u,v,tags,e)
        if source.mods.has("status") and not target.mods.has("immune") and v.hp > 0:
            if Battle.prevent_status(v,true,true):
                e.resisted = true
            else:
                e.status = source.mods.status
                e.merge(Effects.event("status",u,v,army,{"extendable":true}))
    events.append(e)


func run(a: Dictionary, d: Dictionary, field: Array, all: Array, random: RandomNumberGenerator,
        steps: Array, ctx: Dictionary, messages: Array[String]) -> Dictionary:
    rows = field
    rng = random
    events = steps
    notes = messages
    distance = Catalog.dist(a,d)
    art = ctx.art
    base[a.id] = ctx.attack
    base[d.id] = ctx.defend
    if ctx.has("body"):
        ledger.can_cover = true
        base.get_or_add(2,ctx.body)
    if ctx.has("helper"):
        base[ctx.helper.id] = ctx.support
    _copy_army(a,d,all)
    if not units.has(a.id) or not units.has(d.id):
        return {}
    attacker = units[a.id]
    defender = units[d.id]
    _plans(ctx)
    Effects.event("defend",defender,attacker,army)
    if attacker.team != 0:
        var attackers: Array = Battle.edit(defender).get_or_add("attackers",[])
        if a.id not in attackers:
            attackers.append(a.id)
    var lead: Combat.Combatant = _pair(attacker,defender)[0]
    if lead.count == 0:
        return {}
    var reply: Combat.Combatant = _pair(defender,attacker)[0]
    _exchange(lead,reply,ctx)
    Effects.event("attack",attacker,defender,army)
    return _result(all,ctx,lead,reply)


# 装备、支援、战技全程只读。只复制会在模拟中变动的战场子树。
func _copy_army(a: Dictionary, d: Dictionary, all: Array) -> void:
    for member: Dictionary in all:
        var actor: Dictionary = a if member.id == a.id else (d if member.id == d.id else member)
        if actor.id != d.id and not _available(actor,rows):
            continue
        var u := actor.duplicate()
        u.battle = actor.get("battle",{}).duplicate()
        u.battle.personal = Battle.read(actor).duplicate(true)
        # 兼容战役旧档的觉醒与保命标记，统一在 Battle.lethal 消耗。
        if u.id in [2,3] and u.team == 0 and not u.get("temporary",false):
            u.personal = actor.get("personal",{}).duplicate()
            if u.get("arts",{}).get("awakened",false):
                u.personal.get_or_add("awakened",true)
            if u.battle.get("saved",false):
                u.battle.personal.star_used = true
        units[u.id] = u
        army.append(u)


func _plans(ctx: Dictionary) -> void:
    for id: int in base:
        if not units.has(id):
            continue
        var plan := Bonds.defense(units[id],army)
        for g: Dictionary in plan.guards.duplicate():
            if g.id == ctx.get("partner",-1):
                plan.guards.erase(g)
        ledger.plans[id] = plan


func _exchange(lead: Combat.Combatant, reply: Combat.Combatant, ctx: Dictionary) -> void:
    var first: bool = reply.count > 0 and reply.mods.has("first")
    if first:
        _strike(defender,attacker)
    _strike(attacker,defender)
    if lead.mods.has("double") and attacker.hp > 0 and defender.hp > 0:
        var opening: Dictionary = events.back()
        var previous := lead.raw_damage(false,opening.crit) if opening.hit else 0
        _strike(attacker,defender,false,previous)
        if attacker.kind == "axe" and opening.hit and not events.back().hit and not opening.has("covered") \
                and not opening.has("guard_id") and not opening.has("save_id") and not opening.has("shares"):
            var extra := clampi(lead.damage(false,opening.crit,0)-opening.damage,0,defender.hp)
            opening.damage += extra
            defender.hp -= extra
    if ctx.has("helper") and attacker.hp > 0 and units.has(ctx.helper.id) and not ledger.spent.has(ctx.helper.id):
        _strike(units[ctx.helper.id],defender)
    if not first:
        _strike(defender,attacker)
    if lead.count == 2 and not lead.mods.has("double"):
        _strike(attacker,defender,true)
    elif reply.count == 2:
        _strike(defender,attacker,true)


func _result(all: Array, ctx: Dictionary, lead: Combat.Combatant, reply: Combat.Combatant) -> Dictionary:
    var a := attacker
    var d := defender
    var result := {"attacker":panels.get(a.id,lead.forecast()),"defender":panels.get(d.id,reply.forecast()),
        "remaining":{}}
    result.attacker.count = lead.count
    result.defender.count = reply.count
    result.attacker.remaining_hp = attacker.hp
    result.defender.remaining_hp = defender.hp
    if not branches.is_empty():
        result.branches = branches
    if ctx.has("helper") and panels.has(ctx.helper.id):
        result.assist = panels[ctx.helper.id]
        result.assist.count = 1
        result.assist.source = ctx.helper.id
    var changes := {}
    for member: Dictionary in all:
        var id: int = member.id
        result.remaining[id] = units.get(id,member).hp
        if not units.has(id):
            continue
        var state := Battle.read(units[id])
        var old := Battle.read(member)
        var patch := {}
        for key: String in state:
            if old.get(key) != state[key]:
                patch[key] = state[key]
        if old.has("immunity") and not state.has("immunity"):
            patch.immunity = false
        if not patch.is_empty():
            changes[id] = patch
        if extra_hp.has(id):
            extra_hp[id] = units[id].hp
    events.back().personal_changes = changes
    if not extra_hp.is_empty():
        events.back().personal_hp = extra_hp
    return result


# 主控照旧扣除各击 damage。额外恢复或分担可能影响后续生死，按副本终值校准。
static func commit(roster: Dictionary, e: Dictionary) -> void:
    for id: int in e.get("personal_changes",{}):
        if roster.has(id):
            Battle.edit(roster[id]).merge(e.personal_changes[id].duplicate(true),true)
    for id: int in e.get("personal_hp",{}):
        if roster.has(id):
            roster[id].hp = e.personal_hp[id]
    if e.has("refund_spell") and roster.has(e.source) and e.has("cost") and e.cost.get("key") == "spell_uses":
        var b: Dictionary = roster[e.source].battle
        if b.has("spell_uses"):
            b.spell_uses += 1
