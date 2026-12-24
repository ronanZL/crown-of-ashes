extends RefCounted

const Frontier := preload("res://content/frontier/scenarios.gd")

const STORY := {
    "5": [
        "第五章　消失的名字", "圣辉修道院", "开牢救人，查令后王子出院",
        "取钥匙到铁锁开门，救囚并查运输令，王子到东门。凯尔在牢里，欠饷可从账房取回。",
        [
            ["塞西莉亚", "病床有十二张。修女每天送十三碗汤。我跟着最后一碗，下到了地牢。"],
            ["艾德里安", "你手里是入院册？这些孩子都写着已经离院。"],
            ["塞西莉亚", "是同一支笔划的。让我同行，钥匙在北廊，管钥匙的人还有一把。"],
        ],
        [
            ["艾德里安", "这张运输令盖着王室的印。收货人那一栏……加雷斯。"],
            ["塞西莉亚", "他们在纸上只写了件数。我想把每个人的名字都写回去。"],
        ],
    ],
    "6": [
        "第六章　叛国者", "灰墙废堡", "救出孩子，破卫队审问将军",
        "由南北缺口进堡。查地窖，击倒督战官，再让王子到主厅。西南有呼救声，北楼藏有研究资料。",
        [
            ["托比", "别朝地窖扔火把！将军把我们藏在下面，只有我爬出来了。"],
            ["艾德里安", "开城门的人把你们救了出来？"],
            ["托比", "您自己去数床铺吧。他每晚都数两遍。"],
        ],
        [
            ["艾德里安", "把废堡里找到的信和门房的供词拿来。我要知道那晚西门究竟发生了什么。"],
            ["书记官", "还有一件东西，殿下。门闩上留下了您的家徽，一摸还烫手。"],
        ],
    ],
    "7": [
        "第七章　开门的人", "王都西门·庆典之夜", "救两处孩子，破近卫开西门",
        "加雷斯率旧部向西。救出两处孩子，击倒两名近卫长，再由加雷斯扳动西门。沿途可收集三份证据。",
        [
            ["加雷斯", "念到第几个了？"],
            ["副官", "第十四个。菲奥娜。将军，这是您替老队长养大的那个孩子吗？"],
            ["加雷斯", "分两队去接人。帝国答应只派一队人来接应。听到钟声，就开西门。"],
        ],
        [
            ["副官", "第一队过去了。第二队……后面怎么还有骑兵？"],
            ["加雷斯", "把绞盘反转！快！"],
            ["门卒", "链子断了。将军，您的手松一松，已经关不上了。"],
        ],
    ],
    "8": [
        "第八章　仁王的墓碑", "白榆城废墟", "查双碑与名册，王子回西岸",
        "查灾碑、祭碑和名册。王子回西岸选路。档库可补证，地下有遗物，竞技场和礼拜堂有人等候。",
        [
            ["艾德里安", "城里的人给父王立了两块碑。为什么要隔着一条河？"],
            ["守墓人", "河是后来才有的。先读高处的，再读低处的。别漏了碑背。"],
            ["艾德里安", "把船留在西岸。等我们带回父王的名册，再决定去哪里求援。"],
        ],
        [
            ["艾德里安", "我一直以为这是密码本。把两块碑上的名字依次划掉，就一页空白也没剩。"],
            ["守墓人", "陛下每年来刻新的名字。他总在最后一笔之前停很久。"],
        ],
    ],
    "9A": [
        "第九章甲　北境的铁蹄", "霜脊要塞", "夺双绞盘，击将后王子入堡",
        "南北两座绞盘同时解锁雪堡。击败守将，王子到内堡会见多里安。可先疏散矿工。",
        [
            ["多里安", "你要借犀骑破城，我要你先看看城墙下面。"],
            ["艾德里安", "是矿井。轰塌城墙，下面的人也出不来了。"],
            ["多里安", "那就去扳两座绞盘。拿下内堡，我听你开价。"],
        ],
        [
            ["多里安", "我会把你怎样拿下城门的事写给军中旧友。"],
            ["艾德里安", "先借我一件东西。你案头那页白榆城的旧战报，我想从头读一遍。"],
        ],
    ],
    "9B": [
        "第九章乙　黄金的港口", "塞雷斯金港", "解缆，护一船至第六轮末",
        "访商会招芙蕾雅，到泊位解缆。第六轮末启航，至少一船须备妥且未沉。敌兵占泊位每轮毁一层船板，各两层。",
        [
            ["伊莎贝尔", "我在议会替你争到了六声潮钟。钟响之后，谁也拦不住封港令。"],
            ["芙蕾雅", "北船是药材，南船是种粮。先解缆，再把跳板守到涨潮。"],
            ["艾德里安", "请让书记员留下来。我要他亲眼看见，这些货物到底要送到谁手上。"],
        ],
        [
            ["伊莎贝尔", "这是议会的通行状。信封里还有一封旧信，署名是你的母亲。"],
            ["艾德里安", "她在问白榆城的事。第四十七天，父王在什么地方？"],
        ],
    ],
    "10": [
        "第十章　白榆城的第四十七日", "旧日白榆城", "六轮内救人，奥斯温回西门",
        "第六轮末城毁。救援至少一处，再让奥斯温到西门撤离。先救哪一处，将决定谁能留下证词。",
        [
            ["奥斯温", "停止献祭的第四十七天。钟楼的影子指向了太阳。"],
            ["卫士", "陛下，河床裂开了。还有人在敲工坊的铁砧，东桥也有灯！"],
            ["奥斯温", "去学舍、工坊、诊所和东桥接人。第六声钟响前，把他们带到西门。"],
        ],
        [
            ["卫士", "水已经漫过钟楼。陛下，白榆城没了。"],
            ["奥斯温", "三万多人。我该怎么把他们的名字带回去？"],
            ["艾德里安", "记忆到这里断了。后来父王恢复了献祭，在另一块碑上刻下更多名字。"],
        ],
    ],
}

