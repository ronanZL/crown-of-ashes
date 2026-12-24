extends "../integration/campaign.gd"

const Context = preload("res://campaign/context_orders.gd")
const Bonds = preload("res://skills/bonds.gd")


func ids() -> Array:
    var result := []
    for item: Dictionary in Context.entries(game):
        check(item.size()==2 and item.id is String and item.text is String and item.text!="","菜单契约")
        check(item.id not in result,"重复项 "+item.id)
        result.append(item.id)
    return result


func scenario(index: int) -> void:
    boot()
    game.rng.seed = 325
    game.army = game.campaign.begin(index,[],game.rng)
    game.rows = game.campaign.data.rows
    game.position_board()
    game.select(game.army[0])


func enemy() -> Dictionary:
    for u: Dictionary in game.army:
        if u.team == 1:
            return u
    return {}


func snapshot_state() -> Array:
    return [game.army,game.campaign.company.camp,game.campaign.flags,game.mode,game.rng.state,
        game.art_id,game.pending_weapon,game.moved,game.attacks,game.moves,game.message].duplicate(true)


func sample() -> void:
    if DisplayServer.get_name()=="headless":
        return
    var options := Context.entries(game)
    for item: Dictionary in options:
        item.impact = ""
    game.ask("战场行动",game.selected.name,options)
    await process_frame
    await process_frame
    await RenderingServer.frame_post_draw
    var path := folder.path_join("context.png")
    check(root.get_texture().get_image().save_png(path)==OK,"截图")
    print(path)
    game.action("answer_wait")
    game.mode = "selected"


# 用 Match 正式预测作独立参照，覆盖全部初始职业、近战盲区和战技增程。
func compare_predictions() -> void:
    scenario(2)
    var d := enemy()
    var comparisons := 0
    for id in range(1,35):
        var actor := game.campaign.make_unit(id,Vector2i(2,2))
        game.army = [actor,d]
        game.campaign.prepare_arts(game.army)
        game.selected = actor
        actor.bag = []
        if id == 5:
            actor.arts.equipped = ["snipe"]
        for distance in [1,2,3]:
            d.pos = actor.pos+Vector2i(distance,0)
            game.art_id = ""
            var actions := ids()
            var expected := not game.predict(d,-1).is_empty()
            check(("strike" in actions)==expected,actor.name+" 普攻 "+str(distance))
            comparisons += 1
            var legal := Context.available_arts(game)
            check(("art" in actions)==not legal.is_empty(),"战技入口")
            for art: Dictionary in Match.Run.Magic.art_actions(actor):
                game.art_id = art.id
                expected = not game.predict(d,-1).is_empty()
                check((art in legal)==expected,actor.name+" "+art.name+str(distance))
                comparisons += 1
            if id == 5 and distance == 3:
                check("art" in actions and "strike" not in actions,"狙击增程")
    print("Match predictions ",comparisons)


