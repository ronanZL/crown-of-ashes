extends RefCounted

# 每种物资用稳定的字符串保存。武器出库时再生成有独立耐久的实例。
const STOCK := {
    "potion":["基础药",60,0], "key":["钥匙",80,4], "torch":["火把",60,4],
    "kit":["修理包",250,4], "promotion":["晋升之证",1200,8], "transfer":["转业之证",800,8],
    "book":["初级训练书",500,4], "manual":["高级训练书",1800,10],
    "accuracy":["鹰眼符文",500,10], "light":["轻盈符文",500,10],
    "edge":["锋刃符文",700,10], "focus_rune":["凝神符文",700,10],
    "rage":["狂怒符文",900,10], "chisel":["雕纹符文",900,10],
    "risk":["赌徒符文",1000,11], "balance":["均衡符文",1200,12],
    "piercing":["尖刺符文",1400,13], "precision":["校准符文",1000,11],
    "sword_text":["王城剑谱",800,8], "lance_text":["阵列枪法",800,8],
    "axe_text":["战斧手记",800,8], "bow_text":["林间射艺",800,8],
    "fist_text":["拳馆秘传",800,8], "reason_text":["元素笔记",800,8],
    "light_text":["赞礼诗篇",800,8], "dark_text":["暗文译本",800,8],
    "staff_text":["执杖要诀",800,8],
    "salve":["急救软膏",40,4], "tonic":["浓缩药剂",150,5], "elixir":["复原灵药",400,10],
    "whetstone":["磨刀石",140,4], "oil":["养护油",450,8], "resin":["缝合树脂",310,6]
}
const RUNES := {
    "accuracy":{"hit":5}, "light":{}, "edge":{"mt":1}, "focus_rune":{"crit":5},
    "rage":{"mt":3,"hit":-10}, "chisel":{"mt":2,"hit":-4},
    "risk":{"crit":15,"hit":-10}, "balance":{"hit":3,"crit":3},
    "piercing":{"mt":1,"crit":8,"hit":-5}, "precision":{"hit":12,"mt":-1}
}
const REMEDIES := {"potion":[10,0],"kit":[0,10],"salve":[6,0],"tonic":[22,0],
    "elixir":[100,0],"whetstone":[0,5],"oil":[0,20],"resin":[8,8]}
const BOOKS := ["book","manual","sword_text","lance_text","axe_text","bow_text",
    "fist_text","reason_text","light_text","dark_text","staff_text"]
