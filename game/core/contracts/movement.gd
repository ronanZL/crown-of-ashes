extends RefCounted

# 共用地图中的 # 表示实体障碍和关闭的门，r 表示深水。
static func cost(unit: Dictionary, tile: String) -> int:
    if tile == "#":
        return -1
    if unit.get("flying",false):
        return 1
    if tile == "r":
        return 1 if unit.get("role","") in ["海盗","海霸王"] else -1
    if tile == "f":
        if unit.get("battle",{}).get("personal",{}).get("command_c",false):
            return 1
        if unit.get("mount","") in ["wolf","snowwolf","deer","stag"] or unit.get("role","") in ["盗贼","刺客"]:
            return 1
        if unit.get("armored",false) or unit.get("mounted",false):
            return 3
        return 2
    return 1
