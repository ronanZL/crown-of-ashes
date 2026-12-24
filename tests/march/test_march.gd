extends SceneTree

const Ops := preload("res://content/march/operations.gd")
const Trial := preload("res://core/contracts/trial.gd")
const Board := preload("res://battle/map/board.gd")
const AI := preload("res://ai/tactics.gd")
const Combat := preload("res://core/combat/combat.gd")

var errors := 0
var checks := 0
var ch: int
var army: Array
var flags: Dictionary
var party: Array


func _initialize() -> void:
    for id: int in [1,2,3,4,5,6,7,8,9,31,32]:
        party.append(_make(id,Vector2i.ZERO))
    _campaign("A")
    _campaign("B")
    _failures()
    _alternatives()
    for level in [5,6,7,8,9,10]:
        _play(level,"A")
    _play(9,"B")
    print("March checks=%d errors=%d" % [checks,errors])
    quit(int(errors != 0))


func _check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        errors += 1
        push_error("第%d章 %s" % [ch,label])


func _make(id: int, pos: Vector2i) -> Dictionary:
    var kinds := {1:0,2:1,3:2,4:3,5:5,6:4,7:7,8:7,9:8,10:5,20:1,31:2,32:6}
    var unit: Dictionary = Trial.roster()[kinds.get(id,0)]
    unit.name = {13:"菲奥娜",16:"芙蕾雅",20:"加雷斯",22:"多里安",23:"伊莎贝尔"}.get(id,unit.name)
    unit.id = id
    unit.team = 0
    unit.pos = pos
    if id not in [2,20]:
        unit.str += 3
        unit.def += 3
        unit.max_hp += 7
        unit.hp = unit.max_hp
    return unit


func _unit(id: int) -> Dictionary:
    for u: Dictionary in army:
        if u.id == id:
            return u
    return {}


func _call(phase: String, turn: int = 1, actor: Dictionary = {}, answer: String = "") -> Dictionary:
    return Ops.event(ch,phase,actor,army,flags,turn,_make,answer)


func _visit(id: int, x: int, y: int) -> Dictionary:
    var actor := _unit(id)
    actor.pos = Vector2i(x,y)
    return _call("action",1,actor)


func _choose(choice: String) -> Dictionary:
    var pending := _call("choice")
    _check(not pending.choices.is_empty(),"选项 " + choice)
    flags = bytes_to_var(var_to_bytes(flags))
    army = bytes_to_var(var_to_bytes(army))
    _check(_call("choice",1,{},"bad").choices == pending.choices,"选择存读")
    for option: Dictionary in pending.choices:
        if option.id == choice:
            return _call("choice",1,{},choice)
    _check(false,"找不到 " + choice)
    return pending


func _start(index: int) -> void:
    ch = index
    var original := party.duplicate(true)
    var data := Ops.chapter(index,party,flags,_make)
    army = data.army
    _check(data.brief.length() <= 16 and data.intro.size() >= 3 and data.outro.size() >= 2,"剧情契约")
    _check(data.rows.size() == 15 and data.markers == Ops.markers(index,flags),"地图契约")
    for row: String in data.rows:
        _check(row.length() == 20,"宽度")
        for cell: String in row:
            _check(cell in ".=f#br","地形")
    _check(original == party and data.lead == army[0].id,"当代军团隔离")
    var occupied := {}
    var ids := {}
    for u: Dictionary in army:
        _check(not ids.has(u.id) and not occupied.has(u.pos),"重复单位")
        _check(data.rows[u.pos.y][u.pos.x] not in ["r","#"],"部署 " + str(u.pos))
        if ch in [7,10] and u.team == 0:
            _check(u.id == data.lead or u.id >= 41,"历史出战污染")
        ids[u.id] = true
        occupied[u.pos] = true
    var open := flags.duplicate(true)
    open.merge({"abbey_open":true,"winch_south":true,"winch_north":true},true)
    for p: Vector2i in data.markers:
        _check(not Board.path_to(army[0],p,[],Ops.rows(ch,open)).is_empty(),"地面到达 " + str(p))
    _call("enter")
    var count := army.size()
    _call("enter")
    _check(army.size() == count,"开场幂等")


