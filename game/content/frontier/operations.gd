extends RefCounted

const Map := preload("res://core/contracts/frontier.gd")
const Scenes := preload("res://content/frontier/scenarios.gd")
const OUT := Vector2i(-1,-1)
const BANK := Vector2i(8,4)
const NORTH_EVENTS := {
    "north_refugees": [Vector2i(5,4), "雪沟", "雪沟里有人敲锅求救。", "放下绳梯接人", "难民随车脱险", "按时赶路", "雪沟里的人将被留下"],
    "north_grain": [Vector2i(7,6), "磨坊", "磨坊只剩明春的种粮。", "封存种粮归还村民", "保住村民来年的收成", "强征种粮", "掠夺平民，北境怨声四起"],
    "north_prisoners": [Vector2i(13,9), "降旗", "逃兵放下了长枪，求一碗热汤。", "分汤，收容降兵", "降兵愿意指路", "就地处决", "杀降将加深仇恨"],
    "north_evidence": [Vector2i(16,6), "税站", "税官要烧掉去年的赈粮账。", "查封账册", "留下饥荒证据", "暂缓追查", "今后还要另寻证据"],
}


static func chapter(index: int, party: Array, flags: Dictionary, make: Callable) -> Dictionary:
    if index not in [2,3,4]:
        return {}
    var data := Scenes.script_for(index, flags)
    data.army = Scenes.deploy(index, party, flags, make)
    data.rows = rows(index, flags)
    data.markers = markers(index, flags)
    return data


static func rows(index: int, flags: Dictionary) -> Array:
    var terrain := Map.rows(index)
    if index == 2 and flags.get("bridge_cut", false):
        terrain[4] = terrain[4].replace("bb", "rr")
    return terrain


static func _eligible(id: int, flags: Dictionary) -> bool:
    for prefix: String in ["joined_", "dead_", "refused_"]:
        if flags.get(prefix + "%02d" % id, false):
            return false
    return true


static func _convoy(index: int, flags: Dictionary) -> Vector2i:
    if index == 3:
        return Map.CART + Vector2i.RIGHT * int(flags.get("cart_steps", 0))
    var step := int(flags.get("refugee_steps", 0))
    # 下桥沿东岸驿道南行，上桥过河后沿西岸驿道南行。
    var bend := 1 if flags.get("bridge_cut", false) else 8
    var south := clampi(step - bend, 0, 4)
    return Map.REFUGEES + Vector2i(south - step, south)


static func markers(index: int, flags: Dictionary) -> Dictionary:
    var result := {}
    if index == 2:
        result[Map.HAVEN] = "西岸"
        if not flags.has("bridge_cut"):
            result[Map.CROSSING] = "引线"
        if _eligible(32, flags):
            result[Map.ASH] = "亚修"
        var groups := int(flags.get("refugee_groups", 3))
        result[_convoy(2, flags)] = ("难民%d" if _eligible(7, flags) else "护送%d") % groups
    elif index == 3:
        result[Map.DEPOT] = "粮仓"
        if flags.get("cart_hp", 3) > 0:
            result[_convoy(3, flags)] = "粮车%d" % flags.get("cart_hp", 3)
        for key: String in NORTH_EVENTS:
            if not flags.has(key):
                result[NORTH_EVENTS[key][0]] = NORTH_EVENTS[key][1]
    elif index == 4:
        result[Map.CITADEL] = "军旗"
        for wave: Array in Scenes.WAVES:
            var due: int = wave[0] + int(flags.get("delayed_%d" % wave[1], false))
            if due > flags.get("round_4", 0):
                result[wave[3]] = "援%d" % due
    return result


static func enemy_goal(index: int, u: Dictionary, flags: Dictionary, _turn: int) -> Vector2i:
    if u.get("team", 1) != 1:
        return OUT
    match index:
        2:
            if u.id in [107,108]:
                return Map.HAVEN
            if u.id % 2 == 1:
                return _convoy(2, flags)
        3:
            if u.id % 2 == 1 and flags.get("cart_hp", 3) > 0:
                return _convoy(3, flags)
        4:
            return Map.CITADEL
    return OUT


static func _reply(message: String = "", result: String = "") -> Dictionary:
    return {"result": result, "message": message, "choices": []}


