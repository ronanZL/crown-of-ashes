extends RefCounted

const Book = preload("res://skills/bond_book.gd")
const Catalog = preload("res://skills/catalog.gd")
const RANK := ["初识","C","B","A","A★","S"]
const NEED := [0,30,80,150,220]
const INITIAL := {"1-2":1,"1-3":1,"2-3":2,"13-20":1}
const TYPES := {"love":"恋爱或友情","star":"至交","special":"特殊","story":"剧情","common":"默契"}
const STATES := {"here":"在队","away":"离队","enemy":"敌对","lost":"失联","dead":"阵亡","broken":"决裂","rest":"休养"}
const GATES := {
    "1-25":["truce","investigation","trial","enemy_sword"],
    "24-25":["truce","investigation","trial","reconciled"],
}
const BATTLE := {"deploy":3,"near":2,"close":1,"attack":2,"dance":2,"assist":2,"heal":3,"rescue":3,"drop":3,"cover":5}
const CAMP := {"meal":5,"walk":5,"train":5,"gift":8}
const POLICIES := {"active":"积极","normal":"常规","danger":"危急","lethal":"致命","off":"禁止"}
const TOKENS := {"1-3":"白蔷薇银戒","1-10":"黎光双环","1-16":"双面金币","1-19":"雾林种子吊坠","1-21":"赤龙鳞坠"}
const CONFESS := {
    "1-3":"艾琳娜：我把枪交给父亲保管了。现在，只有从小陪你爬树的我。你愿意和我一起回去吗？",
    "1-10":"塞西莉亚：我想在收容所旁边留一扇亮着的窗，等你一起回家。你愿意吗？",
    "1-16":"芙蕾雅：我把婚约退给了商会。没有筹码，也没有期限。你愿意和我共度一生吗？",
    "1-19":"米蕾雅：等这些种子长成树林，我还想牵着你的手。你呢？",
    "1-21":"薇洛妮卡：我不会放弃故乡，也不愿放开你的手。你愿意和我一起面对明天吗？",
    "3-32":"亚修：练剑的时候我总盼着你来。现在才敢承认，我想见你，哪怕今天根本不用练剑。",
    "3-21":"薇洛妮卡：那匹白马的脚步声，我在云里也认得。今晚可以陪我一起走回营地吗？",
    "10-19":"米蕾雅：我把你的名字也轻轻念给了树林。你愿意听听我许下的心愿吗？",
    "10-11":"凯尔：这回没带开锁的工具。我想亲口问你，愿不愿意让我走进你的生活？",
    "16-17":"莎琳：我可以去任何地方了。可我最想做的，是留在你身边。你呢？",
    "11-16":"凯尔：今天我不赌。即使你说不，我也想让你知道我有多喜欢你。",
    "7-19":"诺埃尔：我算过泉水改道的日子，却算不出你来的日子。你愿意和我约好明年春天吗？",
    "21-31":"莉蒂亚：我飞过了那道山脊，最想见的人还是你。你愿意和我结伴飞下去吗？",
    "4-5":"莉娅：我在村口挑了块地，离林子和炉子都近。你想不想来看看我们以后的家？",
    "4-8":"奥菲莉娅：我终于算清那天为什么手抖了。你一走近，我就忘了量杯上的刻度。",
    "5-31":"莉蒂亚：从天上看见那条白带时，我总是第一个想到你。以后落地时，我能来找你吗？",
    "5-17":"莎琳：剧团明早要走，今晚我只想为你唱。听完这首歌，能告诉我你的心意吗？",
    "6-33":"玛蒂尔达：我的雇佣期满了。要是明天我还来桥头，你愿意当作一场约会吗？",
    "6-15":"卢修斯：我每次归队都先找你的枪旗。你愿意在休沐日也和我同行吗？",
    "7-13":"菲奥娜：我还是会发抖，可这句话我能说完。我喜欢你。你呢？",
    "8-34":"西格：你把我的名字写在自己旁边，那天我高兴了一整夜。以后也能这样吗？",
    "8-23":"伊莎贝尔：听证结束了。我却还想找个理由请你共进晚餐。你愿意来吗？",
    "9-28":"莫尔迦娜：汤留了一碗，你却总等我收工才喝。我也想有机会等你回家。",
    "9-22":"多里安：从前我总找理由去你的粥棚帮忙。今天我想问，能不能单独请你吃顿饭？",
    "11-17":"莎琳：旧海报后面有一排小字，写的是你的名字。我想当面告诉你为什么。",
    "12-13":"菲奥娜：明年量身高的时候，你还愿意和我站在一起吗？我想做你最喜欢的那个人。",
    "12-32":"亚修：你送我的木剑我一直留着。等长大了，我们还一起去冒险，好吗？",
    "14-33":"玛蒂尔达：我替你缝了那么多次拳套，有一回还故意缝慢了。我舍不得你走。",
    "14-15":"卢修斯：今天不用出操。要不要试着跟我从日出走到日落，就我们两个人？",
    "15-34":"西格：庭上你替我作证，庭下我也想让你知道我的真心。我喜欢你。",
    "22-28":"莫尔迦娜：病房的灯熄了，我却还想和你说说话。今晚陪我走一段好吗？",
    "23-24":"阿尔文：念完证词的时候，我在人群里找到了你。走出法庭以后，我还能牵你的手吗？",
    "23-33":"玛蒂尔达：欠薪都结清了，可我还想每天和你碰面。你也有这样的心思吗？",
    "24-28":"莫尔迦娜：碑上的字都刻完了。等春天到了，你愿意陪我种些花，也给我们自己种一些吗？",
}


