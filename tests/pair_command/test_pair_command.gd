extends SceneTree

const Start = preload("res://scenes/start.tscn")
const Pair = preload("res://campaign/pair_command.gd")
const Match = preload("res://campaign/match.gd")
const Bonds = Pair.Bonds
var game: Match
var failed := 0
var checks := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool,label: String) -> void:
    checks += 1
    if not ok:
        failed += 1
        push_error(label)


func answer(id: String) -> void:
    check(game.hud.active.has("answer_"+id),"菜单缺少 "+id+" "+game.message)
    game.hud.emit_signal("action","answer_"+id)


func run() -> void:
    var scene := Start.instantiate()
    root.add_child(scene)
    game = scene.session
    game.instant = true
    game.rng.seed = 325
    var run_state := game.campaign
    # 直接装载正式关卡，绕过 begin_chapter 的自动存档。
    game.army = run_state.begin(2,[],game.rng)
    game.rows = run_state.data.rows
    game.position_board()
    var a: Dictionary = game.army[0]
    var b := run_state.make_unit(3,Vector2i(4,2))
    var c := run_state.make_unit(18,Vector2i(2,3))
    var forest := run_state.make_unit(19,Vector2i(3,3))
    game.army.append_array([b,c,forest])
    var d: Dictionary = {}
    for u: Dictionary in game.army:
        if u.team == 1:
            d = u
            break
    d.pos = Vector2i(3,2)
    d.max_hp = 150
    d.hp = 150
    a.pos = Vector2i(2,2)
    for u: Dictionary in [a,b]:
        u.min_range = 1
        u.max_range = 1
        u.hit = 200
        u.durability = 6
    Match.Arts.prepare(game.army,2)
    run_state.bind_army(game.army)
    var camp := run_state.company.camp
    game.select(a)
    Pair.choose(game)
    check("answer_1-3" not in game.hud.active and game.mode=="choice","未解锁隐藏")
    check("duo" not in game.hud.view.commands.map(func(row): return row.id),"未解锁不可发动")
    game.action("cancel")
    check(game.mode == "selected","恢复选中")
    for ally: Dictionary in [b,c,forest]:
        for i in 11:
            Bonds.award(camp,1,ally.id,"story",str(i),20)
        for i in range(Bonds.info(camp,1,ally.id).level,3):
            Bonds.choose(camp,1,ally.id,"read")
    Bonds.bind(camp,game.army)
    b.pos = Vector2i(2,1)
    Pair.choose(game)
    check("answer_1-3" not in game.hud.active,"联击目标需双方可达")
    game.action("cancel")
    check(Match.ContextOrders.unavailable(game).any(func(row): return row.id=="1-3" and row.reason.contains("伙伴武器射程")),"详情保留无效原因")
    b.pos = Vector2i(4,2)
    game.mode = "moved"
    game.origin = Vector2i(1,2)
    game.moved = 1
    var before := game.army.duplicate(true)
    var state := game.rng.state
    var relationships: Dictionary = camp.relationships.duplicate(true)
    Pair.choose(game)
    answer("1-3")
    answer(str(d.id))
    answer("next")
    check(game.message.contains(b.name),"伙伴联击预测")
    for i in 3:
        game.action("cancel")
    check(game.mode == "moved" and game.army == before and game.rng.state == state,"预览取消无副作用")
    check(camp.relationships == relationships and not run_state.book.can_undo(),"取消不记账")
    game.instant = false
    Pair.choose(game)
    answer("1-3")
    answer(str(d.id))
    answer("confirm")
    check(game.duel.visible and game.duel.records[1].get("assist",false),"联击演出")
    await process_frame
    game.duel.skip()
    var rewarded := false
    for frame in 180:
        await process_frame
        if game.celebration.visible:
            rewarded = true
            game.celebration.skip()
        if game.mode=="idle":
            break
    check(rewarded and game.campaign.celebrations.is_empty(),"双人战技成长演出完成")
    check(game.mode == "idle" and a.acted and b.battle.assisted and not b.acted,"行动结束")
    check(d.hp < 150 and a.durability == 4 and b.durability == 4,"真实伤害与一次收费")
    check(a.battle.has("duo_bonus") and a.battle.duos == ["1-3"],"战后效果")
    game.action("undo")
    check(game.rng.state == state and game.army[0].pos == Vector2i(1,2) and
        not game.army[0].acted and game.army[0].durability == 6,"战技回溯")
    game.instant = true
    a = game.army[0]
    a.pos = Vector2i(2,2)
    a.battle.ailments = ["slow"]
    game.select(a)
    Pair.choose(game)
    answer("1-18")
    answer("confirm")
    check(game.mode == "idle" and not a.battle.has("ailments") and
        a.battle.get("duo_bonus",{}).get("res",0) == 6,"范围净化与增益")
    game.action("undo")
    game.select(game.army[0])
    Pair.choose(game)
    answer("1-19")
    answer(str(d.id))
    answer("confirm")
    check(run_state.flags.get("pair_forests",[]) == [[3,2]],"记录森林")
    game.action("undo")
    check(not run_state.flags.has("pair_forests"),"回溯森林")
    splash_test()
    print("pair_command: %d checks, %d failures" % [checks,failed])
    quit(int(failed > 0))


func splash_test() -> void:
    var caster := game.campaign.make_unit(7,Vector2i(3,5))
    var ally := game.campaign.make_unit(8,Vector2i(4,5))
    game.army.append_array([caster,ally])
    Match.Arts.prepare(game.army,2)
    game.campaign.bind_army(game.army)
    var camp := game.campaign.company.camp
    for i in 11:
        Bonds.award(camp,7,8,"story",str(i),20)
    for i in range(Bonds.info(camp,7,8).level,3):
        Bonds.choose(camp,7,8,"read")
    Bonds.bind(camp,game.army)
    var enemies := []
    for u: Dictionary in game.army:
        if u.team == 1:
            enemies.append(u)
    enemies[0].pos = Vector2i(5,5)
    enemies[1].pos = Vector2i(5,6)
    var hp: int = enemies[1].hp
    caster.hit = 200
    caster.mag = 50
    caster.max_range = 2
    caster.battle.spell_uses = 5
    game.select(caster)
    Pair.choose(game)
    answer("7-8")
    answer(str(enemies[0].id))
    answer("next")
    check(game.message.contains("溅射"),"溅射预测")
    answer("confirm")
    check(game.mode == "idle" and enemies[1].hp < hp,"溅射真实伤害")
    check(caster.battle.spell_uses == 3,"溅射不重复收费")
