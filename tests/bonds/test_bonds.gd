extends SceneTree

const Bonds = preload("res://skills/bonds.gd")
const Arts = preload("res://skills/arts.gd")
const Trial = preload("res://core/contracts/trial.gd")
const IDS := "1-3 1-10 1-16 1-19 1-21 3-32 3-21 10-19 10-11 16-17 11-16 7-19 21-31 4-5 4-8 5-31 5-17 6-33 6-15 7-13 8-34 8-23 9-28 9-22 11-17 12-13 12-32 14-33 14-15 15-34 22-28 23-24 23-33 24-28 1-2 1-18 2-3 2-20 2-27 3-31 4-6 4-12 5-19 5-30 6-9 7-8 7-34 8-29 9-11 10-15 10-18 12-20 13-20 13-18 14-32 14-27 15-31 16-23 16-33 17-18 17-29 19-26 20-24 21-25 21-30 22-25 22-30 23-29 25-30 26-29 26-28 27-32 27-30 28-34 32-33 1-25 24-25 1-12 1-20 1-23 1-24 2-6 2-18 2-25 3-13 3-18 4-9 4-29 4-33 5-11 5-22 6-22 6-24 7-12 7-29 8-28 9-10 10-28 11-24 12-18 13-24 13-31 14-17 11-14 15-21 16-22 17-26 18-19 19-29 20-30 21-22 23-25 24-33 26-30 26-34 27-33 28-29 31-32"
const ROWS := [".....",".....","....."]
var checks := 0
var failures := 0
var rng := RandomNumberGenerator.new()


func _init() -> void:
    rng.seed = 281
    _all_pairs()
    _locks()
    _growth()
    _assist()
    _guard()
    _cover()
    print("bonds: %d checks, %d failures" % [checks, failures])
    quit(int(failures != 0))


func check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error(label)


func fresh() -> Dictionary:
    var camp := {}
    var members := {}
    for i in range(1,35):
        members[i] = {}
    Bonds.prepare(camp,members,2)
    Bonds.begin(camp,"map1")
    return camp


func advance(camp: Dictionary, a: int, b: int) -> void:
    for i in 11:
        Bonds.award(camp,a,b,"story",str(i),20)
    for i in range(Bonds.info(camp,a,b).level,3):
        check(Bonds.choose(camp,b,a,"read").ok, "阅读 " + Bonds.key(a,b))


func _all_pairs() -> void:
    var all := fresh()
    var known := {}
    Bonds.prepare(known,{1:{},2:{},25:{"temporary":true}},2)
    check(Bonds.list(known).size() == 1 and Bonds.info(known,1,25).is_empty(),"隐藏未登场")
    check(Bonds.list(all).size() == 118 and Bonds.list(all,0,true).size() == 561,"全表与默契")
    var ids := IDS.split(" ")
    var lines := {}
    var duos := 0
    for i in ids.size():
        var k := ids[i]
        var a := int(k.get_slice("-",0))
        var b := int(k.get_slice("-",1))
        var camp := fresh()
        var v := Bonds.info(camp,b,a)
        var kind := "love" if i < 34 else ("star" if i < 75 else ("special" if i < 77 else "story"))
        check(v.type == kind and v.key == k and v.title != "", "组合 " + k)
        if not v.duo.is_empty():
            duos += 1
        if kind == "special":
            Bonds.award(camp,a,b,"story","prologue",20)
            Bonds.award(camp,a,b,"story","prologue2",20)
            check(not Bonds.choose(camp,a,b,"read").ok,"不能赠礼绕过")
            for flag: String in ["truce","investigation","trial"]:
                Bonds.milestone(camp,flag)
        advance(camp,a,b)
        check(Bonds.info(camp,a,b).rank == "A","A " + k)
        var script := Bonds.replay(camp,b,a)
        check(script.size() == 3 and not lines.has(script[0]),"三幕对白 " + k)
        for scene: String in script:
            check(scene.contains(v.names[0]+"：") and scene.contains(v.names[1]+"："),k+" 双方发言")
        lines[script[0]] = true
        if kind == "story":
            check(not Bonds.choose(camp,a,b,"star").ok and Bonds.info(camp,a,b).choices.is_empty(),"普通封顶")
            continue
        if kind == "special":
            check(not Bonds.choose(camp,a,b,"star").ok,"终段门槛")
            Bonds.milestone(camp,"enemy_sword" if a == 1 else "reconciled")
        if kind == "love":
            var romantic := camp.duplicate(true)
            check(not Bonds.choose(romantic,a,b,"accept").ok,"不能直接锁定")
            for action: String in ["court","ask","later","ask","accept"]:
                check(Bonds.choose(romantic,b,a,action).ok,k + action)
            check(Bonds.info(romantic,a,b).rank == "S","双向S")
            check(Bonds.choose(camp,a,b,"friend").ok,"纯友情")
        check(Bonds.choose(camp,a,b,"star").ok and Bonds.info(camp,b,a).rank == "A★","非恋爱终段 " + k)
        check(not Bonds.choose(camp,a,b,"court").ok,"终段不回退")
    check(duos == 20,"协同战技图鉴")


