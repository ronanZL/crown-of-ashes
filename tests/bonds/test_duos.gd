extends SceneTree

const Trial = preload("res://core/contracts/trial.gd")
const Arts = preload("res://skills/arts.gd")
const Bonds = preload("res://skills/bonds.gd")
const Duos = preload("res://skills/duos.gd")
var checks := 0
var failures := 0
var rng := RandomNumberGenerator.new()


func check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error(label)


func unit(id: int, x: int,y: int = 1) -> Dictionary:
    var u: Dictionary = Trial.roster()[0]
    u.merge({"id":id,"name":str(id),"team":int(id > 100),"pos":Vector2i(x,y),"max_hp":120,
        "hp":100,"str":20,"mag":28,"mt":6,"hit":200,"skl":0,"spd":15 if id < 100 else 5,
        "def":8,"res":10,"luck":0,"crit":0,"durability":6,"arts":{"equipped":[]},"battle":{}},true)
    if id in [7,8,19,28,34]:
        u.kind = "magic"
        u.battle.spell_uses = 5
    if id == 26:
        u.kind = "dragon"
        u.battle.energy = 3
    return u


func pay(army: Array,events: Array,rows: Array) -> void:
    for e: Dictionary in events:
        for u: Dictionary in army:
            if u.id == e.target:
                u.hp -= e.damage
    Duos.commit(army,events,rows)


func _init() -> void:
    rng.seed = 863
    check(Bonds.Book.DUOS.size() == 20,"双人战技数量")
    for k: String in Bonds.Book.DUOS:
        one(k)
    interruption()
    print("duos: %d checks, %d failures" % [checks,failures])
    quit(int(failures > 0))


