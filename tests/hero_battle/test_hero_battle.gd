extends SceneTree

const Arts = preload("res://skills/arts.gd")
const Q = preload("res://personal/quests.gd")
const Roster = preload("res://progression/roster.gd")
const Trial = preload("res://core/contracts/trial.gd")
const FIELD := ["......","......","......"]
var rng := RandomNumberGenerator.new()
var checks := 0
var failures := 0


func _init() -> void:
    rng.seed = 84027
    _roster()
    _actual_units()
    _weapons()
    _order()
    _reactions()
    _resources()
    print("hero_battle: %d checks, %d failures" % [checks,failures])
    quit(int(failures > 0))


func check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error(label)


func unit(id: int, x: int) -> Dictionary:
    var u: Dictionary = Trial.roster()[0]
    u.merge({"id":id,"team":int(id >= 100),"level":35,"hp":100,"max_hp":100,"pos":Vector2i(x,1),
        "str":20,"mag":20,"mt":10,"kind":"sword","def":10,"res":10,"wt":5,"con":10,"spd":10,
        "hit":150,"crit":0,"luck":0,"skl":0,"durability":10,"min_range":1,"max_range":1,
        "personal":{},"arts":{"equipped":[]},"battle":{"chapter":16}},true)
    return u


func finish(army: Array, events: Array) -> void:
    for e: Dictionary in events:
        for u: Dictionary in army:
            if u.id == e.target:
                u.hp = maxi(0,u.hp-e.damage)
    Arts.commit(army,events)
    var paid := army.duplicate(true)
    Arts.commit(army,events)
    check(army == paid,"重复提交")


func _roster() -> void:
    for id in range(1,35):
        for level in [1,5,15,25,35]:
            var a := unit(id,1)
            a.level = level
            var d := unit(101,2)
            var army := [a,d]
            Q.Battle.begin(army,"test")
            Q.Battle.phase(army,0,2)
            var snapshot := army.duplicate(true)
            var state := rng.state
            var p := Arts.preview(a,d,FIELD,army)
            check(not p.is_empty() and army == snapshot and state == rng.state,"只读预测 %d" % id)
            var events := Arts.resolve(a,d,FIELD,army,rng)
            check(army == snapshot and events == p.steps,"全中路径 %d" % id)
            finish(army,events)
            check(p.attacker.remaining_hp == a.hp and p.defender.remaining_hp == d.hp,"生命 %d" % id)
            var end := rng.state
            rng.state = state
            var replay := Arts.resolve(snapshot[0],snapshot[1],FIELD,snapshot,rng)
            finish(snapshot,replay)
            check(events == replay and snapshot == army and rng.state == end,"回溯 %d" % id)


func _weapons() -> void:
    for id in [14,16,20]:
        var a := unit(id,1)
        a.merge(Q.Gear.item(id,3),true)
        a.personal.tier = 3
        a.skl = 25
        var d := unit(100,4 if id == 16 else 2)
        d.armored = true
        d.luck = 0
        var army := [a,d]
        var opt: Dictionary = Arts.actions(a)[0]
        check(opt.id == "relic" and opt.name == Arts.art_name(a,"relic"),"专武入口")
        var p := Arts.preview(a,d,FIELD,army,"relic")
        check(p.attacker.count == (2 if id == 14 else 1),"段数")
        check(p.attacker.damage == {14:18,16:23,20:70}[id],"威力与特效")
        if id == 14:
            d.hit = 70
            check(Arts.preview(a,d,FIELD,army).defender.hit == 35,"无相回避")
            d.hit = 150
        if id == 16:
            d.pos.x = 3
            check(Arts.preview(a,d,FIELD,army,"relic").is_empty(),"远射不可打两格")
            d.pos.x = 4
        var events := Arts.resolve(a,d,FIELD,army,rng,"relic")
        finish(army,events)
        check(a.durability == 21,"整次扣费")
        a.durability = 3
        var state := rng.state
        check(Arts.resolve(a,d,FIELD,army,rng,"relic").is_empty() and state == rng.state,"耐久不足无掷骰")


