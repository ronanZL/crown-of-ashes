extends RefCounted

const Tales = preload("res://epilogue/tales.gd")
const WORLD := {
    "A":["复仇的王冠","帝国的王座空了。阿尔维亚的新王废止儿童献祭，七塔改收魔力税。边境的田地依然一年比一年贫瘠。","塞维兰保住了旧制度。伊蕾娜将最后一封劝谏信退回王宫，从此与儿子决裂。","雪夜，侍从送来一份封境令。页脚空着，和父王当年留下的那张一模一样。艾德里安将笔搁在了纸边。"],
    "B":["染血的黎明","五方的粮仓归入同一本账。饥民领到了粮食，提出异议的人却从议事厅走进了牢房。","教皇失去权力，伊蕾娜仍在被追捕。王室史官奉命改写开战的缘由，民间却传抄着另一部历史。","王都响起了庆典的钟声。人群深处，一个失去亲人的孩子握紧木剑，重复着艾德里安当年立下的复仇誓言。"],
    "C":["无王之国","七塔熄灭后的头一个冬天，粮食只够分到雪落。各地自己推举代表，为一车麦子争论到天明。","伊蕾娜参与修订自治公约。旧王宫改成学院，第一次开课时，讲堂里还摆着救荒的粥锅。","艾德里安以旅行者的身份回到王都。守门人请他把名字写在访客簿上，他微笑着填满了那一小格。"],
    "S":["群星之约","第八位英雄的提案终于写进新约。五方限制魔法用量，共担灾害，王室交还世袭特权和独占契约的力量。","伊蕾娜加入重建队。塞维兰放弃长生，第一次向旁人询问，明年春天还要等多久。","艾德里安走进雾民村。风把麦浪推到他的靴边，手中的剑安静无声。他弯下腰，听见了谷粒相碰的声音。"]
}
const STATUS := {"alive":"归来","hurt":"负伤","dead":"阵亡","missing":"失联","enemy":"决裂",
    "left":"离队","retired":"隐退","prison":"拘禁","exile":"流放","rebel":"反抗军"}
const KIN := {1:[18],18:[1],2:[3],3:[2],13:[20],20:[13]}
const WEIGHT := {"C":1,"B":2,"A":3,"A★":4,"S":5}
const TOKENS := {103:"白蔷薇银戒",110:"黎光双环",116:"双面金币",119:"雾林种子吊坠",121:"赤龙鳞坠"}
var party: Dictionary
var camp: Dictionary
var flags: Dictionary
var route: String
var states := {}
var pairs := {}
var entries: Array[Dictionary] = []
var mourned := {}


func flag(key: String, id: int) -> bool:
    return bool(flags.get("%s_%02d" % [key,id],false))


func who(id: int) -> String:
    return Tales.PEOPLE[id][0]


func key(a: int, b: int) -> int:
    return mini(a,b)*100+maxi(a,b)


func add(group: String, title: String, body: String, label: String, ids: Array = []) -> void:
    entries.append({"group":group,"title":title,"text":body,"label":label,"ids":ids})


func status(id: int) -> String:
    var u: Dictionary = party.get(id,{})
    var recorded: String = flags.get("status_%02d" % id,u.get("ending_status",""))
    if flag("dead",id) or u.get("dead",false) or recorded=="dead" or (id==2 and flags.get("roland_sacrificed",false)):
        return "dead"
    if flag("missing",id) or recorded=="missing":
        return "missing"
    if route=="B" and id==18:
        var fate: String = flags.get("lisette_fate",recorded)
        return fate if fate in ["prison","exile","dead"] else "rebel"
    if flag("enemy",id) or flag("broken",id) or recorded=="enemy":
        return "enemy"
    if flag("left",id) or recorded=="left":
        return "left"
    if route=="B" and id==2:
        if flags.get("roland_retired",false) or recorded=="retired":
            return "retired"
        if flags.get("kept_emergency_power",false):
            var support: String = pairs.get(102,{}).get("rank","")
            return "retired" if support in ["A","A★"] and flags.get("purge_stopped",false) else "rebel"
    if recorded in STATUS and recorded!="alive":
        return recorded
    if not party.has(id):
        return "missing"
    if flag("injured",id) or flag("wounded",id) or u.get("injury",0) or u.get("wounded",false) or u.get("rest",0):
        return "hurt"
    return "alive"