const FOES := {
    "5": [
        ["axe",7,5,"掌钥人"], ["bow",8,9], ["sword",6,11], ["lance",8,3],
        ["axe",11,5], ["lance",13,7], ["bow",16,6], ["sword",13,10],
        ["bow",15,3], ["captain",16,9,"典狱长"],
    ],
    "6": [
        ["axe",6,4], ["lance",8,10], ["bow",8,6], ["sword",11,4],
        ["axe",10,10], ["lance",12,8], ["bow",14,6], ["sword",16,10],
        ["bow",16,4], ["captain",16,7,"督战官"],
    ],
    "7": [
        ["sword",13,7], ["lance",12,3], ["axe",12,11], ["bow",10,8],
        ["sword",8,4], ["sword",8,10], ["lance",5,6], ["bow",5,8],
        ["captain",3,6,"北近卫长"], ["sword",3,8,"南近卫长"],
    ],
    "8": [
        ["axe",6,3], ["bow",7,11], ["sword",10,4], ["lance",10,10],
        ["axe",11,8], ["bow",13,5], ["lance",13,9], ["sword",16,7],
        ["bow",17,10], ["captain",18,6,"掘墓首领"],
    ],
    "9A": [
        ["axe",5,3], ["sword",5,11], ["lance",7,4], ["axe",7,10],
        ["bow",10,4], ["bow",10,10], ["lance",11,7], ["sword",14,6],
        ["bow",15,9], ["captain",16,7,"雪堡守将"], ["axe",15,4], ["lance",16,10],
    ],
    "9B": [
        ["axe",10,4], ["axe",10,10], ["bow",10,7], ["sword",12,4],
        ["lance",12,10], ["sword",13,7], ["bow",15,6], ["bow",15,8],
        ["lance",17,5], ["captain",18,7,"封港提督"], ["axe",17,9], ["sword",19,7],
    ],
    "10": [
        ["sword",7,4], ["axe",7,10], ["lance",9,7], ["axe",10,5],
        ["sword",11,9], ["bow",12,6], ["bow",12,8], ["lance",15,5],
        ["sword",15,9], ["captain",17,7,"灾厄的投影"],
    ],
}


static func _lines(entries: Array) -> Array:
    var result := []
    for entry: Array in entries:
        result.append({"speaker":entry[0], "text":entry[1]})
    return result