func run() -> void:
    scenario(0)
    var a: Dictionary = game.selected
    var d := enemy()
    game.army = [a,d]
    a.pos = Maps.CIVILIAN
    d.pos = a.pos+Vector2i(2,0)
    a.min_range = 1
    a.max_range = 1
    var w: Dictionary = a.bag[0]
    w.min_range = 2
    w.max_range = 2
    check(ids()==["strike","weapons","inspect","wait"],"可切换武器 "+str(ids()))
    check(Context.entries(game).back().text=="救援平民","平民")
    game.campaign.flags.civilian_saved = true
    check(Context.entries(game).back().text=="待机","地标完成")
    a.pos = Maps.EXIT
    check(Context.entries(game).back().text=="撤离","撤离")
    a.pos = Maps.CIVILIAN
    w.bound = 99
    check(ids()==["inspect","wait"],"绑定不可切换")
    a.hp -= 1
    check("bag" in ids() and Context.items(game)[0].id=="bag1","物品下标")
    a.staff = {"kind":"staff","durability":1}
    a.mag = 4
    var ally := a.duplicate(true)
    ally.id = 18
    ally.pos = a.pos+Vector2i.DOWN
    game.army.append(ally)
    game.mode = "moved"
    check("heal" in ids() and is_same(Context.heals(game)[0].target,ally),"治疗引用")
    var heal := Context.heals(game)
    check(not Match.Kit.apply(a,heal[0],game.campaign.flags).is_empty() and ally.hp==ally.max_hp,"治疗执行")
    ally.hp -= 1
    check("heal" not in ids(),"杖损坏")
    game.mode = "preview"
    check(ids().is_empty() and Context.items(game).is_empty(),"预测阶段")
    scenario(1)
    game.selected.pos = Maps.FORGE
    check(Context.entries(game).back().text=="访问铁匠铺","邀请")
    game.campaign.flags.bruno_recruited = true
    check(Context.entries(game).back().text=="待机","已邀请")
    scenario(2)
    a = game.selected
    d = enemy()
    a.pos = Vector2i(2,2)
    d.pos = Vector2i(3,2)
    var b := game.campaign.make_unit(3,Vector2i(4,2))
    game.army = [a,b,d]
    game.campaign.prepare_arts(game.army)
    game.campaign.bind_army(game.army)
    for actor: Dictionary in [a,b]:
        actor.min_range = 1
        actor.max_range = 1
        actor.durability = 6
    a.arts.equipped = ["aim"]
    a.bag = [{"supply":"potion"}]
    a.hp -= 1
    check("art" in ids() and Context.available_arts(game)[0].id=="aim","已装备战技")
    a.durability = 0
    check("art" not in ids() and "strike" in ids() and not Context.unavailable(game).is_empty(),"耐久不足")
    a.durability = 6
    game.campaign.flags.spell_field = {"blocked":[d.pos]}
    check("strike" not in ids() and "art" not in ids(),"战区禁止攻击")
    game.campaign.flags.spell_field = {"zones":{d.pos:1}}
    check("strike" not in ids() and "art" not in ids(),"跨区")
    game.campaign.flags.erase("spell_field")
    a.arts.equipped = []
    check("art" not in ids(),"未装备")
    a.arts.equipped = ["aim"]
    a.personal = {"awakened":true,"route":"S"}
    check("personal" in ids() and "duo" not in ids(),"觉醒且未解锁双人技")
    var camp := game.campaign.company.camp
    for i in 11:
        Bonds.award(camp,1,3,"story",str(i),20)
    for i in range(Bonds.info(camp,1,3).level,3):
        Bonds.choose(camp,1,3,"read")
    Bonds.bind(camp,game.army)
    check("duo" in ids(),"双人技可用")
    game.art_id = "aim"
    game.moved = 3
    var initial := snapshot_state()
    var start := Time.get_ticks_usec()
    for i in 100:
        Context.entries(game)
    print("entries mean us ",(Time.get_ticks_usec()-start)/100.0)
    Context.unavailable(game)
    check(initial==snapshot_state(),"读取不改写状态")
    var prior: Vector2i = a.pos
    var crossing: Vector2i = Match.Run.Frontier.CROSSING
    a.pos = crossing
    d.pos = crossing+Vector2i.RIGHT
    b.pos = d.pos+Vector2i.RIGHT
    check(Context.entries(game).back().text=="行动 · 引线","引线行动")
    await sample()
    a.pos = prior
    d.pos = prior+Vector2i.RIGHT
    b.pos = Vector2i(9,9)
    check("duo" not in ids() and "personal" not in ids(),"伙伴过远")
    d.hp = 0
    check("strike" not in ids() and "art" not in ids(),"目标死亡")
    d.hp = 10
    var mage := game.campaign.make_unit(7,a.pos)
    game.army = [mage,d]
    game.campaign.prepare_arts(game.army)
    game.selected = mage
    check("magic" in ids(),"法术目标")
    d.pos = Vector2i(4,2)
    game.rows = game.rows.duplicate()
    game.rows[2] = game.rows[2].left(3)+"#"+game.rows[2].substr(4)
    check("magic" not in ids() and "strike" not in ids(),"墙体挡住视线")
    d.pos = Vector2i(3,2)
    mage.battle.silenced = true
    check("magic" not in ids(),"沉默")
    var healer := game.campaign.make_unit(10,Vector2i(2,3))
    game.army = [healer,a]
    game.selected = healer
    game.campaign.prepare_arts(game.army)
    check("heal" in ids() and "magic" in ids(),"治疗杖可用")
    a.hp = a.max_hp
    check("heal" not in ids() and "magic" not in ids(),"治疗杖无目标")
    game.team = 1
    check(ids().is_empty(),"敌方阶段")
    compare_predictions()
    print("M14 context ", "FAILED" if failed else "PASS")
    quit(int(failed))
