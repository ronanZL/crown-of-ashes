extends RefCounted

const Fields := preload("res://content/finale/fields.gd")
const Frontier := preload("res://content/frontier/scenarios.gd")
const STORY := {
    "17A":["北境远征","霜河山口","点烽火，通粮道，夺山口","点燃北岸烽火，打通南粮道，王子到山口。",
        "山口的守军烧了桥边的粮仓。","点火让后队看见渡口，粮车从南面绕行。","最后一辆粮车过了河。","今晚把锅架到城下。"],
    "18A":["冰封王座","双河冰堡","开冰闸，降吊桥，进内城","西南开闸，北楼放桥，击倒冰堡守将，王子进内城。",
        "冰下的水在涨，吊桥冻住了。","先泄水，再让北楼的人松开绞索。","桥板上的霜裂了。","能看见皇宫的灯了。"],
    "19A":["复仇的王冠","皇帝冬宫","取印，败皇帝，夺冠","取得御印，击败瓦尔德里克，王子取冠接管圣塔。",
        "冬宫里封存着历年的赈济书。","把那些信留着。今天我要亲手结束这场战争。","塔要新王签发下一份名单。","划掉孩子们的名字。改征魔力税。"],
    "17B":["唯一的旗帜","联军大营","下军令，拔帅旗，破军帐","在军令台决定军权，拔北旗，击倒联军统帅，王子进军帐。",
        "议会派人来收紧急军令了。","把印信送到阵前，我在那里答复他们。","联军的旗落了，东关却点起了火。","让斥候看清守关人的脸。"],
    "18B":["昨日的同伴","白石东关","破旗或开退路，夺东关","先喊话，再开退路或破旗可放行。直接击倒旧友将失去交涉机会。王子到东关。",
        "关前挂着我们旧日的布条。","把号角给我。隔着河，他们听得见。","东关的路空了。","把今日的姓名单独抄一份。"],
    "19B":["染血的黎明","反抗军总部","疏散停火或强攻，夺总部","疏散南北街、关两炮后王子到王座劝降。也可直接强攻，会杀死守方领袖。",
        "两门炮都已瞄准了总部。","街上还有人。没有我的命令不许开炮。","王座下堆着整箱空白的史册。","从今天起，这些事由王室记载。"],
    "17C":["无星之环","自由河港","联络船工和矿队，结盟","向南联络船工，向北联络矿队，王子到盟坛签约。",
        "船工要通航，矿工要知道山塌的真相。","把塔的记录带去。由他们决定要不要同行。","船舷上刻满了各镇的名字。","我的名字也刻在下面。"],
    "18C":["圣城陷落","圣城水道","开渠救囚，突破圣门","从北桥开渠，南牢释放囚徒，击倒裁决长，王子过圣门。",
        "圣门后有人敲击水管。","放干水渠，从底下打开牢门。","囚徒把门栓从里面抬起来了。","请他们在广场上等我读出契约。"],
    "19C":["无王之国","第一圣堂","破双印，败教皇，断契","解除血契与神谕封印，击败塞维兰，王子到圣坛解除契约。",
        "停塔以后，第一场霜会落到每个人的田里。","分发种粮。让各地自己决定来年种什么。","最后一座塔熄灭了。","把王宫的钥匙给学院。"],
    "17S":["被遗忘的第八人","无名工坊","取图组装，修复装置","北库取图，南库取限流器，王子到修复台重装装置。",
        "第八把椅子下面夹着半卷图纸。","把桌子拼起来。每个地区都该有一个座位。","七个指针一齐转向北方。","拆成三队，照着图上的频率打信号。"],
    "18S":["七塔共鸣","三重塔区","守护先行，七塔同守一轮","南队先稳六七塔，北队一二塔开中门，中队三至五塔。守到下一轮末。各区药站一次。",
        "三条路都走不通，塔顶还能看见彼此。","南面先亮灯，北面破门。中队等桥一开就过。","七座塔发出了同一个音。","现在，天衡能听到我们了。"],
    "19S":["群星之约","天衡中枢","限流分摊，撤权，改造核心","调好限流与分摊，王子撤销王权开门，击破天衡核心，王子在中枢改写命令。",
        "核心请求指定下一片牺牲区。","先给每一地设下界限。包括我的故乡。","它又问了一遍，谁有权越过界限？","没有人。把王室的密钥也删掉。"],
}
const BOSSES := {
    "17A":"山口督军","18A":"冰堡守将","19A":"瓦尔德里克",
    "17B":"联军统帅","18B":"关隘守将","19B":"总部卫队长",
    "17C":"河港税监","18C":"裁决长","19C":"塞维兰",
    "17S":"工坊守卫","18S":"共鸣卫士","19S":"天衡核心",
}
const LIMITS := {"17A":18,"18A":22,"19A":18,"17B":18,"18B":20,"19B":22,
    "17C":20,"18C":18,"19C":20,"17S":20,"18S":16,"19S":22}


static func narrative(key: String) -> Dictionary:
    var text: Array = STORY[key]
    var limit := "王子倒下或第%d轮末未完成则失败。" % LIMITS[key]
    return {"title":"第%s章　%s" % [key,text[0]],"location":text[1],"brief":text[2],
        "objective":text[3]+limit,"lead":1,
        "intro":[{"speaker":"传令兵","text":text[4]},{"speaker":"艾德里安","text":text[5]},
            {"speaker":"作战令","text":text[3]+limit}],
        "outro":[{"speaker":"书记官","text":text[6]},{"speaker":"艾德里安","text":text[7]}]}


