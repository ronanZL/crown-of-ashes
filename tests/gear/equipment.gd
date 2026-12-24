extends SceneTree

const Ledger = preload("res://camp/ledger.gd")
const Gear = preload("res://camp/gear.gd")
const Trial = preload("res://core/contracts/trial.gd")
const Growth = preload("res://progression/growth.gd")
var failures := 0
var count := 0
var party := {}
var c := {"gold":100000,"ore":100,"rare":10}
var l := Ledger.new()


func check(ok: bool, label: String) -> void:
    count += 1
    if not ok:
        failures += 1
        push_error(label)


func weapons() -> void:
    var u: Dictionary = party[1]
    check(l.trade("steel_sword",true) and not l.swap_weapon(1,-1,"steel_sword"),"C gate")
    check(l.trade("sword",true) and l.swap_weapon(1,-1),"equip")
    check(not l.sell_spare(0) and not l.swap_weapon(2,0),"personal weapon")
    check(l.smith(1,true) and l.smith(1,true) and not l.smith(1,true),"cap")
    check(u.mt == 6 and u.hit == 95 and u.max_durability == 30,"+2")
    l.start(8,party,c,{},Callable())
    check(l.smith(1,true) and not l.smith(1,true) and u.wt == 4,"+3")
    check(not l.branch(1,"steel_sword"),"branch proficiency")
    u.proficiency.sword = 80
    u.durability = 15
    check(l.branch(1,"steel_sword") and u.forge == 1 and u.mt == 10 and u.durability == 10,"branch")
    check(l.swap_weapon(1,0) and u.weapon == "晨誓","restore")
    check(l.resale(c.spares[0]) == 160 and l.sell_spare(0) and not l.sell_spare(0),"prorated resale")
    l.start(10,party,c,{},Callable())
    check(l.trade("sword",true) and l.swap_weapon(1,-1),"second sword")
    for i in 3:
        check(l.smith(1,true),"forge")
    var prev: int = c.gold
    var rare: int = c.rare
    c.rare = 0
    check(not l.smith(1,true) and c.gold == prev,"atomic rare")
    c.rare = rare
    check(l.smith(1,true) and c.rare == rare-1 and not l.smith(1,true),"cap 4")
    l.start(14,party,c,{},Callable())
    check(l.smith(1,true) and not l.smith(1,true),"+5")
    check([u.mt,u.hit,u.crit,u.wt,u.max_durability]==[9,100,5,4,35],"iron stats")
    check(l.trade("light",true) and l.rune(1,"light") and u.wt==2 and not l.rune(1,"accuracy"),"rune")
    check(l.rune(1,"") and u.wt==4 and c.inventory.light==1,"remove")
    check(l.trade("accuracy",true) and l.rune(1,"accuracy") and u.hit==105,"accuracy")
    check(l.rune(1,"") and u.hit==100,"remove accuracy")
    check(l.trade("manual",true) and l.study(1,"manual") and u.proficiency.sword==120,"book")


func wear() -> void:
    var u: Dictionary = party[1]
    var rider: Dictionary = party[2]
    check(l.trade("shield",true) and l.wear(1,"armor","shield") and u.wt == 7 and u.def == 7,"armor")
    check(l.trade("wind",true) and l.wear(1,"accessory","wind") and u.spd == 10,"accessory")
    check(not l.wear(1,"mount","horse") and l.trade("wolf",true),"purchase")
    check(l.wear(2,"mount","wolf") and rider.mov == 7 and rider.str == 16,"wolf")
    check(not l.wear(3,"mount","wolf") and not l.wear(2,"mount","wolf"),"unique")
    check(l.trade("boots",true) and l.wear(2,"accessory","boots") and rider.mov == 8,"stack")
    Gear.apply(rider)
    check(rider.mov == 8 and rider.str == 16,"no duplicate")
    rider.hp = 0
    Gear.finish(rider,c)
    Gear.finish(rider,c)
    check(rider.mount == "" and rider.mov == 9 and c.inventory.wolf == 1,"return")
    rider.hp = rider.max_hp
    var wing: Dictionary = party[3]
    wing.role = "飞马骑士"
    check(l.trade("sky",true) and l.wear(3,"mount","sky") and wing.flying,"flight")
    check(l.trade("horse",true) and not l.wear(3,"mount","horse"),"role")
    check(l.wear(3,"mount","") and not wing.flying,"restore flight")


func combat() -> void:
    var u: Dictionary = party[1]
    check(l.swap_weapon(1,-1,"steel_sword",true),"pack")
    u.durability = 21
    check(Gear.switch_weapon(u,0) and u.wt == 12 and u.bag[0].durability == 21,"switch after Arts")
    check(Gear.switch_weapon(u,0) and u.durability == 21 and u.wt == 7,"no extra durability cost")
    for key: String in ["potion","kit","key"]:
        check(l.trade(key,true) and l.pack_item(1,key),"supplies")
    check(l.trade("torch",true) and not l.pack_item(1,"torch") and c.inventory.torch == 1,"five slots")
    check(not Gear.use(u,1),"no waste")
    u.hp -= 12
    check(Gear.use(u,1) and u.hp == u.max_hp-2,"heal")
    check(Gear.use(u,1) and u.durability == 31,"repair kit")
    check(l.unpack(1,1) and c.inventory.key == 1,"return item")
    u.bag[0].durability = 0
    var next: Dictionary = Growth.carry([u],Trial.roster())[0]
    Gear.carry(u,next)
    check(next.def==7 and next.wt==7 and next.spd==10 and next.durability==31,"carry")
    Gear.recover(next)
    check(next.durability==35 and next.bag[0].durability==6 and u.bag[0].durability==0,"recover deep")
    check(l.wear(1,"armor","") and u.def==5 and u.wt==4,"strip")
    var healer: Dictionary = party[3].duplicate(true)
    healer.kind = "staff"
    healer.durability = 1
    check(Gear.spend_staff(healer) and not Gear.spend_staff(healer) and not Gear.spend_staff(u),"staff")
    Gear.loan([u],c)
    Gear.loan([u],c)
    check(u.bag.size()==3 and not l.unpack(1,1),"loan once")
    Gear.finish(u,c)
    check(u.bag.size()==1,"loan return")
    check(l.unpack(1,0) and l.swap_weapon(2,1),"share")
    var unarmed: Dictionary = Trial.roster()[0]
    unarmed.weapon = ""
    unarmed.allowed_kinds = ["bow"]
    unarmed.hp = 1
    Gear.loan([unarmed],c)
    check(unarmed.weapon=="训练弓" and unarmed.min_range==2,"emergency weapon")
    check(Gear.use(unarmed,0) and Gear.use(unarmed,0),"emergency medicine")
    Gear.loan([unarmed],c)
    check(unarmed.bag.is_empty(),"loan cannot refill")
    Gear.finish(unarmed,c)
    check(unarmed.weapon=="" and not unarmed.has("loan_weapon"),"return borrowed weapon")


func _initialize() -> void:
    var army := Trial.roster().slice(0,3)
    Growth.prepare(army)
    party = {1:army[0],2:army[1],3:army[2]}
    l.start(5,party,c,{},Callable())
    weapons()
    wear()
    combat()
    print("equipment ",count," checks, failures ",failures)
    quit(int(failures > 0))
