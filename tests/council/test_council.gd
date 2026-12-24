extends SceneTree

const Ops := preload("res://content/council/operations.gd")
const Mandates := preload("res://content/council/mandates.gd")
const Trial := preload("res://core/contracts/trial.gd")
const Board := preload("res://battle/map/board.gd")
const AI := preload("res://ai/tactics.gd")
const Combat := preload("res://core/combat/combat.gd")
var flags := {}
var army := []
var party := []
var index := 0
var checks := 0
var errors := 0


func _initialize() -> void:
    for id in range(1,13):
        party.append(_make(id,Vector2i.ZERO))
    _matrix()
    _campaign()
    _rescue()
    _routes()
    _boundaries()
    _failures()
    for level in range(11,17):
        _play(level)
    print("Council checks=%d errors=%d" % [checks,errors])
    quit(int(errors != 0))


func _check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        errors += 1
        push_error("第%d章 %s" % [index,label])


func _make(id: int, pos: Vector2i) -> Dictionary:
    var unit: Dictionary = Trial.roster()[(id-1)%9]
    unit.id = id
    unit.team = 0
    unit.pos = pos
    unit.str += 7
    unit.def += 6
    unit.max_hp += 15
    unit.hp = unit.max_hp
    return unit


func _unit(id: int) -> Dictionary:
    for u: Dictionary in army:
        if u.id == id:
            return u
    return {}


func _call(phase: String, turn: int = 1, actor: Dictionary = {}, answer: String = "") -> Dictionary:
    var result := Ops.event(index,phase,actor,army,flags,turn,_make,answer)
    _check(result.choices.size() <= 5 and result.result in ["","victory","defeat"],"事件协议")
    return result


func _choose(id: String) -> Dictionary:
    var prompt := _call("choice")
    flags = bytes_to_var(var_to_bytes(flags))
    army = bytes_to_var(var_to_bytes(army))
    _check(_call("choice",1,{},"invalid").choices == prompt.choices,"读档恢复")
    for option: Dictionary in prompt.choices:
        if option.id == id:
            return _call("choice",1,{},id)
    _check(false,"没有选项 " + id + " " + prompt.message)
    return prompt


func _visit(x: int, y: int, id: int = 1) -> Dictionary:
    var actor := _unit(id)
    actor.pos = Vector2i(x,y)
    return _call("action",1,actor)


func _start(ch: int) -> Dictionary:
    index = ch
    var before := party.duplicate(true)
    var data := Ops.chapter(ch,party,flags,_make)
    army = data.army
    _check(before == party and data.lead == army[0].id,"军团隔离")
    _check(data.brief.length() <= 16 and data.intro.size() >= 3 and data.outro.size() >= 2,"叙事契约")
    _check(data.rows.size() == 15 and data.markers == Ops.markers(ch,flags),"地图")
    for row: String in data.rows:
        _check(row.length() == 20,"宽度")
    var cells := {}
    var ids := {}
    for u: Dictionary in army:
        _check(not cells.has(u.pos) and not ids.has(u.id) and data.rows[u.pos.y][u.pos.x] not in ["#","r"],"非法部署 " + str(u.pos))
        ids[u.id] = true
        cells[u.pos] = true
    var opened := flags.duplicate(true)
    opened.side_open = true
    for p: Vector2i in data.markers:
        _check(not Board.path_to(army[0],p,[],Ops.rows(ch,opened)).is_empty(),"地面可达 " + str(p))
    return _call("enter")


