extends SceneTree

const View = preload("res://camp/collection.gd")
const Ledger = View.Ledger
const Gear = View.Gear
const Catalog = View.Catalog
const Roster = Gear.Careers.Roster
const Combat = preload("res://core/combat/combat.gd")
var checks := 0
var failures := 0
var ledger := Ledger.new()
var camp := {"gold":2000000}
var party := {}
var stats := {}


func check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error(label)


func unit(role: String) -> Dictionary:
    var u := Roster.make(1,Vector2i.ZERO)
    u.role = role
    u.flying = Gear.Careers._flying(role)
    Gear.qualify(u)
    Gear.prepare(u)
    return u


func shape(key: String, item: Array) -> String:
    var category := Catalog.category(key,item)
    if item.size()>3:
        return str([item[3],item.slice(6),Catalog.SCHOOLS.get(key,""),key in Catalog.ARCANE])
    if category in ["armor","accessory"]:
        return category+JSON.stringify(Catalog.WEAR[key][4])
    if category=="mount":
        return str(Catalog.MOUNTS[key].slice(2))
    if category=="rune":
        return category+JSON.stringify(Catalog.RUNES[key])
    if Catalog.REMEDIES.has(key):
        return str(Catalog.REMEDIES[key])
    return key


func weapon(key: String, item: Array) -> void:
    var roles := {"sword":"剑圣","lance":"枪术大师","axe":"狂战士","bow":"神射手","fist":"拳术大师",
        "reason":"大贤者","light":"主教","dark":"咒术师","ancient":"破誓者","magic":"大贤者","staff":"圣者","dragon":"龙族战士"}
    var kind: String = Catalog.SCHOOLS.get(key,item[3])
    var u := unit(roles[kind])
    var w := Gear.build(key,item)
    if w.required>0:
        var skill := Gear.Weapons.school(u.role,w.kind)
        u.proficiency[skill] = w.required-1
        check(Gear.reason(u,w)!="",key+" rank guard")
        u.proficiency[skill] += 1
        Gear.qualify(u)
    if key in Catalog.SCHOOLS:
        var other := unit("主教" if kind!="light" else "大贤者")
        other.proficiency[Gear.Weapons.school(other.role,"magic")] = 600
        check(Gear.reason(other,w)!="",key+" school")
    party[1] = u
    check(Gear.reason(u,w)=="" and ledger.swap_weapon(1,-1,key),key+" equip")
    check(Gear.current(u)==w,key+" identity")
    var target := Roster.make(4,Vector2i.RIGHT)
    target.team = 1
    target.def = 2
    target.res = 1
    u.str = 8
    u.mag = 14
    for distance in range(1,5):
        target.pos.x = distance
        var result := Combat.preview(u,target,["....."])
        var can_hit: bool = item[10]<=distance and distance<=item[11]
        check(can_hit==not result.is_empty(),key+" reach")
        if can_hit:
            check(result.attacker.damage==item[6]+(13 if w.magic else 6),key+" forecast")
    if w.kind=="staff":
        check(Gear.spend_staff(u) and u.durability==item[5]-1,key+" staff")


func wear(key: String, category: String) -> void:
    var valid := false
    for role: String in ["骑士","重装骑士","圣骑士","飞马骑士","狮鹫骑士","龙骑士","魔法师","森林祭司"]:
        var u := unit(role)
        if not Gear.can_wear(u,key):
            continue
        party[1] = u
        var original := u.duplicate(true)
        check(ledger.wear(1,category,key),key+" wear")
        check(not u.gear_bonus.is_empty(),key+" effective")
        if category=="mount":
            check(u.flying==(key in Catalog.AIR) and u.mov==Catalog.MOUNTS[key][2],key+" movement")
        var once := u.duplicate(true)
        Gear.apply(u)
        check(u==once,key+" idempotent")
        check(ledger.wear(1,category,"") and u==original,key+" restore")
        valid = true
        break
    check(valid,key+" reachable")


func consumable(key: String, category: String) -> void:
    var u := unit("王族剑士")
    party[1] = u
    if category=="rune":
        var w := Gear.current(u)
        check(ledger.rune(1,key) and Gear.current(u)!=w,key+" attach")
        check(not ledger.rune(1,key) and ledger.rune(1,"") and Gear.current(u)==w,key+" detach")
    elif category=="book":
        var kind := key.trim_suffix("_text") if key.ends_with("_text") else "sword"
        var roles := {"sword":"骑士","lance":"骑士","axe":"战士","bow":"猎人","fist":"格斗士",
            "reason":"魔法师","light":"主教","dark":"咒术师","staff":"神官"}
        u = unit(roles[kind])
        party[1] = u
        var before: int = u.proficiency[kind]
        check(ledger.study(1,key) and u.proficiency[kind]>before and camp.inventory[key]==0,key+" train")
    elif key in Gear.SUPPLIES:
        check(ledger.pack_item(1,key),key+" pack")
        if Catalog.REMEDIES.has(key):
            check(not Gear.use(u,0),key+" no waste")
            u.hp = 1
            u.durability = 1
        check(Gear.use(u,0) and not Gear.use(u,0),key+" consume once")
    else:
        u.level = 10
        u.role = "骑士"
        u.id = 3
        var target := "圣骑士" if key=="promotion" else "剑士"
        check(Ledger.Desk.change(u,camp,17,target).ok,key+" certificate")


