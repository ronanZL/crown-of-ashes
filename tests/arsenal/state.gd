extends SceneTree

const Desk = preload("res://camp/career_desk.gd")
const Ledger = preload("res://camp/ledger.gd")
const Gear = Desk.Gear
const Careers = Desk.Careers
const Roster = Careers.Roster
var failures := 0
var checks := 0


func check(value: bool, label: String) -> void:
    checks += 1
    if not value:
        failures += 1
        push_error(label)


func equipment() -> void:
    var l := Ledger.new()
    var u := Roster.make(3,Vector2i.ZERO)
    u.level = 10
    var c := {"inventory":{"horse":1,"boots":1,"shield":1,"lance":1,"transfer":6,
        "light":1,"bronze_sword":1,"promotion":1},"gold":10000}
    l.start(10,{3:u},c,{"route9":"B","route_9":"A"},Callable())
    check(l.title(9)=="黄金的港口" and l.region(9)=="黄金港","route9")
    check(l.wear(3,"mount","horse") and l.wear(3,"accessory","boots") and l.wear(3,"armor","shield"),"loadout")
    check(l.swap_weapon(3,-1,"lance") and l.rune(3,"light"),"lance")
    u.durability = 11
    var weapon := Gear.current(u)
    var original := Careers.details(u)
    var snapshot := u.duplicate(true)
    var routes := Desk.options(u,c,11)
    check(u==snapshot and c.inventory.horse==0,"preview purity")
    for row: Dictionary in routes:
        if row.id == "剑士":
            check(row.returned==["王国战马"] and row.preview.loan,"return preview")
            check(Desk.change(u,c,11,row.id).ok and Careers.details(u)==row.preview,"preview matches")
    check(u.loan and u.item_key=="career_loan" and u.price==0 and u.rune=="" and not u.mounted,"borrow")
    check(c.inventory.horse==1 and l.resale(Gear.current(u))==0 and not l.smith(3,true),"no sale")
    u.durability = 8
    check(Desk.change(u,c,11,"骑士").ok and Gear.current(u)==weapon,"metadata intact")
    check(l.wear(3,"mount","horse") and Careers.details(u)==original,"round trip")
    check(Desk.change(u,c,11,"剑士").ok and u.durability==8,"no free refill")
    check(l.swap_weapon(3,-1,"bronze_sword") and not u.has("loan") and c.spares.size()==1,"return loan")
    check(Desk.change(u,c,11,"枪兵").ok and Gear.current(u)==weapon,"recover lance")
    check(l.rune(3,"") and c.inventory.light==1,"remove rune once")
    check(l.swap_weapon(3,0) and l.sell_spare(0) and not l.sell_spare(0),"one sale")
    check(Desk.change(u,c,11,"剑士").ok and u.item_key=="bronze_sword","restore purchased weapon")
    check(Desk.change(u,c,11,"枪兵").ok and u.item_key=="","sold weapon gone")
    check(Desk.change(u,c,11,"先锋骑士").ok and u.mounted and u.natural_mounted,"promotion")
    var next := Ledger.Growth.carry([u],[Roster.make(3,Vector2i.ZERO)])
    Gear.carry(u,next[0])
    check(Careers.details(next[0])==Careers.details(u) and next[0].wt==u.wt,"chapter carry")


func training() -> void:
    var l := Ledger.new()
    var u := Roster.make(7,Vector2i.ZERO)
    var c := {"inventory":{"book":1,"manual":1,"promotion":1}}
    l.start(8,{7:u,1:Roster.make(1,Vector2i.ZERO)},c,{},Callable())
    u.level = 10
    check(l.study(7,"book") and l.activity(1,7,"train"),"study")
    check(u.proficiency.reason==15 and u.mastery[u.role]==15 and not u.proficiency.has("magic"),"school")
    check(Desk.change(u,c,9,"大贤者").ok,"sage")
    u.proficiency.reason = 560
    check(l.study(7,"manual") and u.career.specialty=="reason","specialty")
    u.proficiency.staff = 600
    u.xp = 87
    Gear.qualify(u)
    check(u.rank_caps.magic==600 and u.rank_caps.staff==400 and u.xp==87,"single SS")
    var w := Gear.build("focus",l.goods.focus)
    w.required = 600
    check(Gear.reason(u,w)=="","magic SS")
    w.kind = "staff"
    check(Gear.reason(u,w)!="","second SS blocked")


func routes() -> void:
    for id: int in Roster.Data.MEMBERS:
        var u := Roster.make(id,Vector2i.ZERO)
        u.level = 10
        var c := {"inventory":{"promotion":1,"transfer":2,"lost_contract":1,"dragon_crystal":1},"toby_fist":true}
        Desk.supply(c,8)
        Gear.qualify(u)
        Gear.prepare(u)
        for row: Dictionary in Desk.options(u,c,8):
            var member := u.duplicate(true)
            var data := c.duplicate(true)
            check(not Desk.change(member,data,7,row.id).ok and member==u and data==c,"locked")
            var result := Desk.change(member,data,8,row.id)
            check(result.ok == row.reason.is_empty(),"gate "+row.id)
            if result.ok:
                check(Careers.details(member)==row.preview and data.inventory[Desk.ITEMS[row.certificate]]==row.count-1,row.id)
                if id == 1 and row.id == "誓约领主":
                    var prior := Careers.details(member)
                    check(Desk.change(member,data,8,"铁血君主").ok and Desk.change(member,data,8,row.id).ok,"repeat")
                    check(Careers.details(member)==prior and data.inventory.transfer==0,"no repeated reward")


func inventory() -> void:
    var c := {"inventory":{"promotion":1,"王权之证":0},"certificates":{"晋升之证":2,"龙血结晶":1}}
    Desk.supply(c,7)
    check(c.inventory=={"promotion":1,"royal":0,"dragon_crystal":1} and c.certificates.is_empty(),"legacy")
    Desk.supply(c,8)
    check(c.inventory.royal==1,"royal grant")
    var u := Roster.make(1,Vector2i.ZERO)
    u.level = 10
    c.in_battle = true
    check(not Desk.change(u,c,8,"誓约领主").ok and c.inventory.royal==1,"battle locked")
    c.in_battle = false
    check(Desk.change(u,c,8,"誓约领主").ok,"royal issue")
    Desk.supply(c,9)
    check(c.inventory.royal==0,"no second issue")


func _initialize() -> void:
    inventory()
    equipment()
    training()
    routes()
    print("arsenal state ",checks," checks, failures ",failures)
    quit(int(failures != 0))