static func key(a: int, b: int) -> String:
    return "%d-%d" % [mini(a,b), maxi(a,b)]


static func prepare(camp: Dictionary, members: Dictionary, chapter: int) -> void:
    var r: Dictionary = camp.get_or_add("relationships", {})
    for field: String in ["joined","states","pairs","events","memories","battle"]:
        r.get_or_add(field, {})
    for raw: Variant in members:
        var id := int(raw)
        if id < 1 or id > 34:
            continue
        var u: Dictionary = members[raw]
        if u.get("temporary", false) or u.get("team", 0) != 0:
            continue
        r.joined.get_or_add(str(id), u.get("joined_chapter", chapter))
        r.states.get_or_add(str(id), "dead" if u.get("dead",false) else "here")


static func state(camp: Dictionary, id: int) -> String:
    return camp.get("relationships",{}).get("states",{}).get(str(id),"")


static func set_state(camp: Dictionary, id: int, status: String) -> bool:
    if status not in STATES or state(camp,id) in ["","dead","broken"]:
        return false
    camp.relationships.states[str(id)] = status
    return true


static func single(camp: Dictionary, enabled: bool) -> void:
    # 只隐藏尚未确定的恋爱选择，已有终段关系永不解除。
    camp.relationships.single = enabled


static func tactics(u: Dictionary) -> Dictionary:
    var arts: Dictionary = u.get("arts",{})
    var battle: Dictionary = u.get("battle",{})
    return {"guard":arts.get("guard","normal"),"assist":arts.get("assist",true),
        "reserve":arts.get("reserve",0),"priority":arts.get("priority",[]).duplicate(),
        "cover":arts.get("cover",true),"remaining":int(not battle.get("assisted",false)),
        "covered":battle.get("covered",false),"saved":battle.get("saved",false)}


static func configure(camp: Dictionary, u: Dictionary, priority_ids: Array, policy: String,
        assist: bool, reserve: int = 0, cover: bool = true) -> bool:
    if policy not in POLICIES or priority_ids.size() > 2 or reserve < 0 or state(camp,u.id) != "here":
        return false
    var selected := []
    for id: int in priority_ids:
        if not _present(camp,u.id,id) or id in selected:
            return false
        selected.append(id)
    var arts: Dictionary = u.get_or_add("arts",{})
    arts.merge({"priority":selected,"guard":policy,"assist":assist,"reserve":reserve,"cover":cover},true)
    return true


static func milestone(camp: Dictionary, event: String) -> bool:
    if event not in ["truce","investigation","trial","enemy_sword","reconciled","memory_restored","hospital"]:
        return false
    camp.relationships.events[event] = true
    return true


static func mourn(camp: Dictionary, survivor: int, deceased: int) -> String:
    if state(camp,survivor) != "here" or state(camp,deceased) != "dead":
        return ""
    var r: Dictionary = camp.relationships
    var k := key(survivor,deceased)
    var p := _pair(r,k)
    if p.rank < 1 or p.has("memorial"):
        return ""
    p.memorial = Book.NAMES[survivor] + "：" + Book.NAMES[deceased] + "，我把你的名字刻在这里。"
    if p.rank == 5:
        p.memorial += "我们约好一起走的路，我会走完。"
    elif k in Book.PAIRS:
        p.memorial += "我还记得那天你说的话。「" + Book.PAIRS[k][3] + "」，我不会忘。"
    p.history.append(p.memorial)
    r.pairs[k] = p
    return p.memorial


