extends RefCounted

const Roster = preload("res://progression/roster.gd")
const Growth = preload("res://progression/growth.gd")
const Gear = preload("res://camp/gear.gd")
const LEVEL := [1,2,3,5,5,7,9,12,12,14,17,17,19,21,23,27,27,27,31,35]
# 首访窗口后的当代整备，含最后一次可见的整备章节。
const WINDOWS := {
    4:[2,3,"铁匠送来了补好的炉钳，请求随军。"],
    5:[2,3,"猎屋的姑娘沿着车辙赶上了队伍。"],
    32:[3,4,"亚修想再看一遍军团的剑术。"],
    11:[6,7,"凯尔带来了牢房里最后一串钥匙。"],
    33:[6,7,"玛蒂尔达带来一张按期发饷的新契约。"],
    12:[7,8,"托比扛着小斧头，请求加入守卫队。"],
    34:[7,8,"西格带着仅存的研究笔记来找王子。"],
    14:[9,10,"雷欧带着地下竞技场的账册赶到。"],
    15:[9,10,"卢修斯请求核对礼拜堂留下的证据。"],
    16:[10,12,"芙蕾雅提出投资商路，亲自带队护送。"],
    17:[10,12,"莎琳愿意用巡演作掩护，查访失踪者。"],
    20:[10,15,"将军接受监督复职，仍须履行赎罪承诺。"],
}


static func offers(chapter: int, party: Dictionary, flags: Dictionary) -> Array:
    var list := []
    for id: int in WINDOWS:
        var w: Array = WINDOWS[id]
        if chapter < w[0] or chapter > w[1] or party.has(id):
            continue
        if flags.get("dead_%02d"%id,false) or flags.get("refused_%02d"%id,false) or flags.get("joined_%02d"%id,false):
            continue
        if id in [16,17,20] and id not in flags.get("march_visitors",[]):
            continue
        if id == 20 and not flags.get("gareth_review",false):
            continue
        if id == 15 and not (party.has(10) or flags.get("church_proof",false)):
            continue
        var text: String = Roster.make(id,Vector2i.ZERO).name
        list.append({"id":"visit%d" % id,"member":id,"text":text,"impact":w[2],"last":chapter==w[1]})
    return list


static func invite(id: int, chapter: int, members: Dictionary, camp: Dictionary, flags: Dictionary) -> String:
    for row: Dictionary in offers(chapter,members,flags):
        if row.member != id:
            continue
        var unit := Roster.make(id,Vector2i.ZERO)
        var desired: int = LEVEL[mini(chapter+1,19)] - (4 if id in [12,32] else 2)
        Growth.prepare([unit])
        while unit.level < desired:
            unit.level += 1
            Growth._grow(unit,camp.seed_value,{})
        Gear.prepare(unit)
        Gear.qualify(unit)
        members[id] = unit
        camp.order.append(id)
        flags["joined_%02d"%id] = true
        if id == 20:
            flags.gareth_reinstated = true
        var note: String = "%s 已%s　Lv.%d" % [unit.name,"在监督下复职" if id==20 else "加入军团",unit.level]
        camp.journal.append(note)
        return note
    return "对方已离开或加入军团。"