func _matrix() -> void:
    for keys: Dictionary in [Mandates.POWER,Mandates.REFORM,Mandates.SEALS,Mandates.TOWERS,Mandates.PAPERS]:
        for mask in range(1 << keys.size()):
            var f := {}
            var count := 0
            for i in keys.size():
                f[keys.keys()[i]] = bool(mask & (1<<i))
                count += int(f[keys.keys()[i]])
            var before := f.duplicate(true)
            var status := Ops.eligibility(f)
            var list := Ops.checklist(f)
            _check(status.A.eligible and not status.S.eligible and before == f,"默认路线与只读查询")
            if keys == Mandates.POWER:
                _check(status.B.eligible == (count >= 2),"强权门槛")
            elif keys == Mandates.REFORM:
                _check(status.C.eligible == (count == 4),"自治门槛")
            else:
                var section := "seals" if keys == Mandates.SEALS else ("towers" if keys == Mandates.TOWERS else "papers")
                _check(list[section].met == (count >= 3),"三项门槛")
    var exact := {"shared_plan":true,"shared_executor":"mist","sharing_proposed":true,
        "eighth_ruins":true,"eighth_archive":true,"eighth_history":true,
        "tower_abbey":true,"tower_capital":true,"tower_elm":true,
        "prisoners_saved":true,"nord_support":true,"federation_support":true}
    _check(Ops.eligibility(exact).S.eligible,"公共执行人")
    for key: String in exact:
        var short := exact.duplicate()
        short.erase(key)
        _check(not Ops.eligibility(short).S.eligible,"缺少 " + key)
    exact.church_support = true
    _check(Ops.checklist(exact).seals.count == 3,"同方支持去重")


func _campaign() -> void:
    flags = {"elm_survivors":["elm_forge"],"reputation":60,"veronica_score":1,"prisoners_saved":true}
    _start(11)
    _check(Ops.Scenes.testimony(flags).contains("铁匠"),"十章证人")
    _visit(5,7)
    _choose("truce")
    _check(Ops.rows(11,flags)[7].substr(8,2) == "bb" and _unit(112).is_empty(),"停战撤军")
    _visit(11,4)
    _visit(11,10)
    _check(_visit(17,7).result == "victory" and flags.empire_support,"停战救村")
    _start(12)
    _visit(5,4)
    _choose("pledge")
    _visit(5,10)
    _visit(9,7)
    _visit(11,4)
    _visit(11,4)
    _check(flags.veronica_score == 5,"皇女计分仅一次")
    _unit(112).hp = 0
    _visit(17,7)
    _choose("execute")
    _choose("back")
    _choose("execute")
    _check(_choose("execute_now").result == "victory" and flags.veronica_ready and flags.dead_25,"处决后皇女资格")
    _start(13)
    _check(flags.joined_18 and flags.roland_guard,"莉赛特与罗兰")
    _visit(5,4)
    _visit(2,3,2)
    _check(flags.roland_rescue == "gate","侧门撤离")
    _evidence()
    _visit(16,7)
    _check(_choose("public").result == "victory" and flags.kingdom_support and flags.reputation == 70,"公开护证")
    _start(14)
    _visit(7,4)
    _visit(7,10)
    _check(Ops.rows(14,flags)[7][9] == "b" and flags.joined_19,"林桥")
    _visit(11,7)
    _visit(5,3)
    _visit(5,11)
    _visit(5,7)
    _choose("local")
    _visit(12,3)
    _visit(13,11)
    _visit(17,7)
    _check(_choose("memory").result == "victory" and Ops.eligibility(flags).C.eligible,"自治可选")
    var before := flags.duplicate(true)
    _start(15)
    _check(flags == before and army.size() == 20,"古代视角")
    for i in 8:
        _check(army[i].team == 0 and army[i].id == 41+i,"历史角色")
    for i in 7:
        var pos: Vector2i = Ops.TOWERS[i]
        _visit(pos.x,pos.y,42+i)
    _visit(18,7,41)
    _choose("share")
    _check(_choose("later").result == "victory","古代否决")
    _start(16)
    _choose("wait")
    _check(_visit(10,7).choices.is_empty(),"研究未开放")
    for key: String in Mandates.PAPERS:
        _visit(5,4)
        _choose(key)
    for key: String in ["tower_elm","tower_abbey"]:
        _visit(5,10)
        _choose(key)
    _visit(10,7)
    _choose("cap")
    _choose("engineers")
    _check(Ops.eligibility(flags).S.ready and not Ops.eligibility(flags).S.eligible,"需主动提案")
    _visit(15,7)
    _choose("S")
    _choose("back")
    _check(not flags.has("route") and not Ops.eligibility(flags).S.eligible,"撤回提案")
    _choose("S")
    _check(_choose("confirm").result == "victory" and flags.route == "S","首周目隐藏线")