func _order() -> void:
    var a := unit(32,1)
    a.spd = 13
    var d := unit(100,2)
    var p := Arts.preview(a,d,FIELD,[a,d])
    check(p.attacker.count == 2 and p.steps[2].damage == 26,"追击门槛与剑倍率")
    a.arts.equipped = ["aim"]
    check(Arts.preview(a,d,FIELD,[a,d],"aim").attacker.count == 1,"主动战技不追击")
    a = unit(33,1)
    a.wt = 9
    p = Arts.preview(a,d,FIELD,[a,d])
    check(p.steps[0].damage == 25,"重型首次增伤与破防")
    a = unit(12,1)
    a.level = 1
    a.hit = 70
    var king := unit(1,0)
    var veteran := unit(30,1)
    veteran.pos.y = 0
    veteran.hp = 40
    p = Arts.preview(a,d,FIELD,[a,d,king,veteran])
    check(p.attacker.damage == 22 and p.attacker.hit == 60 and p.defender.damage == 18,"两光环取高")
    a = unit(100,1)
    d = unit(9,2)
    var army := [a,d]
    Q.Battle.begin(army,"stage")
    Q.Battle.phase(army,1,3)
    finish(army,Arts.resolve(a,d,FIELD,army,rng))
    check(Arts.preview(a,d,FIELD,army).steps[0].damage == 17,"连续承伤")
    Q.Battle.phase(army,1,5)
    check(Arts.preview(a,d,FIELD,army).steps[0].damage == 20,"新敌方阶段")
    d = unit(12,2)
    d.hp = 10
    var roland := unit(2,3)
    roland.personal.awakened = true
    roland.hp = 5
    army = [a,d,roland]
    var events := Arts.resolve(a,d,FIELD,army,rng)
    finish(army,events)
    check(roland.hp == 1 and d.hp == 10 and roland.battle.personal.star_used,"罗兰觉醒")
    var elena := unit(3,3)
    elena.personal.awakened = true
    elena.arts.guard = "off"
    d.battle.bonds = {"3":3}
    army = [a,d,elena]
    finish(army,Arts.resolve(a,d,FIELD,army,rng))
    check(d.hp == 1 and elena.battle.personal.star_used,"高支援致命保护")
    d = unit(12,2)
    var ally := unit(7,3)
    army = [a,d,ally]
    Q.Battle.edit(d).links = [12,7]
    p = Arts.preview(a,d,FIELD,army)
    finish(army,Arts.resolve(a,d,FIELD,army,rng))
    check(d.hp == 86 and ally.hp == 94 and p.remaining[7] == 94,"群星分担")


func _reactions() -> void:
    var a := unit(100,1)
    var d := unit(27,2)
    d.skl = 40
    d.crit = -20
    var army := [a,d]
    var reference := RandomNumberGenerator.new()
    for seed_value in range(50):
        reference.seed = seed_value
        reference.randi_range(0,99)
        reference.randi_range(0,99)
        if reference.randi_range(0,99) < 20:
            rng.seed = seed_value
            break
    for i in 4:
        reference.randi_range(0,99)
    var orig := rng.state
    var p := Arts.preview(a,d,FIELD,army)
    check(orig == rng.state and p.steps[0].parry_chance == 20,"招架预测")
    var events := Arts.resolve(a,d,FIELD,army,rng)
    check(events[0].damage == 10 and events[1].damage == 22 and rng.state == reference.state,"独立招架与破防")
    rng.state = orig
    check(events == Arts.resolve(a,d,FIELD,army,rng),"招架回放")
    d = unit(14,2)
    a.hit = 0
    events = Arts.resolve(a,d,FIELD,[a,d],rng)
    check(not events[0].hit and events[1].damage >= 23,"闪避强化反击")
    a = unit(100,1)
    d = unit(11,2)
    d.luck = 50
    d.hp = 1
    a.hit = 200
    p = Arts.preview(a,d,FIELD,[a,d])
    check(p.steps[0].save_chance == 40 and p.defender.remaining_hp == 0,"幸运概率上限")
    for i in 50:
        events = Arts.resolve(a,d,FIELD,[a,d],rng)
        if events[0].has("save_id"):
            finish([a,d],events)
            break
    check(d.hp == 1 and d.battle.personal.lucky and not Arts.preview(a,d,FIELD,[a,d]).steps[0].has("save_chance"),"幸运每战一次")


