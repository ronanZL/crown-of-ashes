extends RefCounted

const MAX_LEVEL := 40
const Roster = preload("res://progression/roster.gd")
const Careers = preload("res://progression/careers.gd")
const STATS := Roster.STATS
const PERSONAL := ["level", "xp", "con", "mov"] + STATS
const PROGRESS := [
    "arts", "skills", "presets", "skill_presets", "progress", "personal", "personal_progress",
    "level_history", "growth_points", "core_slots", "modules", "proficiency", "mastery", "support",
    "inventory", "staff", "armor", "accessory", "mount", "equipment", "spells",
]
const WEAPON_PROGRESS := ["durability", "max_durability", "forge", "forge_level", "rune"]

# 保留 M2 表接口。所有初始值来自同一份名册。
static var BASE: Dictionary = {}
static var RATES: Dictionary = {}
static var CAPS: Dictionary = {}


static func _static_init() -> void:
    for id: int in Roster.Data.MEMBERS:
        var p: Dictionary = Roster.profile(id)
        BASE[id] = p.base
        RATES[id] = p.rates
        CAPS[id] = p.caps


static func _player(u: Dictionary) -> bool:
    return u.team == 0 and BASE.has(u.id) and not u.get("temporary", false)


static func _defaults(u: Dictionary) -> void:
    if _player(u):
        Careers.prepare(u)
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
        average: int, seed_value: int, xp_rate: int = 100) -> Dictionary:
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
    return _credit(u,points,percent,seed_value,xp_rate)


static func objective(u: Dictionary, points: int, average: int, seed_value: int, xp_rate: int) -> Dictionary:
    if not _player(u) or u.hp<=0 or points<=0:
        return {"gain":0,"levels":0,"changes":{}}
    _defaults(u)
    return _credit(u,points,_percent(0,average-u.level),seed_value,xp_rate)


static func _credit(u: Dictionary, points: int, percent: int, seed_value: int, xp_rate: int) -> Dictionary:
    var result := {"gain":0,"levels":0,"changes":{}}
    var remaining: int = maxi(0,(MAX_LEVEL - u.level) * 100 - u.xp)
    result.gain = mini(remaining, floori(points * percent * xp_rate / 10000.0))
    u.xp += result.gain
    while u.xp >= 100:
        u.xp -= 100
        u.level += 1
        result.levels += 1
        _grow(u, seed_value, result.changes)
    return result


static func _grow(u: Dictionary, seed_value: int, changes: Dictionary) -> void:
    # 单级结算覆盖连升、固定成长与整备补级。旧档从下一次升级开始记录。
    var step := {}
    var before: Array[int] = []
    for key: String in STATS:
        before.append(u[key])
    _roll(u, seed_value, step)
    for key: String in step:
        changes[key] = changes.get(key, 0) + step[key]
    var history: Array = u.get_or_add("level_history", [])
    history.append({"level": u.level, "role": u.role, "before": before, "changes": step})


static func _roll(u: Dictionary, seed_value: int, changes: Dictionary) -> void:
    if u.id == 29:
        _fixed_growth(u, changes)
        return
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value ^ (int(u.id) * 73856093) ^ (int(u.level) * 19349663)
    var rates: Array = Roster.rates_for(u.id, u.level - 1, u.role)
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


static func _fixed_growth(u: Dictionary, changes: Dictionary) -> void:
    u.core_slots = Roster.core_slots(u.level)
    for i in STATS.size():
        var key: String = STATS[i]
        var points: int = u.growth_points[i] + RATES[29][i]
        u.growth_points[i] = points % 100
        if points >= 100 and u[key] < CAPS[29][i]:
            _increase(u, key, 1, changes)


static func _increase(u: Dictionary, key: String, amount: int, changes: Dictionary) -> void:
    u[key] += amount
    if key == "max_hp":
        u.hp += amount
    changes[key] = changes.get(key, 0) + amount


static func carry(previous: Array, fresh: Array) -> Array:
    var prior: Dictionary = {}
    for u: Dictionary in previous:
        if _player(u):
            prior[u.id] = u.duplicate(true)
    var army: Array = fresh.duplicate(true)
    for u: Dictionary in army:
        if not _player(u):
            continue
        var old: Dictionary = prior.get(u.id, {})
        # 新章可能直接复制军团成员。清掉上场战斗数据，保留本章位置和禁用状态。
        u.erase("battle")
        u.acted = false
        var keys: Array = PERSONAL + PROGRESS
        if not old.is_empty():
            Careers.prepare(old)
            keys += Careers.CARRY
        if old.get("career", {}).get("changed", false):
            for field: String in Careers.Weapons.FIELDS:
                u.erase(field)
            keys += Careers.Weapons.FIELDS
        elif not old.has("weapon") or not u.has("weapon") or old.weapon == u.weapon:
            keys += WEAPON_PROGRESS
            if old.has("forge") or old.has("forge_level"):
                keys += ["mt", "hit", "wt", "crit"]
        for key: String in keys:
            if old.has(key):
                u[key] = old[key]
        _defaults(u)
        # 由新章预置阵容决定复出资格，不把上章撤退状态带入新章。
        if u.hp > 0:
            u.hp = u.max_hp
    return army