static func _known(camp: Dictionary, a: int, b: int) -> bool:
    return a != b and state(camp,a) != "" and state(camp,b) != ""


static func _present(camp: Dictionary, a: int, b: int) -> bool:
    return a != b and state(camp,a) == "here" and state(camp,b) == "here"


static func _pair(r: Dictionary, k: String) -> Dictionary:
    var rank: int = INITIAL.get(k,0)
    return r.pairs.get(k, {"rank":rank,"points":NEED[rank],"path":"","seen":{},"history":[]})


static func _rate(r: Dictionary, a: int, b: int) -> int:
    var late := maxi(r.joined[str(a)], r.joined[str(b)])
    return 200 if late >= 14 else (150 if late >= 10 else (125 if late >= 5 else 100))


static func _slots(r: Dictionary, id: int, rank: int) -> int:
    var left := 1 if rank == 5 else 2
    for k: String in r.pairs:
        if r.pairs[k].rank == rank and str(id) in k.split("-"):
            left -= 1
    return left


static func _tag(k: String) -> String:
    if k in ["2-3","1-18","13-20","13-18"]:
        return "亲情"
    if k in ["1-2","4-12","27-32","25-30","14-32","32-33"]:
        return "师徒"
    return "守望" if k in ["1-3","1-10","1-19","1-21","6-9","9-22","10-18","12-20","1-25","24-25"] else "挚友"


static func _options(r: Dictionary, k: String, p: Dictionary, row: Array) -> Array:
    var a: int = row[0]
    var b: int = row[1]
    var rank: int = p.rank
    if rank >= 4 or (rank == 3 and row[2] == "story"):
        return []
    var reason := ""
    if p.points < NEED[rank+1]:
        reason = "还需%d点" % (NEED[rank+1] - p.points)
    elif k in GATES:
        for i in range(rank+1):
            if not r.events.get(GATES[k][i],false):
                reason = "需推进调查、审判与个人任务"
    if rank < 3:
        return [{"id":"read","name":"阅读 " + RANK[rank+1],"reason":reason}]
    var love: bool = row[2] == "love" and p.path not in ["friend","refused"] and not r.get("single",false)
    love = love and _slots(r,a,5) > 0 and _slots(r,b,5) > 0
    if love and p.path == "":
        return [{"id":"friend","name":"只做朋友","reason":""},{"id":"court","name":"倾诉心意","reason":""}]
    if love:
        if p.path == "confirm":
            return [{"id":"reject","name":"确认拒绝，本周目仅保留友情","reason":""},
                {"id":"cancel","name":"返回","reason":""}]
        if p.path == "proposal":
            return [{"id":"accept","name":"确认建立 S，本周目锁定","reason":""},
                {"id":"later","name":"暂缓","reason":""},{"id":"decline","name":"拒绝…","reason":""}]
        return [{"id":"ask","name":"告白","reason":reason},{"id":"friend","name":"改走友情","reason":""}]
    if _slots(r,a,4) <= 0 or _slots(r,b,4) <= 0:
        reason = "一方已有两位 A★"
    return [{"id":"star","name":"缔结 A★ · " + _tag(k),"reason":reason}]


