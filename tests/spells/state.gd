extends SceneTree

const G = preload("res://spells/grimoire.gd")
const Roster = G.Book.Gear.Careers.Roster
const Chronicle = preload("res://memory/chronicle.gd")
const ROWS := ["............","............","............","............"]
var checks := 0
var failed := 0
var rng := RandomNumberGenerator.new()


func check(ok: bool,label: String) -> void:
    checks += 1
    if not ok:
        failed += 1
        push_error(label)


func mage(id: int=7) -> Dictionary:
    var u := Roster.make(id,Vector2i.ZERO)
    u.hit = 140
    u.skl = 0
    u.spd = 30
    u.level = 35
    u.proficiency = {"reason":400,"light":400,"dark":400,"staff":400}
    if id==7:
        u.role = "大贤者"
    if id==1:
        u.role = "破誓者"
        u.kind = "magic"
        u.magic = true
        u.weapon = "遗迹星盘"
    return u


func enemy(x: int=1) -> Dictionary:
    var d := Roster.make(4,Vector2i(x,0))
    d.team = 1
    d.id = 101
    d.spd = 1
    d.hp = 500
    d.max_hp = 500
    d.str = 0
    d.mt = 0
    d.luck = 0
    d.kind = "sword"
    return d


func settle(army: Array,events: Array) -> void:
    for e: Dictionary in events:
        for u: Dictionary in army:
            if u.id==e.target:
                u.hp = maxi(0,u.hp-e.damage)
    G.commit(army,events)


func basics() -> void:
    var a := Roster.make(7,Vector2i.ZERO)
    var d := enemy()
    var team := [a,d]
    G.prepare(team,2)
    check(a.spells==["fire","wind","proof"] and G.actions(d).is_empty(),"intro")
    check(G.select(a,"ice")!="" and G.select(a,"kiln")!="","locked")
    a.level = 15
    a.proficiency.reason = 80
    a.erase("battle")
    var c := {"gold":450,"inventory":{"reason_text":1}}
    check(G.study(a,c,8,"arc",false) and c.gold==0,"discount")
    check(not G.study(a,c,8,"arc",true) and c.inventory.reason_text==1,"already learned")
    var b := mage(8)
    check(G.study(b,c,8,"arc",true) and c.inventory.reason_text==0,"book")
    G.prepare(team,8)
    check(G.select(a,"arc")=="" and G.range_for(a)==Vector2i(2,3),"course")
    a.role = "神官"
    check(G.range_for(a)==Vector2i.ZERO and "arc" in a.spells,"class gate")
    a.role = "魔法师"
    a.proficiency.reason = 30
    check(not G.preview(a,d,ROWS,team).has("steps"),"rank gate")
    check(G.select(a,"fire")=="","select unlocked")
    a.battle.silenced = true
    check(G.select(a,"bolt")!="" and G.resolve(a,d,ROWS,team,rng).is_empty(),"silence")
    a.battle.erase("silenced")
    a.acted = true
    check(G.select(a,"fire")!="","acted")
    a.acted = false
    a.kind = "sword"
    check(G.select(a,"fire")!="","focus required")


