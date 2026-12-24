extends SceneTree

const AI = preload("res://ai/tactics.gd")
const Board = preload("res://battle/map/board.gd")
const Combat = preload("res://core/combat/combat.gd")
const Run = preload("res://campaign/run.gd")
const NONE := Vector2i(-1, -1)
const ROWS := [".........", ".........", ".........", ".........", "........."]
var failures := 0
var times: Array[int] = []
var samples := 0
var profiles := {}


func check(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        push_error(label)


func enemy(id: int, x: int) -> Dictionary:
    var u := Run.Roster.make(id, Vector2i(x, 2))
    u.id += 100
    u.team = 1
    return u


func plan(u: Dictionary, others: Array, turn: int = 1, goal: Vector2i = NONE, field: Dictionary = {}) -> Dictionary:
    return AI.tactical(u, [u] + others, ROWS, Board, Combat, goal, turn, field)


func roles() -> void:
    var guard := enemy(32, 2)
    guard.mov = 3
    var raider := guard.duplicate()
    raider.kind = "axe"
    var bow := enemy(5, 3)
    var rider := enemy(3, 2)
    var armor := enemy(9, 2)
    armor.mov = 3
    var medic := enemy(10, 0)
    var boss := raider.duplicate()
    boss.rank = "boss"
    var hunter := bow.duplicate()
    hunter.name = "林中猎手"
    var labels := ["守卫", "突击", "射手", "骑兵", "重甲", "治疗", "指挥", "伏击"]
    var units := [guard, raider, bow, rider, armor, medic, boss, hunter]
    for i in units.size():
        var hint := AI.intent(units[i])
        check(hint.begins_with(labels[i] + "·") and hint.length() <= 24, "职责 " + hint)
    var foe := Run.Roster.make(1, Vector2i(7, 2))
    for front: Dictionary in [guard, armor, boss]:
        check(plan(front, [bow, foe]).dest == Vector2i(4, 2), AI.intent(front))
    check(plan(raider, [bow, foe]).dest == Vector2i(5, 2), "突击压前")
    var flyer := foe.duplicate()
    flyer.id = 2
    flyer.flying = true
    flyer.pos = Vector2i(1, 2)
    foe.pos = Vector2i(5, 2)
    bow.mov = 0
    check(is_same(plan(bow, [foe, flyer]).victim, flyer), "射手克飞")
    rider.mov = 0
    foe.pos = Vector2i(3, 2)
    flyer.flying = false
    flyer.kind = "staff"
    check(is_same(plan(rider, [foe, flyer]).victim, flyer), "骑兵切治疗")
    var attacker := foe.duplicate()
    attacker.id = 2
    attacker.pos.x = 1
    bow.pos.x = 0
    guard.mov = 0
    check(is_same(plan(guard, [foe, attacker, bow]).victim, attacker), "守卫拦截威胁后排者")
    armor.pos = Vector2i(8, 2)
    armor.hp = 1
    medic.mov = 2
    check(plan(medic, [armor]).dest == Vector2i(2, 2), "治疗靠近伤员")
    guard.hp -= 1
    armor.pos = Vector2i(3, 2)
    medic.mov = 4
    check(is_same(plan(medic, [guard, armor]).get("heal"), armor), "治疗救急")
    check(not plan(medic, [guard, armor], 1, Vector2i(0, 0)).has("heal"), "剧情优先于治疗")
    var aid := plan(medic, [armor])
    medic.pos = aid.dest
    var army := [medic, armor, {"id": 999}]
    var before := army.duplicate(true)
    check(AI.apply_heal(medic, aid, army, ROWS, {"hidden_ids": [999, armor.id]}) == 0 and army == before,
        "结算前失去视野不消耗")
    check(AI.apply_heal(medic, aid, army, ROWS, {"hidden_ids": [999]}) > 0, "结算跳过隐藏单位")


func visibility_and_orders() -> void:
    var u := enemy(32, 2)
    u.ai_ambush = true
    u.mov = 5
    var foe := Run.Roster.make(1, Vector2i(7, 2))
    var hold := {"dest": u.pos, "victim": {}}
    check(plan(u, [foe], 3) == hold, "五格待伏")
    check(is_same(plan(u, [foe], 4).victim, foe), "第四回合出击")
    check(plan(u, [foe], 1, Vector2i(0, 2)).dest == Vector2i(0, 2), "剧情覆盖待伏")
    foe.pos.x = 6
    check(is_same(plan(u, [foe]).victim, foe), "四格触发")
    check(plan(u, [foe], 1, u.pos) == hold, "守点不追")
    check(plan(u, [foe], 1, foe.pos).dest == Vector2i(5, 2), "靠近被占目标")
    foe.pos.x = 3
    check(plan(u, [foe], 1, Vector2i(0, 2)).victim.is_empty(), "不可为攻击改道")
    check(is_same(plan(u, [foe], 1, u.pos).victim, foe), "守点可交战")
    var unseen := {"id": 999, "pos": Vector2i(4, 2)}
    var mask := {"visible": [u.pos, Vector2i(1, 2), Vector2i(0, 2)]}
    check(plan(u, [foe, unseen], 1, NONE, mask) == hold, "视野外不读取属性")
    check(plan(u, [{"id": 999}], 1, NONE, {"hidden_ids": [999]}) == hold, "隐藏编号不读位置")
    foe.hidden = true
    check(plan(u, [foe]) == hold and AI.intent(foe).is_empty(), "隐藏标记")
    var visible := Run.Roster.make(2, Vector2i(6, 2))
    check(plan(u, [visible, foe]) == plan(u, [visible]), "隐藏占位不参与路线和威胁")
    u.ai_ambush = false
    check(plan(u, [visible], 1, NONE, mask) == hold, "无视野不追踪")
    check(plan(u, [visible], 1, Vector2i(0, 2), mask).dest == Vector2i(0, 2), "无视野沿已知路线")


func opening(index: int, route: String) -> void:
    var run := Run.new()
    run.chapter = index
    run.flags = {"route": route, "route9": route, "rebels": [10, 19, 28]}
    var data: Dictionary
    if index >= 100:
        var lead := Run.Roster.make(1, Vector2i.ZERO)
        lead.proficiency = {"sword": 250}
        data = Run.Optional.chapter(index, [lead], run.flags, run.make_unit)
    else:
        data = run.scenario()
    check(not data.is_empty(), "载入 %d%s" % [index, route])
    if data.is_empty():
        return
    samples += 1
    var army: Array = data.army
    var before := army.duplicate(true)
    var reverse := army.duplicate()
    reverse.reverse()
    for u: Dictionary in army:
        if u.team != 1:
            continue
        var goal := NONE
        if index >= 2:
            goal = run.operations().enemy_goal(index, u, run.flags, 1)
        elif index == 1 and u.id == 101:
            goal = Run.Maps.HOME
        var field: Dictionary = run.flags.get("spell_field", {})
        var hint := AI.intent(u)
        var label := "%d%s #%d %s" % [index, route, u.id, hint]
        check(hint.contains("·") and hint.length() <= 24, label)
        profiles[hint.left(2)] = profiles.get(hint.left(2), 0) + 1
        var start := Time.get_ticks_usec()
        var d := AI.tactical(u, army, data.rows, Board, Combat, goal, 1, field)
        times.append(Time.get_ticks_usec() - start)
        check(d == AI.tactical(u, reverse, data.rows, Board, Combat, goal, 1, field), "逆序 " + label)
        check(d.dest in Board.reachable(u, army, data.rows), "落点 " + label)
        if goal == u.pos:
            check(d.dest == goal, "驻守 " + label)
        if not d.victim.is_empty():
            var projected := u.duplicate()
            projected.pos = d.dest
            check(not Combat.preview(projected, d.victim, data.rows).is_empty(), "合法预测 " + label)
        check(hint == AI.intent(u), "提示稳定 " + label)
    check(before == army, "只读 " + str(index))


func _initialize() -> void:
    roles()
    visibility_and_orders()
    for index in 20:
        opening(index, "A")
    opening(9, "B")
    for route: String in ["B", "C", "S"]:
        for index in range(17, 20):
            opening(index, route)
    for index: int in Run.Optional.Maps.ALL:
        opening(index, "A")
    times.sort()
    check(times.size() >= 371 and profiles.has("伏击"), "开局覆盖")
    if not times.is_empty():
        var mean := float(times.reduce(func(a: int, b: int) -> int: return a + b, 0)) / times.size()
        var p95 := times[ceili(times.size() * 0.95) - 1]
        print("openings=%d decisions=%d mean_us=%.1f p95_us=%d max_us=%d " % [
            samples, times.size(), mean, p95, times.back()], profiles)
        check(mean < 30000 and p95 < 30000, "开局耗时")
    if failures == 0:
        print("M16_AI_OK")
    quit(int(failures > 0))