static func _prompt(flags: Dictionary, key: String) -> Dictionary:
    flags.operation_pending = key
    var options: Array
    match key:
        "bridge":
            options = ["埃里克举起火把。上桥还有一队人在赶路。", "cut", "提前炸断上桥", "桥上士兵退回岸边，两队绕下桥，落下一队", "rescue", "坚持营救", "三队走上桥，全员脱险可赢得信望"]
        "depart":
            options = ["难民已到西岸，是否收队？", "leave", "撤离", "结束本章，错过本次招募", "stay", "等候同伴", "继续访问地标，下轮末再决定"]
        "noel":
            options = ["诺埃尔举起应征书。「实践考了五回都没过，可这回我想试试。」", "accept", "准许应征", "诺埃尔加入军团", "refuse", "明确拒绝", "最后机会，永久关闭招募"]
        "victor":
            options = ["维克托递来议案。「让议会共签军令，我就开库送药。」", "council", "同意议会共签", "扩大议会权力，全军回复五点生命", "command", "军令只归王室", "扩张军权，议会扣下药品"]
        _:
            var entry: Array = NORTH_EVENTS[key]
            options = [entry[2], key + "_yes", entry[3], entry[4], key + "_no", entry[5], entry[6]]
    return {"result":"", "message":options[0], "choices":[
        {"id":options[1], "text":options[2], "impact":options[3]},
        {"id":options[4], "text":options[5], "impact":options[6]},
    ]}


static func _at(army: Array, pos: Vector2i) -> Dictionary:
    for u: Dictionary in army:
        if u.hp > 0 and u.pos == pos:
            return u
    return {}


static func _landing(origin: Vector2i, terrain: Array, army: Array, radius: int = 35) -> Vector2i:
    var queue: Array[Vector2i] = [origin]
    var distance := {origin: 0}
    while not queue.is_empty():
        var pos: Vector2i = queue.pop_front()
        if _at(army, pos).is_empty():
            return pos
        if distance[pos] >= radius:
            continue
        for dir: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
            var cell := pos + dir
            if distance.has(cell) or not Rect2i(0,0,20,15).has_point(cell):
                continue
            if terrain[cell.y][cell.x] not in ["r","#"]:
                distance[cell] = distance[pos] + 1
                queue.append(cell)
    return OUT


static func _join(index: int, id: int, pos: Vector2i, army: Array, flags: Dictionary, make: Callable) -> bool:
    if not _eligible(id, flags):
        return false
    for u: Dictionary in army:
        if u.id == id:
            flags["joined_%02d" % id] = true
            return false
    var cell := _landing(pos, rows(index, flags), army)
    if cell == OUT:
        return false
    var recruit: Dictionary = make.call(id, cell)
    recruit.acted = index == 2
    army.append(recruit)
    flags["joined_%02d" % id] = true
    return true


static func _answer(key: String, answer: String, army: Array, flags: Dictionary, make: Callable) -> Dictionary:
    var prompt := _prompt(flags, key)
    var yes: bool = answer == prompt.choices[0].id
    if not yes and answer != prompt.choices[1].id:
        return prompt
    flags.erase("operation_pending")
    match key:
        "bridge":
            flags.bridge_cut = yes
            flags.refugee_groups = 2 if yes else 3
            if yes:
                for u: Dictionary in army:
                    if u.hp > 0 and u.pos in [BANK, Map.CROSSING]:
                        var bank := Vector2i(7,4) if u.pos == BANK else Vector2i(10,4)
                        u.pos = _landing(bank, rows(2, flags), army)
                return _reply("上桥坍塌。埃里克收起一根红绳，带两队人转向下桥。")
            return _reply("埃里克踩熄引线。「三队人，一个也别落下！」")
        "depart":
            return _bridge_end(flags) if yes else _reply("继续寻找同伴。难民在西岸等候。")
        "noel":
            if yes:
                if _join(4, 7, Map.CITADEL + Vector2i.LEFT, army, flags, make):
                    flags.noel_enlisted = true
                    return _reply("诺埃尔加入！「这次我知道该往哪儿瞄了。」")
                return _reply()
            flags.refused_07 = true
            return _reply("诺埃尔收回应征书，随难民离开了要塞。")
        "victor":
            flags.council_expanded = yes
            flags.military_expanded = not yes
            if yes:
                for u: Dictionary in army:
                    if u.team == 0 and u.hp > 0:
                        u.hp = mini(u.hp + 5, u.max_hp)
                return _reply("议会取得共签权，药箱已送到各门。全军回复五点生命。")
            return _reply("王室独掌军令。维克托锁上药库，收走钥匙。")
        _:
            flags[key] = yes
            var score := 1 if yes else 0
            if not yes and key == "north_grain":
                score = -3
            if not yes and key == "north_prisoners":
                score = -2
            flags.veronica_score = int(flags.get("veronica_score", 0)) + score
            return _reply(prompt.choices[0 if yes else 1].impact + "。")


