extends RefCounted


static func read(u: Dictionary) -> Dictionary:
    return u.get("battle", {}).get("personal", {})


static func edit(u: Dictionary) -> Dictionary:
    return u.get_or_add("battle", {}).get_or_add("personal", {})


static func stage(u: Dictionary) -> int:
    if u.get("team", 0) != 0 or u.get("temporary", false) or u.get("id", 0) < 1 or u.id > 34:
        return 0
    var level: int = u.get("level", 1)
    return int(level >= 5) + int(level >= 15) + int(level >= 25) + int(level >= 35)


static func distance(a: Dictionary, b: Dictionary) -> int:
    var d: Vector2i = (a.pos - b.pos).abs()
    return d.x + d.y


static func find(army: Array, id: int) -> Dictionary:
    for u: Dictionary in army:
        if u.id == id and u.hp > 0:
            return u
    return {}


static func heal(u: Dictionary, value: int) -> int:
    var amount := mini(maxi(0, u.max_hp - u.hp), value) if u.hp > 0 else 0
    u.hp += amount
    return amount


# 可解除异常映射为 {状态名: 剩余回合}。不可净化状态另存。
static func cleanse(u: Dictionary, count: int = 999) -> void:
    var battle: Dictionary = u.get("battle", {})
    var ailments: Dictionary = battle.get("cleansable", {})
    var keys := ailments.keys().slice(0, count)
    for key: Variant in keys:
        ailments.erase(key)
    # 战技异常另存为有序数组，同一状态的延长标记随净化移除。
    var statuses: Array = battle.get("ailments", [])
    for key: Variant in statuses.slice(0, maxi(0,count-keys.size())):
        statuses.erase(key)
        battle.get("extended", []).erase(key)
    if statuses.is_empty() and count > keys.size():
        battle.erase("move_limit")


static func begin(army: Array, battle_id: String) -> void:
    for u: Dictionary in army:
        if read(u).get("battle_id") == battle_id:
            continue
        var state := {"battle_id": battle_id}
        if u.id == 7 and stage(u) >= 3 and u.get("basic", false) and u.get("battle", {}).has("spell_uses"):
            u.battle.spell_uses += 2
        if u.id == 26:
            state.energy = 3 if stage(u) >= 1 else 0
        u.get_or_add("battle", {}).personal = state


# phase_id 为本场单调递增的阵营阶段序号，重复载入不刷新。
static func phase(army: Array, team: int, phase_id: int, natural_ids: Array = []) -> void:
    for u: Dictionary in army:
        var p := edit(u)
        if p.get("phase_id", -1) >= phase_id:
            continue
        p.phase_id = phase_id
        p.phase_team = team
        if team == 0:
            p.erase("hurt")
            p.previous_attackers = p.get("attackers", [])
            p.erase("attackers")
            p.previous_damage = p.get("damage_sources", [])
            p.erase("damage_sources")
        for key: String in ["command_b", "command_c", "inspired", "dance_move", "exposed", "silenced", "defended"]:
            p.erase(key)
        if u.team != team:
            continue
        for key: String in ["command_a", "links", "blessing", "stance", "round", "zoc"]:
            p.erase(key)
        if p.has("terrain_turns"):
            p.terrain_turns -= 1
            if p.terrain_turns <= 0:
                p.erase("terrain")
                p.erase("terrain_turns")
        if p.get("dragon_form", false):
            p.energy = maxi(0, p.energy - 1)
            p.dragon_form = p.energy > 0
        if u.hp <= 0:
            continue
        var regen := 0
        for source: Dictionary in army:
            if source.id != 19 or source.hp <= 0 or source.team != team or source.id == u.id:
                continue
            if stage(source) < 3 or read(source).get("suppressed", false):
                continue
            var strong: bool = stage(source) == 4 and source.id in natural_ids
            if distance(source, u) <= (2 if strong else 1):
                regen = maxi(regen, 5 if strong else 3)
        heal(u, regen)


static func end_action(u: Dictionary, waited: bool = false, moved: int = 0) -> void:
    var p := edit(u)
    for key: String in ["command_c", "inspired", "dance_move", "slow", "last_attacker",
            "post_move", "attacked", "remote", "zoc"]:
        p.erase(key)
    if u.id == 6 and stage(u) == 4 and waited and moved == 0:
        p.zoc = true
    if u.id == 26 and stage(u) == 4 and waited and not p.get("dragon_form", false):
        if p.get("recharged", 0) < 2 and p.get("energy", 0) < 4 and not p.get("round", {}).has("rest"):
            p.energy = p.get("energy", 0) + 1
            p.recharged = p.get("recharged", 0) + 1
            p.get_or_add("round", {}).rest = true
