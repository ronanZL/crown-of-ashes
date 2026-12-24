extends "../integration/campaign.gd"

const Pair = preload("res://campaign/pair_command.gd")
const Bonds = Pair.Bonds
const Careers = preload("res://progression/careers.gd")
const Growth = preload("res://progression/growth.gd")
const Roster = Growth.Roster
var errors := 0
var enemies: Array


func verify(ok: bool, label: String) -> void:
    if not ok:
        errors += 1
        push_error(label)


func run() -> void:
    boot()
    await process_frame
    game.rng.seed = 47
    game.army = game.campaign.begin(2,[],game.rng)
    game.rows = game.campaign.data.rows
    game.position_board()
    enemies = game.army.filter(func(u: Dictionary) -> bool: return u.team==1)
    for id in range(1,35):
        develop(id)
    verify(Bonds.Book.DUOS.size()==20,"双人战技数量")
    for key: String in Bonds.Book.DUOS:
        pair(key)
    failed = errors>0
    finish_suite("M16_units_OK")


func develop(id: int) -> void:
    var u := game.campaign.make_unit(id,Vector2i(2,2))
    var label: String = u.name
    var start: int = u.level
    var gain := Growth.objective(u,100*maxi(2,10-start),start,47,100)
    verify(u.level>=10 and u.level==start+gain.levels and not gain.changes.is_empty(),label+"成长")
    var mastery: int = u.mastery[u.role]
    var partner := 2 if id==1 else 1
    var training := Match.Run.Ledger.new()
    training.start(14,{id:u,partner:game.campaign.make_unit(partner,Vector2i.ZERO)},{"seed_value":47},{},game.campaign.make_unit)
    var ap: int = training.camp.ap
    verify(training.activity(id,partner,"train") and training.camp.ap==ap-1 and
        u.mastery[u.role]==mini(150,mastery+5) and training.camp.sessions[id]==1,label+"训练")
    verify(not training.activity(id,partner,"train") and training.camp.ap==ap-1,label+"重复训练")
    var ledger := {"certificates":{},"toby_fist":true}
    var choices := Careers.options(u,ledger,14)
    for row: Dictionary in choices:
        ledger.certificates[row.certificate] = 1
    var changed := 0
    for row: Dictionary in Careers.options(u,ledger,14):
        if row.reason!="":
            continue
        var copy := u.duplicate(true)
        var stock := ledger.duplicate(true)
        verify(not Careers.change(copy,stock,7,row.id).ok and copy==u and stock==ledger,label+"提前转职")
        verify(Careers.change(copy,stock,14,row.id).ok and copy.role==row.id and
            stock.certificates[row.certificate]==0 and copy.level==u.level,label+"转职"+row.id)
        changed += 1
    verify(changed>0 if id!=29 else choices.is_empty() and not Careers.change(u,ledger,14,"王族剑士").ok,label+"职业路线")
    var d: Dictionary = enemies[0].duplicate(true)
    d.pos = u.pos+Vector2i(u.min_range,0)
    game.army = [u,d,game.campaign.make_unit(1 if id!=1 else 2,Vector2i(1,4))]
    Match.Arts.prepare(game.army,2)
    game.campaign.bind_army(game.army)
    game.mode = "idle"
    game.select(u)
    game.press(d.pos)
    verify(game.mode=="preview",label+"攻击预览")
    var state := game.rng.state
    game.action("attack")
    verify(u.acted and game.mode=="idle" and game.rng.state!=state,label+"作战")
    print("UNIT ",id," ",label," ",Roster.profile(id).join," Lv",u.level," 转职",changed)


func balance(u: Dictionary) -> Array:
    return [u.durability,u.battle.mana,u.battle.get("energy",0)]


func paid(u: Dictionary, before: Array) -> bool:
    before[0 if u.kind not in ["magic","dragon"] else (1 if u.kind=="magic" else 2)] -= 1 if u.kind=="dragon" else 2
    return balance(u)==before