func available(id: int) -> bool:
    return states.get(id,"") in ["alive","hurt","retired"]


func read_pairs() -> void:
    for row: Dictionary in camp.get("ending_pairs",[]):
        var a: int = row.get("a",0)
        var b: int = row.get("b",0)
        if a==b or not states.has(a) or not states.has(b):
            continue
        var k := key(a,b)
        var rank: String = row.get("rank","")
        if rank in ["A*","A+","A☆"]:
            rank = "A★"
        var path: String = str(row.get("path","")).to_lower()
        if not Tales.PAIRS.has(k) or rank not in WEIGHT:
            continue
        var cap: String = Tales.PAIRS[k][0]
        if rank=="S" and (cap!="S" or path in ["friend","friendship","family","mentor","友情","亲情","师徒"]):
            continue
        if rank=="A★" and cap=="A":
            continue
        if pairs.has(k) and WEIGHT[pairs[k].rank]>=WEIGHT[rank]:
            continue
        pairs[k] = {"a":mini(a,b),"b":maxi(a,b),"rank":rank,"path":path}
    pairs.sort()
    var slots := {}
    for k: int in pairs.keys():
        var p: Dictionary = pairs[k]
        if p.rank not in ["S","A★"]:
            continue
        var cap := 1 if p.rank=="S" else 2
        var a := str(p.a)+str(p.rank)
        var b := str(p.b)+str(p.rank)
        if slots.get(a,0)>=cap or slots.get(b,0)>=cap:
            pairs.erase(k)
            continue
        slots[a] = slots.get(a,0)+1
        slots[b] = slots.get(b,0)+1


func build(members: Dictionary, data: Dictionary, decisions: Dictionary) -> Dictionary:
    party = members
    camp = data
    flags = decisions
    route = flags.get("route","A")
    if not WORLD.has(route):
        route = "A"
    states = {}
    pairs = {}
    entries = []
    mourned = {}
    for id in range(1,35):
        if id==1 or party.has(id) or flag("joined",id) or (flag("dead",id) and not flag("refused",id)) or flags.has("status_%02d" % id):
            states[id] = ""
    read_pairs()
    var counts := {"total":states.size(),"lost":0,"hurt":0,"away":0,"tasks":0,"lovers":0,"stars":0,"kills":0}
    for id: int in states:
        states[id] = status(id)
        if id==1 and not party.has(1) and not flag("dead",1) and not flags.has("status_01"):
            states[id] = "alive"
        match states[id]:
            "dead": counts.lost += 1
            "hurt": counts.hurt += 1
            "alive": pass
            _: counts.away += 1
        if completed(id):
            counts.tasks += 1
        counts.kills += int(party.get(id,{}).get("kills",0))
    var world: Array = WORLD[route]
    var text: String = world[1]+"\n"+world[2]
    if route=="B":
        text += "\n" + ("地方议会另推代表，接续反抗军的旗帜。" if states.get(18) in [null,"dead","missing"] else "莉赛特率领的反抗军留下了一份未经删改的名单。")
    add("终局",world[0],text,"艾瑟兰大陆　·　"+route)
    if available(1):
        add("主角",who(1),world[3]+loss(1)+task(1),"王储的最后一页",[1])
    for rank: String in ["S","A★"]:
        for k: int in pairs:
            var p: Dictionary = pairs[k]
            if p.rank!=rank:
                continue
            if rank=="S":
                counts.lovers += 1
            else:
                counts.stars += 1
            if available(p.a) and available(p.b) and p.path not in ["broken","enemy","决裂"] and not flags.get("broken_%02d_%02d" % [p.a,p.b],false):
                pair_entry(k,p)
    for id: int in states:
        if id==1 or not available(id):
            continue
        var u: Dictionary = party.get(id,{})
        var role: String = u.get("role","军团成员")
        var label := "%s　·　%s" % [role,STATUS[states[id]]]
        if u.has("level"):
            label += "　Lv.%d" % u.level
        add("行迹",who(id),solo(id),label,[id])
    for id: int in states:
        if not available(id):
            aftermath(id)
    for k: int in pairs:
        var p: Dictionary = pairs[k]
        if p.rank in ["S","A★"] and not (states[p.a]=="dead" or states[p.b]=="dead") and (
                not available(p.a) or not available(p.b) or p.path in ["broken","enemy","决裂"] or flags.get("broken_%02d_%02d" % [p.a,p.b],false)):
            add("遗憾",who(p.a)+"与"+who(p.b),"两人曾经约好战后再见。军团的记录到此为止，那份约定仍留在旧信里。",Tales.PAIRS[k][1],[p.a,p.b])
    return {"route":route,"name":world[0],"counts":counts,"entries":entries,"states":states}


