extends RefCounted

const Book = preload("res://spells/book.gd")
const NONE := Vector2i(-1,-1)
const NEGATIVE := ["broken","slow","blind","curse","brand","weak","poison","silence","burning"]
const LAND := [".","=","f","b"]


static func distance(a: Vector2i,b: Vector2i) -> int:
    return absi(a.x-b.x)+absi(a.y-b.y)


static func terrain(base: Array, field: Dictionary) -> Array:
    var rows := base.duplicate()
    var tiles: Dictionary = field.get("tiles",{})
    for p: Vector2i in tiles:
        if Book.Arts.Combat._on_board(p,rows) and rows[p.y][p.x]==tiles[p].from:
            var line: String = rows[p.y]
            rows[p.y] = line.left(p.x)+tiles[p].to+line.substr(p.x+1)
    return rows


static func valid(p: Vector2i,rows: Array,field: Dictionary) -> bool:
    return Book.Arts.Combat._on_board(p,rows) and p not in field.get("blocked",[]) and (
        not field.has("visible") or p in field.visible)


# 穿格线段。精确穿过角点时仅在两侧皆为墙时阻断。
static func sight(a: Vector2i,b: Vector2i,rows: Array) -> bool:
    if not Book.Arts.Combat._on_board(a,rows) or not Book.Arts.Combat._on_board(b,rows):
        return false
    var delta := (b-a).abs()
    var step := (b-a).sign()
    var p := a
    while p!=b:
        var moved := (p-a).abs()
        var test := (2*moved.x+1)*delta.y-(2*moved.y+1)*delta.x
        if test==0 and rows[p.y][p.x+step.x]=="#" and rows[p.y+step.y][p.x]=="#":
            return false
        if test<=0:
            p.x += step.x
        if test>=0:
            p.y += step.y
        if p!=b and rows[p.y][p.x]=="#":
            return false
    return true


static func at(p: Vector2i,army: Array) -> Dictionary:
    for u: Dictionary in army:
        if u.hp>0 and not u.get("rescued",false) and u.pos==p:
            return u
    return {}


static func region(p: Vector2i,field: Dictionary) -> int:
    return field.get("zones",{}).get(p,0)


static func statuses(u: Dictionary) -> Array:
    var battle: Dictionary = u.get("battle",{})
    var result := []
    for key: String in NEGATIVE:
        if key in battle.get("ailments",[]) or battle.get(key,false) or (key=="silence" and battle.get("silenced",false)):
            result.append(key)
    return result


static func _fail(message: String) -> Dictionary:
    return {"ok":false,"message":message}