const SCHOOLS := {"spark":"reason","gimbal":"reason","amber":"reason","rod":"reason","dial":"reason","compass":"reason","sun":"light","halo":"light","choir":"light","dawn":"light","censer":"light","aurora":"light","ink":"dark","omen":"dark","skull":"dark","veil":"dark","abyss":"dark","eclipse":"dark","astrolabe":"ancient","shard":"ancient"}
const ARCANE := ["twilight","star_sword","echo_sword","mist","pulse","prism","nova","bell","abbot","crook","opal"]
const ROBES := ["priest","scholar","scribe","astral","silence","lace","witch","sunset","oath","goshen","robe"]
const HEAVY := ["plate","fortress","warden","golem","dread","lion","tower"]
const KINDS := {"sword":"剑","lance":"枪","axe":"斧","bow":"弓","fist":"拳套"}
const REFORGE := {
    "sword":["steel_sword","rapier","twilight"], "lance":["steel_lance","javelin","fork"],
    "axe":["steel_axe","handaxe","killer_axe"], "bow":["steel_bow","longbow","sniper"],
    "fist":["steel_fist","blade_arm","mist"]
}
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
    "staff":["白木杖",400,4,"staff",0,25,3,90,3,0,1,1],
    # 名称、基价、开放章、类型、熟练、耐久、威力、命中、重量、暴击、最短与最远射程。
    "wooden":["木剑",200,4,"sword",0,30,2,100,2,0,1,1],
    "sabre":["弯刀",400,4,"sword",30,25,6,85,4,0,1,1],
    "dirk":["贴身匕首",200,4,"sword",0,22,3,95,1,5,1,1],
    "guard_sword":["护手剑",400,4,"sword",30,32,5,95,6,0,1,1],
    "broad":["阔刃剑",400,4,"sword",30,25,8,75,9,0,1,1],
    "estoc":["穿刺长剑",800,5,"sword",80,22,8,90,6,5,1,1],
    "dancer":["彩绸剑",800,5,"sword",80,18,5,100,2,10,1,1],
    "cleaver":["断首大剑",800,5,"sword",80,24,12,70,13,0,1,1],
    "scimitar":["沙月弯刀",1200,8,"sword",150,22,10,85,5,5,1,1],
    "needle":["蔷薇刺剑",1200,8,"sword",150,18,7,100,3,15,1,1],
    "killer_sword":["必杀剑",1200,8,"sword",150,18,8,80,7,30,1,1],
    "twilight":["暮光剑",800,5,"sword",80,20,5,85,5,0,1,2],
    "winter":["霜纹大剑",1600,10,"sword",250,22,16,75,13,5,1,1],
    "glass":["玻璃短剑",1600,10,"sword",250,12,10,95,2,15,1,1],
    "star_sword":["星火剑",1200,8,"sword",150,16,8,80,8,5,1,2],
    "court":["宫廷佩剑",1600,10,"sword",250,28,11,90,6,5,1,1],
    "dusk":["残阳断刃",1600,10,"sword",250,18,12,80,8,20,1,1],
    "echo_sword":["空鸣剑",2400,12,"sword",400,18,11,85,7,10,1,2],
    "vow":["旧誓长剑",2400,12,"sword",400,30,14,90,8,0,1,1],
    "thorn_sword":["荆棘之吻",2400,12,"sword",400,15,11,95,4,25,1,1],
    "crest":["王城门扉",3200,16,"sword",600,21,19,80,15,10,1,1],
    "bamboo":["竹枪",200,4,"lance",0,35,4,95,5,0,1,1],
    "pike":["步兵长枪",400,4,"lance",30,30,8,80,10,0,1,1],
    "trident":["渔叉",400,4,"lance",30,22,6,85,7,5,1,1],
    "dart":["短标枪",400,4,"lance",30,18,4,80,5,0,1,2],
    "cavalry":["冲锋骑枪",800,5,"lance",80,18,13,65,15,0,1,1],
    "reed":["芦叶枪",800,5,"lance",80,24,8,95,6,0,1,1],
    "halberd":["战戟",800,5,"lance",80,22,12,70,11,5,1,1],
    "fork":["叉刃矛",800,5,"lance",80,25,9,80,9,10,1,1],
    "sickle":["钩镰枪",1200,8,"lance",150,23,11,85,10,5,1,1],
    "harpoon":["捕鲸枪",1200,8,"lance",150,16,9,70,12,5,1,2],
    "killer_lance":["必杀枪",1200,8,"lance",150,20,10,75,10,25,1,1],
    "banner":["羽旗枪",1200,8,"lance",150,30,10,90,8,0,1,1],
    "willow":["柳叶飞矛",1600,10,"lance",250,18,8,90,6,0,1,2],
    "pennant":["禁卫长戟",1600,10,"lance",250,21,16,75,12,10,1,1],
    "ivory":["象牙骑枪",1600,10,"lance",250,25,13,85,8,0,1,1],
    "fangs":["双牙枪",1600,10,"lance",250,17,12,80,7,15,1,1],
    "obelisk":["方尖碑",2400,12,"lance",400,15,20,70,18,0,1,1],
    "cobalt":["蓝钢飞枪",2400,12,"lance",400,18,12,80,10,5,1,2],
    "tide":["海潮三叉戟",2400,12,"lance",400,22,15,85,9,15,1,1],
    "pole":["极北星",3200,16,"lance",600,20,17,95,8,10,1,1],
    "hatchet":["樵夫短斧",200,4,"axe",0,32,6,85,7,0,1,1],
    "mallet":["木槌",200,4,"axe",0,28,8,75,10,0,1,1],
    "francisca":["回旋斧",400,4,"axe",30,16,5,75,7,0,1,2],
    "adze":["船匠锛",400,4,"axe",30,30,8,80,9,5,1,1],
    "bearded":["长须斧",400,4,"axe",30,24,10,70,11,5,1,1],
    "maul":["攻城锤",800,5,"axe",80,28,16,60,18,0,1,1],
    "boarding":["登船斧",800,5,"axe",80,24,10,85,8,0,1,1],
    "pick":["鹰嘴镐",800,5,"axe",80,18,11,75,9,10,1,1],
    "crescent":["新月战斧",1200,8,"axe",150,25,13,80,12,0,1,1],
    "killer_axe":["必杀斧",1200,8,"axe",150,17,11,70,12,30,1,1],
    "tomahawk":["骨柄飞斧",1200,8,"axe",150,18,9,70,10,5,1,2],
    "square":["方头战锤",1200,8,"axe",150,24,15,70,14,5,1,1],
    "ice_axe":["冰川斧",1600,10,"axe",250,20,14,85,10,5,1,1],
    "anchor":["断锚",1600,10,"axe",250,27,19,65,19,0,1,1],
    "execution":["行刑双斧",1600,10,"axe",250,15,16,70,14,20,1,1],
    "gale":["暴风手斧",1600,10,"axe",250,16,10,80,8,0,1,2],
    "forge_hammer":["锻王巨锤",2400,12,"axe",400,25,21,65,21,5,1,1],
    "raven":["乌鸦喙",2400,12,"axe",400,18,15,85,11,20,1,1],
    "comet":["彗尾飞斧",2400,12,"axe",400,16,13,75,12,10,1,2],
    "rift":["裂谷之牙",3200,16,"axe",600,21,20,80,15,15,1,1],
    "shortbow":["短弓",200,4,"bow",0,30,3,90,3,0,1,2],
    "sling":["猎鸟弓",200,4,"bow",0,35,4,95,4,0,2,2],
    "light_crossbow":["轻弩",400,4,"bow",30,21,6,80,8,0,1,2],
    "elm":["榆木弓",400,4,"bow",30,32,5,90,4,5,2,2],
    "horsebow":["骑射弓",800,5,"bow",80,20,7,85,5,0,1,2],
    "warbow":["战弓",800,5,"bow",80,23,12,70,12,0,2,2],
    "sniper":["狙击弓",800,5,"bow",80,18,9,85,8,5,3,3],
    "heavy_crossbow":["重弩",1200,8,"bow",150,16,13,70,16,0,2,3],
    "recurve":["反曲弓",1200,8,"bow",150,26,10,90,6,0,2,2],
    "killer_bow":["必杀弓",1200,8,"bow",150,17,9,80,7,25,2,2],
    "sight":["望远弩",1200,8,"bow",150,18,11,95,12,0,3,3],
    "reedbow":["苇梢短弓",1200,8,"bow",150,24,6,95,3,10,1,2],
    "silk":["丝弦长弓",1600,10,"bow",250,20,10,85,7,5,2,3],
    "claw":["鹰爪弩",1600,10,"bow",250,19,11,80,10,15,1,2],
    "yew":["紫杉战弓",1600,10,"bow",250,25,15,75,10,5,2,2],
    "falcon":["白隼",1600,10,"bow",250,15,12,90,6,15,3,3],
    "hornbow":["角弓",2400,12,"bow",400,24,14,90,6,10,2,2],
    "northwatch":["北境瞭望",2400,12,"bow",400,18,16,80,14,5,2,3],
    "stinger":["蜂刺袖弩",2400,12,"bow",400,16,10,95,4,20,1,2],
    "horizon":["天际线",3200,16,"bow",600,20,17,90,9,15,3,3],
    "wrap":["布缠手",200,4,"fist",0,36,2,100,1,0,1,1],
    "brass":["黄铜指虎",400,4,"fist",30,28,5,85,4,5,1,1],
    "nails":["钉拳",400,4,"fist",30,22,6,80,6,0,1,1],
    "talons":["猫爪",400,4,"fist",30,20,3,95,2,10,1,1],
    "stone":["砾岩重拳",800,5,"fist",80,28,11,75,10,0,1,1],
    "blade_arm":["拳刃",800,5,"fist",80,21,7,90,4,10,1,1],
    "mist":["雾纱拳套",800,5,"fist",80,20,3,90,3,0,1,2],
    "killer_fist":["必杀爪",1200,8,"fist",150,20,8,85,5,20,1,1],
    "hook":["铁钩拳",1200,8,"fist",150,25,10,80,7,5,1,1],
    "twin":["双环刃",1200,8,"fist",150,25,8,95,3,5,1,1],
    "pulse":["脉冲拳甲",1200,8,"fist",150,16,5,85,5,5,1,2],
    "bear":["灰熊掌",1600,10,"fist",250,24,14,75,11,0,1,1],
    "mantis":["螳螂刃",1600,10,"fist",250,18,10,90,4,15,1,1],
    "thread":["银丝缠手",1600,10,"fist",250,30,9,100,2,0,1,1],
    "prism":["棱镜护拳",1600,10,"fist",250,18,7,80,6,10,1,2],
    "anvil":["铁砧重拳",2400,12,"fist",400,22,16,80,12,5,1,1],
    "lynx":["猞猁之爪",2400,12,"fist",400,19,12,95,4,20,1,1],
    "nova":["新星拳套",2400,12,"fist",400,16,9,85,6,5,1,2],
    "zenith":["无影双刃",3200,16,"fist",600,20,15,95,5,15,1,1],
    "spark":["火种坠饰",200,4,"magic",0,30,3,100,2,0,1,2],
    "gimbal":["浑天环",400,4,"magic",30,26,6,85,5,0,1,2],
    "amber":["琥珀镜",800,5,"magic",80,23,7,90,6,5,1,2],
    "rod":["引雷针",1200,8,"magic",150,18,10,75,8,10,1,2],
    "dial":["风向仪",1600,10,"magic",250,16,8,85,7,0,1,3],
    "compass":["星航盘",2400,12,"magic",400,20,13,85,9,5,1,2],
    "sun":["神殿烛台",200,4,"magic",0,30,3,95,3,5,1,2],
    "halo":["光晕铃",400,4,"magic",30,27,5,95,4,0,1,2],
    "choir":["圣歌谱",800,5,"magic",80,24,6,90,3,10,1,2],
    "dawn":["晨光宝珠",1200,8,"magic",150,22,9,85,6,5,1,2],
    "censer":["白金香炉",1600,10,"magic",250,25,12,80,10,0,1,2],
    "aurora":["极光之冠",2400,12,"magic",400,18,11,95,5,15,1,2],
    "ink":["墨晶石",200,4,"magic",0,25,5,80,4,0,1,2],
    "omen":["凶兆牌",400,4,"magic",30,20,6,80,4,10,1,2],
    "skull":["骨刻面具",800,5,"magic",80,24,9,75,8,0,1,2],
    "veil":["夜幕灯",1200,8,"magic",150,18,8,85,5,15,1,2],
    "abyss":["深渊之眼",1600,10,"magic",250,17,14,70,11,5,1,2],
    "eclipse":["日蚀法球",2400,12,"magic",400,16,13,80,8,20,1,2],
    "astrolabe":["遗迹星盘",2400,14,"magic",0,20,8,90,6,0,1,2],
    "shard":["时砂断片",2400,14,"magic",0,15,6,85,4,5,1,3],
    "quartz":["石英透镜",800,5,"magic",80,24,8,85,7,0,1,2],
    "orbit":["群星之轨",3200,16,"magic",600,20,15,90,9,10,1,2],
    "oak_staff":["橡木杖",200,4,"staff",0,35,4,85,6,0,1,1],
    "pilgrim":["朝圣短杖",400,4,"staff",30,30,4,95,3,0,1,1],
    "palm":["礼仪权杖",800,5,"staff",80,26,7,90,6,5,1,1],
    "bell":["银铃杖",1200,8,"staff",150,25,6,95,4,10,1,1],
    "abbot":["修院长杖",1600,10,"staff",250,40,8,85,8,0,1,1],
    "crook":["牧星杖",2400,12,"staff",400,24,10,90,6,5,1,2],
    "jade":["碧玉龙石",1600,13,"dragon",0,30,6,95,3,5,1,1],
    "basalt":["玄武龙石",1600,13,"dragon",0,24,12,75,10,0,1,1],
    "opal":["火彩龙石",1600,13,"dragon",0,20,7,85,5,0,1,2],
    "agate":["缟玛瑙龙石",1600,13,"dragon",0,18,9,85,6,15,1,1]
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
    "charm":["四叶坠饰",600,4,"accessory",{"luck":5}],
    "buckler":["圆木小盾",300,4,"armor",{"def":1,"luck":1,"wt":2}],
    "kite":["鸢形盾",300,5,"armor",{"def":2,"res":1,"wt":4}],
    "mirror":["镜面盾",800,8,"armor",{"def":1,"res":3,"wt":2}],
    "pavise":["落地大盾",800,8,"armor",{"def":5,"spd":-1,"wt":6}],
    "scale":["龙鳞盾",1100,10,"armor",{"def":3,"res":3,"wt":6}],
    "vanguard":["铁骑护甲",500,6,"armor",{"def":3,"con":1,"wt":5}],
    "cape":["旅者斗篷",300,4,"armor",{"res":1,"wt":1}],
    "duelist":["决斗背心",500,6,"armor",{"def":1,"spd":1,"wt":1}],
    "scout":["斥候软甲",300,5,"armor",{"def":1,"skl":1,"wt":2}],
    "brigandine":["铆钉甲",500,7,"armor",{"def":2,"con":1,"wt":4}],
    "brigade":["卫队链甲",800,8,"armor",{"def":3,"res":1,"wt":5}],
    "pelt":["北境皮袄",300,5,"armor",{"def":1,"res":2,"wt":3}],
    "tunic":["林地短衫",300,4,"armor",{"luck":2,"wt":1}],
    "ranger":["游侠护肩",800,9,"armor",{"def":1,"skl":2,"wt":3}],
    "plate":["近卫板甲",1100,10,"armor",{"def":5,"res":1,"wt":9}],
    "fortress":["堡垒重铠",1800,14,"armor",{"def":7,"res":2,"spd":-2,"wt":11}],
    "storm":["风暴胸甲",1400,12,"armor",{"def":3,"str":2,"wt":6}],
    "sand":["沙蜥鳞甲",800,8,"armor",{"def":2,"spd":1,"wt":3}],
    "duke":["公爵礼甲",1100,10,"armor",{"def":2,"res":2,"luck":2,"wt":5}],
    "mail_coat":["锁环外衣",500,6,"armor",{"def":2,"skl":1,"wt":3}],
    "rider":["鞍上短甲",800,9,"armor",{"def":2,"con":2,"wt":5}],
    "gladiator":["角斗肩甲",500,7,"armor",{"str":1,"def":2,"wt":4}],
    "hunter":["猎人披风",500,6,"armor",{"spd":1,"luck":1,"wt":2}],
    "banner_coat":["旗手护衣",1100,10,"armor",{"def":1,"res":1,"con":2,"wt":3}],
    "archer":["弓手胸护",800,8,"armor",{"skl":2,"res":1,"wt":2}],
    "quilt":["棉布战袍",300,4,"armor",{"def":1,"con":1,"wt":2}],
    "fencer":["击剑夹克",1100,11,"armor",{"def":1,"skl":2,"spd":1,"wt":2}],
    "warden":["守门人甲",1400,12,"armor",{"def":4,"con":3,"wt":8}],
    "onyx":["黑玉盾",1400,13,"armor",{"def":2,"res":5,"wt":6}],
    "sailor":["水手短衣",300,4,"armor",{"con":1,"luck":1,"wt":1}],
    "priest":["祈愿法衣",500,6,"armor",{"res":2,"luck":1,"wt":1}],
    "scholar":["学院长袍",300,5,"armor",{"mag":1,"res":1,"wt":1}],
    "scribe":["抄经袍",500,7,"armor",{"skl":1,"res":2,"wt":2}],
    "astral":["星象师袍",1100,10,"armor",{"mag":2,"res":2,"wt":3}],
    "silence":["静默披肩",800,8,"armor",{"res":4,"wt":3}],
    "lace":["银线祭衣",1400,12,"armor",{"res":3,"luck":3,"wt":2}],
    "witch":["夜巫斗篷",1400,13,"armor",{"mag":3,"def":-1,"res":2,"wt":2}],
    "feather":["羽织上衣",1100,10,"armor",{"spd":2,"res":1,"wt":1}],
    "sunset":["晚霞纱衣",1100,11,"armor",{"mag":1,"spd":1,"res":1,"wt":1}],
    "oath":["誓卫圣袍",1800,14,"armor",{"def":2,"res":4,"wt":3}],
    "golem":["人偶外壳",1800,14,"armor",{"def":6,"con":2,"res":-1,"wt":8}],
    "dread":["荆刺重盾",1800,15,"armor",{"def":4,"str":3,"spd":-1,"wt":7}],
    "lion":["狮心甲",2400,16,"armor",{"str":2,"def":4,"res":2,"wt":7}],
    "goshen":["圣塔披风",2400,16,"armor",{"mag":2,"res":3,"skl":1,"wt":2}],
    "lens":["单片镜",300,4,"accessory",{"skl":2}],
    "wrist":["铁腕带",300,4,"accessory",{"con":2}],
    "dice":["旅人骨骰",300,4,"accessory",{"luck":3}],
    "bead":["祷珠",300,4,"accessory",{"res":2}],
    "gauntlet":["守备护腕",300,5,"accessory",{"def":2}],
    "earring":["铜叶耳环",300,4,"accessory",{"spd":1}],
    "seal":["学者印章",300,5,"accessory",{"skl":1,"mag":1}],
    "medal":["老兵勋章",300,5,"accessory",{"str":1,"def":1}],
    "ivory_ring":["象牙扳指",500,6,"accessory",{"skl":1,"str":1}],
    "rosary":["银质念珠",500,6,"accessory",{"res":1,"luck":2}],
    "sash":["武馆腰带",500,6,"accessory",{"str":1,"con":1}],
    "flute":["苇笛",500,6,"accessory",{"mag":1,"luck":2}],
    "sock":["轻软足袋",500,7,"accessory",{"spd":1,"skl":1}],
    "ribbon":["幸运发带",500,7,"accessory",{"spd":1,"luck":2}],
    "brooch":["松枝胸针",500,7,"accessory",{"def":1,"res":1}],
    "crest_pin":["家纹别针",800,8,"accessory",{"str":1,"luck":3}],
    "guard_band":["护臂绷带",500,7,"accessory",{"con":1,"def":1}],
    "locker":["双生挂坠",800,8,"accessory",{"str":2,"mag":2}],
    "atlas":["行军笔记",800,8,"accessory",{"skl":2,"luck":2}],
    "insight":["贤者目镜",800,9,"accessory",{"skl":3}],
    "brace":["重力手镯",800,8,"accessory",{"con":4,"spd":-1}],
    "tower_pin":["城垛徽章",800,9,"accessory",{"def":3,"spd":-1}],
    "bone_ring":["狼骨戒",800,9,"accessory",{"str":2,"skl":1}],
    "glass_bead":["水晶念珠",800,9,"accessory",{"mag":2,"res":1}],
    "sandals":["风沙凉鞋",1100,10,"accessory",{"mov":1,"def":-1,"spd":1}],
    "compass_pin":["探路罗盘",1100,10,"accessory",{"mov":1,"skl":2,"res":-2}],
    "knife_sheath":["猎刀鞘",1100,10,"accessory",{"str":2,"con":2}],
    "buckle":["鹰纹腰扣",1100,10,"accessory",{"skl":2,"con":2}],
    "feather_pin":["白羽胸针",1100,10,"accessory",{"spd":1,"res":2}],
    "dust":["星尘香囊",1100,11,"accessory",{"mag":2,"skl":2}],
    "mask":["半面舞具",1100,11,"accessory",{"spd":2,"luck":2,"def":-1}],
    "night_pin":["夜巡哨",1100,11,"accessory",{"skl":2,"def":1}],
    "coin":["双面金币",1100,11,"accessory",{"luck":7,"skl":-1}],
    "flint":["生火石",1400,12,"accessory",{"str":3,"luck":2,"res":-1}],
    "clasp":["白榆叶扣",1400,12,"accessory",{"def":2,"res":2}],
    "code":["密文护符",1400,12,"accessory",{"res":3,"skl":1}],
    "crystal":["梦境碎晶",1400,13,"accessory",{"mag":3,"spd":1,"con":-2}],
    "bell_pin":["青铜铃",1400,13,"accessory",{"spd":2,"skl":2,"str":-1}],
    "pilgrim_pin":["苦行脚环",1800,14,"accessory",{"mov":1,"con":2,"spd":-1}],
    "rune_band":["符文绑带",1800,14,"accessory",{"str":2,"mag":2,"skl":1}],
    "earth":["大地护符",1800,14,"accessory",{"def":3,"con":2,"spd":-1}],
    "frost":["霜花耳坠",1800,15,"accessory",{"res":4,"luck":2}],
    "marshal":["元帅绶带",2400,16,"accessory",{"str":2,"def":2,"skl":1}],
    "moon":["月轮冠饰",2400,16,"accessory",{"mag":2,"res":2,"spd":1}]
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
    "talon":["铁爪狮鹫",1400,8,{"skl":2},["狮鹫","金翼","圣裁"]],
    "courier":["驿道快马",1600,8,{"skl":1,"res":1},["骑士","弓骑","魔骑","游骑","重装"]],
    "dune":["流沙鸵鸟",1600,8,{"spd":2,"luck":1},["骑士","弓骑","游骑"]],
    "grey":["灰脊战狼",1600,7,{"str":2,"skl":1},["圣骑","弓骑","游骑","狼骑"]],
    "hart":["月斑巨鹿",1600,8,{"mag":1,"res":2},["森林祭司","灵弓","魔骑","魔法骑"]],
    "granite":["岩背巨犀",1600,5,{"def":4,"con":2},["重骑","重装","破城"]],
    "cloud":["云海飞马",1600,7,{"spd":1,"res":3},["飞马","苍翼","圣翼"]],
    "ember":["烬红飞龙",1600,7,{"str":1,"def":3},["龙骑","龙枪"]],
    "bronze_beak":["铜喙狮鹫",1600,7,{"skl":2,"spd":1},["狮鹫","金翼","圣裁"]]
}
const FAMILIES := {
    "战马":["horse","charger","courier"], "鸵鸟":["ostrich","redwing","dune"],
    "战狼":["wolf","snowwolf","grey"], "巨鹿":["deer","stag","hart"],
    "巨犀":["rhino","horn","granite"], "飞马":["pegasus","sky","cloud"],
    "飞龙":["wyvern","drake","ember"], "狮鹫":["griffin","talon","bronze_beak"]
}
const CATEGORIES := {"sword":"剑","lance":"枪","axe":"斧","bow":"弓与弩","fist":"拳套与爪",
    "magic":"法器","staff":"杖","dragon":"龙石","armor":"防具","accessory":"饰品",
    "mount":"坐骑","rune":"符文","book":"训练书","supply":"补给与证书"}
