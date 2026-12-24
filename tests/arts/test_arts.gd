extends SceneTree

const Arts = preload("res://skills/arts.gd")
const Trial = preload("res://core/contracts/trial.gd")
const FIELD := [".....", ".....", "....."]
var checks := 0
var failures := 0
var rng := RandomNumberGenerator.new()


func _init() -> void:
    rng.seed = 1234
    _catalog()
    _assist()
    _limits()
    _edge_cases()
    print("arts: %d checks, %d failures" % [checks, failures])
    quit(int(failures != 0))


func check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error(label)


func unit(id: int, x: int, y: int = 1) -> Dictionary:
    var u: Dictionary = Trial.roster()[0]
    u.merge({"id":id, "pos":Vector2i(x,y), "team":int(id >= 100), "hp":60, "max_hp":100,
        "str":14, "mag":16, "def":8, "res":6, "mt":6, "hit":70, "skl":0, "luck":0,
        "crit":10, "spd":10, "wt":5, "con":10, "durability":10, "arts":{"equipped":[]}}, true)
    return u


func apply_events(army: Array, events: Array) -> void:
    for e: Dictionary in events:
        for u: Dictionary in army:
            if u.id == e.target:
                u.hp -= e.damage
    Arts.commit(army, events)


func _catalog() -> void:
    var all := Arts.options(unit(1, 1), 4)
    check(all.size() == 64 and Arts.options(unit(1, 1), 2).size() == 36, "两批数量")
    var seen := {}
    for opt: Dictionary in all:
        var id: String = opt.id
        var a := unit(1, 1)
        var d := unit(101, 2)
        var army := [a, d]
        var rows := FIELD.duplicate()
        check(not seen.has(opt.name) and opt.description != "", id + " 名称与说明")
        seen[opt.name] = true
        match id:
            "pierce","anchor": a.kind = "lance"
            "split": a.kind = "axe"
            "snipe","brand": a.kind = "bow"
            "flare","curse","wisdom","veil": a.kind = "magic"
            "fist": a.kind = "fist"
            "armor": d.armored = true
            "brave","ambush","bulwark": a.hp = 50
            "fresh","shelter": a.hp = 100
            "finish": d.hp = 50
            "frost": d.hp = 100
            "far": a.max_range = 2; d.pos.x = 3
            "forest": rows[1] = ".f..."
            "bridge": rows[1] = ".b..."
            "road": rows[1] = ".=..."
            "line","vow","mass":
                var friend := unit(6, 0)
                friend.hp = 50
                army.append(friend)
                if id == "mass":
                    army.append(unit(7, 1, 0))
            "hunt","resist": d.mounted = true
            "balance": a.wt = 13
            "giant": d.max_hp = 120
            "flank": army.append(unit(6, 3))
            "air": a.flying = true
            "sky": d.flying = true
            "pursuit": a.spd = 14
            "brace","haze": d.spd = 14
            "heavy": a.wt = 9
            "snare": army.append(unit(102, 0))
            "expose": rows[1] = "..f.."
            "helm": d.crit = 100; d.hit = 150
        if id == "anchor":
            d.spd = 14
        if id in ["ward","guard","curse","veil"]:
            d.magic = true
        if id == "snipe":
            a.min_range = 2
            a.max_range = 2
            d.pos.x = 4
        Arts.prepare(army, 4)
        if id in ["charge","stride","vigor"]:
            a.battle.moved = 4
        check(Arts.toggle(a, id, 4) == "", id + " 装备")
        var reverse: bool = id in ["ambush","steady","ward","riposte"]
        var src: Dictionary = d if reverse else a
        var dst: Dictionary = a if reverse else d
        var art: String = id if opt.active else ""
        var before := army.duplicate(true)
        var state := rng.state
        var p := Arts.preview(src, dst, rows, army, art)
        check(army == before and rng.state == state and not p.is_empty(), id + " 预测")
        if p.is_empty():
            continue
        var own: Dictionary = p.defender if reverse else p.attacker
        var foe: Dictionary = p.attacker if reverse else p.defender
        var events := Arts.resolve(src, dst, rows, army, rng, art)
        check(army == before, id + " 推演无写入")
        rng.state = state
        check(events == Arts.resolve(src, dst, rows, army, rng, art), id + " 重放")
        match id:
            "aim": check(own.hit == 75, id)
            "pierce": check(own.damage == 16, id)
            "snipe": check(own.hit == 65 and Arts.range_for(a, id) == Vector2i(2,3), id)
            "flare": check(own.damage == 24, id)
            "charge","smash","giant","flank": check(own.damage == 16, id)
            "double": check(own.damage == 7 and own.follow_damage == 7 and p.steps.size() == 3, id)
            "guard": check(foe.damage == 11, id)
            "feint": check(foe.hit == 20, id)
            "gamble": check(own.crit == 45 and own.hit == 35, id)
            "sure": check(own.hit == 100 and own.crit == 0, id)
            "power","riposte": check(own.damage == 14, id)
            "wisdom","veil": check(own.damage == 19, id)
            "focus","far": check(own.hit == 65, id)
            "stride": check(foe.hit == 38, id)
            "brave","snare": check(own.crit == 30, id)
            "fresh","finish","alone","vigor": check(own.damage == 15, id)
            "ambush": check(events[0].source == 1 and events.size() == 2, id)
            "steady","bridge","vow": check(foe.damage == 9, id)
            "ward": check(foe.damage == 12, id)
            "close": check(own.hit == 60 and own.crit == 15, id)
            "forest": check(foe.hit == 15, id)
            "road": check(foe.hit == 46, id)
            "line": check(foe.crit == 0, id)
            "mass": check(foe.damage == 9, id)
            "hunt": check(own.hit == 70, id)
            "light": check(foe.hit == 42, id)
            "balance","expose": check(foe.hit == 50 and own.hit == 50, id)
            "keen": check(own.crit == 20, id)
            "anchor","haze": check(foe.count == 1, id)
            "armor": check(own.damage == 24, id)
            "fist": check(own.count == 2 and own.damage == 10 and own.follow_damage == 10, id)
            "silence": check(foe.count == 0 and events.size() == 1, id)
            "wild": check(own.damage == 19 and foe.damage == 17, id)
            "frost","sky": check(own.crit == 25, id)
            "duel": check(foe.hit == 44, id)
            "air": check(own.hit == 62 and own.damage == 14, id)
            "shelter","bulwark","resist": check(foe.damage == 8, id)
            "pursuit": check(own.follow_damage == 18, id)
            "brace": check(foe.follow_damage == 10, id)
            "helm": check(events[1].damage == 24, id)
            "heavy": check(own.damage == 14, id)
            "split","cut","blind","curse","brand","sap":
                a.hit = 200
                a.crit = 0
                apply_events(army, Arts.resolve(a,d,rows,army,rng,id))
                a.hit = 70
                var q := Arts.preview(a,d,rows,army)
                match id:
                    "split": check(q.attacker.damage == 16, id)
                    "cut": check(q.attacker.count == 2, id)
                    "blind": check(q.defender.hit == 30, id)
                    "curse": check(q.attacker.damage == 21, id)
                    "brand": check(q.attacker.hit == 65, id)
                    "sap": check(q.defender.damage == 9, id)
                Arts.reset_phase(army, 1)
                check(d.battle.has("ailments"), id + " 敌阶段")
                Arts.reset_phase(army, 0)
                check(not d.battle.has("ailments"), id + " 过期")
            _: check(false, "未验证 " + id)
        check(Arts.toggle(a, id, 4) == "" and a.arts.equipped.is_empty(), id + " 卸下")


