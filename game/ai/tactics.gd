extends RefCounted

const SpellField = preload("res://spells/field.gd")
const Movement = preload("res://core/contracts/movement.gd")
const DIRS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]


static func range_cells(u: Dictionary, rows: Array) -> Array:
    var result: Array = []
    for dist in range(u.min_range, u.max_range + 1):
        for dx in range(-dist, dist + 1):
            var dy := dist - absi(dx)
            for sign_y in [-1, 1]:
                var p: Vector2i = u.pos + Vector2i(dx, dy * sign_y)
                if p.y >= 0 and p.y < rows.size() and p.x >= 0 and p.x < rows[p.y].length():
                    if u.get("kind","") != "magic" or SpellField.sight(u.pos,p,rows):
                        result.append(p)
                if dy == 0:
                    break
    return result


static func threat(army: Array, rows: Array, board: Script) -> Array:
    var cells := {}
    for u: Dictionary in army:
        if u.hp <= 0 or u.team != 1:
            continue
        var projected := u.duplicate()
        for p: Vector2i in board.reachable(u, army, rows):
            projected.pos = p
            for cell: Vector2i in range_cells(projected, rows):
                cells[cell] = true
    return cells.keys()


static func distance_field(u: Dictionary, goals: Array, army: Array, rows: Array) -> Dictionary:
    # Reverse flood from legal firing squares. Enemies block, allies can be crossed.
    var blocked := {}
    for other: Dictionary in army:
        if other.hp > 0 and other.team != u.team:
            blocked[other.pos] = true
    var queue: Array = []
    var cost := {}
    for enemy: Dictionary in goals:
        var origin := u.duplicate()
        origin.pos = enemy.pos
        for p: Vector2i in range_cells(origin, rows):
            if p not in blocked and p not in cost and Movement.cost(u,rows[p.y][p.x])>0:
                queue.append(p)
                cost[p] = 0
    while not queue.is_empty():
        var cell: Vector2i = queue.pop_front()
        var weight := Movement.cost(u,rows[cell.y][cell.x])
        var next_cost: int = cost[cell] + weight
        for dir: Vector2i in DIRS:
            var p := cell + dir
            if p.y < 0 or p.y >= rows.size() or p.x < 0 or p.x >= rows[p.y].length():
                continue
            if p in blocked or Movement.cost(u,rows[p.y][p.x])<0 or cost.get(p, 9999) <= next_cost:
                continue
            cost[p] = next_cost
            queue.append(p)
    return cost


static func expected(side: Dictionary) -> float:
    var h: float = side.hit
    var chance := h * (2.0 * h + 1.0) / 10000.0 if h <= 50 else 1.0 - (100.0 - h) * (199.0 - 2.0 * h) / 10000.0
    return chance * (side.damage + (side.follow_damage if side.count == 2 else 0)) if side.count else 0.0


static func choose(u: Dictionary, army: Array, rows: Array, board: Script, combat: Script) -> Dictionary:
    var targets := army.filter(func(v: Dictionary) -> bool: return v.team != u.team and v.hp > 0)
    var field := distance_field(u, targets, army, rows)
    var best := {"dest": u.pos, "victim": {}}
    var score := -100000.0
    var temp := u.duplicate()
    for p: Vector2i in board.reachable(u, army, rows):
        var cover := 1.0 if rows[p.y][p.x] == "f" else 0.0
        var advance: float = -field.get(p, 9999) * 5.0 + cover
        if advance > score:
            best = {"dest": p, "victim": {}}
            score = advance
        temp.pos = p
        var cells := range_cells(temp, rows)
        for target: Dictionary in targets:
            if target.pos not in cells:
                continue
            var pred: Dictionary = combat.preview(temp, target, rows)
            if pred.is_empty():
                continue
            var value := 100.0 + cover + minf(expected(pred.attacker), target.hp)
            value += 12.0 if pred.defender.remaining_hp == 0 else 0.0
            value -= expected(pred.defender) * 0.45
            if value > score:
                best = {"dest": p, "victim": target}
                score = value
    return best


