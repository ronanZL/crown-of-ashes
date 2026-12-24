extends RefCounted

const Fields := preload("res://content/finale/fields.gd")
const Scenes := preload("res://content/finale/scenarios.gd")
const OUT := Vector2i(-1,-1)
const MEDICS := [Vector2i(5,2),Vector2i(5,8),Vector2i(5,14)]
const DECISIONS := {
    "command":[["return","交还紧急军权","罗兰可继续参战"],["keep","保留军权","罗兰将叛离，高支援且停清洗则隐退"]],
    "friends":[["spare","打开撤退通道","已补救且未决裂的旧友归队，其余撤离"],["fight","继续迎战","失去放行机会，击倒者无法归队"]],
    "assault":[["storm","下令强攻","守方领袖将死，无法挽回"],["wait","暂缓进攻","仍可疏散两街并关炮"]],
    "surrender":[["prison","拘禁","守方领袖存活，不归队"],["exile","流放","守方领袖存活，不归队"],["wait","暂缓接收","继续行动"]],
    "release":[["renounce","放弃王室特权","永久撤销王室专属权限，开启核心通道"],["wait","稍后决定","保留屏障"]],
    "rebuild":[["share","写入共担命令","各地限制魔力，共担灾害"],["wait","再次核查","暂不改造"]],
}


static func _key(index: int, flags: Dictionary) -> String:
    return str(index)+str(flags.get("route","A"))


static func chapter(index: int, party: Array, flags: Dictionary, make: Callable) -> Dictionary:
    var key := _key(index,flags)
    if not Fields.SITES.has(key):
        return {}
    var data := Scenes.narrative(key)
    data.rows = rows(index,flags)
    data.markers = markers(index,flags)
    data.army = Scenes.deploy(key,party,flags,make)
    if key == "18B":
        var names := []
        for u: Dictionary in data.army:
            if u.get("former_ally",false):
                names.append(u.name)
        var alert := "东关由地方守备队接防。" if names.is_empty() else "守军中有："+"、".join(names)+"。先在河西喊话，避免误伤。"
        data.intro.push_front({"speaker":"斥候","text":alert})
    if key == "19B":
        var leader := "议会代表" if flags.get("dead_18",false) else "莉赛特"
        if _messenger(flags):
            data.intro.push_front({"speaker":"信使","text":"兄妹有约。到西侧信使处传令，可让南炮提前停火。"})
        data.intro.push_front({"speaker":leader,"text":"把白旗交给街上的人。两边都停火，我才会开门。"})
    return data


static func rows(index: int, flags: Dictionary) -> Array:
    var key := _key(index,flags)
    return Fields.terrain(key,flags) if Fields.SITES.has(key) else []


static func markers(index: int, flags: Dictionary) -> Dictionary:
    var key := _key(index,flags)
    var labels := {}
    for site: Array in Fields.SITES.get(key,[]):
        if key == "18S":
            labels[Fields.pos(site)] = site[2]+("亮" if flags.get(site[3],false) else "暗")
        elif not flags.get(site[3],false):
            labels[Fields.pos(site)] = site[2]
    if key == "18S":
        for lane in 3:
            if not flags.get("kit_%d" % lane,false):
                labels[MEDICS[lane]] = "药站"
    if key == "19B" and _messenger(flags) and not flags.get("gun_south",false):
        labels[Vector2i(4,7)] = "信使"
    return labels


static func enemy_goal(index: int, u: Dictionary, flags: Dictionary, _turn: int) -> Vector2i:
    var key := _key(index,flags)
    if u.get("team",1) != 1 or not Fields.SITES.has(key):
        return OUT
    if key == "18S":
        var lane := floori(u.pos.y/6.0)
        var targets: Array = [[0,1],[2,3,4],[5,6]][lane]
        return Fields.pos(Fields.SITES[key][targets[u.id % targets.size()]])
    if u.get("rank","") == "boss" or u.get("former_ally",false):
        return u.pos
    return OUT


static func _reply(message: String = "", result: String = "") -> Dictionary:
    return {"message":message,"result":result,"choices":[]}


static func _alive(army: Array, id: int) -> bool:
    for unit: Dictionary in army:
        if unit.id == id:
            return unit.hp > 0
    return false


static func _messenger(flags: Dictionary) -> bool:
    return flags.get("siblings_a",false) and not flags.get("dead_18",false)


static func _ask(flags: Dictionary, prompt: String) -> Dictionary:
    flags.operation_pending = prompt
    var leader := "议会代表" if flags.get("dead_18",false) else "莉赛特"
    var messages := {
        "command":"联军要求交还紧急军权。保留军权将失去罗兰。" if flags.get("roland_present",false) and not Scenes.absent(2,flags) else "如何答复联军的要求？",
        "friends":"旧友已听见号角。要让他们走吗？",
        "assault":"疏散或停火尚未完成。强攻会杀死%s！" % leader,
        "surrender":"两街已空，炮声已停。%s接受劝降。" % leader,
        "release":"天衡要求王室交出唯一的豁免权。",
        "rebuild":"限流与分摊已生效，是否改写天衡的最高命令？",
    }
    var reply := _reply(messages[prompt])
    for option: Array in DECISIONS[prompt]:
        var impact: String = option[2]
        if prompt == "command" and (not flags.get("roland_present",false) or Scenes.absent(2,flags)):
            impact = "军令归还议会" if option[0] == "return" else "王室继续掌军"
        reply.choices.append({"id":option[0],"text":option[1],"impact":impact})
    return reply