func _locks() -> void:
    var camp := fresh()
    for id in [3,10,16]:
        advance(camp,1,id)
        Bonds.choose(camp,1,id,"court")
        Bonds.choose(camp,1,id,"ask")
    check(Bonds.choose(camp,1,16,"decline").ok and Bonds.choose(camp,16,1,"cancel").ok,"撤回拒绝")
    check(Bonds.choose(camp,1,16,"decline").ok and Bonds.choose(camp,16,1,"reject").ok,"二次拒绝")
    check(Bonds.info(camp,1,16).points == 220 and not Bonds.choose(camp,1,16,"court").ok,"保点关闭")
    check(Bonds.choose(camp,1,3,"accept").ok and not Bonds.choose(camp,10,1,"accept").ok,"双方唯一")
    check(Bonds.info(camp,1,3).token == "白蔷薇银戒","不可交易信物")
    check(Bonds.choose(camp,1,10,"star").ok and Bonds.choose(camp,1,16,"star").ok,"友情继续")
    advance(camp,1,2)
    check(not Bonds.choose(camp,2,1,"star").ok,"至交上限")
    var before := camp.duplicate(true)
    Bonds.set_state(camp,3,"away")
    check(not Bonds.info(camp,1,3).active and Bonds.mourn(camp,1,3) == "","离队不悼念")
    Bonds.set_state(camp,3,"here")
    check(before == camp,"临时离队恢复")
    Bonds.set_state(camp,3,"dead")
    check(not Bonds.set_state(camp,3,"here") and Bonds.award(camp,3,1,"meal","late") == 0,"死亡冻结")
    check(Bonds.mourn(camp,1,3) != "" and Bonds.mourn(camp,1,3) == "","一次悼念")
    check(Bonds.info(camp,1,21).s_free == 0 and Bonds.info(camp,1,3).rank == "S","死亡仍占名额")
    var restored: Dictionary = JSON.parse_string(JSON.stringify(before))
    Bonds.prepare(restored,{},14)
    check(Bonds.info(restored,1,3).active and Bonds.replay(restored,1,3) == Bonds.replay(before,1,3),"纯值存读")
    camp = fresh()
    Bonds.single(camp,true)
    advance(camp,1,3)
    check(not Bonds.choose(camp,1,3,"court").ok and Bonds.choose(camp,1,3,"star").ok,"单身路线")


func _growth() -> void:
    var camp := {}
    Bonds.prepare(camp,{1:{},2:{},3:{}},0)
    Bonds.prepare(camp,{1:{},4:{}},5)
    Bonds.prepare(camp,{19:{}},14)
    Bonds.begin(camp,"A")
    check(Bonds.info(camp,2,3).points == 80 and Bonds.info(camp,1,2).points == 30,"初始")
    check(Bonds.award(camp,1,4,"heal","0",0) == 0,"无效治疗")
    check(Bonds.award(camp,1,4,"near","1") == 2 and Bonds.award(camp,4,1,"close","1") == 0,"距离取一")
    check(Bonds.award(camp,4,1,"near","2") == 3,"按来源累计取整")
    for i in 12:
        Bonds.award(camp,4,1,"cover",str(i))
    check(Bonds.info(camp,4,1).earned == 18,"追赶上限")
    Bonds.begin(camp,"A")
    check(Bonds.award(camp,4,1,"attack","9") == 0,"读档不重置")
    Bonds.begin(camp,"B")
    check(Bonds.award(camp,4,1,"rescue","1") == 3 and Bonds.award(camp,4,1,"rescue","2") == 0,"往返防刷")
    Bonds.award(camp,4,1,"story","first",20)
    check(Bonds.info(camp,1,4).rank == "C","普通默契自动提升")
    Bonds.award(camp,4,1,"conflict","bad",30)
    check(Bonds.info(camp,1,4).rank == "C","扣点不遗忘")
    check(Bonds.award(camp,19,1,"memory","2") == 0,"先后顺序")
    check(Bonds.award(camp,19,1,"memory","1") == 20 and Bonds.award(camp,19,2,"memory","2") == 0,"限定伙伴")
    check(Bonds.award(camp,19,1,"memory","2") == 20 and Bonds.award(camp,19,1,"train","a") == 10,"回忆与追赶")
    var army := [unit(1,1),unit(19,2)]
    Bonds.round_end(camp,army,2,true)
    Bonds.round_end(camp,army,2,true)
    check(Bonds.info(camp,1,19).points == 60,"相邻与通关不重复")