# 可选策略。只接收战场公开单位，返回原始引用，移动、结算及剧情优先级由调用方负责。
const Careers = preload("res://progression/career_data.gd")
const Book = SpellField.Book
const AMBUSH_RADIUS := 4
const SORTIE_TURN := 4
const INTENTS := {
    "guard": "守卫·护住后排，拦截近敌",
    "raider": "突击·抢攻防御薄弱的敌人",
    "bow": "射手·避开反击，优先射击飞兵",
    "magic": "射手·远距施法，优先攻击低魔防目标",
    "rider": "骑兵·优先突袭射手与治疗者",
    "armor": "重甲·挡在后排与近敌之间",
    "medic": "治疗·优先救治半血及以下友军",
    "leader": "指挥·靠拢友军，集中火力",
}


static func _present(u: Dictionary) -> bool:
    return u.hp > 0 and not u.get("rescued", false) and not u.get("battle", {}).get("absent", false)


static func _visible(u: Dictionary, rows: Array, field: Dictionary) -> bool:
    return not u.get("hidden", false) and u.id not in field.get("hidden_ids", []) and SpellField.valid(u.pos, rows, field)


static func _staff_ready(u: Dictionary) -> bool:
    var stick := Book.staff(u)
    if stick.get("weapon", "") != "治疗杖" or stick.get("kind") != "staff" or stick.get("durability", 0) <= 0:
        return false
    var job := Careers.row(u.role)
    if job.is_empty() or "杖" not in job[1] or stick.get("bound", 0) not in [0, u.id]:
        return false
    if stick.get("required", 0) > 0:
        if not u.has("career") or not u.get("proficiency") is Dictionary:
            return false
        if Book.Weapons.status(u, u.role).staff.points < stick.required:
            return false
    var battle: Dictionary = u.get("battle", {})
    return not battle.get("silenced", false) and "silence" not in SpellField.statuses(u)


static func _profile(u: Dictionary) -> String:
    if u.has("kind") and u.has("role") and u.has("id") and _staff_ready(u):
        return "medic"
    if u.get("rank") == "boss":
        return "leader"
    if u.get("kind") in ["bow", "magic"]:
        return u.kind
    var job := Careers.row(u.get("role", ""))
    if u.get("armored", false) or (not job.is_empty() and job[0] == "重甲"):
        return "armor"
    if u.get("mounted", false) or u.get("flying", false) or (not job.is_empty() and job[0] == "骑乘"):
        return "rider"
    if u.get("name", "").begins_with("山贼") or u.get("kind") in ["axe", "fist"]:
        return "raider"
    return "guard"


static func _ambush(u: Dictionary) -> bool:
    var title: String = u.get("name", "")
    return u.get("ai_ambush", title.ends_with("伏兵") or title == "林中猎手")


# 仅描述公开职责，不预测具体目标。剧情命令可覆盖常规行为。
static func intent(u: Dictionary) -> String:
    if u.is_empty() or u.get("hidden", false):
        return ""
    if _ambush(u):
        return "伏击·敌入%d格或第%d回合起出击" % [AMBUSH_RADIUS, SORTIE_TURN]
    return INTENTS[_profile(u)]


static func _needs_aid(ally: Dictionary) -> bool:
    return ally.hp < ally.max_hp and not ally.get("disabled", false) and not ally.get("battle", {}).get("heal_block", false)


static func _heal_at(u: Dictionary, p: Vector2i, ally: Dictionary, rows: Array, field: Dictionary) -> int:
    if ally.id == u.id or ally.team != u.team or not _present(ally) or not _needs_aid(ally):
        return 0
    if SpellField.distance(p, ally.pos) != 1 or SpellField.region(p, field) != SpellField.region(ally.pos, field):
        return 0
    if not SpellField.valid(p, rows, field) or not SpellField.valid(ally.pos, rows, field):
        return 0
    return mini(ally.max_hp - ally.hp, Book.TABLE.heal_staff[8] + u.get("mag", 0))


