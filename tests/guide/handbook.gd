extends SceneTree

const Handbook = preload("res://guide/handbook.gd")
const Scene = preload("res://scenes/start.tscn")
const Match = preload("res://campaign/match.gd")
var game: Match
var failed := false
var folder: String


class TempBook extends "res://memory/chronicle.gd":
    var folder: String
    func _directory() -> String:
        return folder


func _initialize() -> void:
    folder = OS.get_environment("TEMP").replace("\\", "/").path_join("coa-guide-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
    if not folder.is_absolute_path() or DirAccess.make_dir_absolute(folder) != OK:
        quit(1)
        return
    run.call_deferred()


func check(ok: bool, note: String) -> void:
    if not ok:
        failed = true
        push_error(note)


func snapshot() -> Array:
    return [game.mode, game.message, game.team, game.turn, game.army, game.selected,
        game.target, game.moves, game.attacks, game.origin, game.path, game.moved, game.art_id,
        game.assist, game.rng.state, game.campaign.flags, game.campaign.book.remaining,
        game.campaign.book.can_undo()].duplicate(true)


func verify_menu() -> void:
    check(game.mode == "choice" and game.prompt != "", "菜单未打开")
    var font: Font = game.hud.regular
    check(font.get_string_size(game.prompt, 0, -1, 20).x <= 750, game.prompt)
    check(font.get_string_size(game.message, 0, -1, 22).x <= 750, game.message)
    check(game.choices.size() <= 8 and "answer_return" in game.hud.active, "菜单无法取消或过长")
    for row: Dictionary in game.choices:
        check("answer_" + row.id in game.hud.active, row.text)
        check(font.get_string_size(row.text, 0, -1, 17).x <= 250, row.text)
        check(font.get_string_size(row.impact, 0, -1, 18).x <= 460, row.impact)


func capture(name: String) -> void:
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        check(root.get_texture().get_image().save_png(folder.path_join(name + ".png")) == OK, name)


func run() -> void:
    var main := Scene.instantiate()
    root.add_child(main)
    game = main.session
    var book := TempBook.new()
    book.folder = folder
    game.campaign.book = book
    game.instant = true
    game.action("campaign")
    game.action("skip_lines")
    await process_frame
    var before := snapshot()
    check(game.mode == "idle", "未进入序章")
    Handbook.open(game)
    verify_menu()
    await capture("index")
    var count := 0
    for i in Handbook.SECTIONS.size():
        game.action("answer_guide_%d" % i)
        verify_menu()
        if i == 4:
            await capture("section")
        var entries: Array = Handbook.SECTIONS[i][2]
        for j in entries.size():
            game.action("answer_guide_%d" % j)
            verify_menu()
            check(game.message == entries[j][2], "未进入所选条目")
            if i == 0 and j == 0:
                await capture("page")
            game.action("answer_prev")
            check(game.message == entries[j - 1][2], "上一条错误")
            game.action("answer_next")
            check(game.message == entries[j][2], "下一条错误")
            game.action("cancel")
            count += 1
        game.action("cancel")
    game.action("cancel")
    check(snapshot() == before, "关闭未恢复空闲状态")
    for cell: Vector2i in [Vector2i(5,2), Vector2i(3,5)]:
        game.press(cell)
        check(game.mode == ("selected" if cell.x == 5 else "moved"), "选人或移动失败")
        before = snapshot()
        Handbook.open(game)
        game.action("answer_guide_0")
        game.action("answer_guide_1")
        game.action("answer_close")
        check(snapshot() == before, "关闭影响选人或移动")
    check("救出平民" in Handbook.tip(game.hud.view), "救援提示")
    game.action("wait")
    check(game.campaign.flags.get("civilian_saved", false), "关闭后无法救人")
    check("南门" in Handbook.tip(game.hud.view), "撤离提示")
    for mode: String in ["idle", "selected", "moved", "preview", "busy", "choice"]:
        for chapter: int in [-1, 0, 1, 2]:
            var view := {"mode":mode, "chapter":chapter, "selected":{"id":1}}
            var copy := view.duplicate(true)
            var tip := Handbook.tip(view)
            check(tip.length() <= 22 and view == copy, tip)
            check(tip.is_empty() == (mode in ["busy", "choice"]), mode)
            view.team = 1
            check(Handbook.tip(view).is_empty(), "敌方阶段仍有提示")
    print("guide entries=", count, " failed=", failed, " temp=", folder)
    quit(int(failed))
