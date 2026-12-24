extends "frontier.gd"

const Gear = Match.Run.Gear


func run() -> void:
    boot()
    await process_frame
    game.begin_chapter(0)
    game.begin_chapter(1)
    game.begin_chapter(5)
    button("skip_lines")
    var prince: Dictionary = game.army[0]
    var cleric: Dictionary = game.army[1]
    prince.pos = Vector2i(9,7)
    cleric.pos = Vector2i(8,7)
    prince.hp -= 12
    prince.bag = [{"supply":"key"},{"supply":"potion"},Gear.build("bronze_sword",Gear.Catalog.items().bronze_sword)]
    game.refresh()
    var start := game.snapshot()
    tap(prince.pos)
    button("bag")
    await capture("pack")
    pad(JOY_BUTTON_B)
    check(game.mode=="selected" and game.snapshot()==start,"bag cancel")
    button("weapons")
    button("answer_w2")
    check(not prince.acted and prince.item_key=="bronze_sword","switch weapon")
    pad(JOY_BUTTON_B)
    button("undo")
    check(game.snapshot()==start,"restore equipment")
    tap(Vector2i(9,7))
    button("bag")
    button("answer_bag1")
    check(game.army[0].hp==start.army[0].hp+10 and game.army[0].acted,"potion")
    button("undo")
    tap(Vector2i(8,7))
    button("heal")
    button("answer_heal1")
    check(game.army[0].hp>start.army[0].hp and game.army[1].staff.durability==24,"staff")
    button("undo")
    check(game.snapshot()==start,"staff rollback")
    tap(Vector2i(9,7))
    button("bag")
    button("answer_bag0")
    check(game.rows[7][10]=="=" and game.army[0].bag.size()==2,"unlock")
    await capture("unlocked")
    button("undo")
    check(game.snapshot()==start and game.rows[7][10]=="#","restore key and door")
    if failed:
        finish_suite("SUPPLIES_OK")
        return
    for route: String in ["A","B"]:
        boot()
        await process_frame
        game.begin_chapter(0)
        game.campaign.flags.route9 = route
        game.begin_chapter(9)
        button("skip_lines")
        var c := game.campaign.company.camp
        c.gold = 1000
        game.campaign.flags.march_reward = {"ore":5,"heavy_weapon":"钢斧"} if route == "A" else {"gold":800,"magic_material":4}
        game.campaign.settle(game.army)
        game.enter_camp()
        var after := c.duplicate(true)
        game.enter_camp()
        check(c==after,"no repeated reward")
        check((route == "A" and c.ore==8 and c.inventory.steel_axe==1) or (route=="B" and c.gold==3600 and c.magic_material==4),"route reward")
    finish_suite("SUPPLIES_OK")