func _assist() -> void:
    var a := unit(2, 1)
    var d := unit(101, 2)
    var b := unit(3, 3)
    var army := [a,d,b]
    Arts.prepare(army, 2)
    b.acted = true
    for u: Dictionary in army:
        u.hit = 200
        u.crit = 0
    b.crit = 100
    var before := army.duplicate(true)
    var p := Arts.preview(a,d,FIELD,army)
    var events := Arts.resolve(a,d,FIELD,army,rng)
    check(p.steps == events and events.size() == 3 and events[1].source == 3
        and events[1].assist and events[1].damage == 3 and not events[1].crit
        and events[2].source == 101 and p.defender.remaining_hp == 45, "B协攻顺序与预测")
    check(army == before, "协攻推演纯净")
    check(not Arts.preview(a,d,FIELD,army,"",false).has("assist"), "关闭")
    check(Arts.preview(b,d,FIELD,army).assist.source == 2, "双向协攻")
    apply_events(army,events)
    Arts.commit(army,events)
    Arts.prepare(army,2)
    Arts.reset_phase(army,1)
    check(b.durability == 9 and not Arts.preview(a,d,FIELD,army).has("assist"), "仅扣一次，敌阶段不刷新")
    Arts.reset_phase(army,0)
    b.hit = 0
    events = Arts.resolve(a,d,FIELD,army,rng)
    check(not events[1].hit and events[1].assist, "已行动援手未命中")
    apply_events(army,events)
    check(b.durability == 8 and b.battle.assisted, "失手扣费")
    Arts.reset_phase(army,0)
    b.hp = 0
    check(not Arts.preview(a,d,FIELD,army).has("assist"), "已故")
    b.hp = 60
    b.min_range = 2
    b.max_range = 2
    check(not Arts.preview(a,d,FIELD,army).has("assist"), "最小射程")
    b.pos = Vector2i(0,1)
    check(Arts.preview(a,d,FIELD,army).has("assist"), "两格弓")
    b.pos = Vector2i(3,0)
    check(not Arts.preview(a,d,FIELD,army).has("assist"), "超过支援距离")
    b.pos = Vector2i(0,1)
    b.durability = 0
    check(not Arts.preview(a,d,FIELD,army).has("assist"), "缺耐久")
    b.battle.spell_uses = 1
    b.kind = "magic"
    b.hit = 200
    d.hp = 12
    events = Arts.resolve(a,d,FIELD,army,rng)
    check(events.size() == 1 and not events[0].has("cost"), "首击致死不扣协攻")
    d.hp = 16
    events = Arts.resolve(a,d,FIELD,army,rng)
    apply_events(army,events)
    check(events.size() == 2 and d.hp == 0 and b.battle.spell_uses == 0 and b.durability == 0, "魔法协攻致死无反击")


