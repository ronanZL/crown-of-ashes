extends RefCounted

# 只在对应步战图集加载成功后启用。倍率按准备、连击、命中定帧和收招排列。
# 艾德里安保留 M18-D 的蓄势和突刺节奏。
const TEMPO := {
    1: Vector4.ONE,
    2: Vector4(1.26,1.22,1.24,1.16),
    11: Vector4(0.84,0.73,0.86,0.83),
    3: Vector4(1.05,0.89,1.03,0.97),
    4: Vector4(1.07,1.14,1.14,1.13),
    5: Vector4(0.94,0.87,1.0,0.91),
    14: Vector4(0.93,0.83,1.10,0.94),
    7: Vector4(1.08,0.93,0.95,1.0),
    10: Vector4(1.13,1.04,1.0,1.10),
    26: Vector4(1.10,1.08,1.05,1.14),
}
const NOTES := {
    1:"单手斜斩，蓄势突刺", 2:"沉肩稳步，重剑压阵", 11:"低身抢步，连击快收",
    3:"双手平枪，回抽再刺", 4:"屈膝起跳，过顶重劈", 5:"搭箭引弦，轻收再射",
    14:"左右连拳，贴身重击", 7:"举书聚能，推掌放出", 10:"高举圣杖，引光落下",
    26:"托石唤龙，俯身吐息",
}


static func tempo(id: int) -> Vector4:
    return TEMPO.get(id,Vector4.ONE)


# 出招与步法独立于判定。罗兰先踏稳再送肩，凯尔抢步跟上剑尖。
static func step(id: int, critical: bool, t: float) -> float:
    match id:
        2: return smoothstep(0.23,0.44,t) if critical else smoothstep(0.08,0.38,t)
        11: return smoothstep(0.28,0.453,t) if critical else smoothstep(0.06,0.39,t)
    return smoothstep(0.376,0.47,t) if critical else smoothstep(0.14,0.43,t)
