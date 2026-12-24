extends RefCounted


class Combatant:
    var unit: Dictionary
    var mods: Dictionary
    var hp: int
    var speed: int
    var defense: int
    var resist: int
    var avoid: int
    var count: int = 0
    var base: int = 0
    var accuracy: int = 0
    var opening_bonus: int = 0
    var crit: int = 0
    var incoming: Dictionary
    var distance_used: int
    var initiator: bool

    func _init(actor: Dictionary, rows: Array, effects: Dictionary) -> void:
        unit = actor
        mods = effects
        hp = unit.hp
        speed = maxi(0, unit.spd + mods.get("speed", 0) - maxi(0, unit.wt - mods.get("weight", 0) - unit.con))
        var pos: Vector2i = unit.pos
        var forest: bool = rows[pos.y][pos.x] == "f" and not unit.get("flying", false)
        defense = maxi(0, unit.def + int(forest) + mods.get("def", 0))
        resist = maxi(0, unit.get("res", 0) + mods.get("res", 0))
        avoid = speed * 2 + unit.luck + (20 if forest else 0) + mods.get("avoid", 0)

    func prepare(target: Combatant, distance: int, initiating: bool) -> void:
        if distance < unit.min_range or distance > unit.max_range + mods.get("reach", 0):
            return
        if mods.get("uses", 1) <= 0 or mods.has("disabled"):
            return
        distance_used = distance
        initiator = initiating
        incoming = target.mods
        var faster: bool = speed - target.speed >= mods.get("threshold", 4)
        count = 2 if faster and not target.mods.has("block") else 1
        count = mini(count, mods.get("uses", 2))
        if mods.has("active"):
            count = 2 if mods.has("double") else 1
        var flying: bool = target.unit.get("flying", false)
        var might: int = unit.mt
        if mods.has("armor") and target.unit.get("armored", false):
            might *= 3
        elif unit.kind == "lance" and target.unit.mounted and not flying:
            might *= 2
        elif unit.kind == "bow" and flying:
            might *= 3
        var magic: bool = unit.kind == "magic" or unit.get("magic", false)
        var power: int = unit.get("mag", 0) if magic else unit.str
        var protection: int = target.resist if magic else target.defense
        var penetration: int = mods.get("shred" if magic else "pierce", 0)
        protection -= floori(protection * mini(100, penetration) / 100.0)
        base = maxi(0, power + might + mods.get("atk", 0) - protection)
        accuracy = unit.hit + unit.skl * 2 + floori(unit.luck / 2.0) + mods.get("hit", 0) - target.avoid
        if initiating and unit.kind == "axe" and distance == 1 and unit.max_range == 1 and not mods.has("active"):
            opening_bonus = 5
        crit = clampi(unit.crit + floori(unit.skl / 2.0) + mods.get("crit", 0)
            - target.unit.luck - target.mods.get("dodge", 0), 0, 100)
        if mods.has("safe") or mods.has("assist"):
            crit = 0

    func hit_rate(follow: bool) -> int:
        if count > 0 and mods.has("sure"):
            return 100
        return clampi(accuracy + (0 if follow else opening_bonus), 0, 100)

    func raw_damage(follow: bool, critical: bool) -> int:
        if count == 0 or incoming.has("immune"):
            return 0
        var amount: int = maxi(0, base + mods.get("flat", 0))
        amount = floori(amount * mods.get("scale", 100) / 100.0)
        if follow:
            amount += mods.get("follow", 0)
            if unit.kind == "sword":
                amount = floori(amount * 1.2)
        if critical:
            amount *= 2 if incoming.has("helm") else 3
        return amount

    func damage(follow: bool, critical: bool, previous: int = -1, reduction: int = 0) -> int:
        if count == 0 or incoming.has("immune"):
            return 0
        var amount := raw_damage(follow, critical)
        if unit.kind == "axe":
            if not mods.has("double"):
                amount = maxi(5, amount)
            elif previous >= 0:
                amount = maxi(5 - previous, amount)
        if follow:
            amount -= incoming.get("brace", 0)
        amount = maxi(0, amount - incoming.get("guard", 0))
        amount = floori(amount * maxf(0.4, incoming.get("factor", 1.0) * (100-reduction) / 100.0))
        return floori(amount * mods.get("assist", 100) / 100.0)

    func forecast() -> Dictionary:
        return {
            "damage": damage(false, false),
            "hit": hit_rate(false), "crit": crit, "count": count,
            "follow_damage": damage(not mods.has("double"), false, raw_damage(false, false)) if count == 2 else 0,
            "remaining_hp": hp,
        }


