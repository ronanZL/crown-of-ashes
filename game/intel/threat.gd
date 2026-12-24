extends RefCounted

const Magic = preload("res://spells/grimoire.gd")
const Field = Magic.Field
const Tactics = preload("res://ai/tactics.gd")

var _board: Script
var _combat: Script
var _rows: Array
var _army: Array
var _field: Dictionary
var _enemies: Dictionary = {}
var _moves: Dictionary = {}
var _areas: Dictionary = {}
var _sources: Dictionary = {}
var _heat: Dictionary = {}
var _opened: Dictionary = {}
var _occupied: Dictionary = {}
var _last_unit: Dictionary = {}
var _risks: Dictionary = {}


func rebuild(army: Array, rows: Array, board: Script, combat: Script, field: Dictionary = {}) -> void:
    _board = board
    _combat = combat
    _field = field.duplicate(true)
    _rows = Field.terrain(rows, _field)
    _army = []
    _enemies.clear()
    _moves.clear()
    _areas.clear()
    _sources.clear()
    _heat.clear()
    _opened.clear()
    _occupied.clear()
    _last_unit.clear()
    _risks.clear()
    for u: Dictionary in army:
        if u.hp <= 0 or u.get("rescued", false) or u.get("battle", {}).get("absent", false):
            continue
        _army.append(u.duplicate(true))
        _occupied[u.pos] = u.id
    for enemy: Dictionary in _army:
        if enemy.team != 1 or enemy.get("disabled", false) or not Field.valid(enemy.pos, _rows, _field):
            continue
        enemy.acted = false # 下一敌方阶段重新行动。
        var stops: Array = _board.reachable(enemy, _army, _rows)
        var available: Dictionary = {}
        for p: Vector2i in stops:
            if Field.valid(p, _rows, _field):
                available[p] = true
        _moves[enemy.id] = available.keys()
        if not _armed(enemy):
            continue
        _enemies[enemy.id] = enemy
        _areas[enemy.id] = _index(enemy, stops, _sources)
        # 仅为可能挡路的我军补录让出原位后新增的攻击格。
        var limit := mini(enemy.mov, enemy.get("battle", {}).get("move_limit", enemy.mov))
        for ally: Dictionary in _army:
            if ally.team != 0 or Field.distance(enemy.pos, ally.pos) > limit:
                continue
            var others := _army.duplicate()
            others.erase(ally)
            var expanded: Array = _board.reachable(enemy, others, _rows)
            if ally.pos in expanded:
                _index(enemy, expanded, _opened.get_or_add(ally.id, {}), available)
    for cell: Vector2i in _sources:
        _heat[cell] = _sources[cell].size()


func _armed(enemy: Dictionary) -> bool:
    var battle: Dictionary = enemy.get("battle", {})
    # 普攻不消耗耐久，有限法术则按每击扣次。
    if enemy.kind == "staff":
        return false
    if enemy.kind == "magic":
        if battle.get("silenced", false) or "silence" in battle.get("ailments", []):
            return false
        var reach := Magic.range_for(enemy)
        enemy.min_range = reach.x
        enemy.max_range = reach.y
    return enemy.max_range >= maxi(1, enemy.min_range) and battle.get("spell_uses", 1) > 0


# Board 按移动耗费升序给出停点。先遇到射击位再遇到目标格，则最短路必不穿过目标。
# 否则用 NONE 标记，悬停时才需检查落点占位是否切断路线。
func _index(enemy: Dictionary, stops: Array, index: Dictionary, skip: Dictionary = {}) -> Dictionary:
    var actor := enemy.duplicate()
    var seen := {}
    var area := {}
    for p: Vector2i in stops:
        seen[p] = true
        if p in skip or not Field.valid(p, _rows, _field):
            continue
        actor.pos = p
        var zone := Field.region(p, _field)
        for cell: Vector2i in Tactics.range_cells(actor, _rows):
            if cell in area or cell == p or not Field.valid(cell, _rows, _field):
                continue
            if zone != Field.region(cell, _field):
                continue
            area[cell] = true
            var sources: Dictionary = index.get_or_add(cell, {})
            sources[enemy.id] = Field.NONE if cell in seen else p
    return area


func overlay(ids: Array, all_enemies: bool) -> Dictionary:
    var heat := _heat.duplicate() if all_enemies else {}
    var moves := {}
    for id: int in _moves:
        var locked := id in ids
        if locked:
            for p: Vector2i in _moves[id]:
                moves[p] = true
        if locked and not all_enemies:
            for cell: Vector2i in _areas.get(id, {}):
                heat[cell] = heat.get(cell, 0) + 1
    return {"heat":heat, "moves":moves.keys()}


func _recheck(enemy: Dictionary, target: Dictionary) -> Vector2i:
    var projected := _army.duplicate()
    for i: int in projected.size():
        if projected[i].id == target.id:
            projected[i] = target
            break
    var zone := Field.region(target.pos, _field)
    for p: Vector2i in _board.reachable(enemy, projected, _rows):
        var distance := Field.distance(p, target.pos)
        if distance < enemy.min_range or distance > enemy.max_range:
            continue
        if not Field.valid(p, _rows, _field) or zone != Field.region(p, _field):
            continue
        if enemy.kind != "magic" or Field.sight(p, target.pos, _rows):
            return p
    return Field.NONE


func risk(u: Dictionary, cell: Vector2i) -> Dictionary:
    if u.is_empty() or u.team != 0 or u.hp <= 0 or u.get("rescued", false) \
            or u.get("battle", {}).get("absent", false) or _occupied.get(cell, u.id) != u.id \
            or not Field.valid(cell, _rows, _field):
        return {"count":0, "damage":0, "lethal":false, "text":"无法推测该落点"}
    # 同一行动内允许换装、换人。只保留当前单位的落点结果。
    if _last_unit != u:
        _last_unit = u.duplicate(true)
        _risks.clear()
    if cell in _risks:
        return _risks[cell].duplicate()
    var count := 0
    var damage := 0
    var target := u.duplicate()
    target.pos = cell
    var battle: Dictionary = target.get("battle", {})
    target.def += battle.get("ward", 0)
    target.res = target.get("res", 0) + battle.get("ward", 0)
    var sources: Dictionary = _sources.get(cell, {}).duplicate()
    sources.merge(_opened.get(u.id, {}).get(cell, {}))
    for id: int in sources:
        var actor: Dictionary = _enemies[id].duplicate()
        var origin: Vector2i = sources[id]
        if origin == Field.NONE:
            origin = _recheck(actor, target)
            if origin == Field.NONE:
                continue
        actor.pos = origin
        var result: Dictionary = _combat.preview(actor, target, _rows)
        if result.is_empty():
            continue
        var side: Dictionary = result.attacker
        count += 1
        if battle.get("immune", false):
            continue
        damage += side.damage
        if side.count == 2 and actor.get("battle", {}).get("spell_uses", 2) >= 2:
            damage += side.follow_damage
    var lethal: bool = damage >= u.hp
    var hint := "推测 · %d 敌可攻，普攻合计 %d" % [count, damage]
    if lethal:
        hint += " · 有阵亡风险"
    _risks[cell] = {"count":count, "damage":damage, "lethal":lethal, "text":hint}
    return _risks[cell].duplicate()