func _campaign(route: String) -> void:
    flags = {"reputation":55}
    _start(5)
    _check(_visit(1,9,7).choices.is_empty(),"无钥匙不开门")
    _check(Board.path_to(army[0],Vector2i(14,7),[],Ops.rows(ch,flags)).is_empty(),"牢门封闭")
    if route == "A":
        _visit(2,5,4)
    else:
        _unit(101).hp = 0
        _call("action",1,_unit(101))
    _visit(1,9,7)
    _choose("wait")
    _check(flags.abbey_key,"暂不使用")
    _visit(1,9,7)
    _choose("open")
    _check(Ops.rows(ch,flags)[7][10] == "=" and not flags.abbey_key,"开锁")
    _visit(3,12,5)
    _check(not flags.has("joined_11"),"凯尔条件")
    _visit(1,14,7)
    _visit(1,14,7)
    _visit(3,12,5)
    _visit(3,7,11)
    _visit(3,7,3)
    _visit(1,17,3)
    _visit(1,13,10)
    _check(flags.reputation == 60 and flags.joined_10 and flags.joined_11 and flags.joined_33,"修院救人")
    _visit(1,17,11)
    _check(_choose("leave").result == "victory","修院胜利")
    _start(6)
    _visit(1,7,11)
    _visit(7,14,3)
    _visit(1,12,7)
    _check(_visit(1,17,7).choices.is_empty(),"需击倒督战官")
    _unit(110).hp = 0
    _visit(1,17,7)
    _choose("execute")
    if route == "A":
        _choose("back")
        _check(_choose("release").result == "victory","私放")
    else:
        _check(_choose("confirm").result == "victory" and flags.dead_20,"处决")
    _check(flags.joined_12 and flags.joined_34,"废堡招募")
    _start(7)
    _visit(20,14,3)
    _visit(20,14,11)
    _visit(20,11,7)
    if route == "B":
        _visit(20,6,3)
        _visit(20,6,11)
    _unit(109).hp = 0
    _unit(110).hp = 0
    _visit(20,1,7)
    _check(_choose("open").result == "victory" and not flags.has("joined_20"),"历史视角")
    _start(8)
    _check(flags.joined_13,"幸存者事件")
    _visit(1,4,10)
    _visit(1,13,3)
    _visit(1,6,4)
    _visit(1,13,10)
    _visit(1,17,7)
    _visit(1,16,10)
    if route == "A":
        _visit(1,11,7)
        _visit(1,5,9)
        _visit(1,3,4)
        _choose("trial")
    _check(flags.joined_14 and flags.joined_15 and flags.power_core and flags.gareth_pact,"调查、补件和招募")
    _visit(1,2,7)
    _choose("A")
    _choose("back")
    _check(not flags.has("route9"),"取消路线")
    _choose(route)
    _check(_choose("confirm").result == "victory" and flags.route9 == route,"锁定路线")
    _start(9)
    if route == "A":
        _visit(2,8,4)
        _check(Ops.rows(9,flags)[7][12] == "#","单绞盘")
        _visit(3,8,10)
        _check(Ops.rows(9,flags)[7][12] == "=","双绞盘")
        _unit(110).hp = 0
        _visit(1,17,7)
        _check(_choose("take").result == "victory" and flags.joined_22 and not flags.has("joined_23"),"军方路线")
    else:
        _visit(2,4,7)
        _visit(2,5,4)
        _visit(3,5,10)
        for turn in range(1,7):
            var event := _call("round",turn)
            _check(event.result == ("victory" if turn == 6 else ""),"潮钟")
        _check(flags.ships_saved == 2 and flags.joined_16 and flags.joined_23 and not flags.has("joined_22"),"议会路线")
    var before: Dictionary = flags.march_reward.duplicate(true)
    _start(10)
    _visit(41,4,3)
    _visit(42,9,10)
    _visit(43,12,5)
    _visit(44,17,9)
    _visit(41,2,7)
    _check(_choose("leave").result == "victory" and flags.elm_destroyed and flags.elm_survivors.size() == 4,"城毁固定")
    _check(flags.gareth_review == (route == "A") and flags.march_reward == before,"汇合和复职门槛")
    _check(flags.march_visitors == ([16,17,20] if route == "A" else [17]),"当代整备会面")


func _failures() -> void:
    for index in [5,6,7,8,9,9,10]:
        flags = {"route9":"B" if index == 9 and ch == 9 else "A"}
        _start(index)
        army[0].hp = 0
        _check(_call("action",1,army[0]).result == "defeat","领队战败")
    flags = {"route9":"B"}
    _start(9)
    _unit(101).pos = Ops.NORTH
    _unit(102).pos = Ops.SOUTH
    _call("round")
    _call("round")
    _check(flags.ship_north == 1 and _call("round",2).result == "defeat","沉船失败")
    flags = {"route9":"B"}
    _start(9)
    _check(_call("round",6).result == "defeat","无解缆")
    flags = {}
    _start(10)
    _check(_call("round",5).result == "" and _call("round",6).result == "defeat","限时失败")