static func preview(a: Dictionary, d: Dictionary, rows: Array) -> Dictionary:
    return exchange(a, d, rows, null, [], {})


static func resolve(a: Dictionary, d: Dictionary, rows: Array, rng: RandomNumberGenerator) -> Array:
    var events: Array = []
    exchange(a, d, rows, rng, events, {})
    return events


static func _on_board(pos: Vector2i, rows: Array) -> bool:
    return pos.y >= 0 and pos.y < rows.size() and pos.x >= 0 and pos.x < rows[pos.y].length()


static func exchange(a: Dictionary, d: Dictionary, rows: Array, rng: RandomNumberGenerator,
        events: Array, context: Dictionary) -> Dictionary:
    if a.is_empty() or d.is_empty() or a.hp <= 0 or d.hp <= 0 or a.team == d.team:
        return {}
    if not _on_board(a.pos, rows) or not _on_board(d.pos, rows):
        return {}
    var delta: Vector2i = (a.pos - d.pos).abs()
    var distance := delta.x + delta.y
    var attacker := Combatant.new(a, rows, context.get("attack", {}))
    var defender := Combatant.new(d, rows, context.get("defend", {}))
    attacker.prepare(defender, distance, true)
    if attacker.count == 0:
        return {}
    if not attacker.mods.has("silence"):
        defender.prepare(attacker, distance, false)
    if attacker.mods.has("active"):
        defender.count = mini(1, defender.count)
    var ledger := {"rows":rows,"plans":context.get("plans",{}),"spent":{},"lost":{},"saves":{},"branches":[]}
    var first: bool = defender.count > 0 and defender.mods.has("first")
    if first:
        _strike(ledger, defender, attacker, false, rng, events)
    _strike(ledger, attacker, defender, false, rng, events)
    if attacker.mods.has("double") and attacker.hp > 0 and defender.hp > 0:
        var opening: Dictionary = events.back()
        var previous := attacker.raw_damage(false, opening.crit) if opening.hit else 0
        _strike(ledger, attacker, defender, false, rng, events, previous)
        # 第二段落空时，整组斧保底归入唯一命中的第一段。
        if a.kind == "axe" and opening.hit and not events.back().hit \
                and not opening.has("covered") and not opening.has("guard_id") and not opening.has("save_id"):
            var extra := mini(defender.hp, attacker.damage(false, opening.crit, 0) - opening.damage)
            opening.damage += extra
            defender.hp -= extra
    var helper: Combatant
    if context.has("helper") and attacker.hp > 0 and defender.hp > 0 \
            and not ledger.spent.has(context.helper.id) and not ledger.lost.has(context.helper.id):
        var ally: Dictionary = context.helper
        helper = Combatant.new(ally, rows, context.support)
        delta = (ally.pos - d.pos).abs()
        helper.prepare(defender, delta.x + delta.y, false)
        _strike(ledger, helper, defender, false, rng, events)
    if not first:
        _strike(ledger, defender, attacker, false, rng, events)
    if attacker.count == 2 and not attacker.mods.has("double"):
        _strike(ledger, attacker, defender, true, rng, events)
    elif defender.count == 2:
        _strike(ledger, defender, attacker, true, rng, events)

    var result := {"attacker": attacker.forecast(), "defender": defender.forecast()}
    if context.has("plans") and not ledger.branches.is_empty():
        result.branches = ledger.branches
    if helper != null:
        helper.count = 1
        result.assist = helper.forecast()
        result.assist.source = helper.unit.id
    return result


static func _hits(first: int, second: int, rate: int) -> bool:
    return first + second < rate * 2


