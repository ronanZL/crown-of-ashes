extends "res://personal/state.gd"

const Gear = preload("res://personal/relics.gd")


static func _aura(u: Dictionary, army: Array, out: Dictionary) -> void:
    var hit := 0
    var attack := 0
    var defense := 0
    for a: Dictionary in army:
        var s := stage(a)
        if a.hp <= 0 or a.id == u.id or s == 0 or read(a).get("suppressed", false):
            continue
        var d := distance(a, u)
        if a.team != u.team:
            if a.id == 25 and d <= (2 if s >= 2 else 1):
                out.attack -= 2
                out.hit -= 5 if s >= 3 else 0
            continue
        match a.id:
            1:
                if d <= (3 if s == 4 else (2 if s >= 2 else 1)):
                    hit = maxi(hit, 10 if s >= 2 else 5)
                    out.avoid += 10 if s >= 2 else 5
                    if s >= 3:
                        attack = 2
                        defense = 2
            2:
                if d == 1:
                    out.flat += 3 if s >= 2 else 2
            20:
                if d <= 2 and s == 4 and (u.get("escort", false) or u.get("civilian", false)):
                    out.reduction = 30
            30:
                var desperate: bool = s == 4 and a.hp * 2 < a.max_hp
                if d <= (2 if s >= 2 else 1) and (desperate or u.get("level", 1) < a.level):
                    hit = maxi(hit, 5)
                    if s >= 3:
                        defense = 2
                    if desperate:
                        attack = 2
    out.hit += hit
    out.attack += attack
    out.def += defense


static func _near(u: Dictionary, army: Array, radius: int, check: String = "") -> bool:
    for friend: Dictionary in army:
        if friend.hp <= 0 or friend.id == u.id or distance(u, friend) > radius:
            continue
        if check == "civilian":
            if friend.get("escort", false) or friend.get("civilian", false) or friend.get("green", false):
                return true
        elif friend.team == u.team and (check != "wounded" or friend.hp * 2 < friend.max_hp):
            return true
    return false


