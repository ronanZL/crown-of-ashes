extends SceneTree

const Ops := preload("res://content/finale/operations.gd")
const Board := preload("res://battle/map/board.gd")
const AI := preload("res://ai/tactics.gd")
const Combat := preload("res://core/combat/combat.gd")
const Growth := preload("res://progression/growth.gd")
const Roster := preload("res://progression/roster.gd")
var checks := 0
var errors := 0
var flags: Dictionary
var ch: int
var army: Array
var maps := []


func _initialize() -> void:
    for route: String in ["A","B","C","S"]:
        flags = {"route":route,"rebels":[3],"remedied":[3],"siblings_a":true}
        for index in range(17,20):
            _start(index,8 if route == "S" else 16)
            _play()
        _check(flags.get("ending") == route and flags.get("finale_complete",false),"终局合流")
    _check(maps.size() == 12,"独立地图")
    _cases()
    print("Finale checks=%d errors=%d" % [checks,errors])
    quit(int(errors > 0))


func _check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        errors += 1
        push_error("%d%s %s" % [ch,flags.route,label])


func _start(index: int, count: int = 16) -> void:
    ch = index
    var party := []
    for id in range(1,count+1):
        var u := Roster.make(id,Vector2i.ZERO)
        while u.level < 27:
            u.level += 1
            Growth._grow(u,47,{})
        party.append(u)
    var copy := party.duplicate(true)
    var data := Ops.chapter(ch,party,flags,Roster.make)
    _check(party == copy and data.lead == 1 and data.army[0].id == 1,"部署隔离")
    _check(data.rows.size() == 15 and data.markers == Ops.markers(ch,flags),"地图")
    _check(data.intro.size() >= 3 and data.outro.size() >= 2 and data.brief.length() <= 16,"剧情")
    if data.rows not in maps:
        maps.append(data.rows)
    for row: String in data.rows:
        _check(row.length() == 20,"宽度")
        for cell: String in row:
            _check(cell in ".f=br#","地形")
    army = data.army
    var occupied := {}
    var ids := {}
    for u: Dictionary in army:
        _check(not occupied.has(u.pos) and not ids.has(u.id),"部署重复")
        _check(data.rows[u.pos.y][u.pos.x] not in "#r","非法站位 %s" % u.pos)
        occupied[u.pos] = true
        ids[u.id] = true
    _call("enter")
    var prior := flags.duplicate(true)
    _call("enter")
    _check(prior == flags,"重复入场")
    _check(_call("round",Ops.Scenes.LIMITS[str(ch)+flags.route]).result == "defeat","超时")
    flags = prior


func _unit(id: int) -> Dictionary:
    for u: Dictionary in army:
        if u.id == id:
            return u
    return {}


func _call(phase: String, turn: int = 1, actor: Dictionary = {}, answer: String = "") -> Dictionary:
    return Ops.event(ch,phase,actor,army,flags,turn,Roster.make,answer)


func _choose(id: String) -> Dictionary:
    var options: Array = _call("choice").choices
    _check(options.size() in range(1,6),"选项数量")
    flags = bytes_to_var(var_to_bytes(flags))
    _check(_call("choice",1,{},"bad").choices == options,"选择读档")
    _check(options.any(func(o: Dictionary) -> bool: return o.id == id),"缺选项 "+id)
    return _call("choice",1,{},id)


func _plan(u: Dictionary, terrain: Array, goal: Vector2i, turn: int) -> Dictionary:
    var plan := AI.choose(u,army,terrain,Board,Combat)
    if u.team == 1:
        goal = Ops.enemy_goal(ch,u,flags,turn)
        if not plan.victim.is_empty():
            return plan
    if goal == Board.OUT:
        if u.team == 0 and (plan.dest in Ops.markers(ch,flags) or (u.id > 6 and plan.victim.is_empty() and not u.has("tower_zone"))):
            return {"dest":u.pos,"victim":{}}
        return plan
    var stops := Board.reachable(u,army,terrain)
    var dest: Vector2i = u.pos
    for pos: Vector2i in Board.path_to(u,goal,army,terrain):
        if pos in stops:
            dest = pos
    if dest == u.pos and dest != goal and not plan.victim.is_empty():
        return plan
    return {"dest":dest,"victim":{}}