static func _bridge_end(flags: Dictionary) -> Dictionary:
    flags.refugees_saved = flags.refugee_groups
    var full: bool = flags.refugee_groups == 3
    if full:
        # 旧档到达第二章已经完成护村。
        var previous := 45 + (5 if flags.get("civilian_saved", false) else 0)
        flags.reputation = mini(100, int(flags.get("reputation", previous)) + 5)
    var verdict := "埃里克摊开空掌，红绳全还了。民众信望上升。" if full else "埃里克把没还完的红绳系回腰间。"
    return _reply("%d 队难民脱险。%s" % [flags.refugees_saved, verdict], "victory")


static func _bridge_round(army: Array, flags: Dictionary) -> Dictionary:
    if not flags.has("bridge_cut"):
        return _reply("难民还在等信号。请在上桥或相邻格结束行动。")
    var step := int(flags.get("refugee_steps", 0))
    if step < 16:
        var origin := _convoy(2, flags)
        var hit: bool = _at(army, origin).get("team") == 1
        for i in 2:
            flags.refugee_steps = step + 1
            if _at(army, _convoy(2, flags)).get("team") == 1:
                flags.refugee_steps = step
                hit = true
                break
            step += 1
            if step == 16:
                break
        if hit and _near(army, origin, 0):
            hit = false
        if hit:
            flags.refugee_groups -= 1
            if flags.refugee_groups == 0:
                return _reply("最后一队难民也被冲散了。", "defeat")
        if step < 16:
            var state := "遇袭，损失一队" if hit else "向西岸撤离"
            if not hit and _convoy(2, flags) == origin:
                state = "被拦，护卫保住了队伍"
            return _reply("难民%s。尚有 %d 队，距西岸 %d 格。" % [state, flags.refugee_groups, 16-step])
    if _eligible(7, flags) or _eligible(32, flags):
        return _prompt(flags, "depart")
    return _bridge_end(flags)


static func _near(army: Array, pos: Vector2i, team: int) -> bool:
    for u: Dictionary in army:
        if u.hp > 0 and u.team == team and Vector2i(u.pos - pos).length_squared() <= 1:
            return true
    return false


static func _north_round(army: Array, flags: Dictionary) -> Dictionary:
    var cart := _convoy(3, flags)
    var message := ""
    if flags.get("cart_hp", 3) > 0:
        if _near(army, cart, 1) and not _near(army, cart, 0):
            flags.cart_hp = int(flags.get("cart_hp", 3)) - 1
            flags.cart_damaged = true
            message = "粮车遇袭，余粮 %d 袋。" % flags.cart_hp
        if flags.get("cart_hp", 3) == 0:
            message = "粮车尽毁！皇女须亲自到东侧粮仓报信。"
        else:
            var steps := int(flags.get("cart_steps", 0))
            for i in 2:
                if _at(army, cart + Vector2i.RIGHT * (i+1)).get("team") == 1:
                    message += "前方有敌兵拦路。"
                    break
                steps += 1
                flags.cart_steps = steps
                if steps == 15:
                    flags.grain_delivered = flags.get("cart_hp", 3)
                    return _reply("粮车进仓，送达 %d 袋。车夫把袋口的名字抄进名册。" % flags.grain_delivered, "victory")
    # 未亲访的沿途事件由斥候逐轮送达，撤回存档只需恢复问题键。
    for key: String in NORTH_EVENTS:
        if not flags.has(key):
            var prompt := _prompt(flags, key)
            prompt.message = message + prompt.message
            return prompt
    return _reply(message)


