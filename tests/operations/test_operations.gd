extends SceneTree

const Ops := preload("res://content/frontier/operations.gd")
const Trial := preload("res://core/contracts/trial.gd")
const Map := preload("res://core/contracts/frontier.gd")
const Board := preload("res://battle/map/board.gd")
const AI := preload("res://ai/tactics.gd")
const Combat := preload("res://core/combat/combat.gd")

var checks := 0
var failures := 0
var index: int
var army: Array
var flags: Dictionary


func _initialize() -> void:
    _deployment()
    _bridge(false)
    _bridge(true)
    _losses()
    _north(false)
    _north(true)
    _keep()
    _blocked()
    for ch in [2,3,4]:
        _play(ch, false)
    _play(2, true)
    print("Operations checks=%d failures=%d" % [checks, failures])
    quit(int(failures > 0))


func _check(ok: bool, reason: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error(reason)


func _make(id: int, pos: Vector2i) -> Dictionary:
    var unit: Dictionary = Trial.roster()[id - 1 if id < 4 else 0]
    if id == 21:
        unit = Trial.roster()[1]
        unit.flying = true
    elif id in [4,5,6,7,8,9]:
        var template: Dictionary = {4:3,5:5,6:4,7:5,8:7,9:8}
        unit = Trial.roster()[template[id]]
        unit.team = 0
    unit.id = id
    unit.pos = pos
    return unit


func _start(ch: int, state: Dictionary = {}, party: Array = []) -> void:
    flags = state
    index = ch
    var data := Ops.chapter(ch, Trial.roster().slice(0,3) if party.is_empty() else party, flags, _make)
    army = data.army
    _check(data.brief.length() <= 16 and data.markers == Ops.markers(ch, flags), "地图契约")
    _check(data.intro.size() >= 3 and data.outro.size() >= 2 and data.location != "", "对白与地点")
    _valid()


func _valid() -> void:
    var ids := {}
    var cells := {}
    var terrain := Ops.rows(index, flags)
    for u: Dictionary in army:
        _check(not ids.has(u.id), "重复编号")
        ids[u.id] = true
        if u.hp > 0:
            _check(terrain[u.pos.y][u.pos.x] not in ["r","#"] and not cells.has(u.pos), "非法落点 %s" % u.pos)
            cells[u.pos] = true


func _unit(id: int) -> Dictionary:
    for u: Dictionary in army:
        if u.id == id:
            return u
    return {}


func _event(phase: String, turn: int = 1, actor: Dictionary = {}, answer: String = "") -> Dictionary:
    return Ops.event(index, phase, actor, army, flags, turn, _make, answer)


func _choose(prompt: Dictionary, option: int = 0) -> Dictionary:
    _check(prompt.choices.size() == 2, "缺失选项 " + prompt.message)
    if prompt.choices.is_empty():
        return prompt
    flags = bytes_to_var(var_to_bytes(flags))
    army = bytes_to_var(var_to_bytes(army))
    _check(_event("choice", 1, {}, "invalid").choices == prompt.choices, "读档恢复选择")
    return _event("choice", 1, {}, prompt.choices[option].id)


func _deployment() -> void:
    var party := Trial.roster().slice(0,3)
    for id: int in [32,31,4,5,6,7]:
        party.append(_make(id, Vector2i.ZERO))
    party[0].battle = {"frozen":true}
    party[0].hp = 0
    var before := party.duplicate(true)
    _start(4, {}, party)
    _check(army[3].id == 2 and army[5].id == 32 and army[7].id == 4 and army[8].team == 1, "部署顺序")
    _check(not army[0].has("battle") and army[0].hp == 20 and party == before, "不改军团")
    _check(_event("enter").choices.is_empty() and flags.joined_07, "留守不重复应征")
    _start(4, {}, party.slice(0,8))
    _choose(_event("enter"))
    _check(army.size() == 16 and not _unit(7).is_empty(), "最后应征保留一席")
    _valid()
    _start(3, {}, party)
    _check(army[0].id == 21 and army[4].id == 44 and flags.is_empty() and party == before, "临时队伍隔离")
    for ch in [2,3,4]:
        _start(ch)
        army[0].hp = 0
        _check(_event("action", 1, army[0]).result == "defeat", "领队死亡")


func _bridge(cut: bool) -> void:
    _start(2, {"reputation":50})
    _check(flags.joined_06 and Map.CROSSING in Board.reachable(army[0], army, Map.BRIDGE), "首轮到桥头")
    army[0].pos = Map.CROSSING
    _choose(_event("action", 1, army[0]), int(not cut))
    _valid()
    var terrain := Ops.rows(2, flags)
    _check(terrain[4].substr(8,2) == ("rr" if cut else "bb") and terrain[8] == Map.BRIDGE[8], "上下桥")
    _check(Map.BRIDGE[4].substr(8,2) == "bb", "不改共享地形")
    var rider := _unit(6)
    _check(Map.REFUGEES in Board.reachable(rider, army, terrain), "埃里克能访问难民")
    if not cut:
        rider.pos = Map.REFUGEES
        _event("action", 1, rider)
        _event("action", 1, rider)
        _check(flags.get("joined_07", false) and army.size() == 15, "招募一次")
        var scout := _unit(2)
        _check(not Board.path_to(scout, Map.ASH, army, terrain).is_empty(), "亚修可达")
        scout.pos = Map.ASH
        _event("action", 1, scout)
        _check(flags.get("joined_32", false), "亚修对话")
    var outcome: Dictionary
    var previous := Map.REFUGEES
    for turn in range(1,9):
        outcome = _event("round", turn)
        var now := Ops.enemy_goal(2, _unit(101), flags, turn)
        _check((now-previous).length_squared() in [2,4] and terrain[now.y][now.x] != "r", "撤离路径")
        previous = now
        var copy := flags.duplicate(true)
        _event("round", turn)
        _check(flags == copy, "重复结算")
    if cut:
        _choose(outcome, 1)
        outcome = _choose(_event("round", 9))
    _check(outcome.result == "victory" and previous == Map.HAVEN, "抵达西岸")
    _check(flags.reputation == (50 if cut else 55) and flags.refugees_saved == (2 if cut else 3), "信望与队数")


func _losses() -> void:
    _start(2)
    _unit(107).pos = Map.HAVEN
    _check(_event("action", 1, _unit(107)).result == "defeat", "西岸失守")
    _start(2)
    _choose(_event("action", 1, _unit(6)))
    _unit(101).pos = Vector2i(13,4)
    _event("round", 1)
    _event("round", 2)
    _check(_event("round", 3).result == "defeat", "堵截冲散难民")


func _north(destroy: bool) -> void:
    _start(3)
    var outcome: Dictionary
    for turn in range(1,9):
        var pos := Ops.enemy_goal(3, _unit(101), flags, turn)
        if destroy and turn <= 3:
            _unit(101).pos = pos
            for ally: Dictionary in army.slice(0,5):
                ally.pos = Vector2i(ally.id % 10, 13)
        outcome = _event("round", turn)
        if turn <= 4:
            _choose(outcome, int(destroy))
            var score: int = flags.veronica_score
            _event("choice", turn, {}, outcome.choices[0].id)
            _check(flags.veronica_score == score, "各项一次")
        if destroy and turn == 4:
            _check(flags.cart_damaged and flags.cart_hp == 0 and outcome.result == "", "车毁可补救")
            _check(not Board.path_to(army[0], Map.DEPOT, army, Map.NORTH).is_empty(), "粮仓可达")
            army[0].pos = Map.DEPOT
            outcome = _event("action", turn, army[0])
            break
    _check(outcome.result == "victory" and flags.grain_delivered == (0 if destroy else 3), "粮车后果")
    _check(flags.veronica_score == (-5 if destroy else 4) and not flags.has("joined_21"), "Q224")


func _keep() -> void:
    for key: String in ["joined_07","dead_07","refused_07"]:
        _start(4, {key:true})
        _check(_event("enter").choices.is_empty(), "补救排除 " + key)
    _start(4)
    _choose(_event("enter"), 1)
    _check(flags.refused_07 and _event("enter").choices.is_empty(), "明确拒绝")
    _unit(1).pos = Map.CITADEL
    _choose(_event("action", 1, _unit(1)), 1)
    _check(flags.military_expanded, "军权")
    _start(4)
    _check(flags.joined_08 and flags.joined_09, "主线角色")
    _choose(_event("enter"))
    _check(flags.joined_07 and _event("enter").choices.is_empty(), "最后应征")
    _unit(1).hp = 10
    _choose(_event("round", 1))
    _check(_unit(1).hp == 15 and flags.council_expanded, "议会开库")
    var base := army.size()
    for turn in range(2,8):
        var event := _event("round", turn)
        _event("round", turn)
        _check(event.result == "" and army.size() == base + (turn - turn % 2), "增援与轮数")
        _valid()
        if turn % 2 == 0:
            _check(army.back().acted, "新兵当轮不动")
    var snapshot := flags.duplicate(true)
    _check(_event("action", 8, army[0]).result == "", "八轮未完")
    _check(_event("round", 8).result == "victory", "守满八轮")
    flags = snapshot
    _unit(101).pos = Map.CITADEL
    _check(_event("round", 8).result == "defeat", "第八轮失守优先")


func _blocked() -> void:
    _start(4, {"council_expanded":false})
    var id := 200
    for y in range(4,10):
        for x in 3:
            var pos := Vector2i(x,y)
            if Map.KEEP[y][x] != "#" and pos != Vector2i(0,7):
                var unit := _make(id, pos)
                army.append(unit)
                id += 1
    _check(_event("round", 2).message.contains("推迟"), "增援延迟")
    _check(_event("round", 3).message.contains("取消") and _unit(111).is_empty(), "重试失败取消")



# 沿用 M2 双方战术与实战结算。敌兵无法攻击时优先朝任务目标移动。
func _play(ch: int, cut: bool) -> void:
    _start(ch, {}, [_make(1, Map.HAVEN), _make(2, Map.HAVEN), _make(3, Map.HAVEN),
        _make(4, Map.HAVEN), _make(5, Map.HAVEN)])
    var rng := RandomNumberGenerator.new()
    rng.seed = 47
    var result := _event("enter")
    if not result.choices.is_empty():
        result = _choose(result)
    for turn in range(1,17):
        for team in [0,1]:
            for u: Dictionary in army.duplicate():
                if u.team != team or u.hp <= 0:
                    continue
                var terrain := Ops.rows(ch, flags)
                var plan := AI.choose(u, army, terrain, Board, Combat)
                var goal := Ops.enemy_goal(ch, u, flags, turn)
                if plan.victim.is_empty() and goal != Board.OUT:
                    var route := Board.path_to(u, goal, army, terrain)
                    var stops := Board.reachable(u, army, terrain)
                    for cell: Vector2i in route:
                        if cell in stops:
                            plan.dest = cell
                if ch == 2 and turn == 1 and u.id == 1:
                    plan = {"dest":Map.CROSSING, "victim":{}}
                elif ch == 2 and turn == 1 and u.id == 6:
                    plan = {"dest":Map.REFUGEES, "victim":{}}
                elif ch == 4 and u.id == 1:
                    var safest := -1
                    for p: Vector2i in Board.reachable(u, army, terrain):
                        var nearest := 100
                        for foe: Dictionary in army:
                            if foe.hp > 0 and foe.team == 1:
                                var delta: Vector2i = (foe.pos - p).abs()
                                nearest = mini(nearest, delta.x + delta.y)
                        if nearest > safest:
                            safest = nearest
                            plan = {"dest":p, "victim":{}}
                elif ch == 4 and u.id == 2:
                    var path := Board.path_to(u, Map.CITADEL, army, terrain)
                    if Map.CITADEL in Board.reachable(u, army, terrain):
                        plan = {"dest":Map.CITADEL, "victim":{}}
                    elif not path.is_empty():
                        for p: Vector2i in path:
                            if p in Board.reachable(u, army, terrain):
                                plan = {"dest":p, "victim":{}}
                elif ch == 4 and team == 0 and plan.victim.is_empty():
                    plan.dest = u.pos
                elif ch == 2 and u.id == 1:
                    plan = {"dest":u.pos, "victim":{}}
                _check(plan.dest in Board.reachable(u, army, terrain), "合法移动")
                u.pos = plan.dest
                if not plan.victim.is_empty():
                    for hit: Dictionary in Combat.resolve(u, plan.victim, terrain, rng):
                        var victim := _unit(hit.target)
                        victim.hp -= hit.damage
                result = _event("action", turn, u)
                if not result.choices.is_empty():
                    var pick := int(flags.operation_pending == "bridge" and not cut)
                    result = _event("choice", turn, {}, result.choices[pick].id)
                if result.result != "":
                    break
            if result.result != "":
                break
        if result.result == "":
            result = _event("round", turn)
            if not result.choices.is_empty():
                result = _choose(result)
        if result.result != "":
            print("chapter=%d cut=%s turn=%d %s %s" % [ch,cut,turn,result.result,result.message])
            break
    _check(result.result == "victory", "实战未通关 %d %s %s" % [ch,cut,flags])