# 全部为增量，条件键缺失时不假定主动、已移动、追击或法术类型。
static func modifiers(u: Dictionary, foe: Dictionary, army: Array, ctx: Dictionary = {}) -> Dictionary:
    var p := read(u)
    var s := stage(u)
    var out := {"attack": 0, "hit": 0, "avoid": 0, "crit": 0, "def": 0, "res": 0, "damage": 0,
        "flat": 0, "reduction": 0, "mov": 0, "wt": 0, "mag": 0, "vision": 0, "heal": 0,
        "ignore_def": 0, "no_counter": p.get("silenced", false), "free_path": p.get("command_c", false)}
    var active: bool = ctx.get("active", false)
    var moved: int = ctx.get("moved", 0)
    var melee: bool = ctx.get("distance", distance(u, foe) if foe.has("pos") else 0) == 1
    var forest: bool = ctx.get("forest", false)
    var magic: bool = ctx.get("magic", u.get("magic", false))
    var physical: bool = not ctx.get("incoming_magic", foe.get("magic", false))
    var weight: int = ctx.get("original_weight", u.get("wt", 0))
    var first: bool = ctx.get("first", false)
    var counter: bool = ctx.get("counter", false)
    var dual := 0
    if p.get("command_a", false):
        dual += 3
    if p.get("command_b", false):
        out.attack += 5
        out.hit += 10
        dual -= 3
    if p.get("blessing", false):
        dual += 2
    if p.get("stance", false):
        dual += 4
    if p.get("dragon_form", false):
        out.merge({"str": 6, "skl": 2, "spd": -2, "con": 8, "breath": true})
        out.mag += 6
        dual += 9 if s >= 3 else 6
    out.def += dual
    out.res += dual
    out.hit += 5 if p.has("inspired") else 0
    out.avoid += 5 if p.get("inspired", 0) >= 2 else 0
    out.avoid -= 10 if p.get("exposed", false) else 0
    out.mov += int(p.get("dance_move", false)) - int(p.get("slow", false))
    if Gear.equipped(u):
        var tier: int = u.get("personal", {}).get("tier", 0)
        if u.id == 14 and counter:
            out.attack += mini(2, tier)
        if u.id == 16 and active and moved > 0:
            out.hit += 5
        if u.id == 20:
            out.def += 2 if tier >= 2 else 0
            if foe.get("armored", false):
                out.might_factor = 3 if tier >= 2 else 2
        if tier == 3 and u.id in [14, 16, 20]:
            out.weapon_art = Gear.art(u).name
    if p.get("suppressed", false):
        return out
    _aura(u, army, out)
    if u.id == 12 and u.get("personal", {}).get("done", false) and ctx.get("art") == "奋勇一击" and ctx.get("avenging", false):
        out.hit += 15
        out.attack += 3
    if s == 0:
        return out
    match u.id:
        2:
            if s == 4 and ctx.get("guarded", false):
                out.reduction = 30
        3:
            if _near(u, army, 2 if s >= 3 else 1):
                out.def += 2
                out.res += 2 if s >= 2 else 0
                if s == 4:
                    out.hit += 5
                    out.avoid += 5
        4:
            out.wt = -mini(weight, 3 if s >= 2 else 2)
            out.hit += 5 if s >= 3 and weight >= 10 else 0
            out.attack += 2 if s == 4 and weight >= 12 else 0
        5:
            out.vision = 2 if ctx.get("fog", false) else 0
            if forest and s >= 2:
                out.hit += 10
                out.forest_discount = int(s >= 3)
            if s == 4 and active and ctx.get("cover", forest):
                out.crit += 10
        6:
            if moved == 0:
                out.def += 2
                out.res += 2 if s >= 2 else 0
            out.push_resist = int(s >= 3)
            out.zoc = p.get("zoc", false)
        7:
            out.magic_training_pct = 125
            out.spell_fee_pct = 75 if s >= 2 and ctx.get("eligible_common", false) else 100
            out.basic_casts = 2 if s >= 3 else 0
            var free: Array = p.get("free_spells", [])
            out.free_cast = s == 4 and ctx.get("advanced", false) and free.size() < 2 and (
                not str(ctx.get("spell", "")).is_empty() and ctx.spell not in free)
        8:
            if ctx.get("element") == "fire":
                out.hit += 10
                out.attack += 2 if s >= 2 else 0
                out.damage += 3 if s >= 3 and ctx.get("burning", false) else 0
        9:
            var count: int = p.get("defended", 0)
            if ctx.get("enemy_phase", false) and count >= 2:
                if physical:
                    out.flat += 3 if s >= 2 else 2
                if s >= 3 and count >= 3:
                    out.res += 3
                if s == 4:
                    out.crit_factor = 2
        10: out.heal = 5
        11:
            out.hit += floori(u.luck * 0.25)
            out.crit += floori(u.luck * 0.20) if s >= 2 else 0
            out.luck_assist = s >= 3
        13:
            if _near(u, army, 2 if s >= 3 else 1, "wounded"):
                out.def += 2
                out.attack += 2 if s >= 2 else 0
        14:
            if counter and ctx.get("dodged", false):
                out.damage += 3 if s >= 2 else 2
                out.hit += 15 if s >= 3 else 0
                out.crit += 10 if s == 4 else 0
        15:
            out.vision = 2
            if foe.get("flying", false):
                out.hit += 10 if s >= 2 else 0
                out.attack += 3 if s >= 3 and active else 0
            if s == 4 and u.get("flying", false) and foe.has("pos") and not _near(foe, army, 1):
                out.crit += 10
        16:
            out.gold_pct = 105 if ctx.get("eligible_gold", false) else 100
            out.shop_pct = 95 if s >= 2 and ctx.get("ordinary", false) else 100
            out.repair_pct = 90 if s >= 3 else 100
        18:
            out.heal = 5
            if s >= 2 and foe.has("hp") and foe.hp * 2 < foe.max_hp:
                out.heal += 5
        19:
            out.mag += 2 if forest else 0
            out.hit += 10 if s >= 2 and magic and ctx.get("natural", forest) else 0
        20:
            out.flat += 2 if physical else 0
            out.def += 3 if s >= 2 and _near(u, army, 2, "civilian") else 0
            out.res += 5 if s >= 3 and u.hp * 2 < u.max_hp else 0
        21:
            if active:
                out.hit += 10
                out.attack += 3 if moved >= 3 and s >= 2 else 0
                out.crit += 10 if moved >= 5 and s >= 3 else 0
        22:
            if ctx.get("building", false):
                out.damage += 10 if s >= 3 else 5
            out.attack += 3 if active and s >= 2 and ctx.get("straight", 0) >= 3 else 0
        23:
            out.vision = 2
            out.hit += 10 if s >= 2 and active and not read(foe).get("hurt", false) else 0
            out.warning = s == 4 and not ctx.get("secret", false)
        24:
            if p.has("last_attacker") and p.last_attacker == foe.get("id"):
                out.attack += 4 if s >= 3 else 2
                out.hit += 10 if s >= 2 else 0
                out.crit += 15 if s == 4 else 0
        27:
            if u.kind == "sword" and melee and physical:
                out.parry_chance = minf(20.0, u.skl * 0.5)
                out.parry_pct = 50 if s >= 2 else 30
            if counter and ctx.get("parried", false):
                out.hit += 20 if s >= 3 else 0
                out.ignore_def = 20 if s == 4 else 0
        28:
            out.soul_cap = 5 if s >= 2 else 3
            out.summon_turns = 3 if s >= 3 else 2
        29: out.advanced_core = s == 4
        31:
            if ctx.get("weather") == "wind":
                out.wind_discount = 1
                out.ignore_wind = s >= 2 and u.get("flying", false)
            if s >= 3 and ctx.get("weather") in ["wind", "rain", "snow"]:
                out.hit += 5
                out.avoid += 5
        32:
            if ctx.get("faster", false):
                out.hit += 5
                out.crit += 5 if s >= 2 else 0
            if not ctx.get("active_art", false):
                out.follow_gap = 3 if s >= 3 else 4
                out.damage += 2 if s == 4 and ctx.get("speed_follow", false) else 0
        33:
            if melee and weight >= 9:
                out.hit += 5
                out.attack += 2 if s >= 2 else 0
                if active and first:
                    out.damage += 2 if s >= 3 and not ctx.get("can_follow", false) else 0
                    out.ignore_def = 10 if s == 4 else 0
        34:
            if ctx.get("element") == "dark":
                out.hit += 10
                out.drain_pct = 15 if s >= 3 and active else 0
            out.attack += 2 if s >= 2 and ctx.get("debuffed", false) else 0
    return out


