extends RefCounted

const Maps := preload("res://core/contracts/campaign_maps.gd")
const Trial := preload("res://core/contracts/trial.gd")


static func chapter(index: int) -> Dictionary:
    if index == 0:
        return {
            "title": "序章　王冠坠落之夜",
            "rows": Maps.PALACE.duplicate(),
            "objective": "王子在南门结束行动，全队撤离。可前往平民处救人。",
            "army": _army(0),
            "markers": {Maps.EXIT: "南门", Maps.CIVILIAN: "平民"},
            "intro": [
                {"speaker": "奥斯温", "text": "艾德里安，趁庆典的钟还响着，接过这把剑。它叫晨誓。"},
                {"speaker": "艾德里安", "text": "父王，我发誓……莉赛特，你怎么了？"},
                {"speaker": "莉赛特", "text": "哥哥，钟停了。你听，石板底下还有人在哭。"},
                {"speaker": "艾琳娜", "text": "陛下！加雷斯将军亲手开了西门，帝国骑兵已经进城！"},
                {"speaker": "奥斯温", "text": "传令，烧掉那份名单。罗兰，带他们走！"},
                {"speaker": "帝国军官", "text": "搜遍回廊！元帅要找一个穿白衣的少女。"},
                {"speaker": "艾德里安", "text": "莉赛特！……父王，快过来！"},
                {"speaker": "卡西乌斯", "text": "奥斯温，看着我。最后一批人，你送到哪儿去了？"},
                {"speaker": "奥斯温", "text": "艾德里安，别回来。千万别靠近圣塔。"},
                {"speaker": "艾琳娜", "text": "殿下，别回头！往南门走，西边还有平民困在火里。"},
            ],
            "outro": [
                {"speaker": "艾德里安", "text": "我看见卡西乌斯元帅拔出了剑。父王呢？"},
                {"speaker": "罗兰", "text": "陛下已经殒命。东廊塌了，没人知道公主在哪儿。"},
                {"speaker": "艾德里安", "text": "连誓词都没念完……罗兰，我要找回妹妹。杀父的仇，我也会报。"},
            ],
        }
    if index == 1:
        return {
            "title": "第一章　无旗之军",
            "rows": Maps.VILLAGE.duplicate(),
            "objective": "消灭山贼，勿让敌军在民居结束行动。访问铁匠铺、猎屋招募同伴。",
            "army": _army(1),
            "markers": {Maps.HOME: "民居", Maps.FORGE: "铁匠铺", Maps.HUT: "猎屋"},
            "intro": [
                {"speaker": "村妇", "text": "把王旗收起来！上回你们来征粮，连春播的种子都装了车。"},
                {"speaker": "艾琳娜", "text": "两座桥上都有山贼！婆婆，后头那间屋子还有人吗？"},
                {"speaker": "村妇", "text": "孩子们都在里头！快去喊铁匠家的小子，南桥那头的猎屋也有人。"},
                {"speaker": "罗兰", "text": "到铁匠铺和猎屋门前停一停，喊人来帮忙！"},
                {"speaker": "艾德里安", "text": "旗收好。咱们守住民居，把山贼赶出去！"},
            ],
            "outro": [
                {"speaker": "村妇", "text": "孩子都在。喏，三个饼，拿着。我家可没余粮给国王了。"},
                {"speaker": "艾德里安", "text": "留给孩子吧。婆婆，我只想问问，往北走的人都去哪儿了？"},
                {"speaker": "村妇", "text": "沿河找那座断桥。小心些，桥头挤满了逃难的人。"},
            ],
        }
    return {}


static func _army(index: int) -> Array:
    var roster := Trial.roster()
    var army := roster.slice(0, 3)
    var positions := [Vector2i(7, 1), Vector2i(5, 2), Vector2i(9, 2)]
    if index == 1:
        positions = [Vector2i(4, 11), Vector2i(6, 10), Vector2i(3, 10)]
    for i in army.size():
        var ally: Dictionary = army[i]
        ally.pos = positions[i]
        ally.merge({
            "level": [1, 18, 1][i], "xp": 0, "rank": "normal",
            "mag": [2, 2, 1][i], "res": [3, 8, 4][i],
        })

    var templates: Dictionary = {}
    for enemy: Dictionary in roster.slice(3):
        templates[enemy.sprite] = enemy
    # 仅复用试炼兵种与武器，每个出场单位独立持有自己的状态。
    var deployment := [
        ["axe", "帝国先锋", Vector2i(1, 5)],
        ["lance", "帝国枪兵", Vector2i(11, 5)],
        ["axe", "帝国追兵", Vector2i(6, 8)],
        ["bow", "帝国射手", Vector2i(11, 9)],
    ]
    if index == 1:
        deployment = [
            ["axe", "山贼前锋", Vector2i(8, 4)],
            ["axe", "山贼斧手", Vector2i(11, 10)],
            ["bow", "山贼弓手", Vector2i(12, 4)],
            ["sword", "山贼刀手", Vector2i(16, 9)],
            ["axe", "山贼斧手", Vector2i(17, 5)],
            ["axe", "山贼头目", Vector2i(17, 7)],
        ]
    for entry: Array in deployment:
        var foe: Dictionary = templates[entry[0]].duplicate()
        foe.merge({
            "id": 101 + army.size() - 3, "name": entry[1], "pos": entry[2],
            "level": index + 1, "xp": 0, "mag": 0, "res": 1, "rank": "normal",
        }, true)
        army.append(foe)
    if index == 1:
        army.back().merge({
            "rank": "boss", "level": 4, "hp": 26, "max_hp": 26, "str": 8,
            "skl": 7, "def": 5, "con": 12, "weapon": "铁斧", "mt": 10, "wt": 11,
        }, true)
    return army


