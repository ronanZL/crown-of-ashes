extends RefCounted

const MAX_LEVEL := 40
const STATS := ["max_hp", "str", "mag", "skl", "spd", "luck", "def", "res"]
const PERSONAL := ["level", "xp", "con", "mov"] + STATS

# docs/stats.md：等级、八项属性、体格、移动。仅给缺字段的角色使用。
const BASE := {
    1: [1, 20, 6, 2, 7, 8, 6, 5, 3, 7, 5],
    2: [18, 35, 15, 2, 14, 12, 10, 14, 8, 13, 8],
    3: [1, 18, 5, 1, 7, 9, 8, 5, 4, 6, 7],
    4: [3, 25, 10, 0, 6, 7, 5, 6, 1, 12, 5],
    5: [2, 18, 6, 0, 10, 9, 5, 3, 3, 6, 6],
}
# 个人 + 初职，顺序同 STATS。M2 未开放转职。
const RATES := {
    1: [75, 45, 20, 55, 55, 50, 35, 25],
    2: [55, 35, 0, 40, 25, 25, 40, 20],
    3: [70, 45, 10, 55, 60, 55, 30, 35],
    4: [95, 65, 0, 45, 40, 35, 45, 10],
    5: [65, 45, 0, 70, 65, 45, 25, 25],
}
# 暂用通用职业参考上限 HP 80、其余 40，加个人上限修正。
const CAPS := {
    1: [80, 41, 40, 41, 40, 42, 40, 40],
    2: [83, 40, 40, 40, 38, 40, 42, 40],
    3: [80, 39, 40, 40, 42, 42, 39, 40],
    4: [85, 43, 40, 40, 38, 40, 40, 38],
    5: [80, 40, 40, 43, 41, 40, 38, 40],
}


static func _player(u: Dictionary) -> bool:
    return u.team == 0 and BASE.has(u.id)


static func _defaults(u: Dictionary) -> void:
    if _player(u):
        var row: Array = BASE[u.id]
        u.get_or_add("level", row[0])
        for i in STATS.size():
            u.get_or_add(STATS[i], row[i + 1])
        u.get_or_add("con", row[9])
        u.get_or_add("mov", row[10])
        u.get_or_add("hp", u.max_hp)
    u.merge({"level": 1, "xp": 0, "mag": 0, "res": 0, "rank": "normal"})


static func prepare(army: Array) -> int:
    var levels: Array[int] = []
    for u: Dictionary in army:
        _defaults(u)
        if _player(u) and u.hp > 0:
            levels.append(u.level)
    levels.sort()
    var count: int = mini(8, levels.size())
    var total: int = 0
    for i in count:
        total += levels[-1 - i]
    return floori(float(total) / maxi(1, count))


static func _percent(diff: int, lag: int) -> int:
    var base: int = 100
    if diff >= 8:
        base = 200
    elif diff >= 5:
        base = 175
    elif diff >= 3:
        base = 150
    elif diff >= 1:
        base = 120
    elif diff <= -8:
        base = 10
    elif diff <= -5:
        base = 30
    elif diff <= -3:
        base = 60
    elif diff <= -1:
        base = 80
    var bonus: int = 25 * clampi(floori(lag / 5.0), 0, 3)
    return mini(250, base + bonus)


static func award(u: Dictionary, foe: Dictionary, damage: int, killed: bool,
        average: int, seed_value: int) -> Dictionary:
    var result: Dictionary = {"gain": 0, "levels": 0, "changes": {}}
    if not _player(u) or foe.team != 1 or damage <= 0 or u.hp <= 0:
        return result
    _defaults(u)
    if u.level >= MAX_LEVEL:
        return result
    var points: int = 10
    if killed:
        match foe.get("rank", "normal"):
            "boss": points += 60
            "elite": points += 30
            _: points += 20
    var percent: int = _percent(foe.get("level", 1) - u.level, average - u.level)
    var remaining: int = (MAX_LEVEL - u.level) * 100 - u.xp
    result.gain = mini(remaining, floori(points * percent / 100.0))
    u.xp += result.gain
    while u.xp >= 100:
        u.xp -= 100
        u.level += 1
        result.levels += 1
        _grow(u, seed_value, result.changes)
    return result


static func _grow(u: Dictionary, seed_value: int, changes: Dictionary) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value ^ (int(u.id) * 73856093) ^ (int(u.level) * 19349663)
    var rates: Array = RATES[u.id]
    var caps: Array = CAPS[u.id]
    var weights := PackedFloat32Array()
    var eligible: bool = false
    var gained: bool = false
    for i in STATS.size():
        var key: String = STATS[i]
        var room: int = maxi(0, caps[i] - u[key])
        var rate: int = clampi(rates[i], 0, 200)
        weights.append(rate if room > 0 else 0)
        eligible = eligible or (room > 0 and rate > 0)
        # 封顶项也占用一次判定，保持其他项的随机序列。
        var roll: int = rng.randi_range(0, 99)
        var amount: int = floori(rate / 100.0) + int(roll < rate % 100)
        if room > 0 and amount > 0:
            _increase(u, key, mini(room, amount), changes)
            gained = true
    if not gained and eligible:
        _increase(u, STATS[rng.rand_weighted(weights)], 1, changes)


static func _increase(u: Dictionary, key: String, amount: int, changes: Dictionary) -> void:
    u[key] += amount
    if key == "max_hp":
        u.hp += amount
    changes[key] = changes.get(key, 0) + amount


static func carry(previous: Array, fresh: Array) -> Array:
    var prior: Dictionary = {}
    for u: Dictionary in previous:
        if _player(u):
            prior[u.id] = u
    var army: Array = fresh.duplicate(true)
    for u: Dictionary in army:
        if not _player(u):
            continue
        var old: Dictionary = prior.get(u.id, {})
        for key: String in PERSONAL:
            if old.has(key):
                u[key] = old[key]
        _defaults(u)
        # 由新章预置阵容决定复出资格，不把上章撤退状态带入新章。
        if u.hp > 0:
            u.hp = u.max_hp
    return army