func _limits() -> void:
    var a := unit(1,1)
    var d := unit(101,2)
    var army := [a,d]
    a.erase("arts")
    Arts.prepare(army,2)
    check(Arts.actions(a)[0].id == "aim" and Arts.toggle(a,"double",2) != "", "默认配置与槽数")
    check(Arts.toggle(a,"aim",2) == "" and Arts.toggle(a,"double",2) == "", "更换主动")
    Arts.prepare(army,2)
    check(Arts.actions(a)[0].id == "double" and Arts.toggle(a,"armor",2) != "", "幂等与章节")
    a.spd = 20
    a.hit = 200
    a.crit = 0
    d.hp = 1
    var events := Arts.resolve(a,d,FIELD,army,rng,"double")
    apply_events(army,events)
    check(events.size() == 1 and a.durability == 6, "多段致死中止")
    d.hp = 60
    a.hit = 0
    events = Arts.resolve(a,d,FIELD,army,rng,"double")
    apply_events(army,events)
    check(events.size() == 3 and a.durability == 2 and not events[1].hit, "多段失手一次付费")
    var state := rng.state
    check(Arts.resolve(a,d,FIELD,army,rng,"double").is_empty() and rng.state == state, "非法不掷骰")
    a.arts.equipped = ["aim"]
    check(Arts.preview(a,d,FIELD,army,"aim").attacker.count == 1, "主动不得速度追击")
    a.erase("durability")
    check(Arts.preview(a,d,FIELD,army,"aim").attacker.count == 1, "旧档缺耐久")
    a.kind = "magic"
    a.arts.equipped = ["flare"]
    a.battle.spell_uses = 1
    check(Arts.preview(a,d,FIELD,army,"flare").is_empty(), "施法资源不足")
    check(Arts.preview(a,d,FIELD,army).attacker.count == 1, "剩一次不能追击")
    a.battle.spell_uses = 3
    events = Arts.resolve(a,d,FIELD,army,rng,"flare")
    apply_events(army,events)
    check(a.battle.spell_uses == 1, "法术战技无重复消费")
    a.battle.erase("spell_uses")
    apply_events(army,Arts.resolve(a,d,FIELD,army,rng,"flare"))
    check(a.battle.mana == 6, "基础法器法力")
    a.battle.locked = true
    check(Arts.toggle(a,"flare",2) != "", "战时锁定")


