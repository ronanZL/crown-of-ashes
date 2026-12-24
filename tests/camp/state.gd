extends SceneTree

const Ledger = preload("res://camp/ledger.gd")
const Trial = preload("res://core/contracts/trial.gd")
const Growth = preload("res://progression/growth.gd")
var checks := 0
var failures := 0


func check(condition: bool, title: String) -> void:
    checks += 1
    if not condition:
        failures += 1
        push_error(title)


func make(id: int, pos: Vector2i) -> Dictionary:
    var u: Dictionary = Trial.roster()[mini(id-1,2)]
    Growth.prepare([u])
    u.id = id
    u.pos = pos
    if id == 7:
        u.name = "诺埃尔"
        u.kind = "magic"
    elif id == 31:
        u.name = "莉蒂亚"
    return u


func _initialize() -> void:
    var l := Ledger.new()
    var party := {1:make(1,Vector2i.ZERO),2:make(2,Vector2i.ZERO),3:make(3,Vector2i.ZERO)}
    var c := {"order":[1,2,1,99]}
    var f := {}
    var u: Dictionary = party[1]
    l.start(0,party,c,f,make)
    check(c.gold == 1500 and c.ap == 3 and c.order == [1,2,3],"initial")
    check(not l.smith(1,true) and not l.trade("axe",true) and not l.activity(1,2,"train"),"gates")
    check(l.trade("potion",true) and not l.heal(1),"full hp")
    u.hp -= 12
    check(l.heal(1) and u.hp == u.max_hp-2 and not l.trade("potion",false),"heal")
    check(l.activity(1,2,"walk") and not l.activity(2,1,"walk"),"pair")
    l.start(0,party,c,f,make)
    check(c.ap == 2 and c.gold == 1440,"reload")
    c.deployed = [1]
    u.durability = 2
    party[2].durability = 5
    l.start(1,party,c,f,make)
    check(u.durability == 10 and party[2].durability == 5 and c.ap == 3,"post battle")
    l.activity(1,2,"walk")
    l.start(2,party,c,f,make)
    check(c.ap == 2 and c.gold == 3840 and c.ore == 6,"special view")
    for prefix: String in ["dead_","refused_","joined_"]:
        var isolated := Ledger.new()
        var flags := {}
        flags[prefix+"07"] = true
        flags[prefix+"31"] = true
        isolated.start(3,{}, {}, flags,make)
        check(not isolated.recruit(7) and isolated.members.is_empty(),prefix)
    l.start(3,party,c,f,make)
    check(c.gold == 3840 and c.ap == 3 and f.joined_31 and l.recruit(7),"return")
    check(party[7].level == 3 and not l.recruit(7) and f.joined_07,"catchup")
    l.start(3,party,c,f,make)
    check(party.size() == 5 and c.order.size() == 5,"reentry")
    l.start(4,party,c,f,make)
    check(c.gold == 5040 and c.ore == 9 and not l.eligible(7),"chapter 4")
    u.durability = 15
    check(l.smith(1,false) and c.gold == 4960 and not l.smith(1,false),"repair")
    check(l.smith(1,true) and u.mt == 8 and c.ore == 8,"forge 1")
    check(l.smith(1,true) and u.hit == 100 and u.max_durability == 30 and not l.smith(1,true),"forge 2")
    check(l.trade("sword",true) and l.swap_weapon(1,-1) and u.mt == 5,"equip")
    check(not l.swap_weapon(2,0) and l.swap_weapon(1,0) and u.mt == 8 and u.forge == 2,"restore")
    check(l.trade("key",true) and l.trade("key",false) and c.gold == 4062,"sell")
    u.xp = 95
    check(l.activity(1,2,"train") and u.level == 2 and u.xp == 25 and u.proficiency.sword == 35,"training")
    check(not l.activity(2,1,"train") and l.activity(1,3,"train") and not l.activity(1,7,"train"),"cap")
    check(l.activity(2,3,"meal") and not l.activity(2,3,"walk"),"ap")
    c.gold = 0
    check(not l.trade("key",true) and not l.smith(2,true) and c.gold == 0,"no funds")
    c.gold = 500
    c.ore = 0
    check(not l.smith(2,true) and c.gold == 500,"no ore")
    var snapshot: Dictionary = c.duplicate(true)
    l.start(4,party,c,f,make)
    check(c == snapshot and not l.activity(1,2,"train"),"restore cycle")
    var recruits := {2:make(2,Vector2i.ZERO),31:make(31,Vector2i.ZERO)}
    recruits[31].xp = 95
    l.start(4,recruits,{}, {},make)
    check(l.activity(2,31,"train") and recruits[31].level == 2,"new member level")
    print("camp state ",checks," checks, failures ",failures)
    quit(int(failures > 0))
