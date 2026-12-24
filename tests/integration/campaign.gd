extends SceneTree

const Scene = preload("res://scenes/start.tscn")
const Match = preload("res://campaign/match.gd")
const Maps = preload("res://core/contracts/campaign_maps.gd")
var game: Match
var main: Node
var failed := false
var folder: String


class TestBook extends "res://memory/chronicle.gd":
    var dir: String
    func _directory() -> String:
        return dir


func _initialize() -> void:
    folder = OS.get_environment("TEMP").replace("\\","/").path_join("coa-m2-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
    if not folder.is_absolute_path() or DirAccess.make_dir_absolute(folder) != OK:
        quit(1)
        return
    run.call_deferred()


func boot() -> void:
    if main:
        root.remove_child(main)
        main.free()
    main = Scene.instantiate()
    root.add_child(main)
    game = main.session
    var book := TestBook.new()
    book.dir = folder
    game.campaign.book = book
    game.instant = true


func check(ok: bool, note: String) -> void:
    if not ok and not failed:
        failed = true
        push_error("%s T%d %s %s" % [game.mode,game.turn,note,game.message])
        for u: Dictionary in game.army:
            print(u.name," ",u.pos," ",u.hp," ",u.acted)


func click(pos: Vector2) -> void:
    var move := InputEventMouseMotion.new()
    move.position = pos
    root.push_input(move,true)
    for down in [true,false]:
        var event := InputEventMouseButton.new()
        event.pressed = down
        event.position = pos
        event.button_index = MOUSE_BUTTON_LEFT
        root.push_input(event,true)


func button(name: String) -> void:
    if failed:
        return
    if game.mode=="idle" and game.confirmation=="" and name not in game.hud.active and "panel" in game.hud.active and not game.hud.floating.tray:
        button("panel")
    var b: Button = game.hud.get_node_or_null(name)
    check(b != null and b.visible,"button " + name)
    if not failed:
        click(b.get_global_rect().get_center())


func tap(cell: Vector2i) -> void:
    if not failed:
        click(game.board.to_global(Vector2(cell)*32 + Vector2(16,16)))


func pad(code: JoyButton) -> void:
    for down in [true,false]:
        var event := InputEventJoypadButton.new()
        event.pressed = down
        event.button_index = code
        root.push_input(event,true)


func enter() -> void:
    for down in [true,false]:
        var event := InputEventKey.new()
        event.keycode = KEY_ENTER
        event.pressed = down
        root.push_input(event,true)


func move(index: int, cell: Vector2i, target := Match.NONE) -> void:
    if failed:
        return
    var u: Dictionary = game.army[index]
    tap(u.pos)
    check(game.mode == "selected","select " + u.name)
    if u.pos != cell:
        tap(cell)
        check(game.mode == "moved","move " + u.name + str(cell))
    if target != Match.NONE:
        tap(target)
        button("attack")
    else:
        button("wait")


func capture(tag: String) -> void:
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        var image := root.get_texture().get_image()
        check(image.save_png("user://trial-m2-" + tag + ".png") == OK,"screenshot")


func stage(tag: String) -> void:
    var a: Dictionary = game.army[0]
    var b: Dictionary = game.army[3]
    game.duel.play(game.board,a,b,[{"source":a.id,"target":b.id,"damage":6,"crit":false,"hit":true}],false)
    game.duel.set_process(false)
    game.duel.elapsed = 1.3
    game.duel._process(0)
    await capture(tag)
    game.duel.skip()


func through_village() -> void:
    boot()
    await process_frame
    await capture("menu")
    pad(JOY_BUTTON_A)
    check(game.mode == "dialogue" and game.campaign.line == 0,"intro")
    await capture("intro")
    enter()
    check(game.campaign.line == 1,"next line")
    pad(JOY_BUTTON_DPAD_RIGHT)
    pad(JOY_BUTTON_A)
    check(game.mode == "idle" and game.hover_cell == Vector2i(7,1),"controller intro")
    game.rng.seed = 47
    await capture("palace")
    await stage("court")
    tap(game.army[1].pos)
    tap(Maps.CIVILIAN)
    pad(JOY_BUTTON_B)
    pad(JOY_BUTTON_B)
    check(not game.campaign.book.can_undo() and game.campaign.flags.is_empty(),"cancel doesn't commit")
    move(1,Maps.CIVILIAN)
    check(game.campaign.flags.get("civilian_saved",false),"rescue")
    button("undo")
    check(game.campaign.flags.is_empty() and game.army[1].pos == Vector2i(5,2),"undo rescue")
    move(1,Maps.CIVILIAN)
    move(0,Vector2i(7,6))
    pad(JOY_BUTTON_START)
    enter()
    check(game.mode == "slots","open save")
    pad(JOY_BUTTON_DPAD_RIGHT)
    check(game.hud.get("focused") == "manual_07","right column")
    pad(JOY_BUTTON_DPAD_LEFT)
    pad(JOY_BUTTON_A)
    button("save")
    button("manual_01")
    pad(JOY_BUTTON_B)
    button("close_slots")
    var saved := game.snapshot()
    move(2,Vector2i(7,7))
    var replay := game.snapshot()
    button("menu")
    button("confirm")
    boot()
    await process_frame
    pad(JOY_BUTTON_DPAD_DOWN)
    enter()
    await capture("slots")
    pad(JOY_BUTTON_A)
    check(saved == game.snapshot() and game.campaign.book.remaining == 4,"reload after restart")
    move(2,Vector2i(7,7))
    check(replay == game.snapshot(),"enemy phase replay")
    move(1,Vector2i(6,8),Vector2i(7,8))
    move(0,Maps.EXIT)
    check(game.mode == "dialogue","exit")
    button("skip_lines")
    check(game.mode == "victory","prologue win")
    var prior := game.army.duplicate(true)
    button("progress")
    button("skip_lines")
    check(game.campaign.chapter == 1 and game.campaign.flags.civilian_saved,"chapter 1")
    check(game.army[2].xp == prior[2].xp and game.army[2].hp == game.army[2].max_hp,"carry")
    await capture("village")
    await stage("road")
    for i in 8:
        if game.mode != "idle" or failed:
            break
        button("end_turn")
        button("confirm")
    check(game.mode == "defeat","passive defeat")
    button("undo")
    check(game.mode == "idle" and game.campaign.book.remaining == 4,"undo defeat")
    button("menu")
    button("confirm")
    button("load")
    button("auto_2")
    move(1,Maps.FORGE)
    check(game.campaign.flags.get("bruno_recruited",false) and game.army.back().acted,"forge")
    move(0,Maps.HOME)
    move(2,Vector2i(9,10))
    await capture("recruits")
    for i in 16:
        if failed or game.mode != "idle":
            break
        var round_number := game.turn
        for index in [1,2,9,10,0]:
            if game.mode != "idle" or game.turn != round_number or failed:
                break
            if index >= game.army.size():
                continue
            var unit: Dictionary = game.army[index]
            if unit.hp <= 0 or unit.acted:
                continue
            if index != 0 and not game.campaign.flags.get("lia_recruited",false) and Maps.HUT in game.board_script.reachable(unit,game.army,game.rows):
                move(index,Maps.HUT)
                continue
            var plan := Match.AI.choose(unit,game.army,game.rows,game.board_script,game.combat)
            if index == 0 and plan.dest != Maps.HOME:
                move(index,Maps.HOME)
            else:
                move(index,plan.dest,plan.victim.get("pos",Match.NONE))
        if game.mode == "idle" and game.turn == round_number:
            button("end_turn")
            button("confirm")
    check(game.campaign.flags.get("lia_recruited",false),"hunter")
    check(game.mode == "dialogue","village clear")
    button("skip_lines")
    check(game.mode == "victory","final win")
    await capture("victory")


func run() -> void:
    await through_village()
    button("retry")
    check(game.campaign.chapter == 1 and game.army.size() == 9 and game.turn == 1,"chapter retry")
    button("menu")
    button("confirm")
    button("load")
    button("suspend")
    check(game.campaign.chapter == 1 and game.army.size() == 9 and game.mode == "idle","resume")
    finish_suite("CAMPAIGN_OK")


func finish_suite(marker: String) -> void:
    for file: String in DirAccess.get_files_at(folder):
        DirAccess.remove_absolute(folder.path_join(file))
    DirAccess.remove_absolute(folder)
    if not failed:
        print(marker)
    quit(int(failed))
