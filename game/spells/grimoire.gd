extends RefCounted

const Book = preload("res://spells/book.gd")
const Field = preload("res://spells/field.gd")
const Exchange = preload("res://spells/exchange.gd")
const Arts = Book.Arts
const NONE = Field.NONE


static func prepare(army: Array,chapter: int) -> void:
    Book.prepare(army,chapter)


static func learn(u: Dictionary,id: String,chapter: int) -> bool:
    var added := Book.learn(u,id,chapter)
    if added and u.get("battle",{}).has("grimoire"):
        u.battle.grimoire.uses.get_or_add(id,Book.capacity(u,id))
    return added


static func courses(u: Dictionary,camp: Dictionary,chapter: int) -> Array:
    var result := []
    if not Book.caster(u):
        return result
    var fee := 450 if u.id==7 and u.level>=15 else 600
    for id: String in Book.ELECTIVES:
        var key: String = Book.ELECTIVES[id]
        var why := Book.eligible(u,id,chapter)
        if id in u.get("spells",[]):
            why = "已经习得"
        elif camp.get("in_battle",false) or u.has("battle"):
            why = "仅限战前整备"
        result.append({"id":id,"name":Book.TABLE[id][0],"reason":why,"fee":fee,
            "book":key,"stock":camp.get("inventory",{}).get(key,0)})
    return result


static func study(u: Dictionary,camp: Dictionary,chapter: int,id: String,use_book: bool) -> bool:
    for row: Dictionary in courses(u,camp,chapter):
        if row.id!=id or row.reason!="":
            continue
        if (use_book and row.stock<=0) or (not use_book and camp.get("gold",0)<row.fee):
            return false
        if not learn(u,id,chapter):
            return false
        if use_book:
            camp.inventory[row.book] -= 1
        else:
            camp.gold -= row.fee
        return true
    return false


static func actions(u: Dictionary) -> Array:
    return Book.actions(u)


static func select(u: Dictionary,id: String) -> String:
    return Book.select(u,id)


static func art_actions(u: Dictionary) -> Array:
    var actor := u.duplicate(true)
    Exchange.project(actor,{},[],{},true)
    var result := Arts.actions(actor)
    var id := Book.active(u)
    if id!="":
        for item: Dictionary in result:
            var why := Book.reason(u,id)
            if why!="":
                item.reason = why
            elif Exchange.restricted(id):
                item.reason = "此法术不可叠加战技"
            if Book.free_cast(u,id):
                item.description += "　过目不忘减耗 1 次"
    return result


static func range_for(u: Dictionary,art_id: String="") -> Vector2i:
    var id := Book.active(u)
    if id!="" and (Book.reason(u,id)!="" or (art_id!="" and Exchange.restricted(id))):
        return Vector2i.ZERO
    var actor := u.duplicate(true)
    Exchange.project(actor,{},[],{},true)
    return Arts.range_for(actor,art_id)


static func preview(a: Dictionary,d: Dictionary,rows: Array,army: Array,
        art_id: String="",assist: bool=true,field: Dictionary={}) -> Dictionary:
    return Exchange.run(a,d,rows,army,null,art_id,assist,field)


static func resolve(a: Dictionary,d: Dictionary,rows: Array,army: Array,rng: RandomNumberGenerator,
        art_id: String="",assist: bool=true,field: Dictionary={}) -> Array:
    if rng==null:
        return []
    return Exchange.run(a,d,rows,army,rng,art_id,assist,field).get("steps",[])


static func commit(army: Array,events: Array) -> void:
    Exchange.commit(army,events)


static func terrain(rows: Array,field: Dictionary) -> Array:
    return Field.terrain(rows,field)


# 普通攻击法术列可命中的敌格。地图指令列目标格，传送和救援传入同伴位置后列落点。
static func targets(u: Dictionary,id: String,rows: Array,army: Array,field: Dictionary,
        ally: Vector2i=NONE) -> Array[Vector2i]:
    var cells: Array[Vector2i] = []
    if Book.reason(u,id)!="":
        return cells
    var board := terrain(rows,field)
    if Book.TABLE[id][7]=="attack":
        var spell: Array = Book.TABLE[id]
        var near: int = u.min_range if id=="bolt" else spell[5]
        var far: int = u.max_range if id=="bolt" else spell[6]
        if not Field.valid(u.pos,board,field):
            return cells
        for enemy: Dictionary in army:
            var distance := Field.distance(u.pos,enemy.pos)
            if enemy.team==u.team or enemy.hp<=0 or enemy.get("rescued",false) or distance<near or distance>far:
                continue
            if Field.valid(enemy.pos,board,field) and Field.region(enemy.pos,field)==Field.region(u.pos,field) and Field.sight(u.pos,enemy.pos,board):
                cells.append(enemy.pos)
        return cells
    var move: bool = Book.TABLE[id][7] in ["warp","recall"]
    if move and ally==NONE:
        for actor: Dictionary in army:
            if actor.team==u.team and actor.id!=u.id and actor.pos!=NONE and actor.hp>0 and Field.distance(u.pos,actor.pos)<=Book.TABLE[id][6]:
                if not targets(u,id,rows,army,field,actor.pos).is_empty():
                    cells.append(actor.pos)
        return cells
    var reach: int = Book.TABLE[id][6] if not move else (1 if Book.TABLE[id][7]=="recall" else 5)
    for y in range(maxi(0,u.pos.y-reach),mini(board.size(),u.pos.y+reach+1)):
        for x in range(maxi(0,u.pos.x-reach),mini(board[y].length(),u.pos.x+reach+1)):
            var cell := Vector2i(x,y)
            if Field.distance(u.pos,cell)>reach:
                continue
            if Field.plan(u,id,ally if move else cell,board,army,field,cell if move else NONE).ok:
                cells.append(cell)
    return cells


static func preview_map(u: Dictionary,id: String,p: Vector2i,rows: Array,army: Array,
        field: Dictionary,dest: Vector2i=NONE) -> Dictionary:
    return Field.plan(u,id,p,terrain(rows,field),army,field,dest)


static func cast(u: Dictionary,id: String,p: Vector2i,rows: Array,army: Array,
        field: Dictionary,dest: Vector2i=NONE) -> Dictionary:
    var plan := preview_map(u,id,p,rows,army,field,dest)
    if plan.ok:
        Field.apply(u,id,plan,army,field)
    return plan


static func reset_phase(army: Array,team: int,turn: int) -> void:
    var fresh := []
    for u: Dictionary in army:
        var b: Dictionary = u.get_or_add("battle",{})
        var stamp := Vector2i(turn,team)
        if b.get("spell_phase")==stamp:
            continue
        fresh.append(u)
        b.spell_phase = stamp
        if u.team==team:
            b.erase("ward")
            b.erase("prayer_used")
            b.erase("refunded")
            if b.get("burning",false) and not b.get("immune",false) and u.hp>1:
                u.hp = maxi(1,u.hp-3)
        else:
            b.erase("burning")
    Arts.reset_phase(fresh,team)