const SCHOOL_NAMES := {"reason":"理","light":"光","dark":"暗","ancient":"古代"}
const AIR := ["pegasus","sky","wyvern","drake","griffin","talon","cloud","ember","bronze_beak"]
const STAT := {"def":"防御","res":"魔防","wt":"重量","mov":"移动","str":"力量","mag":"魔力",
    "spd":"速度","luck":"幸运","skl":"技巧","con":"体格","hit":"命中","mt":"威力","crit":"暴击"}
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


static func category(key: String, item: Array) -> String:
    if item.size() > 3:
        return item[3]
    if WEAR.has(key):
        return WEAR[key][3]
    if MOUNTS.has(key):
        return "mount"
    if RUNES.has(key):
        return "rune"
    return "book" if key in BOOKS else "supply"


static func requirement(key: String) -> int:
    if key in ["mithril","obsidian"]:
        return 0
    if SPECIAL.has(key) and SPECIAL[key][1] >= 2400:
        return 12 if SPECIAL[key][4] == 600 else 6
    if MOUNTS.has(key) and MOUNTS[key][1] >= 1600:
        return 6
    return 6 if WEAR.has(key) and WEAR[key][1] >= 1800 else 0


static func source(key: String, item: Array) -> String:
    if requirement(key) > 0:
        return "远行商队"
    match category(key,item):
        "mount": return "军团马厩"
        "armor","accessory": return "防具商"
        "rune","book","supply": return "物资车" if key == "potion" else "行商"
    return "武器商"