func completed(id: int) -> bool:
    return flag("personal",id) or flag("quest",id) or party.get(id,{}).get("personal_done",false)


func task(id: int) -> String:
    var p: Array = Tales.PEOPLE[id]
    return "\n《%s》\n%s" % [p[2],p[5]] if completed(id) else ""


func solo(id: int) -> String:
    var text: String = Tales.PEOPLE[id][4]
    if id==2:
        text = {"A":"罗兰接管近卫，头一条军令便是让每支巡逻队都记熟城里的疏散路。",
            "B":"罗兰解下了近卫的肩章，再也没有走进那间议事厅。",
            "C":"旧王宫的第一堂剑术课由罗兰执教。他把木剑一柄柄递给平民的孩子。",
            "S":"罗兰把领队的哨子留给了年轻人，牵着老马回乡养老。"}[route]+"\n"+text
    if id==3 and states.get(2)=="dead":
        text += "\n父亲的遗信一直藏在她的护腕里，折痕已经磨白。"
    if id==18:
        text = {"A":"莉赛特在御前辅政，逐笔核对魔力税的去向。","B":"",
            "C":"莉赛特当选地方代表，带着受灾村庄的意见回到旧王宫。",
            "S":"莉赛特受托监督七塔。她坚持每座塔都向所在的村镇公开读数。"}[route]+"\n"+text
    if id==21 and route=="C":
        text += "\n她推动帝国地方改革，第一批民选粮官就在北境上任。"
    if id==25 and route=="S":
        text += "\n在北境的重建工地，他按村民投票通过的顺序修复水渠。"
    if states[id]=="hurt":
        text = "终战的伤让归期推迟了几个月。康复后，"+text
    if states[id]=="retired":
        text = who(id)+"交还了职印，退居乡间。"+str(Tales.PEOPLE[id][4])
    return text+loss(id)+task(id)


func loss(id: int) -> String:
    for p: Dictionary in pairs.values():
        if p.rank=="S" and id in [p.a,p.b]:
            var other: int = p.a if id==p.b else p.b
            if states[other]=="dead":
                if flag("mourned",other):
                    return "\n在纪念墙前道别后，"+who(id)+"终于拆开了"+who(other)+"留下的最后一封信。"
                return "\n此后的每次重逢，"+who(id)+"都会给"+who(other)+"留一把空椅。"
    return ""