func _evidence() -> void:
    _visit(13,4)
    _visit(13,10)
    _visit(10,7)


func _rescue() -> void:
    flags = {"roland_promise":true,"father_daughter_rank":"A"}
    _start(13)
    _visit(6,6,3)
    _check(flags.get("roland_rescue") == "promise" and _unit(2).pos == Ops.EXIT,"父女近路")
    flags = {}
    _start(13)
    _visit(6,4,3)
    _check(not flags.has("north_winch"),"先护证人")
    _evidence()
    _visit(6,4,3)
    _visit(6,10,3)
    _check(not flags.has("roland_rescue"),"双人绞盘")
    _visit(6,10,4)
    _check(flags.roland_rescue == "winches" and _call("round",8).choices.is_empty(),"守军接应")
    flags = {}
    _start(13)
    _evidence()
    _visit(16,7)
    _choose("give_up")
    _choose("back")
    _check(not flags.has("dead_02") and _call("round",4).message.contains("第五轮"),"可撤令并预警")
    _call("round",8)
    _check(not flags.has("dead_02"),"塌陷未擅自处死")
    _choose("accept_loss")
    _check(flags.dead_02 and _unit(2).hp == 0,"确认牺牲")
    flags = {"absent_02":true}
    _start(13)
    _check(_unit(2).is_empty() and _call("round",8).choices.is_empty(),"负伤不强制出场")


func _routes() -> void:
    for route: String in ["A","B","C"]:
        flags = {}
        if route == "B":
            flags = {"dead_02":true,"joined_18":true}
            _start(11)
            _visit(5,4)
            _choose("levy")
            _visit(5,7)
            _choose("pursue")
            _unit(112).hp = 0
            _check(_visit(17,7).result == "victory" and not flags.has("empire_support"),"追击路线")
            _start(13)
            _evidence()
            _visit(16,7)
            _choose("seal")
        if route == "C":
            for key: String in Mandates.REFORM:
                flags[key] = true
        _start(16)
        if route == "A":
            _check(_call("choice",1,{},"S").choices.size() == 2,"拒绝越权选路")
        _choose(route)
        _check(not flags.has("route"),"二次确认")
        _check(_choose("confirm").result == "victory" and flags.route == route,"可确认 " + route)
        if route == "B":
            _check(flags.left_18 and flags.rebellion,"反抗军")
    flags = {}
    _start(16)
    _choose("wait")
    _visit(10,4)
    _choose("charter")
    _visit(10,10)
    _choose("charter")
    _check(Ops.checklist(flags).seals.count == 2,"两项通用委托")


func _failures() -> void:
    for level in range(11,17):
        flags = {}
        _start(level)
        army[0].hp = 0
        _check(_call("action",1,army[0]).result == "defeat","领队倒下优先")
    flags = {}
    _start(11)
    _check(_call("round",8).result == "defeat","封峡")
    flags = {}
    _start(13)
    _call("round",8)
    _check(_choose("retry").result == "defeat" and not flags.has("dead_02"),"放弃结算并回溯")