static func after_action(index: int, unit: Dictionary, army: Array, flags: Dictionary) -> Dictionary:
    var event := {"result": "", "message": "", "recruit": {}}
    var prince_alive := false
    var enemies_alive := false
    for actor: Dictionary in army:
        if actor.hp > 0:
            if actor.id == 1:
                prince_alive = true
            if actor.team == 1:
                enemies_alive = true
    if not prince_alive:
        event.result = "defeat"
        event.message = "艾德里安倒下了。"
        return event

    var blue: bool = unit.team == 0 and unit.hp > 0
    if index == 0 and blue:
        if unit.id == 1 and unit.pos == Maps.EXIT:
            event.result = "victory"
            event.message = "王子与同伴已从南门撤离。"
        elif unit.pos == Maps.CIVILIAN and not flags.get("civilian_saved", false):
            flags.civilian_saved = true
            event.message = "平民已脱险。孩子松开你的披风，跟上了出城的人群。"
    elif index == 1:
        if unit.team == 1 and unit.hp > 0 and unit.pos == Maps.HOME:
            event.result = "defeat"
            event.message = "山贼攻入了民居。"
            return event
        if blue and unit.pos in [Maps.FORGE, Maps.HUT]:
            _visit(unit.pos, army, flags, event)
        if not enemies_alive:
            event.result = "victory"
            if event.message.is_empty():
                event.message = "山贼已被消灭，民居保住了。"
    return event


static func _visit(site: Vector2i, army: Array, flags: Dictionary, event: Dictionary) -> void:
    var forge := site == Maps.FORGE
    var id := 4 if forge else 5
    var key := "bruno_recruited" if forge else "lia_recruited"
    if flags.get(key, false):
        return
    var occupied := {site: true}
    for actor: Dictionary in army:
        if actor.id == id:
            return
        if actor.hp > 0:
            occupied[actor.pos] = true
    var pos := _landing(site, occupied)
    if pos == Vector2i(-1, -1):
        event.message = "附近没有落脚处，腾出位置后再来。"
        return
    flags[key] = true
    event.message = ("布鲁诺加入！「妹妹，带大伙儿走。门口有我！」" if forge
        else "莉娅加入！「他们踩坏了我的套索。桥头的弓手交给我。」")
    var reach := 1 if forge else 2
    var hp := 25 if forge else 18
    event.recruit = {
        "id": id, "team": 0, "name": "布鲁诺" if forge else "莉娅",
        "role": "战士" if forge else "猎人", "sprite": "bruno" if forge else "lia",
        "pos": pos, "level": 3 if forge else 2, "xp": 0, "rank": "normal",
        "hp": hp, "max_hp": hp, "str": 10 if forge else 6, "mag": 0,
        "skl": 6 if forge else 10, "spd": 7 if forge else 9, "luck": 5,
        "def": 6 if forge else 3, "res": 1 if forge else 3, "con": 12 if forge else 6,
        "mov": 5 if forge else 6, "mounted": false, "acted": true,
        "weapon": "铁斧" if forge else "铁弓", "kind": "axe" if forge else "bow",
        "mt": 10 if forge else 6, "hit": 75 if forge else 85, "wt": 11 if forge else 5,
        "crit": 0, "min_range": reach, "max_range": reach,
    }


# 按地形连通距离搜索，等距时固定上右下左，确保回溯后落点一致。
static func _landing(site: Vector2i, occupied: Dictionary) -> Vector2i:
    var queue: Array[Vector2i] = [site]
    var seen := {site: true}
    var bounds := Rect2i(0, 0, Maps.VILLAGE[0].length(), Maps.VILLAGE.size())
    var i := 0
    while i < queue.size():
        var cell := queue[i]
        i += 1
        for direction: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
            var next := cell + direction
            if seen.has(next) or not bounds.has_point(next) or Maps.VILLAGE[next.y][next.x] in ["#", "r"]:
                continue
            if not occupied.has(next):
                return next
            seen[next] = true
            queue.append(next)
    return Vector2i(-1, -1)