static func absent(id: int, flags: Dictionary) -> bool:
    for prefix: String in ["dead_","refused_","retired_"]:
        if flags.get(prefix+"%02d" % id,false):
            return true
    return false


static func rebels(flags: Dictionary) -> Array:
    var ids := []
    for id: int in flags.get("rebels",[]):
        if id > 1 and id <= 34 and id != 18 and id not in ids and not absent(id,flags):
            if id not in flags.get("friends_returned",[]) and not _wrong_route(id,flags):
                ids.append(id)
    return ids


static func _wrong_route(id: int, flags: Dictionary) -> bool:
    return (id == 22 and flags.get("route9") == "B") or (id == 23 and flags.get("route9") == "A")


static func _slot(i: int, towers: bool) -> Vector2i:
    if towers:
        var lane := i % 3
        var n := floori(i / 3.0)
        return Vector2i(3-floori(n/3.0),lane*6+[1,0,2][n%3])
    return Vector2i(3-floori(i/7.0),[7,6,8,4,10,3,11][i%7])


static func _guard(id: int, pos: Vector2i, level: int, boss: String = "") -> Dictionary:
    var kind: String = ["sword","lance","bow","axe"][id%4] if boss.is_empty() else "captain"
    var unit := Frontier.soldier(kind,id,boss if boss != "" else "守军",pos,level)
    var bonus := 3 if boss != "" else 0
    unit.max_hp += floori(level*0.45)+bonus*3
    unit.hp = unit.max_hp
    unit.str += floori(level/5.0)+bonus
    unit.def += floori(level/8.0)+bonus
    unit.res += floori(level/6.0)
    unit.skl += 6
    unit.spd += 4
    if boss != "":
        unit.rank = "boss"
        unit.mov = 0
    return unit


static func deploy(key: String, party: Array, flags: Dictionary, make: Callable) -> Array:
    var towers := key == "18S"
    var level: int = [27,31,35][int(key.left(2))-17]
    var old := rebels(flags) if key.ends_with("B") else []
    var prior := {}
    var ids := [1]
    for unit: Dictionary in party:
        var id: int = unit.id
        if unit.team != 0 or id < 1 or id > 34 or unit.get("temporary",false):
            continue
        prior[id] = unit
        if id in ids or absent(id,flags) or id in old or (key.ends_with("B") and id == 18):
            continue
        if flags.get("departed_%02d" % id,false) and id not in flags.get("friends_returned",[]):
            continue
        if _wrong_route(id,flags):
            continue
        if id in [22,23] and (45-id) in ids:
            continue
        if ids.size() < 20:
            ids.append(id)
    if key == "19B":
        for id: int in flags.get("friends_returned",[]):
            if id in ids or id <= 1 or id > 34 or id == 18 or absent(id,flags) or ids.size() >= 20:
                continue
            if _wrong_route(id,flags) or (id in [22,23] and 45-id in ids):
                continue
            if flags.get("frozen_allies",{}).has(id):
                prior[id] = flags.frozen_allies[id]
                ids.append(id)
    var army := []
    for id: int in ids:
        var pos := _slot(army.size(),towers)
        var ally: Dictionary = prior[id].duplicate(true) if prior.has(id) else make.call(id,pos)
        ally.erase("battle")
        ally.pos = pos
        ally.hp = ally.max_hp
        ally.acted = false
        army.append(ally)
    while towers and army.size() < 12:
        var i := army.size()
        var helper := _guard(41+i,_slot(i,true),level)
        helper.name = "塔区工兵"
        helper.temporary = true
        army.append(helper)
    if towers:
        for ally: Dictionary in army:
            ally.tower_zone = floori(ally.pos.y/6.0)
        for lane in 3:
            for n in 3:
                army.append(_guard(101+lane*3+n,Vector2i([8,13,18][n],lane*6+n),level))
        return army
    var grid := Fields.terrain(key,flags)
    var occupied := {}
    for site: Array in Fields.SITES[key]:
        occupied[Fields.pos(site)] = true
    var goal := Fields.pos(Fields.SITES[key].back())
    var boss_pos := goal+Vector2i.RIGHT
    occupied[boss_pos] = true
    if key == "18B":
        var posts := []
        for x in [15,16,17]:
            for y in [3,11,6,8,2,12,7,4,10,1,13,0,14,5,9]:
                var p := Vector2i(x,y)
                if grid[y][x] != "#" and not occupied.has(p):
                    posts.append(p)
        for id: int in old:
            var pos: Vector2i = posts.pop_front()
            var enemy: Dictionary = make.call(id,pos)
            var frozen: Dictionary = prior.get(id,flags.get("frozen_allies",{}).get(id,{}))
            if not frozen.is_empty():
                for stat: String in ["level","max_hp","str","mag","skl","spd","luck","def","res","con"]:
                    enemy[stat] = frozen.get(stat,enemy[stat])
            enemy.hp = enemy.max_hp
            enemy.team = 1
            enemy.mov = 0
            enemy.former_ally = true
            army.append(enemy)
            occupied[pos] = true
    var serial := 101
    for x in [7,11,16]:
        for y in [2,6,9,12]:
            var p := Vector2i(x,y)
            if grid[y][x] in ["r","#"] or occupied.has(p):
                continue
            army.append(_guard(serial,p,level))
            serial += 1
    army.append(_guard(120,boss_pos,level,BOSSES[key]))
    return army
