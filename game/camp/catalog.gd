extends RefCounted

# 每种物资用稳定的字符串保存。武器出库时再生成有独立耐久的实例。
const STOCK := {
    "potion":["基础药",60,0], "key":["钥匙",80,4], "torch":["火把",60,4],
    "kit":["修理包",250,4], "promotion":["晋升之证",1200,8], "transfer":["转业之证",800,8],
    "book":["初级训练书",500,4], "manual":["高级训练书",1800,10],
    "accuracy":["鹰眼符文",500,10], "light":["轻盈符文",500,10]
}
const KINDS := {"sword":"剑","lance":"枪","axe":"斧","bow":"弓","fist":"拳套"}
const TIERS := [
    ["bronze_","青铜",200,4,0,30,[[4,95,3],[6,85,6],[8,80,9],[5,90,4],[3,95,2]]],
    ["","铁",400,4,30,25,[[5,90,5],[7,80,8],[9,75,11],[6,85,5],[4,90,3]]],
    ["steel_","钢",800,5,80,20,[[9,80,9],[11,75,12],[13,70,15],[10,75,9],[8,85,6]]],
    ["silver_","银",1600,10,250,20,[[13,85,7],[15,80,10],[17,75,13],[14,80,7],[12,85,5]]]
]
const SPECIAL := {
    "mithril":["秘银剑",2400,10,"sword",250,20,10,95,3,5,1,1],
    "obsidian":["黑曜剑",2400,10,"sword",400,15,16,75,11,5,1,1],
    "javelin":["投枪",800,5,"lance",80,20,6,75,9,0,1,2],
    "handaxe":["手斧",800,5,"axe",80,20,8,70,12,0,1,2],
    "rapier":["细剑",800,5,"sword",80,20,6,95,4,10,1,1],
    "longbow":["长弓",800,5,"bow",80,20,7,75,8,0,2,3],
    "focus":["学徒法器",400,4,"magic",0,25,4,90,3,0,1,2],
    "staff":["白木杖",400,4,"staff",0,25,3,90,3,0,1,1]
}
const WEAR := {
    "leather":["皮盾",200,4,"armor",{"def":1,"wt":1}],
    "shield":["铁盾",400,4,"armor",{"def":2,"wt":3}],
    "steel_shield":["钢盾",800,5,"armor",{"def":3,"wt":5}],
    "tower":["塔盾",1200,8,"armor",{"def":5,"wt":8}],
    "silver_shield":["白银盾",1600,10,"armor",{"def":4,"res":1,"wt":4}],
    "ward":["魔法盾",800,5,"armor",{"def":1,"res":4,"wt":3}],
    "mail":["轻型护甲",400,4,"armor",{"def":1,"res":1,"wt":2}],
    "robe":["贤者长袍",400,4,"armor",{"res":3,"wt":1}],
    "ring":["赤铜指环",800,4,"accessory",{"str":3}],
    "gem":["星辉坠饰",800,4,"accessory",{"mag":3}],
    "wind":["风羽手环",1200,5,"accessory",{"spd":2}],
    "boots":["远行靴",1600,10,"accessory",{"mov":1}],
    "charm":["四叶坠饰",600,4,"accessory",{"luck":5}]
}
# 名称，基价，移动，修正，适用职业关键词。
const MOUNTS := {
    "horse":["王国战马",600,7,{"con":1},["骑士","弓骑","魔骑","游骑","重装"]],
    "charger":["重战马",1000,8,{"con":2},["骑士","弓骑","魔骑","游骑","重装"]],
    "ostrich":["沙原鸵鸟",900,8,{"spd":1},["骑士","弓骑","游骑"]],
    "redwing":["赤羽鸵鸟",1400,9,{"spd":1},["骑士","弓骑","游骑"]],
    "wolf":["霜原战狼",1000,7,{"str":1},["圣骑","弓骑","游骑","狼骑"]],
    "snowwolf":["银鬃战狼",1400,8,{"str":1},["圣骑","弓骑","游骑","狼骑"]],
    "deer":["银角巨鹿",1000,7,{"mag":1},["森林祭司","灵弓","魔骑","魔法骑"]],
    "stag":["翡翠巨鹿",1300,7,{"mag":2},["森林祭司","灵弓","魔骑","魔法骑"]],
    "rhino":["铁甲巨犀",1000,5,{"def":2,"con":3},["重骑","重装","破城"]],
    "horn":["破城巨犀",1500,6,{"def":2,"con":3},["重骑","重装","破城"]],
    "pegasus":["白羽飞马",1000,7,{"res":1},["飞马","苍翼","圣翼"]],
    "sky":["苍羽飞马",1400,8,{"res":2},["飞马","苍翼","圣翼"]],
    "wyvern":["赤鳞飞龙",1000,7,{"str":1,"def":1},["龙骑","龙枪"]],
    "drake":["黑翼飞龙",1500,8,{"str":2,"def":1},["龙骑","龙枪"]],
    "griffin":["金翼狮鹫",1000,7,{"skl":1},["狮鹫","金翼","圣裁"]],
    "talon":["铁爪狮鹫",1400,8,{"skl":2},["狮鹫","金翼","圣裁"]]
}
const AIR := ["pegasus","sky","wyvern","drake","griffin","talon"]
const STAT := {"def":"防御","res":"魔防","wt":"重量","mov":"移动","str":"力量","mag":"魔力",
    "spd":"速度","luck":"幸运","skl":"技巧","con":"体格"}
const RANK := {0:"E",30:"D",80:"C",150:"B",250:"A",400:"S",600:"SS"}


static func items() -> Dictionary:
    var result := STOCK.duplicate(true)
    for t: Array in TIERS:
        for i in KINDS.size():
            var kind: String = KINDS.keys()[i]
            var reach := 2 if kind == "bow" else 1
            result[t[0]+kind] = [t[1]+KINDS[kind],t[2],t[3],kind,t[4],t[5]] + t[6][i] + [0,reach,reach]
    result.merge(SPECIAL)
    for key: String in WEAR:
        result[key] = WEAR[key].slice(0,3)
    for key: String in MOUNTS:
        result[key] = [MOUNTS[key][0],MOUNTS[key][1],10]
    return result


static func limit(key: String, chapter: int) -> int:
    if key in ["promotion","transfer"]:
        return -1 if chapter >= 14 else (3 if chapter >= 10 else 1)
    if key.begins_with("silver_") or key in ["mithril","obsidian","manual"]:
        return 1
    return -1


static func summary(key: String, item: Array) -> String:
    if item.size() > 3:
        return "%s 级　威力 %d　命中 %d　重量 %d　射程 %d–%d　耐久 %d" % [
            RANK[item[4]],item[6],item[7],item[8],item[10],item[11],item[5]]
    if WEAR.has(key) or MOUNTS.has(key):
        var mods: Dictionary = WEAR[key][4] if WEAR.has(key) else MOUNTS[key][3]
        var lines: Array[String] = []
        if MOUNTS.has(key):
            lines.append("移动 %d　%s" % [MOUNTS[key][2], "、".join(MOUNTS[key][4])])
        for stat: String in mods:
            lines.append("%s +%d" % [STAT[stat],mods[stat]])
        return "　".join(lines)
    return {"potion":"恢复 10 生命","key":"开启锁门","torch":"照明","kit":"恢复 10 耐久",
        "promotion":"职业晋升","transfer":"同阶转业","book":"武器熟练 +10","manual":"武器熟练 +40",
        "accuracy":"命中 +5","light":"重量 -2，最低 1"}.get(key,"")