# 主控在 travel 后调用。剧情改道、目标被移除、失去资格或重复提交时不消耗杖。
static func apply_heal(u: Dictionary, decision: Dictionary, army: Array, rows: Array, field: Dictionary = {}) -> int:
    var ally: Dictionary = decision.get("heal", {})
    if ally.is_empty() or u.pos != decision.dest or not decision.victim.is_empty():
        return 0
    if u.team != 1 or not _present(u) or u.get("acted", false) or u.get("disabled", false) or not _staff_ready(u):
        return 0
    if not _visible(ally, rows, field):
        return 0
    var public_units := army.filter(func(v: Dictionary) -> bool: return _visible(v, rows, field) and _present(v))
    if not is_same(SpellField.at(u.pos, public_units), u) or not is_same(SpellField.at(ally.pos, public_units), ally):
        return 0
    var amount := _heal_at(u, u.pos, ally, rows, field)
    if amount <= 0 or amount != decision.amount:
        return 0
    var stick := Book.staff(u)
    stick.durability -= 1
    ally.hp += amount
    u.acted = true
    return amount


# 只估计当前站位火力，不读取玩家后备装备、意图或随机序列。
static func _fire(units: Array, rows: Array) -> Dictionary:
    var fire := {}
    for unit: Dictionary in units:
        if unit.kind == "staff" or unit.get("disabled", false):
            continue
        for cell: Vector2i in range_cells(unit, rows):
            fire[cell] = fire.get(cell, 0) + 1
    return fire


static func _formation(p: Vector2i, style: String, allies: Array, foes: Array, risk: int) -> float:
    var back := style in ["bow", "magic", "medic"]
    var score := -risk * (7.0 if back or style == "leader" else 1.0)
    var adjacent := 0
    var shield := 0
    for ally: Dictionary in allies:
        if SpellField.distance(p, ally.pos) != 1:
            continue
        adjacent += 1
        var ranged: bool = ally.max_range > 1 or ally.kind == "staff"
        if back and not ranged:
            score += 4.0
        elif ranged and style in ["armor", "guard", "leader"]:
            # 站到射手与逼近的敌人之间，截住最短近战路线。
            for foe: Dictionary in foes:
                var d := SpellField.distance(ally.pos, foe.pos)
                if d <= 4 and SpellField.distance(p, foe.pos) < d:
                    shield = maxi(shield, 18 if style == "armor" else 12)
    if style == "leader":
        score += 7 * mini(2, adjacent)
    elif style == "guard":
        score += 3 * mini(2, adjacent)
    elif style == "raider":
        score += risk # 接受暴露以便抢攻
    return score + shield


static func _strike_score(style: String, foe: Dictionary, pred: Dictionary, focus: int) -> float:
    var damage := minf(expected(pred.attacker), foe.hp)
    var counter := expected(pred.defender)
    var score := damage - counter * (0.2 if style == "raider" else 0.8)
    if pred.defender.remaining_hp == 0 and damage > 0:
        score += 30.0
    if damage > 0:
        score += 6 * mini(focus, 2) + 8.0 * (1.0 - float(foe.hp) / foe.max_hp)
    if style == "rider" and (foe.max_range > 1 or foe.kind == "staff"):
        score += 13 # 切后排
    elif style == "leader":
        score += 6 * mini(focus, 2)
    elif style == "magic" and foe.def > foe.get("res", 0):
        score += mini(10, foe.def - foe.get("res", 0))
    elif style == "bow" and foe.get("flying", false):
        score += 12
    elif style == "guard" and pred.attacker.count == 2:
        score += 5
    elif style == "raider":
        score += maxi(0, 10 - foe.def)
    if style in ["bow", "magic"] and pred.defender.count == 0:
        score += 8
    return score


