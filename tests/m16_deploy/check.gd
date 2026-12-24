extends SceneTree

const Deploy = preload("res://deployment/panel.gd")
const Run = preload("res://campaign/run.gd")
var panel := Deploy.new()
var failures := 0
var checks := 0
var messages: Array[String] = []


func _init() -> void:
    _run.call_deferred()


func check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error(label)


func fixture(chapter: int, route := "S") -> Dictionary:
    var run := Run.new()
    run.chapter = chapter-1
    run.flags = {"route":route,"route9":"A"}
    run.seed_value = 87
    run.at_camp = true
    for id in range(1,21):
        run.company.members[id] = run.make_unit(id,Vector2i.ZERO)
    var rng := RandomNumberGenerator.new()
    rng.seed = 87
    return {"campaign":run,"army":run.company.party(),"turn":2,"rng":rng}


func key(code: Key) -> void:
    var e := InputEventKey.new()
    e.keycode = code
    e.pressed = true
    panel._input(e)


func pad(code: JoyButton) -> void:
    var e := InputEventJoypadButton.new()
    e.button_index = code
    e.pressed = true
    panel._input(e)


func shot(label: String) -> void:
    if "--shots" in OS.get_cmdline_user_args():
        await RenderingServer.frame_post_draw
        var img := root.get_texture().get_image()
        check(img.save_png("user://"+label+".png") == OK,label)