func _resources() -> void:
    var a := unit(34,1)
    a.kind = "magic"
    a.element = "dark"
    a.hp = 19
    var d := unit(100,2)
    var army := [a,d]
    var p := Arts.preview(a,d,FIELD,army)
    check(p.attacker.remaining_hp == 2 and p.steps[0].drained == 3,"吸血先于反击")
    finish(army,Arts.resolve(a,d,FIELD,army,rng))
    check(a.hp == 2,"实战吸血")
    a = unit(7,1)
    a.kind = "magic"
    a.battle.spell_uses = 1
    a.basic = true
    army = [a,d]
    Q.Battle.begin(army,"magic")
    Q.Battle.begin(army,"magic")
    check(a.battle.spell_uses == 3,"基础次数不重复")
    a.basic = false
    a.advanced = true
    a.spell = "雷霆"
    finish(army,Arts.resolve(a,d,FIELD,army,rng))
    check(a.battle.spell_uses == 3,"高级首免")
    finish(army,Arts.resolve(a,d,FIELD,army,rng))
    check(a.battle.spell_uses == 2,"再次付费")
    a = unit(8,1)
    a.kind = "magic"
    a.element = "fire"
    a.ordinary = true
    a.spell = "火球"
    a.battle.spell_uses = 2
    var mage := unit(28,0)
    d.hp = 1
    army = [a,d,mage]
    finish(army,Arts.resolve(a,d,FIELD,army,rng))
    check(a.battle.spell_uses == 2 and mage.battle.personal.souls == 1,"火法返还与灵魂")
    a = unit(34,1)
    a.arts.equipped = ["cut"]
    d = unit(100,2)
    army = [a,d]
    Q.Battle.edit(d).immunity = true
    finish(army,Arts.resolve(a,d,FIELD,army,rng,"cut"))
    check(not d.battle.has("ailments") and not Q.Battle.prevent_status(d,true),"银铃抵抗")
    finish(army,Arts.resolve(a,d,FIELD,army,rng,"cut"))
    Arts.reset_phase(army,0)
    check("slow" in d.battle.ailments,"异常延长")
    Arts.reset_phase(army,0)
    check(not d.battle.has("ailments"),"异常到期")


func _actual_units() -> void:
    for id in range(1,35):
        var u := Roster.make(id,Vector2i(1,1))
        u.level = 35
        Q.sync(u,{},16)
        var d := unit(101,1+u.min_range)
        d.max_range = 2
        var army := [u,d]
        Arts.prepare(army,16)
        Q.Battle.begin(army,"roster")
        Q.Battle.phase(army,0,2)
        var before := army.duplicate(true)
        var state := rng.state
        var p := Arts.preview(u,d,FIELD,army)
        check(not p.is_empty() and before == army and rng.state == state,"名册预览 %d" % id)
        var events := Arts.resolve(u,d,FIELD,army,rng)
        var after := rng.state
        finish(army,events)
        rng.state = state
        var replay := Arts.resolve(before[0],before[1],FIELD,before,rng)
        finish(before,replay)
        check(rng.state == after and replay == events and before == army,"名册回溯 %d" % id)
    var a := unit(12,1)
    var target := unit(100,2)
    var ally := unit(7,3)
    a.battle.bonds = {"7":3}
    ally.infinite = true
    var team := [a,target,ally]
    var view := Arts.preview(a,target,FIELD,team)
    check(view.assist.source == 7 and view.steps[1].assist,"无限协攻")
    var queen := unit(25,1)
    queen.personal.awakened = true
    team = [queen,target]
    check(Q.Battle.use(team,25).ok and Arts.preview(queen,target,FIELD,team).defender.count == 0,"震慑禁反击")
    Q.Battle.phase(team,1,3)
    var leader := unit(1,1)
    leader.personal = {"awakened":true,"route":"B"}
    team = [leader,target]
    check(Q.Battle.use(team,1).ok,"绝对命令")
    view = Arts.preview(leader,target,FIELD,team)
    check(view.attacker.damage == 25 and view.defender.damage == 23,"命令攻防")
    var healer := unit(10,0)
    healer.personal.awakened = true
    leader.battle.ailments = ["slow"]
    leader.battle.extended = ["slow"]
    check(Q.Battle.use([leader,healer],10).ok and leader.battle.ailments.is_empty() and
        leader.battle.extended.is_empty(),"净化战技异常与延长")