static func _answer(army: Array, flags: Dictionary, answer: String) -> Dictionary:
    var key: String = flags.operation_pending
    var prompt := _ask(flags,key)
    if not prompt.choices.any(func(o: Dictionary) -> bool: return o.id == answer):
        return prompt
    flags.erase("operation_pending")
    if answer == "wait":
        return _reply("命令暂缓。")
    match key:
        "command":
            flags.war_decree = answer
            flags.resistance = true
            flags.resistance_leader = "council" if flags.get("dead_18",false) else "lisette"
            if answer == "keep" and not Scenes.absent(2,flags) and flags.get("roland_present",false):
                for unit: Dictionary in army:
                    if unit.id == 2 and unit.team == 0:
                        army.erase(unit)
                        break
                if flags.get("roland_support_a",false) and flags.get("purge_stopped",false):
                    flags.retired_02 = true
                    return _reply("罗兰卸下佩剑，辞去职务。")
                var old := Scenes.rebels(flags)
                if 2 not in old:
                    old.append(2)
                flags.rebels = old
                return _reply("罗兰拒绝军令，将在东关举旗。")
            return _reply("军令送达。")
        "friends":
            flags.friends_decision = answer
            if answer == "spare":
                var returned := []
                var escaped := []
                for unit: Dictionary in army.duplicate():
                    if not unit.get("former_ally",false) or unit.hp <= 0:
                        continue
                    if unit.id in flags.get("remedied",[]) and unit.id not in flags.get("permanent_break",[]):
                        returned.append(unit.id)
                    else:
                        escaped.append(unit.id)
                    army.erase(unit)
                flags.friends_returned = returned
                flags.friends_escaped = escaped
                return _reply("归队 %d 人，撤离 %d 人。原有装备交由军需官核对。" % [returned.size(),escaped.size()])
            return _reply("撤退线已封锁。")
        "assault","surrender":
            flags.hq_taken = true
            flags.resistance_leader = "council" if flags.get("dead_18",false) else "lisette"
            flags.resistance_fate = answer
            flags.history_rewritten = true
            flags.political_repression = true
            if not flags.get("dead_18",false):
                flags.lisette_fate = answer
                if answer == "storm":
                    flags.dead_18 = true
            return _reply("总部陷落。反抗军的名字被从史册上划去。","victory")
        "release":
            flags.royal_release = true
            return _reply("王室权限清零。通往核心的屏障已解除。")
        "rebuild":
            flags.balance_rebuilt = true
            flags.disaster_shared = true
            return _reply("天衡停止指定牺牲区。七塔传回各地的限额。","victory")
    return _reply()


static func _all(flags: Dictionary, keys: Array) -> bool:
    for key: String in keys:
        if not flags.get(key,false):
            return false
    return true


static func _towers(actor: Dictionary, army: Array, flags: Dictionary, turn: int) -> Dictionary:
    var pos: Vector2i = actor.pos
    var lane := MEDICS.find(pos)
    if lane >= 0 and actor.team == 0 and not flags.get("kit_%d" % lane,false):
        flags["kit_%d" % lane] = true
        for ally: Dictionary in army:
            if ally.team == 0 and ally.hp > 0 and ally.tower_zone == lane:
                ally.hp = mini(ally.max_hp,ally.hp+12)
        return _reply("本区药品用尽，队员恢复至多 12 点生命。")
    for site: Array in Fields.SITES["18S"]:
        if Fields.pos(site) != pos:
            continue
        if actor.team == 1:
            if flags.get(site[3],false):
                flags[site[3]] = false
                flags.erase("sync_turn")
                return _reply(site[2]+"失守，须重夺并重新同步。")
            return _reply()
        if pos.y != 13 and not _all(flags,["tower_6","tower_7"]):
            return _reply("南区尚未稳定，先启动六塔和七塔。")
        flags[site[3]] = true
        if _all(flags,["tower_1","tower_2"]):
            flags.tower_gate = true
        if _synced(flags) and not flags.has("sync_turn"):
            flags.sync_turn = turn
            return _reply("七塔同步！守到第%d轮末。" % (turn+1))
        return _reply(site[2]+"已点亮。")
    return _reply()


static func _synced(flags: Dictionary) -> bool:
    for site: Array in Fields.SITES["18S"]:
        if not flags.get(site[3],false):
            return false
    return true


static func _friends(army: Array, flags: Dictionary) -> Dictionary:
    if not flags.has("friends_decision") and flags.get("friends_talk",false) and (
            flags.get("friends_exit",false) or flags.get("friends_banner",false)):
        for enemy: Dictionary in army:
            if enemy.get("former_ally",false) and enemy.hp > 0:
                return _ask(flags,"friends")
    return _reply()


