extends SceneTree

const Commands = preload("res://personal/map_commands.gd")
const Battle = preload("res://personal/commands.gd")
const Roster = preload("res://progression/roster.gd")
const Gear = preload("res://camp/gear.gd")
var checks := 0
var failures := 0


class Campaign:
    var flags := {}
    var report := ""
    var chapter := 17
    var company := {"camp":{"inventory":{},"spares":[]}}
    var marks := {}
    var active := true

    func contemporary() -> bool:
        return active

    func markers() -> Dictionary:
        return marks


class Session:
    const board_script = preload("res://battle/map/board.gd")
    var campaign := Campaign.new()
    var team := 0
    var mode := "selected"
    var message := ""
    var selected: Dictionary
    var army := []
    var moved := 0
    var moves := []
    var path := []
    var rows := [".......",".......",".......",".......","......."]
    var answers := []
    var pages := []
    var saves := []
    var finished := 0
    var travels := 0
    var ranges := 0
    var on_answer: Callable

    func at(cell: Vector2i) -> Dictionary:
        for u: Dictionary in army:
            if u.hp > 0 and u.pos == cell:
                return u
        return {}

    func ask(_title: String, _hint: String, options: Array) -> String:
        mode = "choice"
        var ids := []
        for item: Dictionary in options:
            assert(item.has_all(["id","text","impact"]))
            ids.append(item.id)
        assert(ids.size() <= 8 and "return" in ids)
        pages.append(ids)
        await Engine.get_main_loop().process_frame
        mode = "busy"
        if on_answer.is_valid():
            on_answer.call()
        if answers.is_empty():
            return "return"
        var answer: String = answers.pop_front()
        if answer in ids:
            return answer
        return "return"

    func refresh() -> void:
        pass

    func update_range() -> void:
        ranges += 1

    func record_action() -> void:
        saves.append([army,campaign.flags,campaign.company.camp].duplicate(true))

    func finish_unit() -> void:
        finished += 1
        selected.acted = true
        mode = "idle"

    func update_terrain() -> void:
        rows = [".......",".......",".......",".......","......."]
        for cell: Array in campaign.flags.get("pair_forests",[]):
            rows[cell[1]][cell[0]] = "f"

    func travel(u: Dictionary, cell: Vector2i) -> void:
        travels += 1
        moved = board_script.path_to(u,cell,army,rows).size()-1
        u.pos = cell
        await Engine.get_main_loop().process_frame


func _init() -> void:
    _run.call_deferred()


func _run() -> void:
    await _routes()
    await _targets()
    await _terrain()
    await _remote()
    await _retreat()
    await _other()
    await _recheck()
    print("map_commands: %d checks, %d failures" % [checks,failures])
    quit(int(failures > 0))


func check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error(label)


func make(id: int, route: String = "") -> Session:
    var s := Session.new()
    s.selected = Roster.make(id,Vector2i(2,2))
    Gear.prepare(s.selected)
    s.selected.personal = {"awakened":true,"route":route}
    s.army = [s.selected]
    Battle.begin(s.army,"battle")
    Battle.phase(s.army,0,2)
    return s


func add(s: Session, id: int, cell: Vector2i) -> Dictionary:
    var ally := Roster.make(id,cell)
    s.army.append(ally)
    Battle.begin([ally],"battle")
    return ally


func _routes() -> void:
    for route: String in ["A","B","C"]:
        var s := make(1,route)
        var friend := add(s,3,Vector2i(5,2))
        var far := add(s,4,Vector2i(6,2))
        s.selected.hp = 1
        friend.hp = 1
        friend.battle.ailments = ["slow"]
        s.answers = ["return"]
        await Commands.choose(s)
        check(s.saves.is_empty() and s.mode == "selected" and s.selected.hp == 1,"取消军令")
        s.mode = "moved"
        s.moved = 3
        s.answers = ["use"]
        await Commands.choose(s)
        var key := "command_"+route.to_lower()
        check(Battle.read(s.selected).has(key) and Battle.read(friend).has(key) and
            not Battle.read(far).has(key),"范围 "+route)
        check(s.saves.size() == 1 and not Battle.read(s.saves[0][0][0]).has("star_used"),"快照在前")
        check(s.mode == "moved" and not s.selected.acted and s.moved == 3 and s.finished == 0,"移动后免费")
        if route == "A":
            check(friend.hp == 1+floori(friend.max_hp*0.15),"治疗")
        if route == "C":
            check(friend.battle.ailments.is_empty(),"军令净化")
            check(Commands.movement_rows(friend,["fr#"]) == [".r#"],"仅普通地形减费")
        await Commands.choose(s)
        check(s.saves.size() == 1 and s.pages.size() == 2,"禁止重复")
    var link := make(1,"S")
    for id in range(2,8):
        add(link,id,Vector2i(id-2,1))
    link.answers = ["unit_2","unit_1","return"]
    await Commands.choose(link)
    check(link.saves.is_empty() and not Battle.read(link.selected).has("links"),"取消连接")
    link.answers = ["unit_1","unit_2","unit_2","next","unit_6","unit_3","unit_4","use"]
    await Commands.choose(link)
    check(Battle.read(link.selected).get("links",[]) == [1,6,3,4],"跨页、移除与选择顺序")
    check(link.saves.size() == 1 and not Battle.read(link.army[1]).has("links"),"仅提交所选目标")
    var free := make(1,"C")
    free.rows[2] = "...f#.."
    free.selected.mov = 1
    free.answers = ["use"]
    await Commands.choose(free)
    check(Vector2i(3,2) in free.moves and free.rows[2] == "...f#..","就地刷新移动范围")