func resources() -> void:
    var a := mage()
    var d := enemy()
    var army := [a,d]
    G.prepare(army,16)
    var pool: Dictionary = a.battle.grimoire.uses
    check(pool.fire==17 and pool.blaze==6,"bonus")
    check(G.select(a,"fire")=="","fire")
    var before := army.duplicate(true)
    var forecast := G.preview(a,d,ROWS,army)
    G.commit(army,forecast.steps)
    check(army==before and forecast.attacker.count==2,"prediction pure")
    var events := G.resolve(a,d,ROWS,army,rng)
    check(army==before and events.size()==3,"resolve pure")
    settle(army,events)
    G.commit(army,events)
    check(pool.fire==15 and d.battle.burning and d.hp==forecast.defender.remaining_hp,"follow and commit")
    var hp: int = d.hp
    G.reset_phase(army,1,2)
    G.reset_phase(army,1,2)
    check(d.hp==hp-3,"one burn tick")
    G.reset_phase(army,0,3)
    check(not d.battle.has("burning"),"burn expires")
    pool.fire = 1
    check(G.art_actions(a)[0].reason!="" and G.resolve(a,d,ROWS,army,rng,"flare").is_empty(),"insufficient")
    check(G.preview(a,d,ROWS,army).attacker.count==1,"one charge")
    a.hit = -100
    events = G.resolve(a,d,ROWS,army,rng)
    settle(army,events)
    check(not events[0].hit and pool.fire==0 and G.range_for(a)==Vector2i.ZERO,"miss charged")
    a.hit = 140
    G.prepare(army,16)
    check(pool.fire==0 and G.select(a,"fire")!="","reload no refill")
    check(G.select(a,"wind")=="" and pool.wind==17,"separate")
    settle(army,G.resolve(a,d,ROWS,army,rng,"flare"))
    check(pool.wind==15 and a.battle.mana==8 and a.durability==25,"art fee")
    check(G.select(a,"bolt")=="","bolt")
    settle(army,G.resolve(a,d,ROWS,army,rng))
    settle(army,G.resolve(a,d,ROWS,army,rng,"flare"))
    check(a.battle.mana==6 and pool.wind==15 and not a.battle.has("spell_uses"),"mana only")
    for id: String in ["blaze","cyclone","tempest"]:
        d.pos.x = 4 if id=="tempest" else 2
        check(G.select(a,id)=="","select "+id)
        var uses: int = pool[id]
        settle(army,G.resolve(a,d,ROWS,army,rng))
        check(pool[id]==uses-(0 if id=="blaze" else 1),"free cap "+id)
    check(a.battle.grimoire.free==["blaze","cyclone"],"distinct free")
    check(G.resolve(a,d,ROWS,army,rng,"flare").is_empty(),"strategic restriction")
    a.erase("battle")
    G.prepare(army,17)
    check(a.battle.grimoire.uses.fire==17 and a.battle.grimoire.free.is_empty(),"new chapter")


func counters() -> void:
    var a := mage()
    var d := enemy()
    var army := [d,a]
    G.prepare(army,12)
    G.select(a,"ice")
    a.acted = true
    a.battle.grimoire.uses.ice = 1
    settle(army,G.resolve(d,a,ROWS,army,rng))
    check(a.battle.grimoire.uses.ice==0 and "slow" in d.battle.ailments,"counter")
    a.acted = false
    a.hp = 1
    d.arts = {"equipped":["ambush"]}
    d.hp = 100
    d.hit = 200
    d.mt = 50
    G.select(a,"wind")
    var events := G.resolve(a,d,ROWS,army,rng,"flare")
    settle(army,events)
    check(events.size()==1 and a.hp==0 and a.battle.grimoire.uses.wind==15,"preempted fee")


func rewind() -> void:
    var a := mage(8)
    var d := enemy(2)
    var army := [a,d]
    G.prepare(army,4)
    G.select(a,"kiln")
    a.hit = 50
    var book := Chronicle.new()
    book.record({"chapter":4,"turn":3,"seed_value":7,"rng_state":rng.state,"average":2,"army":army,"flags":{}})
    var events := G.resolve(a,d,ROWS,army,rng)
    settle(army,events)
    var state := rng.state
    var old := book.undo()
    rng.state = old.rng_state
    G.prepare(old.army,4)
    var again := G.resolve(old.army[0],old.army[1],ROWS,old.army,rng)
    settle(old.army,again)
    check(not events.is_empty() and events==again and old.army==army and state==rng.state,"chronicle replay")