static func _finish(key: String, army: Array, flags: Dictionary) -> Dictionary:
    if key == "19B":
        var safe := _all(flags,["hq_north","hq_south","gun_north","gun_south"])
        return _ask(flags,"surrender" if safe else "assault")
    if key == "18B":
        if not flags.get("friends_exit",false) and not flags.get("friends_banner",false):
            return _reply("先开北退路或击破南指挥旗。")
        for unit: Dictionary in army:
            if unit.get("former_ally",false) and unit.hp > 0:
                return _reply("先喊话放行旧友，或击败仍在抵抗的旧友。")
    else:
        for site: Array in Fields.SITES[key].slice(0,-1):
            if not flags.get(site[3],false):
                return _reply("尚未完成："+site[2])
    if key in ["18A","19A","17B","18C","19C","19S"] and _alive(army,120):
        return _reply("须先击败"+Scenes.BOSSES[key]+"。")
    match key:
        "19A":
            flags.emperor_defeated = true
            flags.child_sacrifice_abolished = true
            flags.magic_tax = true
        "19C":
            flags.pope_defeated = true
            flags.towers_shutdown = true
            flags.local_autonomy = true
        "19S":
            return _ask(flags,"rebuild")
    flags[Fields.SITES[key].back()[3]] = true
    return _reply(Scenes.STORY[key][0]+"，行动完成。","victory")


static func _action(key: String, actor: Dictionary, army: Array, flags: Dictionary, turn: int) -> Dictionary:
    if actor.is_empty() or actor.hp <= 0:
        return _reply()
    if key == "18S":
        return _towers(actor,army,flags,turn)
    if actor.team != 0:
        return _reply()
    if key == "19B" and actor.pos == Vector2i(4,7) and _messenger(flags):
        flags.gun_south = true
        flags.messenger_sent = true
        return _reply("信使带回王妹的回信，南炮停火。")
    var sites: Array = Fields.SITES[key]
    for site: Array in sites:
        if actor.pos != Fields.pos(site) or flags.get(site[3],false):
            continue
        if site == sites.back():
            if actor.id != 1:
                return _reply("请艾德里安亲自到场。")
            return _finish(key,army,flags)
        if site[3] == "war_decree":
            return _ask(flags,"command")
        if site[3] == "royal_release":
            if actor.id != 1 or not _all(flags,["magic_limit","shared_load"]):
                return _reply("先校准限流与分摊，再由王子撤权。")
            return _ask(flags,"release")
        flags[site[3]] = true
        if key == "18B":
            var offer := _friends(army,flags)
            if not offer.choices.is_empty():
                return offer
        return _reply(site[2]+"已完成。")
    return _reply()


static func _zone_lost(army: Array, flags: Dictionary) -> bool:
    var active := {}
    for unit: Dictionary in army:
        if unit.team == 0 and unit.hp > 0:
            active[unit.tower_zone] = true
    for site: Array in Fields.SITES["18S"]:
        if not flags.get(site[3],false) and not active.has(floori(site[1]/6.0)):
            return true
    return false


static func _round(key: String, flags: Dictionary, turn: int) -> Dictionary:
    if key == "18S" and _synced(flags) and turn > flags.get("sync_turn",turn):
        flags.towers_synced = true
        return _reply("七塔已稳定一轮，天衡核心显现。","victory")
    var left: int = Scenes.LIMITS[key]-turn
    if left <= 0:
        return _reply("超过作战期限，行动失败。","defeat")
    return _reply("距作战期限还有 %d 轮。" % left)


static func event(index: int, phase: String, actor: Dictionary, army: Array, flags: Dictionary,
        turn: int, _make: Callable, answer: String = "") -> Dictionary:
    var key := _key(index,flags)
    if not Fields.SITES.has(key):
        return _reply()
    var terminal := "result_%d" % index
    if flags.has(terminal):
        return _reply("",flags[terminal])
    var result := _reply()
    var round_key := "round_%d" % index
    if not _alive(army,1):
        result = _reply("艾德里安倒下了。","defeat")
    elif key == "18S" and _zone_lost(army,flags):
        result = _reply("有战区已无队员可以夺回暗塔。","defeat")
    elif flags.has("operation_pending"):
        result = _answer(army,flags,answer) if phase == "choice" else _ask(flags,flags.operation_pending)
    elif phase == "enter" and key == "17B":
        if not flags.has("war_decree"):
            flags.roland_present = _alive(army,2) or flags.get("joined_02",false)
    elif phase == "action":
        result = _action(key,actor,army,flags,turn)
    elif phase == "round" and turn > flags.get(round_key,0):
        flags[round_key] = turn
        result = _round(key,flags,turn)
    if key == "18B":
        var fallen: Array = flags.get("friends_fallen",[])
        for unit: Dictionary in army:
            if unit.get("former_ally",false) and unit.hp <= 0 and unit.id not in fallen:
                fallen.append(unit.id)
        flags.friends_fallen = fallen
    if result.result != "":
        flags[terminal] = result.result
        if result.result == "victory" and index == 19:
            flags.ending = key.right(1)
            flags.finale_complete = true
    return result