func unit(id: int, x: int, y: int = 1) -> Dictionary:
    var u: Dictionary = Trial.roster()[0]
    u.merge({"id":id,"name":Bonds.Book.NAMES[id] if id < 35 else "卫兵","team":int(id > 100),
        "pos":Vector2i(x,y),"hp":60,"max_hp":100,"str":20,"mt":6,"def":6,"skl":0,"luck":0,
        "spd":10,"crit":0,"hit":200,"arts":{"equipped":[]},"durability":4},true)
    return u


func setup(camp: Dictionary, army: Array) -> void:
    Arts.prepare(army,4)
    Bonds.bind(camp,army)


func commit(camp: Dictionary, army: Array, events: Array) -> void:
    for e: Dictionary in events:
        for u: Dictionary in army:
            if u.id == e.target:
                u.hp -= e.damage
    Arts.commit(army,events)
    Bonds.record(camp,events,1)


func _assist() -> void:
    var camp := fresh()
    var a := unit(1,1)
    var b := unit(3,3)
    var c := unit(10,2,0)
    var d := unit(101,2)
    var army := [a,b,c,d]
    advance(camp,1,3)
    advance(camp,1,10)
    Bonds.choose(camp,1,3,"friend")
    Bonds.choose(camp,1,3,"star")
    setup(camp,army)
    var p := Arts.preview(a,d,ROWS,army)
    check(p.assist.source == 3 and p.assist.damage == 10,"终段半伤")
    check(not Bonds.configure(camp,a,[3,3],"normal",true),"拒绝重复指定")
    check(Bonds.configure(camp,a,[10],"normal",true) and Bonds.tactics(a).priority == [10],"配置支援")
    p = Arts.preview(a,d,ROWS,army)
    check(p.assist.source == 10 and p.assist.damage == 8,"优先伙伴")
    a.battle.helper_id = 3
    var events := Arts.resolve(a,d,ROWS,army,rng)
    check(events[1].source == 3 and events[1].partner == 1,"手选伙伴")
    commit(camp,army,events)
    Bonds.record(camp,events,1)
    check(Bonds.info(camp,1,3).earned == 4 and b.durability == 3,"协同与共同目标")
    Bonds.set_state(camp,10,"enemy")
    setup(camp,army)
    check(not Arts.preview(a,d,ROWS,army).has("assist"),"离队停用与次数")
    Arts.reset_phase(army,0)
    b.arts.reserve = 3
    check(not Arts.preview(a,d,ROWS,army).has("assist"),"保留资源")
    b.arts.reserve = 0
    b.hp = 0
    check(not Arts.preview(a,d,ROWS,army).has("assist"),"阵亡无法加入")
    var v := unit(5,0)
    var w := unit(7,1,0)
    var z := unit(4,1,2)
    a.battle.bonds = {"5":3,"7":3,"4":2}
    var mods := Bonds.aura(a,[z,w,v],[])
    check(mods.hit == 20 and not mods.has("atk"),"只取两人与命中封顶")
    a.arts.priority = [4]
    check(Bonds.aura(a,[z,w,v],[]).atk == 1,"指定替换")
    a.battle.bonds = {"4":-3}
    check(Bonds.aura(a,[z],[]).avoid == 5,"普通默契")


