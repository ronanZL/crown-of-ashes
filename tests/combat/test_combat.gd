extends SceneTree

const Trial = preload("res://core/contracts/trial.gd")
const Combat = preload("res://core/combat/combat.gd")
const FIELD = ["...", "..."]
var checks := 0
var failures := 0


func _init() -> void:
    _speed_and_terrain()
    _range_and_kinds()
    _damage_and_order()
    _axe_follow()
    _random_and_purity()
    print("combat: %d checks, %d failures" % [checks, failures])
    quit(int(failures > 0))


func _check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error(label)


func _rng() -> RandomNumberGenerator:
    var rng := RandomNumberGenerator.new()
    rng.seed = 275
    return rng


func _speed_and_terrain() -> void:
    var units := Trial.roster()
    var a: Dictionary = units[0]
    var d: Dictionary = units[3]
    a.pos = Vector2i.ZERO
    d.pos = Vector2i.RIGHT
    var p := Combat.preview(a, d, FIELD)
    _check(p.attacker == {"damage": 10, "hit": 100, "crit": 2, "count": 1,
        "follow_damage": 0, "remaining_hp": 12}, "攻速差 3 与剑面板")
    _check(p.defender.hit == 61 and p.defender.crit == 0, "反击无斧首击加成")
    _check(Combat.preview(d, a, FIELD).attacker.hit == 66, "主动近战斧命中加五")
    p = Combat.preview(a, d, [".f"])
    _check(p.attacker.damage == 9 and p.attacker.hit == 81, "树林防御与回避")
    d.wt += 1
    p = Combat.preview(a, d, [".f"])
    _check(p.attacker.count == 2 and p.attacker.follow_damage == 10, "超重后差 4，剑追击向下取整")
    _check(p.defender.remaining_hp == 0 and p.attacker.hit == 83, "负重降低回避")
    p = Combat.preview(d, a, FIELD)
    _check(p.defender.count == 2 and p.attacker.remaining_hp == 0, "防守方追击")
    d.wt = 100
    a.spd = 3
    _check(Combat.preview(a, d, FIELD).attacker.count == 1, "攻速最低为零")


func _range_and_kinds() -> void:
    var units := Trial.roster()
    var bow: Dictionary = units[5]
    var rider: Dictionary = units[2]
    var lance: Dictionary = units[4]
    bow.pos = Vector2i(6, 2)
    rider.pos = Vector2i(8, 2)
    var p := Combat.preview(bow, rider, Trial.ROWS)
    _check(p.attacker.damage == 7 and p.defender.count == 0, "隔河弓击，地面骑兵不能还手")
    _check(Combat.preview(rider, bow, Trial.ROWS).is_empty(), "枪不能隔河攻击")
    var other: Dictionary = units[7]
    other.pos = rider.pos
    other.team = 0
    var events := Combat.resolve(bow, other, Trial.ROWS, _rng())
    _check(events.size() == 2 and events[1].source == other.id, "弓可隔河反击")
    bow.pos = Vector2i.ZERO
    rider.pos = Vector2i.RIGHT
    var rng := _rng()
    var state := rng.state
    _check(Combat.preview(bow, rider, FIELD).is_empty(), "普通弓不能贴身攻击")
    _check(Combat.resolve(bow, rider, FIELD, rng).is_empty() and rng.state == state, "非法攻击不掷骰")
    _check(Combat.preview(rider, bow, FIELD).defender.count == 0, "弓无法贴身反击")
    lance.pos = Vector2i.ZERO
    _check(Combat.preview(lance, rider, FIELD).attacker.damage == 16, "枪仅翻倍武器威力")
    rider.flying = true
    _check(Combat.preview(lance, rider, FIELD).attacker.damage == 9, "枪不克飞骑")
    rider.pos = Vector2i.ONE
    p = Combat.preview(bow, rider, ["..", ".f"])
    _check(p.attacker.damage == 19 and p.attacker.hit == 73, "对角两格，飞骑无树林加成且弓威力三倍")
    rider.pos = Vector2i(2, 1)
    _check(Combat.preview(bow, rider, FIELD).is_empty(), "曼哈顿距离三格")