func _run() -> void:
    root.add_child(panel)
    panel.closed.connect(func(s: String) -> void: messages.append(s))
    check(not panel.visible and not panel.is_processing_input(),"初始隐藏")
    var game := fixture(2)
    var run: Run = game.campaign
    var before := run.snapshot(game.army,game.turn,game.rng.state)
    panel.open(game)
    await shot("bridge")
    key(KEY_ENTER)
    check(panel.picked == -1,"主将固定")
    key(KEY_DOWN)
    key(KEY_ENTER)
    check(panel.picked == -1,"埃里克固定")
    key(KEY_DOWN)
    key(KEY_ENTER)
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_A)
    var board := panel.layout
    check(board.order[2] == board.original[3] and board.order != board.original,"键盘手柄交换")
    check(before == run.snapshot(game.army,game.turn,game.rng.state),"预览不改写原战役")
    var mouse := InputEventMouseButton.new()
    mouse.position = panel._button_box(0).get_center()
    mouse.pressed = true
    mouse.button_index = MOUSE_BUTTON_LEFT
    panel._input(mouse)
    var touch := InputEventScreenTouch.new()
    touch.pressed = true
    touch.position = panel._button_box(2).get_center()
    panel._input(touch)
    check(board.order == board.original,"触屏重置")
    touch.position = panel._button_box(1).get_center()
    panel._input(touch)
    check(board.order[2] == board.original[3],"鼠标保存触屏读取")
    key(KEY_TAB)
    key(KEY_ENTER)
    check(not panel.visible and messages.size() == 1 and run.company.camp.has("deployment"),"确认并关闭")
    var saved := run.snapshot(game.army,game.turn,game.rng.state)
    run.apply(saved,game.rng)
    panel.open(game)
    check(panel.layout.order == board.order,"读档后恢复")
    pad(JOY_BUTTON_B)
    check(run.snapshot(game.army,game.turn,game.rng.state).company == saved.company,"取消无写入")
    var army := run.begin(2,[],game.rng)
    var fresh: Array = run.data.army
    var base := Run.Growth.carry(run.company.party(),fresh)
    Deploy.apply(run,base)
    check(base[2].pos == fresh[3].pos and base[3].pos == fresh[2].pos,"携带成长后落位")
    var reference := Run.Growth.carry(run.company.party(),fresh)
    for i in fresh.size():
        var actual: Dictionary = base[i].duplicate(true)
        actual.pos = fresh[i].pos
        check(actual == reference[i],"只改坐标")
    var plan: Dictionary = run.company.camp.deployment
    for invalid: Variant in [null,42,{},[1],board.order.duplicate(),["1",6,3,2,4,5]]:
        if invalid is Array and invalid.size() > 1 and invalid[0] is int:
            invalid[0] = invalid[1]
        plan.ids = invalid
        var copy := fresh.duplicate(true)
        Deploy.apply(run,copy)
        check(copy == fresh,"拒绝异常预设")
    plan.ids = board.order.duplicate()
    for kind: String in ["map","party","fixed","overlap","route"]:
        var copy := fresh.duplicate(true)
        var rows: Array = run.data.rows.duplicate()
        match kind:
            "map": run.data.rows[0] = rows[0].replace(".","#")
            "party": copy.remove_at(3)
            "fixed":
                plan.ids[0] = board.order[1]
                plan.ids[1] = board.order[0]
            "overlap": copy.back().pos = copy[2].pos
            "route": run.flags.route9 = "B"
        var expected := copy.duplicate(true)
        Deploy.apply(run,copy)
        check(copy == expected,"拒绝过期或非法部署 "+kind)
        run.data.rows = rows
        run.flags.route9 = "A"
        plan.ids = board.order.duplicate()
    var foes := army.filter(func(u: Dictionary) -> bool: return u.team == 1)
    check(army.size() == fresh.size() and foes == panel.enemies and panel.goal == run.data.objective \
            and board.rows == run.data.rows,"地图、目标及已知敌人装备与真实开局一致")
    run.mission = {"cleared":1}
    var side := fresh.duplicate(true)
    Deploy.apply(run,side)
    check(side == fresh,"委托不读主线站位")
    run.mission.clear()
    var other := fixture(4)
    other.campaign.flags.dead_04 = true
    other.campaign.company.camp.deployment_preset = run.company.camp.deployment_preset.duplicate()
    panel.open(other)
    check(4 not in panel.layout.order and 8 in panel.layout.locked and 9 in panel.layout.locked,"死亡禁用与剧情位")
    panel._action(1)
    check(panel.layout.order.slice(0,5) == [1,8,9,3,2],"跨图读取只重排共同人选")
    var frozen := panel.layout.order.duplicate()
    check(not panel.layout.recall([3,3,2]) and frozen == panel.layout.order,"拒绝重复预设")
    var p := panel.layout.cells[3]
    var row: String = panel.layout.rows[p.y]
    panel.layout.rows[p.y] = row.left(p.x)+"#"+row.substr(p.x+1)
    check(not panel.layout.accepts(frozen),"拒绝不可通行格")
    key(KEY_ESCAPE)
    for chapter in range(1,20):
        var fixture_game := fixture(chapter)
        panel.open(fixture_game)
        var b := panel.layout
        print(chapter," ",b.order.size()," ",b.reason," ",panel.goal.length())
        if chapter in [3,7,10,15,16]:
            panel._action(0)
            panel._action(3)
            check(b.reason != "" and fixture_game.campaign.company.camp.is_empty(),"历史与议会禁用")
        else:
            check(b.reason == "" and b.accepts(b.order),"主线有效 %d" % chapter)
        if chapter == 3:
            await shot("history")
        if chapter == 13:
            check(2 in b.locked and 18 in b.locked,"断后位固定")
        if chapter == 18:
            check(b.exchange(1,2),"跨队交换")
            panel._action(3)
            var next: Run = fixture_game.campaign
            var troops := next.begin(18,[],fixture_game.rng)
            Deploy.apply(next,troops)
            check(troops[1].pos == b.cells[2] and troops[1].tower_zone == 2 and troops[2].tower_zone == 1,"七塔分队跟随位置")
            # 再开同章检查敌方分页。
            panel.open(fixture(18))
            pad(JOY_BUTTON_DPAD_RIGHT)
            pad(JOY_BUTTON_RIGHT_SHOULDER)
            await shot("towers")
        key(KEY_ESCAPE)
    for route: String in ["A","B","C"]:
        for chapter in [17,18,19]:
            var f := fixture(chapter,route)
            panel.open(f)
            check(panel.layout.reason == "" and panel.layout.exchange(1,2),"路线 %d%s" % [chapter,route])
            panel._action(3)
            var real: Run = f.campaign
            var deployed := real.begin(chapter,[],f.rng)
            Deploy.apply(real,deployed)
            check(deployed[1].pos == panel.layout.cells[2],"战前与开局一致")
    print("M16 deploy checks=",checks," failures=",failures)
    quit(1 if failures else 0)
