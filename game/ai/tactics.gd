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