func one(k: String) -> void:
    var rows := ["......","......","......"]
    var camp := {}
    var a := unit(int(k.get_slice("-",0)),1)
    var b := unit(int(k.get_slice("-",1)),3)
    var d := unit(101,2)
    var v := unit(102,2,0)
    var ally := unit(51,1,0)
    var far := unit(52,5,0)
    var army := [a,b,d,v,ally,far]
    b.acted = true
    ally.battle.ailments = ["blind","slow"]
    ally.battle.move_limit = 0
    var target := a if k in Duos.SELF else d
    Bonds.prepare(camp,{a.id:a,b.id:b},5)
    Bonds.begin(camp,k)
    Arts.prepare(army,12)
    Bonds.bind(camp,army)
    var seed_before := rng.state
    check(Duos.resolve(a,b,target,rows,army,camp,rng).is_empty() and rng.state == seed_before,k+" 未解锁")
    for i in 11:
        Bonds.award(camp,a.id,b.id,"story",str(i),20)
    for flag: String in ["truce","investigation","trial","enemy_sword","reconciled"]:
        Bonds.milestone(camp,flag)
    for i in range(Bonds.info(camp,a.id,b.id).level,3):
        Bonds.choose(camp,a.id,b.id,"read")
    if k in Bonds.GATES:
        check(Duos.preview(a,b,target,rows,army,camp).is_empty(),k+" 特殊终段限制")
        Bonds.choose(camp,a.id,b.id,"star")
    if k in ["26-29","28-34"]:
        check(Duos.preview(a,b,target,rows,army,camp).is_empty(),k+" 任务限制")
        Bonds.milestone(camp,"memory_restored" if k == "26-29" else "hospital")
    if k == "21-25":
        check(Duos.preview(a,b,target,rows,army,camp).is_empty(),"龙骑飞行")
        a.flying = true
        b.flying = true
    if k == "4-6":
        d.armored = true
        d.building = true
    Bonds.bind(camp,army)
    check(Duos.options(a,army,camp)[0].reason == "",k+" 入口")
    b.battle.assisted = true
    check(Duos.preview(a,b,target,rows,army,camp).is_empty(),k+" 次数")
    b.battle.assisted = false
    b.hp = 0
    check(Duos.preview(a,b,target,rows,army,camp).is_empty(),k+" 生存")
    b.hp = 100
    var original := b.duplicate(true)
    b.durability = 1
    b.battle.spell_uses = 1
    check(Duos.preview(a,b,target,rows,army,camp).is_empty(),k+" 费用")
    b.merge(original,true)
    if k in Duos.LINK:
        b.min_range = 2
        check(Duos.preview(a,b,target,rows,army,camp).is_empty(),k+" 伙伴射程")
        b.min_range = 1
    if k == "1-19":
        rows[1] = "..b..."
        check(Duos.preview(a,b,target,rows,army,camp).is_empty(),"桥面不可变森林")
        rows[1] = "......"
    var snapshot := [army,camp,rows,rng.state].duplicate(true)
    var p := Duos.preview(a,b,target,rows,army,camp)
    check(not p.is_empty() and snapshot == [army,camp,rows,rng.state],k+" 预测纯净")
    if p.is_empty():
        return
    var events := Duos.resolve(a,b,target,rows,army,camp,rng)
    check(events == p.steps and army == snapshot[0],k+" 推演一致")
    if k in Duos.LINK:
        var slot := 2 if k == "14-32" else 1
        check(events[slot].source == b.id and events[slot+1].source == d.id,k+" 联击先于反击")
    elif k not in Duos.SELF:
        check(events[1].source == d.id and p.attacker.count == 1,k+" 禁追击与普通协攻")
    pay(army,events,rows)
    Bonds.record(camp,events,1)
    check(Bonds.info(camp,a.id,b.id).earned >= 2,k+" 支援进展")
    for member: Dictionary in army:
        check(p.remaining[member.id] == member.hp,k+" 战后生命")
    check(a.acted and b.battle.assisted and b.acted,k+" 行动")
    for u: Dictionary in [a,b]:
        if u.kind == "magic":
            check(u.battle.spell_uses == 3 and u.durability == 6,k+" 法术")
        elif u.kind == "dragon":
            check(u.battle.energy == 2,k+" 龙能")
        else:
            check(u.durability == 4,k+" 耐久")
    var after := [army,rows].duplicate(true)
    Duos.commit(army,events,rows)
    check(after == [army,rows],k+" 重复提交")
    match k:
        "1-3": check(a.battle.duo_bonus.def == 3 and b.battle.duo_bonus.res == 3,k)
        "1-21": check(events[0].damage == 24 and "broken" in d.battle.ailments,k)
        "1-10": check(ally.hp == 110 and a.hp == 116-events[1].damage and far.hp == 100,k)
        "1-19": check(rows[1] == "..f...",k)
        "1-16": check(Duos.movement(d) == 0 and events[0].damage == 23,k)
        "2-3": check(a.battle.duo_bonus.reduce == 30 and b.battle.duo_bonus.reduce == 30,k)
        "13-20": check(ally.battle.duo_bonus.reduce == 25 and not far.battle.has("duo_bonus"),k)
        "4-6": check(events[0].damage == 42,k)
        "14-32": check(events[0].damage == 12 and events[1].damage == 12 and events[2].damage == 20,k)
        "7-8": check(events[0].damage == 29 and v.hp == 83,k)
        "10-18": check(ally.hp == 115 and b.hp == 120 and not ally.battle.has("ailments") and Duos.movement(ally) == ally.mov,k)
        "5-30": check(Duos.movement(d) == 1 and Duos.movement(v) == 1,k)
        "27-32": check(events[0].damage == 24 and p.attacker.hit == 100,k)
        "8-29": check(events[0].damage == 36,k)
        "1-18": check(not ally.battle.has("ailments") and ally.battle.duo_bonus.res == 6,k)
        "24-25": check(events[0].damage == 22 and events[1].damage == 21,k)
        "1-25": check("weak" in d.battle.ailments and "weak" in v.battle.ailments,k)
        "21-25": check(events[0].damage == 23 and events[1].damage == 20,k)
        "26-29": check(events[0].damage == 32,k)
        "28-34": check(v.hp == 84 and "curse" in v.battle.ailments and "curse" in d.battle.ailments,k)
        _: check(false,k)
    Arts.reset_phase(army,0)
    a.acted = false
    b.acted = false
    check(not a.battle.has("duo_bonus") and not d.battle.has("move_limit"),k+" 效果时限")
    check(Duos.preview(b,a,b if k in Duos.SELF else d,rows,army,camp).is_empty(),k+" 反向重复")
    var restored: Array = snapshot[0]
    rng.state = snapshot[3]
    var again := Duos.resolve(restored[0],restored[1],restored[0] if k in Duos.SELF else restored[2],
        snapshot[2],restored,snapshot[1],rng)
    pay(restored,again,snapshot[2])
    check(after == [restored,snapshot[2]],k+" 回溯重演")


func interruption() -> void:
    var a := unit(1,1)
    var b := unit(3,3)
    var d := unit(101,2)
    var army := [a,b,d]
    var rows := [".....",".....","....."]
    var camp := {}
    Bonds.prepare(camp,{1:a,3:b},4)
    for i in 6:
        Bonds.award(camp,1,3,"story",str(i),20)
    for i in 2:
        Bonds.choose(camp,1,3,"read")
    Arts.prepare(army,4)
    Bonds.bind(camp,army)
    a.hit = -200
    b.hit = -200
    var miss := Duos.resolve(a,b,d,rows,army,camp,rng)
    check(not miss[0].hit and not miss[1].hit and miss[1].linked and miss.size() == 3,"落空无强化")
    var copy := army.duplicate(true)
    pay(copy,miss,rows)
    check(copy[0].durability == 4 and copy[1].durability == 4,"落空照常付费")
    a.hit = 200
    d.hp = 1
    var early := Duos.resolve(a,b,d,rows,army,camp,rng)
    check(early[0].damage == 1 and early[1].effect and early.size() == 3,"首击致死不再联击")
    a.hp = 1
    d.hp = 50
    d.arts.equipped = ["ambush"]
    var events := Duos.resolve(a,b,d,rows,army,camp,rng)
    pay(army,events,rows)
    check(events.size() == 1 and a.hp == 0 and b.battle.assisted and b.durability == 4,"待伏中断仍付费")
