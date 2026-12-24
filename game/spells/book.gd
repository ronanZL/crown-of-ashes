extends RefCounted

const Gear = preload("res://camp/gear.gd")
const Arts = preload("res://skills/arts.gd")
const Weapons = Gear.Weapons

# 名称、学派、最低熟练、开放章、次数、最小/最大距离、效果、威力、命中、元素。
# bolt 使用当前法器本身的面板与射程。个人条目另受 TALENTS 限制。
const TABLE := {
    "bolt":["魔弹","magic",0,0,-1,1,2,"attack",0,90,""],
    "fire":["火球术","reason",0,2,15,1,2,"attack",4,90,"fire"],
    "wind":["风刃","reason",0,2,15,1,2,"attack",3,95,"wind"],
    "spark":["雷击","reason",30,4,10,1,2,"attack",6,80,"storm"],
    "ice":["冰锥","reason",30,5,8,1,2,"attack",5,85,"ice"],
    "blaze":["爆炎","reason",80,6,6,1,2,"attack",9,80,"fire"],
    "cyclone":["龙卷风","reason",150,8,4,1,3,"attack",8,85,"wind"],
    "tempest":["雷暴","reason",250,11,2,3,8,"attack",12,70,"storm"],
    "meteor":["陨石","reason",400,14,2,3,10,"attack",15,70,"fire"],
    "radiance":["光矢","light",0,4,12,1,2,"attack",4,95,"light"],
    "eclipse":["蚀影","dark",0,5,12,1,2,"attack",5,90,"dark"],
    "leech":["汲血","dark",80,6,6,1,2,"attack",6,80,"dark"],
    "abyss":["深渊吞噬","dark",250,13,2,1,2,"attack",18,75,"dark"],
    "axis":["天衡刻印","ancient",0,8,5,1,3,"attack",10,90,"ancient"],
    "proof":["反证之光","reason",0,2,7,2,3,"attack",3,100,"storm"],
    "kiln":["熔炉回响","reason",80,4,5,1,2,"attack",8,90,"fire"],
    "beacon":["塔心微光","light",80,13,6,1,3,"attack",9,95,"light"],
    "chart":["星图落雷","reason",250,9,4,2,4,"attack",10,90,"storm"],
    "requiem":["安魂曲","dark",250,11,4,1,3,"attack",10,85,"dark"],
    "hex":["缄口咒","dark",80,6,6,1,2,"attack",6,90,"dark"],
    "mend":["祈愈","light",0,5,8,1,2,"heal",6],
    "cleanse":["净化","light",30,6,5,1,3,"purify"],
    "prayer":["无垢之泉","light",0,5,4,1,3,"heal",10],
    "shield":["光之屏障","light",80,8,4,1,3,"ward"],
    "grove":["万木之息","reason",150,14,4,1,4,"grove"],
    "bridge":["冰面","reason",80,8,3,1,3,"bridge"],
    "cover":["土垒","reason",30,5,5,1,2,"cover"],
    "breach":["碎岩","reason",150,9,3,1,3,"breach"],
    "warp":["折跃","ancient",0,8,2,1,2,"warp"],
    "swap":["易位","ancient",0,8,3,1,5,"swap"],
    "arc":["连弧","reason",80,8,5,2,3,"attack",7,85,"storm"],
    "vigil":["守夜祷文","light",80,10,3,1,5,"purify"],
    "night":["黑夜帷幕","dark",150,10,4,1,3,"attack",7,85,"dark"],
    "heal_staff":["治疗杖","staff",0,0,-1,1,1,"heal",8],
    "restore_staff":["祓除杖","staff",30,5,-1,1,2,"purify"],
    "ward_staff":["护卫杖","staff",80,6,-1,1,2,"ward"],
    "rescue_staff":["救援杖","staff",150,10,-1,2,6,"recall"],
    "warp_staff":["传送杖","staff",250,12,-1,1,1,"warp"]
}
# 选修课可消耗对应训练书、缴学费，或在任务实际发奖时由主控调用 learn。
const ELECTIVES := {"arc":"reason_text","vigil":"light_text","night":"dark_text"}
const TALENTS := {"axis":[1,10],"proof":[7,1],"kiln":[8,5],"prayer":[10,5],
    "beacon":[18,15],"grove":[19,15],"chart":[23,15],"requiem":[28,15],"hex":[34,5]}