static func plan(u: Dictionary,id: String,p: Vector2i,rows: Array,army: Array,field: Dictionary,dest: Vector2i) -> Dictionary:
    var why := Book.reason(u,id)
    if not why.is_empty():
        return _fail(why)
    var s: Array = Book.TABLE[id]
    var effect: String = s[7]
    if effect=="attack":
        return _fail("攻击法术请从交战菜单使用")
    if not is_same(u,at(u.pos,army)) or not valid(u.pos,rows,field) or not valid(p,rows,field):
        return _fail("目标不在可用区域")
    var dist := distance(u.pos,p)
    if dist<s[5] or dist>s[6] or region(u.pos,field)!=region(p,field):
        return _fail("超出施法范围")
    if not sight(u.pos,p,rows):
        return _fail("视线被墙壁阻挡")
    var target := at(p,army)
    var result := {"ok":true,"message":s[0],"effect":effect,"target":p,"dest":dest,
        "heal":0,"clean":[],"ward":0,"extra":{},"staff":s[1]=="staff"}
    var tile: String = rows[p.y][p.x]
    if effect in ["bridge","grove","cover","breach"]:
        if not target.is_empty() or p in field.get("protected",[]) or p in field.get("tiles",{}):
            return _fail("该格已占用或受保护")
        if effect=="breach" and (tile!="#" or p not in field.get("breakable",[])):
            return _fail("仅可击破标记的石墙")
        if effect=="bridge" and tile!="r":
            return _fail("请选择空河格")
        if effect in ["grove","cover"] and tile!=".":
            return _fail("请选择空草地")
        result.tile = {"from":tile,"to":{"bridge":"b","breach":"."}.get(effect,"f"),"effect":effect}
        return result
    if target.is_empty() or target.team!=u.team or not Book.Arts.Catalog.ready(target):
        return _fail("请选择存活且可行动的同伴")
    var b: Dictionary = target.get("battle",{})
    var negative := statuses(target)
    match effect:
        "heal":
            if target.hp>=target.max_hp or b.get("heal_block",false):
                return _fail("当前无法治疗")
            var amount: int = s[8]+u.mag
            if u.id in [10,18] and u.level>=5:
                amount += 5
            if u.id==10:
                if u.level>=15 and "poison" in negative:
                    result.clean.append("poison")
                    negative.erase("poison")
                if u.level>=25 and not negative.is_empty():
                    result.clean.append(negative[0])
                if u.level>=35 and not u.battle.get("prayer_used",false):
                    for ally: Dictionary in army:
                        if ally.team!=u.team or ally.id==target.id or not Book.Arts.Catalog.ready(ally):
                            continue
                        if ally.get("battle",{}).get("heal_block",false) or region(ally.pos,field)!=region(p,field):
                            continue
                        if ally.id==u.id or distance(ally.pos,p)==1:
                            result.extra[ally.id] = mini(5,ally.max_hp-ally.hp)
            if u.id==18:
                if u.level>=15 and target.hp*2<=target.max_hp:
                    amount += 5
                if u.level>=25:
                    result.ward = 2
                if u.level>=35 and target.hp*10<target.max_hp*3 and not u.battle.get("soul_used",false):
                    result.clean = negative
                    result.soul = true
            result.heal = mini(target.max_hp-target.hp,amount)
            result.message += "　恢复 %d 生命" % result.heal
        "purify":
            if negative.is_empty():
                return _fail("没有可净化的异常")
            result.clean = negative
        "ward":
            if b.get("ward",0)>=4:
                return _fail("护盾已生效")
            result.ward = 4
        "swap","recall","warp":
            if target.get("immovable",false) or b.get("anchored",false) or p in field.get("protected",[]):
                return _fail("目标无法移位")
            if effect=="swap":
                if u.get("immovable",false) or u.battle.get("anchored",false) or u.pos in field.get("protected",[]):
                    return _fail("施法者无法移位")
                if rows[u.pos.y][u.pos.x] not in LAND or tile not in LAND:
                    return _fail("交换位置不可通行")
                result.dest = u.pos
            else:
                var reach := 1 if effect=="recall" else 5
                if not valid(dest,rows,field) or dest in field.get("protected",[]) or region(dest,field)!=region(p,field):
                    return _fail("请选择同区域内可见落点")
                if distance(u.pos,dest)>reach or rows[dest.y][dest.x] not in LAND or not at(dest,army).is_empty():
                    return _fail("落点被占用、不可通行或过远")
                if not sight(u.pos,dest,rows):
                    return _fail("落点被墙壁阻挡")
    return result


static func apply(u: Dictionary,id: String,plan_data: Dictionary,army: Array,field: Dictionary) -> void:
    var p: Vector2i = plan_data.target
    var target := at(p,army)
    if plan_data.staff:
        Book.Gear.spend_staff(Book.staff(u))
    else:
        u.battle.grimoire.uses[id] -= 1
    if plan_data.has("tile"):
        field.get_or_add("tiles",{})[p] = plan_data.tile.duplicate()
    else:
        var b: Dictionary = target.get_or_add("battle",{})
        target.hp += plan_data.heal
        if plan_data.ward>0:
            b.ward = maxi(plan_data.ward,b.get("ward",0))
        for key: String in plan_data.clean:
            b.get("ailments",[]).erase(key)
            b.erase(key)
            if key=="silence":
                b.erase("silenced")
        if plan_data.get("soul",false):
            u.battle.soul_used = true
        if not plan_data.extra.is_empty():
            u.battle.prayer_used = true
            for ally: Dictionary in army:
                ally.hp += plan_data.extra.get(ally.id,0)
        if plan_data.effect in ["warp","recall","swap"]:
            target.pos = plan_data.dest
            if plan_data.effect=="swap":
                u.pos = p
    var school: String = Book.TABLE[id][1]
    Book.Gear.Careers.train(u,school,3 if plan_data.heal>0 else 2)
    u.acted = true