static func limit(key: String, chapter: int) -> int:
    if key in ["promotion","transfer"]:
        return -1 if chapter >= 14 else (3 if chapter >= 10 else 1)
    if requirement(key) > 0 or (SPECIAL.has(key) and SPECIAL[key][1] >= 1600):
        return 1
    if key.begins_with("silver_") or key in ["mithril","obsidian","manual"]:
        return 1
    return -1


static func summary(key: String, item: Array) -> String:
    if item.size() > 3:
        var grade: String = "专用" if item[3]=="dragon" or SCHOOLS.get(key)=="ancient" else str(RANK[item[4]])+" 级"
        return "%s　威力 %d　命中 %d　暴击 %d　重量 %d　射程 %d–%d　耐久 %d" % [
            grade,item[6],item[7],item[9],item[8],item[10],item[11],item[5]]
    if REMEDIES.has(key):
        var pair: Array = REMEDIES[key]
        var effects := PackedStringArray()
        if pair[0]:
            effects.append("恢复 %d 生命" % pair[0])
        if pair[1]:
            effects.append("恢复 %d 耐久" % pair[1])
        return "　".join(effects)
    if key.ends_with("_text"):
        return "对应武器熟练 +20，需职业可用"
    if RUNES.has(key) and key != "light":
        return modifiers(RUNES[key])
    if WEAR.has(key) or MOUNTS.has(key):
        var mods: Dictionary = WEAR[key][4] if WEAR.has(key) else MOUNTS[key][3]
        var lines: Array[String] = []
        if MOUNTS.has(key):
            lines.append("移动 %d　%s" % [MOUNTS[key][2], "、".join(MOUNTS[key][4])])
        lines.append(modifiers(mods))
        return "　".join(lines)
    return {"key":"开锁用，需地图交互支持","torch":"照明用，需地图交互支持",
        "promotion":"职业晋升","transfer":"同阶转业","book":"武器熟练 +10","manual":"武器熟练 +40",
        "light":"重量 -2，最低 1"}.get(key,"")


static func modifiers(mods: Dictionary) -> String:
    var lines := PackedStringArray()
    for stat: String in mods:
        lines.append("%s %+d" % [STAT[stat],mods[stat]])
    return "　".join(lines)