const ADVANCED := ["blaze","cyclone","tempest","meteor","abyss","axis","kiln","beacon","chart","requiem"]
const STRATEGIC := ["tempest","meteor","abyss"]
const AREA := ["meteor","blaze"]
const STATUS := {"night":"weak","ice":"slow","eclipse":"curse","axis":"brand","requiem":"weak","hex":"blind"}
const EFFECT := {"heal":"恢复生命","purify":"清除可净化异常","ward":"双防 +4 至下个己方阶段",
    "grove":"在草地生成森林","bridge":"将空河格冻结为通道","cover":"在草地筑掩体，按树林结算",
    "breach":"击破可破坏的石墙","warp":"将友军送到施法者周围五格内的空地",
    "swap":"与友军交换位置","recall":"将友军拉到身边空地"}
const HINT := {"night":"攻击 -3","ice":"攻速 -4","eclipse":"魔防 -5","axis":"回避 -15","requiem":"攻击 -3",
    "hex":"命中 -20","leech":"吸收实际伤害的一半","abyss":"另耗 5 生命"}
const SCHOOL := {"reason":"理","light":"光","dark":"暗","ancient":"古代","staff":"杖","magic":"通用"}


static func caster(u: Dictionary) -> bool:
    return u.get("team",-1)==0 and not u.get("temporary",false) and u.get("id",0) in Gear.Careers.Roster.Data.MEMBERS


static func eligible(u: Dictionary, id: String, chapter: int) -> String:
    if not caster(u) or not TABLE.has(id):
        return "无此法术资格"
    var s: Array = TABLE[id]
    if chapter < s[3]:
        return "第 %d 章开放" % s[3]
    if TALENTS.has(id):
        var t: Array = TALENTS[id]
        if u.id!=t[0] or u.level<t[1]:
            return "个人天赋，需 Lv.%d" % t[1]
    var school := Weapons.school(u.role,s[1])
    if school not in Weapons.allowed(u.role):
        return "当前职业无法使用此学派"
    if id!="bolt" and s[2]>0:
        var rank: String = Weapons.status(u,u.role)[school].rank if u.has("career") else Gear.Careers.rank(u,school)
        if Weapons.GRADES.find(rank)<Weapons.POINTS.find(s[2]):
            return "需要%s %s" % [SCHOOL[school],Gear.Catalog.RANK[s[2]]]
    return ""


static func capacity(u: Dictionary, id: String) -> int:
    var s: Array = TABLE[id]
    var bonus := 0
    if u.id==7 and u.level>=25 and s[7]=="attack" and id not in ADVANCED:
        bonus = 2
    return s[4]+bonus


static func learn(u: Dictionary, id: String, chapter: int) -> bool:
    if id=="bolt" or not eligible(u,id,chapter).is_empty() or TABLE[id][1]=="staff":
        return false
    var known: Array = u.get_or_add("spells",[])
    if id in known:
        return false
    known.append(id)
    return true


static func prepare(army: Array, chapter: int) -> void:
    Arts.prepare(army,chapter)
    for u: Dictionary in army:
        if not caster(u):
            continue
        Gear.Careers.prepare(u)
        if not u.has("career"):
            continue
        var known: Array = u.get_or_add("spells",[])
        var book: Dictionary = u.battle.get_or_add("grimoire",{"uses":{},"free":[],"active":""})
        for id: String in TABLE:
            if id=="bolt" or TABLE[id][1]=="staff":
                continue
            if id not in known and id not in ELECTIVES:
                learn(u,id,chapter)
            if id in known:
                book.uses.get_or_add(id,capacity(u,id))


static func staff(u: Dictionary) -> Dictionary:
    if u.kind=="staff":
        return u
    return u.get("staff",{})


