extends RefCounted


# 每次只应用一级。装备中的重量含护甲，专武阶段模板只含武器本身。
static func upgrade(w: Dictionary) -> void:
    w.forge += 1
    if w.forge != 2:
        w.mt += 1
    if w.forge in [2,5]:
        w.hit += 5
        w.max_durability += 5
        w.durability += 5
    if w.forge == 3 or (w.forge == 4 and w.kind == "axe"):
        var weight: int = w.wt - w.get("gear_bonus", {}).get("wt", 0)
        if weight > 1:
            w.wt -= 1
        elif w.light_delta > 0:
            w.light_delta -= 1
    if w.forge == 5:
        w.crit += 5