func pair_entry(k: int, p: Dictionary) -> void:
    var pair: Array = Tales.PAIRS[k]
    var text: String = pair[2]
    if k==121:
        text += "\n"+str({"A":"第一场两国和谈，就在粮仓门前举行。","B":"故国的急信送来时，她仍坚持让他听完北境的反对声。",
            "C":"两人分赴各地推动改革，靠驿站交换沿途的见闻。","S":"他们把两国的第一份共担账目挂在了村口。"}[route])
    if p.rank=="S":
        var adult: bool = Tales.PEOPLE[p.a][1] >= 18 and Tales.PEOPLE[p.b][1] >= 18
        if p.path in ["unmarried","不婚","distance","异地"]:
            text += "\n他们保留了各自的生活，也把每年重逢的日子写进了两本日历。"
        else:
            text += "\n"+("战后，" if adult else "多年后，等两人都成年了，")+"两人在亲友的见证下举行了婚礼。"
            if 3 in [p.a,p.b]:
                if states.get(2)=="dead":
                    text += "艾琳娜在婚礼上读了父亲的遗信。"
                elif available(2):
                    text += "罗兰替女儿理好衣领，退到客人中间。"
        if TOKENS.has(k):
            text += "\n信物　"+str(TOKENS[k])
    add("相守" if p.rank=="S" else "羁绊",who(p.a)+"与"+who(p.b),text,p.rank+"　·　"+str(pair[1]),[p.a,p.b])


func witness(id: int) -> int:
    var best := 0
    var priority := 0
    for other: int in states:
        if other==id or not available(other):
            continue
        var p: Dictionary = pairs.get(key(id,other),{})
        var score: int = WEIGHT.get(p.get("rank",""),0)
        if other in KIN.get(id,[]):
            score = maxi(score,5)
        if p.get("rank")=="S":
            score = 6
        if score > priority:
            priority = score
            best = other
    return best


func aftermath(id: int) -> void:
    var u: Dictionary = party.get(id,{})
    var state: String = states[id]
    if state!="dead":
        var line: String = {"missing":"最后一封信没有回音。军团仍留着此人的归队登记页。",
            "left":"交还军徽后，此人离开了队列。最后一次点名没有等到回应。",
            "enemy":"曾经并肩作战的人站到了对面。那段同行的旧事仍保留在军团档案中。",
            "rebel":"告别旧日同伴后，加入了反抗军。","prison":"在重兵看守下度过了战后的岁月。",
            "exile":"离开国境，踏上漫长的流放之路。"}[state]
        if id==18 and route=="B":
            line = "反抗军总部失守，莉赛特没有再回到哥哥的队伍。"+("她的名字仍留在反抗军的旗帜上。" if state=="rebel" else line)
        if id==2 and route=="B" and state=="rebel":
            line = "罗兰拒绝再替新政权执剑，带着一队近卫投向了反抗军。"
        add("离散",who(id),line,STATUS[state],[id])
        return
    var lines: Array[String] = []
    if u.has("joined_chapter"):
        lines.append("加入于第 %d 章" % u.joined_chapter)
    if u.has("role"):
        lines.append("最后职业　"+str(u.role))
    if u.has("kills"):
        lines.append("击破 %d 人" % u.kills)
    var place: String = flags.get("death_place_%02d" % id,u.get("death_place",""))
    if id==2 and flags.get("roland_sacrificed",false):
        place = "王都档案区"
    if place!="":
        lines.append("长眠于"+place)
    var author := witness(id)
    var words := "军团记录　愿后来的人念出这个名字。"
    if author!=0:
        words = who(author)+"留言　「"+who(id)+"，我把你那一页留着。等有人问起，我会从头讲起。」"
        if pairs.get(key(id,author),{}).get("rank")=="S":
            words = who(author)+"留言　「约好的地方我去过了。连你的那一份风景，我也记住了。」"
        elif id==2 and author==3:
            words = "艾琳娜留言　「父亲，我已经能守住自己的身后了。」"
    lines.append(words)
    var relic: String = u.get("relic",Tales.PEOPLE[id][3])
    if relic!="—":
        lines.append("纪念墙封存　"+relic)
    for k: int in pairs:
        var p: Dictionary = pairs[k]
        if id in [p.a,p.b] and p.rank=="S" and not mourned.has(k):
            var partner: int = p.a if id==p.b else p.b
            var token: String = TOKENS.get(k,"婚约信物")
            if states[partner]=="dead":
                lines.append("两人的%s合并展出。" % token)
            elif available(partner):
                lines.append(who(partner)+"保管着"+token+"。")
            mourned[k] = true
    add("悼念",who(id),"\n".join(lines),"阵亡　·　军团纪念墙",[id])
