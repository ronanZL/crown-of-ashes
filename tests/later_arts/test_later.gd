extends SceneTree

const Trial = preload("res://core/contracts/trial.gd")
const Arts = preload("res://skills/arts.gd")
const Catalog = preload("res://skills/catalog.gd")
const Later = preload("res://skills/later.gd")
const Duos = preload("res://skills/duos.gd")
const FIELD := [".....",".....","....."]
var checks := 0
var failures := 0
var rng := RandomNumberGenerator.new()


func _init() -> void:
    rng.seed = 2026
    presets()
    var names := {}
    for chapter in range(2,20):
        var count := 36 if chapter == 2 else 64 + maxi(0,chapter-4)*4 + int(chapter>=17) + int(chapter>=19)
        check(Arts.options(unit(12,1),chapter).size() == count,"章节批次 %d" % chapter)
    var active := 0
    for entry: Dictionary in Arts.options(unit(12,1),19):
        check(not names.has(entry.name) and not entry.description.is_empty(),entry.id+" 唯一")
        names[entry.name] = true
        active += int(entry.active)
    check(Later.BOOK.size() == 62 and names.size() == 126,"目录数")
    for id: String in Later.BOOK:
        verify(id)
    interruptions()
    print("later: %d active, %d passive, %d checks, %d failures" % [active,names.size()-active,checks,failures])
    quit(int(failures > 0))


