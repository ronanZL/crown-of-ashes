extends RefCounted

const ROWS: Array[String] = [
    "ff....fr...f.ff",
    "f..f...r..ff..f",
    "...f..fr......f",
    "=======b=======",
    ".f..=..r..=..f.",
    "....=.frf.=..#.",
    ".#..=..rf.=....",
    ".f..=..r..=..f.",
    "=======b=======",
    "..ff..fr...f...",
    "f...f..r..ff..f",
    "ff....frf....ff",
]


static func roster() -> Array:
    # id, name, role, sprite, x,y, hp,str,skl,spd,luck,def,con,mov, mounted, weapon, kind,mt,hit,wt
    var data := [
        [1, "艾德里安", "王族剑士", "prince", 2,5, 20,6,7,8,6,5,7,5, false, "晨誓","sword",7,95,4],
        [2, "罗兰", "圣骑士", "roland", 1,7, 35,15,14,12,10,14,13,8, true, "守誓者","sword",6,90,5],
        [3, "艾琳娜", "骑士", "elena", 3,3, 18,5,7,9,8,5,6,7, true, "白蔷薇","lance",7,90,6],
        [101,"帝国先锋", "斧兵", "axe", 6,3, 18,6,4,5,1,3,9,4, false, "青铜斧","axe",7,75,9],
        [102,"帝国枪兵", "枪兵", "lance", 8,8, 19,7,6,7,2,5,8,5, false, "铁枪","lance",7,80,8],
        [103,"河岸射手", "弓兵", "bow", 10,2, 16,6,7,7,1,3,6,5, false, "铁弓","bow",6,85,5],
        [104,"帝国卫士", "剑士", "sword", 11,7, 20,8,7,9,2,6,8,5, false, "铁剑","sword",5,90,5],
        [105,"帝国射手", "弓兵", "bow", 12,9, 17,7,8,7,2,4,7,5, false, "铁弓","bow",6,85,5],
        [106,"渡口守将", "枪骑士", "captain", 13,4, 28,9,9,8,3,7,10,6, true, "钢枪","lance",10,75,9],
    ]
    var army: Array = []
    for s: Array in data:
        var reach: int = 2 if s[16] == "bow" else 1
        army.append({
            "id": s[0], "team": int(s[0] > 100), "name": s[1], "role": s[2], "sprite": s[3],
            "pos": Vector2i(s[4], s[5]), "hp": s[6], "max_hp": s[6], "str": s[7],
            "skl": s[8], "spd": s[9], "luck": s[10], "def": s[11], "con": s[12],
            "mov": s[13], "mounted": s[14], "weapon": s[15], "kind": s[16],
            "mt": s[17], "hit": s[18], "wt": s[19], "crit": 0,
            "min_range": reach, "max_range": reach, "acted": false,
        })
    return army
