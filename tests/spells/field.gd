extends SceneTree

const G = preload("res://spells/grimoire.gd")
const Roster = G.Book.Gear.Careers.Roster
const ROWS := ["........","........","........","........"]
var failed := 0
var checks := 0


func check(value: bool,label: String) -> void:
    checks += 1
    if not value:
        failed += 1
        push_error(label)


func mage(id: int) -> Dictionary:
    var u := Roster.make(id,Vector2i.ZERO)
    u.proficiency = {"staff":250,"light":250,"reason":400}
    u.level = 35
    if id==1:
        u.role = "破誓者"
        u.kind = "magic"
        u.magic = true
        u.weapon = "遗迹星盘"
    return u


func staff() -> void:
    var a := mage(10)
    var b := Roster.make(3,Vector2i.RIGHT)
    var c := Roster.make(4,Vector2i(2,0))
    var army := [a,b,c]
    G.prepare(army,16)
    check(not G.cast(a,"heal_staff",b.pos,ROWS,army,{}).ok,"no waste")
    check(not G.cast(a,"cleanse",b.pos,ROWS,army,{}).ok,"no ailments")
    check(not G.cast(a,"heal_staff",a.pos,ROWS,army,{}).ok,"no self")
    a.hp -= 6
    b.battle.ailments = ["poison","blind","slow","story_lock"]
    c.hp -= 8
    b.max_hp = 60
    b.hp = 1
    var snapshot := army.duplicate(true)
    var plan := G.preview_map(a,"heal_staff",b.pos,ROWS,army,{})
    check(snapshot==army and plan.heal==a.mag+13,"preview")
    var result := G.cast(a,"heal_staff",b.pos,ROWS,army,{})
    check(result==plan and b.hp==plan.heal+1 and b.battle.ailments==["blind","story_lock"],"heal cleanse")
    check(a.hp==a.max_hp-1 and c.hp==c.max_hp-3,"halo")
    check(a.acted and a.staff.durability==24 and a.durability==25 and a.battle.grimoire.uses.mend==8,"staff fee")
    check(not G.cast(a,"restore_staff",b.pos,ROWS,army,{}).ok and a.staff.durability==24,"double action")
    a.acted = false
    b.battle.burning = true
    b.battle.silenced = true
    check(G.cast(a,"cleanse",b.pos,ROWS,army,{}).ok and b.battle.ailments==["story_lock"] and not b.battle.has("burning") and not b.battle.has("silenced"),"purify")
    check(a.battle.grimoire.uses.cleanse==4 and a.staff.durability==24,"spell fee")
    a.acted = false
    a.staff.durability = 0
    check(not G.cast(a,"heal_staff",b.pos,ROWS,army,{}).ok and not a.acted,"broken")
    G.Book.Gear.prepare(a)
    G.Book.Gear.wield(a,G.Book.Gear.build("staff",G.Book.Gear.Catalog.items().staff))
    check(G.cast(a,"ward_staff",b.pos,ROWS,army,{}).ok and a.durability==24 and a.staff.durability==0,"equipped staff")
    var enemy := Roster.make(4,Vector2i(1,1))
    enemy.id = 101
    enemy.team = 1
    enemy.str = 20
    army.append(enemy)
    G.prepare(army,16)
    var damage: int = G.preview(enemy,b,ROWS,army).attacker.damage
    G.reset_phase(army,1,1)
    check(b.battle.ward==4,"ward persists")
    G.reset_phase(army,0,2)
    check(G.preview(enemy,b,ROWS,army).attacker.damage==damage+4,"ward expires")


func travel() -> void:
    var a := mage(18)
    var b := Roster.make(2,Vector2i.RIGHT)
    var army := [a,b]
    var rows := ["...#....","..r.....","........"]
    G.prepare(army,14)
    var field := {"protected":[Vector2i(2,0)],"zones":{Vector2i(1,1):1}}
    var before := army.duplicate(true)
    for p: Vector2i in [Vector2i(-1,1),Vector2i(8,0),Vector2i.ZERO,b.pos,Vector2i(3,0),Vector2i(2,1),
            Vector2i(4,0),Vector2i(2,0),Vector2i(1,1),Vector2i(5,2)]:
        check(not G.cast(a,"warp_staff",b.pos,rows,army,field,p).ok and before==army,"illegal landing "+str(p))
    check(G.targets(a,"warp_staff",rows,army,field)==[b.pos],"ally selection")
    check(Vector2i(1,2) in G.targets(a,"warp_staff",rows,army,field,b.pos),"landing selection")
    b.acted = true
    check(G.cast(a,"warp_staff",b.pos,rows,army,field,Vector2i(1,2)).ok and b.pos==Vector2i(1,2) and b.acted,"warp")
    a.acted = false
    check(G.cast(a,"rescue_staff",b.pos,rows,army,field,Vector2i.DOWN).ok and b.pos==Vector2i.DOWN,"recall")
    a.acted = false
    b.hp = 1
    b.battle.ailments = ["blind","slow"]
    check(G.cast(a,"heal_staff",b.pos,rows,army,field).ok and b.battle.ward==2 and b.battle.ailments.is_empty(),"soul")
    var royal := mage(1)
    army[0] = royal
    G.prepare(army,14)
    b.battle.anchored = true
    check(not G.cast(royal,"swap",b.pos,rows,army,field).ok,"anchored")
    b.battle.erase("anchored")
    check(G.cast(royal,"swap",b.pos,rows,army,field).ok and b.pos==Vector2i.ZERO and royal.pos==Vector2i.DOWN,"swap")
    royal.acted = false
    check(G.cast(royal,"warp",b.pos,rows,army,field,Vector2i(0,2)).ok and b.pos==Vector2i(0,2),"ancient warp")


func terrain() -> void:
    var a := mage(19)
    var army := [a]
    var rows := ["..#.....",".r......","........"]
    var field := {}
    G.prepare(army,14)
    var wall := Vector2i(2,0)
    check(not G.cast(a,"breach",wall,rows,army,field).ok,"plot wall")
    field.breakable = [wall]
    var before := var_to_bytes([field,army])
    for id: String in ["breach","bridge","grove","cover"]:
        a.acted = false
        var pos: Vector2i = {"breach":wall,"bridge":Vector2i.ONE,"grove":Vector2i.RIGHT,"cover":Vector2i.DOWN}[id]
        check(G.cast(a,id,pos,rows,army,field).ok and a.acted,id)
    check(G.terrain(rows,field)==[".f......","fb......","........"] and rows[0]=="..#.....","overlay")
    var restored: Array = bytes_to_var(before)
    check(G.terrain(rows,restored[0])==rows and restored[1][0].battle.grimoire.uses.breach==3,"rewind")
    check(not G.Field.sight(Vector2i.ZERO,Vector2i.ONE,[".#","#."]),"corner")
    check(G.Field.sight(Vector2i.ZERO,Vector2i.ONE,[".#",".."]),"open corner")
    check(not G.Field.sight(Vector2i.ZERO,Vector2i(3,0),rows),"wall")
    var enemy := Roster.make(4,Vector2i(3,0))
    enemy.team = 1
    army.append(enemy)
    a.acted = false
    G.prepare(army,14)
    G.select(a,"cyclone")
    check(G.preview(a,enemy,rows,army).is_empty() and not G.preview(a,enemy,rows,army,"",false,field).is_empty(),"breach opens shot")
    field.visible = [a.pos]
    check(G.preview(a,enemy,rows,army,"",true,field).is_empty(),"fog")


func _initialize() -> void:
    staff()
    travel()
    terrain()
    print("spell field ",checks," checks, failures ",failed)
    quit(int(failed!=0))