func _edge_cases() -> void:
    var a := unit(4,1)
    var d := unit(101,2)
    var army := [a,d]
    Arts.prepare(army,4)
    a.kind = "axe"
    a.hit = 200
    a.crit = 0
    a.arts.equipped = ["double"]
    d.def = 16
    var p := Arts.preview(a,d,FIELD,army,"double")
    check(p.attacker.damage == 2 and p.attacker.follow_damage == 3 and p.defender.remaining_hp == 55,
        "多段斧仅整组保底")
    d.battle.immune = true
    check(Arts.preview(a,d,FIELD,army,"double").defender.remaining_hp == 60, "免疫优先于斧保底")
    d.battle.erase("immune")
    a.hp = 1
    d.hp = 40
    d.arts.equipped = ["ambush"]
    d.hit = 200
    var events := Arts.resolve(a,d,FIELD,army,rng,"double")
    apply_events(army,events)
    check(events.size() == 1 and events[0].source == 101 and a.hp == 0 and a.durability == 6,
        "先制击杀中断战技，发起时已付费")
    a.hp = 60
    a.hit = 70
    a.arts.equipped = []
    d.arts.equipped = []
    d.def = 8
    d.hit = 70
    a.wt = 12
    a.level = 35
    p = Arts.preview(a,d,FIELD,army)
    check(p.attacker.damage == 14 and p.attacker.hit == 60 and p.defender.hit == 50, "锻铁之心")
    var ally := unit(2,0)
    ally.level = 18
    army.append(ally)
    a.id = 3
    a.wt = 5
    p = Arts.preview(a,d,FIELD,army)
    check(p.defender.damage == 6 and p.defender.hit == 45, "罗兰守护、B支援及不离之誓")
    ally.id = 1
    ally.level = 25
    a.id = 6
    p = Arts.preview(a,d,FIELD,army)
    check(p.defender.damage == 8 and p.defender.hit == 40, "王之誓约与寸步不让")
    a.battle.moved = 5
    check(Arts.preview(a,d,FIELD,army).defender.damage == 10, "移动解除驻守")
    army.pop_back()
    a.id = 21
    a.crit = 10
    p = Arts.preview(a,d,FIELD,army)
    check(p.attacker.hit == 65 and p.attacker.damage == 15 and p.attacker.crit == 20, "苍穹霸主")
    a.id = 8
    a.kind = "magic"
    a.element = "fire"
    d.battle.burning = true
    p = Arts.preview(a,d,FIELD,army)
    check(p.attacker.hit == 60 and p.attacker.damage == 21, "燃烧理论")
    a.arts.equipped = ["focus","far","expose","light","stride"]
    a.battle.moved = 0
    a.max_range = 2
    a.hit = 30
    d.pos.x = 3
    check(Arts.preview(a,d,[".....","...f.","....."],army).attacker.hit == 30, "被动命中上限与个人加成独立")