func pair(key: String) -> void:
    var a := game.campaign.make_unit(int(key.get_slice("-",0)),Vector2i(2,2))
    var b := game.campaign.make_unit(int(key.get_slice("-",1)),Vector2i(4,2))
    var d: Dictionary = enemies[0].duplicate(true)
    var v: Dictionary = enemies[1].duplicate(true)
    d.pos = Vector2i(3,2)
    v.pos = Vector2i(3,3)
    if a.min_range==2:
        a.pos.x = 1
    if key=="4-6":
        d.building = true
        d.armored = true
    for enemy: Dictionary in [d,v]:
        enemy.hp = 500
        enemy.max_hp = 500
        enemy.def = 8
        enemy.res = 10
        enemy.luck = 60
    for hero: Dictionary in [a,b]:
        hero.hit = 300
    var ally := game.campaign.make_unit(9,Vector2i(2,3))
    ally.hp -= 16
    game.army = [a,b,ally,d,v]
    if a.id!=1:
        game.army.append(game.campaign.make_unit(1,Vector2i(1,5)))
    game.rows[2][3] = "."
    game.campaign.flags.erase("pair_forests")
    game.rng.seed = 47
    game.mode = "idle"
    Match.Arts.prepare(game.army,2)
    game.campaign.bind_army(game.army)
    ally.battle.ailments = ["slow"]
    if a.kind=="dragon":
        a.battle.energy = 3
    var camp := game.campaign.company.camp
    for i in 11:
        Bonds.award(camp,a.id,b.id,"story",str(i),20)
    for flag: String in ["truce","investigation","trial","enemy_sword","reconciled","memory_restored","hospital"]:
        Bonds.milestone(camp,flag)
    for i in range(Bonds.info(camp,a.id,b.id).level,3):
        Bonds.choose(camp,a.id,b.id,"read")
    if key in Bonds.GATES:
        Bonds.choose(camp,a.id,b.id,"star")
    Bonds.bind(camp,game.army)
    var left := balance(a)
    var right := balance(b)
    var self_cast: bool = key in Pair.Duos.SELF
    var forecast := Pair.Duos.preview(a,b,a if self_cast else d,game.rows,game.army,camp)
    if forecast.is_empty():
        verify(false,key+Pair.Duos.reason(a,b,a if self_cast else d,game.rows,game.army,camp))
        return
    game.select(a)
    game.action("duo")
    var picks := [key,"confirm"] if self_cast else [key,str(d.id),"confirm"]
    for pick: String in picks:
        if not game.hud.active.has("answer_"+pick):
            verify(false,key+" 菜单 "+pick+" "+game.message)
            return
        game.hud.emit_signal("action","answer_"+pick)
    print("PAIR ",key," damage ",500-d.hp," forecast ",500-forecast.remaining[d.id]," splash ",500-v.hp)
    verify(game.mode=="idle" and a.acted and b.battle.get("assisted",false) and not b.acted and
        key in a.battle.get("duos",[]) and key in b.battle.get("duos",[]),key+"行动")
    verify(paid(a,left) and paid(b,right),key+"扣费")
    verify(d.hp==forecast.remaining[d.id] and v.hp==forecast.remaining[v.id] and (self_cast or d.hp<500),key+"伤害")
    # 固定种子和防御的实伤基线，防止预测与执行同时丢失倍率或穿透。
    const DAMAGE := {"1-3":17,"1-21":16,"1-16":15,"2-3":24,"4-6":49,"14-32":28,
        "7-8":8,"27-32":41,"8-29":23,"24-25":73,"21-25":69,"26-29":17}
    if key in DAMAGE:
        verify(500-d.hp==DAMAGE[key],key+"实伤基线")
    verify(not Pair.Duos.reason(a,b,a if self_cast else d,game.rows,game.army,camp).is_empty(),key+"重复发动")
    var bonus: Dictionary = ally.battle.get("duo_bonus",{})
    match key:
        "1-3","2-3":
            var expected := {"def":3,"res":3} if key=="1-3" else {"reduce":30}
            verify(a.battle.get("duo_bonus",{})==expected and b.battle.get("duo_bonus",{})==expected,key)
        "1-21": verify("broken" in d.battle.get("ailments",[]),key)
        "1-10": verify(ally.hp==ally.max_hp-6,key)
        "1-19": verify(game.rows[2][3]=="f" and game.campaign.flags.pair_forests==[[3,2]],key)
        "1-16": verify(d.battle.get("move_limit")==0,key)
        "13-20": verify(bonus.get("reduce")==25,key)
        "7-8": verify(v.hp==496,key)
        "10-18": verify(ally.hp==ally.max_hp-1 and not ally.battle.has("ailments"),key)
        "5-30": verify(d.battle.get("move_limit")==1 and v.battle.get("move_limit")==1,key)
        "1-18": verify(bonus.get("res")==6 and not ally.battle.has("ailments"),key)
        "1-25": verify("weak" in d.battle.get("ailments",[]) and "weak" in v.battle.get("ailments",[]),key)
        "28-34": verify(v.hp==485 and "curse" in d.battle.get("ailments",[]) and "curse" in v.battle.get("ailments",[]),key)
