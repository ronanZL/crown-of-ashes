extends RefCounted

const Later = preload("res://skills/later.gd")

# 名称、完整触发说明、修正、限定武器、主动费用。无武器限制的主动技随当前攻击方式付费。
const BRIDGE := {
    "aim": ["精准斩", "命中+25", {"hit":25}, "sword", 2],
    "pierce": ["贯穿枪", "忽略一半物防", {"pierce":50}, "lance", 4],
    "split": ["裂甲重击", "命中后物防-4一轮", {"status":"broken"}, "axe", 4],
    "snipe": ["狙击", "最大射程+1，命中+15", {"reach":1,"hit":15}, "bow", 4],
    "flare": ["魔力奔流", "伤害×1.5", {"scale":150}, "magic", 2],
    "charge": ["冲锋", "本行动每移动一格伤害+1，最多+6", {}, "", 4],
    "double": ["双星", "连击两段，各造成65%伤害", {"scale":65,"double":1}, "", 4],
    "guard": ["守势击", "本战双防+5", {"def":5,"res":5}, "", 3],
    "feint": ["虚晃", "本战回避+30", {"avoid":30}, "", 3],
    "cut": ["断筋", "命中后攻速-4一轮", {"status":"slow"}, "", 3],
    "gamble": ["孤注一掷", "暴击+35，命中-15", {"crit":35,"hit":-15}, "", 3],
    "sure": ["稳中求胜", "必中，禁止自身暴击", {"sure":1,"safe":1}, "", 4],
    "power": ["臂力", "物理攻击+2", {"atk":2}],
    "wisdom": ["冥想", "魔法攻击+3", {"atk":3}],
    "focus": ["凝神", "未移动时命中+15", {"hit":15}],
    "stride": ["疾行", "移动至少三格时回避+12", {"avoid":12}],
    "brave": ["背水", "半血及以下时暴击+20", {"crit":20}],
    "fresh": ["锐气", "满血时攻击+3", {"atk":3}],
    "finish": ["收割", "对半血及以下目标伤害+3", {"flat":3}],
    "ambush": ["待伏", "半血及以下受攻时先反击一次，替代正常反击", {"first":1}],
    "steady": ["稳阵", "受攻时物防+3", {"def":3}],
    "ward": ["避咒", "受攻时魔防+4", {"res":4}],
    "close": ["贴身格斗", "相距一格时命中+10，暴击+5", {"hit":10,"crit":5}],
    "far": ["远望", "相距至少两格时命中+15", {"hit":15}],
    "forest": ["林间隐蔽", "地面森林回避+15", {"avoid":15}],
    "bridge": ["扼守桥头", "桥上双防+3", {"def":3,"res":3}],
    "road": ["通途", "道路上攻速+2", {"speed":2}],
    "alone": ["独行", "无相邻友军时攻击+3", {"atk":3}],
    "line": ["并肩", "有相邻友军时暴击回避+15", {"dodge":15}],
    "mass": ["密集阵", "至少两名相邻友军时受伤-20%", {"reduce":20}],
    "hunt": ["绊马", "对地面骑乘命中+20", {"hit":20}],
    "light": ["轻装", "重量不高于体格时回避+8", {"avoid":8}],
    "balance": ["平衡", "超重时重量-3", {"weight":3}],
    "riposte": ["还击", "反击及反击追击伤害+2", {"flat":2}],
    "keen": ["剑心", "持剑主动攻击时暴击+10", {"crit":10}, "sword"],
    "anchor": ["定桩", "持枪未移动时免遭速度追击", {"block":1}, "lance"],
}

