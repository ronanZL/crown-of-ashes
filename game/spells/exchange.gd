extends RefCounted

const Book = preload("res://spells/book.gd")
const Field = preload("res://spells/field.gd")
const Arts = Book.Arts


static func restricted(id: String) -> bool:
    return id in Book.STRATEGIC or id in Book.AREA


# 只改交战副本。法器提供原魔弹相对学徒法器的修正，保留负重、暴击与锻造。
static func project(u: Dictionary, foe: Dictionary, rows: Array, field: Dictionary, initiating: bool) -> void:
    var b: Dictionary = u.get_or_add("battle",{})
    u.def += b.get("ward",0)
    u.res += b.get("ward",0)
    var id := Book.active(u)
    if id=="":
        return
    b.erase("spell_uses")
    if Book.reason(u,id,initiating)!="" or (not initiating and restricted(id)):
        u.min_range = 999
        u.max_range = 0
        return
    if not foe.is_empty() and (not Field.sight(u.pos,foe.pos,rows) or Field.region(u.pos,field)!=Field.region(foe.pos,field)):
        u.min_range = 999
        u.max_range = 0
        return
    if u.id==19 and u.level>=5 and not rows.is_empty() and rows[u.pos.y][u.pos.x]=="f":
        u.mag += 2
        if u.level>=15:
            u.hit += 10
    if id=="bolt":
        return
    var s: Array = Book.TABLE[id]
    u.element = s[10]
    u.advanced = id in Book.ADVANCED
    u.strategic = restricted(id)
    u.mt += s[8]-4
    u.hit += s[9]-90
    u.min_range = s[5]
    u.max_range = s[6]
    b.spell_uses = b.grimoire.uses[id]+int(Book.free_cast(u,id))
    if restricted(id):
        b.spell_uses = 1
    if id=="abyss":
        u.hp -= 5
    if foe.is_empty():
        return
    var wet: bool = field.get("weather","") in ["rain","storm"] or foe.get("battle",{}).get("wet",false)
    match u.element:
        "wind":
            if foe.get("flying",false):
                u.mt *= 2
        "storm":
            if wet:
                u.mt += 3
        "fire":
            if wet:
                u.mt = maxi(0,u.mt-2)
        "dark":
            if u.id==34 and u.level>=5:
                u.hit += 10
                if u.level>=15 and not Field.statuses(foe).is_empty():
                    u.mt += 2


static func _annotate(event: Dictionary,u: Dictionary,discounted: Dictionary,initiating: bool) -> void:
    var id := Book.active(u)
    if id=="" or id=="bolt":
        return
    event.spell = id
    var s: Array = Book.TABLE[id]
    if Book.free_cast(u,id) and not discounted.has(u.id) and event.has("cost"):
        event.cost = event.cost.duplicate()
        event.cost.amount -= 1
        event.free_spell = id
        discounted[u.id] = true
    if event.hit:
        if id in Book.STATUS:
            event.spell_status = Book.STATUS[id]
        if s[10]=="fire":
            event.ignite = true
        var percent := 50 if id=="leech" else 0
        if initiating and u.id==34 and u.level>=25 and s[10]=="dark":
            percent += 15
        if percent>0:
            event.drain = floori(event.damage*percent/100.0)


static func _splash(center: Dictionary,a: Dictionary,d: Dictionary,army: Array,rows: Array,field: Dictionary) -> Array:
    var events := []
    if not center.hit:
        return events
    for target: Dictionary in army:
        if target.team!=d.team or target.id==d.id or not Arts.Catalog.ready(target):
            continue
        if Field.distance(d.pos,target.pos)!=1 or not Field.valid(target.pos,rows,field):
            continue
        if Field.region(target.pos,field)!=Field.region(d.pos,field) or not Field.sight(d.pos,target.pos,rows):
            continue
        if target.get("battle",{}).get("immune",false):
            continue
        # 外围沿用中心命中，不暴击。使用外围自身魔防与战斗减伤，另算半伤。
        var source := a.duplicate(true)
        source.min_range = 1
        source.max_range = 99
        source.battle.spell_uses = 1
        var forecast := Arts.preview(source,target,rows,army,"",false)
        if forecast.is_empty():
            continue
        var amount := floori(forecast.attacker.damage*0.5)
        events.append({"source":a.id,"target":target.id,"damage":mini(target.hp,amount),
            "hit":true,"crit":false,"splash":true,"spell":center.spell,"ignite":true})
    return events