# 每回合只指定目标，双方按实际移动力、占位、武器和随机流交战。
func _play() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 47
    var key: String = str(ch)+flags.route
    var paths := {1:Ops.Fields.SITES[key].duplicate()}
    if key == "18S":
        paths = {1:paths[1].slice(0,2),2:paths[1].slice(2,5),3:paths[1].slice(5)}
    if key == "18B":
        paths[1].remove_at(2)
    var result := ""
    for turn in range(1,26):
        for team in [0,1]:
            for u: Dictionary in army.duplicate():
                if u.team != team or u.hp <= 0 or u not in army:
                    continue
                var terrain := Ops.rows(ch,flags)
                var path: Array = paths.get(u.id,[])
                var goal := Board.OUT
                if not path.is_empty():
                    goal = Ops.Fields.pos(path.front())
                var plan := _plan(u,terrain,goal,turn)
                _check(plan.dest in Board.reachable(u,army,terrain),"合法落点")
                u.pos = plan.dest
                if not plan.victim.is_empty():
                    var hits := Combat.resolve(u,plan.victim,terrain,rng)
                    _check(not hits.is_empty(),"攻击合法")
                    for hit: Dictionary in hits:
                        _unit(hit.target).hp -= hit.damage
                var outcome := _call("action",turn,u)
                if not outcome.choices.is_empty():
                    var answers := {"command":"keep","friends":"spare","surrender":"exile",
                        "release":"renounce","rebuild":"share"}
                    outcome = _choose(answers.get(flags.operation_pending,"wait"))
                if not path.is_empty() and flags.get(path.front()[3],false) and path.size() > 1:
                    path.pop_front()
                result = outcome.result
                if result != "":
                    break
            if result != "":
                break
        if result == "":
            result = _call("round",turn).result
        if result != "":
            print(key," T",turn," ",result)
            break
    match key:
        "19A":
            _check(flags.get("emperor_defeated",false) and flags.get("magic_tax",false),"帝国结局")
        "18B":
            _check(flags.get("friends_returned") == [3] and flags.get("friends_escaped") == [2],"旧友放行")
        "19B":
            _check(flags.get("lisette_fate") == "exile" and flags.get("political_repression",false),"流放仍压制")
        "19C":
            _check(flags.get("contract_broken",false) and flags.get("towers_shutdown",false),"停塔解约")
        "19S":
            _check(flags.get("balance_rebuilt",false) and flags.get("towers_synced",false),"共担生效")
    _check(result == "victory","实战 "+str(paths)+" "+str(flags))
    if result != "victory":
        for u: Dictionary in army:
            if u.hp > 0:
                print(u.id," ",u.pos," ",u.hp)
    _check(_call("round",99).result == result,"终态幂等")


# 以下预置局面只测裁定边界，与上面的完整实战分开。
func _visit(x: int, y: int, id: int = 1, turn: int = 1) -> Dictionary:
    var actor := _unit(id)
    actor.pos = Vector2i(x,y)
    return _call("action",turn,actor)


func _cases() -> void:
    for route: String in ["A","B","C","S"]:
        for index in range(17,20):
            flags = {"route":route}
            _start(index)
            _unit(1).hp = 0
            _check(_call("action").result == "defeat","王子倒下优先")
    flags = {"route":"A"}
    _start(18)
    _visit(7,11)
    _check(Ops.rows(18,flags)[7][12] == "#","单闸")
    _visit(10,3)
    _check(Ops.rows(18,flags)[7][12] == "b" and _visit(17,7).result == "","吊桥和守将")
    flags = {"route":"C"}
    _start(19)
    _unit(120).hp = 0
    _check(_visit(17,7).result == "","击败教皇仍需解印")
    _rebellion()
    _headquarters()
    _frozen()
    _relay()
    _core()


func _rebellion() -> void:
    flags = {"route":"B","dead_02":true,"dead_18":true}
    _start(17,20)
    _check(_unit(2).is_empty() and _unit(18).is_empty(),"死亡缺席")
    _visit(6,7)
    _choose("keep")
    _check(flags.resistance_leader == "council" and not flags.has("rebels"),"地方代表接任")
    _start(18)
    _check(_unit(2).is_empty() and not _unit(120).is_empty(),"地方守备")
    _visit(11,11)
    _check(_visit(17,7).result == "victory","无人叛离")
    flags = {"route":"B","roland_support_a":true,"purge_stopped":true}
    _start(17)
    _visit(6,7)
    _choose("keep")
    _check(flags.retired_02 and _unit(2).is_empty(),"罗兰隐退")
    flags = {"route":"B","rebels":[2,3,4,5],"dead_04":true,"permanent_break":[2],"remedied":[2,3]}
    _start(18)
    _check(_unit(2).team == 1 and _unit(2).level == 27 and _unit(4).is_empty(),"冻结培养，阵亡不转敌")
    _check(_visit(6,7).choices.is_empty(),"喊话不足")
    _visit(11,11)
    _choose("spare")
    _check(flags.friends_escaped == [2,5] and flags.friends_returned == [3],"补救与永久决裂")
    _start(19)
    _check(_unit(2).is_empty() and _unit(3).team == 0 and _unit(3).level == 27,"恢复原队员")
    flags = {"route":"B","rebels":[3]}
    _start(18)
    _visit(6,7)
    _visit(10,3)
    _choose("fight")
    _check(_visit(17,7).result == "","旧友仍在抵抗")
    _unit(3).hp = 0
    _check(_visit(17,7).result == "victory" and flags.friends_fallen == [3],"旧友战败")


