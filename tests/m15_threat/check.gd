extends SceneTree

const Threat = preload("res://intel/threat.gd")
const Board = preload("res://battle/map/board.gd")
const Combat = preload("res://core/combat/combat.gd")
const Trial = preload("res://core/contracts/trial.gd")
const Tactics = preload("res://ai/tactics.gd")

var tracker := Threat.new()
var failures := 0


func _initialize() -> void:
    seed(15156)
    var expected := randi()
    seed(15156)
    _overlay()
    _movement()
    _magic()
    _compare()
    _benchmark()
    _check(randi() == expected, "推测不消耗全局随机数")
    if failures == 0:
        print("M15_THREAT_OK")
    quit(int(failures > 0))


func _check(condition: bool, message: String) -> void:
    if not condition:
        failures += 1
        push_error(message)


func _overlay() -> void:
    var roster := Trial.roster()
    var hero: Dictionary = roster[0]
    var axe: Dictionary = roster[3]
    var archer: Dictionary = roster[5]
    hero.pos = Vector2i.ZERO
    axe.pos = Vector2i(2, 0)
    axe.mov = 2
    axe.acted = true
    archer.pos = Vector2i(5, 0)
    archer.mov = 0
    var army := [hero, axe, archer]
    var before := army.duplicate(true)
    var rows := ["...f..", "......"]
    tracker.rebuild(army, rows, Board, Combat)
    var p := Vector2i(3, 0)
    var single := tracker.overlay([axe.id, axe.id, -1], false)
    _check(single.heat[p] == 1 and single.moves == Board.reachable(axe, army, rows), "单人去重及移动")
    var both := tracker.overlay([axe.id], true)
    _check(both.moves == single.moves and both.heat[p] == 2, "全敌与锁定叠加")
    both.heat.clear()
    _check(tracker.overlay([], true).heat[p] == 2, "返回热图独立")
    _check(tracker.overlay([], false).heat.is_empty() and tracker.overlay([], true).moves.is_empty(), "锁定清空")
    var result := tracker.risk(hero, p)
    _check(result.count == 2 and result.damage == 13 and not result.lethal, "林地普攻合计 %s" % result)
    result.damage = 0
    _check(tracker.risk(hero, p).damage == 13, "缓存不外泄")
    _check(army == before, "不可改动战局")
    hero.hp = 13
    _check(tracker.risk(hero, p).lethal and "推测" in result.text, "阵亡阈值与提示")
    archer.hp = 0
    axe.battle = {"move_limit":0}
    tracker.rebuild(army, rows, Board, Combat)
    _check(tracker.overlay([axe.id, archer.id], true).moves == [axe.pos], "死亡和移动限制")
    axe.disabled = true
    tracker.rebuild(army, rows, Board, Combat)
    _check(tracker.overlay([axe.id], true).heat.is_empty() and tracker.risk(hero, p).count == 0, "重建清空")


func _movement() -> void:
    var roster := Trial.roster()
    var hero: Dictionary = roster[0]
    var foe: Dictionary = roster[6]
    hero.pos = Vector2i(1, 0)
    foe.pos = Vector2i.ZERO
    foe.mov = 2
    foe.spd = 20
    var p := Vector2i(3, 0)
    tracker.rebuild([hero, foe], ["...."], Board, Combat)
    _check(p not in tracker.overlay([], true).heat, "现有占位阻挡")
    var result := tracker.risk(hero, p)
    _check(result.count == 1 and result.damage == 17, "让位后可追击 %s" % result)
    foe.kind = "bow"
    foe.min_range = 2
    foe.max_range = 2
    foe.mov = 3
    hero.pos = p
    tracker.rebuild([hero, foe], ["...."], Board, Combat)
    _check(tracker.risk(hero, Vector2i(1, 0)).count == 0, "弓手不能穿过新落点再回射")
    foe.durability = 0
    tracker.rebuild([hero, foe], ["...."], Board, Combat)
    _check(tracker.risk(hero, p).count == 1, "零耐久仍可普攻")