func check(ok: bool,label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error(label)


func unit(id: int,x: int,y: int = 1) -> Dictionary:
    var u: Dictionary = Trial.roster()[0]
    u.merge({"id":id,"team":int(id>=100),"pos":Vector2i(x,y),"hp":60,"max_hp":100,
        "str":20,"mag":25,"def":10,"res":6,"mt":6,"hit":70,"skl":0,"luck":0,"crit":10,
        "spd":10,"wt":5,"con":10,"level":20,"durability":12,"arts":{"equipped":[]},"battle":{}},true)
    return u


func pay(army: Array,events: Array) -> void:
    for e: Dictionary in events:
        for u: Dictionary in army:
            if u.id == e.target:
                u.hp -= e.damage
    Arts.commit(army,events)


func verify(id: String) -> void:
    var a := unit(12,1)
    var d := unit(101,2)
    var friend := unit(41,0)
    var rows := FIELD.duplicate()
    var army := [a,d]
    var item := Catalog.entry(id)
    var chapter: int = Later.BOOK[id][0]
    var active := item.size() == 5
    var action: String = id if active else ""
    if item.size() >= 4 and item[3] != "":
        a.kind = item[3]
    if Later.ROUTES.has(id):
        a.arts.route = Later.ROUTES[id]
    if Later.ROLES.has(id):
        a.role = Later.ROLES[id][0]
    var reverse: bool = id in ["brace_charge","read_spell","bodyguard","picket","intercept","weather_eye","counterweight","vigil"]
    if id in ["field_medic","crossfire","rescue_fire","picket","wings","faith","banner","chorus","iron_oath"]:
        army.append(friend)
    if id in ["outreach","bodyguard","intercept","ford","weather_eye"]:
        d.pos.x = 3
        a.max_range = 2
        if id != "outreach":
            d.max_range = 2
    match id:
        "point_blank": a.min_range = 2; a.max_range = 2
        "second_wind": a.wt = 16; a.battle.moved = 1
        "breach": d.building = true
        "brace_charge": d.battle.moved = 3; d.spd = 18
        "spare_blade": a.durability = 0
        "clean_cut","poise": a.battle.ailments = ["blind","brand"]
        "read_spell","palm": d.kind = "magic"
        "draw": a.spd = 16
        "brawler": d.wt = 10
        "field_medic": friend.hp = 29
        "crossfire","rescue_fire": friend.pos = Vector2i(3,1)
        "raider": rows[1] = ".=..."
        "sunder": d.dragon = true
        "cinder": a.kind = "magic"; d.battle.burning = true
        "unburden": a.wt = 15; a.battle.ailments = ["weak"]
        "avenge": a.battle.last_attacker = d.id
        "picket","vigil": d.spd = 15
        "attrition","judgement": d.battle.ailments = ["blind","brand"]
        "dive": a.flying = true
        "dismount": d.mounted = true
        "wings": a.flying = true; friend.flying = true
        "intercept": d.kind = "bow"
        "faith": a.kind = "magic"; a.luck = 9; friend.kind = "staff"
        "rank_break": d.level = 25
        "grove": rows[1] = "..f.."
        "root_song": rows[0] = ".f..."; rows[2] = ".f..."
        "ford": rows[0] = ".r..."
        "weather_eye": a.battle.weather = "wind"; d.kind = "magic"
        "lockstep","predator": a.spd = 12
        "counterweight","sunrise": d.wt = 15; d.hp = 100
        "twin_guard": d.kind = "magic"
        "edict": d.level = 1
        "free_step": a.battle.moved = 2
        "chorus": friend.id = 5; a.battle.bonds = {"5":3}
        "iron_oath": a.hp = 100; a.battle.ailments = ["weak","slow"]
        "hammerfall": a.wt = 10
        "mirror": d.crit = 40
        "last_watch": a.hp = 29
        "balance_scale": a.mag = 21
    Arts.prepare(army,chapter)
    check(Arts.toggle(a,id,chapter-1) != "",id+" 不得提前")
    check(Arts.toggle(a,id,chapter) == "",id+" 可装")
    var src: Dictionary = d if reverse else a
    var dst: Dictionary = a if reverse else d
    var snap := [army,rows,rng.state].duplicate(true)
    var p := Arts.preview(src,dst,rows,army,action)
    check(not p.is_empty() and snap == [army,rows,rng.state],id+" 纯预测")
    if p.is_empty():
        return
    var own: Dictionary = p.defender if reverse else p.attacker
    var foe: Dictionary = p.attacker if reverse else p.defender
    match id:
        "rune_edge","equalize": check(own.damage == 25,id)
        "point_blank": check(foe.hit == 30 and Arts.range_for(a,id) == Vector2i(1,2),id)
        "second_wind": check(foe.hit == 50 and foe.count == 1,id)
        "outreach": check(own.crit == 22,id)
        "hero_blow": check(own.damage == 26,id)
        "breach": check(own.damage == 32,id)
        "brace_charge": check(foe.hit == 42 and foe.count == 1,id)
        "spare_blade": check(own.hit == 65 and foe.crit == 0,id)
        "ice_lock","root_song": check(p.steps[0].move_limit == (0 if id == "ice_lock" else 1) and own.damage == (25 if id == "ice_lock" else 31),id)
        "clean_cut","poise": check(own.hit == 50 and foe.hit == 50,id)
        "read_spell": check(own.hit == 53,id)
        "palm","edict": check(foe.count == 0,id)
        "draw": check(own.damage == 22 and own.count == 1,id)
        "brawler": check(foe.hit == 35,id)
        "field_medic": check(foe.crit == 0,id)
        "rampart": check(own.damage == 21 and foe.hit == 65,id)
        "crossfire": check(own.hit == 100 and p.steps[0].status == "broken",id)
        "bodyguard": check(foe.damage == 10,id)
        "raider": check(own.damage == 19 and own.hit == 60,id)
        "nightfall": check(p.steps[0].status == "eclipse",id)
        "sunder": check(own.damage == 28,id)
        "cinder": check(own.damage == 31 and own.crit == 0,id)
        "unburden": check(foe.hit == 50 and own.crit == 20,id)
        "avenge": check(own.damage == 24 and foe.count == 0,id)
        "rescue_fire": check(own.damage == 20,id)
        "picket": check(foe.count == 1 and own.hit == 55,id)
        "attrition": check(foe.damage == 12,id)
        "dive": check(own.damage == 21 and p.steps[0].status == "slow",id)
        "dismount": check(own.hit == 100 and p.steps[0].move_limit == 1 and p.steps[0].status == "weak",id)
        "wings": check(own.hit == 60 and foe.damage == 14,id)
        "intercept": check(p.steps[0].source == a.id,id)
        "hallow": check(own.crit == 16 and p.steps[0].status == "curse",id)
        "reprisal": check(own.damage == 12 and foe.damage == 8,id)
        "faith": check(own.damage == 28,id)
        "rank_break": check(own.hit == 65 and own.crit == 15,id)
        "grove": check(own.hit == 50 and own.damage == 16 and foe.count == 0,id)
        "ford": check(own.hit == 55 and own.crit == 25,id)
        "weather_eye": check(foe.damage == 22 and foe.hit == 35,id)
        "lockstep": check(p.steps[0].status == "chain",id)
        "counterweight": check(own.damage == 21,id)
        "twin_guard": check(foe.damage == 23,id)
        "banner": check(foe.damage == 15,id)
        "free_step": check(own.damage == 21,id)
        "chorus": check(foe.hit == 48,id)
        "viper": check(own.hit == 30 and own.damage == 26,id)
        "twin_spark": check(own.count == 2 and own.damage == 13 and own.follow_damage == 13,id)
        "iron_oath": check(own.damage == 16 and foe.hit == 50,id)
        "predator": check(own.count == 2,id)
        "vigil": check(foe.hit == 35 and foe.count == 1,id)
        "last_arrow": check(own.damage == 26 and own.crit == 0,id)
        "hammerfall": check(own.damage == 21 and p.steps[0].status == "crushed",id)
        "mirror": check(foe.crit == 10,id)
        "reckless": check(own.damage == 21 and foe.damage == 21,id)
        "judgement": check(own.damage == 24,id)
        "unison": check(own.crit == 0 and p.steps[0].status == "mute",id)
        "last_watch","balance_scale": check(own.damage == 18,id)
        "sunrise": check(own.crit == 35,id)
        _: check(false,"未覆盖 "+id)
    for u: Dictionary in army:
        u.hit = 250
        u.crit = -100
    var plan := Arts.preview(src,dst,rows,army,action)
    var before := army.duplicate(true)
    var state := rng.state
    var events := Arts.resolve(src,dst,rows,army,rng,action)
    check(before == army and events == plan.steps,id+" 预测与执行")
    rng.state = state
    check(events == Arts.resolve(src,dst,rows,army,rng,action),id+" 回溯")
    pay(army,events)
    check(src.hp == plan.attacker.remaining_hp and dst.hp == plan.defender.remaining_hp,id+" 生命")
    if active:
        var amount: int = item[4]
        check((a.battle.mana == 8-amount if a.kind == "magic" else a.durability == 12-amount),id+" 费用")
    match id:
        "ice_lock","root_song","dismount": check(Duos.movement(d) == (0 if id == "ice_lock" else 1),id+" 限移")
        "clean_cut": check(not a.battle.has("ailments"),"涤尘净化")
        "nightfall":
            d.crit = 30
            check(Arts.preview(d,a,rows,army).attacker.crit == 10,"永夜降暴击")
        "lockstep":
            d.spd = 20
            check(Arts.preview(d,a,rows,army).attacker.count == 1,"铁索禁追")
        "unison":
            check(Arts.preview(a,d,rows,army).defender.count == 0 and Arts.preview(d,a,rows,army).attacker.count == 1,"终曲只封反")
        "vigil":
            check(Arts.preview(d,a,rows,army).attacker.count == 2,"夜哨每阶段首次")
            Arts.reset_phase(army,1)
            check(Arts.preview(d,a,rows,army).attacker.count == 1,"夜哨刷新")
    check(Arts.toggle(a,id,chapter) == "" and a.arts.equipped.is_empty(),id+" 卸下")


func presets() -> void:
    var a := unit(12,1)
    a.role = "神官"
    a.arts = {"equipped":[null,"retired","aim","aim","intercept","ambush","snipe","banner","viper","hero_blow","sure","guard"],
        "priority":[1,2],"presets":{"3":[7,"retired","aim","aim","snipe"],"4":["power"],"1":"bad"}}
    Arts.prepare([a],19)
    check(a.arts.equipped == ["aim","intercept","hero_blow","sure"] and a.arts.priority == [1,2],"修复槽位与门槛")
    check(a.arts.presets == {"3":["aim","snipe"]},"修复预设结构")
    var old: Dictionary = a.duplicate(true)
    Arts.prepare([a],19)
    check(a == old,"重复修复")
    check(Arts.toggle(a,"ambush",19) != "","先制冲突")
    check(Arts.load_preset(a,3,19) != "" and a == old,"不可加载武器不符预设")
    for slot in range(1,4):
        a.arts.equipped = [["rune_edge"],["hero_blow","power"],[]][slot-1].duplicate()
        check(Arts.save_preset(a,slot,19) == "","存预设%d" % slot)
    a.arts.equipped.append("duel")
    var view := Arts.presets(a,19)
    view[0].ids.clear()
    check(Arts.load_preset(a,1,19) == "" and a.arts.equipped == ["rune_edge"],"预设与视图深拷贝")
    a.arts.equipped.clear()
    check(Arts.load_preset(a,2,19) == "" and a.arts.equipped == ["hero_blow","power"],"预设二")
    check(Arts.load_preset(a,3,19) == "" and a.arts.equipped.is_empty(),"空配装")
    check(Arts.load_preset(a,1,4) != "" and Arts.save_preset(a,4,19) != "","越界与章节")
    a.battle.locked = true
    check(Arts.load_preset(a,1,19) != "" and Arts.save_preset(a,1,19) != "","战时锁定")
    a.battle.locked = false
    a.arts = JSON.parse_string(JSON.stringify(a.arts))
    check(Arts.load_preset(a,1,19) == "" and a.arts.equipped == ["rune_edge"],"存读预设")
    a.arts = {"equipped":["power","fresh","duel","brave","focus","rune_edge","hero_blow"]}
    a.level = 1
    Arts.repair(a,19)
    check(a.arts.equipped == ["power","fresh","rune_edge"],"等级缩槽")
    a.arts = "broken"
    Arts.prepare([a],5)
    check(a.arts.equipped == ["aim","power","fresh"],"旧档恢复默认")
    a.arts.equipped = []
    for id: String in Later.ROUTES:
        a.arts.route = ""
        check(Arts.toggle(a,id,19) != "",id+" 路线缺失")
        a.arts.route = Later.ROUTES[id]
        check(Arts.toggle(a,id,19) == "" and Arts.save_preset(a,1,19) == "",id+" 路线可用")
        a.arts.route = ""
        a.arts.equipped = []
        check(Arts.load_preset(a,1,19) != "",id+" 预设不可绕过路线")
    for id: String in Later.ROLES:
        a.role = "神官"
        a.kind = "fist" if id == "brawler" else "sword"
        a.flying = true
        check(Arts.toggle(a,id,19) != "",id+" 职业门槛")


func interruptions() -> void:
    var a := unit(12,1)
    var d := unit(101,2)
    var army := [a,d]
    Arts.prepare(army,19)
    a.arts.equipped = ["avenge"]
    d.hit = 250
    d.crit = 0
    a.hit = 0
    pay(army,Arts.resolve(d,a,FIELD,army,rng))
    check(a.battle.last_attacker == 101 and Arts.preview(a,d,FIELD,army,"avenge").attacker.damage == 24,"实际复仇标记")
    a.arts.equipped = ["ice_lock"]
    a.kind = "magic"
    a.battle.spell_uses = 1
    var state := rng.state
    check(Arts.resolve(a,d,FIELD,army,rng,"ice_lock").is_empty() and rng.state == state,"资源不足不消耗随机流")
    a.battle.spell_uses = 4
    pay(army,Arts.resolve(a,d,FIELD,army,rng,"ice_lock"))
    check(a.battle.spell_uses == 2 and Duos.movement(d) == d.mov,"失手不施加状态")
    a.hit = 200
    d.battle.immune = true
    pay(army,Arts.resolve(a,d,FIELD,army,rng,"ice_lock"))
    check(Duos.movement(d) == d.mov and a.battle.spell_uses == 0,"免疫优先")
    a.kind = "sword"
    a.role = "神官"
    a.arts.equipped = ["viper"]
    a.battle.erase("spell_uses")
    check(Arts.preview(a,d,FIELD,army,"viper").is_empty(),"转职后无法使用")
    a.arts.equipped = ["rune_edge"]
    a.kind = "bow"
    check(Arts.preview(a,d,FIELD,army,"rune_edge").is_empty(),"换武器后无法使用")
    var guest := unit(41,0)
    army.append(guest)
    a.battle.bonds = {"41":3}
    a.arts.equipped = ["chorus"]
    a.arts.route = "S"
    d.battle.erase("immune")
    d.hit = 70
    check(Arts.preview(a,d,FIELD,army).defender.hit == 50,"非法临时支援不触发加成")
    a.arts.equipped = ["equalize"]
    a.kind = "magic"
    d.res = 20
    check(Arts.preview(a,d,FIELD,army,"equalize").attacker.damage == 16 and a.kind == "magic","裁决选择物理且不换武器")
    a.arts.equipped = ["palm"]
    a.kind = "fist"
    check(Arts.preview(a,d,FIELD,army,"palm").attacker.damage == 20,"截脉掌对物理穿甲")
    a.kind = "lance"
    a.arts.equipped = ["sunder"]
    d.mounted = true
    d.dragon = true
    check(Arts.preview(a,d,FIELD,army,"sunder").attacker.damage == 28,"骑乘与龙特效不相乘")
    a.kind = "bow"
    a.arts.equipped = ["point_blank"]
    a.min_range = 2
    a.max_range = 2
    check(Arts.preview(a,d,FIELD,army).is_empty() and not Arts.preview(a,d,FIELD,army,"point_blank").is_empty(),"只为贴弦射开放近身")
    a.arts.equipped = ["crossfire"]
    d.pos.x = 3
    check(Arts.preview(a,d,FIELD,army,"crossfire").steps[0].get("status","") == "","无同伴覆盖不破甲")