static func narrative(key: String, flags: Dictionary) -> Dictionary:
    var story: Array = STORY[key]
    var intro := _lines(story[4])
    if key == "7" and flags.get("dead_20", false):
        intro.push_front({"speaker":"艾德里安", "text":"加雷斯已经死了。只有门卒的证词和门闩里的记忆还能开口。"})
    if key == "10":
        var relic := "战报" if flags.get("route9") == "A" else "家书"
        intro.push_front({"speaker":"艾德里安", "text":"手指抚过%s上干涸的泥印，白榆城的钟又响了。" % relic})
    return {"title":story[0], "location":story[1], "brief":story[2], "objective":story[3],
        "intro":intro, "outro":_lines(story[5])}


static func lead(index: int) -> int:
    return 20 if index == 7 else (41 if index == 10 else 1)


static func _slot(n: int, mirror: bool) -> Vector2i:
    var x: int = [2,3,3,2,2,1,1,1,3,3][n]
    return Vector2i(19 - x if mirror else x, [7,6,8,5,9,6,8,7,5,9][n])


static func _history(index: int, make: Callable) -> Array:
    var past := index == 7
    var start := _slot(0, past)
    var leader: Dictionary = make.call(20, start) if past else Frontier.soldier("sword", 41, "奥斯温", start, 15)
    if not past:
        leader.merge({"hp":36, "max_hp":36, "str":14, "def":12, "spd":13, "mov":6}, true)
    var army := [leader]
    var kinds := ["captain","bow","lance","sword","axe","captain","bow"]
    for i in kinds.size():
        var ally := Frontier.soldier(kinds[i], 42+i, "将军旧部" if past else "王家卫士", _slot(i+1, past), 9)
        ally.hp += 6
        ally.max_hp = ally.hp
        ally.str += 3
        ally.def += 2
        army.append(ally)
    return army


static func allowed(id: int, flags: Dictionary) -> bool:
    for prefix: String in ["dead_", "refused_", "joined_"]:
        if flags.get(prefix + "%02d" % id, false):
            return false
    return true


static func deploy(index: int, key: String, party: Array, flags: Dictionary, make: Callable) -> Array:
    var army: Array = []
    if index in [7,10]:
        army = _history(index, make)
    else:
        var order := [1,10] if index == 5 else [1]
        var prior := {}
        for u: Dictionary in party:
            var id: int = u.id
            if id < 1 or id > 34 or u.team != 0 or (id == 22 and key == "9B") or (id == 23 and key == "9A"):
                continue
            prior[id] = u
            flags["joined_%02d" % id] = true
            if not order.has(id):
                order.append(id)
        for id: int in order:
            if flags.get("dead_%02d" % id, false) or flags.get("refused_%02d" % id, false):
                continue
            var pos := _slot(army.size(), false)
            var ally: Dictionary = prior[id].duplicate(true) if prior.has(id) else make.call(id, pos)
            ally.erase("battle")
            ally.hp = ally.max_hp
            ally.pos = pos
            ally.acted = false
            army.append(ally)
            flags["joined_%02d" % id] = true
            if army.size() == (9 if index == 8 else 10):
                break
    var level: int = {"5":7,"6":9,"7":9,"8":12,"9A":14,"9B":14,"10":12}[key]
    var names := {"5":"黑袍狱卒","6":"废堡追兵","7":"王都近卫","8":"盗掘者","9A":"雪堡驻军","9B":"封港水兵","10":"灾影"}
    var n := 100
    for entry: Array in FOES[key]:
        n += 1
        var name: String = entry[3] if entry.size() > 3 else names[key]
        var soldier := Frontier.soldier(entry[0], n, name, Vector2i(entry[1],entry[2]), level)
        var boost := 2 if entry.size() > 3 and n >= 109 else 0
        soldier.hp += floori(level / 3.0) + boost
        soldier.max_hp = soldier.hp
        soldier.str += floori(level / 6.0) + boost
        soldier.def += boost
        soldier.res += floori(level / 5.0)
        if boost > 0:
            soldier.rank = "boss"
        army.append(soldier)
    return army