func _magic() -> void:
    var roster := Trial.roster()
    var mage: Dictionary = roster[5]
    var hero: Dictionary = roster[0]
    mage.pos = Vector2i.ZERO
    mage.mov = 0
    mage.kind = "magic"
    mage.mag = 10
    mage.res = 1
    var p := Vector2i(2, 0)
    hero.pos = p
    hero.res = 7
    var army := [hero, mage]
    var rows := [".#."]
    tracker.rebuild(army, rows, Board, Combat)
    _check(tracker.risk(hero, p).count == 0, "墙阻断魔法")
    var field := {"tiles":{Vector2i(1, 0):{"from":"#", "to":"."}}}
    var before := field.duplicate(true)
    tracker.rebuild(army, rows, Board, Combat, field)
    _check(tracker.risk(hero, p).damage == 9 and field == before and rows == [".#."], "动态地形和魔防")
    hero.battle = {"ward":2}
    _check(tracker.risk(hero, p).damage == 7, "结界双防")
    hero.battle.immune = true
    _check(tracker.risk(hero, p).damage == 0, "免伤")
    mage.battle = {"spell_uses":0}
    tracker.rebuild(army, rows, Board, Combat, field)
    _check(tracker.overlay([], true).heat.is_empty(), "法术用尽")
    mage.battle.clear()
    field.blocked = [p]
    tracker.rebuild(army, rows, Board, Combat, field)
    _check(p not in tracker.overlay([], true).heat, "不可选格")
    field.erase("blocked")
    field.zones = {p:1}
    tracker.rebuild(army, rows, Board, Combat, field)
    _check(p not in tracker.overlay([], true).heat, "跨战区法术")
    mage.kind = "bow"
    tracker.rebuild(army, rows, Board, Combat, field)
    _check(tracker.risk(hero, p).count == 0, "跨战区物理攻击")
    tracker.rebuild(army, rows, Board, Combat)
    _check(tracker.risk(hero, p).count == 1, "弓可越墙")


func _compare() -> void:
    var army := Trial.roster()
    tracker.rebuild(army, Trial.ROWS, Board, Combat)
    for hero: Dictionary in army:
        if hero.team != 0:
            continue
        var start: Vector2i = hero.pos
        for cell: Vector2i in Board.reachable(hero, army, Trial.ROWS):
            hero.pos = cell
            var count := 0
            var damage := 0
            for enemy: Dictionary in army:
                if enemy.team != 1:
                    continue
                var actor := enemy.duplicate()
                for stop: Vector2i in Board.reachable(enemy, army, Trial.ROWS):
                    actor.pos = stop
                    if cell in Tactics.range_cells(actor, Trial.ROWS):
                        var side: Dictionary = Combat.preview(actor, hero, Trial.ROWS).attacker
                        damage += side.damage + side.follow_damage
                        count += 1
                        break
            hero.pos = start
            var result := tracker.risk(hero, cell)
            _check(result.count == count and result.damage == damage, "逐格重算 %s" % cell)


func _benchmark() -> void:
    var rows := []
    for y: int in 30:
        rows.append(".".repeat(36))
    var army := []
    var roster := Trial.roster()
    for i: int in 75:
        var u: Dictionary = roster[0 if i < 20 else 3 + i % 4].duplicate()
        u.id = i + 1
        u.pos = Vector2i(i * 137 % 36, (i * 137 % 1080) / 36)
        army.append(u)
    var then := Time.get_ticks_usec()
    tracker.rebuild(army, rows, Board, Combat)
    var build := Time.get_ticks_usec() - then
    then = Time.get_ticks_usec()
    var total := 0
    var worst := 0
    for y: int in 30:
        for x: int in 36:
            var begin := Time.get_ticks_usec()
            total += tracker.risk(army[0], Vector2i(x, y)).count
            worst = maxi(worst, Time.get_ticks_usec() - begin)
    var average := (Time.get_ticks_usec() - then) / 1080.0
    then = Time.get_ticks_usec()
    var repeated := 0
    for y: int in 30:
        for x: int in 36:
            repeated += tracker.risk(army[0], Vector2i(x, y)).count
    var cached := (Time.get_ticks_usec() - then) / 1080.0
    print("36x30 20v55 rebuild_us=%d hover_avg_us=%.1f max_us=%d cached_us=%.1f" % [build, average, worst, cached])
    _check(repeated == total, "缓存一致")
    _check(total > 0 and average < 1000, "悬停预算")