static func _keep_round(army: Array, flags: Dictionary, turn: int) -> Dictionary:
    if turn >= 8:
        return _reply("第八声钟响，接防军进城。军旗仍在！", "victory")
    var log_lines := PackedStringArray()
    for wave: Array in Scenes.WAVES:
        var key := "delayed_%d" % wave[1]
        var retry: bool = flags.get(key, false)
        if wave[0] + int(retry) != turn:
            continue
        var pos := _landing(wave[3], Map.KEEP, army, 2)
        if pos == OUT:
            flags[key] = true
            log_lines.append("入口封锁，援敌取消。" if retry else "入口封锁，援敌推迟一轮。")
            continue
        var foe := Scenes.soldier(wave[2], wave[1], "攻城援军", pos, 5)
        foe.acted = true
        army.append(foe)
        log_lines.append("援敌在（%d，%d）登场，下轮行动。" % [pos.x, pos.y])
    if not flags.has("council_expanded"):
        var prompt := _prompt(flags, "victor")
        prompt.message = "".join(log_lines) + prompt.message
        return prompt
    return _reply("".join(log_lines) + "军旗已守住 %d / 8 轮。" % turn)


static func _action(index: int, actor: Dictionary, army: Array, flags: Dictionary, make: Callable) -> Dictionary:
    if actor.get("team") != 0 or actor.hp <= 0:
        return _reply()
    var pos: Vector2i = actor.pos
    if index == 2:
        if not flags.has("bridge_cut") and (pos - Map.CROSSING).length_squared() <= 1:
            return _prompt(flags, "bridge")
        if pos == _convoy(2, flags) and _join(2, 7, pos, army, flags, make):
            return _reply("诺埃尔加入！「这题我算过。沿河跑，弓手就追不上我们！」")
        if pos == Map.ASH and _join(2, 32, pos, army, flags, make):
            return _reply("亚修加入！「刚才那招能再使一回吗？我只看清了起手。」")
    elif index == 3:
        if pos == Map.DEPOT and actor.id == 21 and flags.get("cart_hp", 3) == 0:
            flags.grain_delivered = 0
            return _reply("皇女送达求援信。粮仓空空，孩子们今晚只能喝雪水。", "victory")
        for key: String in NORTH_EVENTS:
            if not flags.has(key) and pos == NORTH_EVENTS[key][0]:
                return _prompt(flags, key)
    elif pos == Map.CITADEL and not flags.has("council_expanded"):
        return _prompt(flags, "victor")
    return _reply()


static func event(index: int, phase: String, actor: Dictionary, army: Array, flags: Dictionary,
        turn: int, make: Callable, answer: String = "") -> Dictionary:
    if index not in [2,3,4]:
        return _reply()
    var finished := "result_%d" % index
    if flags.has(finished):
        return _reply("", flags[finished])
    var alive := false
    for u: Dictionary in army:
        if u.hp <= 0:
            continue
        if u.id == (21 if index == 3 else 1):
            alive = true
        if u.team == 1 and ((index == 4 and u.pos == Map.CITADEL) or (index == 2 and u.pos == Map.HAVEN)):
            flags[finished] = "defeat"
            return _reply("军旗失守！" if index == 4 else "西岸被攻陷了。", "defeat")
    if not alive:
        flags[finished] = "defeat"
        return _reply("薇洛妮卡倒下了。" if index == 3 else "艾德里安倒下了。", "defeat")
    var outcome := _reply()
    var round_key := "round_%d" % index
    if flags.has("operation_pending"):
        var key: String = flags.operation_pending
        if phase != "choice":
            return _prompt(flags, key)
        outcome = _answer(key, answer, army, flags, make)
    elif phase == "enter" and index == 4 and _eligible(7, flags):
        for u: Dictionary in army:
            if u.id == 7:
                flags.joined_07 = true
                return outcome
        return _prompt(flags, "noel")
    elif phase == "action":
        outcome = _action(index, actor, army, flags, make)
    elif phase == "round" and turn > flags.get(round_key, 0):
        flags[round_key] = turn
        match index:
            2: outcome = _bridge_round(army, flags)
            3: outcome = _north_round(army, flags)
            4: outcome = _keep_round(army, flags, turn)
    if outcome.result != "":
        flags[finished] = outcome.result
    return outcome