func _damage_and_order() -> void:
    var units := Trial.roster()
    var sword: Dictionary = units[0]
    var axe: Dictionary = units[3]
    sword.pos = Vector2i.ZERO
    axe.pos = Vector2i.RIGHT
    for u: Dictionary in [sword, axe]:
        u.hit = 150
        u.crit = 100
        u.hp = 100
    sword.spd = 9
    sword.def = 12
    axe.def = 4
    axe.crit = 150
    var events := Combat.resolve(axe, sword, FIELD, _rng())
    _check(events.size() == 3 and events[0].source == axe.id and events[1].source == sword.id
        and events[2].source == sword.id, "首击、反击、防守方追击")
    _check(events[0].crit and events[0].damage == 5, "斧保底在暴击后计算")
    _check(events[1].damage == 27 and events[2].damage == 30, "剑追击先取整后暴击")
    axe.def = 30
    _check(Combat.resolve(sword, axe, FIELD, _rng())[0].damage == 0, "普通武器允许零伤害")
    axe.def = 4
    axe.hp = 3
    var p := Combat.preview(sword, axe, FIELD)
    _check(p.attacker.remaining_hp == 100 and p.defender.remaining_hp == 0
        and p.attacker.count == 2 and p.defender.count == 1, "预测中断仍显示理论次数")
    events = Combat.resolve(sword, axe, FIELD, _rng())
    _check(events == [{"source": 1, "target": 101, "damage": 3, "hit": true, "crit": true}],
        "首击致死，仅扣剩余生命")
    axe.hp = 100
    sword.hp = 4
    events = Combat.resolve(sword, axe, FIELD, _rng())
    _check(events.size() == 2 and events[1].damage == 4, "反击致死中断追击")
    sword.hp = 0
    _check(Combat.preview(sword, axe, FIELD).is_empty(), "阵亡者不能攻击")


func _axe_follow() -> void:
    var units := Trial.roster()
    var axe: Dictionary = units[3]
    var bow: Dictionary = units[5]
    axe.pos = Vector2i.ZERO
    axe.spd = 11
    bow.pos = Vector2i.RIGHT
    bow.team = 0
    bow.hp = 50
    # 种子 275 的首击与追击 2RN 之和分别为 83、106。追击均值恰等于基础命中 53。
    axe.hit = 60
    _check(Combat.preview(axe, bow, FIELD).attacker.hit == 58, "斧面板显示首击命中")
    var events := Combat.resolve(axe, bow, FIELD, _rng())
    _check(events.size() == 2 and events[0].hit and not events[1].hit, "斧追击没有首次命中加成")


func _random_and_purity() -> void:
    var hits := 0
    for i in 100:
        for j in 100:
            hits += int(Combat._hits(i, j, 80))
    _check(hits == 9220, "面板 80 应命中 9220 对")
    var army := Trial.roster()
    var a: Dictionary = army[5]
    var d: Dictionary = army[0]
    a.pos = Vector2i(6, 3)
    d.pos = Vector2i(8, 3)
    var rows := Trial.ROWS.duplicate()
    var before := army.duplicate(true)
    var rng := _rng()
    var reference := _rng()
    var p := Combat.preview(a, d, rows)
    _check(p == Combat.preview(a, d, rows) and army == before and rows == Trial.ROWS, "反复预测无副作用")
    var events := Combat.resolve(a, d, rows, rng)
    _check(events == Combat.resolve(a, d, rows, _rng()) and army == before and rows == Trial.ROWS,
        "固定种子可复现且结算不改输入")
    a.hit = 150
    a.crit = 53
    rng = _rng()
    reference.randi_range(0, 99)
    reference.randi_range(0, 99)
    var critical := reference.randi_range(0, 99) < 50
    events = Combat.resolve(a, d, rows, rng)
    _check(events[0].crit == critical and rng.state == reference.state, "命中后独立消耗一次暴击随机数")
    a.hit = -100
    a.crit = 150
    events = Combat.resolve(a, d, rows, rng)
    reference.randi_range(0, 99)
    reference.randi_range(0, 99)
    _check(events[0] == {"source": 103, "target": 1, "damage": 0, "hit": false, "crit": false}
        and rng.state == reference.state, "未命中消耗两次随机数且跳过暴击")
