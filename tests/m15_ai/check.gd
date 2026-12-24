extends SceneTree

const AI = preload("res://ai/tactics.gd")
const Board = preload("res://battle/map/board.gd")
const Combat = preload("res://core/combat/combat.gd")
const Run = preload("res://campaign/run.gd")
const NONE := Vector2i(-1, -1)
const PLAIN := [".........", ".........", ".........", ".........", "........."]
var failures := 0
var decisions := 0
var elapsed := 0
var changes := 0


func check(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        push_error(label)


func enemy(id: int, x: int, y: int) -> Dictionary:
    var u := Run.Roster.make(id, Vector2i(x, y))
    u.team = 1
    u.id += 100
    return u


func plan(u: Dictionary, others: Array, rows: Array = PLAIN, goal: Vector2i = NONE) -> Dictionary:
    return AI.tactical(u, [u] + others, rows, Board, Combat, goal, 1)


func positions() -> void:
    var foe := Run.Roster.make(1, Vector2i(7, 2))
    var bow := enemy(5, 3, 2)
    var guard := enemy(9, 2, 2)
    guard.mov = 3
    var bandit := guard.duplicate()
    bandit.role = "斧兵"
    bandit.kind = "axe"
    bandit.name = "山贼前锋"
    check(plan(guard, [bow, foe]).dest == Vector2i(4, 2), "重甲挡在射手前")
    check(plan(bandit, [bow, foe]).dest == Vector2i(5, 2), "山贼抢攻")
    var leader := bandit.duplicate()
    leader.rank = "boss"
    leader.mov = 3
    check(plan(leader, [bow, foe]).dest == Vector2i(4, 2), "将领留阵")
    check(plan(leader, [bow, foe], PLAIN, Vector2i(0, 2)).dest == Vector2i(0, 2), "目标优先")
    check(plan(leader, [bow, foe], PLAIN, leader.pos).dest == leader.pos, "原地守点")
    var mage := enemy(7, 5, 2)
    check(AI.SpellField.distance(plan(mage, [foe]).dest, foe.pos) == 2, "法师避近战反击")
    mage.mov = 0
    check(plan(mage, [foe], [".........",".........","......#.."]).victim.is_empty(), "魔法视线")
    var forest := PLAIN.duplicate()
    forest[1] = "......f.."
    check(plan(bow, [foe], forest).dest == Vector2i(6, 1), "弓兵林地射击")
    guard.battle = {"move_limit": 0}
    check(plan(guard, [foe]).dest == guard.pos, "移动限制")
    foe.hp = 0
    check(plan(guard, [foe]).victim.is_empty(), "排除阵亡")


func priority() -> void:
    var sword := enemy(32, 4, 2)
    sword.mov = 0
    var left := Run.Roster.make(1, Vector2i(3, 2))
    left.hp = 80
    left.max_hp = 80
    var right := left.duplicate()
    right.id = 2
    right.pos = Vector2i(5, 2)
    right.kind = "bow"
    right.min_range = 2
    right.max_range = 2
    left.str = 0
    left.mt = 0
    var rider := sword.duplicate()
    rider.mounted = true
    check(is_same(plan(rider, [left, right]).victim, right), "骑兵切弓手")
    check(is_same(plan(sword, [right, left]).victim, left), "剑士同分顺序")
    var helper := enemy(5, 7, 2)
    check(is_same(plan(sword, [left, right, helper]).victim, right), "协同集火")
    left.hp = 1
    check(is_same(plan(sword, [left, right, helper]).victim, left), "优先击倒")
    left.hp = 80
    left.spd = 0
    check(is_same(plan(sword, [left, right]).victim, left), "剑士追击")
    var hidden := {"visible": [sword.pos, right.pos]}
    check(is_same(AI.tactical(sword, [left, right, sword], PLAIN, Board, Combat, NONE, 1, hidden).victim, right), "视野")


func healing() -> void:
    for id: int in Run.Roster.STAFF_USERS:
        var u := enemy(id, 0, 2)
        var ally := enemy(9, 3, 2)
        ally.hp = 2
        var army := [u, ally]
        var before := army.duplicate(true)
        var d := plan(u, [ally])
        check(army == before and is_same(d.get("heal"), ally) and d.victim.is_empty(), "治疗引用 %d" % id)
        if not d.has("heal"):
            continue
        check(d.amount == mini(ally.max_hp - 2, 8 + u.mag), "治疗量")
        check(AI.apply_heal(u, d, army, PLAIN) == 0, "改道不治疗")
        u.pos = d.dest
        ally.battle = {"heal_block": true}
        check(not plan(u, [ally]).has("heal") and AI.apply_heal(u, d, army, PLAIN) == 0, "禁疗")
        ally.battle.clear()
        u.battle = {"silenced": true}
        check(not plan(u, [ally]).has("heal"), "沉默")
        u.battle.clear()
        check(AI.apply_heal(u, d, army, PLAIN, {"zones": {ally.pos: 1}}) == 0, "分区")
        check(AI.apply_heal(u, d, army, PLAIN) == d.amount and ally.hp == 2 + d.amount, "执行治疗")
        check(AI.apply_heal(u, d, army, PLAIN) == 0 and u.staff.durability == 24, "仅扣一次")
        u.acted = false
        u.staff.durability = 0
        ally.hp = 1
        check(not plan(u, [ally]).has("heal"), "杖耗尽")


func former_ally_heal() -> void:
    var run := Run.new()
    run.chapter = 18
    run.flags = {"route": "B", "rebels": [10]}
    var data := run.scenario()
    var medic: Dictionary = {}
    var guard: Dictionary = {}
    for u: Dictionary in data.army:
        if u.get("former_ally", false):
            medic = u
        elif u.team == 1 and u.mov > 0:
            guard = u
    check(not medic.is_empty() and not guard.is_empty(), "18B 驻守者与守军")
    if medic.is_empty() or guard.is_empty():
        return
    for direction: Vector2i in AI.DIRS:
        var p: Vector2i = medic.pos + direction
        if AI.SpellField.at(p, data.army).is_empty() and AI.Movement.cost(guard, data.rows[p.y][p.x]) > 0:
            guard.pos = p
            break
    guard.hp = 1
    var d := AI.tactical(medic, data.army, data.rows, Board, Combat, medic.pos, 1)
    check(d.dest == medic.pos and is_same(d.get("heal"), guard), "18B 原地治疗")
    check(AI.apply_heal(medic, d, data.army, data.rows) > 0, "18B 治疗执行")


func scenario(index: int, route: String) -> void:
    var run := Run.new()
    run.chapter = index
    run.flags = {"route": route, "route9": "B" if route == "B" else "A", "rebels": [10, 19, 28]}
    var data: Dictionary
    if index >= 100:
        var lead := Run.Roster.make(1, Vector2i.ZERO)
        lead.proficiency = {"sword": 250}
        data = Run.Optional.chapter(index, [lead], run.flags, run.make_unit)
    else:
        data = run.scenario()
    check(not data.is_empty(), "关卡载入 %d" % index)
    if data.is_empty():
        return
    var army: Array = data.army
    var rows: Array = data.rows
    if index == 18 and route == "B":
        var count := 0
        for former: Dictionary in army:
            if former.get("former_ally", false):
                count += 1
                check(AI._staff_ready(former) and former.mov == 0, "旧友带杖驻守")
        check(count == 3, "旧友人数")
    var before := army.duplicate(true)
    for u: Dictionary in army:
        if u.team != 1:
            continue
        var goal: Vector2i = run.operations().enemy_goal(index, u, run.flags, 1) if index >= 2 else NONE
        var start := Time.get_ticks_usec()
        var d := AI.tactical(u, army, rows, Board, Combat, goal, 1)
        elapsed += Time.get_ticks_usec() - start
        decisions += 1
        var label := "%d%s #%d" % [index, route, u.id]
        check(d == AI.tactical(u, army, rows, Board, Combat, goal, 1), "确定性 " + label)
        check(d.dest in Board.reachable(u, army, rows), "落点 " + label)
        if not d.victim.is_empty():
            var projected := u.duplicate()
            projected.pos = d.dest
            check(d.victim.pos in AI.range_cells(projected, rows) and not Combat.preview(projected, d.victim, rows).is_empty(), "射程 " + label)
        if d != AI.choose(u, army, rows, Board, Combat):
            changes += 1
    check(before == army, "不修改战场 " + str(index))


func skirmish(index: int, tactical: bool, seed_value: int) -> Array:
    var data := Run.Chapters.chapter(index)
    var army: Array = data.army
    var by_id := {}
    for u: Dictionary in army:
        by_id[u.id] = u
    var trace := []
    var hits := 0
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value
    for turn in range(1, 7):
        for u: Dictionary in army:
            u.acted = false
        for u: Dictionary in army:
            if u.hp <= 0:
                continue
            var decision: Dictionary
            if tactical and u.team == 1:
                decision = AI.tactical(u, army, data.rows, Board, Combat, NONE, turn)
            else:
                decision = AI.choose(u, army, data.rows, Board, Combat)
            check(decision.dest in Board.reachable(u, army, data.rows), "连续行动落点")
            u.pos = decision.dest
            trace.append([turn, u.id, u.pos, decision.victim.get("id", 0)])
            if not decision.victim.is_empty():
                var steps := Combat.resolve(u, decision.victim, data.rows, rng)
                check(not steps.is_empty(), "交战可执行")
                for step: Dictionary in steps:
                    by_id[step.target].hp -= step.damage
                    hits += int(step.damage > 0)
                    trace.append(step)
            u.acted = true
    check(hits > 0, "必须发生交战")
    return trace


func _initialize() -> void:
    positions()
    priority()
    healing()
    former_ally_heal()
    for index in 20:
        scenario(index, "A")
    scenario(9, "B")
    for route: String in ["B", "C", "S"]:
        for index in range(17, 20):
            scenario(index, route)
    for index: int in Run.Optional.Maps.ALL:
        scenario(index, "A")
    var diverged := 0
    for index in [0, 1]:
        for seed_value: int in [2819, 325, 1024]:
            var trace := skirmish(index, true, seed_value)
            check(trace == skirmish(index, true, seed_value), "六回合复现")
            diverged += int(trace != skirmish(index, false, seed_value))
    print("six_turn_differences=%d/6" % diverged)
    check(diverged > 0, "实战差异")
    print("decisions=%d changed=%d mean_us=%.1f" % [decisions, changes, elapsed / float(maxi(decisions, 1))])
    check(decisions > 180 and changes > 10 and elapsed < decisions * 30000, "关卡覆盖与平均耗时")
    if failures == 0:
        print("M15_AI_OK")
    quit(int(failures > 0))
