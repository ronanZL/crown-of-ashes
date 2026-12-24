extends SceneTree

const Run = preload("res://campaign/run.gd")
const Frontier = preload("res://core/contracts/frontier.gd")
const Board = preload("res://battle/map/board.gd")
var errors := 0


func check(condition: bool, description: String) -> void:
    if not condition:
        push_error(description)
        errors += 1


func _initialize() -> void:
    var run := Run.new()
    var rng := RandomNumberGenerator.new()
    var army := run.begin(0,[],rng)
    army[0].xp = 33
    var next := run.begin(1,army,rng)
    check(next[0].xp == 33, "王子经验继承")
    next[0].xp = 49
    run.company.commit_party(1,next)
    var historical := next.duplicate(true)
    historical[0].xp = 99
    historical[0].name = "历史角色"
    for index: int in Frontier.SPECIAL:
        run.company.commit_party(index,historical)
    var normal := run.company.party()
    check(normal.size() == 3 and normal[0].xp == 49 and normal[0].name == "艾德里安","特殊视角不得覆盖常规队伍")
    run.company.camp.order = [2,99,2,3]
    var ordered := run.company.party()
    check(ordered.size() == 3 and ordered[0].id == 2 and ordered[1].id == 3 and ordered[2].id == 1,"编队顺序过滤重复和缺席")
    run.company.camp = {"ap":2, "stock":[{"qty":4}]}
    run.company.choices = {"route":"9B"}
    run.flags.event = {"taken":[7]}
    var state := run.snapshot(next,2,rng.state)
    run.company.camp.stock[0].qty = 0
    run.flags.event.taken.clear()
    run.company.reset()
    run.apply(state,rng)
    check(run.company.party() == normal and run.company.camp.stock[0].qty == 4 and run.company.choices.route == "9B", "整备快照")
    check(run.flags.event.taken == [7],"剧情快照")
    state.erase("company")
    run.apply(state,rng)
    check(run.company.members.is_empty(),"旧档使用空预备队")
    var landmarks := [[Frontier.HAVEN,Frontier.CROSSING,Frontier.REFUGEES,Frontier.ASH],
        [Frontier.CART,Frontier.DEPOT],[Frontier.CITADEL,Vector2i(4,0),Vector2i(11,0),Vector2i(16,0)]]
    for index in range(2,5):
        var rows := Frontier.rows(index)
        check(rows.size() == 15 and rows.all(func(row: String) -> bool: return row.length() == 20),"战场尺寸")
        var unit: Dictionary = normal[0].duplicate()
        unit.pos = landmarks[index-2][0]
        unit.mov = 400
        var stops := Board.reachable(unit,[unit],rows)
        for cell: Vector2i in landmarks[index-2]:
            check(cell in stops,"关键地标不可到达 " + str(cell))
    if not errors:
        print("COMPANY_OK")
    quit(int(errors > 0))