static func info(camp: Dictionary, a: int, b: int) -> Dictionary:
    if not _known(camp,a,b):
        return {}
    var r: Dictionary = camp.relationships
    var k := key(a,b)
    var row: Array = Book.PAIRS.get(k,[a,b,"common","战场默契",[]])
    var p := _pair(r,k)
    var data: Dictionary = r.battle.get("pairs",{}).get(k,{})
    var rank: int = p.rank
    var ceiling := 3 if row[2] in ["common","story"] else 4
    var active := _present(camp,a,b)
    var choices := []
    if active and k in Book.PAIRS:
        choices = _options(r,k,p,row)
    var path: String = p.path
    if rank == 3 and row[2] == "love" and (r.get("single",false) or _slots(r,a,5) == 0 or _slots(r,b,5) == 0):
        path = "friend"
    var rate := _rate(r,a,b)
    var duo_gate: String = {"21-25":"trial","26-29":"memory_restored","28-34":"hospital"}.get(k,"")
    var duo_ready: bool = active and k in Book.DUOS and rank >= (4 if k in GATES else 3)
    duo_ready = duo_ready and (duo_gate == "" or r.events.get(duo_gate,false))
    return {"key":k,"a":a,"b":b,"names":[Book.NAMES[a],Book.NAMES[b]],"title":row[3],
        "type":row[2],"category":TYPES[row[2]],"rank":RANK[rank],"level":rank,"points":p.points,
        "path":path,"active":active,"next":NEED[rank+1] if rank < ceiling else 0,"states":[STATES[state(camp,a)],STATES[state(camp,b)]],
        "choices":choices,"rate":rate,"limit":floori(15*rate/100.0),"earned":data.get("total",0),
        "sources":data.get("sources",{}).duplicate(),"tag":_tag(k) if rank >= 4 else "",
        "duo":Book.DUOS.get(k,[]).duplicate(),"duo_ready":duo_ready,"memorial":p.get("memorial",""),
        "token":TOKENS.get(k,"") if rank == 5 else "",
        "s_free":mini(_slots(r,a,5),_slots(r,b,5)),"star_free":mini(_slots(r,a,4),_slots(r,b,4))}


static func list(camp: Dictionary, id: int = 0, include_common: bool = false) -> Array:
    var result := []
    for a in range(1,35):
        if state(camp,a) == "":
            continue
        for b in range(a+1,35):
            if id != 0 and id != a and id != b:
                continue
            if state(camp,b) != "" and (include_common or key(a,b) in Book.PAIRS):
                result.append(info(camp,a,b))
    return result


static func replay(camp: Dictionary, a: int, b: int) -> Array:
    if not _known(camp,a,b):
        return []
    var k := key(a,b)
    var p := _pair(camp.relationships,k)
    if k not in Book.PAIRS:
        return p.history.duplicate()
    var row: Array = Book.PAIRS[k]
    var lines := []
    for i in mini(3,p.rank):
        lines.append(RANK[i+1] + " · " + Book.NAMES[row[i%2]] + "：" + row[4][i]
            + "\n" + Book.NAMES[row[1-i%2]] + "：" + row[5][i])
    lines.append_array(p.history)
    return lines


static func choose(camp: Dictionary, a: int, b: int, action: String) -> Dictionary:
    var view := info(camp,a,b)
    for option: Dictionary in view.get("choices",[]):
        if option.id != action:
            continue
        if option.reason != "":
            return {"ok":false,"text":option.reason}
        var r: Dictionary = camp.relationships
        var k: String = view.key
        var row: Array = Book.PAIRS[k]
        var p := _pair(r,k)
        var line: String = option.name
        match action:
            "read":
                p.rank += 1
                r.pairs[k] = p
                return {"ok":true,"text":replay(camp,a,b).back()}
            "friend":
                p.path = "friend"
                line = "我们做一辈子的朋友吧。"
            "court":
                p.path = "court"
                line = "等营地安静下来，有些话我想单独对你说。"
            "ask":
                p.path = "proposal"
                line = CONFESS[k]
            "later":
                p.path = "court"
                line = "请再给我一点时间。等我准备好，一定亲口答复你。"
            "decline":
                p.path = "confirm"
                line = "确认拒绝将永久关闭这段恋情，保留友情与点数。"
            "cancel": p.path = "proposal"
            "reject":
                p.path = "refused"
                line = "我珍惜你这个朋友，但不能答应这份感情。"
            "star","accept":
                p.rank = 5 if action == "accept" else 4
                p.path = "love" if p.rank == 5 else "friend"
                line = RANK[p.rank] + " · " + Book.NAMES[row[1]] + "：" + row[4][3]
                if p.rank == 5:
                    line += "\n" + Book.NAMES[row[0]] + "：我也喜欢你。我愿意。"
        if action not in ["decline","cancel"]:
            p.history.append(line)
        r.pairs[k] = p
        return {"ok":true,"text":line}
    return {"ok":false,"text":"当前无法选择"}


static func begin(camp: Dictionary, battle_id: String) -> void:
    if battle_id != "" and camp.relationships.battle.get("id","") != battle_id:
        camp.relationships.battle = {"id":battle_id,"pairs":{},"attacks":{}}


