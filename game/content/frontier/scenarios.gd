extends RefCounted

const Trial := preload("res://core/contracts/trial.gd")

const START := {
    2: [Vector2i(6,4), Vector2i(10,4), Vector2i(6,8), Vector2i(5,7), Vector2i(6,5), Vector2i(5,8)],
    4: [Vector2i(11,11), Vector2i(12,9), Vector2i(11,8), Vector2i(5,8),
        Vector2i(16,8), Vector2i(9,9), Vector2i(13,11), Vector2i(10,12)],
}
const FOES := {
    2: [
        ["axe", "追猎者", 15,1], ["lance", "渡河先锋", 17,5], ["bow", "河堤弓手", 18,3],
        ["sword", "截路轻兵", 15,8], ["axe", "追猎者", 18,9], ["bow", "河堤弓手", 16,12],
        ["lance", "南岸伏兵", 11,13], ["axe", "北岸伏兵", 11,0],
        ["sword", "追击队长", 19,6], ["axe", "渡河先锋", 18,13],
    ],
    3: [
        ["axe", "劫粮者", 8,4], ["lance", "叛逃哨兵", 8,10], ["bow", "林中猎手", 10,6],
        ["sword", "叛逃卫兵", 13,3], ["axe", "破车斧手", 12,9], ["bow", "林中猎手", 14,12],
        ["lance", "叛逃哨兵", 16,4], ["sword", "劫粮者", 16,10],
        ["captain", "溃军百夫长", 18,6], ["axe", "破车斧手", 19,11],
    ],
    4: [
        ["lance", "破门兵", 4,3], ["axe", "云梯手", 0,7], ["bow", "掩护弓手", 2,2],
        ["sword", "突入队", 11,3], ["bow", "掩护弓手", 10,1],
        ["axe", "云梯手", 19,7], ["lance", "破门兵", 16,2], ["captain", "攻城督军", 12,0],
    ],
}
const WAVES := [
    [2, 111, "axe", Vector2i(0,7)], [2, 112, "bow", Vector2i(0,6)],
    [4, 113, "lance", Vector2i(19,7)], [4, 114, "sword", Vector2i(19,8)],
    [6, 115, "captain", Vector2i(11,3)], [6, 116, "lance", Vector2i(11,2)],
]


static func script_for(index: int, flags: Dictionary) -> Dictionary:
    if index == 2:
        return {
            "title": "第二章　断桥", "lead": 1, "location": "边境双桥",
            "brief": "访上桥，护难民到西岸",
            "objective": "在上桥或相邻格下令。难民每轮走两格，贴身护卫能防堵路损失。守住西岸，保护王子。",
            "intro": [
                {"speaker":"埃里克", "text":"殿下，埃里克听候调遣。引线就攥在我手里，上桥的两截桥板随时能炸。"},
                {"speaker":"艾德里安", "text":"你腰间怎么系着那么多根红绳？"},
                {"speaker":"埃里克", "text":"河对岸每户给了我一根。等他们过来，我得一根根还回去。"},
                {"speaker":"艾德里安", "text":"到上桥下令。派人跟上难民队找诺埃尔，再去下桥东南找亚修！"},
            ],
            "outro": [
                {"speaker":"摆渡人", "text":"把绳子挂在船头吧。走散的人看见了，知道该往哪边找。"},
                {"speaker":"艾德里安", "text":"船底怎么还有帝国的粮袋？"},
                {"speaker":"摆渡人", "text":"空的。去年冬天，从北边漂下来好几船。"},
            ],
        }
    if index == 3:
        return {
            "title": "第三章　北风的孩子", "lead": 21, "location": "格兰维尔北境",
            "brief": "护粮东行，车毁皇女抵仓",
            "objective": "粮车每轮向东两格。敌军贴近时派人贴车护卫。车毁则皇女亲抵粮仓，皇女倒下即败。",
            "intro": [
                {"speaker":"车夫", "text":"皇女殿下，别让龙落在麦田里。雪底下还有人刨去年漏下的麦粒。"},
                {"speaker":"薇洛妮卡", "text":"父皇说，南征的第一车粮会送给这些孩子。"},
                {"speaker":"车夫", "text":"您翻翻口袋。这车粮，昨天才从他们家里收上来。"},
                {"speaker":"薇洛妮卡", "text":"跟紧车轮。路上遇到难民和放下兵器的人，先听他们把话说完。"},
            ],
            "outro": [
                {"speaker":"北境孩子", "text":"姐姐，你能把这只袋子带给我爹吗？他说到了南边就能吃饱。"},
                {"speaker":"薇洛妮卡", "text":"他在哪一营？"},
                {"speaker":"北境孩子", "text":"我不认字。娘把他的名字缝在袋口了。"},
            ],
        }
    return {
        "title": "第四章　借来的旗帜", "lead": 1, "location": "边关旧垒",
        "brief": "守住军旗八整轮",
        "objective": "敌军踏上军旗或王子倒下即败。西、东、北门将在第2、4、6轮末迎来援敌。",
        "intro": [
            {"speaker":"奥菲莉娅", "text":"塔尖每亮一次，我的罗盘就偏一格。先说好，酬金得够我赔那栋实验楼。"},
            {"speaker":"赫克托", "text":"厨房已经腾给孤儿院了。我的盾就架在这里，谁也别想把孩子赶出去。"},
            {"speaker":"传令兵", "text": "北境粮车折损，帝国又在沿途征粮。" if flags.get("cart_damaged", false) else "北路传来消息，帝国军正在城外集结。"},
            {"speaker":"维克托", "text":"殿下，议会借您一面旗。守住八轮，我的人就能接防。至于代价，容我稍后呈上。"},
        ],
        "outro": [
            {"speaker":"赫克托", "text":"第八声钟。锅里还有汤，谁来搭把手？"},
            {"speaker":"奥菲莉娅", "text":"让我先在地图上记一笔。刚才那道光，是从圣塔来的。"},
            {"speaker":"艾德里安", "text":"把地图摊开吧。今晚，咱们总算有地方歇脚了。"},
        ],
    }