func _targets() -> void:
    var s := make(13)
    var ally := add(s,3,Vector2i(3,2))
    s.rows[2] = "..r...."
    s.selected.flying = true
    await Commands.choose(s)
    check(s.pages.is_empty() and not s.selected.acted,"同伴不能落水")
    s.rows[2] = "......."
    s.answers = ["unit_3"]
    s.on_answer = func() -> void: ally.hp = 0
    await Commands.choose(s)
    check(s.saves.is_empty() and not s.selected.acted,"确认前目标已阵亡")
    ally.hp = 1
    s.on_answer = Callable()
    s.answers = ["unit_3"]
    await Commands.choose(s)
    check(s.selected.pos == Vector2i(3,2) and ally.pos == Vector2i(2,2),"换位")
    check(s.finished == 1 and s.selected.acted and not ally.acted and s.mode == "idle","仅本人结束行动")
    s = make(18)
    ally = add(s,5,Vector2i(5,2))
    add(s,6,Vector2i(6,2))
    add(s,7,Vector2i(3,2)).rescued = true
    s.answers = ["unit_5"]
    await Commands.choose(s)
    check(s.pages[0] == ["unit_5","return"] and Battle.prevent_status(ally,true),"银铃过滤与免疫")


func _terrain() -> void:
    var s := make(19)
    s.campaign.flags.pair_forests = [[6,4]]
    s.rows = ["#######","##r####","#.....#","#######","######f"]
    s.campaign.marks[Vector2i(1,2)] = "事件"
    s.answers = ["cell_3_2"]
    await Commands.choose(s)
    check("cell_1_2" not in s.pages[0] and "cell_2_1" not in s.pages[0],"避开事件、水面和墙")
    check(s.rows[2][3] == "f" and s.campaign.flags.pair_forests == [[6,4],[3,2]],"叠加临时森林")
    check(s.saves[0][1] == {"pair_forests":[[6,4]]},"地形快照")
    for phase in [3,4,5,6,7]:
        Battle.phase(s.army,phase%2,phase)
        Commands.sync_terrain(s)
        check(s.rows[2][3] == "f" and s.campaign.flags.pair_forests.size() == 2,"持续三轮")
    Battle.phase(s.army,0,8)
    Commands.sync_terrain(s)
    check(s.rows[2][3] == "." and s.campaign.flags == {"pair_forests":[[6,4]]},"只移除临时森林")


func _remote() -> void:
    var s := make(16)
    var camp: Dictionary = s.campaign.company.camp
    camp.inventory = {"potion":2,"promotion":1,"bronze_bow":1}
    s.selected.bag = [{"supply":"kit","loan":true}]
    s.answers = ["return"]
    await Commands.choose(s)
    check(s.saves.is_empty() and not Battle.read(s.selected).has("remote"),"未存取不耗觉醒")
    check("put_0" not in s.pages[0] and "take_promotion" not in s.pages[0],"借用品与整备物品不可转移")
    s.answers = ["take_potion"]
    await Commands.choose(s)
    check(camp.inventory.potion == 1 and s.selected.bag.size() == 2 and Battle.read(s.selected).remote,"远程取药")
    check(s.saves[0][2].inventory.potion == 2 and s.saves[0][0][0].bag.size() == 1,"仓库与行囊同步回溯")
    s.answers = ["put_1"]
    await Commands.choose(s)
    check(camp.inventory.potion == 2 and s.selected.bag.size() == 1,"行动内存回")
    s.answers = ["take_bronze_bow"]
    await Commands.choose(s)
    check(camp.inventory.bronze_bow == 0 and s.selected.bag[1].kind == "bow","符合资格的武器")
    s.selected.bag[1].durability = 3
    s.answers = ["put_1"]
    await Commands.choose(s)
    check(camp.spares.size() == 1 and camp.spares[0].durability == 3,"按实例回库")
    s.answers = ["spare_0"]
    await Commands.choose(s)
    check(camp.spares.is_empty() and s.selected.bag[1].durability == 3,"保留原耐久")
    Battle.end_action(s.selected)
    await Commands.choose(s)
    check(s.saves.size() == 5 and s.pages.size() == 6,"行动结束关闭仓库")