static func award(camp: Dictionary, a: int, b: int, source: String, token: String, value: int = 0) -> int:
    if not _present(camp,a,b) or token.is_empty():
        return 0
    var r: Dictionary = camp.relationships
    var k := key(a,b)
    var p := _pair(r,k)
    var rate := _rate(r,a,b)
    var stamp := source + "/" + token
    var delta := 0
    if source in BATTLE:
        if r.battle.is_empty() or (source == "heal" and value <= 0):
            return 0
        var data: Dictionary = r.battle.pairs.get_or_add(k,{"seen":{},"sources":{},"total":0})
        var group := source
        if source in ["near","close"]:
            group = "distance"
        if source in ["rescue","drop","deploy"]:
            token = "once"
        stamp = group + "/" + token
        if data.seen.has(stamp):
            return 0
        data.seen[stamp] = true
        var prev: int = data.sources.get(source,0)
        data.sources[source] = prev + BATTLE[source]
        delta = floori(data.sources[source]*rate/100.0) - floori(prev*rate/100.0)
        delta = mini(delta, floori(15*rate/100.0)-data.total)
        data.total += delta
    else:
        if p.seen.has(stamp):
            return 0
        match source:
            "meal","walk","train","gift":
                var base: int = CAMP[source] if source != "gift" else clampi(value,0,8)
                var sums: Dictionary = p.get_or_add("base",{})
                var prev: int = sums.get(source,0)
                sums[source] = prev + base
                delta = floori(sums[source]*rate/100.0) - floori(prev*rate/100.0)
            "story": delta = clampi(value,5,20)
            "conflict": delta = -mini(p.points,clampi(absi(value),5,30))
            "memory":
                if r.joined[str(a)] < 14 or token not in ["1","2"]:
                    return 0
                var memories: Dictionary = r.memories.get_or_add(str(a),{})
                if memories.get("partner",b) != b or memories.has(token) or (token == "2" and not memories.has("1")):
                    return 0
                memories.partner = b
                memories[token] = true
                delta = 20
            _: return 0
        p.seen[stamp] = true
    p.points += delta
    if k not in Book.PAIRS:
        while p.rank < 3 and p.points >= NEED[p.rank+1]:
            p.rank += 1
    r.pairs[k] = p
    return delta


static func round_end(camp: Dictionary, army: Array, turn: int, finished: bool = false) -> void:
    for u: Dictionary in army:
        if u.team != 0 or not Catalog.ready(u):
            continue
        for v: Dictionary in army:
            if v.id <= u.id or v.team != 0 or not Catalog.ready(v):
                continue
            var dist := Catalog.dist(u,v)
            if dist in [1,2]:
                award(camp,u.id,v.id,"near" if dist == 1 else "close",str(turn))
            if finished:
                award(camp,u.id,v.id,"deploy",str(turn))


static func record(camp: Dictionary, events: Array, turn: int) -> void:
    var battle: Dictionary = camp.relationships.battle
    if battle.is_empty():
        return
    for e: Dictionary in events:
        if e.has("duo") and e.duo.success:
            award(camp,e.duo.lead,e.duo.ally,"assist",str(turn))
        if e.get("effect",false):
            if e.get("heal",0) > 0:
                award(camp,e.source,e.target,"heal",str(turn),e.heal)
            continue
        if e.has("partner") and e.hit:
            award(camp,e.source,e.partner,"assist",str(turn))
        if e.has("guard_id"):
            award(camp,e.guard_id,e.target,"assist",str(turn))
        if e.has("covered"):
            award(camp,e.target,e.covered,"cover",str(turn))
        if e.target < 101 or state(camp,e.source) != "here":
            continue
        var actors: Array = battle.attacks.get_or_add("%d/%d" % [turn,e.target],[])
        if e.source not in actors:
            for id: int in actors:
                award(camp,id,e.source,"attack",str(turn))
            actors.append(e.source)


# 战场只持有数字等级快照。剧情支援为正，普通默契为负。
static func bind(camp: Dictionary, army: Array) -> void:
    for u: Dictionary in army:
        var battle: Dictionary = u.get_or_add("battle",{})
        battle.bonds = {}
        battle.absent = u.team == 0 and state(camp,u.id) not in ["","here"]
        if u.team != 0 or state(camp,u.id) != "here":
            continue
        for v: Dictionary in army:
            if v.team == 0 and _present(camp,u.id,v.id):
                var k := key(u.id,v.id)
                var p := _pair(camp.relationships,k)
                if p.rank > 0:
                    battle.bonds[str(v.id)] = p.rank if k in Book.PAIRS else -p.rank


