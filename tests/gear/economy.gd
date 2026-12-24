extends SceneTree

const Ledger = preload("res://camp/ledger.gd")
const Trial = preload("res://core/contracts/trial.gd")
const Growth = preload("res://progression/growth.gd")
var failures := 0
var count := 0


func check(ok: bool, label: String) -> void:
    count += 1
    if not ok:
        failures += 1
        push_error(label)


func team() -> Dictionary:
    var army := Trial.roster().slice(0,3)
    Growth.prepare(army)
    return {1:army[0],2:army[1],3:army[2]}


func budget() -> void:
    var l := Ledger.new()
    var c := {"gold":0}
    var party := team()
    l.start(5,party,c,{},Callable())
    check(c.gold == 1800,"Q262 salary")
    for id: int in [1,2]:
        check(l.trade("sword",true) and l.swap_weapon(id,-1),"buy iron")
        party[id].durability = 15
    for i in 3:
        check(l.trade("potion",true),"buy potion")
    check(c.gold == 820,"after purchases")
    for id: int in [1,2]:
        check(l.cost(party[id],false) == 80 and l.smith(id,false),"repair")
    check(l.smith(1,true) and c.gold == 510 and c.ore == 2,"Q262 510")
    print("Q262 chapter 5 balance ",c.gold)


func campaign(quests: bool, freya: bool) -> void:
    var l := Ledger.new()
    var c := {}
    var party := team()
    for id in range(4,9):
        party[id] = party[1].duplicate(true)
        party[id].id = id
    if freya:
        party[16] = party[3].duplicate(true)
        party[16].id = 16
    var missed := 0
    var last := -1
    for i in 20:
        var before: int = c.get("gold",1500)
        var ore: int = c.get("ore",0)
        l.start(i,party,c,{},Callable())
        if i in [0,3,7,10,15,16,19]:
            check(c.gold == before and c.ore == ore,"no payout %d" % i)
        else:
            missed = missed+1 if c.gold-before < 980 else 0
            check(missed < 2,"baseline supplies")
        if i in [2,6,9,19]:
            check(c.cycle == last,"shared cycle")
        if i == 6:
            check(c.inventory.promotion == 2,"pre-8 seals")
        if i == 10:
            check(c.ap == 4,"4 points")
        if i == 19:
            check(c.ap == 0,"no post-finale refill")
        elif i >= 15:
            check(c.ap == 5,"5 points")
        if quests and i >= 4 and i < 19 and c.cycle != last:
            check(l.bounty("a%d" % i,c.cycle) == 300,"first")
            check(l.bounty("a%d" % i,c.cycle) == 0,"replay")
            check(l.bounty("b%d" % i,c.cycle) == 150,"second")
            check(l.bounty("c%d" % i,c.cycle) == 0,"limit")
        last = c.cycle
        c.ap = 0
        var copy: Dictionary = c.duplicate(true)
        l.start(i,party,c,{"route_9":"B"},Callable())
        check(c == copy,"repeat chapter %d" % i)
    var expected := 28700 + (5850 if quests else 0) + (1360 if freya else 0)
    check(c.gold == expected and c.ore == (91 if quests else 39),"campaign ledger")
    check(c.rare == 6 and c.rare < party.size()*2,"cannot +5 full roster")
    print("Q262 quests=",quests," Freya=",freya," gold=",c.gold," ore=",c.ore," rare=",c.rare)


func stock() -> void:
    var l := Ledger.new()
    var c := {"gold":50000}
    var party := team()
    l.start(8,party,c,{},Callable())
    check(l.trade("promotion",true) and not l.trade("promotion",true),"limited")
    check(l.trade("promotion",false) and l.available("promotion")==0,"sale does not restock")
    l.start(9,party,c,{},Callable())
    check(l.available("promotion")==0 and l.available("silver_sword")==0,"no premature restock")
    l.start(10,party,c,{},Callable())
    check(l.available("promotion")==3 and l.trade("silver_sword",true),"silver")
    l.start(10,party,c,{},Callable())
    check(not l.trade("silver_sword",true),"reload")
    l.start(11,party,c,{},Callable())
    check(l.trade("silver_sword",true),"new cycle")
    l.start(14,party,c,{},Callable())
    check(l.available("promotion")==-1,"infinite")
    party[16] = party[3].duplicate(true)
    party[16].id = 16
    c.deployed = [1]
    var prev: int = c.gold
    l.start(17,party,c,{},Callable())
    check(c.gold-prev == 3200 and l.price("kit")==238,"reserve discount and ceiling")
    party[1].durability = 15
    check(l.cost(party[1],false)==72,"discounted repair")
    check(not l.trade("unknown",true),"unknown item")
    c.gold = 0
    check(not l.trade("sword",true) and not l.smith(1,false) and c.gold == 0,"funds")


func _initialize() -> void:
    budget()
    campaign(false,false)
    campaign(true,false)
    campaign(false,true)
    stock()
    print("gear economy ",count," checks, failures ",failures)
    quit(int(failures > 0))
