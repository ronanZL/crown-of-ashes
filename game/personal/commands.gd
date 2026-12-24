extends "res://personal/state.gd"

const ROUTES := {
    "A": ["王国军令", "三格内我军回复最大生命的 15%，双防 +3 至下次我方阶段。", "守住战线，带大家回家！", "盾"],
    "B": ["绝对命令", "三格内我军本阶段攻击 +5、命中 +10、双防 -3。", "听我号令，全军压上！", "锋"],
    "C": ["自由意志", "净化三格内我军。未完成的本次行动无视控制区与普通地形额外消耗。", "去你们想守护的地方！", "翼"],
    "S": ["群星共鸣", "连接三格内二至四人，分担 30% 伤害至下次我方阶段。", "把你们的力量借给彼此！", "星"],
}
const NAMES := {10: "无垢净化", 13: "保护换位", 16: "远程仓库", 18: "银铃守护",
    19: "万物萌生", 20: "赎罪守势", 21: "苍穹折返", 25: "黑翼震慑", 26: "古龙余焰"}


static func command(u: Dictionary, actor: int) -> Dictionary:
    var data: Dictionary = u.get("personal", {})
    var route: String = data.get("route", "")
    if not data.get("awakened", false):
        return {}
    if (u.id == 1 and not ROUTES.has(route)) or (u.id != 1 and not NAMES.has(u.id)):
        return {}
    var result := {"reason": "", "free": u.id != 13}
    if u.id == 1:
        var info: Array = ROUTES[route]
        result.merge({"id": route, "name": info[0], "description": info[1], "line": info[2], "icon": info[3]})
    else:
        result.merge({"id": "star", "name": NAMES[u.id]})
    var p := read(u)
    if actor != u.id or u.hp <= 0 or u.get("acted",false) or u.team != 0 or p.get("phase_team", 0) != u.team or (
            u.get("temporary",false) or u.get("rescued",false) or u.get("disabled",false)
            or u.get("battle",{}).get("absent",false) or p.get("suppressed",false)):
        result.reason = "仅限本人行动结束前"
    elif p.get("star_used", false):
        result.reason = "本场已用"
    elif u.id == 21 and (not p.get("attacked", false) or p.get("post_move", false)):
        result.reason = "仅限主动攻击后，不能连续再移动"
    elif u.id == 26 and (p.get("energy", 0) != 0 or p.get("dragon_form", false)
            or p.get("dragon_sealed", false)):
        result.reason = "龙化能量尚未耗尽或剧情封印中"
    return result


# actor、落脚合法性由控制器给出，不从预览写入。targets 按选择顺序，S 不自动加入本人。
static func use(army: Array, actor: int, targets: Array = [], context: Dictionary = {}) -> Dictionary:
    var u := find(army, actor)
    if u.is_empty():
        return {"ok": false, "message": "无可行动单位"}
    var info := command(u, actor)
    if info.is_empty() or not info.reason.is_empty():
        return {"ok": false, "message": info.get("reason", "没有可用的觉醒指令")}
    var friends := []
    for ally: Dictionary in army:
        if ally.team == u.team and ally.hp > 0 and distance(u, ally) <= 3 and (
                not ally.get("rescued",false) and not ally.get("battle",{}).get("absent",false)):
            friends.append(ally)
    var selected := []
    if info.id == "S" or actor in [13, 18]:
        for id: int in targets:
            var ally := find(army, id)
            if ally not in friends or ally in selected:
                return {"ok": false, "message": "须选择三格内不同的存活友军"}
            selected.append(ally)
        if info.id == "S":
            if selected.size() < 2 or selected.size() > 4:
                return {"ok": false, "message": "请选择二至四人"}
        elif selected.size() != 1 or selected[0].id == actor:
            return {"ok": false, "message": "请选择一名同伴"}
    if actor == 13 and (distance(u, selected[0]) != 1 or not context.get("swap_legal", false)):
        return {"ok": false, "message": "保护换位须相邻且双方可落脚"}
    if actor == 19 and (not context.get("terrain_legal", false) or not context.get("cell") is Vector2i):
        return {"ok": false, "message": "请选择可生成自然地形的格子"}
    var p := edit(u)
    if actor != 13:
        p.star_used = true
    else:
        u.acted = true
    match actor:
        1:
            match info.id:
                "A":
                    for ally: Dictionary in friends:
                        heal(ally, floori(ally.max_hp * 0.15))
                        edit(ally).command_a = true
                "B":
                    for ally: Dictionary in friends:
                        edit(ally).command_b = true
                "C":
                    for ally: Dictionary in friends:
                        cleanse(ally)
                        if not ally.get("acted",false):
                            edit(ally).command_c = true
                "S":
                    for ally: Dictionary in selected:
                        edit(ally).links = targets.duplicate()
        10:
            for ally: Dictionary in friends:
                if distance(u, ally) <= 2:
                    cleanse(ally)
        13:
            var old: Vector2i = u.pos
            u.pos = selected[0].pos
            selected[0].pos = old
        16: p.remote = true
        18: edit(selected[0]).immunity = true
        19:
            p.terrain = context.cell
            p.terrain_turns = 3
        20: p.stance = true
        21: p.post_move = 2
        25:
            for foe: Dictionary in army:
                if foe.team != u.team and foe.hp > 0 and distance(u, foe) <= 2 and foe.get("rank", "normal") == "normal":
                    edit(foe).silenced = true
        26:
            p.energy = 1
            p.dragon_form = true
    return {"ok": true, "message": info.get("line", info.name), "id": info.id}