func _guard() -> void:
    var camp := fresh()
    var a := unit(101,1)
    var d := unit(2,2)
    var b := unit(3,3)
    var army := [a,d,b]
    setup(camp,army)
    a.str = 15
    a.crit = 100
    var p := Arts.preview(a,d,ROWS,army)
    check(p.branches[0].normal.damage == 15 and p.branches[0].critical.damage == 38,"暴击才触发协防")
    var events := Arts.resolve(a,d,ROWS,army,rng)
    check(events[0].guard_id == 3 and events[0].damage == 38,"暴击协防")
    commit(camp,army,events)
    check(b.hp == 60 and b.battle.assisted and Bonds.info(camp,2,3).points == 82,"协防不分摊")
    b.max_range = 2
    check(not Arts.preview(d,a,ROWS,army).has("assist"),"攻防共用")
    Arts.reset_phase(army,0)
    check(Arts.preview(d,a,ROWS,army).has("assist"),"同一站位刷新后可协攻")
    b.arts.guard = "off"
    a.crit = 0
    d.hp = 15
    check(not Arts.preview(a,d,ROWS,army).steps[0].has("guard_id"),"禁止保护")
    b.arts.guard = "lethal"
    check(Arts.preview(a,d,ROWS,army).defender.remaining_hp == 3,"致命保护")
    d.hp = 60
    b.arts.guard = "active"
    a.spd = 15
    p = Arts.preview(a,d,ROWS,army)
    check(p.steps[0].damage == 12 and not p.steps[2].has("guard_id"),"只护一击")
    d.def = 100
    check(not Arts.preview(a,d,ROWS,army).steps[0].has("guard_id"),"零伤不耗")
    d.def = 6
    a.spd = 10
    d.arts.equipped = ["shelter"]
    d.hp = 100
    check(Arts.preview(a,d,ROWS,army).steps[0].damage == 8,"乘算末尾取整")
    var friend := unit(1,2,0)
    army.append(friend)
    advance(camp,1,2)
    Bonds.choose(camp,1,2,"star")
    setup(camp,army)
    d.hp = 13
    d.arts.priority = [3]
    a.str = 16
    check(Arts.preview(a,d,ROWS,army).steps[0].guard_id == 1,"救命优先于指定")


func _cover() -> void:
    var camp := fresh()
    var a := unit(101,1)
    var d := unit(6,2)
    var b := unit(2,3)
    var army := [a,d,b]
    d.hp = 29
    b.level = 35
    b.def = 16
    b.hp = 5
    a.spd = 14
    setup(camp,army)
    var snap := [camp,army,rng.state].duplicate(true)
    var p := Arts.preview(a,d,ROWS,army)
    check(snap == [camp,army,rng.state],"预测无写入")
    var events := Arts.resolve(a,d,ROWS,army,rng)
    check(events == p.steps and events[0].target == 2 and events[0].covered == 6 and events[0].damage == 5,"真实代承者与死亡")
    check(events[2].target == 6 and events[2].damage == 24,"第二击不重复代承且守护失效")
    commit(camp,army,events)
    check(b.hp == 0 and b.battle.covered and not b.battle.get("assisted",false) and Bonds.info(camp,2,6).earned == 5,"代承不耗协同")
    var after := [camp,army,rng.state].duplicate(true)
    camp = snap[0]
    army = snap[1]
    rng.state = snap[2]
    events = Arts.resolve(army[0],army[1],ROWS,army,rng)
    commit(camp,army,events)
    check([camp,army,rng.state] == after,"回溯重演一致")
    b = unit(2,3)
    b.level = 35
    b.arts.awakened = true
    b.hp = 10
    a.spd = 10
    d.hp = 29
    army = [a,d,b]
    setup(camp,army)
    events = Arts.resolve(a,d,ROWS,army,rng)
    commit(camp,army,events)
    check(b.hp == 1 and b.battle.saved and d.hp == 29,"觉醒保命")
    Arts.reset_phase(army,0)
    check(not Arts.preview(a,d,ROWS,army).steps[0].has("save_id"),"保命每战一次")
    b.hp = 60
    b.def = 16
    check(Arts.preview(a,d,ROWS,army).steps[0].damage == 7,"按代承者防御与三成减伤")
    b.spd = 200
    events = Arts.resolve(a,d,ROWS,army,rng)
    check(events[0].target == 2 and not events[0].hit,"按代承者回避")
    Bonds.set_state(camp,2,"away")
    Bonds.bind(camp,army)
    check(Arts.preview(a,d,ROWS,army).steps[0].target == 6,"离队无法代承")
    var elena := unit(3,3)
    elena.arts.awakened = true
    elena.arts.guard = "off"
    d = unit(1,2)
    d.hp = 10
    army = [a,d,elena]
    advance(camp,1,3)
    setup(camp,army)
    events = Arts.resolve(a,d,ROWS,army,rng)
    commit(camp,army,events)
    check(d.hp == 1 and elena.battle.saved and not events[0].has("guard_id"),"艾琳娜独立保命")