func attacks() -> void:
    var seen := {}
    for uid: int in [7,8,10,18,19,23,28,34,1]:
        var a := mage(uid)
        var d := enemy()
        var army := [a,d]
        G.prepare(army,18)
        for id: String in G.Book.ELECTIVES:
            G.learn(a,id,18)
        for row: Dictionary in G.actions(a):
            if row.reason!="":
                continue
            seen[row.id] = true
            if row.effect!="attack":
                continue
            check(G.select(a,row.id)=="",row.id)
            for x in range(1,12):
                d.pos.x = x
                var in_range: bool = x>=row.range.x and x<=row.range.y
                check(G.preview(a,d,ROWS,army).is_empty()!=in_range,row.id+" reach "+str(x))
                check((d.pos in G.targets(a,row.id,ROWS,army,{}))==in_range,row.id+" targets")
    for key: String in G.Book.TABLE:
        check(seen.has(key),"accessible "+key)


func effects() -> void:
    var a := mage(8)
    var d := enemy(2)
    var other := enemy(3)
    other.id = 102
    var army := [a,d,other]
    G.prepare(army,16)
    G.select(a,"spark")
    var normal: int = G.preview(a,d,ROWS,army).attacker.damage
    check(G.preview(a,d,ROWS,army,"",true,{"weather":"rain"}).attacker.damage==normal+3,"wet")
    G.select(a,"wind")
    normal = G.preview(a,d,ROWS,army).attacker.damage
    d.flying = true
    check(G.preview(a,d,ROWS,army).attacker.damage>normal,"anti air")
    d.flying = false
    G.select(a,"blaze")
    var preview := G.preview(a,d,ROWS,army)
    check(preview.attacker.count==1 and preview.steps.size()==2 and preview.steps[1].splash,"area")
    check(preview.steps[1].damage==floori(preview.attacker.damage*0.5),"half damage")
    var events := G.resolve(a,d,ROWS,army,rng)
    settle(army,events)
    check(a.battle.grimoire.uses.blaze==5 and other.battle.burning and other.hp<500,"area paid once")
    other.battle.immune = true
    d.hp = 1
    events = G.resolve(a,d,ROWS,army,rng)
    settle(army,events)
    check(events.size()==1 and a.battle.grimoire.uses.blaze==5,"immune and refund")
    d.hp = 1
    settle(army,G.resolve(a,d,ROWS,army,rng))
    check(a.battle.grimoire.uses.blaze==4,"one refund")
    a = mage(34)
    d = enemy(2)
    army = [a,d]
    G.prepare(army,16)
    a.hp = 5
    check(G.select(a,"abyss")!="","blood guard")
    a.hp = 10
    check(G.select(a,"abyss")=="","blood")
    a.hit = -100
    settle(army,G.resolve(a,d,ROWS,army,rng))
    check(a.hp==5 and a.battle.grimoire.uses.abyss==1,"blood paid on miss")
    a.hit = 140
    G.select(a,"leech")
    preview = G.preview(a,d,ROWS,army)
    settle(army,G.resolve(a,d,ROWS,army,rng))
    check(a.hp>5 and a.hp==preview.attacker.remaining_hp,"drain")
    a = mage()
    d = enemy(2)
    army = [a,d]
    G.prepare(army,16)
    G.select(a,"cyclone")
    a.battle.grimoire.uses.cyclone = 1
    check(G.art_actions(a)[0].reason=="","discount art gate")
    settle(army,G.resolve(a,d,ROWS,army,rng,"flare"))
    check(a.battle.grimoire.uses.cyclone==0 and a.battle.grimoire.free==["cyclone"],"discount art")
    a = mage(3)
    a.role = "大贤者"
    a.kind = "magic"
    a.weapon = "法器"
    var leader := Roster.make(2,Vector2i(0,1))
    d = enemy(1)
    leader.pos = Vector2i(1,1)
    army = [a,d,leader]
    G.prepare(army,16)
    G.select(a,"fire")
    settle(army,G.resolve(leader,d,ROWS,army,rng))
    check(a.battle.grimoire.uses.fire==14 and a.battle.assisted,"assist paid")


func _initialize() -> void:
    rng.seed = 7
    basics()
    resources()
    counters()
    rewind()
    attacks()
    effects()
    print("spells ",checks," checks, failures ",failed)
    quit(int(failed!=0))
