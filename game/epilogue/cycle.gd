extends RefCounted

const COLLECTIONS := ["stories","music","supports","lore","epilogues","claims"]
const AWARD := 3
const OPTIONS := {
    "gold":["远行资助",1,"下周目初始金币额外增加 500。"],
    "experience":["熟能生巧",2,"下周目战斗经验按 125% 计算。"]
}


static func _merge(target: Array, source: Variant) -> void:
    if source is Array:
        for value: Variant in source:
            if value is String and value!="" and value not in target:
                target.append(value)


static func _remember(target: Array, page: Dictionary, route: String) -> void:
    if route not in ["A","B","C","S"]:
        return
    var record := {"route":route}
    for field: String in ["group","title","label","text"]:
        if not page.get(field) is String:
            return
        record[field] = page[field]
    if record not in target:
        target.append(record)


# 只创建可提交的快照。主控在同一个存档事务中保存领奖记录与余额。
static func collect(book: Dictionary, camp: Dictionary) -> Dictionary:
    var previous: Dictionary = camp.get("legacy",{})
    var unlocks: Dictionary = camp.get("unlocks",{})
    var legacy := {"points":maxi(0,previous.get("points",0)),"pages":[]}
    for category: String in COLLECTIONS:
        legacy[category] = []
        _merge(legacy[category],previous.get(category,[]))
        if category!="claims":
            _merge(legacy[category],unlocks.get(category,[]))
    for item: Variant in previous.get("pages",[]):
        if item is Dictionary:
            _remember(legacy.pages,item,item.get("route",""))
    var claim := str(camp.get("clear_id",""))
    if claim=="":
        claim = "route-"+str(book.route)
    if claim not in legacy.claims:
        legacy.claims.append(claim)
        legacy.points += AWARD
    _merge(legacy.epilogues,[book.route])
    for page: Dictionary in book.entries:
        _remember(legacy.pages,page,book.route)
    return legacy


static func cost(selected: Array) -> int:
    var total := 0
    for key: String in OPTIONS:
        if key in selected:
            total += OPTIONS[key][1]
    return total


static func prepare(legacy: Dictionary, selected: Array) -> Dictionary:
    var spent := cost(selected)
    if spent>legacy.points:
        return {}
    var snapshot := legacy.duplicate(true)
    snapshot.points -= spent
    var bonus := {}
    if "gold" in selected:
        bonus.start_gold_bonus = 500
    if "experience" in selected:
        bonus.xp_percent = 125
    return {"legacy":snapshot,"bonuses":bonus}