static func rank_of(u: Dictionary, v: Dictionary) -> int:
    if u.id < 1 or u.id > 34 or v.id < 1 or v.id > 34:
        return 0
    if u.team != v.team or u.id == v.id or not Catalog.ready(u) or not Catalog.ready(v):
        return 0
    var battle: Dictionary = u.get("battle",{})
    if battle.get("absent",false) or v.get("battle",{}).get("absent",false):
        return 0
    if battle.has("bonds"):
        if not battle.bonds is Dictionary:
            return 0
        var rank: Variant = battle.bonds.get(str(v.id),0)
        return int(rank) if rank in [-3,-2,-1,1,2,3,4,5] else 0
    return 2 if u.team == 0 and key(u.id,v.id) == "2-3" and battle.get("chapter",0) >= 2 else 0


static func priority(u: Dictionary, id: int) -> int:
    var ids: Array = u.get("arts",{}).get("priority",[])
    return 2 - ids.find(id) if id in ids.slice(0,2) else 0


static func bonus(id: int, level: int) -> Dictionary:
    var n := mini(3,absi(level))
    if level < 0:
        return {"hit":5 if n == 3 else 3,"avoid":[0,0,3,5][n]}
    match id:
        4,14,21,24,33: return {"atk":2 if n == 3 else 1,"hit":5 if n > 1 else 0}
        2,9,13,20,22: return {"def":2 if n == 3 else 1,"res":[0,0,1,2][n]}
        5,7,15,23: return {"hit":5*n}
        3,11,17,31: return {"avoid":5*n}
        8,27,32,34: return {"crit":2*n}
        6,12,25,29: return {"dodge":5*n}
        10,18,19,28: return {"heal":2*n}
    return {"hit":2*n,"avoid":2*n}


static func aura(u: Dictionary, allies: Array, notes: Array[String]) -> Dictionary:
    var candidates := []
    for ally: Dictionary in allies:
        var rank := rank_of(u,ally)
        if rank == 0 or Catalog.dist(u,ally) > mini(3,absi(rank)):
            continue
        var score: int = priority(u,ally.id)*10000 + absi(rank)*100 - ally.id
        candidates.append({"score":score,"unit":ally,"rank":rank})
    candidates.sort_custom(func(x: Dictionary,y: Dictionary) -> bool: return x.score > y.score)
    var caps := {"atk":3,"def":3,"res":3,"hit":20,"avoid":20,"crit":10,"dodge":20,"heal":10}
    var result := {}
    for c: Dictionary in candidates.slice(0,2):
        notes.append(c.unit.name + "支援" + RANK[absi(c.rank)])
        var values := bonus(c.unit.id,c.rank)
        for field: String in values:
            result[field] = mini(caps[field],result.get(field,0)+values[field])
        if c.rank >= 4 and _tag(key(u.id,c.unit.id)) == "师徒":
            result.mastery = 10
    return result


static func defense(u: Dictionary, allies: Array) -> Dictionary:
    var plan := {"guards":[]}
    if u.team != 0 or u.get("battle",{}).get("absent",false):
        return plan
    for v: Dictionary in allies:
        if u.id == v.id or v.team != u.team or not Catalog.ready(v) or Catalog.dist(u,v) != 1:
            continue
        var status: Dictionary = v.get("battle",{})
        if status.get("absent",false):
            continue
        var settings: Dictionary = v.get("arts",{})
        if v.id == 2 and v.get("level",1) >= 25 and not status.get("covered",false) and settings.get("cover",true):
            plan.cover = v
        var level := rank_of(u,v)
        if level >= 3 and v.id == 3 and settings.get("awakened",false) and not status.get("saved",false):
            plan.save = v.id
        var policy: String = settings.get("guard","normal")
        if level < 2 or policy == "off" or status.get("assisted",false):
            continue
        plan.guards.append({"id":v.id,"level":level,"priority":priority(u,v.id),"policy":policy,
            "watch":level >= 4 and _tag(key(u.id,v.id)) in ["守望","亲情"]})
    return plan
