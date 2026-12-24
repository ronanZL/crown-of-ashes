extends SceneTree

const Run = preload("res://campaign/run.gd")
const Ledger = preload("res://camp/ledger.gd")
const Relics = preload("res://personal/relics.gd")
var failed := false


func check(ok: bool, message: String) -> void:
    if not ok:
        failed = true
        push_error(message)


func stats(u: Dictionary) -> Array:
    return [u.forge, u.mt, u.hit, u.wt, u.crit, u.durability, u.max_durability]


func _initialize() -> void:
    var run := Run.new()
    var rng := RandomNumberGenerator.new()
    rng.seed = 47
    run.seed_value = 47
    run.chapter = 9
    run.settle([run.make_unit(1, Vector2i.ZERO), run.make_unit(2, Vector2i.ONE)])
    var members := run.company.members
    var camp := run.company.camp
    var ledger := Ledger.new()
    camp.merge({"ore": 20, "gold": 6000, "rare": 2})
    ledger.start(9, members, camp, run.flags, run.make_unit)
    run.prepare_members()
    for id: int in [1, 2]:
        members[id].durability -= 4
        for rank in range(1, 3):
            check(ledger.smith(id, true), "第九章锻造 %d +%d" % [id, rank])
    run.prepare_members()
    for id: int in [1, 2]:
        check(ledger.smith(id, true), "历史章前强化 %d +3" % id)
    var expected := {1: [3, 12, 100, 3, 0, 26, 30], 2: [3, 10, 95, 4, 0, 26, 30]}
    for id: int in expected:
        check(stats(members[id]) == expected[id], "出发前强化属性 %d" % id)
    var before := members.duplicate(true)
    var history := run.begin(10, [], rng)
    check(history[0].temporary and history[0].id == 41, "历史队伍")
    run.settle(history)
    ledger.start(10, members, camp, run.flags, run.make_unit)
    run.prepare_members()
    check(members == before, "历史章回营后军团不变")
    run.prepare_members()
    check(members == before, "重复整备不叠加强化")
    var deployed := 0
    for u: Dictionary in run.begin(11, history, rng):
        if u.team == 0 and expected.has(u.id):
            check(stats(u) == expected[u.id], "当代重新部署 %d" % u.id)
            deployed += 1
    check(deployed == 2, "两人均重新出战")
    var sword: Dictionary = members[1]
    # 旧档可能只剩强化等级和耐久加成，下一次同步也要能恢复。
    sword.mt = 10
    sword.hit = 95
    sword.wt = 4
    Relics.sync(sword, 11, camp)
    check(stats(sword) == expected[1], "恢复旧档被覆盖的属性")
    sword.gear_bonus.wt = 2
    sword.wt += 2
    for repeat in 2:
        Relics.sync(sword, 13, camp)
        check(stats(sword) == [3, 14, 100, 5, 0, 26, 30], "专武升阶保留强化和护甲重量")
    ledger.start(14, members, camp, run.flags, run.make_unit)
    check(ledger.smith(1, true) and ledger.smith(1, true), "继续强化至 +5")
    for repeat in 2:
        Relics.sync(sword, 14, camp)
        check(stats(sword) == [5, 16, 105, 5, 5, 31, 35], "满级专武不重复增加耐久或暴击")
    if not failed:
        print("M15_FORGE_OK")
    quit(int(failed))