static func run(a: Dictionary,d: Dictionary,base: Array,army: Array,rng: RandomNumberGenerator,
        art_id: String,assist: bool,field: Dictionary) -> Dictionary:
    if a.is_empty() or d.is_empty() or a.get("acted",false) or a.team==d.team:
        return {}
    var rows := Field.terrain(base,field)
    if not Field.valid(a.pos,rows,field) or not Field.valid(d.pos,rows,field) or Field.region(a.pos,field)!=Field.region(d.pos,field):
        return {}
    var id := Book.active(a)
    if id!="" and (Book.reason(a,id)!="" or not Field.sight(a.pos,d.pos,rows)):
        return {}
    if restricted(id):
        if art_id!="":
            return {}
        assist = false
    var copy := army.duplicate(true)
    var units := {}
    for u: Dictionary in copy:
        units[u.id] = u
        if not Arts.Combat._on_board(u.pos,rows) or u.hp<=0:
            continue
        if Field.region(u.pos,field)!=Field.region(a.pos,field):
            u.disabled = true
            continue
        project(u,d if u.team==a.team else a,rows,field,u.id==a.id)
    if not units.has(a.id) or not units.has(d.id):
        return {}
    var actor: Dictionary = units[a.id]
    var defender: Dictionary = units[d.id]
    var result := {}
    var events := []
    if rng==null:
        result = Arts.preview(actor,defender,rows,copy,art_id,assist)
        if result.is_empty():
            return {}
        events = result.steps
    else:
        events = Arts.resolve(actor,defender,rows,copy,rng,art_id,assist)
    if events.is_empty():
        return {}
    var discounted := {}
    var first: Dictionary = events[0]
    if id=="abyss":
        first.blood = a.id
    if first.has("art_fee") and id not in ["","bolt"]:
        first.cast_id = id
    if first.has("art_fee") and id!="" and Book.free_cast(actor,id):
        first.art_fee.amount -= 1
        first.free_art = id
        discounted[a.id] = true
    var expanded := []
    for e: Dictionary in events:
        _annotate(e,units[e.source],discounted,e.source==a.id)
        if units[e.target].battle.get("immune",false):
            e.erase("ignite")
            e.erase("spell_status")
        expanded.append(e)
        if e.get("spell","") in Book.AREA:
            expanded.append_array(_splash(e,actor,defender,copy,rows,field))
        if rng==null and e.has("drain"):
            var panel: Dictionary = result.attacker if e.source==a.id else result.defender
            if panel.remaining_hp>0:
                panel.remaining_hp = mini(units[e.source].max_hp,panel.remaining_hp+e.drain)
    result.steps = expanded
    if rng==null:
        for e: Dictionary in expanded:
            e.prediction = true
        if id!="":
            result.note = Book.TABLE[id][0]+"　"+result.note
            if id=="abyss":
                result.note += "　另耗 5 生命"
            if first.has("free_art"):
                result.note += "　过目不忘减耗 1 次"
    return result


# 主控先按事件扣实际伤害，再调用一次。按事件中的法术 ID 暂挂 Arts 的单池，保留外部原池。
static func commit(army: Array,events: Array) -> void:
    var units := {}
    for u: Dictionary in army:
        units[u.id] = u
    var pending := []
    var pools := {}
    var previous := {}
    for e: Dictionary in events:
        if e.get("committed",false) or e.get("prediction",false):
            continue
        pending.append(e)
        if e.has("spell") and units.has(e.source):
            pools[e.source] = e.spell
        if e.get("art_fee",{}).get("key","")=="spell_uses" and e.has("cast_id"):
            pools[e.payer] = e.cast_id
    if pending.is_empty():
        return
    for uid: int in pools:
        var b: Dictionary = units[uid].battle
        if b.has("spell_uses"):
            previous[uid] = b.spell_uses
        b.spell_uses = b.grimoire.uses[pools[uid]]
    Arts.commit(army,pending)
    for uid: int in pools:
        var b: Dictionary = units[uid].battle
        b.grimoire.uses[pools[uid]] = b.spell_uses
        if previous.has(uid):
            b.spell_uses = previous[uid]
        else:
            b.erase("spell_uses")
    for e: Dictionary in pending:
        var u: Dictionary = units[e.source]
        var t: Dictionary = units[e.target]
        if e.has("free_art"):
            units[e.payer].battle.grimoire.free.append(e.free_art)
        if e.has("free_spell"):
            u.battle.grimoire.free.append(e.free_spell)
        if e.has("blood"):
            var payer: Dictionary = units[e.blood]
            payer.hp = maxi(0,payer.hp-5)
        if t.hp>0 and e.has("spell_status"):
            var states: Array = t.battle.get_or_add("ailments",[])
            if e.spell_status not in states:
                states.append(e.spell_status)
        if e.get("ignite",false):
            if t.hp>0:
                t.battle.burning = true
            elif u.id==8 and u.level>=35 and not u.battle.get("refunded",false) and e.spell not in Book.STRATEGIC:
                var pool: Dictionary = u.battle.grimoire.uses
                pool[e.spell] = mini(Book.capacity(u,e.spell),pool[e.spell]+1)
                u.battle.refunded = true
        if u.hp>0 and e.has("drain"):
            u.hp = mini(u.max_hp,u.hp+e.drain)
