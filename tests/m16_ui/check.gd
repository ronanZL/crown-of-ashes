extends SceneTree

const StatusPanel = preload("res://status/panel.gd")
const Run = preload("res://campaign/run.gd")
const Growth = Run.Growth

class TestBook extends Run.Memory:
    func _directory() -> String:
        return "user://m16-ui-%d" % OS.get_process_id()


class Fixture extends Node:
    var campaign := Run.new()
    var army: Array = []
    var duel := {"reduced":false}


func _initialize() -> void:
    run.call_deferred()


func shot(label: String) -> void:
    if DisplayServer.get_name() == "headless":
        return
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    assert(image.get_pixel(9,9) != image.get_pixel(0,0))
    assert(image.save_png("user://m16-" + label + ".png") == OK)


func run() -> void:
    var game := Fixture.new()
    root.add_child(game)
    var rng := RandomNumberGenerator.new()
    game.army = game.campaign.begin(0,[],rng)
    var hero: Dictionary = game.army[0]
    var panel := StatusPanel.new()
    game.add_child(panel)
    panel.open(game,hero)
    assert("旧档" in str(panel.data.history_rows()))
    var start := game.campaign.snapshot(game.army,1,rng.state)
    var book := TestBook.new()
    book.record(start)
    var result := Growth.objective(hero,1200,1,47,100)
    assert(result.levels == 12 and hero.level_history.size() == 12)
    var total := {}
    for i: int in 12:
        var step: Dictionary = hero.level_history[i]
        assert(step.level == start.army[0].level+i+1)
        for key: String in step.changes:
            total[key] = total.get(key,0)+step.changes[key]
    assert(total == result.changes)
    assert(book.save_slot("manual_12",game.campaign.snapshot(game.army,2,rng.state)) == OK)
    var loaded := TestBook.new()
    assert(loaded.load_slot("manual_12").army[0].level_history == hero.level_history)
    assert(DirAccess.remove_absolute(book._directory().path_join("manual_12.sav")) == OK)
    assert(DirAccess.remove_absolute(book._directory()) == OK)
    var undone := loaded.undo()
    assert(not undone.army[0].has("level_history"))
    Growth.objective(undone.army[0],1200,1,47,100)
    assert(undone.army[0].level_history == hero.level_history)
    var fresh := Growth.carry(game.army,start.army)
    assert(fresh[0].level_history == hero.level_history)
    fresh[0].level_history.clear()
    assert(hero.level_history.size() == 12)
    var doll := Run.Roster.make(29,Vector2i.ZERO)
    Growth.objective(doll,100,1,47,100)
    assert(doll.level_history[0].changes.is_empty())
    hero.armor = "leather"
    Run.Gear.prepare(hero)
    Run.Gear.apply(hero)
    var spare := Run.Gear.current(hero)
    spare.merge({"weapon":"练习重剑","mt":10,"wt":hero.con+4},true)
    hero.bag = [spare]
    hero.battle = {"chapter":8,"bonds":{"2":1}}
    hero.arts = {"equipped":["aim","frost"]}
    var original := game.army.duplicate(true)
    var camp := game.campaign.company.camp.duplicate(true)
    panel.open(game,hero)
    assert("较主武器" in str(panel.data.pages[1]) and "基础攻速" in str(panel.data.pages[1]))
    assert("攻速 -5" in str(panel.data.pages[1]))
    assert("需剑" in str(panel.data.pages[2]) and "耐久-2" in str(panel.data.pages[2]))
    for i: int in 5:
        panel._turn(i)
        await shot(str(i))
        if i == 0:
            panel._act("accept")
            assert(panel.detail == 1)
            await shot("sources")
    panel._act("accept")
    assert("等级 12 → 13" in panel.lines[0][0])
    for row: Array in panel.lines:
        assert(not row[1].strip_edges().is_valid_int())
    await shot("history")
    panel._act("down")
    assert(panel.offset == 1)
    panel._act("accept")
    assert(panel.offset == 0 and "王权之证" in str(panel.lines))
    await shot("routes")
    panel._act("back")
    assert(panel.visible and panel.detail == 0)
    assert(game.army == original and game.campaign.company.camp == camp)
    game.duel.reduced = true
    for id: int in Run.Roster.Data.MEMBERS:
        game.army = [Run.Roster.make(id,Vector2i.ZERO)]
        panel.open(game,game.army[0])
        assert(panel.reduced)
        panel._turn(4,2)
    print("M16_UI_OK ",DisplayServer.get_name()," ",OS.get_user_data_dir())
    quit()