func _frozen() -> void:
    var old := Roster.make(22,Vector2i.ZERO)
    old.xp = 73
    old.durability = 4
    flags = {"route":"B","route9":"A","rebels":[22,23],"remedied":[22],"frozen_allies":{22:old}}
    _start(18)
    _check(_unit(22).team == 1 and _unit(23).is_empty(),"九章互斥")
    _visit(6,7)
    _visit(10,3)
    _choose("spare")
    _start(19)
    _check(_unit(22).team == 0 and _unit(22).xp == 73 and _unit(22).durability == 4,"冻结数据恢复")
    _check(old.pos == Vector2i.ZERO,"冻结数据无别名")


func _headquarters() -> void:
    flags = {"route":"B","siblings_a":true}
    _start(19,20)
    _check(_unit(18).is_empty(),"王妹不在我方")
    _visit(17,7)
    _choose("wait")
    _check(not flags.has("dead_18") and not flags.has("result_19"),"取消强攻")
    _visit(4,7)
    _visit(6,3)
    _visit(6,11)
    _visit(12,3)
    _visit(17,7)
    _check(_choose("prison").result == "victory" and flags.lisette_fate == "prison" and flags.history_rewritten,"信使停火")
    for lost: bool in [false,true]:
        flags = {"route":"B","dead_18":lost}
        _start(19)
        _visit(17,7)
        _check(_choose("storm").result == "victory" and flags.dead_18,"强攻")
        _check(flags.has("lisette_fate") != lost,"已死者不重复出场")


func _relay() -> void:
    flags = {"route":"S"}
    _start(18,8)
    var sizes := [0,0,0]
    var helpers := 0
    for u: Dictionary in army:
        if u.team == 0:
            sizes[u.tower_zone] += 1
            helpers += int(u.get("temporary",false))
    _check(sizes == [4,4,4] and helpers == 4,"八人补至十二人")
    _check(Board.path_to(_unit(1),Vector2i(6,7),[],Ops.rows(18,flags)).is_empty(),"不可跨区")
    _unit(1).hp -= 15
    _unit(2).hp -= 15
    _visit(5,2)
    _visit(5,2)
    _check(_unit(1).hp == _unit(1).max_hp-3 and _unit(2).hp == _unit(2).max_hp-15,"药站分区限次")
    _visit(7,1)
    _check(not flags.has("tower_1"),"守护先行")
    _visit(7,13,3)
    _visit(15,13,3)
    _visit(7,1)
    _check(Ops.rows(18,flags)[7][9] == "#","中区屏障")
    _visit(16,1)
    _check(Ops.rows(18,flags)[7][9] == "=","北队开门")
    _visit(6,7,2)
    _visit(11,7,2)
    _visit(17,7,2)
    _check(_call("round",1).result == "","须守一轮")
    _visit(7,1,101,2)
    _check(not flags.has("sync_turn") and not flags.tower_1,"失守取消同步")
    _visit(8,0,101,2)
    _visit(7,1,1,2)
    _check(_call("round",2).result == "" and _call("round",3).result == "victory","重新计时")
    flags = {"route":"S"}
    _start(18,20)
    for u: Dictionary in army:
        if u.team == 0 and u.tower_zone == 1:
            u.hp = 0
    _check(_call("action").result == "defeat","战区失守")


func _core() -> void:
    flags = {"route":"S"}
    _start(19)
    _check(_visit(12,7).choices.is_empty() and Ops.rows(19,flags)[7][14] == "#","核心封锁")
    _visit(6,3)
    _visit(7,11)
    _visit(12,7)
    _choose("wait")
    _check(not flags.has("royal_release"),"撤权可取消")
    _visit(12,7)
    _choose("renounce")
    _check(Ops.rows(19,flags)[7][14] == "=" and _visit(17,7).choices.is_empty(),"核心未击破")
    _unit(120).hp = 0
    _visit(17,7)
    _check(_choose("share").result == "victory" and flags.disaster_shared and flags.balance_rebuilt,"改造天衡")