# 仅在事件实际发生后调用。由主控提交返回的资源、位移和召唤，不重复进行伤害结算。
static func event(kind: String, u: Dictionary, target: Dictionary, army: Array, ctx: Dictionary = {}) -> Dictionary:
    var s := stage(u)
    var p := edit(u)
    var turn: Dictionary = p.get_or_add("round", {})
    var out := {}
    if kind == "hurt":
        p.hurt = true
        if u.id == 24 and s >= 1:
            p.last_attacker = target.id
    if kind == "defend":
        p.defended = p.get("defended", 0) + 1
    if kind == "attack":
        p.attacked = true
    if u.hp <= 0 or s == 0 or p.get("suppressed", false):
        return out
    match kind:
        "cast":
            if u.id == 7 and modifiers(u, target, army, ctx).free_cast:
                p.get_or_add("free_spells", []).append(ctx.spell)
                out.free_cast = true
        "kill":
            if s == 4 and u.id == 8 and ctx.get("element") == "fire" and not turn.has("fire") and (
                    ctx.get("ordinary", false) and not ctx.get("strategic", false) and ctx.has("spell")):
                turn.fire = true
                out.refund_spell = ctx.spell
            if u.id == 13 and s == 4 and ctx.get("avenging", false) and not turn.has("avenged"):
                turn.avenged = true
                heal(u, floori(u.max_hp * 0.10))
            if s == 4 and ctx.get("active", false) and not turn.has("kill"):
                if u.id == 21 and ctx.get("canto", false) and not p.has("post_move"):
                    out.return_mov = 3
                    turn.kill = true
                if u.id == 25:
                    turn.kill = true
                    for foe: Dictionary in army:
                        if foe.team != u.team and foe.hp > 0 and distance(u, foe) <= 2:
                            edit(foe).slow = true
        "hit":
            if u.id == 23 and s >= 3 and not turn.has("expose"):
                turn.expose = true
                edit(target).exposed = true
            if u.id == 22 and s == 4 and not turn.has("push") and ctx.get("straight", 0) >= 3 and (
                    ctx.get("active", false) and target.get("rank", "normal") == "normal" and
                    not target.get("flying", false) and not target.get("large", false) and
                    not target.get("fixed", false) and not target.get("protected", false) and
                    ctx.get("push_legal", false)):
                turn.push = true
                out.push = 1
            if u.id == 34 and s >= 3 and ctx.get("element") == "dark" and ctx.get("active", false):
                out.drained = heal(u, floori(ctx.get("damage", 0) * 0.15))
        "status":
            if u.id == 34 and s == 4 and ctx.get("extendable", false) and not turn.has("status"):
                turn.status = true
                out.extra_turn = 1
        "heal":
            if u.id == 10:
                if s >= 2 and ctx.get("single", true):
                    target.get("battle", {}).get("cleansable", {}).erase("poison")
                    if s >= 3:
                        cleanse(target, 1)
                if s == 4 and not turn.has("heal"):
                    turn.heal = true
                    for friend: Dictionary in army:
                        if friend.team == u.team and (friend.id == u.id or distance(friend, target) == 1):
                            heal(friend, 5)
            if u.id == 18:
                if s >= 3:
                    edit(target).blessing = true
                if s == 4 and ctx.get("before_hp", target.hp) * 10 < target.max_hp * 3 and not p.has("purged"):
                    p.purged = true
                    cleanse(target)
        "inspire":
            if u.id == 17:
                edit(target).inspired = s
                if s >= 3:
                    heal(target, 5)
                if s == 4 and not turn.has("dance"):
                    turn.dance = true
                    edit(target).dance_move = true
        "rescue", "drop":
            if u.id == 31 and s == 4 and not turn.has("rescue") and ctx.get("canto", false):
                turn.rescue = true
                out.return_mov = 2
        "chest":
            if u.id == 16 and s == 4 and ctx.get("ordinary", false) and not p.has("chest"):
                p.chest = true
                out.material = 1
        "transform":
            if u.id == 26 and p.get("energy", 0) > 0 and not p.get("dragon_sealed", false):
                p.dragon_form = true
                out.transformed = true
        "death":
            if u.id == 28 and target.hp <= 0 and target.team != u.team and distance(u, target) <= 3 and (
                    not target.get("summon", false) and not p.get("fallen", {}).has(target.id)):
                p.get_or_add("fallen", {})[target.id] = true
                p.souls = mini(5 if s >= 2 else 3, p.get("souls", 0) + 1)
        "summon":
            if u.id == 28 and ctx.get("legal", false) and ctx.get("count", 2) < 2:
                var elite: bool = ctx.get("elite", false)
                if elite and (s < 4 or p.has("elite")):
                    return out
                var cost := 5 if elite else 1
                if p.get("souls", 0) >= cost:
                    p.souls -= cost
                    if elite:
                        p.elite = true
                    out.summon = {"elite": elite, "turns": 3 if s >= 3 else 2, "temporary": true, "summon": true}
    return out