static func prevent_status(u: Dictionary, resistible: bool, commit: bool = false) -> bool:
    if not resistible or not read(u).get("immunity", false):
        return false
    if commit:
        edit(u).erase("immunity")
    return true


# 在暴击、减伤、协防后传入尚未被当前 HP 截断的伤害。分担项直接扣血。
static func split(target: Dictionary, army: Array, damage: int) -> Dictionary:
    var result := {"damage": maxi(0, damage), "shares": {}}
    var peers := []
    var links: Array = read(target).get("links", [])
    for id: int in links:
        var ally := find(army, id)
        if not ally.is_empty() and id != target.id and ally.team == target.team:
            peers.append(ally)
    if peers.is_empty() or damage <= 0:
        return result
    var total := floori(damage * 0.30)
    for i in peers.size():
        var ally: Dictionary = peers[i]
        var share := floori(float(total) / peers.size()) + int(i < total % peers.size())
        var taken := mini(share, ally.hp - 1)
        result.shares[ally.id] = taken
        result.damage -= taken
    return result


# 只在实际命中的单击上提交代承，不能递归调用。原目标已被其他规则代承时跳过。
static func guard(target: Dictionary, army: Array, commit: bool = false) -> int:
    var roland := find(army, 2)
    if roland.is_empty() or target.id == 2 or target.team != roland.team or stage(roland) < 3:
        return target.id
    var p := read(roland)
    if distance(roland, target) != 1 or target.hp * 10 >= target.max_hp * 3 or p.get("suppressed", false):
        return target.id
    if p.get("round", {}).has("guard"):
        return target.id
    if commit:
        edit(roland).get_or_add("round", {}).guard = true
    return 2


# 返回最终主伤害及保命来源。高支援由关系模块按实际目标提供，凯尔使用外部独立 1RN。
static func lethal(target: Dictionary, army: Array, damage: int, ctx: Dictionary = {}, commit: bool = false) -> Dictionary:
    var result := {"damage": damage, "source": 0}
    if target.hp <= 0 or damage < target.hp:
        return result
    var elena := find(army, 3)
    var protector := {}
    if target.id == 2 and ctx.get("guarded", false) and target.get("personal", {}).get("awakened", false) and not read(target).get("star_used", false):
        protector = target
    elif not elena.is_empty() and elena.team == target.team and distance(elena, target) == 1 and (
            elena.get("personal", {}).get("awakened", false) and not read(elena).get("star_used", false)
            and not read(elena).get("suppressed", false)
            and ctx.get("elena_support", "") in ["A", "A★", "S"]):
        protector = elena
    elif target.id == 11 and stage(target) == 4 and not read(target).get("lucky", false) and not read(target).get("suppressed",false):
        result.chance = mini(40, target.luck)
        if ctx.get("roll", 100) < result.chance:
            protector = target
    if not protector.is_empty():
        result.source = protector.id
        result.damage = target.hp - 1
        if commit:
            edit(protector)["lucky" if protector.id == 11 else "star_used"] = true
    return result