const KEEP := {
    "armor": ["破甲斩", "对重甲武器威力×3", {"armor":1}, "sword", 4],
    "fist": ["连环拳", "连续两拳，每拳伤害-2", {"double":1,"flat":-2}, "fist", 4],
    "blind": ["扬尘", "命中后命中率-20一轮", {"status":"blind"}, "", 3],
    "curse": ["蚀魂", "命中后魔防-5一轮", {"status":"curse"}, "magic", 2],
    "brand": ["猎印", "命中后回避-15一轮", {"status":"brand"}, "bow", 3],
    "sap": ["缴械击", "命中后攻击-3一轮", {"status":"weak"}, "", 4],
    "silence": ["封反", "本战禁止敌方反击", {"silence":1}, "", 6],
    "smash": ["震荡", "伤害+4，禁止自身暴击", {"flat":4,"safe":1}, "", 3],
    "wild": ["舍身", "攻击+7，双防-5", {"atk":7,"def":-5,"res":-5}, "", 4],
    "veil": ["破魔", "忽略一半魔防", {"shred":50}, "magic", 2],
    "frost": ["寒锋", "对满血目标暴击+15", {"crit":15}],
    "duel": ["决斗", "同类武器交战时攻速+3", {"speed":3}],
    "giant": ["伐巨", "对最大生命更高者攻击+4", {"atk":4}],
    "flank": ["夹击", "敌人背后有友军时伤害+4", {"flat":4}],
    "air": ["空袭", "飞行主动进攻命中+12，伤害+2", {"hit":12,"flat":2}],
    "sky": ["对空警戒", "对飞行目标暴击+15", {"crit":15}],
    "shelter": ["护身", "满血时受伤-30%", {"reduce":30}],
    "bulwark": ["坚壁", "半血及以下时双防+4", {"def":4,"res":4}],
    "pursuit": ["追猎", "速度追击该击伤害+3", {"follow":3}],
    "brace": ["卸力", "遭速度追击时该击伤害-4", {"brace":4}],
    "helm": ["护首", "遭暴击时倍率降为两倍", {"helm":1}],
    "haze": ["游击", "主动进攻时免遭速度追击", {"block":1}],
    "vigor": ["强袭", "移动后主动攻击时攻击+3", {"atk":3}],
    "heavy": ["重压", "重量至少9时忽略25%物防", {"pierce":25}],
    "resist": ["拒马", "对地面骑乘敌人物防+4", {"def":4}],
    "snare": ["困兽", "相邻敌军至少两人时暴击+20", {"crit":20}],
    "expose": ["识破", "敌人在森林时命中+20", {"hit":20}],
    "vow": ["守望", "相邻有半血及以下友军时双防+3", {"def":3,"res":3}],
}

const STATUS := {
    "eclipse":{"crit":-20,"dodge":-20}, "chain":{"def":-2}, "crushed":{"def":-3,"res":-3},
    "mute":{},
    "broken":{"def":-4}, "slow":{"speed":-4}, "blind":{"hit":-20},
    "curse":{"res":-5}, "brand":{"avoid":-15}, "weak":{"atk":-3},
}


static func entry(id: String) -> Array:
    if Later.BOOK.has(id):
        return Later.BOOK[id].slice(1)
    return BRIDGE.get(id, KEEP.get(id, []))


static func unlocked(id: String, chapter: int) -> bool:
    if Later.BOOK.has(id):
        return chapter >= Later.BOOK[id][0]
    return (chapter >= 2 and BRIDGE.has(id)) or (chapter >= 3 and KEEP.has(id))


static func matches(u: Dictionary, item: Array) -> bool:
    return item.size() < 4 or item[3] == "" or item[3] == u.kind


static func magic(u: Dictionary) -> bool:
    return u.kind == "magic" or u.get("magic", false)


static func dist(a: Dictionary, b: Dictionary) -> int:
    var delta: Vector2i = (a.pos - b.pos).abs()
    return delta.x + delta.y


static func ready(u: Dictionary) -> bool:
    return u.hp > 0 and not u.get("disabled", false) and not u.get("rescued", false)


static func applies(id: String, u: Dictionary, foe: Dictionary, attack: bool, rows: Array,
        friends: int, threats: int, wounded: bool, flank: bool) -> bool:
    var moved: int = u.get("battle", {}).get("moved", 0)
    var tile: String = rows[u.pos.y][u.pos.x]
    match id:
        "power": return not magic(u)
        "wisdom": return magic(u)
        "focus", "anchor": return moved == 0
        "stride": return moved >= 3
        "brave", "ambush", "bulwark": return u.hp * 2 <= u.max_hp
        "fresh", "shelter": return u.hp == u.max_hp
        "finish": return foe.hp * 2 <= foe.max_hp
        "steady", "ward", "riposte": return not attack
        "close": return dist(u, foe) == 1
        "far": return dist(u, foe) >= 2
        "forest": return tile == "f" and not u.get("flying", false)
        "bridge": return tile == "b"
        "road": return tile == "="
        "alone": return friends == 0
        "line": return friends > 0
        "mass": return friends >= 2
        "hunt", "resist": return foe.mounted and not foe.get("flying", false)
        "light": return u.wt <= u.con
        "balance": return u.wt > u.con
        "keen", "haze": return attack
        "frost": return foe.hp == foe.max_hp
        "duel": return u.kind == foe.kind
        "giant": return foe.max_hp > u.max_hp
        "flank": return flank
        "air": return attack and u.get("flying", false)
        "sky": return foe.get("flying", false)
        "vigor": return attack and moved > 0
        "heavy": return u.wt >= 9
        "snare": return threats >= 2
        "expose": return rows[foe.pos.y][foe.pos.x] == "f"
        "vow": return wounded
    return true