func _alternatives() -> void:
    var original := party
    party = [_make(1,Vector2i.ZERO)]
    flags = {"dead_10":true, "refused_33":true}
    _start(5)
    _visit(1,7,3)
    _check(_unit(10).is_empty() and _unit(33).is_empty(),"拒绝与死亡排除")
    _visit(1,5,4)
    _visit(1,9,7)
    _choose("open")
    _visit(1,12,5)
    _check(flags.joined_11,"王子直接交涉")
    flags = {}
    _start(6)
    _visit(1,14,3)
    _check(flags.joined_34 and flags.research_safe,"缺少诺埃尔")
    _unit(110).hp = 0
    _visit(1,12,7)
    _visit(1,17,7)
    _choose("hold")
    _check(flags.gareth_fate == "hold","拘押")
    _start(8)
    _visit(1,13,3)
    _check(_unit(15).is_empty(),"缺少物证")
    _visit(1,17,7)
    _visit(1,13,3)
    _check(flags.joined_15,"缺少神官时可查公共物证")
    flags = {"route9":"B","refused_16":true}
    _start(9)
    _visit(1,4,7)
    _visit(1,5,4)
    _unit(102).pos = Ops.SOUTH
    for turn in range(1,7):
        _call("round",turn)
    _check(flags.ships_saved == 1 and flags.march_reward.gold == 400,"单船结算")
    _check(not flags.has("joined_16") and Ops.enemy_goal(9,_unit(102),flags,3) == Ops.NORTH,"改攻余船")
    var count := army.size()
    _call("round",6)
    _check(army.size() == count,"结算不重复招募")
    party = original


# 不直接指定伤亡或传送。两军用 M2 战术接战，领队按地标路线逐格前进。
func _play(index: int, route: String) -> void:
    flags = {"route9":route} if index >= 9 else {}
    _start(index)
    var rng := RandomNumberGenerator.new()
    rng.seed = 47
    var paths := {
        5:[Vector2i(5,4),Vector2i(9,7),Vector2i(14,7),Vector2i(17,3),Vector2i(17,11)],
        6:[Vector2i(12,7),Vector2i(17,7)],
        7:[Vector2i(14,3),Vector2i(14,11),Vector2i(1,7)],
        8:[Vector2i(6,4),Vector2i(17,7),Vector2i(13,10),Vector2i(2,7)],
        9:[Vector2i(8,4),Vector2i(8,10),Vector2i(17,7)] if route == "A" else [],
        10:[Vector2i(4,3),Vector2i(2,7)],
    }
    var path: Array = paths[index]
    var outcome := {"result":""}
    var leader: int = army[0].id
    for turn in range(1,41):
        for team in [0,1]:
            for u: Dictionary in army.duplicate():
                if u.hp <= 0 or u.team != team or (turn == 1 and u.acted):
                    continue
                var terrain := Ops.rows(index,flags)
                var plan := AI.choose(u,army,terrain,Board,Combat)
                var goal := Ops.enemy_goal(ch,u,flags,turn)
                var rush := false
                if u.id == leader:
                    plan = {"dest":u.pos, "victim":{}}
                    if not path.is_empty():
                        goal = path.front()
                        rush = true
                elif index == 9 and route == "B" and u.id in [2,3]:
                    goal = Ops.NORTH if u.id == 2 else Ops.SOUTH
                    rush = true
                if goal != Board.OUT and (rush or plan.victim.is_empty()):
                    var walk := Board.path_to(u,goal,army,terrain)
                    var stops := Board.reachable(u,army,terrain)
                    for pos: Vector2i in walk:
                        if pos in stops:
                            plan = {"dest":pos,"victim":{}}
                _check(plan.dest in Board.reachable(u,army,terrain),"合法移动")
                u.pos = plan.dest
                if not plan.victim.is_empty():
                    var events := Combat.resolve(u,plan.victim,terrain,rng)
                    _check(not events.is_empty(),"合法战斗")
                    for hit: Dictionary in events:
                        _unit(hit.target).hp -= hit.damage
                outcome = _call("action",turn,u)
                if u.id == leader and path.size() > 1 and path.front() == u.pos:
                    path.pop_front()
                while not outcome.choices.is_empty():
                    outcome = _call("choice",turn,{},outcome.choices[0].id)
                if outcome.result != "":
                    break
            if outcome.result != "":
                break
        if outcome.result == "":
            outcome = _call("round",turn)
        if outcome.result != "":
            print("对局 ", index, route if index == 9 else "", " 第", turn, "轮 ",outcome.result," ",outcome.message)
            break
    _check(outcome.result == "victory","实战未通关 %s %s" % [path,flags])
