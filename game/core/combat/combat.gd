extends RefCounted


class Combatant:
    var unit: Dictionary
    var hp: int
    var speed: int
    var defense: int
    var avoid: int
    var count: int = 0
    var base: int = 0
    var accuracy: int = 0
    var opening_bonus: int = 0
    var crit: int = 0

    func _init(actor: Dictionary, rows: Array) -> void:
        unit = actor
        hp = unit.hp
        speed = maxi(0, unit.spd - maxi(0, unit.wt - unit.con))
        var pos: Vector2i = unit.pos
        var forest: bool = rows[pos.y][pos.x] == "f" and not unit.get("flying", false)
        defense = unit.def + int(forest)
        avoid = speed * 2 + unit.luck + (20 if forest else 0)

    func prepare(target: Combatant, distance: int, initiating: bool) -> void:
        if distance < unit.min_range or distance > unit.max_range:
            return
        count = 2 if speed - target.speed >= 4 else 1
        var flying: bool = target.unit.get("flying", false)
        var might: int = unit.mt
        if unit.kind == "lance" and target.unit.mounted and not flying:
            might *= 2
        elif unit.kind == "bow" and flying:
            might *= 3
        base = maxi(0, unit.str + might - target.defense)
        accuracy = unit.hit + unit.skl * 2 + floori(unit.luck / 2.0) - target.avoid
        if initiating and unit.kind == "axe" and distance == 1 and unit.max_range == 1:
            opening_bonus = 5
        crit = clampi(unit.crit + floori(unit.skl / 2.0) - target.unit.luck, 0, 100)

    func hit_rate(follow: bool) -> int:
        return clampi(accuracy + (0 if follow else opening_bonus), 0, 100)

    func damage(follow: bool, critical: bool) -> int:
        var amount := base
        if follow and unit.kind == "sword":
            amount = floori(amount * 1.2)
        if critical:
            amount *= 3
        return maxi(5, amount) if unit.kind == "axe" else amount

    func forecast() -> Dictionary:
        return {
            "damage": damage(false, false) if count > 0 else 0,
            "hit": hit_rate(false), "crit": crit, "count": count,
            "follow_damage": damage(true, false) if count == 2 else 0,
            "remaining_hp": hp,
        }


static func preview(a: Dictionary, d: Dictionary, rows: Array) -> Dictionary:
    return _exchange(a, d, rows, null, [])


static func resolve(a: Dictionary, d: Dictionary, rows: Array, rng: RandomNumberGenerator) -> Array:
    var events: Array = []
    _exchange(a, d, rows, rng, events)
    return events


static func _on_board(pos: Vector2i, rows: Array) -> bool:
    return pos.y >= 0 and pos.y < rows.size() and pos.x >= 0 and pos.x < rows[pos.y].length()


static func _exchange(a: Dictionary, d: Dictionary, rows: Array, rng: RandomNumberGenerator,
        events: Array) -> Dictionary:
    if a.is_empty() or d.is_empty() or a.hp <= 0 or d.hp <= 0 or a.team == d.team:
        return {}
    if not _on_board(a.pos, rows) or not _on_board(d.pos, rows):
        return {}
    var delta: Vector2i = (a.pos - d.pos).abs()
    var distance := delta.x + delta.y
    var attacker := Combatant.new(a, rows)
    var defender := Combatant.new(d, rows)
    attacker.prepare(defender, distance, true)
    if attacker.count == 0:
        return {}
    defender.prepare(attacker, distance, false)

    _strike(attacker, defender, false, rng, events)
    if defender.count > 0:
        _strike(defender, attacker, false, rng, events)
    if attacker.count == 2:
        _strike(attacker, defender, true, rng, events)
    elif defender.count == 2:
        _strike(defender, attacker, true, rng, events)

    if rng != null:
        return {}
    return {"attacker": attacker.forecast(), "defender": defender.forecast()}


static func _hits(first: int, second: int, rate: int) -> bool:
    # 等价于向下取整后的均值严格小于面板命中。
    return first + second < rate * 2


static func _strike(source: Combatant, target: Combatant, follow: bool, rng: RandomNumberGenerator,
        events: Array) -> void:
    if source.hp <= 0 or target.hp <= 0:
        return
    var hit := true
    var critical := false
    # 预测按全中且无暴击推演，仅结算时消耗随机数。
    if rng != null:
        hit = _hits(rng.randi_range(0, 99), rng.randi_range(0, 99), source.hit_rate(follow))
        critical = hit and rng.randi_range(0, 99) < source.crit
    var amount := mini(target.hp, source.damage(follow, critical)) if hit else 0
    target.hp -= amount
    if rng != null:
        events.append({
            "source": source.unit.id, "target": target.unit.id,
            "damage": amount, "hit": hit, "crit": critical,
        })