# 不提前截到剩余 HP，否则过量伤害也会被协防错误地救下。
static func _guard(ledger: Dictionary, target: Combatant, source: Combatant, follow: bool,
        critical: bool, previous: int) -> Dictionary:
    var raw := source.damage(follow,critical,previous)
    var choice := {"damage":raw}
    if raw == 0 or ledger.has("guarded") or not ledger.plans.has(target.unit.id):
        return choice
    var best := -1
    var lethal := raw >= target.hp
    var maximum: int = target.unit.get("max_hp",target.unit.hp)
    for g: Dictionary in ledger.plans.get(target.unit.id,{}).get("guards",[]):
        if ledger.spent.has(g.id) or ledger.lost.has(g.id):
            continue
        if not lethal:
            if g.policy == "lethal" or (g.policy == "normal" and raw*5 < maximum):
                continue
            if g.policy == "danger" and (target.hp-raw)*10 >= maximum*3:
                continue
        var rate: int = [0,0,15,20,25,25][g.level]
        if g.watch and target.hp*10 < maximum*3:
            rate += 5
        var reduced := source.damage(follow,critical,previous,rate)
        var score: int = int(lethal and reduced < target.hp)*100000000 + g.priority*10000000
        score += (raw-reduced)*1000 + g.level*100 - g.id
        if score > best and reduced < raw:
            best = score
            choice = {"damage":reduced,"guard_id":g.id,"prevented":raw-reduced}
    return choice


static func _strike(ledger: Dictionary, source: Combatant, target: Combatant, follow: bool,
        rng: RandomNumberGenerator, events: Array, previous: int = -1) -> void:
    if source.count == 0 or source.hp <= 0 or target.hp <= 0:
        return
    var intended: int = target.unit.id
    var plan: Dictionary = ledger.plans.get(intended,{})
    var original := target
    if plan.has("body") and not ledger.has("covered") and target.hp*10 < target.unit.max_hp*3:
        ledger.covered = true
        target = plan.body
        # 保留原攻击的距离、出手资格与段数，重新按代承者算命中、暴击和防御。
        var redirected := Combatant.new(source.unit,ledger.rows,source.mods)
        redirected.prepare(target,source.distance_used,source.initiator)
        source = redirected
        plan = ledger.plans.get(target.unit.id,{})
    var hit := true
    var critical := false
    if rng != null:
        hit = _hits(rng.randi_range(0, 99), rng.randi_range(0, 99), source.hit_rate(follow))
        critical = hit and not source.mods.has("assist") and rng.randi_range(0, 99) < source.crit
    var event := {"source":source.unit.id,"target":target.unit.id,"damage":0,"hit":hit,"crit":critical}
    if target.unit.id != intended:
        event.covered = intended
        event.hit_rate = source.hit_rate(follow)
        event.crit_rate = source.crit
    if source.mods.has("assist"):
        event.assist = true
        event.partner = source.mods.partner
        ledger.spent[source.unit.id] = true
    if hit:
        var choice := _guard(ledger,target,source,follow,critical,previous)
        if rng == null:
            var crit_choice := _guard(ledger,target,source,follow,true,previous) if source.crit > 0 else {}
            ledger.branches.append({"target":target.unit.id,"normal":choice,"critical":crit_choice})
        if choice.has("guard_id"):
            event.guard_id = choice.guard_id
            event.prevented = choice.prevented
            ledger.guarded = true
            ledger.spent[choice.guard_id] = true
        event.damage = mini(target.hp,choice.damage)
        if event.damage == target.hp and plan.has("save") and not ledger.saves.has(plan.save) and not ledger.lost.has(plan.save):
            event.damage -= 1
            event.save_id = plan.save
            ledger.saves[plan.save] = true
        target.hp -= event.damage
        if target.hp == 0:
            ledger.lost[target.unit.id] = true
            if event.has("covered"):
                # 此次交战的后续攻击不再享受罗兰的相邻减伤。
                original.mods.erase("guard")
    if source.mods.has("status") and hit and not target.mods.has("immune"):
        event.status = source.mods.status
    if source.mods.has("cost"):
        event.cost = source.mods.cost
    events.append(event)
