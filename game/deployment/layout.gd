extends RefCounted

const Frontier = preload("res://core/contracts/frontier.gd")
const Movement = preload("res://core/contracts/movement.gd")
# 与各章 scenarios.deploy 的剧情优先位一致。其余按实际出击名单分配。
const FIXED := {2:[6],4:[8,9],5:[10],13:[18,2],14:[19]}

var identity: Dictionary = {}
var allies: Dictionary = {}
var cells: Array[Vector2i] = []
var original: Array[int] = []
var order: Array[int] = []
var rows: Array = []
var locked: Array[int] = []
var reason := ""


func setup(run, army: Array) -> void:
    var chapter: int = run.chapter
    rows = run.data.rows.duplicate()
    var route: String = run.route()
    identity = {"chapter":chapter,"route":route,"rows":rows}
    if chapter in Frontier.SPECIAL:
        reason = "历史战役 · 固定小队"
    elif chapter == 16:
        reason = "议会 · 无自由部署"
    elif chapter < 1 or chapter > 19 or not run.mission.is_empty():
        reason = "仅限主线战役"
    var occupied := {}
    var participants := []
    for u: Dictionary in army:
        var p: Vector2i = u.pos
        var id: int = u.id
        if u.hp <= 0:
            continue
        if occupied.has(p) or p.y < 0 or p.y >= rows.size() or p.x < 0 or p.x >= rows[p.y].length():
            reason = "地图位置异常，沿用原位"
        occupied[p] = true
        if u.team != 0:
            continue
        if allies.has(id):
            reason = "出击名单重复，沿用原位"
        allies[id] = u
        cells.append(p)
        original.append(id)
        if id == run.data.get("lead",1) or id == 1 or id in FIXED.get(chapter,[]) \
                or id < 1 or id > 34 or u.get("temporary",false) or u.get("forced",false):
            locked.append(id)
        participants.append([id,p])
    identity.participants = participants
    identity.locked = locked
    order.assign(original)
    if reason == "" and original.size() - locked.size() < 2:
        reason = "自由位不足两人"


func accepts(ids: Variant) -> bool:
    if reason != "" or not ids is Array or ids.size() != original.size():
        return false
    var seen := {}
    for i in original.size():
        if not ids[i] is int or not allies.has(ids[i]) or seen.has(ids[i]):
            return false
        var id: int = ids[i]
        seen[id] = true
        if id == original[i]:
            continue
        var p := cells[i]
        if id in locked or Movement.cost(allies[id],rows[p.y][p.x]) < 0:
            return false
    return true


func restore(plan: Variant) -> bool:
    if plan is Dictionary and plan.get("map") is Dictionary \
            and plan.map == identity and accepts(plan.get("ids")):
        order.assign(plan.ids)
        return true
    return false


func exchange(a: int, b: int) -> bool:
    if a < 0 or b < 0 or a >= order.size() or b >= order.size() or a == b:
        return false
    var trial := order.duplicate()
    trial[a] = order[b]
    trial[b] = order[a]
    if not accepts(trial):
        return false
    order = trial
    return true


# 常用编队只保存自由位人选的相对次序，按本章可用的格子重新排布。
func recall(preset: Variant) -> bool:
    if not preset is Array:
        return false
    var available: Array[int] = []
    var seen := {}
    for id: Variant in preset:
        if not id is int or seen.has(id) or id < 1 or id > 34:
            return false
        seen[id] = true
        if allies.has(id) and id not in locked:
            available.append(id)
    if available.size() < 2:
        return false
    var trial := order.duplicate()
    # 未入预设的新成员保留当前格。
    var slots: Array[int] = []
    for i in order.size():
        if order[i] in available:
            slots.append(i)
    for i in slots.size():
        trial[slots[i]] = available[i]
    if not accepts(trial):
        return false
    order = trial
    return true