static func tactical(u: Dictionary, army: Array, rows: Array, board: Script, combat: Script,
        goal: Vector2i, turn: int, field: Dictionary = {}) -> Dictionary:
    var best := {"dest": u.pos, "victim": {}}
    if not _present(u) or u.get("acted", false) or u.get("disabled", false):
        return best
    var allies := []
    var foes := []
    for unit: Dictionary in army:
        if unit.id == u.id or not _visible(unit, rows, field) or not _present(unit):
            continue
        if unit.team == u.team:
            allies.append(unit)
        else:
            foes.append(unit)
    var ordered := goal != SpellField.NONE
    var style := _profile(u)
    var wounded := allies.filter(_needs_aid) if style == "medic" else []
    wounded.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.id < b.id)
    if not ordered:
        if _ambush(u) and turn < SORTIE_TURN and not foes.any(
                func(v: Dictionary) -> bool: return SpellField.distance(u.pos, v.pos) <= AMBUSH_RADIUS):
            return best
        if foes.is_empty() and wounded.is_empty():
            return best
    var danger := _fire(foes, rows)
    var support := _fire(allies, rows)
    var threats := {}
    if style == "guard":
        for foe: Dictionary in foes:
            if foe.kind == "staff" or foe.get("disabled", false):
                continue
            var reach := range_cells(foe, rows)
            for ally: Dictionary in allies:
                if (ally.max_range > 1 or ally.kind == "staff") and ally.pos in reach:
                    threats[foe.id] = true
                    break
    var visible := [u] + allies + foes
    var stops: Array = board.reachable(u, visible, rows)
    if ordered:
        # 允许向被占据的剧情格靠近。实际停步仍以含占位者的可达集为准。
        var route_units := visible.filter(func(v: Dictionary) -> bool: return v.pos != goal)
        var waypoint: Vector2i = u.pos
        for step: Vector2i in board.path_to(u, goal, route_units, rows):
            if step in stops and SpellField.valid(step, rows, field):
                waypoint = step
        stops = [waypoint]
    var advance := {}
    if stops.size() > 1:
        if not wounded.is_empty():
            # 兼修魔法的治疗者也必须贴邻施杖。
            var staff := u.duplicate()
            staff.merge({"kind": "staff", "min_range": 1, "max_range": 1}, true)
            advance = distance_field(staff, wounded, visible, rows)
        else:
            advance = distance_field(u, foes, visible, rows)
    var projected := u.duplicate()
    var high := -INF
    # 同分沿用 Board 固定遍历顺序，目标同分按编号。
    foes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.id < b.id)
    for p: Vector2i in stops:
        if not SpellField.valid(p, rows, field):
            continue
        var position := _formation(p, style, allies, foes, danger.get(p, 0))
        if rows[p.y][p.x] == "f" and not u.get("flying", false):
            position += 4
        var walk := position
        if advance.has(p):
            walk -= advance[p] * (7 if turn > 3 or style == "raider" else 5)
        elif not ordered and p != u.pos:
            walk -= 50
        if walk > high:
            best = {"dest": p, "victim": {}}
            high = walk
        if style == "medic" and u.team == 1:
            for ally: Dictionary in wounded:
                var amount := _heal_at(u, p, ally, rows, field)
                if amount <= 0:
                    continue
                var aid := 95.0 + position + 2 * amount + (45 if ally.hp * 2 <= ally.max_hp else 0)
                if aid > high:
                    best = {"dest": p, "victim": {}, "heal": ally, "amount": amount}
                    high = aid
        if u.kind == "staff":
            continue
        projected.pos = p
        var cells := range_cells(projected, rows)
        for foe: Dictionary in foes:
            if foe.pos not in cells:
                continue
            if u.kind == "magic" and SpellField.region(p, field) != SpellField.region(foe.pos, field):
                continue
            var pred: Dictionary = combat.preview(projected, foe, rows)
            if pred.is_empty():
                continue
            var attack := 100.0 + position + _strike_score(style, foe, pred, support.get(foe.pos, 0))
            if threats.has(foe.id):
                attack += 15
            if attack > high:
                best = {"dest": p, "victim": foe}
                high = attack
    return best