static func free_cast(u: Dictionary,id: String) -> bool:
    if u.id!=7 or u.level<35 or id not in ADVANCED:
        return false
    var used: Array = u.battle.grimoire.free
    return used.size()<2 and id not in used


static func reason(u: Dictionary,id: String, initiating: bool=true) -> String:
    if not u.get("battle",{}).has("grimoire") or not TABLE.has(id):
        return "尚未准备法术"
    if not Arts.Catalog.ready(u) or (initiating and u.get("acted",false)):
        return "无法行动"
    if u.battle.get("silenced",false) or "silence" in u.battle.get("ailments",[]):
        return "沉默中"
    var why := eligible(u,id,u.battle.chapter)
    if not why.is_empty():
        return why
    var s: Array = TABLE[id]
    if s[1]=="staff":
        var stick := staff(u)
        if stick.get("kind")!="staff":
            return "需要实体杖"
        var required: int = stick.get("required",0)
        if stick.get("bound",0) not in [0,u.id] or Weapons.GRADES.find(Weapons.status(u,u.role).staff.rank)<Weapons.POINTS.find(required):
            return "杖资格不符"
        if stick.get("durability",0)<1:
            return "杖耐久不足"
        return ""
    if u.kind!="magic" or u.get("weapon","")=="":
        return "需装备法器"
    var school: String = Gear.Catalog.SCHOOLS.get(u.get("item_key",""),"")
    if school!="" and school!=Weapons.school(u.role,"magic"):
        return "法器学派不符"
    if u.get("required",0)>0 and Gear.reason(u,u)!="":
        return "法器熟练不足"
    if id=="bolt":
        return ""
    if id not in u.spells:
        return "尚未习得"
    if u.battle.grimoire.uses.get(id,0)<=0:
        return "法术次数不足"
    if id=="abyss" and u.hp<=5:
        return "需保留至少 1 生命"
    return ""


static func active(u: Dictionary) -> String:
    if u.get("kind")!="magic" or not u.get("battle",{}).has("grimoire"):
        return ""
    var id: String = u.battle.grimoire.active
    return "bolt" if id=="" else id


static func select(u: Dictionary,id: String) -> String:
    var why := reason(u,id)
    if why!="":
        return why
    if TABLE[id][7]!="attack":
        return "请选择地图目标"
    u.battle.grimoire.active = id
    return ""


static func actions(u: Dictionary) -> Array:
    var result := []
    if not u.get("battle",{}).has("grimoire"):
        return result
    var allowed := Weapons.allowed(u.role)
    for id: String in TABLE:
        var s: Array = TABLE[id]
        var is_staff: bool = s[1]=="staff"
        if id=="bolt" and Weapons.school(u.role,"magic") not in allowed:
            continue
        if is_staff and "staff" not in allowed:
            continue
        if id!="bolt" and not is_staff and id not in u.spells:
            if not TALENTS.has(id) or TALENTS[id][0]!=u.id:
                continue
        var uses: int = staff(u).get("durability",0) if is_staff else u.battle.grimoire.uses.get(id,-1 if id=="bolt" else 0)
        var reach := Vector2i(u.min_range,u.max_range) if id=="bolt" else Vector2i(s[5],s[6])
        var text := "%s　射程 %d–%d　" % [SCHOOL[s[1]],reach.x,reach.y]
        text += "杖耐久 %d" % uses if is_staff else ("无限" if uses<0 else "剩余 %d 次" % uses)
        if s[7]=="attack":
            if id!="bolt":
                text += "　基础威力 %d　命中 %d" % [s[8],s[9]]
            if id in AREA or id in STRATEGIC:
                text += "　仅主动单击，不可叠战技"
            if s[10]=="fire":
                text += "　点燃"
            if id in AREA:
                text += "　周围一格半伤"
            if id in HINT:
                text += "　"+str(HINT[id])
            if free_cast(u,id):
                text += "　首次减耗 1"
        else:
            text += "　"+str(EFFECT[s[7]])
        result.append({"id":id,"name":s[0],"description":text,"reason":reason(u,id),
            "range":reach,"uses":uses,"school":s[1],"effect":s[7],"selected":id==active(u),"advanced":id in ADVANCED})
    return result