func _boundaries() -> void:
    flags = {}
    _start(11)
    var previous: Array = army.duplicate(true)
    _call("round",1)
    _check(army != previous,"两敌对势力交火")
    previous = army.duplicate(true)
    _call("round",1)
    _check(army == previous,"交火幂等")
    for fate: String in ["exchange","investigate","trial"]:
        flags = {"veronica_score":4,"village_saved":true}
        _start(12)
        _visit(5,10)
        _visit(9,7)
        _unit(112).hp = 0
        _visit(17,7)
        _choose(fate)
        _check(flags.marshal_fate == fate and flags.veronica_ready and not flags.has("joined_25"),"元帅程序")
    flags = {"veronica_score":4,"village_saved":true}
    _start(12)
    _visit(5,10)
    _visit(9,7)
    _unit(112).hp = 0
    _visit(17,7)
    _choose("execute")
    _choose("execute_now")
    _check(not flags.veronica_ready,"处决未安置俘虏")
    flags = {}
    _start(13)
    _unit(103).pos = Vector2i(10,7)
    _call("round",1)
    _call("round",2)
    _check(_call("round",3).result == "defeat","档案焚毁")
    flags = {"roland_promise":true,"father_daughter_rank":"A"}
    _start(13)
    _visit(5,4,4)
    _visit(2,3,4)
    _visit(6,6,3)
    _check(_unit(2).pos != _unit(4).pos,"近路落点避让")
    _unit(5).pos = Ops.DOOR
    _call("round",8)
    var used := {}
    for id in [2,4,5]:
        var pos: Vector2i = _unit(id).pos
        _check(not used.has(pos) and pos.x > 3 and Ops.rows(13,flags)[pos.y][pos.x] != "#","塌陷不困人")
        used[pos] = true
    for stopped in [false,true]:
        flags = {"joined_18":true,"military_expanded":true,"roland_rank":"A","purges_stopped":stopped}
        _start(14)
        var strength: int = _unit(101).str
        _visit(15,4)
        _choose("authorize")
        _check(_unit(101).str == strength - 3,"授权禁术")
        _start(16)
        _choose("B")
        _choose("retain")
        _check(flags.left_02 and flags.roland_departure == ("retire" if stopped else "rebel"),"拒还军权")


# 独立实战从部署开始。各队按地形预算移动，交战伤亡全部取 Combat.resolve。
func _play(level: int) -> void:
    flags = {}
    var outcome := _start(level)
    var rng := RandomNumberGenerator.new()
    rng.seed = 47
    var paths := {
        11:{1:[Vector2i(5,7),Vector2i(17,7)],2:[Vector2i(11,4)],3:[Vector2i(11,10)]},
        12:{1:[Vector2i(5,10),Vector2i(17,7)]},
        13:{1:[Vector2i(5,4),Vector2i(10,7),Vector2i(13,4),Vector2i(13,10),Vector2i(16,7)],2:[Ops.EXIT]},
        14:{1:[Vector2i(7,4),Vector2i(7,10),Vector2i(11,7),Vector2i(17,7)]},
        15:{41:Ops.TOWERS.duplicate()+[Vector2i(18,7)]},
        16:{1:[Vector2i(15,7)]},
    }
    if level == 16:
        outcome = _call("choice",1,{},"wait")
    var goals: Dictionary = paths[level]
    for turn in range(1,41):
        for team in [0,1]:
            for u: Dictionary in army.duplicate():
                if u.hp <= 0 or u.team != team:
                    continue
                var terrain := Ops.rows(index,flags)
                var plan := AI.choose(u,army,terrain,Board,Combat)
                var goal := Ops.enemy_goal(index,u,flags,turn)
                var path: Array = goals.get(u.id,[])
                # 先占领任务格的同伴在下一轮为领队让路。
                if team == 0 and path.is_empty() and u.pos in goals[army[0].id]:
                    for p: Vector2i in Board.reachable(u,army,terrain):
                        if p not in goals[army[0].id] and p != Ops.DOOR:
                            plan = {"dest":p,"victim":{}}
                            break
                if not path.is_empty():
                    goal = path.front()
                if goal != Board.OUT and (not path.is_empty() or plan.victim.is_empty()):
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
                if path.size() > 1 and path.front() == u.pos:
                    path.pop_front()
                while not outcome.choices.is_empty():
                    outcome = _call("choice",turn,{},outcome.choices[0].id)
                if outcome.result != "":
                    break
            if outcome.result != "":
                break
        if outcome.result == "":
            outcome = _call("round",turn)
        if not outcome.choices.is_empty():
            outcome = _call("choice",turn,{},outcome.choices[0].id)
        if outcome.result != "":
            print("第",level,"章 第",turn,"轮 ",outcome.result," ",outcome.message)
            break
    _check(outcome.result == "victory","逐轮实战 " + str(goals) + str(flags))