func catalog() -> void:
    var names := {}
    var fingerprints := {}
    var keys := ledger.goods.keys()
    check(keys.size()>=300 and keys.size()<=350,"budget")
    check(Catalog.FAMILIES.size()==8 and Catalog.MOUNTS.size()==24,"mounts")
    var breeds := []
    for family: String in Catalog.FAMILIES:
        for key: String in Catalog.FAMILIES[family]:
            check(Catalog.MOUNTS.has(key) and key not in breeds,key+" unique breed")
            breeds.append(key)
    for key: String in keys:
        var item: Array = ledger.goods[key]
        var category := Catalog.category(key,item)
        stats[category] = stats.get(category,0)+1
        var signature := shape(key,item)
        check(not names.has(item[0]) and not fingerprints.has(signature),key+" duplicates "+str(fingerprints.get(signature)))
        names[item[0]] = true
        fingerprints[signature] = key
        check(not Catalog.summary(key,item).is_empty() and item[1]>0,key+" info")
        var copy: Dictionary = party[1].duplicate(true)
        check(not View.preview(party[1],key,item).is_empty() and copy==party[1],key+" preview pure")
        var stage: int = item[2]
        ledger.cleared = stage-1
        check(ledger.available(key)==0 and not ledger.trade(key,true),key+" early")
        ledger.cleared = stage
        check(ledger.available(key)!=0 and ledger.trade(key,true) and camp.collection.has(key),key+" source")
        if Catalog.requirement(key)>0:
            check(Catalog.source(key,item)=="远行商队" and not ledger.trade(key,true),key+" rare")
        ledger.cleared = 16
        if item.size()>3:
            weapon(key,item)
        elif category in Gear.SLOTS:
            wear(key,category)
        else:
            consumable(key,category)
    check(camp.collection.size()==keys.size(),"complete")
    print(stats)


func sources() -> void:
    var l := Ledger.new()
    var c := {"gold":50000}
    var u := unit("骑士")
    u.armor = "shield"
    u.bag = [{"supply":"potion","loan":true},Gear.build("dart",l.goods.dart)]
    var members := {1:u}
    l.start(16,members,c,{},Callable())
    check(c.collection.size()==2 and c.collection.has("shield") and c.collection.has("dart"),"legacy")
    check(not l.trade("courier",true),"merchant guard")
    for key: String in ["potion","kit","torch","key"]:
        check(l.trade(key,true) and l.trade(key,false),"buy and sell")
    check(c.collection.size()==6 and l.trade("courier",true) and l.trade("courier",false),"six unlock")
    check(l.available("crest")==0 and l.available("courier")==0,"higher gate")
    l.start(16,members,c,{},Callable())
    check(l.available("courier")==0 and c.collection.size()==7,"reload")
    l.start(17,members,c,{},Callable())
    check(l.available("courier")==1,"restock")
    check(not Gear.can_wear(u,"ember") and not Gear.can_wear(u,"fortress"),"wrong class")


func reforge() -> void:
    var l := Ledger.new()
    var u := unit("剑士")
    var c := {"gold":10000,"ore":50,"rare":5}
    u.career.reserve.append({"item_key":"needle","rune":"edge"})
    l.start(10,{1:u},c,{},Callable())
    check(c.collection=={"needle":true,"edge":true},"reserve and rune migration")
    u.proficiency.sword = 80
    check(l.trade("sword",true) and l.swap_weapon(1,-1),"iron sword")
    for i in 3:
        check(l.smith(1,true) and c.collection.size()==3,"no variant")
    check(l.branch(1,"twilight") and u.magic and u.max_range==2 and u.forge==1,"arcane branch")
    check(c.collection.has("twilight") and c.collection.size()==4,"record branch")
    for kind: String in Catalog.REFORGE:
        for key: String in Catalog.REFORGE[kind]:
            check(l.goods[key][3]==kind and l.goods[key][2]<=8,"branch type "+key)


func _initialize() -> void:
    reforge()
    sources()
    party[1] = unit("骑士")
    ledger.start(16,party,camp,{},Callable())
    catalog()
    print("collection ",checks," checks, failures ",failures)
    quit(int(failures!=0))