static func soldier(kind: String, id: int, title: String, pos: Vector2i, level: int) -> Dictionary:
    for u: Dictionary in Trial.roster():
        if u.sprite == kind:
            u.merge({
                "id": id, "name": title, "team": int(id >= 101), "pos": pos,
                "level": level, "xp": 0, "rank": "normal", "mag": 0, "res": 2,
                "flying": false, "durability": 35, "max_durability": 35,
            }, true)
            return u
    return {}


static func deploy(index: int, party: Array, flags: Dictionary, make: Callable) -> Array:
    var army: Array = []
    if index == 3:
        army.append(make.call(21, Vector2i(4,7)))
        army.append(soldier("captain", 41, "雪原骑长", Vector2i(3,6), 8))
        army.append(soldier("lance", 42, "押粮卫兵", Vector2i(3,8), 5))
        army.append(soldier("bow", 43, "北境斥候", Vector2i(2,7), 5))
        army.append(soldier("sword", 44, "随行卫士", Vector2i(4,8), 5))
    else:
        var order: Array = [1,6] if index == 2 else [1,8,9]
        var prior: Dictionary = {}
        for u: Dictionary in party:
            if u.team == 0 and u.id >= 1 and u.id <= 34:
                prior[u.id] = u
                if u.id not in order:
                    order.append(u.id)
        var slots: Array = START[index]
        var capacity := slots.size()
        if index == 4 and not prior.has(7) and not flags.get("joined_07", false) \
                and not flags.get("refused_07", false) and not flags.get("dead_07", false):
            capacity -= 1
        for id: int in order:
            if flags.get("dead_%02d" % id, false) or flags.get("refused_%02d" % id, false):
                continue
            flags["joined_%02d" % id] = true
            if army.size() >= capacity:
                continue
            var pos: Vector2i = slots[army.size()]
            var ally: Dictionary = prior[id].duplicate(true) if prior.has(id) else make.call(id, pos)
            ally.pos = pos
            ally.hp = ally.max_hp
            ally.acted = false
            ally.erase("battle")
            army.append(ally)
    var next := 101
    for entry: Array in FOES[index]:
        army.append(soldier(entry[0], next, entry[1], Vector2i(entry[2], entry[3]), [0,0,3,5,5][index]))
        next += 1
    return army