func _retreat() -> void:
    var s := make(21)
    s.mode = "busy"
    s.moved = 5
    await Commands.after_attack(s)
    check(s.pages.is_empty(),"未攻击禁止折返")
    Battle.edit(s.selected).attacked = true
    s.rows = ["#######","#######","##...##","#######","#######"]
    var blocker := add(s,6,Vector2i(3,2))
    blocker.team = 1
    await Commands.after_attack(s)
    check(s.pages.is_empty(),"无落点不消耗次数")
    blocker.hp = 0
    s.answers = ["return"]
    await Commands.after_attack(s)
    check(s.mode == "busy" and not Battle.read(s.selected).has("star_used"),"取消折返")
    s.answers = ["cell_4_2"]
    await Commands.after_attack(s)
    check(s.selected.pos == Vector2i(4,2) and s.travels == 1 and s.moved == 5,"两格折返保留原移动")
    check(s.saves.is_empty() and s.finished == 0 and Battle.read(s.selected).post_move == 2,"沿用攻击快照")
    await Commands.after_attack(s)
    check(s.pages.size() == 2 and not s.selected.acted,"不叠再移动且由主控收尾")


func _other() -> void:
    for id in [10,20,25,26]:
        var s := make(id)
        var ally := add(s,4,Vector2i(3,2))
        ally.battle.cleansable = {"poison":1}
        if id == 25:
            ally.team = 1
        if id == 26:
            await Commands.choose(s)
            check(s.pages.is_empty(),"未耗尽能量")
            Battle.edit(s.selected).energy = 0
        s.answers = ["use"]
        await Commands.choose(s)
        check(s.saves.size() == 1 and not s.selected.acted and s.ranges == 1,"免费指令 %d" % id)
        match id:
            10: check(ally.battle.cleansable.is_empty(),"无垢净化")
            20: check(Battle.read(s.selected).stance,"赎罪守势")
            25: check(Battle.read(ally).silenced,"黑翼震慑")
            26: check(Battle.read(s.selected).dragon_form,"古龙余焰")
    var locked := make(20)
    locked.campaign.active = false
    await Commands.choose(locked)
    check(locked.pages.is_empty(),"历史战场禁用")


func _recheck() -> void:
    var s := make(16)
    var camp: Dictionary = s.campaign.company.camp
    camp.inventory = {"potion":1}
    check(Commands.entry(s).id == "personal","行囊条目")
    s.answers = ["take_potion"]
    s.on_answer = func() -> void: camp.inventory.potion = 0
    await Commands.choose(s)
    check(s.saves.is_empty() and s.selected.bag.is_empty(),"库存变化不提交")
    camp.inventory.potion = 1
    s.on_answer = Callable()
    s.answers = ["take_potion"]
    await Commands.choose(s)
    check(Commands.entry(s).reason == "","仍可进入远程仓库")
    Battle.end_action(s.selected)
    check(Commands.entry(s).reason != "","远程仓库到期")
    s = make(21)
    check(Commands.entry(s).is_empty(),"攻击后专用入口")
    s.mode = "busy"
    Battle.edit(s.selected).attacked = true
    s.selected.battle.move_limit = 0
    await Commands.after_attack(s)
    check(s.pages.is_empty(),"禁足不折返")
    s.selected.battle.move_limit = 1
    s.answers = ["cell_3_2"]
    var other := add(s,3,Vector2i(5,2))
    s.on_answer = func() -> void: other.pos = Vector2i(3,2)
    await Commands.after_attack(s)
    check(s.travels == 0 and not Battle.read(s.selected).has("star_used"),"落点被占不扣次数")
    s = make(1,"S")
    var ally := add(s,3,Vector2i(2,1))
    s.answers = ["unit_1","unit_3","use"]
    var pages := s.pages
    s.on_answer = func() -> void:
        if pages.size() == 3:
            ally.pos = Vector2i(6,2)
    await Commands.choose(s)
    check(s.saves.is_empty() and not Battle.read(s.selected).has("links"),"共鸣最终确认重验全部目标")
